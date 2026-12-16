import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show BookTime;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'book_stats_screen.dart' show openBookStats;
import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// Reading time per book over this month, this year or all time: the top [topCount] books, or all of them.
class TimePerBookPanel extends ConsumerWidget {
  const TimePerBookPanel({super.key});

  static const panelKey = Key('stats.timePerBook');
  static const toggleKey = Key('stats.timePerBook.showAll');
  static const topCount = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(bookRangeProvider);
    final all = ref.watch(timePerBookProvider(range));
    final showAll = ref.watch(showAllBooksProvider);
    final names = ref.watch(bookNamesProvider);
    final shown = showAll ? all : all.take(topCount).toList();
    return StatsPanel(
      key: panelKey,
      title: 'Time per book',
      caption: switch (range) {
        BookRange.month => 'This month',
        BookRange.year => 'This year',
        BookRange.all => 'All time',
      },
      header: SegmentedChips<BookRange>(
        keyPrefix: 'stats.bookrange',
        values: BookRange.values,
        selected: range,
        label: (r) => switch (r) {
          BookRange.month => 'Month',
          BookRange.year => 'Year',
          BookRange.all => 'All time',
        },
        onSelected: ref.read(bookRangeProvider.notifier).choose,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TimeBars(
            rows: _rows(context, shown, names),
            emptyText: range == BookRange.all
                ? 'Nothing read yet'
                : 'Nothing read in this period',
          ),
          if (all.length > topCount)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: toggleKey,
                onPressed: () =>
                    ref.read(showAllBooksProvider.notifier).set(!showAll),
                child: Text(
                  showAll ? 'Show top $topCount' : 'Show all ${all.length}',
                  style: BkText.label.copyWith(color: BkColors.teal),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<TimeBarRow> _rows(
    BuildContext context,
    List<BookTime> books,
    Map<String, String> names,
  ) => [
    for (final b in books)
      TimeBarRow(
        label: names[b.bookId] ?? 'Unknown book',
        value: formatTotal(Duration(seconds: b.activeSeconds)),
        fraction: b.activeSeconds / books.first.activeSeconds,
        onTap: () => openBookStats(context, b.bookId),
      ),
  ];
}
