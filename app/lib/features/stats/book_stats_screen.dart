import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show LibraryEntry, standardPageChars;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/destinations.dart';
import '../../shell/form_factor.dart';
import '../library/library_providers.dart' show libraryEntriesProvider;
import '../reader/reader_providers.dart' show bookProgressProvider;
import 'reading_time_panel.dart';
import 'sessions_sheet.dart' show showBookSessions;
import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// Route of the stats page of [bookId].
String bookStatsRoute(String bookId) => '/book/$bookId/stats';
const bookStatsRoutePattern = '/book/:bookId/stats';

/// Opens the stats page of [bookId].
void openBookStats(BuildContext context, String bookId) =>
    context.push(bookStatsRoute(bookId));

/// Everything the Stats page knows about one book: progress and the finishing estimate, totals, the first and last
/// read, its pace, and a reading-time chart of its own sessions.
class BookStatsScreen extends ConsumerWidget {
  const BookStatsScreen({super.key, required this.bookId});

  final String bookId;

  static const backKey = Key('bookstats.back');
  static const progressKey = Key('bookstats.progress');
  static const timeKey = Key('bookstats.time');
  static const sessionsKey = Key('bookstats.sessions');
  static const averageKey = Key('bookstats.average');
  static const paceKey = Key('bookstats.pace');
  static const firstKey = Key('bookstats.first');
  static const lastKey = Key('bookstats.last');
  static const sessionsLinkKey = Key('bookstats.sessionsLink');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final gutter = phone ? BkSpacing.phoneGutter : BkSpacing.desktopGutter;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final detail = ref.watch(bookStatsDetailProvider(bookId));
    final rec = detail.records;
    final title =
        [
          for (final e
              in ref.watch(libraryEntriesProvider).value ??
                  const <LibraryEntry>[])
            if (e.book.id == bookId) e.book.title ?? 'Untitled',
        ].firstOrNull ??
        ref.watch(allBookTitlesProvider).value?[bookId] ??
        'Unknown book';
    final percent = ref.watch(bookProgressProvider(bookId)).value?.percent ?? 0;
    final pct = (percent * 100).clamp(0, 100).round();
    final remaining = ref.watch(bookRemainingProvider(bookId));
    final pace = rec.totalSeconds == 0 || rec.totalChars == 0
        ? null
        : (rec.totalChars / standardPageChars) / (rec.totalSeconds / 3600);

    return Material(
      color: BkColors.ink,
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, BkSpacing.s8, gutter, 0),
              child: Row(
                children: [
                  RoundIconButton(
                    key: backKey,
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back',
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppDestination.stats.path);
                      }
                    },
                  ),
                  const SizedBox(width: BkSpacing.s12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.display.copyWith(
                        fontSize: 22,
                        color: BkColors.textHi,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  BkSpacing.s16,
                  gutter + 4, // the tiles' offset shadow
                  bottom + BkSpacing.s24,
                ),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StatsPanel(
                          key: progressKey,
                          title: 'Progress',
                          caption: '$pct %',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              GradientProgressBar(
                                value: percent.clamp(0.0, 1.0),
                                semanticLabel: 'Progress of this book',
                              ),
                              const SizedBox(height: BkSpacing.s12),
                              Text(
                                remaining != null
                                    ? remainingCaption(
                                        remaining.time,
                                        remaining.sessions,
                                      )
                                    : rec.sessions == 0
                                    ? 'Reading time appears after your first sessions'
                                    : '$pct % read',
                                style: BkText.bodySmall.copyWith(
                                  color: BkColors.textLo,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: BkSpacing.s16),
                        StatsTileGrid(
                          columns: phone ? 2 : 3,
                          tiles: [
                            StatTile(
                              key: timeKey,
                              value: formatTotal(
                                Duration(seconds: rec.totalSeconds),
                              ),
                              label: 'Time read',
                              caption: '${rec.activeDays} days',
                            ),
                            StatTile(
                              key: sessionsKey,
                              value: formatCount(rec.sessions),
                              label: 'Sessions',
                              caption:
                                  'Longest ${formatTotal(Duration(seconds: rec.longestSessionSeconds))}',
                            ),
                            StatTile(
                              key: averageKey,
                              value: formatTotal(
                                Duration(seconds: rec.averageSessionSeconds),
                              ),
                              label: 'Average session',
                              caption: 'Active time',
                            ),
                            StatTile(
                              key: paceKey,
                              value: pace == null ? '—' : formatPace(pace),
                              label: 'Pages per hour',
                              caption: 'This book',
                            ),
                            StatTile(
                              key: firstKey,
                              value: rec.firstReadAt == null
                                  ? '—'
                                  : shortDate(rec.firstReadAt!),
                              label: 'First read',
                              caption: rec.firstReadAt?.year.toString(),
                            ),
                            StatTile(
                              key: lastKey,
                              value: rec.lastReadAt == null
                                  ? '—'
                                  : shortDate(rec.lastReadAt!),
                              label: 'Last read',
                              caption: rec.lastReadAt?.year.toString(),
                            ),
                          ],
                        ),
                        const SizedBox(height: BkSpacing.s16),
                        ReadingTimePanel(bookId: bookId),
                        const SizedBox(height: BkSpacing.s16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: sessionsLinkKey,
                            onPressed: () =>
                                unawaited(showBookSessions(context, bookId)),
                            child: Text(
                              'Reading sessions ›',
                              style: BkText.body.copyWith(color: BkColors.teal),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
