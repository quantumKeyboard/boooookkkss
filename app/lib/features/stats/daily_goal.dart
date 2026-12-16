import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show DayKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_providers.dart' show appDatabaseProvider;
import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// The settings key of the daily goal (plain app setting; the streak keeps its own 5 minute rule).
const dailyGoalSettingsKey = 'stats.dailyGoalMinutes';

const defaultDailyGoalMinutes = 20;
const minDailyGoalMinutes = 5;
const maxDailyGoalMinutes = 240;
const dailyGoalStepMinutes = 5;

/// The daily reading goal in minutes (default 20).
final dailyGoalMinutesProvider = NotifierProvider<DailyGoalNotifier, int>(
  DailyGoalNotifier.new,
);

class DailyGoalNotifier extends Notifier<int> {
  var _touched = false;

  @override
  int build() {
    unawaited(_load());
    return defaultDailyGoalMinutes;
  }

  Future<void> _load() async {
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final saved = int.tryParse(
        await db.settings.get(dailyGoalSettingsKey) ?? '',
      );
      if (saved != null && !_touched && ref.mounted) state = _clamp(saved);
    } on Object {
      // No database (a widget test) or an unreadable value: the default goal.
    }
  }

  int _clamp(int m) => m.clamp(minDailyGoalMinutes, maxDailyGoalMinutes);

  /// Sets the goal, rounded into its range, and saves it.
  void set(int minutes) {
    _touched = true;
    state = _clamp(minutes);
    unawaited(() async {
      try {
        final db = await ref.read(appDatabaseProvider.future);
        await db.settings.put(dailyGoalSettingsKey, '$state');
      } on Object {
        // A goal that cannot be saved is not worth an error.
      }
    }());
  }
}

/// How many of the last [days] days up to and including [today] had at least [goalSeconds] of reading.
int goalDaysIn(Iterable<DayKey> met, DayKey today, int days) {
  final from = today.addDays(1 - days);
  return met.where((d) => d >= from && d <= today).length;
}

/// "Today": reading time against the daily goal, and how often the goal was met lately.
class DailyGoalPanel extends ConsumerWidget {
  const DailyGoalPanel({super.key});

  static const panelKey = Key('stats.today');
  static const barKey = Key('stats.today.bar');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(dailyGoalMinutesProvider);
    final detail = ref.watch(statsDetailProvider);
    final seconds = detail.secondsOn(detail.today);
    final goalSeconds = goal * 60;
    final met = seconds >= goalSeconds;
    final lately = goalDaysIn(
      detail.daysMeeting(goalSeconds),
      detail.today,
      30,
    );
    return StatsPanel(
      key: panelKey,
      title: 'Today',
      caption: met
          ? 'Goal reached'
          : '${formatDuration(Duration(seconds: goalSeconds - seconds))} to go',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatTotal(Duration(seconds: seconds)),
                style: BkText.statNumber.copyWith(
                  color: BkColors.textHi,
                  fontSize: 32,
                ),
              ),
              const SizedBox(width: BkSpacing.s8),
              Text(
                'of $goal min',
                style: BkText.bodySmall.copyWith(color: BkColors.textLo),
              ),
            ],
          ),
          const SizedBox(height: BkSpacing.s12),
          GradientProgressBar(
            key: barKey,
            value: (seconds / goalSeconds).clamp(0.0, 1.0),
            semanticLabel: 'Today against the daily goal',
          ),
          const SizedBox(height: BkSpacing.s12),
          Text(
            'Goal met on $lately of the last 30 days · change it in Settings',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
        ],
      ),
    );
  }
}

/// The stepper of the Settings screen: − 20 min +.
class DailyGoalSetting extends ConsumerWidget {
  const DailyGoalSetting({super.key});

  static const minusKey = Key('settings.goal.minus');
  static const plusKey = Key('settings.goal.plus');
  static const valueKey = Key('settings.goal.value');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(dailyGoalMinutesProvider);
    final notifier = ref.read(dailyGoalMinutesProvider.notifier);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: BkSpacing.s16,
        vertical: BkSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: BkColors.surface,
        borderRadius: BorderRadius.circular(BkRadii.card),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily reading goal',
                  style: BkText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: BkColors.textHi,
                  ),
                ),
                const SizedBox(height: BkSpacing.s4),
                Text(
                  'Shown on the Stats page. The streak still counts a day from 5 minutes.',
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ],
            ),
          ),
          const SizedBox(width: BkSpacing.s12),
          RoundIconButton(
            key: minusKey,
            icon: Icons.remove,
            semanticLabel: 'Shorter goal',
            onPressed: goal <= minDailyGoalMinutes
                ? null
                : () => notifier.set(goal - dailyGoalStepMinutes),
          ),
          SizedBox(
            width: 72,
            child: Text(
              '$goal min',
              key: valueKey,
              textAlign: TextAlign.center,
              style: BkText.body.copyWith(color: BkColors.textHi),
            ),
          ),
          RoundIconButton(
            key: plusKey,
            icon: Icons.add,
            semanticLabel: 'Longer goal',
            onPressed: goal >= maxDailyGoalMinutes
                ? null
                : () => notifier.set(goal + dailyGoalStepMinutes),
          ),
        ],
      ),
    );
  }
}
