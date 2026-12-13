import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/network/api_client.dart';
import 'package:skillverse_app/core/network/api_config.dart';
import 'package:skillverse_app/core/network/backend_topic_mapper.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/core/storage/storage_keys.dart';
import 'package:skillverse_app/features/chapters/data/datasources/catalog_chapter_datasource.dart';
import 'package:skillverse_app/features/chapters/data/datasources/chapter_datasource.dart';
import 'package:skillverse_app/features/chapters/data/models/chapter_model.dart';
import 'package:skillverse_app/features/chapters/data/models/topic_model.dart';
import 'package:skillverse_app/features/chapters/presentation/providers/chapter_providers.dart';
import 'package:skillverse_app/features/learning_paths/data/datasources/catalog_learning_path_datasource.dart';
import 'package:skillverse_app/features/learning_paths/data/datasources/learning_path_datasource.dart';
import 'package:skillverse_app/features/learning_paths/data/datasources/remote/subject_catalog_remote_datasource.dart';
import 'package:skillverse_app/features/learning_paths/data/models/learning_path_model.dart';
import 'package:skillverse_app/features/learning_paths/domain/entities/learning_path.dart';
import 'package:skillverse_app/features/learning_paths/domain/entities/subject_catalog.dart';
import 'package:skillverse_app/features/learning_paths/presentation/providers/learning_path_providers.dart';
import 'package:skillverse_app/features/practice/presentation/providers/practice_providers.dart';
import 'package:skillverse_app/features/practice/presentation/screens/practice_screen.dart';
import 'package:skillverse_app/features/questions/domain/entities/question.dart';
import 'package:skillverse_app/features/questions/presentation/providers/question_providers.dart';
import 'package:skillverse_app/features/quiz/data/datasources/remote/quiz_remote_datasource.dart';
import 'package:skillverse_app/features/quiz/data/datasources/remote/sudden_death_remote_datasource.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:skillverse_app/features/quiz/presentation/providers/sudden_death_providers.dart';
import 'package:skillverse_app/shared/widgets/app_button.dart';

class _FakeLocalStorage implements LocalStorageService {
  final Map<String, String> _map = {StorageKeys.authToken: 'test-token'};

  @override
  String? getString(String key) => _map[key];

  @override
  Future<bool> setString(String key, String value) async {
    _map[key] = value;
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
  Future<bool> remove(String key) async {
    _map.remove(key);
    return true;
  }
}

class _TestLearningPathDatasource implements LearningPathDatasource {
  @override
  Future<List<LearningPathModel>> getLearningPaths() async {
    return const [
      LearningPathModel(
        id: 'accounting',
        title: 'Accounting & Finance',
        description: 'Test Accounting',
        difficulty: LearningPathDifficulty.beginner,
        topicCount: 1,
      ),
      LearningPathModel(
        id: 'web-dev',
        title: 'Web Development',
        description: 'Test Web Dev',
        difficulty: LearningPathDifficulty.beginner,
        topicCount: 1,
      ),
    ];
  }
}

class _TestChapterDatasource implements ChapterDatasource {
  @override
  Future<List<ChapterModel>> getChapters(String learningPathId) async {
    if (learningPathId == 'accounting') {
      return const [
        ChapterModel(
          id: 'accounting-basics',
          learningPathId: 'accounting',
          title: 'Basic Accounting',
          description: 'Basic Chapter',
          order: 1,
          topicCount: 1,
        ),
      ];
    }
    return const [
      ChapterModel(
        id: 'web-basics',
        learningPathId: 'web-dev',
        title: 'HTML & CSS',
        description: 'Web Chapter',
        order: 1,
        topicCount: 1,
      ),
    ];
  }

  @override
  Future<ChapterModel?> getChapterById(String chapterId) async => null;

