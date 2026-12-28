import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_pressable.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../chapters/domain/entities/chapter.dart';
import '../../../chapters/domain/entities/topic.dart';
import '../../../chapters/presentation/providers/chapter_providers.dart';
import '../../../learning_paths/domain/entities/learning_path.dart';
import '../../../learning_paths/presentation/providers/learning_path_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../questions/domain/entities/question.dart';
import '../../../quiz/data/datasources/remote/quiz_remote_datasource.dart';
import '../../../quiz/presentation/providers/quiz_providers.dart';
import '../../../quiz/presentation/providers/sudden_death_providers.dart';
import '../providers/practice_providers.dart';

const _practiceModes = practicePlayableModes;

class PlaySetupScreen extends ConsumerStatefulWidget {
  final String? initialSubjectId;
  final String? initialChapterId;
  final String? initialTopicId;
  final QuestionType? initialGameMode;

  const PlaySetupScreen({
    super.key,
    this.initialSubjectId,
    this.initialChapterId,
    this.initialTopicId,
    this.initialGameMode,
  });

  @override
  ConsumerState<PlaySetupScreen> createState() => _PlaySetupScreenState();
}

enum _PlayExperience { practice }

class _PlaySetupScreenState extends ConsumerState<PlaySetupScreen> {
  final _scrollController = ScrollController();
  _PlayExperience? _experience;
  late String? _selectedSubjectId;
  String? _selectedChapterId;
  String? _selectedTopicId;
  QuestionType? _selectedMode;
  bool _isStartingGame = false;

