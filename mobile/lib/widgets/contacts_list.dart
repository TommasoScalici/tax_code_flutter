import 'dart:async';

import 'package:animated_reorderable_list/animated_reorderable_list.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared/models/contact.dart';
import 'package:shared/services/review_service.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:tax_code_flutter/controllers/home_page_controller.dart';
import 'package:tax_code_flutter/core/theme/app_dimensions.dart';
import 'package:tax_code_flutter/l10n/l10n.dart';
import 'package:tax_code_flutter/routes.dart';
import 'package:tax_code_flutter/services/in_app_review_service.dart';
import 'package:tax_code_flutter/widgets/barcode_bottom_sheet.dart';
import 'package:tax_code_flutter/widgets/contact_card.dart';
import 'package:tax_code_flutter/widgets/dashboard/dashboard_empty_state.dart';
import 'package:tax_code_flutter/widgets/dashboard/dashboard_search_bar.dart';
import 'package:tax_code_flutter/widgets/share/share_contact_bottom_sheet.dart';

final class ContactsList extends StatefulWidget {
  final double? cardHeight;
  final VoidCallback? onAddContact;

  const ContactsList({super.key, this.cardHeight, this.onAddContact});

  @override
  State<ContactsList> createState() => _ContactsListState();
}

class _ContactsListState extends State<ContactsList> {
  final _searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomePageController>();

    if (controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_searchController.text != controller.searchText) {
      _searchController.value = _searchController.value.copyWith(
        text: controller.searchText,
        selection: TextSelection.collapsed(
          offset: controller.searchText.length,
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: DashboardSearchBar(
              controller: _searchController,
              cardCount: controller.contactsToShow.length,
              onChanged: controller.filterContacts,
              onClear: () {
                FocusScope.of(context).unfocus();
              },
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: 90.0),
              child: controller.contactsToShow.isEmpty
                  ? DashboardEmptyState(
                      searchQuery: controller.searchText.isNotEmpty
                          ? controller.searchText
                          : null,
                      onClearSearch: () {
                        controller.filterContacts('');
                        _searchController.clear();
                        FocusScope.of(context).unfocus();
                      },
                      onAddContact: widget.onAddContact,
                    )
                  : _buildContactsGrid(context, controller),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildContactCardItem(
    BuildContext context,
    HomePageController controller,
    Contact contact,
  ) {
    return Center(
      key: ValueKey(contact.id),
      child: ContactCard(
        margin: EdgeInsets.zero,
        contact: contact,
        onShare: () => _onShare(context, contact),
        onShowBarcode: () => unawaited(_onShowBarcode(context, contact)),
        onEdit: () => _onEdit(context, controller, contact),
        onDelete: () => _onDelete(context, controller, contact),
        onCopy: () => unawaited(_onCopy(context)),
      ),
    );
  }

  Widget _buildContactsGrid(
    BuildContext context,
    HomePageController controller,
  ) {
    const fixedGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
      crossAxisSpacing: AppSpacing.md,
      mainAxisSpacing: AppSpacing.compact,
      mainAxisExtent: 228,
      maxCrossAxisExtent: 800,
    );

    final gridDelegate = widget.cardHeight != null
        ? SliverGridDelegateWithMaxCrossAxisExtent(
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.compact,
            mainAxisExtent: widget.cardHeight,
            maxCrossAxisExtent: 800,
          )
        : fixedGridDelegate;

    if (controller.isReorderable) {
      return AnimatedReorderableGridView(
        items: controller.contactsToShow,
        sliverGridDelegate: gridDelegate,
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        itemBuilder: (context, index) {
          final contact = controller.contactsToShow[index];
          return _buildContactCardItem(context, controller, contact);
        },
        onReorder: controller.reorderContacts,
        onReorderStart: (_) => HapticFeedback.heavyImpact(),
        isSameItem: (a, b) => a.id == b.id,
      );
    }

    return GridView.builder(
      itemCount: controller.contactsToShow.length,
      shrinkWrap: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      gridDelegate: gridDelegate,
      itemBuilder: (context, index) {
        final contact = controller.contactsToShow[index];
        return _buildContactCardItem(context, controller, contact);
      },
    );
  }

  Future<void> _onEdit(
    BuildContext context,
    HomePageController controller,
    Contact contact,
  ) async {
    final editedContact = await Navigator.pushNamed<Contact>(
      context,
      Routes.form,
      arguments: contact,
    );
    if (editedContact != null) {
      controller.saveContact(editedContact);

      if (!context.mounted) return;
      final telemetry = context.read<TelemetryService?>();
      if (telemetry != null) {
        unawaited(
          telemetry.logEvent(
            TelemetryEvents.taxCodeSaved,
            parameters: {'mode': 'edit', 'is_me': editedContact.isMe ? 1 : 0},
          ),
        );
      }

      final reviewService = context.read<ReviewService?>();
      await reviewService?.incrementSuccessfulCalculations();

      if (!context.mounted) return;
      final inAppReviewService = context.read<InAppReviewService?>();
      await inAppReviewService?.maybeRequestReview(
        triggerSource: 'edit_contact',
      );
    }
  }

  Future<void> _onDelete(
    BuildContext context,
    HomePageController controller,
    Contact contact,
  ) async {
    final l10n = context.l10n;
    final bool? isConfirmed = await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteConfirmation),
        content: Text(l10n.deleteMessage(contact.taxCode)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              l10n.delete,
              style: Theme.of(dialogContext).textTheme.labelLarge?.copyWith(
                color: Theme.of(dialogContext).colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
    if (isConfirmed == true) {
      controller.deleteContact(contact);
    }
  }

  Future<void> _onCopy(BuildContext context) async {
    final telemetry = context.read<TelemetryService?>();
    if (telemetry != null) {
      unawaited(
        telemetry.logEvent(
          TelemetryEvents.taxCodeCopied,
          parameters: {'source': 'card'},
        ),
      );
    }

    final reviewService = context.read<ReviewService?>();
    await reviewService?.recordMeaningfulAction();

    if (!context.mounted) return;
    final inAppReviewService = context.read<InAppReviewService?>();
    await inAppReviewService?.maybeRequestReview(triggerSource: 'copy_code');
  }

  Future<void> _onShowBarcode(BuildContext context, Contact contact) async {
    final telemetry = context.read<TelemetryService?>();
    if (telemetry != null) {
      unawaited(
        telemetry.logEvent(
          TelemetryEvents.barcodeViewed,
          parameters: {'source': 'card'},
        ),
      );
    }

    await BarcodeBottomSheet.show(context, contact: contact);

    if (!context.mounted) return;
    final reviewService = context.read<ReviewService?>();
    await reviewService?.recordMeaningfulAction();

    if (!context.mounted) return;
    final inAppReviewService = context.read<InAppReviewService?>();
    await inAppReviewService?.maybeRequestReview(
      triggerSource: 'barcode_close',
    );
  }

  void _onShare(BuildContext context, Contact contact) {
    unawaited(ShareContactBottomSheet.show(context, contact: contact));
  }
}
