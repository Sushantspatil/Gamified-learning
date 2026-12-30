import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../chapters/domain/entities/chapter.dart';
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';

enum CareerStepStatus { completed, current, locked }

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
  });
}

/// Currently selected subject ID on the Career Mode map.
final selectedCareerSubjectProvider = StateProvider<String?>((ref) => null);

/// Persists completed Career Mode step IDs per user in [LocalStorageService].
class CareerProgressController extends Notifier<Set<String>> {
  String _storageKey() {
    final userId = ref.read(authControllerProvider).valueOrNull?.id ?? 'guest';
    return 'career_completed_steps_$userId';
  }

  @override
  Set<String> build() {
    ref.watch(authControllerProvider.select((auth) => auth.valueOrNull?.id));
    final storage = ref.read(localStorageServiceProvider);
    final raw = storage.getString(_storageKey());
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  Future<void> markCompleted(String stepId) async {
    if (state.contains(stepId)) return;
    final next = {...state, stepId};
    state = next;
    await ref
        .read(localStorageServiceProvider)
        .setString(_storageKey(), jsonEncode(next.toList()));
  }
}

final careerProgressProvider =
    NotifierProvider<CareerProgressController, Set<String>>(
      CareerProgressController.new,
    );

/// Builds the ordered Step 1..N journey for a subject from its chapters.
List<CareerStep> buildCareerSteps({
  required LearningPath subject,
  required List<Chapter> chapters,
  required Set<String> completedIds,
}) {
  final steps = <CareerStep>[];
  var assignedCurrent = false;

  for (var i = 0; i < chapters.length; i++) {
    final chapter = chapters[i];
    final stepNumber = i + 1;
    final id = '${subject.id}__${chapter.id}';
    final isMilestone = stepNumber % 3 == 0 || stepNumber == chapters.length;

    final CareerStepStatus status;
    if (completedIds.contains(id)) {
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
      final completed = ref.watch(careerProgressProvider);

      return (
        subject: subject,
        steps: buildCareerSteps(
          subject: subject,
          chapters: chapters,
          completedIds: completed,
        ),
      );
    });
