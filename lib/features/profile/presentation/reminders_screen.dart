import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/settings.dart';
import '../../coach/providers/coach_provider.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/profile_provider.dart';

/// Reminder settings. Every change rewrites the whole local schedule, so what
/// is on screen is always exactly what is scheduled on the device.
class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  bool _saving = false;

  Future<void> _apply() async {
    setState(() => _saving = true);
    final line = await ref.read(coachOneShotProvider).dailyLine();
    await ref.read(notificationServiceProvider).rescheduleAll(
          prefs: ref.read(reminderPrefsProvider),
          routines: ref.read(routinesProvider),
          motivationLine: line,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reminders rescheduled')),
    );
  }

  void _update(ReminderPrefs Function(ReminderPrefs) mutate) {
    ref.read(reminderPrefsProvider.notifier).update(mutate);
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(reminderPrefsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 120),
        children: [
          GdCard(
            accent: AppColors.volt,
            child: Row(
              children: [
                Icon(Icons.notifications_active_rounded, color: AppColors.voltInk),
                Gap.w12,
                Expanded(
                  child: Text(
                    'Reminders are scheduled on this device. Change anything below, '
                    'then hit Apply to rewrite the schedule.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          Gap.h24,

          const GdSectionHeader(title: 'Training'),
          _Toggle(
            title: 'Workout reminder',
            subtitle: 'On the days your routines are scheduled',
            value: p.workoutEnabled,
            onChanged: (v) => _update((x) => x.copyWith(workoutEnabled: v)),
          ),
          if (p.workoutEnabled)
            _HourRow(
              label: 'Time',
              hour: p.workoutHour,
              onChanged: (h) => _update((x) => x.copyWith(workoutHour: h)),
            ),
          _Toggle(
            title: 'Streak guard',
            subtitle: 'A 9pm nudge when the day is still empty',
            value: p.streakGuardEnabled,
            onChanged: (v) => _update((x) => x.copyWith(streakGuardEnabled: v)),
          ),
          Gap.h24,

          const GdSectionHeader(title: 'Nutrition'),
          _Toggle(
            title: 'Meal reminders',
            subtitle: 'Breakfast, lunch and dinner',
            value: p.mealsEnabled,
            onChanged: (v) => _update((x) => x.copyWith(mealsEnabled: v)),
          ),
          if (p.mealsEnabled) ...[
            _HourRow(
              label: 'Breakfast',
              hour: p.breakfastHour,
              onChanged: (h) => _update((x) => x.copyWith(breakfastHour: h)),
            ),
            _HourRow(
              label: 'Lunch',
              hour: p.lunchHour,
              onChanged: (h) => _update((x) => x.copyWith(lunchHour: h)),
            ),
            _HourRow(
              label: 'Dinner',
              hour: p.dinnerHour,
              onChanged: (h) => _update((x) => x.copyWith(dinnerHour: h)),
            ),
          ],
          _Toggle(
            title: 'Water reminders',
            subtitle: 'Every ${p.waterEveryHours}h between '
                '${_fmtHour(p.waterStartHour)} and ${_fmtHour(p.waterEndHour)}',
            value: p.waterEnabled,
            onChanged: (v) => _update((x) => x.copyWith(waterEnabled: v)),
          ),
          if (p.waterEnabled)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md),
              child: Row(
                children: [
                  Text('EVERY', style: AppType.overline()),
                  Expanded(
                    child: Slider(
                      value: p.waterEveryHours.toDouble(),
                      min: 1,
                      max: 6,
                      divisions: 5,
                      label: '${p.waterEveryHours}h',
                      onChanged: (v) =>
                          _update((x) => x.copyWith(waterEveryHours: v.round())),
                    ),
                  ),
                  Text('${p.waterEveryHours}h',
                      style: AppType.body(13, w: FontWeight.w800, c: AppColors.aquaInk)),
                ],
              ),
            ),
          Gap.h24,

          const GdSectionHeader(title: 'Progress & motivation'),
          _Toggle(
            title: 'Daily motivation',
            subtitle: 'One line every morning, written from your numbers',
            value: p.motivationEnabled,
            onChanged: (v) => _update((x) => x.copyWith(motivationEnabled: v)),
          ),
          if (p.motivationEnabled)
            _HourRow(
              label: 'Time',
              hour: p.motivationHour,
              onChanged: (h) => _update((x) => x.copyWith(motivationHour: h)),
            ),
          _Toggle(
            title: 'Weekly weigh-in',
            subtitle: 'Every ${Dates.weekdayLabel(p.weighInWeekday)} at '
                '${_fmtHour(p.weighInHour)}',
            value: p.weighInEnabled,
            onChanged: (v) => _update((x) => x.copyWith(weighInEnabled: v)),
          ),
          if (p.weighInEnabled)
            Padding(
              padding: const EdgeInsets.all(Gap.md),
              child: Row(
                children: [
                  for (var d = DateTime.monday; d <= DateTime.sunday; d++) ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _update((x) => x.copyWith(weighInWeekday: d)),
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.weighInWeekday == d
                                ? AppColors.aqua.withValues(alpha: 0.18)
                                : AppColors.surface,
                            border: Border.all(
                              color: p.weighInWeekday == d
                                  ? AppColors.aqua
                                  : AppColors.stroke,
                            ),
                            borderRadius: Radii.rSm,
                          ),
                          child: Text(
                            Dates.weekdayShort(d),
                            style: AppType.body(12,
                                w: FontWeight.w800,
                                c: p.weighInWeekday == d
                                    ? AppColors.aqua
                                    : AppColors.textLow),
                          ),
                        ),
                      ),
                    ),
                    if (d != DateTime.sunday) Gap.w4,
                  ],
                ],
              ),
            ),
          _Toggle(
            title: 'Arena alerts',
            subtitle: 'When someone passes you in a room',
            value: p.arenaEnabled,
            onChanged: (v) => _update((x) => x.copyWith(arenaEnabled: v)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: GdButton(
            label: 'Apply schedule',
            icon: Icons.event_repeat_rounded,
            expanded: true,
            loading: _saving,
            onPressed: _apply,
          ),
        ),
      ),
    );
  }

  static String _fmtHour(int hour) {
    final suffix = hour < 12 ? 'am' : 'pm';
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h$suffix';
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: GdCard(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: value,
          onChanged: onChanged,
          title: Text(title, style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ),
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.label, required this.hour, required this.onChanged});

  final String label;
  final int hour;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.md),
      child: Row(
        children: [
          SizedBox(width: 76, child: Text(label.toUpperCase(), style: AppType.overline())),
          Expanded(
            child: Slider(
              value: hour.toDouble(),
              min: 4,
              max: 23,
              divisions: 19,
              label: _RemindersScreenState._fmtHour(hour),
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              _RemindersScreenState._fmtHour(hour),
              textAlign: TextAlign.end,
              style: AppType.body(13, w: FontWeight.w800, c: AppColors.voltInk),
            ),
          ),
        ],
      ),
    );
  }
}
