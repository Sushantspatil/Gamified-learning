import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/live_streak_fire.dart';

/// Monday to Sunday as seven circles: completed streak days show the glowing
/// live fire icon and today is ringed.
class StreakWeekRow extends StatelessWidget {
  final int currentStreak;

  const StreakWeekRow({super.key, required this.currentStreak});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var index = 0; index < 7; index++)
          _StreakDayMarker(index: index, currentStreak: currentStreak),
      ],
    );
  }
}

class _StreakDayMarker extends StatelessWidget {
  final int index;
  final int currentStreak;

  const _StreakDayMarker({required this.index, required this.currentStreak});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final weekdayIndex = DateTime.now().weekday - 1;
    final daysFromToday = weekdayIndex - index;
    final isToday = index == weekdayIndex;
    final isCompleted = daysFromToday >= 0 && daysFromToday < currentStreak;
    final labels = const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final accent = AppColors.streakFire;
    final borderColor = isToday
        ? accent
        : isCompleted
        ? accent.withValues(alpha: 0.55)
        : colors.borderStrong;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 42,
          height: 42,
          child: isCompleted
              ? const Center(child: LiveStreakFire(size: 34, lit: true))
              : isToday
              ? Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceElevated,
                    border: Border.all(color: accent, width: 2),
                  ),
                  child: const Center(
                    child: LiveStreakFire(size: 24, lit: false),
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceElevated,
                    border: Border.all(color: borderColor, width: 1),
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          labels[index],
          style: context.appTextStyles.labelLarge.copyWith(
            fontSize: 13,
            color: isToday ? colors.textPrimary : colors.textMuted,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Opens a monthly streak calendar bottom sheet showing the player's current
/// streak count and every active streak day lit with the glowing fire icon.
Future<void> showMonthlyStreakSheet(
  BuildContext context, {
  required int currentStreak,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.themeColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _MonthlyStreakSheet(currentStreak: currentStreak),
  );
}

class _MonthlyStreakSheet extends StatefulWidget {
  final int currentStreak;

  const _MonthlyStreakSheet({required this.currentStreak});

  @override
  State<_MonthlyStreakSheet> createState() => _MonthlyStreakSheetState();
}

class _MonthlyStreakSheetState extends State<_MonthlyStreakSheet> {
  late DateTime _displayedMonth;

  static const _monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
  }

  bool _isStreakDay(DateTime day) {
    if (widget.currentStreak <= 0) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    return diff >= 0 && diff < widget.currentStreak;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final firstOfMonth = DateTime(_displayedMonth.year, _displayedMonth.month);
    final daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final leadingEmpty = firstOfMonth.weekday - 1; // Monday = 0
    final totalCells = leadingEmpty + daysInMonth;
    final monthLabel =
        '${_monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}';
    final canGoNext =
        _displayedMonth.year < now.year ||
        (_displayedMonth.year == now.year && _displayedMonth.month < now.month);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.streakFire.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.streakFire.withValues(alpha: 0.38),
                ),
              ),
              child: Row(
                children: [
                  LiveStreakFire(
                    size: 46,
                    lit: widget.currentStreak > 0,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.currentStreak} Day Streak',
                          style: styles.titleLarge.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          widget.currentStreak > 0
                              ? 'Keep playing daily to grow your fire!'
                              : 'Complete a quiz today to start your streak.',
                          style: styles.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      _displayedMonth = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month - 1,
                      );
                    });
                  },
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    monthLabel,
                    textAlign: TextAlign.center,
                    style: styles.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: canGoNext
                      ? () {
                          setState(() {
                            _displayedMonth = DateTime(
                              _displayedMonth.year,
                              _displayedMonth.month + 1,
                            );
                          });
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                for (final label in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: styles.caption.copyWith(
                        color: colors.textMuted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemCount: totalCells,
              itemBuilder: (_, index) {
                if (index < leadingEmpty) return const SizedBox.shrink();
                final dayNumber = index - leadingEmpty + 1;
                final date = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  dayNumber,
                );
                final isToday = date == today;
                final lit = _isStreakDay(date);

                return lit
                    ? const Center(child: LiveStreakFire(size: 32, lit: true))
                    : Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.surfaceElevated,
                          border: Border.all(
                            color: isToday
                                ? AppColors.streakFire
                                : colors.borderStrong.withValues(alpha: 0.35),
                            width: isToday ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$dayNumber',
                            style: styles.labelLarge.copyWith(
                              fontSize: 13,
                              color: isToday
                                  ? colors.textPrimary
                                  : colors.textSecondary,
                              fontWeight: isToday
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      );
              },
            ),
          ],
        ),
      ),
    );
  }
}
