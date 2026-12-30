import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../chapters/domain/entities/chapter.dart';
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../rewards/application/rewards_controller.dart';

enum CareerStepStatus { completed, current, locked }

const double careerPassingScorePercent = 60.0;
const int careerMilestoneCoins = 50;
const int careerMilestoneGems = 10;

/// Maps a quiz accuracy percentage (0..100) to 0..3 Career stars.
int starsForScore(double scorePercent) {
  if (scorePercent >= 95.0) return 3;
  if (scorePercent >= 80.0) return 2;
  if (scorePercent >= careerPassingScorePercent) return 1;
  return 0;
}

class CareerStep {
  final int stepNumber;
  final String id;
  final String subjectId;
  final String subjectName;
  final String chapterId;
  final String title;
  final int topicCount;
  final bool isMilestone;
  final CareerStepStatus status;
  final int stars;

  const CareerStep({
    required this.stepNumber,
    required this.id,
    required this.subjectId,
    required this.subjectName,
    required this.chapterId,
    required this.title,
    required this.topicCount,
    required this.isMilestone,
    required this.status,
    this.stars = 0,
  });

  int get milestoneCoins => isMilestone ? careerMilestoneCoins : 0;
  int get milestoneGems => isMilestone ? careerMilestoneGems : 0;
}

class CareerCompletionOutcome {
  const CareerCompletionOutcome({
    required this.stepId,
    required this.passed,
    required this.earnedStars,
    required this.bestStars,
    required this.milestoneCoinsAwarded,
    required this.milestoneGemsAwarded,
  });

  final String stepId;
  final bool passed;
  final int earnedStars;
  final int bestStars;
  final int milestoneCoinsAwarded;
  final int milestoneGemsAwarded;
}

class CareerProgressState {
  const CareerProgressState({
    this.completedStepIds = const <String>{},
    this.stepStars = const <String, int>{},
    this.claimedMilestoneIds = const <String>{},
  });

  final Set<String> completedStepIds;
  final Map<String, int> stepStars;
  final Set<String> claimedMilestoneIds;

  bool isCompleted(String stepId) => completedStepIds.contains(stepId);
  int starsFor(String stepId) => stepStars[stepId] ?? 0;
  bool isMilestoneClaimed(String stepId) =>
      claimedMilestoneIds.contains(stepId);
  int get totalStars => stepStars.values.fold<int>(0, (sum, s) => sum + s);

  CareerProgressState copyWith({
    Set<String>? completedStepIds,
    Map<String, int>? stepStars,
    Set<String>? claimedMilestoneIds,
  }) {
    return CareerProgressState(
      completedStepIds: completedStepIds ?? this.completedStepIds,
      stepStars: stepStars ?? this.stepStars,
      claimedMilestoneIds: claimedMilestoneIds ?? this.claimedMilestoneIds,
    );
  }
}

/// Currently selected subject ID on the Career Mode map.
final selectedCareerSubjectProvider = StateProvider<String?>((ref) => null);

/// Holds the Career step that launched the active quiz session, if any.
final activeCareerStepProvider = StateProvider<CareerStep?>((ref) => null);

/// Holds the most recent Career quiz completion outcome for UI feedback.
final lastCareerCompletionProvider = StateProvider<CareerCompletionOutcome?>(
  (ref) => null,
);

/// Persists completed Career Mode step IDs, 1-3 star mastery, and claimed
/// milestone rewards per user in [LocalStorageService].
class CareerProgressController extends Notifier<CareerProgressState> {
  String get _userId =>
      ref.read(authControllerProvider).valueOrNull?.id ?? 'guest';

  String _completedKey() => 'career_completed_steps_$_userId';
  String _starsKey() => 'career_stars_$_userId';
  String _milestonesKey() => 'career_milestones_$_userId';

  @override
  CareerProgressState build() {
    ref.watch(authControllerProvider.select((auth) => auth.valueOrNull?.id));
    final storage = ref.read(localStorageServiceProvider);

    return CareerProgressState(
      completedStepIds: _readStringSet(storage.getString(_completedKey())),
      stepStars: _readStarsMap(storage.getString(_starsKey())),
      claimedMilestoneIds: _readStringSet(storage.getString(_milestonesKey())),
    );
  }

