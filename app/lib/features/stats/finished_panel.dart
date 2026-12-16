import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart'
    show LibraryEntry, MonthCount, finishedAt, finishedPerMonth;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../detail/book_detail_screen.dart' show openBookDetail;
import '../library/library_providers.dart' show libraryEntriesProvider;
import '../library/library_cover.dart' show coverImageProvider;
import 'session_recorder.dart' show clockProvider;
import 'stats_format.dart';
import 'stats_panel.dart';

/// A finished book of the library and when it counts as finished (see `finishedAt`).
typedef FinishedBook = ({LibraryEntry entry, DateTime at});

/// The books of the library at or past 98 %, newest first.
final finishedBooksProvider = Provider<List<FinishedBook>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  final list = <FinishedBook>[
    for (final e in entries)
      if (finishedAt(
            percent: e.percent,
            lastReadAt: e.lastReadAt,
            addedAt: e.book.addedAt,
          )
          case final at?)
        (entry: e, at: at),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return list;
});

/// Books finished per month for a year, and a strip of this year's covers.
class FinishedPanel extends ConsumerWidget {
  const FinishedPanel({super.key});

  static const panelKey = Key('stats.finishedTimeline');
  static const stripKey = Key('stats.finishedStrip');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = ref.watch(finishedBooksProvider);
    final now = ref.watch(clockProvider)();
    final months = finishedPerMonth([for (final f in finished) f.at], now, 12);
    final thisYear = [
      for (final f in finished)
        if (f.at.year == now.year) f,
    ];
    final top = months.fold<int>(0, (m, c) => c.count > m ? c.count : m);
    return StatsPanel(
      key: panelKey,
      title: 'Finished',
      caption: finished.isEmpty
          ? 'No finished books yet'
          : '${thisYear.length} in ${now.year}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BarChart(
            bars: [for (final m in months) _bar(m)],
            height: 100,
            topLabel: top == 0 ? null : '$top',
            maxValue: top < 3
                ? 3
                : null, // one book should not look like a full chart
            semanticLabel: 'Books finished per month',
            emptyText: 'Nothing finished in the last 12 months',
          ),
          if (thisYear.isNotEmpty) ...[
            const SizedBox(height: BkSpacing.s16),
            SizedBox(
              key: stripKey,
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: thisYear.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: BkSpacing.s12),
                itemBuilder: (context, i) {
                  final e = thisYear[i].entry;
                  return SizedBox(
                    width: 72,
                    child: CoverCard(
                      title: e.book.title ?? 'Untitled',
                      image: ref.watch(coverImageProvider(e.book.coverPath)),
                      onTap: () => openBookDetail(context, e.book.id),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  BarChartBar _bar(MonthCount m) => BarChartBar(
    label: monthsShort[m.month - 1].substring(0, 1),
    value: m.count.toDouble(),
    tooltip:
        '${monthsShort[m.month - 1]} ${m.year} · '
        '${m.count == 0
            ? 'none finished'
            : m.count == 1
            ? '1 book'
            : '${m.count} books'}',
  );
}
