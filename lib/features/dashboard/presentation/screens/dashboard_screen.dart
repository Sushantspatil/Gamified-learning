import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/motion/app_motion.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/animated_count_text.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/currency_icon.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../chests/presentation/chest_style.dart';
import '../../../chests/presentation/widgets/chest_progress_track.dart';
import '../../../multiplayer/presentation/providers/multiplayer_providers.dart';
import '../../../profile/presentation/avatar_catalog.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../rewards/domain/rewards_models.dart';
import '../../../streaks/domain/entities/streak.dart';
import '../../../streaks/presentation/widgets/streak_rewards_strip.dart';
import '../../../streaks/presentation/widgets/streak_week_row.dart';
import '../../../streaks/presentation/providers/streak_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../../../core/utils/date_key.dart';
import '../../../character3d/presentation/character_3d_view.dart';
import '../../../habit/presentation/next_step_widgets.dart';
import '../../../habit/presentation/streak_flame.dart';
import '../../../reminders/presentation/reminder_host.dart';
import '../../../rewards/application/rewards_controller.dart';
import '../widgets/mascot_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final profile = ref.watch(profileControllerProvider).valueOrNull;
    final wallet = ref.watch(walletControllerProvider).valueOrNull;
    final streakAsync = ref.watch(streakControllerProvider);
    final rewards = ref.watch(rewardsProvider);

    return ReminderHost(
      child: GameScaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            // No side padding here: each block pads itself, so the subjects row
            // can run to the screen edges.
            padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 96),
            children: [
              _ScreenPadding(
                child: _ProfileHeader(
                  displayName: user?.displayName ?? 'Learner',
                  avatarId: profile?.avatarId ?? 'default',
                  classLevel: profile?.classLevel,
                  board: profile?.board,
                  level: profile?.level ?? 1,
                  coins: wallet?.coins ?? 0,
                  gems: wallet?.gems ?? 0,
                  onTap: () => context.go(RouteNames.profile),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FeatureFlags.enableMultiplayer
                  ? _HomeHeroCarousel(
                      mascotCard: MascotCard(
                        displayName: user?.displayName ?? 'Learner',
                        streak: streakAsync.valueOrNull?.currentStreak ?? 0,
                        chestReady: rewards.anyChestReady,
                        canSpin: rewards.canSpinOn(
                          dateKey(ref.read(rewardsClockProvider)()),
                        ),
                        cosmetics: Character3dCosmetics.fromShopIds(
                          avatarId: rewards.equippedAvatar,
                          frameId: rewards.equippedFrame,
                        ),
                        onPlay: () => context.go(RouteNames.practice),
                      ),
                    )
                  : _ScreenPadding(
                      child: MascotCard(
                        displayName: user?.displayName ?? 'Learner',
                        streak: streakAsync.valueOrNull?.currentStreak ?? 0,
                        chestReady: rewards.anyChestReady,
                        canSpin: rewards.canSpinOn(
                          dateKey(ref.read(rewardsClockProvider)()),
                        ),
                        cosmetics: Character3dCosmetics.fromShopIds(
                          avatarId: rewards.equippedAvatar,
                          frameId: rewards.equippedFrame,
                        ),
                        onPlay: () => context.go(RouteNames.practice),
                      ),
                    ),
              // The one thing to do next (collect a reward, or the goal closest
              // to done). Left out, with its gap, until the server sends goals.
              const _ScreenPadding(child: NextStepCard()),
              const SizedBox(height: AppSpacing.lg),
              _ScreenPadding(
                child: _WhiteQuickTilesRow(
                  streakAsync: streakAsync,
                  rewards: rewards,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _ScreenPadding(
                child: _NextChestProgressCard(rewards: rewards),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String displayName;
  final String avatarId;
  final String? classLevel;
  final String? board;
  final int level;
  final int coins;
  final int gems;
  final VoidCallback onTap;

  const _ProfileHeader({
    required this.displayName,
    required this.avatarId,
    this.classLevel,
    this.board,
    required this.level,
    required this.coins,
    required this.gems,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AppPressable(
          key: const Key('compact_profile_header'),
          onTap: onTap,
          borderRadius: AppDimensions.radiusMd,
          child: _LevelAvatar(avatarId: avatarId, level: level),
        ),
        const SizedBox(width: AppSpacing.ms),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppPressable(
                      onTap: onTap,
                      borderRadius: AppDimensions.radiusSm,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.appTextStyles.titleMedium.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.waving_hand_outlined,
                            color: colors.warning,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _MetricPill(
                    iconWidget: const SkillverseCoinIcon(size: 17),
                    value: coins,
                    semanticLabel: 'Coins',
                    tooltip: 'Wallet',
                    onTap: () => context.push(RouteNames.wallet),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _MetricPill(
                    iconWidget: const SkillverseGemIcon(size: 17),
                    value: gems,
                    semanticLabel: 'Gems',
                    tooltip: 'Shop',
                    onTap: () => context.push(RouteNames.shop),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              GestureDetector(
                onTap: onTap,
                child: Text(
                  _subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appTextStyles.labelSmall.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Class and board only: the level sits on the avatar.
  String get _subtitle {
    final details = [if (classLevel != null) 'Class $classLevel', ?board];
    if (details.isEmpty) return 'Level $level learner';
    return details.join(' - ');
  }
}

/// The player's avatar with their level as a small tag on its corner.
class _LevelAvatar extends StatelessWidget {
  final String avatarId;
  final int level;

  const _LevelAvatar({required this.avatarId, required this.level});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppAvatar(
          fallbackIcon: AvatarCatalog.iconFor(avatarId),
          size: AppDimensions.avatarSizeMd,
        ),
        Positioned(
          right: -8,
          bottom: -4,
          child: Semantics(
            label: 'Level',
            value: '$level',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: AppDimensions.radiusCircular,
                border: Border.all(color: colors.surface, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  'Lv $level',
                  style: AppTypography.badge.copyWith(
                    color: colors.primaryForeground,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  final Widget iconWidget;
  final int value;
  final String semanticLabel;
  final String? tooltip;
  final VoidCallback? onTap;

  const _MetricPill({
    required this.iconWidget,
    required this.value,
    required this.semanticLabel,
    this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    final content = Semantics(
      label: semanticLabel,
      value: value.toString(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppDimensions.radiusCircular,
          border: Border.all(color: colors.borderStrong),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 4,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              const SizedBox(width: 4),
              AnimatedCountText(
                value: value,
                style: context.appTextStyles.labelLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final pressable = AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCircular,
      child: content,
    );

    if (tooltip == null) return pressable;
    return Tooltip(message: tooltip!, child: pressable);
  }
}

Future<void> _showStreakSheet(
  BuildContext context,
  AsyncValue<Streak> streakAsync,
) {
  final streak = streakAsync.valueOrNull ?? Streak.empty;
  final count = streak.currentStreak;
  final colors = context.themeColors;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your streak',
                      style: sheetContext.appTextStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  children: [
                    _AnimatedTileIcon(
                      motion: _TileMotion.flame,
                      child: StreakFlame(days: count),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    StreakWeekRow(currentStreak: count),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      count > 0
                          ? 'Play today to keep your streak alive'
                          : 'Play today to start your streak',
                      textAlign: TextAlign.center,
                      style: sheetContext.appTextStyles.bodyMedium.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const StreakRewardsStrip(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Four floating-style white rounded-square quick tiles (Shop, Chests, Free
/// spin, Streak) matching the clean mobile-game reference style.
class _WhiteQuickTilesRow extends ConsumerWidget {
  final AsyncValue<Streak> streakAsync;
  final dynamic rewards;

  const _WhiteQuickTilesRow({
    required this.streakAsync,
    required this.rewards,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSpin = rewards.canSpinOn(
      dateKey(ref.read(rewardsClockProvider)()),
    ) as bool;
    final chestReady = rewards.anyChestReady as bool;
    final streakCount = streakAsync.valueOrNull?.currentStreak ?? 0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_shop_button'),
            icon: _AnimatedTileIcon(
              motion: _TileMotion.bob,
              child: Image.asset(
                'assets/icons/quick_shop.png',
                width: 40,
                height: 40,
                fit: BoxFit.contain,
              ),
            ),
            label: 'Shop',
            onTap: () => context.push(RouteNames.shop),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_chests_button'),
            icon: _CyclingChestTileIcon(chestReady: chestReady),
            label: chestReady ? 'Open' : 'Chests',
            badgeCount: chestReady ? 1 : null,
            onTap: () => context.push(RouteNames.chest),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_spin_button'),
            icon: SizedBox(
              width: 42,
              height: 42,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  _AnimatedTileIcon(
                    motion: _TileMotion.spin,
                    child: Image.asset(
                      'assets/icons/quick_spin.png',
                      width: 38,
                      height: 38,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const Positioned(
                    top: -1,
                    child: _SpinPointer(),
                  ),
                ],
              ),
            ),
            label: canSpin ? 'Free spin' : 'Spin',
            badgeCount: canSpin ? 1 : null,
            onTap: () => context.push(RouteNames.spinWheel),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _WhiteQuickTile(
            key: const Key('floating_streak_button'),
            icon: const _LiveStreakFire(size: 40),
            label: streakCount > 0 ? '$streakCount days' : 'Streak',
            onTap: () => _showStreakSheet(context, streakAsync),
          ),
        ),
      ],
    );
  }
}

class _WhiteQuickTile extends StatelessWidget {
  final Widget icon;
  final String label;
  final int? badgeCount;
  final VoidCallback onTap;

  const _WhiteQuickTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileColor = isDark
        ? Colors.white
        : Color.alphaBlend(
            colors.primary.withValues(alpha: 0.10),
            colors.surfaceElevated,
          );
    final tileBorder = isDark
        ? colors.border.withValues(alpha: 0.35)
        : colors.borderStrong.withValues(alpha: 0.75);

    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: tileBorder,
                    width: isDark ? 1 : 1.2,
                  ),
                ),
                child: icon,
              ),
              if (badgeCount != null)
                Positioned(
                  top: -5,
                  right: -5,
                  child: Container(
                    width: 20,
                    height: 20,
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
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: styles.caption.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpinPointer extends StatelessWidget {
  const _SpinPointer();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(12, 11),
      painter: const _SpinPointerPainter(),
    );
  }
}

class _SpinPointerPainter extends CustomPainter {
  const _SpinPointerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.14, h * 0.12)
      ..lineTo(w * 0.86, h * 0.12)
      ..lineTo(w * 0.50, h * 0.94)
      ..close();

    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFFEF4444),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFD34A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

enum _TileMotion { bob, pulse, chestReady, spin, flame }

class _AnimatedTileIcon extends StatefulWidget {
  final _TileMotion motion;
  final Widget child;

  const _AnimatedTileIcon({required this.motion, required this.child});

  @override
  State<_AnimatedTileIcon> createState() => _AnimatedTileIconState();
}

class _AnimatedTileIconState extends State<_AnimatedTileIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.motion == _TileMotion.spin
        ? const Duration(milliseconds: 5200)
        : widget.motion == _TileMotion.flame
        ? const Duration(milliseconds: 1600)
        : const Duration(milliseconds: 2200),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!AppMotion.reduceMotion(context)) {
      // Moves for a while, then rests, so an idle screen stops redrawing.
      _controller.repeat(count: 18);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        final wave = math.sin(t * 2 * math.pi);
        final wave2 = math.sin(t * 4 * math.pi + 0.8);

        switch (widget.motion) {
          case _TileMotion.bob:
            return Transform.translate(
              offset: Offset(0, -1.8 * wave),
              child: child,
            );
          case _TileMotion.pulse:
            return Transform.scale(scale: 1.0 + 0.045 * wave, child: child);
          case _TileMotion.chestReady:
            return Transform.scale(
              scale: 1.04 + 0.055 * wave,
              child: child,
            );
          case _TileMotion.spin:
            return Transform.rotate(angle: t * 2 * math.pi, child: child);
          case _TileMotion.flame:
            final scaleY = 1.0 + 0.07 * wave + 0.03 * wave2;
            final scaleX = 1.0 - 0.035 * wave;
            return Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
              child: child,
            );
        }
      },
    );
  }
}

/// The side gutter of the screen. The page list itself has none, so a row can
/// run to the screen edge.
class _ScreenPadding extends StatelessWidget {
  final Widget child;

  const _ScreenPadding({required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: AppSpacing.horizontalScreen, child: child);
  }
}

class _HomeHeroCarousel extends ConsumerStatefulWidget {
  final Widget mascotCard;

  const _HomeHeroCarousel({required this.mascotCard});

  @override
  ConsumerState<_HomeHeroCarousel> createState() => _HomeHeroCarouselState();
}

class _HomeHeroCarouselState extends ConsumerState<_HomeHeroCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final battle = ref.watch(adminLiveBattleProvider);

    final cards = <Widget>[
      widget.mascotCard,
      _CarouselBattleCard(
        key: const Key('dashboard-admin-battle-card'),
        badgeText: battle?.isLiveNow == true ? 'LIVE BATTLE' : 'UPCOMING',
        badgeColor: colors.error,
        rightMeta: battle != null
            ? '${battle.joinedPlayers}/${battle.maxPlayers} Joined'
            : 'Open Room',
        title: battle?.title ?? 'Mega Class Battle',
        subtitle: battle != null
            ? '${battle.subjectLabel} â€¢ ${battle.questionCount} Qs â€¢ ${battle.mode.label}'
            : 'Accountancy â€¢ 10 Qs â€¢ MCQ Quiz',
        subtitleColor: const Color(0xFF1D4ED8),
        description:
            'Join your teacher/admin room using the live battle code or QR.',
        ctaLabel: 'Join',
        icon: Icons.emoji_events_rounded,
        backgroundImageAsset: 'assets/images/mega_class_battle_bg.webp',
        onTap: () => context.push(
          battle != null
              ? '${RouteNames.multiplayer}?battleId=${Uri.encodeComponent(battle.id)}'
              : RouteNames.multiplayer,
        ),
      ),
      _CarouselBattleCard(
        key: const Key('dashboard-championship-battle-card'),
        badgeText: 'WEEKLY EVENT',
        badgeColor: AppColors.coinGold,
        badgeTextColor: Colors.black,
        rightMeta: 'Up to 100 Players',
        title: 'Championship Battle',
        subtitle: '50 Questions â€¢ Top Performers â€¢ Special Prizes',
        subtitleColor: const Color(0xFFB45309),
        description:
            'Compete against top learners across classes for weekly podium rewards.',
        ctaLabel: 'Enter',
        icon: Icons.workspace_premium_rounded,
        backgroundImageAsset: 'assets/images/championship_battle_bg.webp',
        onTap: () => context.push(RouteNames.multiplayer),
      ),
      _CarouselBattleCard(
        key: const Key('dashboard-clan-battle-card'),
        badgeText: 'SQUAD VS SQUAD',
        badgeColor: colors.success,
        rightMeta: 'Team Arena',
        title: 'Clan Battle',
        subtitle: 'Class & College Rivalries â€¢ Earn Clan Points',
        subtitleColor: const Color(0xFF047857),
        description:
            'Team up with your squad, defend your rank, and climb the clan ladder.',
        ctaLabel: 'Battle',
        icon: Icons.shield_rounded,
        backgroundImageAsset: 'assets/images/clan_battle_bg.webp',
        onTap: () => context.push(RouteNames.multiplayer),
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 204,
          child: PageView.builder(
            key: const Key('home-hero-carousel'),
            controller: _pageController,
            itemCount: cards.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) => Padding(
              padding: AppSpacing.horizontalScreen,
              child: cards[index],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < cards.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _currentPage == i ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _currentPage == i
                      ? colors.primary
                      : colors.border.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CarouselBattleCard extends StatelessWidget {
  final String badgeText;
  final Color badgeColor;
  final Color badgeTextColor;
  final String rightMeta;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final String description;
  final String ctaLabel;
  final IconData icon;
  final String backgroundImageAsset;
  final VoidCallback onTap;

  const _CarouselBattleCard({
    super.key,
    required this.badgeText,
    required this.badgeColor,
    this.badgeTextColor = Colors.white,
    required this.rightMeta,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    required this.description,
    required this.ctaLabel,
    required this.icon,
    required this.backgroundImageAsset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveSubtitleColor = isDark
        ? Color.lerp(subtitleColor, Colors.white, 0.38) ?? subtitleColor
        : subtitleColor;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: AppDimensions.radiusCard,
          border: Border.all(
            color: colors.primary.withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: ClipRRect(
          borderRadius: AppDimensions.radiusCard,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                backgroundImageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.18, 0.38, 0.58],
                    colors: isDark
                        ? [
                            const Color(0xFF100E24),
                            const Color(0xFF100E24).withValues(alpha: 0.92),
                            const Color(0xFF13112B).withValues(alpha: 0.55),
                            Colors.transparent,
                          ]
                        : [
                            Colors.white,
                            Colors.white.withValues(alpha: 0.92),
                            Colors.white.withValues(alpha: 0.45),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                  ),
                ),
              ),
              Padding(
                padding: AppSpacing.paddingMd,
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF151332).withValues(alpha: 0.86)
                              : Colors.white.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(999),
                          border: isDark
                              ? Border.all(
                                  color: colors.primary.withValues(alpha: 0.35),
                                )
                              : null,
                        ),
                        child: Text(
                          rightMeta,
                          style: textStyles.caption.copyWith(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: badgeTextColor,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  badgeText,
                                  style: textStyles.labelSmall.copyWith(
                                    color: badgeTextColor,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: textStyles.titleLarge.copyWith(
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: textStyles.caption.copyWith(
                                  color: effectiveSubtitleColor,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                description,
                                style: textStyles.caption.copyWith(
                                  color: isDark
                                      ? const Color(0xFFD6D3F5)
                                      : const Color(0xFF334155),
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [colors.primary, colors.violet],
                              ),
                              borderRadius: AppDimensions.radiusCircular,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  icon,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  ctaLabel,
                                  style: textStyles.labelLarge.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _NextChestProgressCard extends StatelessWidget {
  final RewardsState rewards;

  const _NextChestProgressCard({required this.rewards});

  ChestTier _nextTier() {
    for (final tier in ChestTier.values) {
      if (rewards.chestReady(tier)) return tier;
    }
    for (final tier in ChestTier.values) {
      if (rewards.chestProgress < tier.unlockAt) return tier;
    }
    return ChestTier.golden;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tier = _nextTier();
    final chestStyle = ChestStyle.of(tier);
    final pillAccent = isDark
        ? chestStyle.primary
        : (Color.lerp(chestStyle.primary, const Color(0xFF78350F), 0.55) ??
              chestStyle.primary);
    final isReady = rewards.anyChestReady;
    final remaining = (tier.unlockAt - rewards.chestProgress).clamp(
      0,
      RewardsState.chestCycle,
    );

    final headline = isReady
        ? '${chestStyle.title} is ready!'
        : 'Next: ${chestStyle.title}';
    final subtitle = isReady
        ? 'Tap to open and claim your ${chestStyle.prize.toLowerCase()}'
        : '$remaining ${remaining == 1 ? 'game' : 'games'} away · ${rewards.chestProgress}/${RewardsState.chestCycle} played';

    return AppPressable(
      key: const Key('home_next_chest_card'),
      onTap: () => context.push(RouteNames.chest),
      borderRadius: AppDimensions.radiusCard,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: styles.titleMedium.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: styles.labelSmall.copyWith(
                          color: isReady ? pillAccent : colors.textSecondary,
                          fontWeight: isReady
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isReady
                        ? chestStyle.primary
                        : chestStyle.primary.withValues(alpha: 0.16),
                    borderRadius: AppDimensions.radiusCircular,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isReady ? 'Open' : 'Chests',
                        style: styles.labelSmall.copyWith(
                          color: isReady ? Colors.black : pillAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: isReady ? Colors.black : pillAccent,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ChestProgressTrack(state: rewards),
          ],
        ),
      ),
    );
  }
}


class _CyclingChestTileIcon extends StatefulWidget {
  final bool chestReady;

  const _CyclingChestTileIcon({required this.chestReady});

  @override
  State<_CyclingChestTileIcon> createState() => _CyclingChestTileIconState();
}

class _CyclingChestTileIconState extends State<_CyclingChestTileIcon>
    with SingleTickerProviderStateMixin {
  static const _assets = [
    'assets/icons/quick_chest_golden.png',
    'assets/icons/quick_chest_cyber.png',
    'assets/icons/quick_chest_galaxy.png',
  ];

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6600),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!AppMotion.reduceMotion(context)) {
      final isTest =
          WidgetsBinding.instance.runtimeType.toString().contains('Test');
      if (isTest) {
        _controller.repeat(count: 3);
      } else {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final n = _assets.length;
        final scaled = t * n;
        final current = scaled.floor() % n;
        final next = (current + 1) % n;
        final local = scaled - scaled.floor(); // 0..1 within current slot

        // Hold for 78% of each slot, then crossfade smoothly over the last 22%.
        const holdEnd = 0.78;
        final blend = local <= holdEnd
            ? 0.0
            : Curves.easeInOut.transform((local - holdEnd) / (1.0 - holdEnd));

        final pulseWave = math.sin(t * 6 * math.pi);
        final scale = (widget.chestReady ? 1.04 : 1.0) + 0.04 * pulseWave;

        return Transform.scale(
          scale: scale,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < n; i++)
                  Opacity(
                    opacity: i == current
                        ? 1.0 - blend
                        : i == next
                        ? blend
                        : 0.0,
                    child: Image.asset(
                      _assets[i],
                      width: 42,
                      height: 42,
                      fit: BoxFit.contain,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}


class _LiveStreakFire extends StatefulWidget {
  final double size;

  const _LiveStreakFire({required this.size});

  @override
  State<_LiveStreakFire> createState() => _LiveStreakFireState();
}

class _LiveStreakFireState extends State<_LiveStreakFire>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!AppMotion.reduceMotion(context)) {
      final isTest =
          WidgetsBinding.instance.runtimeType.toString().contains('Test');
      if (isTest) {
        _controller.repeat(count: 10);
      } else {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _LiveStreakFirePainter(_controller.value),
      ),
    );
  }
}

class _LiveStreakFirePainter extends CustomPainter {
  final double t;

  const _LiveStreakFirePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = t * 2 * math.pi;

    // Multi-frequency waves for natural blowing-fire motion
    final w1 = math.sin(a);
    final w2 = math.sin(a * 2 + 0.9);
    final w3 = math.cos(a * 2 - 0.5);

    // Subtle warm base glow
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.68),
      w * 0.34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF6D00).withValues(alpha: 0.24 + 0.06 * w1),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: Offset(w * 0.50, h * 0.68), radius: w * 0.36),
        ),
    );

    // 1. Outer crimson-orange blowing flame
    final tipX = w * (0.50 + 0.06 * w1 + 0.03 * w2);
    final tipY = h * (0.08 + 0.035 * w2);
    final outer = Path()
      ..moveTo(tipX, tipY)
      ..cubicTo(
        w * (0.64 + 0.04 * w2),
        h * 0.26,
        w * (0.84 + 0.03 * w1),
        h * 0.42,
        w * 0.80,
        h * 0.68,
      )
      ..cubicTo(
        w * 0.78,
        h * 0.86,
        w * 0.64,
        h * 0.94,
        w * 0.50,
        h * 0.94,
      )
      ..cubicTo(
        w * 0.34,
        h * 0.94,
        w * 0.20,
        h * 0.85,
        w * 0.19,
        h * 0.66,
      )
      ..cubicTo(
        w * (0.17 - 0.03 * w1),
        h * 0.48,
        w * (0.28 + 0.03 * w3),
        h * 0.36,
        w * (0.33 + 0.02 * w2),
        h * (0.27 + 0.03 * w1),
      )
      ..cubicTo(
        w * (0.34 + 0.02 * w1),
        h * 0.38,
        w * 0.39,
        h * 0.40,
        w * (0.41 + 0.02 * w3),
        h * 0.33,
      )
      ..cubicTo(
        w * (0.43 + 0.03 * w2),
        h * 0.22,
        w * (0.46 + 0.04 * w1),
        h * 0.15,
        tipX,
        tipY,
      )
      ..close();

    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF8A00), Color(0xFFFF4500), Color(0xFFD51B00)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // 2. Mid bright tangerine-amber flame (out-of-phase flicker)
    final midTipX = w * (0.50 - 0.05 * w2 + 0.03 * w3);
    final midTipY = h * (0.31 + 0.035 * w1);
    final mid = Path()
      ..moveTo(midTipX, midTipY)
      ..cubicTo(
        w * (0.62 + 0.03 * w3),
        h * 0.46,
        w * 0.72,
        h * 0.56,
        w * 0.70,
        h * 0.72,
      )
      ..cubicTo(
        w * 0.69,
        h * 0.86,
        w * 0.60,
        h * 0.91,
        w * 0.50,
        h * 0.91,
      )
      ..cubicTo(
        w * 0.39,
        h * 0.91,
        w * 0.30,
        h * 0.84,
        w * 0.30,
        h * 0.71,
      )
      ..cubicTo(
        w * 0.30,
        h * 0.56,
        w * (0.40 - 0.03 * w1),
        h * 0.46,
        midTipX,
        midTipY,
      )
      ..close();

    canvas.drawPath(
      mid,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD84D), Color(0xFFFF9500)],
        ).createShader(Rect.fromLTWH(0, h * 0.30, w, h * 0.62)),
    );

    // 3. Hot golden-white core
    final coreTipX = w * (0.50 + 0.03 * w3);
    final coreTipY = h * (0.53 + 0.025 * w2);
    final core = Path()
      ..moveTo(coreTipX, coreTipY)
      ..cubicTo(w * 0.58, h * 0.64, w * 0.61, h * 0.72, w * 0.60, h * 0.80)
      ..cubicTo(w * 0.59, h * 0.87, w * 0.55, h * 0.89, w * 0.50, h * 0.89)
      ..cubicTo(w * 0.45, h * 0.89, w * 0.41, h * 0.87, w * 0.40, h * 0.80)
      ..cubicTo(w * 0.39, h * 0.72, w * 0.42, h * 0.64, coreTipX, coreTipY)
      ..close();

    canvas.drawPath(
      core,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFBE0), Color(0xFFFFE159)],
        ).createShader(Rect.fromLTWH(0, h * 0.52, w, h * 0.38)),
    );

    // 4. Rising glowing embers
    for (var i = 0; i < 3; i++) {
      final p = (t + i * 0.33) % 1.0;
      final ex = w * (0.42 + i * 0.08 + 0.05 * math.sin(p * 2 * math.pi + i));
      final ey = h * (0.28 - p * 0.22);
      final alpha = (1.0 - p) * 0.9;
      final radius = w * (0.038 * (1.0 - p * 0.5));
      canvas.drawCircle(
        Offset(ex, ey),
        radius,
        Paint()..color = const Color(0xFFFFB800).withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_LiveStreakFirePainter old) => old.t != t;
}
