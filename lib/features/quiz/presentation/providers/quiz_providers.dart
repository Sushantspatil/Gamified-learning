import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../questions/domain/entities/answer.dart';
import '../../../questions/domain/entities/answer_evaluation.dart';
import '../../../questions/domain/entities/question.dart';
import '../../../questions/presentation/providers/question_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../../daily_missions/presentation/providers/daily_mission_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/network_providers.dart';
import '../../data/datasources/quiz_datasource.dart';
import '../../data/datasources/remote/quiz_remote_datasource.dart';
import '../../data/repositories/quiz_repository_impl.dart';
import '../../domain/entities/question_answer_record.dart';
import '../../domain/entities/quiz_result.dart';
import '../../domain/entities/quiz_session.dart';
import '../../domain/repositories/quiz_repository.dart';
import 'quiz_session_view_state.dart';
import '../../../career/presentation/providers/career_providers.dart';
import '../../../rewards/application/rewards_controller.dart';

final quizDatasourceProvider = Provider<QuizDatasource>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return QuizRemoteDatasource(apiClient: apiClient);
});

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  return QuizRepositoryImpl(ref.watch(quizDatasourceProvider));
});

/// Drives one quiz attempt for a topic: loads questions, records each
/// answer's evaluation, enforces the Sudden Death early-exit rule, and
/// submits the finished session for a final result. All scoring math is
/// delegated to QuizRepository — this class only orchestrates progression.
class QuizSessionRequest {
  final String topicId;
  final QuestionType quizType;
  final String? subjectId;
  final String? chapterId;
  final String? sessionId;

  const QuizSessionRequest({
    required this.topicId,
    required this.quizType,
    this.subjectId,
    this.chapterId,
    this.sessionId,
  });

  @override
  bool operator ==(Object other) {
    return other is QuizSessionRequest &&
        other.topicId == topicId &&
        other.quizType == quizType &&
        other.subjectId == subjectId &&
        other.chapterId == chapterId &&
        other.sessionId == sessionId;
  }

  @override
  int get hashCode =>
      Object.hash(topicId, quizType, subjectId, chapterId, sessionId);
}

