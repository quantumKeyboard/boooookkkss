import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart' show BookDocument;

/// Units of chapter text shown before and after a match.
const _contextBefore = 40, _contextAfter = 60;

/// In-book search: a query field and the matches, each with the text around it. Tapping one pops it.
class SearchSheet extends StatefulWidget {
  const SearchSheet({
    super.key,
    required this.doc,
    required this.theme,
    required this.search,
  });

  final BookDocument doc;
  final ReaderTheme theme;
  final Future<List<SearchHit>> Function(String query) search;

  @override
  State<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<SearchSheet> {
  final _query = TextEditingController();
  List<SearchHit>? _hits;
  var _searching = false;
  var _seq = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run(String query) async {
    final seq = ++_seq;
    setState(() => _searching = true);
    final hits = await widget.search(query);
    if (!mounted || seq != _seq) return;
    setState(() {
      _hits = hits;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final hits = _hits;
    final status = _searching
        ? 'Searching…'
        : hits == null
        ? null
        : hits.isEmpty
        ? 'No matches'
        : hits.length == 1
        ? '1 match'
        : '${hits.length} matches';
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        0,
        BkSpacing.s24,
        0,
        BkSpacing.s8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
            child: TextField(
              key: const Key('search.field'),
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _run,
              style: BkText.body.copyWith(color: theme.text),
              cursorColor: theme.text,
              decoration: InputDecoration(
                hintText: 'Search this book',
                hintStyle: BkText.body.copyWith(color: theme.dim),
                prefixIcon: Icon(Icons.search, color: theme.dim),
                filled: true,
                fillColor: theme.text.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BkSpacing.s24,
                BkSpacing.s12,
                BkSpacing.s24,
                BkSpacing.s4,
              ),
              child: Text(
                status,
                key: const Key('search.status'),
                style: BkText.label.copyWith(color: theme.dim),
              ),
            ),
          if (hits != null && hits.isNotEmpty)
            Flexible(
              child: ListView.builder(
                key: const Key('search.results'),
                shrinkWrap: true,
                itemCount: hits.length,
                itemBuilder: (context, i) => _Result(
                  key: Key('search.hit.$i'),
                  doc: widget.doc,
                  hit: hits[i],
                  theme: theme,
                  onTap: () => Navigator.of(context).pop(hits[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One match: the chapter text around it, the match itself in bold.
class _Result extends StatefulWidget {
  const _Result({
    super.key,
    required this.doc,
    required this.hit,
    required this.theme,
    required this.onTap,
  });

  final BookDocument doc;
  final SearchHit hit;
  final ReaderTheme theme;
  final VoidCallback onTap;

  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  ({String before, String match, String after})? _context;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final hit = widget.hit;
    final length = await widget.doc.chapterLength(hit.chapter);
    final from = math.max(0, hit.start - _contextBefore);
    final to = math.min(length, hit.end + _contextAfter);
    final text = await widget.doc.chapterTextRange(hit.chapter, from, to);
    if (!mounted) return;
    String flat(String s) => s.replaceAll('\n', ' ');
    setState(
      () => _context = (
        before:
            (from > 0 ? '…' : '') + flat(text.substring(0, hit.start - from)),
        match: flat(text.substring(hit.start - from, hit.end - from)),
        after: flat(text.substring(hit.end - from)) + (to < length ? '…' : ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final c = _context;
    final style = BkText.bodySmall.copyWith(color: theme.dim);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BkSpacing.s24,
            vertical: BkSpacing.s12,
          ),
          child: Text.rich(
            c == null
                ? TextSpan(text: '…', style: style)
                : TextSpan(
                    style: style,
                    children: [
                      TextSpan(text: c.before),
                      TextSpan(
                        text: c.match,
                        style: style.copyWith(
                          color: theme.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: c.after),
                    ],
                  ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

/// Go to a position: a percentage of the book, or (fixed layout) a page number.
class GoToSheet extends StatefulWidget {
  const GoToSheet({
    super.key,
    required this.theme,
    required this.percent,
    required this.pageCount,
    required this.showPages,
  });

  final ReaderTheme theme;

  /// Where the reader is now, 0–1.
  final double percent;
  final int pageCount;
  final bool showPages;

  @override
  State<GoToSheet> createState() => _GoToSheetState();
}

/// What the go-to sheet pops: a percentage or a page index.
typedef GoToTarget = ({double? percent, int? page});

class _GoToSheetState extends State<GoToSheet> {
  late double _percent = widget.percent;
  final _page = TextEditingController();

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _goToPage(String text) {
    final n = int.tryParse(text.trim());
    if (n == null) return;
    Navigator.of(context).pop<GoToTarget>((percent: null, page: n - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Go to', style: BkText.title.copyWith(color: theme.text)),
              const Spacer(),
              Text(
                '${(_percent * 100).round()} %',
                key: const Key('goto.percent'),
                style: BkText.body.copyWith(color: theme.text),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              activeTrackColor: theme.text,
              inactiveTrackColor: theme.dim,
              thumbColor: theme.text,
              overlayColor: theme.text.withValues(alpha: 0.12),
            ),
            child: Slider(
              key: const Key('goto.slider'),
              value: _percent,
              onChanged: (v) => setState(() => _percent = v),
              onChangeEnd: (v) =>
                  Navigator.of(context)
                      .pop<GoToTarget>((percent: v, page: null)),
            ),
          ),
          if (widget.showPages) ...[
            const SizedBox(height: BkSpacing.s12),
            TextField(
              key: const Key('goto.page'),
              controller: _page,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.go,
              onSubmitted: _goToPage,
              style: BkText.body.copyWith(color: theme.text),
              cursorColor: theme.text,
              decoration: InputDecoration(
                hintText: 'Page (1–${widget.pageCount})',
                hintStyle: BkText.body.copyWith(color: theme.dim),
                filled: true,
                fillColor: theme.text.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
