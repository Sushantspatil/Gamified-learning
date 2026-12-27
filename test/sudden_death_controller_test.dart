import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillverse_app/core/network/api_client.dart';
import 'package:skillverse_app/core/network/api_config.dart';
import 'package:skillverse_app/core/network/network_providers.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/core/storage/storage_keys.dart';
import 'package:skillverse_app/features/questions/domain/entities/question.dart';
import 'package:skillverse_app/features/quiz/data/datasources/remote/sudden_death_remote_datasource.dart';
import 'package:skillverse_app/features/quiz/data/datasources/remote/sudden_death_socket_client.dart';
import 'package:skillverse_app/features/quiz/data/models/sudden_death_ws_dto.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/sudden_death_providers.dart';

class _FakeLocalStorage implements LocalStorageService {
  final Map<String, String> _values = {};
  @override
  String? getString(String key) => _values[key];
  @override
  Future<bool> setString(String key, String value) async {
    _values[key] = value;
    return true;
  }

  @override
  int? getInt(String key) => null;
  @override
  Future<bool> setInt(String key, int value) async => true;
  @override
  bool? getBool(String key) => null;
  @override
  Future<bool> setBool(String key, bool value) async => true;
  @override
  Future<bool> remove(String key) async => _values.remove(key) != null;
}

WsQuestionPayload _question(
  int number, {
  bool? addTimeUsed,
  bool skipUsed = false,
}) => WsQuestionPayload(
  question: 'q-$number',
  prompt: 'Question $number',
  points: 10,
  options: const [
    WsOptionPayload(option: 'a', text: 'A'),
    WsOptionPayload(option: 'b', text: 'B'),
  ],
  timeLimitMs: 15000,
  remainingTimeMs: addTimeUsed == true ? 19800 : 15000,
  addTimeUsed: addTimeUsed,
  skipUsed: skipUsed,
  questionNumber: number,
  totalQuestions: 10,
);

WsAnswerResultPayload _answerResult(
  int number, {
  bool isCorrect = true,
  bool isSkipped = false,
  bool isTimeout = false,
}) => WsAnswerResultPayload(
  question: 'q-$number',
  option: isSkipped ? 'skip' : 'a',
  correctOption: 'a',
  isCorrect: isCorrect,
  isSkipped: isSkipped,
  pointsEarned: isCorrect ? 10 : 0,
  coinsEarned: 0,
  yourScore: isCorrect ? number * 10 : (number - 1) * 10,
  isTimeout: isTimeout,
);

class _FakeSuddenDeathSocketClient implements SuddenDeathSocketClient {
  final StreamController<WsServerEvent> _events =
      StreamController<WsServerEvent>.broadcast();
  bool _connected = false;
  int connectCount = 0;
  WsQuestionPayload questionOnConnect = _question(1);
  final List<WsInboundMessage> sentMessages = [];
  bool failNextSend = false;

  @override
  Stream<WsServerEvent> get events => _events.stream;
  @override
  bool get isConnected => _connected;
  @override
  Future<void> connect(Uri uri) async {
    connectCount++;
    _connected = true;
    scheduleMicrotask(() => _events.add(WsQuestionEvent(questionOnConnect)));
  }

  @override
  void send(WsInboundMessage message) {
    if (failNextSend) {
      failNextSend = false;
      _connected = false;
      scheduleMicrotask(
        () => _events.add(
          const WsErrorEvent(
            WsErrorPayload(
              code: 'socket_error',
              message: 'simulated half-open socket',
            ),
          ),
        ),
      );
      return;
    }
    sentMessages.add(message);
  }

  @override
  Future<void> close([int? code, String? reason]) async {
    _connected = false;
  }

  void emit(WsServerEvent event) => _events.add(event);
  void disconnectUnexpectedly() {
    _connected = false;
    _events.add(
      const WsErrorEvent(
        WsErrorPayload(code: 'socket_closed', message: 'connection dropped'),
      ),
    );
  }

  Future<void> dispose() => _events.close();
}