class QuizController
    extends
        AutoDisposeFamilyAsyncNotifier<
          QuizSessionViewState,
          QuizSessionRequest
        > {
  late String _sessionId;
  late QuizSessionRequest _request;
  late DateTime _startedAt;
  QuizSession? _finishedSession;
  bool _isEvaluating = false;

  @override
  Future<QuizSessionViewState> build(QuizSessionRequest request) async {
    _isEvaluating = false;
    _finishedSession = null;
    _request = request;
    _startedAt = DateTime.now();
    _sessionId =
        'session-${request.topicId}-${request.quizType.routeValue}-${_startedAt.microsecondsSinceEpoch}';

    final datasource = ref.read(quizDatasourceProvider);
    List<Question> questions = const [];

    // For MCQ quizzes with remote backend, create session first to ensure 1:1 question & option state
    if (datasource is QuizRemoteDatasource &&
        request.quizType == QuestionType.mcq) {
      if (datasource.activeSessionId != null &&
          datasource.activeSessionQuestions != null &&
          datasource.activeSessionQuestions!.isNotEmpty &&
          datasource.activeGameMode == 'mcq' &&
          datasource.activeTopicId == request.topicId) {
        questions = datasource.activeSessionQuestions!;
        _sessionId = datasource.activeSessionId!;
      } else {
        try {
          final id = await datasource.createSession(
            topicId: request.topicId,
            questionCount: 10,
            gameMode: 'mcq',
          );
          if (datasource.activeSessionQuestions != null &&
              datasource.activeSessionQuestions!.isNotEmpty) {
            questions = datasource.activeSessionQuestions!;
            _sessionId = id;
          }
        } catch (_) {
          // If session creation fails in remote mode, do not proceed with empty questions
        }
      }

      if (questions.isEmpty) {
        throw const ValidationException(
          'No MCQ questions available for this topic yet.',
          'no-mcq-questions',
        );
      }
    } else if (datasource is! QuizRemoteDatasource) {
      // Mock mode fallback only for local widget tests with QuizMockDatasource
      final questionsRequest = QuestionsForTopicAndTypeRequest(
        topicId: request.topicId,
        questionType: request.quizType,
      );
      // Refresh questions so every new attempt gets fresh randomized questions
      questions = await ref.refresh(
        questionsForTopicAndTypeProvider(questionsRequest).future,
      );
    }

    return QuizSessionViewState(
      topicId: request.topicId,
      quizType: request.quizType,
      questions: questions,
      currentIndex: 0,
      records: const [],
      isSubmittingResult: false,
      result: null,
    );
  }

  Future<void> submitAnswer(Answer answer) async {
    final current = state.valueOrNull;
    if (current == null ||
        current.result != null ||
        current.isSubmittingResult ||
        _isEvaluating) {
      return;
    }

    final question = current.currentQuestion;
    if (question == null || answer.questionId != question.id) return;

    _isEvaluating = true;
    try {
      // 1. Record answer locally with provisional evaluation to avoid per-question network latency
      final provisionalRecord = QuestionAnswerRecord(
        question: question,
        answer: answer,
        evaluation: const AnswerEvaluation(isCorrect: false, pointsEarned: 0),
      );
      final updatedRecords = [...current.records, provisionalRecord];
      final nextIndex = current.currentIndex + 1;
      final reachedEnd = nextIndex >= current.questions.length;

      if (!reachedEnd) {
        // Advance immediately to next question with zero network wait
        state = AsyncValue.data(
          current.copyWith(records: updatedRecords, currentIndex: nextIndex),
        );
        return;
      }

      // 2. Reached end of quiz: now evaluate all answers and finalize session with backend
      state = AsyncValue.data(
        current.copyWith(
          records: updatedRecords,
          currentIndex: nextIndex,
          isSubmittingResult: true,
        ),
      );

      final repository = ref.read(quizRepositoryProvider);
      final evaluatedRecords = <QuestionAnswerRecord>[];

      for (final rec in updatedRecords) {
        final evaluation = await repository.evaluateAnswer(
          rec.question,
          rec.answer,
        );
        evaluatedRecords.add(
          QuestionAnswerRecord(
            question: rec.question,
            answer: rec.answer,
            evaluation: evaluation,
          ),
        );
      }

      _finishedSession = QuizSession(
        id: _sessionId,
        userId: ref.read(authControllerProvider).valueOrNull?.id,
        subjectId: _request.subjectId,
        chapterId: _request.chapterId,
        topicId: _request.topicId,
        quizType: _request.quizType,
        questions: current.questions,
        answeredRecords: evaluatedRecords,
        endedEarly: false,
        startedAt: _startedAt,
        completedAt: DateTime.now(),
      );

      await _completeSession(
        current.copyWith(records: evaluatedRecords, currentIndex: nextIndex),
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    } finally {
      _isEvaluating = false;
    }
  }

  /// Sends the same finished game again after a `completionError`.
  Future<void> retryCompletion() async {
    final current = state.valueOrNull;
    if (current?.completionError == null || _isEvaluating) return;

    _isEvaluating = true;
    try {
      await _completeSession(current!);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    } finally {
      _isEvaluating = false;
    }
  }

  /// Sends the finished game and shows its result. If the server cannot be
  /// reached, the game is kept so [retryCompletion] can send it again.
  Future<void> _completeSession(QuizSessionViewState finished) async {
    state = AsyncValue.data(
      finished.copyWith(isSubmittingResult: true, clearCompletionError: true),
    );

    final QuizResult result;
    try {
      result = await ref
          .read(quizRepositoryProvider)
          .submitSession(_finishedSession!);
    } on AppException catch (error) {
      // Other errors mean the server refused the game (it expired or was already
      // counted): sending it again cannot help.
      if (error is! NetworkException && error is! ServerException) rethrow;
      state = AsyncValue.data(
        finished.copyWith(
          isSubmittingResult: false,
          completionError:
              "Couldn't submit your results. Check your connection and retry.",
        ),
      );
      return;
    }

    if (ref.read(quizDatasourceProvider) is QuizRemoteDatasource) {
      ref.invalidate(profileControllerProvider);
      ref.invalidate(walletControllerProvider);
      ref.invalidate(dailyMissionsControllerProvider);
    }

    state = AsyncValue.data(
      finished.copyWith(
        isSubmittingResult: false,
        clearCompletionError: true,
        result: result,
        rewardXp: result.xpAwarded,
        rewardCoins: result.coinsAwarded,
        leveledUp: result.didLevelUp,
      ),
    );

    // Chest Box: one completed attempt counts once (keyed by session id).
    // Rewards bookkeeping must never affect the quiz result.
    try {
      ref.read(rewardsProvider.notifier).recordQuizCompleted(_sessionId);
    } catch (_) {}

    // Career Mode: auto-complete active step when passed.
    try {
      final careerStep = ref.read(activeCareerStepProvider);
      if (careerStep != null) {
        await ref
            .read(careerProgressProvider.notifier)
            .recordAttempt(
              step: careerStep,
              scorePercent: result.accuracy * 100.0,
            );
        ref.read(activeCareerStepProvider.notifier).state = null;
      }
    } catch (_) {}
  }
}

final quizControllerProvider =
    AutoDisposeAsyncNotifierProvider.family<
      QuizController,
      QuizSessionViewState,
      QuizSessionRequest
    >(QuizController.new);
