import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Cross-platform font and workspace path loader for headless Play Store
/// screenshot and feature graphic tests.
abstract final class ScreenshotFontLoader {
  static bool _loaded = false;

  /// Resolves the root directory of the pub workspace by walking up from
  /// [Directory.current] until both `pubspec.yaml` and `mobile/assets/fonts`
  /// are found.
  static Directory resolveWorkspaceRoot() {
    var current = Directory.current.absolute;
    for (var i = 0; i < 6; i++) {
      final rootPubspec = File(p.join(current.path, 'pubspec.yaml'));
      final fontsDir = Directory(
        p.join(current.path, 'mobile', 'assets', 'fonts'),
      );
      if (rootPubspec.existsSync() && fontsDir.existsSync()) {
        return current;
      }
      final parent = current.parent;
      if (parent.path == current.path) {
        break;
      }
      current = parent;
    }
    return Directory.current.absolute;
  }

  /// Resolves [relativePath] relative to [resolveWorkspaceRoot].
  static String resolveWorkspacePath(String relativePath) {
    return p.normalize(p.join(resolveWorkspaceRoot().path, relativePath));
  }

  /// Loads bundled text/monospace fonts (`Inter`, `JetBrainsMono`),
  /// `MaterialIcons`, and `MaterialSymbols` into Flutter's [FontLoader]
  /// across Windows, macOS, and Linux.
  static Future<void> loadFonts() async {
    if (_loaded) return;

    final workspaceRoot = resolveWorkspaceRoot();
    final fontsDir = p.join(workspaceRoot.path, 'mobile', 'assets', 'fonts');

    await _loadBundledFontGroup(
      files: [
        p.join(fontsDir, 'Inter-Regular.ttf'),
        p.join(fontsDir, 'Inter-Medium.ttf'),
        p.join(fontsDir, 'Inter-SemiBold.ttf'),
        p.join(fontsDir, 'Inter-Bold.ttf'),
      ],
      families: const ['Inter', 'Arial', 'Roboto', 'Segoe UI'],
      groupName: 'Inter',
    );

    await _loadBundledFontGroup(
      files: [
        p.join(fontsDir, 'JetBrainsMono-Regular.ttf'),
        p.join(fontsDir, 'JetBrainsMono-Bold.ttf'),
      ],
      families: const [
        'JetBrainsMono',
        'JetBrains Mono',
        'monospace',
        'Courier',
        'Consolas',
      ],
      groupName: 'JetBrainsMono',
    );

    await _loadMaterialIcons();
    await _loadMaterialSymbols(workspaceRoot);

    _loaded = true;
  }

  static Future<void> _loadBundledFontGroup({
    required List<String> files,
    required List<String> families,
    required String groupName,
  }) async {
    final loadedBytes = <ByteData>[];
    for (final filePath in files) {
      final file = File(filePath);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        loadedBytes.add(ByteData.sublistView(bytes));
      }
    }

    if (loadedBytes.isEmpty) {
      throw StateError(
        'No bundled $groupName font files found. Checked: ${files.join(', ')}',
      );
    }

