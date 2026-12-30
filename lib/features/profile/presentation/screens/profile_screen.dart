import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/audio/audio_providers.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../career/presentation/providers/career_providers.dart';
import '../../../character3d/presentation/character_3d_view.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../reminders/presentation/reminder_settings_row.dart';
import '../../../rewards/application/rewards_controller.dart';
import '../../../streaks/presentation/providers/streak_providers.dart';
import '../../../streaks/presentation/widgets/streak_week_row.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../achievements.dart';
import '../providers/profile_providers.dart';
import '../widgets/achievement_unlock_banner.dart';
import '../widgets/profile_hero.dart';
import '../widgets/profile_stats_grid.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Goes up when a badge has just been unlocked, so the character cheers.
  int _celebrateTick = 0;
  String? _checkedSignature;

  /// Tells the player about badges they have not seen yet (once each).
  void _checkUnlocks(String userId, List<Achievement> items) {
    final unlocked = [
      for (final a in items)
        if (a.unlocked) a,
    ];
    final signature = unlocked.map((a) => a.id).join(',');
    if (signature == _checkedSignature) return;
    _checkedSignature = signature;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final LocalStorageService storage;
      try {
        storage = ref.read(localStorageServiceProvider);
      } catch (_) {
        return; // no storage in this context: skip the announcement
      }
      final key = 'seen_achievements_$userId';
      final seen = (storage.getString(key) ?? '')
          .split(',')
          .where((id) => id.isNotEmpty)
          .toSet();
      final fresh = unlocked.where((a) => !seen.contains(a.id)).toList();
      if (fresh.isEmpty) return;
      storage.setString(key, {...seen, ...unlocked.map((a) => a.id)}.join(','));
      setState(() => _celebrateTick++);
      showAchievementUnlockBanner(
        context,
        achievement: fresh.first,
        headerText: fresh.length == 1
            ? 'ACHIEVEMENT UNLOCKED!'
            : '${fresh.length} ACHIEVEMENTS UNLOCKED!',
        actionLabel: 'CLAIM',
        onTap: () {
          if (mounted) {
            context.push(RouteNames.achievements);
          }
        },
      );
    });
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can log back in any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_logout'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(authControllerProvider.notifier).logout();
    if (mounted) context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final profileAsync = ref.watch(profileControllerProvider);
    final wallet = ref.watch(walletControllerProvider).valueOrNull;
    final streak = ref.watch(streakControllerProvider).valueOrNull;
    final rewards = ref.watch(rewardsProvider);
    final paths = ref.watch(learningPathsProvider).valueOrNull ?? const [];
    final colors = context.themeColors;

    return GameScaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: const [ThemeModeMenu()],
      ),
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: AppSpacing.paddingMd,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Could not load profile.',
                    style: context.appTextStyles.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Retry',
                    onPressed: () => ref.invalidate(profileControllerProvider),
                  ),
                ],
              ),
            ),
          ),
          data: (profile) {
            if (user == null || profile == null) {
              return Center(
                child: Text(
                  'No profile data available.',
                  style: context.appTextStyles.bodyLarge,
                ),
              );
            }

            final currentStreak = streak?.currentStreak ?? 0;
            final activePathId = ref
                .watch(selectedLearningPathControllerProvider)
                .valueOrNull;
            final effectiveSubjectIds = profile.selectedSubjectIds.isNotEmpty
                ? profile.selectedSubjectIds
                : (activePathId != null
                      ? <String>[activePathId]
                      : const <String>[]);
            final career = ref.watch(careerProgressProvider);
            final badges = computeAchievements(
              AchievementInputs(
                gamesPlayed: rewards.processedQuizIds.length,
                streak: currentStreak,
                level: profile.level,
                hasSpun: rewards.lastSpinDate != null,
                careerStepsCompleted: career.completedStepIds.length,
                careerStars: career.totalStars,
              ),
            );
            final unlockedCount = badges.where((a) => a.unlocked).length;
            final unclaimedCount = badges
                .where(
                  (a) =>
                      a.unlocked &&
                      !rewards.processedQuizIds.contains('ach_${a.id}'),
                )
                .length;
            _checkUnlocks(user.id, badges);

            final classLine = [
              if (profile.classLevel != null) 'Class ${profile.classLevel}',
              if (profile.board != null) profile.board!,
            ].join(' - ');

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProfileHero(
                    name: user.displayName,
                    classLine: classLine.isEmpty ? null : classLine,
                    avatarId: profile.avatarId,
                    level: profile.level,
                    xp: profile.xp,
                    nextLevelXp: profile.nextLevelXp,
                    cosmetics: Character3dCosmetics.fromShopIds(
                      avatarId: rewards.equippedAvatar,
                      frameId: rewards.equippedFrame,
                    ),
                    glowColor: colors.primary,
                    celebrateTick: _celebrateTick,
                    onEdit: () => context.push(RouteNames.editProfile),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ProfileStatsGrid(
                    streak: currentStreak,
                    coins: wallet?.coins ?? 0,
                    gems: wallet?.gems ?? 0,
                    subjectCount: effectiveSubjectIds.length,
                    onWallet: () => context.push(RouteNames.wallet),
                    onSubjects: () => _showSubjectsSheet(
                      context,
                      paths: paths,
                      selectedIds: effectiveSubjectIds,
                      profile: profile,
                    ),
                    onStreak: () => showMonthlyStreakSheet(
                      context,
                      currentStreak: currentStreak,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppPressable(
                    key: const Key('profile_streak_card'),
                    onTap: () => showMonthlyStreakSheet(
                      context,
                      currentStreak: currentStreak,
                    ),
                    borderRadius: AppDimensions.radiusCard,
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.lg,
                      ),
                      child: Column(
                        children: [
                          StreakWeekRow(currentStreak: currentStreak),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                currentStreak > 0
                                    ? 'Play today to keep your streak alive'
                                    : 'Play today to start your streak',
                                style: context.appTextStyles.bodyMedium
                                    .copyWith(color: colors.textSecondary),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.calendar_month_rounded,
                                size: 16,
                                color: colors.textSecondary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _NavTile(
                          key: const Key('profile_achievements_tile'),
                          icon: Icons.emoji_events_rounded,
                          title: 'Achievements',
                          subtitle: '$unlockedCount/${badges.length} unlocked',
                          color: AppColors.coinGold,
                          badgeCount: unclaimedCount > 0
                              ? unclaimedCount
                              : null,
                          onTap: () => context.push(RouteNames.achievements),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.ms),
                      Expanded(
                        child: _NavTile(
                          icon: Icons.storefront_rounded,
                          title: 'Shop',
                          subtitle: 'Outfits & frames',
                          color: colors.primary,
                          onTap: () => context.push(RouteNames.shop),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _SettingsCard(email: user.email),
                  const SizedBox(height: AppSpacing.md),
                  AppPressable(
                    onTap: _logout,
                    borderRadius: AppDimensions.radiusCard,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.ms,
                        horizontal: AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: colors.error.withValues(alpha: 0.08),
                        borderRadius: AppDimensions.radiusCard,
                        border: Border.all(
                          color: colors.error.withValues(alpha: 0.30),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.logout_rounded,
                            size: 18,
                            color: colors.error,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Logout',
                            style: context.appTextStyles.labelLarge.copyWith(
                              color: colors.error,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showSubjectsSheet(
    BuildContext context, {
    required List<LearningPath> paths,
    required List<String> selectedIds,
    required dynamic profile,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.themeColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _SubjectsSheet(
        paths: paths,
        initialSelectedIds: selectedIds,
        onSave: (updatedIds) async {
          await ref
              .read(profileControllerProvider.notifier)
              .completeProfileSetup(
                avatarId: profile.avatarId as String,
                classLevel: (profile.classLevel as String?) ?? '',
                board: (profile.board as String?) ?? '',
                selectedSubjectIds: updatedIds,
              );
          if (updatedIds.isNotEmpty) {
            await ref
                .read(selectedLearningPathControllerProvider.notifier)
                .select(updatedIds.first);
          }
          if (sheetContext.mounted) {
            Navigator.of(sheetContext).pop();
          }
        },
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final int? badgeCount;
  final VoidCallback onTap;

  const _NavTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.ms),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: styles.labelLarge.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: styles.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (badgeCount != null)
            Positioned(
              top: -5,
              right: -5,
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.8),
                ),
                child: Text(
                  '$badgeCount',
                  style: styles.labelSmall.copyWith(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The account and the sound switch, in one quiet card.
class _SettingsCard extends ConsumerWidget {
  final String email;

  const _SettingsCard({required this.email});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final soundSettings = ref.watch(soundSettingsControllerProvider);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Settings',
                style: styles.titleMedium.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.alternate_email_rounded,
                  size: 18,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account',
                      style: styles.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: styles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(
            height: AppSpacing.lg,
            color: colors.border.withValues(alpha: 0.35),
          ),
          // A plain row (not a list tile): a list tile inside a coloured card
          // hides its own ink and trips a debug check.
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.volume_up_rounded,
                  color: colors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sound Effects',
                      style: styles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Game audio and interactive feedback',
                      style: styles.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: soundSettings.sfxEnabled,
                activeThumbColor: colors.primary,
                onChanged: (val) {
                  ref
                      .read(soundSettingsControllerProvider.notifier)
                      .toggleSfx(val);
                },
              ),
            ],
          ),
          Divider(
            height: AppSpacing.lg,
            color: colors.border.withValues(alpha: 0.35),
          ),
          const ReminderSettingsRow(),
        ],
      ),
    );
  }
}

class _SubjectsSheet extends StatefulWidget {
  final List<LearningPath> paths;
  final List<String> initialSelectedIds;
  final Future<void> Function(List<String> updatedIds) onSave;

  const _SubjectsSheet({
    required this.paths,
    required this.initialSelectedIds,
    required this.onSave,
  });

  @override
  State<_SubjectsSheet> createState() => _SubjectsSheetState();
}

class _SubjectsSheetState extends State<_SubjectsSheet> {
  late final Set<String> _selected = widget.initialSelectedIds.toSet();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;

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
            Text(
              'Your Subjects',
              style: styles.titleLarge.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              'Select the subjects shown on your profile.',
              style: styles.bodySmall.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.paths.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  'No subjects available right now.',
                  style: styles.bodyMedium.copyWith(color: colors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.paths.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (_, index) {
                    final path = widget.paths[index];
                    final isSelected = _selected.contains(path.id);
                    return AppPressable(
                      onTap: _saving
                          ? null
                          : () {
                              setState(() {
                                if (isSelected) {
                                  _selected.remove(path.id);
                                } else {
                                  _selected.add(path.id);
                                }
                              });
                            },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm + 2,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colors.primary.withValues(alpha: 0.14)
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? colors.primary
                                : colors.borderStrong.withValues(alpha: 0.45),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                path.title,
                                style: styles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: isSelected
                                  ? colors.primary
                                  : colors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: _saving ? 'Saving...' : 'Save Subjects',
              onPressed: _saving || _selected.isEmpty
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      await widget.onSave(_selected.toList());
                    },
            ),
          ],
        ),
      ),
    );
  }
}
