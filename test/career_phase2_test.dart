import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/features/career/presentation/providers/career_providers.dart';
import 'package:skillverse_app/features/rewards/application/rewards_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starsForScore maps accuracy thresholds to 0..3 stars', () {
    expect(starsForScore(0), 0);
    expect(starsForScore(59.9), 0);
    expect(starsForScore(60.0), 1);
    expect(starsForScore(79.9), 1);
    expect(starsForScore(80.0), 2);
    expect(starsForScore(94.9), 2);
    expect(starsForScore(95.0), 3);
    expect(starsForScore(100.0), 3);
  });

  test(
    'CareerProgressController records stars, keeps best stars, and grants milestone reward once',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(prefs);

      final container = ProviderContainer(
        overrides: [localStorageServiceProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);

      const milestoneStep = CareerStep(
        stepNumber: 3,
        id: 'math__ch3',
        subjectId: 'math',
        subjectName: 'Mathematics',
        chapterId: 'ch3',
        title: 'Algebra Basics',
        topicCount: 4,
        isMilestone: true,
        status: CareerStepStatus.current,
      );

      final initialCoins = container.read(rewardsProvider).coins;
      final initialGems = container.read(rewardsProvider).gems;
      final controller = container.read(careerProgressProvider.notifier);

      // 1. Failing attempt (< 60%) does not complete step or grant milestone.
      final failed = await controller.recordAttempt(
        step: milestoneStep,
        scorePercent: 50.0,
      );
      expect(failed.passed, isFalse);
      expect(failed.earnedStars, 0);
      expect(container.read(careerProgressProvider).isCompleted('math__ch3'), isFalse);
      expect(container.read(rewardsProvider).coins, initialCoins);
      expect(container.read(rewardsProvider).gems, initialGems);

      // 2. Passing attempt (85%) grants 2 stars + milestone bonus once.
      final passTwoStars = await controller.recordAttempt(
        step: milestoneStep,
        scorePercent: 85.0,
      );
      expect(passTwoStars.passed, isTrue);
      expect(passTwoStars.earnedStars, 2);
      expect(passTwoStars.bestStars, 2);
      expect(passTwoStars.milestoneCoinsAwarded, careerMilestoneCoins);
      expect(passTwoStars.milestoneGemsAwarded, careerMilestoneGems);
      expect(container.read(careerProgressProvider).starsFor('math__ch3'), 2);
      expect(
        container.read(rewardsProvider).coins,
        initialCoins + careerMilestoneCoins,
      );
      expect(
        container.read(rewardsProvider).gems,
        initialGems + careerMilestoneGems,
      );

      // 3. Higher score (96%) upgrades best stars to 3, no duplicate milestone.
      final passThreeStars = await controller.recordAttempt(
        step: milestoneStep,
        scorePercent: 96.0,
      );
      expect(passThreeStars.earnedStars, 3);
      expect(passThreeStars.bestStars, 3);
      expect(passThreeStars.milestoneCoinsAwarded, 0);
      expect(passThreeStars.milestoneGemsAwarded, 0);
      expect(container.read(careerProgressProvider).starsFor('math__ch3'), 3);

      // 4. Lower passing score (65%) preserves best 3 stars.
      final passLower = await controller.recordAttempt(
        step: milestoneStep,
        scorePercent: 65.0,
      );
      expect(passLower.earnedStars, 1);
      expect(passLower.bestStars, 3);
      expect(container.read(careerProgressProvider).starsFor('math__ch3'), 3);
      expect(
        container.read(rewardsProvider).coins,
        initialCoins + careerMilestoneCoins,
      );
    },
  );
}
