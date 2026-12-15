import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotations_sheet.dart' show chromeSheetTheme;
import '../reader/toc_sheet.dart' show showReaderSheet;
import 'stats_format.dart';
import 'stats_providers.dart';

/// Opens the sheet of a book's reading sessions (book detail's "Reading sessions ›").
Future<void> showBookSessions(BuildContext context, String bookId) =>
    showReaderSheet<void>(
      context,
      chromeSheetTheme,
      Consumer(
        builder: (context, ref, _) => SessionsSheet(
          theme: chromeSheetTheme,
          sessions: ref.watch(bookSessionsProvider(bookId)).value ?? const [],
        ),
      ),
    );

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

/// "Tue 15 Dec, 21:40" in the viewer's time zone.
String sessionWhen(DateTime startedAt) {
  final t = startedAt.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${_weekdays[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}, '
      '${two(t.hour)}:${two(t.minute)}';
}

/// Pages read in standard pages: one decimal under 10, whole above; null when nothing was measured.
String? sessionPages(int charsRead) {
  if (charsRead <= 0) return null;
  final pages = charsRead / standardPageChars;
  final text = pages < 10 ? pages.toStringAsFixed(1) : '${pages.round()}';
  return '$text ${text == '1.0' ? 'page' : 'pages'}';
}

/// The sessions of one book, newest first, with the total on top.
class SessionsSheet extends StatelessWidget {
  const SessionsSheet({super.key, required this.theme, required this.sessions});

  final ReaderTheme theme;
  final List<ReadingSession> sessions;

  @override
  Widget build(BuildContext context) {
    final total = Duration(
      seconds: sessions.fold<int>(0, (n, s) => n + s.activeSeconds),
    );
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        0,
        BkSpacing.s24,
        0,
        BkSpacing.s8 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
            child: Row(
              children: [
                const Expanded(child: SectionCaps('Reading sessions')),
                Text(
                  sessions.isEmpty
                      ? ''
                      : '${formatDuration(total)} · ${sessions.length} '
                            'session${sessions.length == 1 ? '' : 's'}',
                  key: const Key('sessions.total'),
                  style: BkText.bodySmall.copyWith(color: theme.dim),
                ),
              ],
            ),
          ),
          const SizedBox(height: BkSpacing.s12),
          Flexible(
            child: sessions.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(BkSpacing.s24),
                    child: Text(
                      'No sessions yet',
                      key: const Key('sessions.empty'),
                      textAlign: TextAlign.center,
                      style: BkText.bodySmall.copyWith(color: theme.dim),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: BkSpacing.s24,
                    ),
                    itemCount: sessions.length,
                    itemBuilder: (context, i) {
                      final s = sessions[i];
                      final pages = sessionPages(s.charsRead);
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: BkSpacing.s12,
                        ),
                        child: Row(
                          key: Key('sessions.row.${s.id}'),
                          children: [
                            Expanded(
                              child: Text(
                                sessionWhen(s.startedAt),
                                style: BkText.body.copyWith(color: theme.text),
                              ),
                            ),
                            Text(
                              [
                                formatDuration(
                                  Duration(seconds: s.activeSeconds),
                                ),
                                ?pages,
                              ].join(' · '),
                              style: BkText.bodySmall.copyWith(
                                color: theme.dim,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
