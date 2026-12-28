import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../../../character3d/presentation/character_3d_view.dart';
import '../../../character3d/presentation/character_glow.dart';
import '../../../character3d/presentation/equipped_cosmetics.dart';
import '../../../profile/presentation/providers/profile_providers.dart';

class HowToPlayTutorialScreen extends ConsumerStatefulWidget {
  const HowToPlayTutorialScreen({super.key});

  @override
  ConsumerState<HowToPlayTutorialScreen> createState() =>
      _HowToPlayTutorialScreenState();
}

class _HowToPlayTutorialScreenState
    extends ConsumerState<HowToPlayTutorialScreen> {
  final _pageController = PageController();
  final _guide = Character3dController();
  int _index = 0;
  String? _completingAction;

  /// What the guide does on each slide (the same order as [_slides]).
  static const _guideActions = [
    Character3dAction.wave, // Learn at your pace
    Character3dAction.lookAround, // Play & practice
    Character3dAction.think, // Use power-ups
    Character3dAction.cheer, // Earn rewards
    Character3dAction.clap, // Compete & grow
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _guide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final guideSize = compact ? 136.0 : 190.0;
    final isCompleting =
        _completingAction != null ||
        ref.watch(profileControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('How to Play'),
        actions: const [ThemeModeMenu()],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                children: [
                  AppProgressBar(
                    value: (_index + 1) / _slides.length,
                    height: 7,
                    semanticLabel: 'Tutorial progress',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Text(
                        'Step ${_index + 1} of ${_slides.length}',
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          for (var i = 0; i < _slides.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.only(left: 4),
                              width: _index == i ? 16 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _index == i
                                    ? _slides[_index].color(colors)
                                    : colors.border,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // The guide stays above the slides and reacts to each one. If 3D is
            // not available the space is given back to the slides.
            ValueListenableBuilder<Character3dStatus>(
              valueListenable: _guide.status,
              builder: (context, status, _) {
                if (status == Character3dStatus.unavailable) {
                  return const SizedBox.shrink();
                }
                return CharacterGlow(
                  strength: 1.5,
                  child: Character3dView(
                    key: const Key('tutorial_guide'),
                    width: guideSize,
                    height: guideSize,
                    state: Character3dState.idle,
                    controller: _guide,
                    initialAction: _guideActions.first,
                    cosmetics: equippedCosmetics(context),
                    placeholder: Character3dPoster(height: guideSize),
                    fallback: const SizedBox.shrink(),
                  ),
                );
              },
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  _guide.play(
                    _guideActions[index.clamp(0, _guideActions.length - 1)],
                  );
                },
                itemBuilder: (context, index) => _TutorialSlideCard(
                  slide: _slides[index],
                  stepNumber: index + 1,
                ),
              ),
            ),
            Padding(
              padding: AppSpacing.paddingMd,
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Skip',
                      variant: AppButtonVariant.text,
                      isLoading: _completingAction == 'skip',
                      onPressed: isCompleting ? null : () => _finish('skip'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: _isLast ? 'Start Learning' : 'Next',
                      isLoading: _completingAction == 'start',
                      onPressed: isCompleting
                          ? null
                          : (_isLast ? () => _finish('start') : _next),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _isLast => _index == _slides.length - 1;

  void _next() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish(String source) async {
    if (_completingAction != null) return;
    setState(() => _completingAction = source);
    try {
      await ref.read(profileControllerProvider.notifier).completeTutorial();
      if (mounted) context.go(RouteNames.dashboard);
    } finally {
      if (mounted) setState(() => _completingAction = null);
    }
  }
}

class _TutorialSlideCard extends StatelessWidget {
  final _TutorialSlide slide;
  final int stepNumber;

  const _TutorialSlideCard({
    required this.slide,
    required this.stepNumber,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final styles = context.appTextStyles;
    final accent = slide.color(colors);
    final compact = MediaQuery.sizeOf(context).height < 700;
    final bannerHeight = compact ? 96.0 : 136.0;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: AppSpacing.horizontalMd,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: AppDimensions.radiusCard,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.16),
                      colors.surfaceElevated,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: AppDimensions.radiusCard,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.42),
                    width: 1.3,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: AppDimensions.radiusCard,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: bannerHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.0, 0.58, 0.86, 1.0],
                                colors: [
                                  Colors.white,
                                  Colors.white,
                                  Color(0x66FFFFFF),
                                  Color(0x00FFFFFF),
                                ],
                              ).createShader(bounds),
                              blendMode: BlendMode.dstIn,
                              child: Image.asset(
                                slide.imageAsset,
                                fit: BoxFit.cover,
                                alignment: slide.imageAlignment,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                            Positioned(
                              left: AppSpacing.md,
                              bottom: AppSpacing.sm,
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          accent,
                                          accent.withValues(alpha: 0.72),
                                        ],
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        width: 1.4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.4),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      slide.icon,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surface.withValues(
                                        alpha: 0.88,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Text(
                                      '0$stepNumber · ${slide.tag}',
                                      style: styles.labelSmall.copyWith(
                                        color: accent,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              slide.title,
                              style: styles.headingMedium.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              slide.description,
                              style: styles.bodyMedium.copyWith(
                                color: colors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            if (slide.highlights.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              LayoutBuilder(
                                builder: (context, gridConstraints) {
                                  final tileWidth =
                                      (gridConstraints.maxWidth -
                                          AppSpacing.sm) /
                                      2;
                                  return Wrap(
                                    spacing: AppSpacing.sm,
                                    runSpacing: AppSpacing.sm,
                                    children: [
                                      for (final item in slide.highlights)
                                        SizedBox(
                                          width: tileWidth,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.sm + 2,
                                              vertical: AppSpacing.sm + 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: colors.surface.withValues(
                                                alpha: 0.85,
                                              ),
                                              borderRadius:
                                                  AppDimensions.radiusMd,
                                              border: Border.all(
                                                color: accent.withValues(
                                                  alpha: 0.25,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 28,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    color: accent.withValues(
                                                      alpha: 0.16,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Icon(
                                                    item.icon,
                                                    size: 16,
                                                    color: accent,
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: AppSpacing.xs + 2,
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    item.label,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: styles.labelSmall
                                                        .copyWith(
                                                          color: colors
                                                              .textPrimary,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TutorialHighlight {
  final String label;
  final IconData icon;

  const _TutorialHighlight(this.label, this.icon);
}

class _TutorialSlide {
  final String tag;
  final String title;
  final String description;
  final String imageAsset;
  final Alignment imageAlignment;
  final IconData icon;
  final Color Function(AppThemeColors colors) color;
  final List<_TutorialHighlight> highlights;

  const _TutorialSlide({
    required this.tag,
    required this.title,
    required this.description,
    required this.imageAsset,
    this.imageAlignment = Alignment.center,
    required this.icon,
    required this.color,
    this.highlights = const [],
  });
}

final _slides = [
  _TutorialSlide(
    tag: 'LEARN',
    title: 'Learn at Your Pace',
    description:
        'Explore subjects, chapters and topics with structured learning material.',
    imageAsset: 'assets/images/tutorial_learn_bg.webp',
    imageAlignment: const Alignment(0.25, 0.0),
    icon: Icons.menu_book_rounded,
    color: (colors) => colors.primary,
    highlights: const [
      _TutorialHighlight('Subject Guides', Icons.auto_stories_rounded),
      _TutorialHighlight('Chapter Notes', Icons.article_rounded),
      _TutorialHighlight('Topic Mastery', Icons.verified_rounded),
      _TutorialHighlight('Self-Paced', Icons.schedule_rounded),
    ],
  ),
  _TutorialSlide(
    tag: 'PLAY',
    title: 'Play & Practice',
    description:
        'Choose a subject, chapter, topic and game mode to practice what you have learned.',
    imageAsset: 'assets/images/tutorial_play_bg.webp',
    imageAlignment: const Alignment(0.25, 0.0),
    icon: Icons.sports_esports_rounded,
    color: (colors) => colors.secondary,
    highlights: const [
      _TutorialHighlight('MCQ', Icons.quiz_rounded),
      _TutorialHighlight('Match the Following', Icons.compare_arrows_rounded),
      _TutorialHighlight('Sort It Out', Icons.swap_vert_rounded),
      _TutorialHighlight('Sudden Death', Icons.bolt_rounded),
    ],
  ),
  _TutorialSlide(
    tag: 'POWER-UPS',
    title: 'Use Power-ups',
    description:
        'Use hints and special abilities during games when you need help.',
    imageAsset: 'assets/images/tutorial_powerups_bg.webp',
    imageAlignment: const Alignment(0.25, 0.0),
    icon: Icons.flash_on_rounded,
    color: (colors) => colors.violet,
    highlights: const [
      _TutorialHighlight('Hint', Icons.lightbulb_rounded),
      _TutorialHighlight('50:50', Icons.filter_2_rounded),
      _TutorialHighlight('Skip', Icons.fast_forward_rounded),
      _TutorialHighlight('+5 Sec', Icons.timer_rounded),
    ],
  ),
  _TutorialSlide(
    tag: 'REWARDS',
    title: 'Earn Rewards',
    description:
        'Earn XP, coins, gems and streak progress as you complete activities.',
    imageAsset: 'assets/images/daily_quest_bg.webp',
    imageAlignment: const Alignment(0.55, -0.32),
    icon: Icons.emoji_events_rounded,
    color: (_) => AppColors.coinGold,
    highlights: const [
      _TutorialHighlight('XP', Icons.trending_up_rounded),
      _TutorialHighlight('Coins', Icons.monetization_on_rounded),
      _TutorialHighlight('Gems', Icons.diamond_rounded),
      _TutorialHighlight('Streaks', Icons.local_fire_department_rounded),
    ],
  ),
  _TutorialSlide(
    tag: 'COMPETE',
    title: 'Compete & Grow',
    description:
        'Improve your score, maintain streaks and climb the leaderboard.',
    imageAsset: 'assets/images/championship_battle_bg.webp',
    imageAlignment: const Alignment(0.55, -0.1),
    icon: Icons.leaderboard_rounded,
    color: (colors) => colors.success,
    highlights: const [
      _TutorialHighlight('Daily Rank', Icons.military_tech_rounded),
      _TutorialHighlight('Weekly Podium', Icons.workspace_premium_rounded),
      _TutorialHighlight('Streak Bonus', Icons.whatshot_rounded),
      _TutorialHighlight('Class Pride', Icons.groups_rounded),
    ],
  ),
];