  Set<String> _readStringSet(String? raw) {
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  Map<String, int> _readStarsMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(
            k.toString(),
            (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0).clamp(
              0,
              3,
            ),
          ),
        );
      }
    } catch (_) {}
    return <String, int>{};
  }

  Future<void> _persist(CareerProgressState next) async {
    final storage = ref.read(localStorageServiceProvider);
    await storage.setString(
      _completedKey(),
      jsonEncode(next.completedStepIds.toList()),
    );
    await storage.setString(_starsKey(), jsonEncode(next.stepStars));
    await storage.setString(
      _milestonesKey(),
      jsonEncode(next.claimedMilestoneIds.toList()),
    );
  }

  /// Marks a Career step completed (used by the manual "Mark Step Complete"
  /// action).
  Future<void> markCompleted(String stepId, {int stars = 1}) async {
    final clampedStars = stars.clamp(1, 3);
    final existingStars = state.starsFor(stepId);
    final next = state.copyWith(
      completedStepIds: {...state.completedStepIds, stepId},
      stepStars: {
        ...state.stepStars,
        stepId: clampedStars > existingStars ? clampedStars : existingStars,
      },
    );
    state = next;
    await _persist(next);
  }

  /// Records a quiz attempt for [step]. Passing scores (>= 60%) mark the step
  /// complete, save the best 1-3 star mastery, and grant milestone bonus
  /// Coins/Gems once per milestone step.
  Future<CareerCompletionOutcome> recordAttempt({
    required CareerStep step,
    required double scorePercent,
  }) async {
    final earnedStars = starsForScore(scorePercent);
    final existingStars = state.starsFor(step.id);

    if (earnedStars == 0) {
      final outcome = CareerCompletionOutcome(
        stepId: step.id,
        passed: false,
        earnedStars: 0,
        bestStars: existingStars,
        milestoneCoinsAwarded: 0,
        milestoneGemsAwarded: 0,
      );
      ref.read(lastCareerCompletionProvider.notifier).state = outcome;
      return outcome;
    }

    final bestStars = earnedStars > existingStars ? earnedStars : existingStars;
    var milestoneCoins = 0;
    var milestoneGems = 0;
    final nextMilestones = {...state.claimedMilestoneIds};

    if (step.isMilestone && !nextMilestones.contains(step.id)) {
      nextMilestones.add(step.id);
      milestoneCoins = step.milestoneCoins;
      milestoneGems = step.milestoneGems;
      try {
        ref
            .read(rewardsProvider.notifier)
            .grantCareerMilestoneReward(
              milestoneId: step.id,
              coins: milestoneCoins,
              gems: milestoneGems,
            );
      } catch (_) {}
    }

    final next = state.copyWith(
      completedStepIds: {...state.completedStepIds, step.id},
      stepStars: {...state.stepStars, step.id: bestStars},
      claimedMilestoneIds: nextMilestones,
    );
    state = next;
    await _persist(next);

    final outcome = CareerCompletionOutcome(
      stepId: step.id,
      passed: true,
      earnedStars: earnedStars,
      bestStars: bestStars,
      milestoneCoinsAwarded: milestoneCoins,
      milestoneGemsAwarded: milestoneGems,
    );
    ref.read(lastCareerCompletionProvider.notifier).state = outcome;
    return outcome;
  }
}

final careerProgressProvider =
    NotifierProvider<CareerProgressController, CareerProgressState>(
      CareerProgressController.new,
    );

/// Builds the ordered Step 1..N journey for a subject from its chapters.
List<CareerStep> buildCareerSteps({
  required LearningPath subject,
  required List<Chapter> chapters,
  required CareerProgressState progress,
}) {
  final steps = <CareerStep>[];
  var assignedCurrent = false;

  for (var i = 0; i < chapters.length; i++) {
    final chapter = chapters[i];
    final stepNumber = i + 1;
    final id = '${subject.id}__${chapter.id}';
    final isMilestone = stepNumber % 3 == 0 || stepNumber == chapters.length;

    final CareerStepStatus status;
    if (progress.isCompleted(id)) {
      status = CareerStepStatus.completed;
    } else if (!assignedCurrent) {
      status = CareerStepStatus.current;
      assignedCurrent = true;
    } else {
      status = CareerStepStatus.locked;
    }

    steps.add(
      CareerStep(
        stepNumber: stepNumber,
        id: id,
        subjectId: subject.id,
        subjectName: subject.title,
        chapterId: chapter.id,
        title: chapter.title,
        topicCount: chapter.topicCount,
        isMilestone: isMilestone,
        status: status,
        stars: progress.starsFor(id),
      ),
    );
  }

  return steps;
}

/// Convenience provider resolving the active subject + its Step 1..N journey.
final careerJourneyProvider =
    FutureProvider<({LearningPath? subject, List<CareerStep> steps})>((
      ref,
    ) async {
      final subjects = await ref.watch(learningPathsProvider.future);
      if (subjects.isEmpty) {
        return (subject: null, steps: const <CareerStep>[]);
      }

      final chosenId =
          ref.watch(selectedCareerSubjectProvider) ??
          ref.watch(selectedLearningPathControllerProvider).valueOrNull;
      final subject = subjects.cast<LearningPath>().firstWhere(
        (s) => s.id == chosenId,
        orElse: () => subjects.first,
      );

      final chapters = await ref.watch(chaptersProvider(subject.id).future);
      final progress = ref.watch(careerProgressProvider);

      return (
        subject: subject,
        steps: buildCareerSteps(
          subject: subject,
          chapters: chapters,
          progress: progress,
        ),
      );
    });
