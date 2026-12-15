import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:material_ui/material_ui.dart';

import 'lookup_controller.dart';

/// How many senses of one part of speech show before "More".
const sensesShown = 3;

String posName(PartOfSpeech p) => switch (p) {
  PartOfSpeech.noun => 'noun',
  PartOfSpeech.verb => 'verb',
  PartOfSpeech.adjective => 'adjective',
  PartOfSpeech.adverb => 'adverb',
};

/// The wording of a failed download (docs/modules/dictionary.md: a checksum error is named as such).
String failureText(String reason) => switch (reason) {
  'checksum' =>
    'The download was damaged (its checksum did not match). Try again.',
  'network' => 'The download failed. Check your connection and try again.',
  'disk' => 'The dictionary could not be saved on this device.',
  'corrupt' => 'The downloaded file is not a valid dictionary. Try again.',
  _ => 'The word could not be looked up.',
};

/// What the popup shows for a [LookupController]: the entry (or one of the not-yet states), in the reader theme's
/// colours. No teal and no gradients (the reader's accent is for vocab underlines only).
class LookupContent extends StatefulWidget {
  const LookupContent({
    super.key,
    required this.controller,
    required this.theme,
    this.saveBar,
  });

  final LookupController controller;
  final ReaderTheme theme;

  /// Shown under an entry or a "no entry" answer: the Save to Vault row (T609).
  final Widget Function(BuildContext context, LookupController controller)?
  saveBar;

  @override
  State<LookupContent> createState() => _LookupContentState();
}

class _LookupContentState extends State<LookupContent> {
  var _all = false;
  String? _shownWord;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(LookupContent old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (_shownWord != widget.controller.word) {
      _shownWord = widget.controller.word;
      _all = false;
    }
    setState(() {});
  }

  ReaderTheme get theme => widget.theme;

  TextStyle _text(TextStyle base, {Color? color}) =>
      base.copyWith(color: color ?? theme.text);

  Widget _button(String key, String label, VoidCallback onTap) => TextButton(
    key: Key(key),
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: theme.text.withValues(alpha: 0.12),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s16),
    ),
    child: Text(label, style: _text(BkText.label)),
  );

  Widget _chip(String word) => Padding(
    padding: const EdgeInsets.only(right: BkSpacing.s8, bottom: BkSpacing.s8),
    child: InkWell(
      key: Key('lookup.chip.$word'),
      borderRadius: BorderRadius.circular(999),
      onTap: () => widget.controller.lookup(word),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: BkSpacing.s12,
          vertical: BkSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: theme.text.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(word, style: _text(BkText.label)),
      ),
    ),
  );

  Widget _words(String label, List<String> words) => Padding(
    padding: const EdgeInsets.only(top: BkSpacing.s4),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            right: BkSpacing.s8,
            bottom: BkSpacing.s8,
          ),
          child: Text(label, style: _text(BkText.label, color: theme.dim)),
        ),
        for (final w in words) _chip(w),
      ],
    ),
  );

  Widget _message(String key, String text, {List<Widget> actions = const []}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, key: Key(key), style: _text(BkText.body)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: BkSpacing.s16),
            Row(children: actions),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final state = c.state;
    final body = switch (state) {
      LookupLoading(:final word) => _message(
        'lookup.loading',
        'Looking up “$word”…',
      ),
      LookupNoEntry(:final word) => _message(
        'lookup.noentry',
        'No entry for “$word”.',
      ),
      LookupNotInstalled() => _message(
        'lookup.notinstalled',
        'The dictionary is not on this device yet (about 10 MB).',
        actions: [_button('lookup.download', 'Download', c.download)],
      ),
      LookupDownloading() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Downloading the dictionary…',
            key: const Key('lookup.downloading'),
            style: _text(BkText.body),
          ),
          const SizedBox(height: BkSpacing.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              key: const Key('lookup.progress'),
              value: state.fraction,
              minHeight: 4,
              color: theme.text,
              backgroundColor: theme.dim.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
      LookupFailed(:final reason) => _message(
        'lookup.failed',
        failureText(reason),
        actions: reason == 'lookup'
            ? const []
            : [_button('lookup.retry', 'Retry', c.download)],
      ),
      LookupFound(:final entry) => _entry(entry),
    };
    final save = state is LookupFound || state is LookupNoEntry
        ? widget.saveBar?.call(context, c)
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.canGoBack)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: BkSpacing.s8),
              child: _button('lookup.back', '‹ Back', c.back),
            ),
          ),
        Flexible(child: SingleChildScrollView(child: body)),
        if (save != null) ...[const SizedBox(height: BkSpacing.s16), save],
      ],
    );
  }

  Widget _entry(Entry e) {
    // Groups of one lemma and one part of speech, in the entry's order.
    final groups = <(String, PartOfSpeech), List<Sense>>{};
    for (final s in e.senses) {
      groups.putIfAbsent((s.lemma, s.pos), () => []).add(s);
    }
    final hidden = [
      for (final g in groups.values)
        if (g.length > sensesShown) g.length - sensesShown,
    ].fold<int>(0, (a, b) => a + b);
    final children = <Widget>[
      Text(
        e.word,
        key: const Key('lookup.word'),
        style: _text(BkText.vaultWord),
      ),
      if (e.queried != e.word)
        Text(
          'from “${e.queried}”',
          key: const Key('lookup.queried'),
          style: _text(BkText.bodySmall, color: theme.dim),
        ),
    ];
    String? lemmaShown;
    for (final entry in groups.entries) {
      final (lemma, pos) = entry.key;
      if (lemma != lemmaShown && lemma != e.word) {
        children
          ..add(const SizedBox(height: BkSpacing.s16))
          ..add(
            Text(
              lemma,
              key: Key('lookup.lemma.$lemma'),
              style: _text(BkText.title),
            ),
          );
      }
      lemmaShown = lemma;
      children
        ..add(const SizedBox(height: BkSpacing.s12))
        ..add(
          Text(
            posName(pos).toUpperCase(),
            key: Key('lookup.pos.$lemma.${pos.name}'),
            style: _text(BkText.overline, color: theme.dim),
          ),
        );
      for (var i = 0; i < entry.value.length; i++) {
        if (_all || i < sensesShown) {
          children.add(_sense(entry.value[i], i + 1));
        }
      }
    }
    if (hidden > 0 && !_all) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: BkSpacing.s12),
          child: _button(
            'lookup.more',
            'More ($hidden)',
            () => setState(() => _all = true),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _sense(Sense s, int n) => Padding(
    key: Key('lookup.sense.${s.lemma}.${s.pos.name}.$n'),
    padding: const EdgeInsets.only(top: BkSpacing.s8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Text('$n', style: _text(BkText.body, color: theme.dim)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.gloss, style: _text(BkText.body)),
              if (s.examples.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: BkSpacing.s4),
                  child: Text(
                    '“${s.examples.first}”',
                    style: _text(
                      BkText.bodySmall,
                      color: theme.dim,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              if (s.synonyms.isNotEmpty) _words('Synonyms', s.synonyms),
              if (s.antonyms.isNotEmpty) _words('Antonyms', s.antonyms),
            ],
          ),
        ),
      ],
    ),
  );
}
