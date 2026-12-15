import 'dart:isolate';
import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dictionary/dictionary_providers.dart';
import '../dictionary/lookup_content.dart' show failureText;

/// The size of the file at [path] in bytes (read off the UI isolate); null when it cannot be read.
final dictionarySizeProvider = FutureProvider.autoDispose.family<int?, String>((
  ref,
  path,
) async {
  try {
    return await Isolate.run(() => File(path).lengthSync());
  } on Object {
    return null;
  }
});

/// WordNet's licence text, shipped with the app (`assets/licenses/WORDNET-LICENSE`, the same file as the data's).
final wordnetLicenseProvider = FutureProvider.autoDispose<String>(
  (ref) => rootBundle.loadString('assets/licenses/WORDNET-LICENSE'),
);

/// Deletes the downloaded database (never the bundled one).
final dictionaryRemoveProvider = Provider<Future<void> Function()>(
  (ref) =>
      () async => (await ref.read(dictionaryStoreProvider.future)).remove(),
);

/// "21 MB" for [bytes] (decimal megabytes, one digit under 10).
String megabytes(int bytes) {
  final mb = (bytes / 100000).round() / 10;
  return mb < 10 ? '${mb.toStringAsFixed(1)} MB' : '${mb.round()} MB';
}

/// The **Dictionary** group of Settings (VISUAL_SPEC §5.10: a `surface` card, 16 radius): one row showing the state of
/// the WordNet database with its action, progress and errors inline, and the licence line.
class DictionarySettingsGroup extends ConsumerStatefulWidget {
  const DictionarySettingsGroup({super.key});

  static const rowKey = Key('settings.dictionary');
  static const actionKey = Key('settings.dictionary.action');
  static const progressKey = Key('settings.dictionary.progress');
  static const licenseKey = Key('settings.dictionary.license');
  static const licenseTextKey = Key('settings.dictionary.licenseText');

  @override
  ConsumerState<DictionarySettingsGroup> createState() =>
      _DictionarySettingsGroupState();
}

class _DictionarySettingsGroupState
    extends ConsumerState<DictionarySettingsGroup> {
  var _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on DictionaryDownloadFailed {
      // The status stream says why (Failed).
    } on Object {
      // Shown by the status; never thrown into the UI.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showLicense() {
    showModalBottomSheet<void>(
      context: context,
      // Above the shell: its pill and tab bar must not cover the sheet.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: BkColors.surface.withValues(alpha: 0),
      barrierColor: BottomSheetSurface.scrim,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (context) => const _LicenseSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(dictionaryStatusProvider).value;
    String value;
    String? action;
    VoidCallback? onAction;
    double? progress;
    var isError = false;
    switch (status) {
      case null:
        value = 'Checking…';
      case Ready(:final bundled, :final path):
        if (bundled) {
          value = 'WordNet 3.0 · bundled';
        } else {
          final size = ref.watch(dictionarySizeProvider(path)).value;
          value = size == null
              ? 'Downloaded'
              : 'Downloaded · ${megabytes(size)}';
          action = 'Remove';
          onAction = () => _run(ref.read(dictionaryRemoveProvider));
        }
      case NotInstalled():
        value = 'Not on this device';
        action = 'Download · ${megabytes(WordNetManifest.current.size)}';
        onAction = () => _run(ref.read(dictionaryInstallProvider));
      case Downloading(:final received, :final total):
        final t = total ?? WordNetManifest.current.size;
        progress = t <= 0 ? null : (received / t).clamp(0.0, 1.0);
        value = progress == null
            ? 'Downloading…'
            : 'Downloading… ${(progress * 100).round()} %';
      case Failed(:final reason):
        value = failureText(reason);
        isError = true;
        action = 'Retry';
        onAction = () => _run(ref.read(dictionaryInstallProvider));
    }
    final canAct = onAction != null && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: DictionarySettingsGroup.rowKey,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: BkSpacing.s16,
            vertical: BkSpacing.s12,
          ),
          decoration: BoxDecoration(
            color: BkColors.surface,
            borderRadius: BorderRadius.circular(BkRadii.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56 - 24),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Dictionary',
                            style: BkText.body.copyWith(
                              fontWeight: FontWeight.w600,
                              color: BkColors.textHi,
                            ),
                          ),
                          const SizedBox(height: BkSpacing.s4),
                          Text(
                            value,
                            key: const Key('settings.dictionary.value'),
                            style: BkText.bodySmall.copyWith(
                              color: isError
                                  ? BkColors.textHi
                                  : BkColors.textLo,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (action != null) ...[
                      const SizedBox(width: BkSpacing.s12),
                      Pressable(
                        onPressed: canAct ? onAction : null,
                        semanticLabel: action,
                        minSize: const Size(0, 40),
                        builder: (context, s) => Container(
                          key: DictionarySettingsGroup.actionKey,
                          height: 36,
                          padding: const EdgeInsets.symmetric(
                            horizontal: BkSpacing.s16,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BkColors.surface2,
                            borderRadius: BorderRadius.circular(BkRadii.button),
                          ),
                          child: Text(
                            action!,
                            style: BkText.label.copyWith(
                              color: canAct ? BkColors.textHi : BkColors.textLo,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (status is Downloading) ...[
                const SizedBox(height: BkSpacing.s12),
                KeyedSubtree(
                  key: DictionarySettingsGroup.progressKey,
                  child: GradientProgressBar(value: progress ?? 0),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: BkSpacing.s12),
        Row(
          children: [
            Expanded(
              child: Text(
                'WordNet 3.0, © Princeton University',
                style: BkText.bodySmall.copyWith(color: BkColors.textLo),
              ),
            ),
            Pressable(
              onPressed: _showLicense,
              semanticLabel: 'Licence',
              minSize: const Size(0, 40),
              builder: (context, s) => Padding(
                key: DictionarySettingsGroup.licenseKey,
                padding: const EdgeInsets.symmetric(vertical: BkSpacing.s8),
                child: Text(
                  'Licence',
                  style: BkText.bodySmall.copyWith(
                    color: BkColors.textHi,
                    decoration: TextDecoration.underline,
                    decorationColor: BkColors.textLo,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LicenseSheet extends ConsumerWidget {
  const _LicenseSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(wordnetLicenseProvider);
    return BottomSheetSurface(
      color: BkColors.surface,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'WordNet licence',
              style: BkText.title.copyWith(color: BkColors.textHi),
            ),
            const SizedBox(height: BkSpacing.s12),
            Text(
              text.value ??
                  (text.hasError
                      ? 'The licence text could not be loaded.'
                      : ''),
              key: DictionarySettingsGroup.licenseTextKey,
              style: BkText.bodySmall.copyWith(color: BkColors.textLo),
            ),
          ],
        ),
      ),
    );
  }
}