  /// The player's current subject is filled in once, the first time it is
  /// known, unless they chose something themselves.
  bool _defaultsApplied = false;
  bool _chooserImagesPrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_chooserImagesPrecached && FeatureFlags.enableMultiplayer) {
      _chooserImagesPrecached = true;
      precacheImage(
        const AssetImage('assets/images/play/play_chooser_bg.webp'),
        context,
      );
      precacheImage(
        const AssetImage('assets/images/play/play_chooser_bg_dark.webp'),
        context,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.initialSubjectId;
    _selectedChapterId = widget.initialChapterId;
    _selectedTopicId = widget.initialTopicId;
    _selectedMode = widget.initialGameMode;
    final hasInitialSelection =
        widget.initialSubjectId != null ||
        widget.initialChapterId != null ||
        widget.initialTopicId != null ||
        widget.initialGameMode != null;
    _experience = !FeatureFlags.enableMultiplayer || hasInitialSelection
        ? _PlayExperience.practice
        : null;
  }

  @override
  void didUpdateWidget(covariant PlaySetupScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hadInitial =
        oldWidget.initialSubjectId != null ||
        oldWidget.initialChapterId != null ||
        oldWidget.initialTopicId != null ||
        oldWidget.initialGameMode != null;
    final hasInitial =
        widget.initialSubjectId != null ||
        widget.initialChapterId != null ||
        widget.initialTopicId != null ||
        widget.initialGameMode != null;
    if (FeatureFlags.enableMultiplayer && hadInitial && !hasInitial) {
      setState(() => _experience = null);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _selectSubject(String? subjectId) {
    _defaultsApplied = true;
    if (subjectId == _selectedSubjectId) return;
    setState(() {
      _selectedSubjectId = subjectId;
      _selectedChapterId = null;
      _selectedTopicId = null;
    });
  }

  void _selectChapter(String? chapterId) {
    if (chapterId == _selectedChapterId) return;
    setState(() {
      _selectedChapterId = chapterId;
      _selectedTopicId = null;
    });
  }

  void _selectTopic(String? topicId) {
    if (topicId == _selectedTopicId) return;
    setState(() {
      _selectedTopicId = topicId;
    });
  }

  /// A subject with a single chapter, or a chapter with a single topic, has
  /// nothing to choose between, so it is picked for the player.
  void _autoPickChapter(List<Chapter> chapters) {
    if (_selectedChapterId != null || chapters.length != 1) return;
    final only = chapters.first.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedChapterId == null) _selectChapter(only);
    });
  }

  void _autoPickTopic(AsyncValue<List<Topic>>? topicsAsync) {
    final topics = topicsAsync?.valueOrNull;
    if (topics == null || _selectedTopicId != null || topics.length != 1) {
      return;
    }
    final only = topics.first.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedTopicId == null) _selectTopic(only);
    });
  }

  /// What the Play button should say it will do.
  String get _startLabel {
    if (_isStartingGame) return 'Starting game...';
    final mode = _selectedMode;
    return mode == null ? 'Choose a game' : 'Play ${_modeShortName(mode)}';
  }

  /// Why Play is off, when it is a matter of picking a topic.
  String? get _startHint {
    if (_isStartingGame || _selectedTopicId != null) return null;
    return 'Pick a subject, chapter and topic to practise.';
  }

  Future<void> _onStartGame() async {
    if (!_canStart || _isStartingGame) return;
    final topicId = _selectedTopicId!;
    final mode = _selectedMode!;
    final subjectId = _selectedSubjectId;
    final chapterId = _selectedChapterId;

    setState(() {
      _isStartingGame = true;
    });

    try {
      final sessionId = await _initializeGameSession(topicId, mode);

      if (!mounted) return;

      if (mode == QuestionType.suddenDeath) {
        context.push(
          RouteNames.suddenDeathPath(
            topicId,
            subjectId: subjectId,
            chapterId: chapterId,
            sessionId: sessionId,
          ),
        );
      } else {
        context.push(
          RouteNames.quizPath(
            topicId,
            mode,
            subjectId: subjectId,
            chapterId: chapterId,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final errorMessage = _resolveUserFriendlyError(e, mode);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isStartingGame = false;
        });
      }
    }
  }

  Future<String?> _initializeGameSession(
    String topicId,
    QuestionType mode,
  ) async {
    final quizDatasource = ref.read(quizDatasourceProvider);
    final suddenDeathDatasource = ref.read(suddenDeathDatasourceProvider);

    switch (mode) {
      case QuestionType.mcq:
        if (quizDatasource is QuizRemoteDatasource) {
          final sessionId = await quizDatasource.createSession(
            topicId: topicId,
            questionCount: 10,
            gameMode: mode.backendGameMode,
          );
          final questions = quizDatasource.activeSessionQuestions;
          if (sessionId.isEmpty || questions == null || questions.isEmpty) {
            throw const ValidationException(
              'No MCQ questions available for this topic yet.',
              'no-mcq-questions',
            );
          }
          return sessionId;
        }
        return null;
      case QuestionType.sortItRight:
        if (quizDatasource is QuizRemoteDatasource) {
          final sessionId = await quizDatasource.createSession(
            topicId: topicId,
            questionCount: 10,
            gameMode: mode.backendGameMode,
          );
          final cards = quizDatasource.activeSortItOutCards;
          if (sessionId.isEmpty || cards == null || cards.isEmpty) {
            throw const ValidationException(
              'Sort It Out is not available for this topic yet.',
              'no-sort-cards',
            );
          }
          return sessionId;
        }
        return null;
      case QuestionType.matchTheFollowing:
        if (quizDatasource is QuizRemoteDatasource) {
          final sessionId = await quizDatasource.createSession(
            topicId: topicId,
            questionCount: 10,
            gameMode: mode.backendGameMode,
          );
          final boards = quizDatasource.activeMatchBoards;
          if (sessionId.isEmpty || boards == null || boards.isEmpty) {
            throw const ValidationException(
              'Match the Following is not available for this topic yet.',
              'no-match-boards',
            );
          }
          return sessionId;
        }
        return null;
      case QuestionType.suddenDeath:
        final sessionId = await suddenDeathDatasource.createSession(
          topicId: topicId,
          questionCount: 10,
          gameMode: mode.backendGameMode,
        );
        if (sessionId.isEmpty) {
          throw const ValidationException(
            'Sudden Death is not available for this topic yet.',
            'no-sudden-death-questions',
          );
        }
        return sessionId;
    }
  }

  String _resolveUserFriendlyError(Object error, QuestionType mode) {
    if (error is AppException && error.code == '402') {
      return 'This topic is part of a topic pack. Unlock it in Shop â€º Gems & Pass.';
    }
    if (error is AuthException) {
      return 'Your session has expired. Please log in again.';
    }
    if (error is NetworkException) {
      return 'Network unavailable. Please check your internet connection and try again.';
    }
    final modeLabel = _modeShortName(mode);
    if (error is NotFoundException ||
        (error is AppException &&
            (error.message.toLowerCase().contains('not found') ||
                error.message.toLowerCase().contains('no questions') ||
                error.message.toLowerCase().contains('no sort_it_out') ||
                error.message.toLowerCase().contains(
                  'no match_the_following',
                )))) {
      return '$modeLabel is not available for this topic yet.';
    }
    if (error is ValidationException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('active session already exists')) {
        return 'An active game session already exists. Please finish or abandon it first.';
      }
      if (msg.contains('not available') ||
          msg.contains('no questions') ||
          msg.contains('no sort') ||
          msg.contains('no match')) {
        return '$modeLabel is not available for this topic yet.';
      }
      return error.message;
    }
    if (error is AppException) {
      return error.message;
    }
    return 'Could not start game. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final pathsAsync = ref.watch(learningPathsProvider);
    final currentPathId = ref
        .watch(selectedLearningPathControllerProvider)
        .valueOrNull;
    final selectedSubjectId = _selectedSubjectId;
    final chaptersAsync = selectedSubjectId == null
        ? null
        : ref.watch(chaptersProvider(selectedSubjectId));
    final availability = ref.watch(
      gameModeAvailabilityProvider(_selectedTopicId),
    );
    final canStart = _canStartWith(availability);

    final isChooser =
        FeatureFlags.enableMultiplayer && _experience == null;
    final isLight = Theme.of(context).brightness == Brightness.light;

    final appBar = AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: isChooser
          ? (isLight ? const Color(0xFF0F172A) : Colors.white)
          : null,
      leading:
          FeatureFlags.enableMultiplayer &&
              _experience == _PlayExperience.practice
          ? IconButton(
              key: const Key('play-back-to-modes-btn'),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => setState(() => _experience = null),
            )
          : null,
      title: Text(
        FeatureFlags.enableMultiplayer &&
                _experience == _PlayExperience.practice
            ? 'Practice Mode'
            : 'Play',
      ),
      actions: const [ThemeModeMenu()],
    );

    final contentBody = SafeArea(
      child: pathsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _ErrorState(
            message: 'Could not load subjects.',
            onRetry: () => ref.invalidate(learningPathsProvider),
          ),
          data: (paths) {
            final classLevel = ref
                .watch(profileControllerProvider)
                .valueOrNull
                ?.classLevel;
            final userGrade = _parseGrade(classLevel);
            final gradeMatches = userGrade == null
                ? paths
                : paths
                      .where(
                        (path) => path.grade == null || path.grade == userGrade,
                      )
                      .toList();
            final visiblePaths =
                gradeMatches.isNotEmpty ? gradeMatches : paths;
            if (visiblePaths.isEmpty) {
              return const _MessageState(
                message: 'No playable subjects are available yet.',
              );
            }

            if (!_defaultsApplied &&
                currentPathId != null &&
                _selectedSubjectId == null &&
                visiblePaths.any((path) => path.id == currentPathId)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedSubjectId == null) {
                  _selectSubject(currentPathId);
                }
              });
            }

            final subject = selectedSubjectId == null
                ? null
                : _findSubject(visiblePaths, selectedSubjectId);
            if (selectedSubjectId != null && subject == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _selectSubject(null);
              });
            }

            if (chaptersAsync != null &&
                chaptersAsync.hasError &&
                chaptersAsync.valueOrNull == null) {
              return _ErrorState(
                message: 'Could not load chapters.',
                onRetry: () =>
                    ref.invalidate(chaptersProvider(selectedSubjectId!)),
              );
            }

            final chapters = chaptersAsync?.valueOrNull ?? const <Chapter>[];
            final selectedChapter = chaptersAsync == null
                ? null
                : _findChapter(chapters, _selectedChapterId);
            final topicsAsync = selectedChapter == null
                ? null
                : ref.watch(topicsProvider(selectedChapter.id));
            if (chaptersAsync?.hasValue == true) {
              _autoPickChapter(chapters);
              _autoPickTopic(topicsAsync);
            }

            return _SetupContent(
              scrollController: _scrollController,
              experience: _experience,
              onExperienceChanged: (exp) =>
                  setState(() => _experience = exp),
              paths: visiblePaths,
              selectedSubjectId: _selectedSubjectId,
              selectedChapterId: _selectedChapterId,
              selectedTopicId: _selectedTopicId,
              selectedMode: _selectedMode,
              subject: subject,
              chapters: chapters,
              topicsAsync: topicsAsync,
              selectedChapter: selectedChapter,
              onSubjectChanged: _selectSubject,
              onChapterChanged: _selectChapter,
              onTopicChanged: _selectTopic,
              onModeChanged: (mode) => setState(() {
                _selectedMode = mode;
              }),
            );
          },
        ),
      );

    if (isChooser) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: const Color(0xFF0A0D1A),
        appBar: appBar,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/play/play_chooser_bg.webp',
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
            AnimatedOpacity(
              opacity: isLight ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: Image.asset(
                'assets/images/play/play_chooser_bg_dark.webp',
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isLight
                      ? [
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0.08),
                          Colors.white.withValues(alpha: 0.26),
                        ]
                      : [
                          const Color(0xFF090D22).withValues(alpha: 0.22),
                          const Color(0xFF090D22).withValues(alpha: 0.08),
                          const Color(0xFF090D22).withValues(alpha: 0.30),
                        ],
                ),
              ),
            ),
            contentBody,
          ],
        ),
      );
    }

    return GameScaffold(
      appBar: appBar,
      bottomNavigationBar: _experience == _PlayExperience.practice
          ? SafeArea(
              minimum: AppSpacing.paddingMd,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_startHint != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        _startHint!,
                        textAlign: TextAlign.center,
                        style: context.appTextStyles.labelSmall.copyWith(
                          color: context.themeColors.textSecondary,
                        ),
                      ),
                    ),
                  AppButton(
                    key: const Key('play-start-button'),
                    label: _startLabel,
                    leadingIcon: _isStartingGame
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    onPressed: canStart ? _onStartGame : null,
                  ),
                ],
              ),
            )
          : null,
      body: contentBody,
    );
  }

  int? _parseGrade(String? classLevel) {
    if (classLevel == null || classLevel.trim().isEmpty) return null;
    final match = RegExp(r'\d+').firstMatch(classLevel);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  bool get _canStart {
    final availability = ref.read(
      gameModeAvailabilityProvider(_selectedTopicId),
    );
    return _canStartWith(availability);
  }

  bool _canStartWith(Map<QuestionType, GameModeAvailability> availability) {
    if (_selectedSubjectId == null ||
        _selectedChapterId == null ||
        _selectedTopicId == null ||
        _selectedMode == null ||
        _isStartingGame) {
      return false;
    }
    return availability[_selectedMode]?.isEnabled ?? false;
  }
}