void main() {
  group('SuddenDeathController server-authoritative flow', () {
    late _FakeLocalStorage storage;
    late _FakeSuddenDeathSocketClient socket;
    late ProviderContainer container;
    const request = QuizSessionRequest(
      topicId: 'accounting',
      subjectId: 'commerce',
      chapterId: 'chapter-1',
      quizType: QuestionType.suddenDeath,
    );

    setUp(() async {
      storage = _FakeLocalStorage();
      await storage.setString(StorageKeys.authToken, 'token');
      socket = _FakeSuddenDeathSocketClient();
      const config = ApiConfig(baseUrl: 'http://localhost:8080/api/v1');
      var createdSessions = 0;
      final httpClient = MockClient((request) async {
        if (request.url.path.contains('/quiz/sessions/create')) {
          createdSessions++;
          return http.Response(
            jsonEncode({
              'code': 200,
              'message': 'Session created',
              'data': {
                'session': 'session-$createdSessions',
                'topic': 'accounting',
                'total_questions': 10,
                'questions': <Object>[],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });
      final apiClient = ApiClient(
        config: config,
        storage: storage,
        httpClient: httpClient,
      );
      final datasource = SuddenDeathRemoteDatasource(
        apiClient: apiClient,
        storage: storage,
        apiConfig: config,
        socketClient: socket,
      );
      container = ProviderContainer(
        overrides: [
          localStorageServiceProvider.overrideWithValue(storage),
          apiConfigProvider.overrideWithValue(config),
          apiClientProvider.overrideWithValue(apiClient),
          suddenDeathSocketClientProvider.overrideWithValue(socket),
          suddenDeathDatasourceProvider.overrideWithValue(datasource),
          suddenDeathConfirmationTimeoutProvider.overrideWithValue(
            const Duration(milliseconds: 100),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await socket.dispose();
    });

    Future<ProviderSubscription<AsyncValue<SuddenDeathViewState>>>
    start() async {
      final subscription = container.listen(
        suddenDeathControllerProvider(request),
        (_, _) {},
      );
      await container.read(suddenDeathControllerProvider(request).future);
      return subscription;
    }

    SuddenDeathViewState current() =>
        container.read(suddenDeathControllerProvider(request)).requireValue;
    Future<void> emit(WsServerEvent event) async {
      socket.emit(event);
      await Future<void>.delayed(Duration.zero);
    }

    test(
      'renders the first backend question instead of REST question data',
      () async {
        final subscription = await start();
        expect(current().status, SuddenDeathStatus.questionActive);
        expect(current().currentQuestion?.id, 'q-1');
        expect(current().currentIndex, 0);
        expect(current().questions.map((q) => q.id), ['q-1']);
        subscription.close();
      },
    );

    test('answer waits for answer_result and next question frame', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      controller.submitAnswer('a');
      expect(current().isSubmitting, isTrue);
      expect(current().status, SuddenDeathStatus.questionActive);
      expect(current().currentIndex, 0);
      final submit = socket.sentMessages.firstWhere(
        (m) => m.type == 'submit_answer',
      );
      expect(submit.data['question'], 'q-1');

      await emit(WsAnswerResultEvent(_answerResult(1)));
      expect(current().status, SuddenDeathStatus.showingResult);
      expect(current().currentQuestion?.id, 'q-1');
      expect(current().currentIndex, 0);
      expect(current().errorMessage, isNull);
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);

      await emit(WsQuestionEvent(_question(2)));
      expect(current().status, SuddenDeathStatus.questionActive);
      expect(current().currentQuestion?.id, 'q-2');
      expect(current().currentIndex, 1);
      expect(current().selectedOptionId, isNull);
      subscription.close();
    });

    test('wrong answer ends the run only after backend game_over', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );

      controller.submitAnswer('b');
      await emit(WsAnswerResultEvent(_answerResult(1, isCorrect: false)));
      expect(current().status, SuddenDeathStatus.showingResult);
      expect(current().currentQuestion?.id, 'q-1');

      await emit(
        const WsGameOverEvent(
          WsGameOverPayload(
            finalScore: 0,
            totalQuestions: 10,
            correctCount: 0,
            coinsEarned: 0,
            xpEarned: 0,
            gemsEarned: 0,
            newLevel: 1,
            didLevelUp: false,
            gameMode: 'sudden_death',
            endReason: 'wrong_answer',
            endedEarly: true,
          ),
        ),
      );
      expect(current().status, SuddenDeathStatus.gameOver);
      expect(current().result?.endedEarly, isTrue);
      expect(current().result?.endReason, 'wrong_answer');
      subscription.close();
    });

    test(
      'stale result and stale question cannot change active question',
      () async {
        final subscription = await start();
        await emit(WsAnswerResultEvent(_answerResult(2)));
        await emit(WsQuestionEvent(_question(0)));
        expect(current().status, SuddenDeathStatus.questionActive);
        expect(current().currentQuestion?.id, 'q-1');
        expect(current().currentIndex, 0);
        subscription.close();
      },
    );

    test('add time waits for authoritative remaining_time_ms', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();
      await controller.addFiveSeconds();
      expect(current().isAddTimePending, isTrue);
      expect(current().addTimeUsed, isFalse);
      expect(current().remainingTimeMs, 15000);
      final powerUps = socket.sentMessages
          .where((m) => m.type == 'use_power_up')
          .toList();
      expect(powerUps, hasLength(1));
      expect(powerUps.single.data['power_up'], 'add_time');
      expect(powerUps.single.data['question'], 'q-1');

      await emit(
        const WsPowerUpResultEvent(
          WsPowerUpResultPayload(
            question: 'q-1',
            powerUp: 'add_time',
            addedTimeMs: 5000,
            remainingTimeMs: 9600,
          ),
        ),
      );
      expect(current().isAddTimePending, isFalse);
      expect(current().addTimeUsed, isTrue);
      expect(current().remainingTimeMs, 9600);
      subscription.close();
    });

    test('updated game_over fields survive controller mapping', () async {
      final subscription = await start();
      final event = WsServerEvent.fromJson(
        jsonDecode('''
          {
            "type": "game_over",
            "data": {
              "final_score": 115,
              "total_questions": 10,
              "correct_count": 10,
              "skipped_count": 0,
              "best_streak": 10,
              "xp_earned": 90,
              "coins_earned": 44,
              "gems_earned": 3,
              "new_level": 2,
              "did_level_up": true,
              "level_up_reward": {"coins": 50, "xp": 0, "gems": 1},
              "game_mode": "sudden_death",
              "end_reason": "completed",
              "completed_successfully": true,
              "ended_early": false
            }
          }
        ''')
            as Map<String, dynamic>,
      );

      await emit(event);

      final result = current().result;
      expect(current().status, SuddenDeathStatus.gameOver);
      expect(result?.score.earnedPoints, 115);
      expect(result?.score.maxPoints, 0);
      expect(result?.skippedCount, 0);
      expect(result?.streakCount, 10);
      expect(result?.xpAwarded, 90);
      expect(result?.coinsAwarded, 44);
      expect(result?.gemsAwarded, 3);
      expect(result?.endReason, 'completed');
      expect(result?.completedSuccessfully, isTrue);
      expect(result?.endedEarly, isFalse);
      expect(result?.rewardBreakdown.levelUp, hasLength(3));
      subscription.close();
    });

    test(
      'confirmed add time remains used when the next question omits the flag',
      () async {
        final subscription = await start();
        final controller = container.read(
          suddenDeathControllerProvider(request).notifier,
        );

        await controller.addFiveSeconds();
        await emit(
          const WsPowerUpResultEvent(
            WsPowerUpResultPayload(
              question: 'q-1',
              powerUp: 'add_time',
              addedTimeMs: 5000,
              remainingTimeMs: 9600,
            ),
          ),
        );
        await emit(WsAnswerResultEvent(_answerResult(1)));
        await emit(WsQuestionEvent(_question(2)));

        expect(current().addTimeUsed, isTrue);
        final requestsBeforeRetry = socket.sentMessages
            .where((message) => message.type == 'use_power_up')
            .length;
        await controller.addFiveSeconds();
        expect(
          socket.sentMessages
              .where((message) => message.type == 'use_power_up')
              .length,
          requestsBeforeRetry,
        );
        subscription.close();
      },
    );

    test(
      'power_up_already_used marks add time used without retrying',
      () async {
        final subscription = await start();
        final controller = container.read(
          suddenDeathControllerProvider(request).notifier,
        );

        await controller.addFiveSeconds();
        await emit(
          const WsErrorEvent(
            WsErrorPayload(
              code: 'power_up_already_used',
              message: 'add_time power-up has already been used',
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(current().addTimeUsed, isTrue);
        expect(current().isAddTimePending, isFalse);
        expect(current().errorMessage, contains('already been used'));
        expect(socket.sentMessages.last.type, 'join_game');

        socket.emit(WsQuestionEvent(_question(1)));
        await Future<void>.delayed(Duration.zero);
        expect(current().addTimeUsed, isTrue);

        final addTimeRequests = socket.sentMessages
            .where((message) => message.type == 'use_power_up')
            .length;
        await controller.addFiveSeconds();
        expect(
          socket.sentMessages
              .where((message) => message.type == 'use_power_up')
              .length,
          addTimeRequests,
        );
        subscription.close();
      },
    );

    test('failed or stale add time never changes displayed time', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();
      await emit(
        const WsPowerUpResultEvent(
          WsPowerUpResultPayload(
            question: 'q-2',
            powerUp: 'add_time',
            addedTimeMs: 5000,
            remainingTimeMs: 20000,
          ),
        ),
      );
      expect(current().remainingTimeMs, 15000);
      await emit(
        const WsErrorEvent(
          WsErrorPayload(code: 'stale_question', message: 'stale question'),
        ),
      );
      expect(current().remainingTimeMs, 15000);
      expect(current().addTimeUsed, isFalse);
      expect(current().isAddTimePending, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(socket.sentMessages.last.type, 'join_game');
      expect(current().errorMessage, isNot(contains('connection')));
      socket.emit(WsQuestionEvent(_question(1)));
      await Future<void>.delayed(Duration.zero);
      subscription.close();
    });

    test('stale answer triggers authoritative resync', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      controller.submitAnswer('a');

      await emit(
        const WsErrorEvent(
          WsErrorPayload(code: 'stale_answer', message: 'stale answer'),
        ),
      );
      expect(current().isSubmitting, isFalse);
      expect(socket.sentMessages.last.type, 'join_game');
      expect(current().errorMessage, 'stale answer');

      await emit(WsQuestionEvent(_question(1)));
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);
      expect(current().errorMessage, isNull);
      subscription.close();
    });

    test('stale power-up triggers authoritative resync', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();

      await emit(
        const WsErrorEvent(
          WsErrorPayload(code: 'stale_power_up', message: 'stale power-up'),
        ),
      );
      expect(current().isAddTimePending, isFalse);
      expect(socket.sentMessages.last.type, 'join_game');
      expect(current().remainingTimeMs, 15000);

      await emit(WsQuestionEvent(_question(1)));
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);
      subscription.close();
    });

    test('missing answer confirmation triggers resync', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      controller.submitAnswer('a');

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(current().isSubmitting, isFalse);
      expect(socket.sentMessages.last.type, 'join_game');

      await emit(WsQuestionEvent(_question(1)));
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);
      subscription.close();
    });

    test('missing add-time confirmation triggers resync', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(current().isAddTimePending, isFalse);
      expect(current().remainingTimeMs, 15000);
      expect(socket.sentMessages.last.type, 'join_game');

      await emit(WsQuestionEvent(_question(1, addTimeUsed: true)));
      expect(current().remainingTimeMs, 19800);
      expect(current().addTimeUsed, isTrue);
      subscription.close();
    });

    test('skip waits for backend result and next question', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      controller.skipQuestion();
      expect(current().currentIndex, 0);
      expect(current().skipUsed, isFalse);
      expect(current().isSubmitting, isTrue);
      final skip = socket.sentMessages.firstWhere(
        (m) => m.type == 'submit_answer',
      );
      expect(skip.data['option'], 'skip');
      expect(skip.data['question'], 'q-1');

      await emit(
        WsAnswerResultEvent(
          _answerResult(1, isCorrect: false, isSkipped: true),
        ),
      );
      expect(current().status, SuddenDeathStatus.showingResult);
      expect(current().currentIndex, 0);
      expect(current().skipUsed, isTrue);

      await emit(WsQuestionEvent(_question(2, skipUsed: true)));
      expect(current().currentQuestion?.id, 'q-2');
      expect(current().currentIndex, 1);
      expect(current().skipUsed, isTrue);
      subscription.close();
    });

    test('wallet refresh does not recreate the active session', () async {
      final subscription = await start();
      final before = container.read(
        suddenDeathControllerProvider(request).notifier,
      );

      before.skipQuestion();
      await emit(
        WsAnswerResultEvent(
          _answerResult(1, isCorrect: false, isSkipped: true),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final after = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      expect(identical(before, after), isTrue);
      expect(socket.connectCount, 1);
      expect(current().sessionId, 'session-1');
      subscription.close();
    });

    test(
      'timeout and game over are accepted only from backend frames',
      () async {
        final subscription = await start();
        await emit(
          WsAnswerResultEvent(
            _answerResult(1, isCorrect: false, isTimeout: true),
          ),
        );
        expect(current().status, SuddenDeathStatus.showingResult);
        expect(current().lastAnswerResult?.isTimeout, isTrue);
        await emit(
          const WsGameOverEvent(
            WsGameOverPayload(
              finalScore: 0,
              totalQuestions: 10,
              correctCount: 0,
              coinsEarned: 0,
              xpEarned: 0,
              gemsEarned: 0,
              newLevel: 1,
              didLevelUp: false,
              gameMode: 'sudden_death',
              endReason: 'timeout',
              endedEarly: true,
            ),
          ),
        );
        expect(current().status, SuddenDeathStatus.gameOver);
        expect(current().result?.endedEarly, isTrue);
        expect(current().result?.endReason, 'timeout');
        subscription.close();
      },
    );

    test('Q1 through Q10 always match the latest backend question', () async {
      final subscription = await start();
      for (var number = 1; number <= 10; number++) {
        expect(current().currentQuestion?.id, 'q-$number');
        expect(current().currentIndex, number - 1);
        await emit(WsAnswerResultEvent(_answerResult(number)));
        expect(current().currentQuestion?.id, 'q-$number');
        expect(current().currentIndex, number - 1);
        if (number < 10) await emit(WsQuestionEvent(_question(number + 1)));
      }
      await emit(
        const WsGameOverEvent(
          WsGameOverPayload(
            finalScore: 100,
            totalQuestions: 10,
            correctCount: 10,
            coinsEarned: 0,
            xpEarned: 0,
            gemsEarned: 0,
            newLevel: 1,
            didLevelUp: false,
            gameMode: 'sudden_death',
            endReason: 'completed',
            completedSuccessfully: true,
            endedEarly: false,
          ),
        ),
      );
      expect(current().status, SuddenDeathStatus.gameOver);
      expect(current().result?.endedEarly, isFalse);
      expect(current().result?.endReason, 'completed');
      subscription.close();
    });

    test('abandoned game_over reaches the result state', () async {
      final subscription = await start();

      await emit(
        const WsGameOverEvent(
          WsGameOverPayload(
            finalScore: 0,
            totalQuestions: 10,
            correctCount: 0,
            skippedCount: 0,
            bestStreak: 0,
            coinsEarned: 0,
            xpEarned: 0,
            gemsEarned: 0,
            newLevel: 1,
            didLevelUp: false,
            gameMode: 'sudden_death',
            endReason: 'abandoned',
            completedSuccessfully: false,
            endedEarly: true,
          ),
        ),
      );

      expect(current().status, SuddenDeathStatus.gameOver);
      expect(current().result?.endReason, 'abandoned');
      expect(current().result?.completedSuccessfully, isFalse);
      subscription.close();
    });

    test('reconnect resync preserves backend extended deadline', () async {
      final subscription = await start();
      await socket.close();
      socket.questionOnConnect = _question(1, addTimeUsed: true);
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();
      await Future<void>.delayed(Duration.zero);
      expect(current().currentQuestion?.id, 'q-1');
      expect(current().remainingTimeMs, 19800);
      expect(current().addTimeUsed, isTrue);
      expect(
        socket.sentMessages.where((message) => message.type == 'use_power_up'),
        isEmpty,
      );
      subscription.close();
    });

    test(
      'reconnect preserves confirmed add time when resync omits the flag',
      () async {
        final subscription = await start();
        final controller = container.read(
          suddenDeathControllerProvider(request).notifier,
        );
        await controller.addFiveSeconds();
        await emit(
          const WsPowerUpResultEvent(
            WsPowerUpResultPayload(
              question: 'q-1',
              powerUp: 'add_time',
              addedTimeMs: 5000,
              remainingTimeMs: 9600,
            ),
          ),
        );

        socket.questionOnConnect = _question(1);
        socket.disconnectUnexpectedly();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.connected,
        );
        expect(current().addTimeUsed, isTrue);
        subscription.close();
      },
    );

    test(
      'socket drop reconnects the same session and requires resync',
      () async {
        final subscription = await start();
        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.connected,
        );
        expect(socket.connectCount, 1);

        socket.questionOnConnect = _question(1, addTimeUsed: true);
        socket.disconnectUnexpectedly();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(socket.connectCount, 2);
        expect(current().sessionId, 'session-1');
        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.connected,
        );
        expect(current().currentQuestion?.id, 'q-1');
        expect(current().remainingTimeMs, 19800);
        expect(current().addTimeUsed, isTrue);
        subscription.close();
      },
    );

    test(
      'failed answer send reconnects and restores authoritative state',
      () async {
        final subscription = await start();
        final controller = container.read(
          suddenDeathControllerProvider(request).notifier,
        );
        socket.failNextSend = true;

        controller.submitAnswer('a');
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(socket.connectCount, 2);
        expect(current().sessionId, 'session-1');
        expect(current().currentQuestion?.id, 'q-1');
        expect(current().isSubmitting, isFalse);
        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.connected,
        );
        expect(
          socket.sentMessages.where(
            (message) => message.type == 'submit_answer',
          ),
          isEmpty,
        );
        subscription.close();
      },
    );

    test('paid action preflight reconnects before allowing debit', () async {
      final subscription = await start();
      await socket.close();
      socket.questionOnConnect = _question(1);
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );

      expect(await controller.ensureLiveConnection(), isTrue);
      expect(socket.connectCount, 2);
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);
      expect(socket.sentMessages.where((m) => m.type != 'join_game'), isEmpty);
      subscription.close();
    });

    test('app resume requests and waits for authoritative resync', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );

      final resume = controller.resyncAfterResume();
      await Future<void>.delayed(Duration.zero);
      expect(
        current().connectionStatus,
        SuddenDeathConnectionStatus.reconnecting,
      );
      expect(socket.sentMessages.last.type, 'join_game');
      expect(socket.sentMessages.last.data['session'], 'session-1');

      socket.emit(WsQuestionEvent(_question(1, addTimeUsed: true)));
      await resume;
      expect(current().connectionStatus, SuddenDeathConnectionStatus.connected);
      expect(current().remainingTimeMs, 19800);
      subscription.close();
    });

    test(
      'displayed zero requests resync even when socket looks connected',
      () async {
        final subscription = await start();
        final controller = container.read(
          suddenDeathControllerProvider(request).notifier,
        );

        controller.handleDisplayedTimerExpired();
        await Future<void>.delayed(Duration.zero);

        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.reconnecting,
        );
        expect(socket.sentMessages.last.type, 'join_game');
        expect(socket.sentMessages.last.data['session'], 'session-1');

        socket.emit(WsQuestionEvent(_question(1)));
        await Future<void>.delayed(Duration.zero);
        expect(
          current().connectionStatus,
          SuddenDeathConnectionStatus.connected,
        );
        subscription.close();
      },
    );

    test('session_not_active terminates without a reconnect loop', () async {
      final subscription = await start();
      final controller = container.read(
        suddenDeathControllerProvider(request).notifier,
      );
      await controller.addFiveSeconds();

      await emit(
        const WsErrorEvent(
          WsErrorPayload(
            code: 'session_not_active',
            message: 'session has finished or been abandoned',
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(current().status, SuddenDeathStatus.error);
      expect(current().connectionStatus, SuddenDeathConnectionStatus.gameOver);
      expect(current().isSubmitting, isFalse);
      expect(current().isAddTimePending, isFalse);
      expect(current().errorMessage, contains('finished or been abandoned'));
      expect(socket.connectCount, 1);
      subscription.close();
    });

    test('sends join_game frame with session ID on connection open', () async {
      final subscription = await start();
      expect(socket.sentMessages.first.type, 'join_game');
      expect(socket.sentMessages.first.data['session'], 'session-1');
      subscription.close();
    });

    test(
      'reuses precreated sessionId in request without calling createSession',
      () async {
        const precreatedRequest = QuizSessionRequest(
          topicId: 'accounting',
          sessionId: 'precreated-sess-xyz',
          quizType: QuestionType.suddenDeath,
        );
        final subscription = container.listen(
          suddenDeathControllerProvider(precreatedRequest),
          (_, _) {},
        );
        await container.read(
          suddenDeathControllerProvider(precreatedRequest).future,
        );
        final state = container
            .read(suddenDeathControllerProvider(precreatedRequest))
            .requireValue;
        expect(state.sessionId, 'precreated-sess-xyz');
        expect(
          socket.sentMessages.any(
            (m) =>
                m.type == 'join_game' &&
                m.data['session'] == 'precreated-sess-xyz',
          ),
          isTrue,
        );
        subscription.close();
      },
    );

    group('starting again with a precreated sessionId', () {
      const precreated = QuizSessionRequest(
        topicId: 'accounting',
        sessionId: 'precreated-sess-xyz',
        quizType: QuestionType.suddenDeath,
      );
      final provider = suddenDeathControllerProvider(precreated);

      test('play again creates a new session every time', () async {
        final subscription = container.listen(provider, (_, _) {});
        await container.read(provider.future);

        for (final expected in ['session-1', 'session-2']) {
          await emit(
            const WsGameOverEvent(
              WsGameOverPayload(
                finalScore: 0,
                totalQuestions: 10,
                correctCount: 0,
                coinsEarned: 0,
                xpEarned: 0,
                gemsEarned: 0,
                newLevel: 1,
                didLevelUp: false,
                gameMode: 'sudden_death',
                endReason: 'wrong_answer',
                endedEarly: true,
              ),
            ),
          );
          expect(
            container.read(provider).requireValue.status,
            SuddenDeathStatus.gameOver,
          );

          final controller = container.read(provider.notifier);
          // A double tap must not start two sessions.
          await Future.wait([controller.retry(), controller.retry()]);

          final state = container.read(provider).requireValue;
          expect(state.status, SuddenDeathStatus.questionActive);
          expect(state.result, isNull);
          expect(state.sessionId, expected);
          expect(socket.sentMessages.last.data['session'], expected);
        }
        subscription.close();
      });

      test('retry after session_not_active creates a new session', () async {
        final subscription = container.listen(provider, (_, _) {});
        await container.read(provider.future);
        await emit(
          const WsErrorEvent(
            WsErrorPayload(
              code: 'session_not_active',
              message: 'session has finished or been abandoned',
            ),
          ),
        );
        expect(
          container.read(provider).requireValue.status,
          SuddenDeathStatus.error,
        );

        await container.read(provider.notifier).retry();

        final state = container.read(provider).requireValue;
        expect(state.status, SuddenDeathStatus.questionActive);
        expect(state.sessionId, 'session-1');
        subscription.close();
      });
    });
  });
}
