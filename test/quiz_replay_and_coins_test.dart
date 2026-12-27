import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/network/api_client.dart';
import 'package:skillverse_app/core/network/api_config.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'mocks/auth_mock_datasource.dart';
import 'package:skillverse_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:skillverse_app/features/questions/domain/entities/answer.dart';
import 'package:skillverse_app/features/questions/domain/entities/question.dart';
import 'mocks/question_mock_datasource.dart';
import 'package:skillverse_app/features/questions/presentation/providers/question_providers.dart';
import 'mocks/quiz_mock_datasource.dart';
import 'package:skillverse_app/features/quiz/data/datasources/remote/quiz_remote_datasource.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/quiz_session_view_state.dart';
import 'package:skillverse_app/features/quiz/presentation/screens/quiz_screen.dart';
import 'mocks/wallet_mock_datasource.dart';
import 'package:skillverse_app/features/wallet/domain/entities/currency_type.dart';
import 'package:skillverse_app/features/wallet/presentation/providers/wallet_providers.dart';

const _mcqRequest = QuizSessionRequest(
  topicId: 'accounting',
  quizType: QuestionType.mcq,
);

/// A server with two-question MCQ games (`game-1`, `game-2`, ...). [onComplete]
/// answers each finished game it is sent; [sent] keeps those requests.
class _McqServer {
  final http.Response Function(int attempt) onComplete;
  final List<Map<String, dynamic>> sent = [];
  int games = 0;

  _McqServer(this.onComplete);

  static http.Response ok(Object data) => _json(200, {'data': data});
  static http.Response refused() => _json(409, {'message': 'session expired'});

  static http.Response _json(int status, Map<String, dynamic> body) =>
      http.Response(
        jsonEncode({'success': status == 200, ...body}),
        status,
        headers: {'content-type': 'application/json'},
      );