  @override
  Future<List<TopicModel>> getTopics(String chapterId) async {
    if (chapterId == 'accounting-basics') {
      return const [
        TopicModel(
          id: 'accounting-ledger',
          chapterId: 'accounting-basics',
          title: 'General Ledger',
          order: 1,
          isCompleted: false,
        ),
      ];
    }
    return const [
      TopicModel(
        id: 'web-tags',
        chapterId: 'web-basics',
        title: 'HTML Tags',
        order: 1,
        isCompleted: false,
      ),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Topic Mapping & Game Mode Strings', () {
    test(
      'mapToBackendTopicId maps frontend topics to backend subject codes',
      () {
        expect(mapToBackendTopicId('accounting'), 'accounts');
        expect(mapToBackendTopicId('accounting-basics'), 'accounts');
        expect(mapToBackendTopicId('accounting-journal'), 'accounts');
        expect(mapToBackendTopicId('Accounting-Ledger'), 'accounts');
        expect(mapToBackendTopicId('economics'), 'economics');
        expect(mapToBackendTopicId('maths'), 'maths1');
        expect(mapToBackendTopicId('statistics'), 'maths2');
      },
    );

    test('mapToBackendTopicId maps math sub-topics to maths1', () {
      expect(mapToBackendTopicId('math'), 'maths1');
      expect(mapToBackendTopicId('maths'), 'maths1');
      expect(mapToBackendTopicId('mathematics'), 'maths1');
      expect(mapToBackendTopicId('math-basics'), 'maths1');
    });

    test('mapToBackendTopicId preserves unrelated subjects', () {
      expect(mapToBackendTopicId('web-dev'), 'web-dev');
      expect(mapToBackendTopicId('python-basics'), 'python-basics');
      expect(mapToBackendTopicId('data-science'), 'data-science');
    });

    test(
      'isBackendSupportedAccountingTopic correctly identifies backend-supported topics',
      () {
        expect(isBackendSupportedAccountingTopic('accounting'), isTrue);
        expect(isBackendSupportedAccountingTopic('accounting-basics'), isTrue);
        expect(isBackendSupportedAccountingTopic('maths'), isTrue);
        expect(isBackendSupportedAccountingTopic('mathematics'), isTrue);
        expect(isBackendSupportedAccountingTopic('web-dev'), isFalse);
        expect(isBackendSupportedAccountingTopic(null), isFalse);
        expect(isBackendSupportedAccountingTopic(''), isFalse);
      },
    );

    test(
      'QuestionTypeBackendValue maps all modes to exact backend wire strings',
      () {
        expect(QuestionType.mcq.backendGameMode, 'mcq');
        expect(
          QuestionType.matchTheFollowing.backendGameMode,
          'match_the_following',
        );
        expect(QuestionType.sortItRight.backendGameMode, 'sort_it_out');
        expect(QuestionType.suddenDeath.backendGameMode, 'sudden_death');
      },
    );
  });

  group('gameModeAvailabilityProvider Unit Tests', () {
    test('Before topic selection: all game modes are disabled with reason', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final availability = container.read(gameModeAvailabilityProvider(null));

      for (final mode in practicePlayableModes) {
        expect(availability[mode]?.isEnabled, isFalse);
        expect(availability[mode]?.reason, 'Select a topic first');
      }
    });

    test('When accounting topic is selected: all 4 modes are enabled', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final availability = container.read(
        gameModeAvailabilityProvider('accounting-basics'),
      );

      expect(availability[QuestionType.mcq]?.isEnabled, isTrue);
      expect(availability[QuestionType.mcq]?.reason, isNull);

      expect(availability[QuestionType.matchTheFollowing]?.isEnabled, isTrue);
      expect(availability[QuestionType.matchTheFollowing]?.reason, isNull);

      expect(availability[QuestionType.sortItRight]?.isEnabled, isTrue);
      expect(availability[QuestionType.sortItRight]?.reason, isNull);

      expect(availability[QuestionType.suddenDeath]?.isEnabled, isTrue);
      expect(availability[QuestionType.suddenDeath]?.reason, isNull);
    });

    test(
      'When non-accounting topic is selected: all modes are disabled with helpful reason',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final availability = container.read(
          gameModeAvailabilityProvider('web-dev'),
        );

        for (final mode in practicePlayableModes) {
          expect(availability[mode]?.isEnabled, isFalse);
          expect(
            availability[mode]?.reason,
            'Not available for this topic yet',
          );
        }
      },
    );