class _SetupContent extends StatelessWidget {
  final ScrollController scrollController;
  final _PlayExperience? experience;
  final ValueChanged<_PlayExperience?> onExperienceChanged;
  final List<LearningPath> paths;
  final String? selectedSubjectId;
  final String? selectedChapterId;
  final String? selectedTopicId;
  final QuestionType? selectedMode;
  final LearningPath? subject;
  final List<Chapter> chapters;
  final AsyncValue<List<Topic>>? topicsAsync;
  final Chapter? selectedChapter;
  final ValueChanged<String?> onSubjectChanged;
  final ValueChanged<String?> onChapterChanged;
  final ValueChanged<String?> onTopicChanged;
  final ValueChanged<QuestionType> onModeChanged;

  const _SetupContent({
    required this.scrollController,
    required this.experience,
    required this.onExperienceChanged,
    required this.paths,
    required this.selectedSubjectId,
    required this.selectedChapterId,
    required this.selectedTopicId,
    required this.selectedMode,
    required this.chapters,
    required this.topicsAsync,
    required this.selectedChapter,
    required this.onSubjectChanged,
    required this.onChapterChanged,
    required this.onTopicChanged,
    required this.onModeChanged,
    this.subject,
  });

  @override
  Widget build(BuildContext context) {
    final visibleChapterId =
        chapters.any((chapter) => chapter.id == selectedChapterId)
        ? selectedChapterId
        : null;
    final showChooser =
        FeatureFlags.enableMultiplayer && experience == null;

    if (showChooser) {
      return LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              96,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - AppSpacing.md - 96).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(
                child: _PlayModeChooserView(
                  onSelectPractice: () =>
                      onExperienceChanged(_PlayExperience.practice),
                  onSelectMultiplayer: () =>
                      context.push(RouteNames.multiplayer),
                ),
              ),
            ),
          );
        },
      );
    }

    return SizedBox.expand(
      child: SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.md,
          AppSpacing.screenPadding,
          112,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GameModePicker(
              selectedTopicId: selectedTopicId,
              selectedMode: selectedMode,
              onChanged: onModeChanged,
            ),
            const SizedBox(height: AppSpacing.lg),
            _SetupSection(
              title: 'What do you want to practice?',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SubjectDropdown(
                    paths: paths,
                    selectedSubjectId: selectedSubjectId,
                    onChanged: onSubjectChanged,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ChapterDropdown(
                    chapters: chapters,
                    selectedSubjectId: selectedSubjectId,
                    selectedChapterId: visibleChapterId,
                    onChanged: onChapterChanged,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _TopicPicker(
                    topicsAsync: topicsAsync,
                    selectedChapter: selectedChapter,
                    selectedTopicId: selectedTopicId,
                    onChanged: onTopicChanged,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayModeChooserView extends StatelessWidget {
  final VoidCallback onSelectPractice;
  final VoidCallback onSelectMultiplayer;

  const _PlayModeChooserView({
    required this.onSelectPractice,
    required this.onSelectMultiplayer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final titleColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final subtitleColor = isLight
        ? const Color(0xFF334155)
        : Colors.white.withValues(alpha: 0.86);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          style: textStyles.headingSmall.copyWith(
            color: titleColor,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
          child: const Text('Choose Your Mode'),
        ),
        const SizedBox(height: 4),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          style: textStyles.bodySmall.copyWith(
            color: subtitleColor,
            fontWeight: isLight ? FontWeight.w600 : FontWeight.w500,
          ),
          textAlign: TextAlign.center,
          child: const Text(
            'Pick solo practice or enter the live multiplayer battle arena.',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _UniquePlayCard(
                key: const Key('play-mode-practice-card'),
                title: 'PRACTICE',
                subtitle:
                    'Sharpen your skills at your own pace across all the game modes.',
                imagePath: 'assets/images/play/practice_card.webp',
                borderColor: colors.secondary,
                onTap: onSelectPractice,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _UniquePlayCard(
                key: const Key('play-mode-multiplayer-card'),
                title: 'MULTIPLAYER',
                subtitle:
                    'Compete live with friends or your class and earn podium rank & XP.',
                imagePath: 'assets/images/play/multiplayer_card.webp',
                borderColor: AppColors.coinGold,
                // badge: 'LIVE',
                onTap: onSelectMultiplayer,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _UniquePlayCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imagePath;
  final Color borderColor;
  final String? badge;
  final VoidCallback onTap;

  const _UniquePlayCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.borderColor,
    required this.onTap,
    // Used when ENABLE_MULTIPLAYER=true.
    // ignore: unused_element_parameter
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final textStyles = context.appTextStyles;

    return AppPressable(
      onTap: onTap,
      borderRadius: AppDimensions.radiusCard,
      child: AspectRatio(
        aspectRatio: 0.64,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppDimensions.radiusCard,
            boxShadow: [
              BoxShadow(
                color: borderColor.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: AppDimensions.radiusCard,
            border: Border.all(
              color: borderColor.withValues(alpha: 0.85),
              width: 1.8,
            ),
          ),
          child: ClipRRect(
            borderRadius: AppDimensions.radiusCard,
            child: Stack(
            fit: StackFit.expand,
            children: [
              _CardArtwork(imagePath),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 0.72, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.72),
                      Colors.black.withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.coinGold,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: textStyles.labelSmall.copyWith(
                        color: Colors.black,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      title,
                      style: textStyles.titleMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: textStyles.caption.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                        height: 1.25,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SetupSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _SetupSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.appTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _SubjectDropdown extends StatelessWidget {
  final List<LearningPath> paths;
  final String? selectedSubjectId;
  final ValueChanged<String?> onChanged;

  const _SubjectDropdown({
    required this.paths,
    required this.selectedSubjectId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Use the catalog's grade, not the subject name or an inferred ID suffix.
    final grades =
        paths.map((path) => path.grade).whereType<int>().toSet().toList()
          ..sort();
    final orderedPaths = [
      for (final grade in grades) ...paths.where((path) => path.grade == grade),
      ...paths.where((path) => path.grade == null),
    ];
    return DropdownButtonFormField<String>(
      key: const Key('play-subject-dropdown'),
      initialValue: paths.any((path) => path.id == selectedSubjectId)
          ? selectedSubjectId
          : null,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Subject'),
      items: [
        for (final path in orderedPaths)
          DropdownMenuItem(
            key: ValueKey('play-subject-${path.id}'),
            value: path.id,
            child: Row(
              children: [
                if (path.grade != null) ...[
                  Text(
                    'Class ${path.grade}',
                    style: context.appTextStyles.labelSmall.copyWith(
                      color: context.themeColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Text(
                    path.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _ChapterDropdown extends StatelessWidget {
  final List<Chapter> chapters;
  final String? selectedSubjectId;
  final String? selectedChapterId;
  final ValueChanged<String?> onChanged;

  const _ChapterDropdown({
    required this.chapters,
    required this.selectedSubjectId,
    required this.selectedChapterId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey(
        'chapter-${selectedSubjectId ?? "none"}-${selectedChapterId ?? "none"}',
      ),
      child: DropdownButtonFormField<String>(
        key: const Key('play-chapter-dropdown'),
        initialValue: selectedChapterId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Chapter'),
        hint: selectedSubjectId == null
            ? const Text('Select a subject first')
            : null,
        items: [
          for (final chapter in chapters)
            DropdownMenuItem(
              value: chapter.id,
              child: Text(
                chapter.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: selectedSubjectId == null || chapters.isEmpty
            ? null
            : onChanged,
      ),
    );
  }
}

class _TopicPicker extends StatelessWidget {
  final AsyncValue<List<Topic>>? topicsAsync;
  final Chapter? selectedChapter;
  final String? selectedTopicId;
  final ValueChanged<String?> onChanged;

  const _TopicPicker({
    required this.topicsAsync,
    required this.selectedChapter,
    required this.selectedTopicId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selectedChapter = this.selectedChapter;
    final topicsAsync = this.topicsAsync;
    if (selectedChapter == null || topicsAsync == null) {
      return DropdownButtonFormField<String>(
        key: const Key('play-topic-dropdown'),
        initialValue: null,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Topic'),
        items: const [],
        hint: const Text('Select a chapter first'),
        onChanged: null,
      );
    }

    return topicsAsync.when(
      loading: () => const AppCard(
        variant: AppCardVariant.outlined,
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpacing.sm),
            Text('Loading topics'),
          ],
        ),
      ),
      error: (error, stackTrace) => Text(
        'Could not load topics.',
        style: context.appTextStyles.bodyMedium,
      ),
      data: (topics) {
        if (topics.isEmpty) {
          return Text(
            'No playable questions are available for this topic yet.',
            style: context.appTextStyles.bodyMedium,
          );
        }

        final validTopicId =
            topics.any((topic) => topic.id == selectedTopicId)
            ? selectedTopicId
            : null;
        return KeyedSubtree(
          key: ValueKey('topic-${selectedChapter.id}-${validTopicId ?? "none"}'),
          child: DropdownButtonFormField<String>(
            key: const Key('play-topic-dropdown'),
            initialValue: validTopicId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Topic'),
            items: [
              for (final topic in topics)
                DropdownMenuItem(
                  value: topic.id,
                  child: Text(
                    topic.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: onChanged,
          ),
        );
      },
    );
  }
}

class _GameModePicker extends ConsumerWidget {
  final String? selectedTopicId;
  final QuestionType? selectedMode;
  final ValueChanged<QuestionType> onChanged;

  const _GameModePicker({
    required this.selectedTopicId,
    required this.selectedMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mode availability is evaluated directly based on topic capability
    // rather than relying on the generic MCQ question endpoint.
    final availability = ref.watch(
      gameModeAvailabilityProvider(selectedTopicId),
    );
    final topicChosen = selectedTopicId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose a game', style: context.appTextStyles.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        GridView.count(
          crossAxisCount: 2,
          childAspectRatio: 0.78,
          crossAxisSpacing: AppSpacing.ms,
          mainAxisSpacing: AppSpacing.ms,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final mode in _practiceModes)
              _SelectableQuizModeCard(
                mode: mode,
                isSelected: mode == selectedMode,
                // A game can be picked before the topic. Once there is a topic,
                // a game that is not available for it says so.
                unavailableReason: topicChosen && !availability[mode]!.isEnabled
                    ? availability[mode]!.reason
                    : null,
                onTap: () => onChanged(mode),
              ),
          ],
        ),
      ],
    );
  }
}

class _SelectableQuizModeCard extends StatelessWidget {
  final QuestionType mode;
  final bool isSelected;
  final String? unavailableReason;
  final VoidCallback onTap;

  const _SelectableQuizModeCard({
    required this.mode,
    required this.isSelected,
    required this.unavailableReason,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final accent = _modeColor(colors, mode);
    final enabled = unavailableReason == null;

    return AppPressable(
      key: Key('play-mode-${mode.routeValue}'),
      onTap: enabled ? onTap : null,
      borderRadius: AppDimensions.radiusCard,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.58,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppDimensions.radiusCard,
            boxShadow: [
              if (isSelected)
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: AppDimensions.radiusCard,
            border: Border.all(
              color: isSelected ? accent : colors.border,
              width: isSelected ? 2.4 : 1.2,
            ),
          ),
          child: ClipRRect(
            borderRadius: AppDimensions.radiusCard,
            child: Stack(
            fit: StackFit.expand,
            children: [
              _CardArtwork(_modeArtworkPath(mode)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.32, 0.7, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.72),
                      Colors.black.withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
              if (isSelected)
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.55),
                    ),
                    child: Icon(Icons.check_circle, color: accent, size: 24),
                  ),
                ),
              Padding(
                padding: AppSpacing.paddingMd,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _modeShortName(mode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unavailableReason ?? _modeDescription(mode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                      style: context.appTextStyles.labelSmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

String _modeArtworkPath(QuestionType mode) {
  switch (mode) {
    case QuestionType.mcq:
      return 'assets/images/play/mode_mcq.webp';
    case QuestionType.matchTheFollowing:
      return 'assets/images/play/mode_match.webp';
    case QuestionType.sortItRight:
      return 'assets/images/play/mode_sort.webp';
    case QuestionType.suddenDeath:
      return 'assets/images/play/mode_sudden_death.webp';
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: context.appTextStyles.bodyLarge),
            const SizedBox(height: AppSpacing.md),
            AppButton(label: 'Retry', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  final String message;

  const _MessageState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: context.appTextStyles.bodyLarge,
        ),
      ),
    );
  }
}

LearningPath? _findSubject(List<LearningPath> paths, String subjectId) {
  for (final path in paths) {
    if (path.id == subjectId) return path;
  }
  return null;
}

Chapter? _findChapter(List<Chapter> chapters, String? chapterId) {
  if (chapterId == null) return null;
  for (final chapter in chapters) {
    if (chapter.id == chapterId) return chapter;
  }
  return null;
}

Color _modeColor(AppThemeColors colors, QuestionType mode) {
  return switch (mode) {
    QuestionType.mcq => colors.primary,
    QuestionType.matchTheFollowing => colors.secondary,
    QuestionType.suddenDeath => AppColors.streakFire,
    QuestionType.sortItRight => colors.violet,
  };
}

String _modeDescription(QuestionType mode) {
  return switch (mode) {
    QuestionType.mcq => 'Choose the correct answer.',
    QuestionType.matchTheFollowing => 'Connect the correct pairs.',
    QuestionType.suddenDeath => 'Answer correctly before time runs out.',
    QuestionType.sortItRight => 'Swipe answers into the right group.',
  };
}

String _modeShortName(QuestionType mode) {
  return switch (mode) {
    QuestionType.mcq => 'MCQ',
    QuestionType.matchTheFollowing => 'Match',
    QuestionType.sortItRight => 'Sort It Out',
    QuestionType.suddenDeath => 'Sudden Death',
  };
}

/// A card's artwork, decoded no larger than the card needs on this screen.
/// The pictures are 864x1152; decoding them whole costs about 4 MB each.
class _CardArtwork extends StatelessWidget {
  static const int _sourceWidth = 864;
  static const double _aspectRatio = 864 / 1152;

  final String path;

  const _CardArtwork(this.path);

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // BoxFit.cover scales to whichever side needs more pixels.
        final width = math.max(
          constraints.maxWidth,
          constraints.maxHeight * _aspectRatio,
        );
        final pixels = width * pixelRatio;
        return Image.asset(
          path,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: pixels.isFinite && pixels < _sourceWidth
              ? math.max(1, pixels.ceil())
              : null,
        );
      },
    );
  }
}