    for (final family in families) {
      final loader = FontLoader(family);
      for (final data in loadedBytes) {
        loader.addFont(Future.value(data));
      }
      await loader.load();
    }
  }

  static Future<void> _loadMaterialIcons() async {
    final iconFile = _findMaterialIconsFont();
    if (iconFile == null) return;

    final data = ByteData.sublistView(await iconFile.readAsBytes());
    for (final family in const [
      'MaterialIcons',
      'packages/flutter/MaterialIcons',
    ]) {
      final loader = FontLoader(family)..addFont(Future.value(data));
      await loader.load();
    }
  }

  static File? _findMaterialIconsFont() {
    const fileNames = [
      'materialicons-regular.otf',
      'MaterialIcons-Regular.otf',
    ];

    // 1. Walk up from the running test executable (e.g. flutter_tester)
    var current = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 6; i++) {
      for (final name in fileNames) {
        final candidates = [
          p.join(current.path, 'material_fonts', name),
          p.join(current.path, 'artifacts', 'material_fonts', name),
          p.join(
            current.path,
            'bin',
            'cache',
            'artifacts',
            'material_fonts',
            name,
          ),
        ];
        for (final path in candidates) {
          final file = File(path);
          if (file.existsSync()) return file;
        }
      }
      final parent = current.parent;
      if (parent.path == current.path) break;
      current = parent;
    }

    // 2. Check FLUTTER_ROOT, PATH, and standard SDK install locations
    final candidateRoots = <String>[];
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null && flutterRoot.isNotEmpty) {
      candidateRoots.add(flutterRoot);
    }

    final pathEnv = Platform.environment['PATH'] ?? '';
    final separator = Platform.isWindows ? ';' : ':';
    for (final rawDir in pathEnv.split(separator)) {
      if (rawDir.isEmpty) continue;
      final cleanDir = rawDir.replaceAll('"', '');
      final flutterExe = File(
        p.join(cleanDir, Platform.isWindows ? 'flutter.bat' : 'flutter'),
      );
      if (flutterExe.existsSync()) {
        final resolvedExe = File(flutterExe.resolveSymbolicLinksSync());
        candidateRoots.add(resolvedExe.parent.parent.path);
      }
    }

    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData != null && localAppData.isNotEmpty) {
      candidateRoots.add(p.join(localAppData, 'flutter'));
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      candidateRoots.add(p.join(home, 'flutter'));
    }

    for (final root in candidateRoots) {
      for (final name in fileNames) {
        final file = File(
          p.join(root, 'bin', 'cache', 'artifacts', 'material_fonts', name),
        );
        if (file.existsSync()) return file;
      }
    }

    return null;
  }

  static Future<void> _loadMaterialSymbols(Directory workspaceRoot) async {
    final packageDir = _findMaterialSymbolsPackageDir(workspaceRoot);
    if (packageDir == null) return;

    const symbolFiles = [
      'MaterialSymbolsRounded',
      'MaterialSymbolsOutlined',
      'MaterialSymbolsSharp',
    ];

    for (final sym in symbolFiles) {
      final symFile = File(p.join(packageDir.path, 'lib', 'fonts', '$sym.ttf'));
      if (!symFile.existsSync()) continue;

      final data = ByteData.sublistView(await symFile.readAsBytes());
      for (final family in [sym, 'packages/material_symbols_icons/$sym']) {
        final loader = FontLoader(family)..addFont(Future.value(data));
        await loader.load();
      }
    }
  }

  static Directory? _findMaterialSymbolsPackageDir(Directory workspaceRoot) {
    // 1. Resolve via .dart_tool/package_config.json (works on all OS/caches)
    final dartToolDir = p.join(workspaceRoot.path, '.dart_tool');
    final packageConfigFile = File(p.join(dartToolDir, 'package_config.json'));
    if (packageConfigFile.existsSync()) {
      try {
        final decoded = jsonDecode(packageConfigFile.readAsStringSync());
        if (decoded is Map<String, Object?>) {
          final packages = decoded['packages'];
          if (packages is List<Object?>) {
            for (final entry in packages) {
              if (entry is! Map<String, Object?>) continue;
              if (entry['name'] != 'material_symbols_icons') continue;
              final rootUri = entry['rootUri'];
              if (rootUri is! String || rootUri.isEmpty) continue;
              final resolvedPath = Uri.directory(dartToolDir)
                  .resolve(rootUri.endsWith('/') ? rootUri : '$rootUri/')
                  .toFilePath();
              final dir = Directory(resolvedPath);
              if (dir.existsSync()) return dir;
            }
          }
        }
      } on Object {
        // Fall back to PUB_CACHE lookup below
      }
    }

    // 2. Fallback to PUB_CACHE / standard pub cache directories
    final cacheRoots = <String>[
      if (Platform.environment['PUB_CACHE'] case final String pubCache
          when pubCache.isNotEmpty)
        pubCache,
      if (Platform.environment['LOCALAPPDATA'] case final String localAppData
          when localAppData.isNotEmpty)
        p.join(localAppData, 'Pub', 'Cache'),
      if (Platform.environment['USERPROFILE'] case final String userProfile
          when userProfile.isNotEmpty)
        p.join(userProfile, '.pub-cache'),
      if (Platform.environment['HOME'] case final String home
          when home.isNotEmpty)
        p.join(home, '.pub-cache'),
    ];

    for (final cacheRoot in cacheRoots) {
      final hostedDir = Directory(p.join(cacheRoot, 'hosted', 'pub.dev'));
      if (!hostedDir.existsSync()) continue;
      for (final entity in hostedDir.listSync()) {
        if (entity is Directory &&
            p.basename(entity.path).startsWith('material_symbols_icons-')) {
          return entity;
        }
      }
    }

    return null;
  }
}