    test(
      'CRITICAL REGRESSION: availability is independent of generic questionsForTopicProvider',
      () {
        final container = ProviderContainer(
          overrides: [
            questionsForTopicProvider('accounting').overrideWith(
              (ref) async => [
                const McqQuestion(
                  id: 'q1',
                  topicId: 'accounting',
                  prompt: 'What is cash?',
                  points: 10,
                  options: [
                    QuestionOption(id: 'a', text: 'Asset'),
                    QuestionOption(id: 'b', text: 'Liability'),
                  ],
                  correctOptionId: 'a',
                ),
              ],
            ),
          ],
        );
        addTearDown(container.dispose);

        final availability = container.read(
          gameModeAvailabilityProvider('accounting'),
        );
        expect(availability[QuestionType.mcq]?.isEnabled, isTrue);
        expect(availability[QuestionType.matchTheFollowing]?.isEnabled, isTrue);
        expect(availability[QuestionType.sortItRight]?.isEnabled, isTrue);
        expect(availability[QuestionType.suddenDeath]?.isEnabled, isTrue);
      },
    );
  });

  group('Subjects, chapters and topics from the database (GET /subjects)', () {
    // Shaped like the real catalog (SkillVerse-SQL_Migration seeds/sql).
    final fake = _FakeSubjectCatalogDatasource(_dbCatalog());
    SubjectCatalogRepository repo() => SubjectCatalogRepository(fake);

    test('every subject with questions is listed, in database order', () async {
      final paths = await CatalogLearningPathDatasource(
        repo,
      ).getLearningPaths();
      expect(paths.map((p) => p.id).toList(), [
        'accounting', // older app ids kept for saved selections
        'economics',
        'maths',
        'maths2',
        'mental-maths',
      ]);
      expect(paths.map((p) => p.title).toList(), [
        'Book-Keeping and Accountancy',
        'Economics',
        'Mathematics & Statistics Part 1',
        'Mathematics & Statistics Part 2',
        'Mental Maths',
      ]);
      expect(paths[2].description, contains('MCQ · Sort It Out'));
    });

    test(
      'identical subject names retain their distinct grades and IDs',
      () async {
        final catalog = SubjectCatalogRepository(
          _FakeSubjectCatalogDatasource([
            const SubjectCatalog(
              code: 'economics',
              name: 'Economics',
              grade: 11,
              chapters: [
                CatalogChapter(
                  chapterNo: 1,
                  title: 'Intro',
                  counts: {'mcq': 1},
                ),
              ],
            ),
            const SubjectCatalog(
              code: 'economics12',
              name: 'Economics',
              grade: 12,
              chapters: [
                CatalogChapter(
                  chapterNo: 1,
                  title: 'Intro',
                  counts: {'mcq': 1},
                ),
              ],
            ),
          ]),
        );
        final paths = await CatalogLearningPathDatasource(
          () => catalog,
        ).getLearningPaths();
        expect(paths.map((p) => p.title), ['Economics', 'Economics']);
        expect(paths.map((p) => p.grade), [11, 12]);
        expect(paths.map((p) => p.id).toSet(), hasLength(2));
        expect(LearningPathModel.fromJson(paths.last.toJson()).grade, 12);
      },
    );

    test('a subject lists "All chapters" and then its real chapters', () async {
      final ds = CatalogChapterDatasource(repo);
      final chapters = await ds.getChapters('accounting');
      expect(chapters.map((c) => c.title).toList(), [
        CatalogChapterDatasource.allChaptersTitle,
        'Introduction to Book-keeping and Accountancy',
        'Ledger',
        'Single Entry System',
      ]);
      // Backend subject codes work as well as the app's ids.
      expect(await ds.getChapters('accounts'), chapters);

      final ledger = await ds.getTopics(chapters[2].id);
      expect(ledger.single.id, 'accounts--ch4');
      final all = await ds.getTopics(chapters.first.id);
      expect(all.single.id, 'accounts--all');

      final mental = await ds.getChapters('mental-maths');
      expect(mental.last.title, 'Mixed: All Operations');
      expect(
        (await ds.getTopics(mental.last.id)).single.id,
        'mental_maths--ch4',
      );
    });

    test('subjects that are not in the database have no chapters', () async {
      final ds = CatalogChapterDatasource(repo);
      for (final removed in const [
        'web-dev',
        'data-science',
        'ai-ml',
        'cybersecurity',
      ]) {
        expect(await ds.getChapters(removed), isEmpty, reason: removed);
      }
    });

    test('a topic id sends its subject and chapter to the server', () {
      expect(mapToBackendTopicId('maths2--ch7'), 'maths2');
      expect(backendChapterNoForTopic('maths2--ch7'), 7);
      expect(mapToBackendTopicId('mental_maths--all'), 'mental_maths');
      expect(backendChapterNoForTopic('mental_maths--all'), isNull);
      expect(mapToBackendTopicId('economics--ch10'), 'economics');
      // Older ids still work.
      expect(backendChapterNoForTopic('mental-maths-hard'), 3);
      expect(mapToBackendTopicId('accounting'), 'accounts');
    });

    test('only modes with questions in the database are open', () async {
      final container = ProviderContainer(
        overrides: [subjectCatalogDatasourceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);
      await container.read(subjectCatalogProvider.future);

      Map<QuestionType, bool> open(String topicId) => {
        for (final e
            in container.read(gameModeAvailabilityProvider(topicId)).entries)
          e.key: e.value.isEnabled,
      };

      expect(open('maths1--ch1'), {
        QuestionType.mcq: true,
        QuestionType.matchTheFollowing: false,
        QuestionType.sortItRight: true,
        QuestionType.suddenDeath: false,
      });
      expect(open('accounts--ch4')[QuestionType.matchTheFollowing], isFalse);
      expect(open('accounts--all')[QuestionType.matchTheFollowing], isTrue);
      expect(open('economics--all')[QuestionType.suddenDeath], isTrue);
      expect(open('economics--all')[QuestionType.matchTheFollowing], isFalse);
      expect(open('mental_maths--ch4')[QuestionType.mcq], isFalse);
      expect(open('mental_maths--ch4')[QuestionType.sortItRight], isTrue);
      final sd = container.read(
        gameModeAvailabilityProvider('maths1--ch1'),
      )[QuestionType.suddenDeath]!;
      expect(sd.reason, contains('No Sudden Death questions'));
    });

    test('GET /subjects is parsed and a failed load is retried', () async {
      var calls = 0;
      final client = MockClient((request) async {
        expect(request.url.path, endsWith('/subjects'));
        calls++;
        if (calls == 1) return http.Response('oops', 500);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'topic_id': 'economics',
                'name': 'Economics',
                'grade': 11,
                'locked': true,
                'pack_product_ids': ['pack_eco'],
                'chapters': [
                  {
                    'chapter_no': 2,
                    'title': 'Money',
                    'counts': {'mcq': 55, 'sort_it_out': 26},
                  },
                ],
              },
            ],
          }),
          200,
        );
      });
      final repository = SubjectCatalogRepository(
        SubjectCatalogRemoteDatasource(apiClient: _catalogApi(client)),
      );
      await expectLater(repository.load(), throwsA(anything));
      final subjects = await repository.load();
      expect(calls, 2);
      final eco = subjects.single;
      expect(eco.code, 'economics');
      expect(eco.locked, isTrue);
      expect(eco.chapter(2)!.countFor('mcq'), 55);
      expect(eco.chapter(2)!.countFor('match_the_following'), 0);
    });
  });

  group('Play Setup Screen — UI & Interaction Tests', () {
    void setWindowSize(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
    }

    Widget buildPlayScreen({required ProviderContainer container}) {
      final router = GoRouter(
        initialLocation: '/play',
        routes: [
          GoRoute(
            path: '/play',
            builder: (context, state) => const PlaySetupScreen(),
          ),
          GoRoute(
            path: '/quiz/:topicId/:quizType',
            builder: (context, state) => Scaffold(
              body: Text(
                'Quiz Destination: ${state.pathParameters["quizType"]}',
              ),
            ),
          ),
          GoRoute(
            path: '/sudden-death/:topicId',
            builder: (context, state) =>
                const Scaffold(body: Text('Sudden Death Destination')),
          ),
        ],
      );

      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
        ),
      );
    }

    testWidgets('A game can be picked before the topic, but Play waits', (
      tester,
    ) async {
      setWindowSize(tester);
      final fakeStorage = _FakeLocalStorage();
      final container = ProviderContainer(
        overrides: [
          localStorageServiceProvider.overrideWithValue(fakeStorage),
          learningPathDatasourceProvider.overrideWithValue(
            _TestLearningPathDatasource(),
          ),
          chapterDatasourceProvider.overrideWithValue(_TestChapterDatasource()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildPlayScreen(container: container));
      await tester.pumpAndSettle();

      // The heading, and the button (which still says to choose a game).
      expect(find.text('Choose a game'), findsNWidgets(2));
      // The games are always tappable: no "select a topic first" on them.
      expect(find.text('Select a topic first'), findsNothing);
      expect(
        find.text('Pick a subject, chapter and topic to practise.'),
        findsOneWidget,
      );

      var startBtn = tester.widget<AppButton>(find.byType(AppButton));
      expect(startBtn.onPressed, isNull);

      await tester.tap(find.byKey(const Key('play-mode-matching')));
      await tester.pumpAndSettle();
      // The button now says what it will play, but still needs a topic.
      expect(find.text('Play Match'), findsOneWidget);
      expect(find.text('Choose a game'), findsOneWidget); // just the heading
      startBtn = tester.widget<AppButton>(find.byType(AppButton));
      expect(startBtn.onPressed, isNull);
    });

    testWidgets(
      'Your current subject is filled in, and a lone chapter and topic are picked: one tap on a game is enough',
      (tester) async {
        setWindowSize(tester);
        final fakeStorage = _FakeLocalStorage();
        await fakeStorage.setString(
          StorageKeys.selectedLearningPathId,
          'accounting',
        );
        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(fakeStorage),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        // No dropdown was touched, yet subject, chapter and topic are set.
        expect(find.text('Accounting & Finance'), findsOneWidget);
        expect(find.text('Basic Accounting'), findsOneWidget);
        expect(find.text('General Ledger'), findsOneWidget);
        expect(
          find.text('Pick a subject, chapter and topic to practise.'),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('play-mode-sortItOut')));
        await tester.pumpAndSettle();
        expect(find.text('Play Sort It Out'), findsOneWidget);
        final startBtn = tester.widget<AppButton>(find.byType(AppButton));
        expect(startBtn.onPressed, isNotNull);
      },
    );

    testWidgets('Play distinguishes duplicate subject names by class', (
      tester,
    ) async {
      setWindowSize(tester);
      final container = ProviderContainer(
        overrides: [
          localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
          learningPathsProvider.overrideWith(
            (ref) async => const [
              LearningPath(
                id: 'economics12',
                title: 'Economics',
                description: '',
                difficulty: LearningPathDifficulty.beginner,
                topicCount: 1,
                grade: 12,
              ),
              LearningPath(
                id: 'economics',
                title: 'Economics',
                description: '',
                difficulty: LearningPathDifficulty.beginner,
                topicCount: 1,
                grade: 11,
              ),
            ],
          ),
          chapterDatasourceProvider.overrideWithValue(_TestChapterDatasource()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(buildPlayScreen(container: container));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('play-subject-dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('Class 11'), findsWidgets);
      expect(find.text('Class 12'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('play-subject-economics12')).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Class 12'), findsOneWidget);
      expect(find.text('Economics'), findsOneWidget);
    });

    testWidgets(
      'Accounting topic enables all 4 game modes and allows mode selection',
      (tester) async {
        setWindowSize(tester);
        final fakeStorage = _FakeLocalStorage();
        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(fakeStorage),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        // 1. Select Subject: Accounting
        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        // 2. Select Chapter: Basic Accounting
        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        // 3. Select Topic: General Ledger
        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        expect(find.text('Select a topic first'), findsNothing);
        expect(find.text('MCQ'), findsOneWidget);
        expect(find.text('Match'), findsOneWidget);
        expect(find.text('Sort It Out'), findsOneWidget);
        expect(find.text('Sudden Death'), findsOneWidget);

        var startBtn = tester.widget<AppButton>(find.byType(AppButton));
        expect(startBtn.onPressed, isNull);

        await tester.tap(find.byKey(const Key('play-mode-matching')));
        await tester.pumpAndSettle();

        startBtn = tester.widget<AppButton>(find.byType(AppButton));
        expect(startBtn.onPressed, isNotNull);
      },
    );

    testWidgets(
      'Every database subject and chapter can be picked in Play mode',
      (tester) async {
        setWindowSize(tester);
        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            subjectCatalogDatasourceProvider.overrideWithValue(
              _FakeSubjectCatalogDatasource(_dbCatalog()),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        for (final name in const [
          'Book-Keeping and Accountancy',
          'Economics',
          'Mathematics & Statistics Part 1',
          'Mathematics & Statistics Part 2',
          'Mental Maths',
        ]) {
          expect(find.text(name), findsWidgets, reason: name);
        }
        expect(find.text('Nothing seeded yet'), findsNothing);
        await tester.tap(find.text('Mathematics & Statistics Part 2').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        expect(find.text('All chapters (mixed)'), findsWidgets);
        await tester.tap(find.text('Probability').last);
        await tester.pumpAndSettle();

        // One topic per chapter: picked automatically.
        expect(find.text('Select a topic first'), findsNothing);
        final open = container.read(
          gameModeAvailabilityProvider('maths2--ch7'),
        );
        expect(open[QuestionType.mcq]!.isEnabled, isTrue);
        expect(open[QuestionType.suddenDeath]!.isEnabled, isFalse);
      },
    );

    testWidgets('Changing subject/chapter/topic resets selected mode', (
      tester,
    ) async {
      setWindowSize(tester);
      final fakeStorage = _FakeLocalStorage();
      final container = ProviderContainer(
        overrides: [
          localStorageServiceProvider.overrideWithValue(fakeStorage),
          learningPathDatasourceProvider.overrideWithValue(
            _TestLearningPathDatasource(),
          ),
          chapterDatasourceProvider.overrideWithValue(_TestChapterDatasource()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildPlayScreen(container: container));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('play-subject-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accounting & Finance').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Basic Accounting').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('play-topic-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('General Ledger').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('play-mode-sortItOut')));
      await tester.pumpAndSettle();

      var startBtn = tester.widget<AppButton>(find.byType(AppButton));
      expect(startBtn.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('play-subject-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Web Development').last);
      await tester.pumpAndSettle();

      startBtn = tester.widget<AppButton>(find.byType(AppButton));
      expect(startBtn.onPressed, isNull);
    });

    testWidgets(
      'Session creation fails with graceful error: no crash, selection retained, SnackBar shown',
      (tester) async {
        setWindowSize(tester);
        late Map<String, dynamic> capturedBody;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': false,
                'message':
                    'no match_the_following questions found for the selected topic',
              }),
              404,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            quizDatasourceProvider.overrideWithValue(
              QuizRemoteDatasource(apiClient: apiClient),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-matching')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pumpAndSettle();

        expect(capturedBody['topic'], 'accounts');
        expect(capturedBody['game_mode'], 'match_the_following');
        expect(capturedBody['abandon_stale'], isTrue);

        expect(
          find.text('Match is not available for this topic yet.'),
          findsOneWidget,
        );
        expect(find.text('Choose a game'), findsOneWidget);
        expect(find.byKey(const Key('play-mode-matching')), findsOneWidget);
      },
    );

    testWidgets(
      'Double tap protection: Start button shows Starting game... and blocks concurrent clicks',
      (tester) async {
        setWindowSize(tester);
        int requestCount = 0;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            requestCount++;
            await Future.delayed(const Duration(milliseconds: 100));
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'session': 'sess-123',
                  'topic': 'accounting',
                  'game_mode': 'sort_it_out',
                  'total_questions': 10,
                  'time_limit_sec': 70,
                  'time_limit_per_question_sec': 7,
                  'questions': [
                    {
                      'question': 'q-sort-1',
                      'prompt': 'Depreciation',
                      'points': 20,
                      'options': [
                        {'option': 'a', 'text': 'Debit'},
                        {'option': 'b', 'text': 'Credit'},
                      ],
                      'correct_option': 'a',
                      'pair_type': 'credit_debit',
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            quizDatasourceProvider.overrideWithValue(
              QuizRemoteDatasource(apiClient: apiClient),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-sortItOut')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pump(const Duration(milliseconds: 10));

        expect(find.text('Starting game...'), findsOneWidget);
        final inFlightBtn = tester.widget<AppButton>(find.byType(AppButton));
        expect(inFlightBtn.onPressed, isNull);

        await tester.tap(find.byType(AppButton));
        await tester.pumpAndSettle();

        expect(requestCount, 1);
      },
    );

    testWidgets(
      'MCQ Start sends game_mode=mcq and navigates to quiz destination',
      (tester) async {
        setWindowSize(tester);
        late Map<String, dynamic> capturedBody;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'session': 'sess-mcq-1',
                  'topic': 'accounting',
                  'game_mode': 'mcq',
                  'total_questions': 10,
                  'time_limit_sec': 150,
                  'questions': [
                    {
                      'question': 'q-mcq-1',
                      'prompt': 'What is accounting?',
                      'points': 10,
                      'options': [
                        {'option': 'a', 'text': 'Recording transactions'},
                        {'option': 'b', 'text': 'Cooking'},
                      ],
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            quizDatasourceProvider.overrideWithValue(
              QuizRemoteDatasource(apiClient: apiClient),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-mcq')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pumpAndSettle();

        expect(capturedBody['topic'], 'accounts');
        expect(capturedBody['game_mode'], 'mcq');
        expect(find.text('Quiz Destination: mcq'), findsOneWidget);
      },
    );

    testWidgets(
      'Sudden Death Start sends game_mode=sudden_death and navigates to sudden death destination',
      (tester) async {
        setWindowSize(tester);
        late Map<String, dynamic> capturedBody;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'session': 'sess-sd-1',
                  'topic': 'accounting',
                  'game_mode': 'sudden_death',
                  'total_questions': 10,
                  'time_limit_sec': 150,
                  'questions': [
                    {
                      'question': 'q-sd-1',
                      'prompt': 'SD Question',
                      'points': 10,
                      'options': [
                        {'option': 'a', 'text': 'Option A'},
                        {'option': 'b', 'text': 'Option B'},
                      ],
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            suddenDeathDatasourceProvider.overrideWithValue(
              SuddenDeathRemoteDatasource(
                apiClient: apiClient,
                storage: _FakeLocalStorage(),
                apiConfig: const ApiConfig(
                  baseUrl: 'http://localhost:8080/api/v1',
                ),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-suddenDeath')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pumpAndSettle();

        expect(capturedBody['topic'], 'accounts');
        expect(capturedBody['game_mode'], 'sudden_death');
        expect(find.text('Sudden Death Destination'), findsOneWidget);
      },
    );

    testWidgets(
      'Sort It Out Start sends game_mode=sort_it_out and navigates to sort it out destination',
      (tester) async {
        setWindowSize(tester);
        late Map<String, dynamic> capturedBody;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'session': 'sess-sort-1',
                  'topic': 'accounting',
                  'game_mode': 'sort_it_out',
                  'total_questions': 1,
                  'questions': [
                    {
                      'id': 'q-sort-1',
                      'title': 'Sort Title',
                      'description': 'Sort Desc',
                      'categories': ['Cat A', 'Cat B'],
                      'cards': [
                        {
                          'id': 'c-1',
                          'text': 'Card 1',
                          'correct_category': 'Cat A',
                        },
                      ],
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            quizDatasourceProvider.overrideWithValue(
              QuizRemoteDatasource(apiClient: apiClient),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-sortItOut')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pumpAndSettle();

        expect(capturedBody['topic'], 'accounts');
        expect(capturedBody['game_mode'], 'sort_it_out');
        expect(find.text('Quiz Destination: sortItOut'), findsOneWidget);
      },
    );

    testWidgets(
      'Match the Following Start sends game_mode=match_the_following and navigates to match destination',
      (tester) async {
        setWindowSize(tester);
        late Map<String, dynamic> capturedBody;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/quiz/sessions/create')) {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'session': 'sess-match-1',
                  'topic': 'accounting',
                  'game_mode': 'match_the_following',
                  'total_boards': 1,
                  'boards': [
                    {
                      'id': 'b-1',
                      'pairs': [
                        {'left': 'Assets', 'right': 'Things owned'},
                      ],
                    },
                  ],
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final apiClient = ApiClient(
          config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
          storage: _FakeLocalStorage(),
          httpClient: mockClient,
        );

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(_FakeLocalStorage()),
            learningPathDatasourceProvider.overrideWithValue(
              _TestLearningPathDatasource(),
            ),
            chapterDatasourceProvider.overrideWithValue(
              _TestChapterDatasource(),
            ),
            quizDatasourceProvider.overrideWithValue(
              QuizRemoteDatasource(apiClient: apiClient),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildPlayScreen(container: container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-subject-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounting & Finance').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-chapter-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basic Accounting').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-topic-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General Ledger').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-mode-matching')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play-start-button')));
        await tester.pumpAndSettle();

        expect(capturedBody['topic'], 'accounts');
        expect(capturedBody['game_mode'], 'match_the_following');
        expect(find.text('Quiz Destination: matching'), findsOneWidget);
      },
    );
  });
}

class _FakeSubjectCatalogDatasource implements SubjectCatalogDatasource {
  final List<SubjectCatalog> subjects;
  _FakeSubjectCatalogDatasource(this.subjects);

  @override
  Future<List<SubjectCatalog>> getSubjects() async => subjects;
}

/// MCQ, Sudden Death, Sort It Out items, Match pairs.
Map<String, int> _c(int mcq, int sd, int sort, int match) => {
  if (mcq > 0) 'mcq': mcq,
  if (sd > 0) 'sudden_death': sd,
  if (sort > 0) 'sort_it_out': sort,
  if (match > 0) 'match_the_following': match,
};

SubjectCatalog _subject(
  String code,
  String name,
  Map<int, (String, Map<String, int>)> chapters,
) => SubjectCatalog(
  code: code,
  name: name,
  grade: 11,
  chapters: [
    for (final e in chapters.entries)
      CatalogChapter(chapterNo: e.key, title: e.value.$1, counts: e.value.$2),
  ],
);

ApiClient _catalogApi(http.Client client) => ApiClient(
  config: const ApiConfig(baseUrl: 'http://localhost:8080/api/v1'),
  storage: _FakeLocalStorage(),
  httpClient: client,
);

/// Shaped like the real catalog (SkillVerse-SQL_Migration seeds/sql).
List<SubjectCatalog> _dbCatalog() => [
  _subject('accounts', 'Book-Keeping and Accountancy', {
    1: ('Introduction to Book-keeping and Accountancy', _c(85, 21, 84, 24)),
    4: ('Ledger', _c(60, 24, 36, 0)),
    10: ('Single Entry System', _c(60, 17, 29, 0)),
  }),
  _subject('economics', 'Economics', {
    1: ('Basic Concepts in Economics', _c(80, 30, 53, 0)),
    2: ('Money', _c(55, 17, 26, 0)),
  }),
  _subject('maths1', 'Mathematics & Statistics Part 1', {
    1: ('Sets and Relations', _c(272, 0, 152, 0)),
    2: ('Functions', _c(158, 0, 144, 0)),
  }),
  _subject('maths2', 'Mathematics & Statistics Part 2', {
    3: ('Skewness', _c(134, 0, 78, 0)),
    7: ('Probability', _c(208, 0, 72, 0)),
  }),
  _subject('mental_maths', 'Mental Maths', {
    1: ('Easy: Addition & Subtraction', _c(162, 162, 324, 162)),
    4: ('Mixed: All Operations', _c(0, 0, 1200, 1200)),
  }),
  _subject('empty_subject', 'Nothing seeded yet', {
    1: ('Chapter 1', _c(0, 0, 0, 0)),
  }),
];
