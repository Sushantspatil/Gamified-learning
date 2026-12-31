import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../career/presentation/providers/career_providers.dart';
import '../../rewards/application/rewards_controller.dart';
import '../../streaks/presentation/providers/streak_providers.dart';
import 'providers/profile_providers.dart';

/// Custom 3D medal artwork identifiers (replacing legacy Material icons).
enum AchievementArtwork {
  firstSpark,
  arenaContender,
  quizVeteran,
  grandChampion,
  flameKeeper,
  unstoppable,
  careerConqueror,
  starCollector,
  risingStar,
  luckySpinner,
}

/// What the badges are worked out from. All of it is already on the phone.
class AchievementInputs {
  final int gamesPlayed;
  final int streak;
  final int level;
  final bool hasSpun;
  final int careerStepsCompleted;
  final int careerStars;

  const AchievementInputs({
    this.gamesPlayed = 0,
    this.streak = 0,
    this.level = 1,
    this.hasSpun = false,
    this.careerStepsCompleted = 0,
    this.careerStars = 0,
  });
}

/// One achievement trophy: what it is for, how far along you are, and its
/// claimable Coin/Gem reward.
class Achievement {
  final String id;
  final String title;
  final String description;
  final AchievementArtwork artwork;
  final Color color;
  final int current;
  final int target;
  final int rewardCoins;
  final int rewardGems;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.artwork,
    required this.color,
    required this.current,
    required this.target,
    this.rewardCoins = 25,
    this.rewardGems = 0,
  });

  bool get unlocked => current >= target;

  /// 0..1, for the progress bar on a locked badge.
  double get progress => target <= 0 ? 1 : (current / target).clamp(0.0, 1.0);

  /// "3 / 10", never past the target.
  String get progressLabel => '${current.clamp(0, target)} / $target';

  String get rewardLabel {
    if (rewardCoins > 0 && rewardGems > 0) {
      return '+$rewardCoins Coins · +$rewardGems Gems';
    }
    if (rewardGems > 0) return '+$rewardGems Gems';
    return '+$rewardCoins Coins';
  }
}

/// The active SkillVerse achievement list.
List<Achievement> computeAchievements(AchievementInputs i) {
  const green = Color(0xFF10B981);
  const blue = Color(0xFF3B82F6);
  const orange = Color(0xFFFF8A1F);
  const gold = Color(0xFFFFB82E);
  const cyan = Color(0xFF06B6D4);
  const crimson = Color(0xFFEF4444);
  const violet = Color(0xFF8B5CF6);
  const pink = Color(0xFFEC4899);

  return [
    Achievement(
      id: 'first_game',
      title: 'First Spark',
      description: 'Finish your very first quiz game.',
      artwork: AchievementArtwork.firstSpark,
      color: gold,
      current: i.gamesPlayed,
      target: 1,
      rewardCoins: 25,
    ),
    Achievement(
      id: 'ten_games',
      title: 'Arena Contender',
      description: 'Finish 10 quiz games.',
      artwork: AchievementArtwork.arenaContender,
      color: green,
      current: i.gamesPlayed,
      target: 10,
      rewardCoins: 40,
    ),
    Achievement(
      id: 'fifty_games',
      title: 'Quiz Veteran',
      description: 'Finish 50 quiz games.',
      artwork: AchievementArtwork.quizVeteran,
      color: blue,
      current: i.gamesPlayed,
      target: 50,
      rewardCoins: 75,
      rewardGems: 10,
    ),
    Achievement(
      id: 'seventy_games',
      title: 'Grand Champion',
      description: 'Finish 70 quiz games.',
      artwork: AchievementArtwork.grandChampion,
      color: crimson,
      current: i.gamesPlayed,
      target: 70,
      rewardCoins: 100,
      rewardGems: 15,
    ),
    Achievement(
      id: 'streak_3',
      title: 'Flame Keeper',
      description: 'Maintain a 3-day play streak.',
      artwork: AchievementArtwork.flameKeeper,
      color: orange,
      current: i.streak,
      target: 3,
      rewardCoins: 40,
    ),
    Achievement(
      id: 'streak_7',
      title: 'Unstoppable',
      description: 'Maintain a 7-day play streak.',
      artwork: AchievementArtwork.unstoppable,
      color: gold,
      current: i.streak,
      target: 7,
      rewardCoins: 60,
      rewardGems: 5,
    ),
    Achievement(
      id: 'career_10',
      title: 'Career Conqueror',
      description: 'Complete 10 steps in Career Mode.',
      artwork: AchievementArtwork.careerConqueror,
      color: cyan,
      current: i.careerStepsCompleted,
      target: 10,
      rewardCoins: 100,
      rewardGems: 15,
    ),
    Achievement(
      id: 'career_stars_10',
      title: 'Star Collector',
      description: 'Earn 10 stars in Career Mode.',
      artwork: AchievementArtwork.starCollector,
      color: gold,
      current: i.careerStars,
      target: 10,
      rewardCoins: 50,
      rewardGems: 5,
    ),
    Achievement(
      id: 'level_5',
      title: 'Rising Star',
      description: 'Reach Level 5.',
      artwork: AchievementArtwork.risingStar,
      color: violet,
      current: i.level,
      target: 5,
      rewardCoins: 60,
      rewardGems: 10,
    ),
    Achievement(
      id: 'first_spin',
      title: 'Lucky Spinner',
      description: 'Use your daily Spin Wheel.',
      artwork: AchievementArtwork.luckySpinner,
      color: pink,
      current: i.hasSpun ? 1 : 0,
      target: 1,
      rewardCoins: 25,
    ),
  ];
}

/// Number of unlocked achievements whose rewards have not been claimed yet.
final unclaimedAchievementsCountProvider = Provider<int>((ref) {
  final profile = ref.watch(profileControllerProvider).valueOrNull;
  final streak = ref.watch(streakControllerProvider).valueOrNull;
  final rewards = ref.watch(rewardsProvider);
  final career = ref.watch(careerProgressProvider);

  final items = computeAchievements(
    AchievementInputs(
      gamesPlayed: rewards.processedQuizIds.length,
      streak: streak?.currentStreak ?? 0,
      level: profile?.level ?? 1,
      hasSpun: rewards.lastSpinDate != null,
      careerStepsCompleted: career.completedStepIds.length,
      careerStars: career.totalStars,
    ),
  );

  return items
      .where(
        (a) => a.unlocked && !rewards.processedQuizIds.contains('ach_${a.id}'),
      )
      .length;
});
