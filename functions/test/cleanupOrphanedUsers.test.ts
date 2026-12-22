import { beforeEach, describe, expect, it, vi } from "vitest";

const { mockGetUser, mockRecursiveDelete, mockListUsersDocRefs } = vi.hoisted(
  () => ({
    mockGetUser: vi.fn(),
    mockRecursiveDelete: vi.fn().mockResolvedValue(true),
    mockListUsersDocRefs: vi.fn(),
  }),
);

vi.mock("firebase-admin/app", () => ({
  initializeApp: vi.fn(),
  getApps: vi.fn().mockReturnValue([{ name: "[DEFAULT]" }]),
}));

vi.mock("firebase-admin/auth", () => ({
  getAuth: () => ({
    getUser: mockGetUser,
  }),
}));

vi.mock("firebase-admin/firestore", () => ({
  getFirestore: () => ({
    collection: (collName: string) => {
      if (collName === "users") {
        return {
          listDocuments: mockListUsersDocRefs,
        };
      }
      return {};
    },
    recursiveDelete: mockRecursiveDelete,
  }),
}));

import { cleanupOrphanedUsers } from "../src/cleanupOrphanedUsers.js";

describe("cleanupOrphanedUsers", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  function createMockDocRef({
    uid,
    exists = true,
    email = "",
    displayName = "",
    hasContacts = false,
  }: {
    uid: string;
    exists?: boolean;
    email?: string;
    displayName?: string;
    hasContacts?: boolean;
  }) {
    const mockContactsGet = vi.fn().mockResolvedValue({
      empty: !hasContacts,
    });
    const mockDocGet = vi.fn().mockResolvedValue({
      id: uid,
      exists,
      data: () => (exists ? { email, displayName } : undefined),
    });

    return {
      id: uid,
      get: mockDocGet,
      collection: (subColl: string) => {
        if (subColl === "contacts") {
          return {
            limit: () => ({
              get: mockContactsGet,
            }),
          };
        }
        return {};
      },
    };
  }

  it("should detect orphaned users whose Auth record does not exist without deleting in dryRun mode", async () => {
    const orphanDocRef = createMockDocRef({ uid: "orphan-uid-1" });
    mockListUsersDocRefs.mockResolvedValueOnce([orphanDocRef]);

    const notFoundError = new Error("User not found");
    (notFoundError as unknown as { code: string }).code = "auth/user-not-found";
    mockGetUser.mockRejectedValueOnce(notFoundError);

    const report = await cleanupOrphanedUsers(true);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(0);
    expect(report.orphanedAuthNotFound).toEqual(["orphan-uid-1"]);
    expect(report.emptyGuestRecords).toHaveLength(0);
    expect(report.deleted).toBe(0);
    expect(report.dryRun).toBe(true);
    expect(mockRecursiveDelete).not.toHaveBeenCalled();
  });

  it("should delete orphaned users (including phantom parent docs) when dryRun is false", async () => {
    const orphanDocRef = createMockDocRef({
      uid: "orphan-uid-2",
      exists: false,
      hasContacts: true,
    });
    mockListUsersDocRefs.mockResolvedValueOnce([orphanDocRef]);

    const notFoundError = new Error("User not found");
    (notFoundError as unknown as { code: string }).code = "auth/user-not-found";
    mockGetUser.mockRejectedValueOnce(notFoundError);

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.orphanedAuthNotFound).toEqual(["orphan-uid-2"]);
    expect(report.deleted).toBe(1);
    expect(report.dryRun).toBe(false);
    expect(mockRecursiveDelete).toHaveBeenCalledWith(orphanDocRef);
  });

  it("should detect empty anonymous guest records with no contacts and delete them when dryRun is false", async () => {
    const emptyGuestDocRef = createMockDocRef({
      uid: "guest-empty-uid",
      email: "",
      displayName: "",
      hasContacts: false,
    });
    mockListUsersDocRefs.mockResolvedValueOnce([emptyGuestDocRef]);

    mockGetUser.mockResolvedValueOnce({
      uid: "guest-empty-uid",
      providerData: [],
    });

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(1);
    expect(report.orphanedAuthNotFound).toHaveLength(0);
    expect(report.emptyGuestRecords).toEqual(["guest-empty-uid"]);
    expect(report.deleted).toBe(1);
    expect(mockRecursiveDelete).toHaveBeenCalledWith(emptyGuestDocRef);
  });

  it("should not delete anonymous guest records if they contain contacts", async () => {
    const guestWithContactsDocRef = createMockDocRef({
      uid: "guest-with-contacts",
      email: "",
      displayName: "",
      hasContacts: true,
    });
    mockListUsersDocRefs.mockResolvedValueOnce([guestWithContactsDocRef]);

    mockGetUser.mockResolvedValueOnce({
      uid: "guest-with-contacts",
      providerData: [],
    });

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(1);
    expect(report.emptyGuestRecords).toHaveLength(0);
    expect(report.deleted).toBe(0);
    expect(mockRecursiveDelete).not.toHaveBeenCalled();
  });

  it("should preserve non-anonymous users even when Firestore email and displayName are empty and contacts are empty", async () => {
    const federatedEmptyDocRef = createMockDocRef({
      uid: "google-user-empty-fields",
      email: "",
      displayName: "",
      hasContacts: false,
    });
    mockListUsersDocRefs.mockResolvedValueOnce([federatedEmptyDocRef]);

    mockGetUser.mockResolvedValueOnce({
      uid: "google-user-empty-fields",
      providerData: [{ providerId: "google.com" }],
    });

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(1);
    expect(report.orphanedAuthNotFound).toHaveLength(0);
    expect(report.emptyGuestRecords).toHaveLength(0);
    expect(report.deleted).toBe(0);
    expect(mockRecursiveDelete).not.toHaveBeenCalled();
    expect(federatedEmptyDocRef.get).not.toHaveBeenCalled();
  });

  it("should preserve fully authenticated users with email or displayName", async () => {
    const normalUserDocRef = createMockDocRef({
      uid: "valid-user-123",
      email: "mario.rossi@example.com",
      displayName: "Mario Rossi",
    });
    mockListUsersDocRefs.mockResolvedValueOnce([normalUserDocRef]);

    mockGetUser.mockResolvedValueOnce({
      uid: "valid-user-123",
      email: "mario.rossi@example.com",
      providerData: [{ providerId: "google.com" }],
    });

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(1);
    expect(report.orphanedAuthNotFound).toHaveLength(0);
    expect(report.emptyGuestRecords).toHaveLength(0);
    expect(report.deleted).toBe(0);
    expect(mockRecursiveDelete).not.toHaveBeenCalled();
  });

  it("should gracefully handle unexpected errors when querying Firebase Auth", async () => {
    const errorDocRef = createMockDocRef({ uid: "error-uid" });
    mockListUsersDocRefs.mockResolvedValueOnce([errorDocRef]);

    const unexpectedError = new Error("Firebase Auth service unavailable");
    mockGetUser.mockRejectedValueOnce(unexpectedError);

    const report = await cleanupOrphanedUsers(false);

    expect(report.scanned).toBe(1);
    expect(report.validUsers).toBe(0);
    expect(report.orphanedAuthNotFound).toHaveLength(0);
    expect(report.deleted).toBe(0);
    expect(mockRecursiveDelete).not.toHaveBeenCalled();
  });
});