  Future<ProviderContainer> container() async {
    final storage = await LocalStorageService.create();
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/quiz/sessions/create')) {
        games++;
        return ok({
          'session': 'game-$games',
          'game_mode': 'mcq',
          'total_questions': 2,
          'questions': [
            for (final n in [1, 2])
              {
                'question': 'g$games-q$n',
                'prompt': 'Question $n',
                'points': 10,
                'correct_option': 'a',
                'options': [
                  for (final o in ['a', 'b', 'c', 'd'])
                    {'option': o, 'text': 'Option $o'},
                ],
              },
          ],
        });
      }
      if (request.url.path.endsWith('/quiz/sessions/complete')) {
        sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        return onComplete(sent.length);
      }
      return ok({});
    });
    final container = ProviderContainer(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        quizDatasourceProvider.overrideWithValue(
          QuizRemoteDatasource(
            apiClient: ApiClient(
              config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
              storage: storage,
              httpClient: client,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }
}

/// Opens the MCQ game like its screen does and answers every question.
Future<ProviderSubscription<AsyncValue<QuizSessionViewState>>> _playMcq(
  ProviderContainer container,
) async {
  final screen = container.listen(
    quizControllerProvider(_mcqRequest),
    (_, _) {},
  );
  final game = await container.read(quizControllerProvider(_mcqRequest).future);
  for (final question in game.questions) {
    await container
        .read(quizControllerProvider(_mcqRequest).notifier)
        .submitAnswer(
          McqAnswer(questionId: question.id, selectedOptionId: 'a'),
        );
  }
  return screen;
}

/// The MCQ controller of a finished game that could not be sent.
class _UnsentGameController extends QuizController {
  int retries = 0;

  @override
  Future<QuizSessionViewState> build(QuizSessionRequest request) async =>
      const QuizSessionViewState(
        topicId: 'accounting',
        quizType: QuestionType.mcq,
        questions: [],
        currentIndex: 0,
        records: [],
        isSubmittingResult: false,
        result: null,
        completionError: 'Could not send',
      );

  @override
  Future<void> retryCompletion() async => retries++;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('wallet debit updates balance in real time', () async {
    final storage = await LocalStorageService.create();
    final container = ProviderContainer(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        authDatasourceProvider.overrideWithValue(AuthMockDatasource()),
        walletDatasourceProvider.overrideWithValue(WalletMockDatasource()),
      ],
    );
    addTearDown(container.dispose);

    // Log in default seeded user
    await container
        .read(authControllerProvider.notifier)
        .login(email: 'test@example.com', password: 'password123');

    // Credit coins to wallet
    await container
        .read(walletControllerProvider.notifier)
        .credit(
          currency: CurrencyType.coins,
          amount: 100,
          reason: 'Starter test coins',
        );

    final balance1 = await container.read(walletControllerProvider.future);
    expect(balance1.coins, 100);

    // Debit for power-up
    final didDebit = await container
        .read(walletControllerProvider.notifier)
        .debit(
          currency: CurrencyType.coins,
          amount: 20,
          reason: 'In-game power-up: 50:50',
        );

    expect(didDebit, isTrue);
    final balance2 = await container.read(walletControllerProvider.future);
    expect(balance2.coins, 80);
  });

  test(
    'QuizController auto-disposes so a topic can be replayed cleanly',
    () async {
      final storage = await LocalStorageService.create();
      final container = ProviderContainer(
        overrides: [
          localStorageServiceProvider.overrideWithValue(storage),
          questionDatasourceProvider.overrideWithValue(
            QuestionMockDatasource(),
          ),
          quizDatasourceProvider.overrideWithValue(QuizMockDatasource()),
        ],
      );
      addTearDown(container.dispose);

      const request = QuizSessionRequest(
        topicId: 'accounting-chapter-1-topic-1',
        quizType: QuestionType.mcq,
      );

      // Read provider with subscription to simulate active screen
      final sub1 = container.listen(
        quizControllerProvider(request),
        (previous, next) {},
      );
      await container.pump();

      final state1 = container.read(quizControllerProvider(request));
      expect(state1.isLoading, isTrue);

      // Close subscription (simulating screen exit)
      sub1.close();
      await container.pump();

      // Opening again starts a fresh instance rather than keeping dead state
      final sub2 = container.listen(
        quizControllerProvider(request),
        (previous, next) {},
      );
      final state2 = container.read(quizControllerProvider(request));
      expect(state2.valueOrNull?.result, isNull);
      sub2.close();
    },
  );

  group('a finished MCQ game that could not be sent', () {
    test('is kept, and Retry sends the same answers', () async {
      final server = _McqServer(
        (attempt) => attempt == 1
            ? throw http.ClientException('offline')
            : _McqServer.ok({'final_score': 20, 'correct_count': 2}),
      );
      final container = await server.container();
      final screen = await _playMcq(container);

      expect(screen.read().requireValue.completionError, isNotNull);
      expect(screen.read().requireValue.result, isNull);

      await container
          .read(quizControllerProvider(_mcqRequest).notifier)
          .retryCompletion();

      final result = screen.read().requireValue.result;
      expect(result?.score.earnedPoints, 20);
      expect(screen.read().requireValue.completionError, isNull);
      expect(server.games, 1);
      expect(server.sent, hasLength(2));
      expect(server.sent.last, server.sent.first);
      expect(server.sent.last['session'], 'game-1');
      expect(server.sent.last['answers'], hasLength(2));
    });

    test('is not mixed into the next game', () async {
      final server = _McqServer(
        (attempt) => attempt == 1
            ? throw http.ClientException('offline')
            : _McqServer.ok({'final_score': 20}),
      );
      final container = await server.container();
      final screen = await _playMcq(container);
      screen.close(); // leaves instead of retrying
      await container.pump();

      await _playMcq(container);

      expect(server.games, 2);
      expect(server.sent.last['session'], 'game-2');
      expect(
        [for (final a in server.sent.last['answers'] as List) a['question']],
        ['g2-q1', 'g2-q2'],
      );
    });

    test('is not sent again when the server refused it', () async {
      final server = _McqServer((_) => _McqServer.refused());
      final container = await server.container();
      final screen = await _playMcq(container);

      expect(screen.read().hasError, isTrue);
      await container
          .read(quizControllerProvider(_mcqRequest).notifier)
          .retryCompletion();
      expect(server.sent, hasLength(1));
    });

    testWidgets('shows a Retry button that sends it again', (tester) async {
      final controller = _UnsentGameController();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [quizControllerProvider.overrideWith(() => controller)],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const QuizScreen(
              topicId: 'accounting',
              quizType: QuestionType.mcq,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Could not send'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(controller.retries, 1);
    });
  });
}
