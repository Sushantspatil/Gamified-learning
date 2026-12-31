import 'package:flutter/material.dart';

import '../achievements.dart';

/// Displays the HD 3D transparent achievement medal PNG for [artwork], with a
/// radial glow when unlocked and a muted desaturated finish when locked.
class AchievementMedalWidget extends StatelessWidget {
  final AchievementArtwork artwork;
  final Color color;
  final double size;
  final bool unlocked;

  const AchievementMedalWidget({
    super.key,
    required this.artwork,
    required this.color,
    this.size = 54,
    this.unlocked = true,
  });

  String get _assetPath => switch (artwork) {
    AchievementArtwork.firstSpark => 'assets/achievements/ach_1.png',
    AchievementArtwork.arenaContender => 'assets/achievements/ach_2.png',
    AchievementArtwork.quizVeteran => 'assets/achievements/ach_3.png',
    AchievementArtwork.grandChampion => 'assets/achievements/ach_4.png',
    AchievementArtwork.flameKeeper => 'assets/achievements/ach_5.png',
    AchievementArtwork.unstoppable => 'assets/achievements/ach_6.png',
    AchievementArtwork.careerConqueror => 'assets/achievements/ach_7.png',
    AchievementArtwork.starCollector => 'assets/achievements/ach_8.png',
    AchievementArtwork.risingStar => 'assets/achievements/ach_9.png',
    AchievementArtwork.luckySpinner => 'assets/achievements/ach_10.png',
  };

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      _assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.emoji_events_rounded,
        size: size * 0.78,
        color: color,
      ),
    );

    if (!unlocked) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Opacity(
            opacity: 0.42,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: image,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            width: size * 1.28,
            height: size * 1.28,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    color.withValues(alpha: 0.42),
                    color.withValues(alpha: 0.14),
                    color.withValues(alpha: 0.0),
                  ],
                  stops: const [0.25, 0.65, 1.0],
                ),
              ),
            ),
          ),
          image,
        ],
      ),
    );
  }
}
