import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotations_sheet.dart' show chromeSheetTheme;
import '../common/undo_banner.dart';
import '../reader/reader_providers.dart' show appDatabaseProvider;
import '../reader/toc_sheet.dart' show showReaderSheet;
import 'session_delete.dart';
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
          onDelete: (s) => deleteSessionWithUndo(
            context,
            ref,
            s,
            ref.read(appDatabaseProvider).requireValue.sessions,
            snack: false,
          ),
          onDeleteAll: () => unawaited(
            deleteAllSessions(
              context,
              ref,
              ref.read(appDatabaseProvider).requireValue.sessions,
              bookId,
            ),
          ),
          undoBanner: const UndoBanner(
            text: BkColors.textHi,
            dim: BkColors.textLo,
          ),
        ),
      ),
    );

/// Opens the sheet of the sessions that started on [day] (the Stats heatmap's drill-down), newest first, with the
/// book of each; a row can be deleted with Undo.
Future<void> showDaySessions(BuildContext context, DayKey day) =>
    showReaderSheet<void>(
      context,
      chromeSheetTheme,
      Consumer(
        builder: (context, ref, _) {
          final sessions = ref.watch(daySessionsProvider(day));
          return SessionsSheet(
            theme: chromeSheetTheme,
            title: dayTitle(day),
            sessions: sessions,
            bookTitles: ref.watch(bookNamesProvider),
            onDelete: (s) => deleteSessionWithUndo(
              context,
              ref,
              s,
              ref.read(appDatabaseProvider).requireValue.sessions,
              snack: false,
            ),
            undoBanner: const UndoBanner(
              text: BkColors.textHi,
              dim: BkColors.textLo,
            ),
          );
        },
      ),
    );

/// "Tue 15 Dec 2026".
String dayTitle(DayKey d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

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
  const SessionsSheet({
    super.key,
    required this.theme,
    required this.sessions,
    this.onDelete,
    this.onDeleteAll,
    this.undoBanner,
    this.title = 'Reading sessions',
    this.bookTitles,
  });

  final ReaderTheme theme;

  /// The caps title ("Reading sessions", or the day on the Stats page).
  final String title;

  /// Book names by id: each row then shows its book above the time (the day view lists several books).
  final Map<String, String>? bookTitles;
  final List<ReadingSession> sessions;

  /// A trash button on every row (T726); the host deletes with an undo window.
  final ValueChanged<ReadingSession>? onDelete;

  /// "Delete all sessions of this book" under the list; the host asks first.
  final VoidCallback? onDeleteAll;

  /// An `UndoBanner` for the last delete.
  final Widget? undoBanner;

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
                Expanded(child: SectionCaps(title)),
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
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (bookTitles != null)
                                    Text(
                                      bookTitles![s.bookId] ?? 'Unknown book',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: BkText.body.copyWith(
                                        color: theme.text,
                                      ),
                                    ),
                                  Text(
                                    sessionWhen(s.startedAt),
                                    style: bookTitles == null
                                        ? BkText.body.copyWith(
                                            color: theme.text,
                                          )
                                        : BkText.bodySmall.copyWith(
                                            color: theme.dim,
                                          ),
                                  ),
                                ],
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
                            if (onDelete != null)
                              Semantics(
                                button: true,
                                label: 'Delete session',
                                child: GestureDetector(
                                  key: Key('sessions.delete.${s.id}'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onDelete!(s),
                                  child: SizedBox(
                                    width: 44,
                                    height: 32,
                                    child: Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                      color: theme.dim,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (undoBanner case final banner?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BkSpacing.s24,
                BkSpacing.s8,
                BkSpacing.s24,
                0,
              ),
              child: banner,
            ),
          if (onDeleteAll != null && sessions.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                key: const Key('sessions.deleteAll'),
                behavior: HitTestBehavior.opaque,
                onTap: onDeleteAll,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BkSpacing.s24,
                    vertical: BkSpacing.s12,
                  ),
                  child: Text(
                    'Delete all sessions of this book',
                    style: BkText.label.copyWith(color: theme.dim),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
