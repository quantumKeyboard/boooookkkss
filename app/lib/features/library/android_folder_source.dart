import 'dart:io';
import 'dart:isolate';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';

import 'folder_source.dart';

/// The Android side of "Add folder": a Storage Access Framework tree with a persisted read grant, mirrored into
/// `<appSupport>/saf/<id>/` by the native `SafMirror` (channel `boooookkkss/saf`). The indexer scans the
/// mirror like any folder and books open from it, never from a SAF stream (docs/modules/library.md).
final class AndroidFolderSource implements FolderSource {
  AndroidFolderSource({
    required this.library,
    required this.supportDir,
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('boooookkkss/saf');

  final LibraryRepo library;

  /// The app's private support directory; mirrors live in `<supportDir>/saf`.
  final String supportDir;
  final MethodChannel _channel;

  @override
  Future<WatchedRoot?> pick() async {
    final picked = await _channel.invokeMapMethod<String, String>('pickTree');
    if (picked == null) return null;
    final uri = picked['uri']!;
    for (final root in await library.roots()) {
      if (root.kind == RootKind.saf && root.uri == uri) return root;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return library.addRoot(
      kind: RootKind.saf,
      path: mirrorPath(supportDir, stamp),
      uri: uri,
      displayName: picked['name'] ?? 'Books',
    );
  }

  @override
  Future<void> sync(WatchedRoot root) async {
    if (root.kind != RootKind.saf || root.uri == null) return;
    final granted = await _channel.invokeMethod<bool>('hasGrant', {
      'uri': root.uri,
    });
    if (granted != true) return; // the grant was revoked: keep what is mirrored
    await _channel.invokeMethod<Object>('sync', {
      'uri': root.uri,
      'dest': root.path,
    });
  }

  @override
  Future<void> release(WatchedRoot root) async {
    if (root.kind == RootKind.saf && root.uri != null) {
      await _channel.invokeMethod<void>('release', {'uri': root.uri});
      final dir = root.path;
      await Isolate.run(() {
        final d = Directory(dir);
        if (d.existsSync()) d.deleteSync(recursive: true);
      });
    }
    await library.removeRoot(root.id);
  }
}

/// The mirror directory of a root made at [stamp].
String mirrorPath(String supportDir, String stamp) => '$supportDir/saf/$stamp';
