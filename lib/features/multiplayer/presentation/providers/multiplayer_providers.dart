import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/multiplayer_models.dart';

/// Manages the Multiplayer Room lifecycle (Hub -> Lobby -> Live Arena -> Podium).
///
/// Currently runs a local UI preview simulation until the backend REST +
/// WebSocket multiplayer contract is published; external callers only interact
/// with [MultiplayerRoomState] and these controller methods.
class MultiplayerRoomController extends AutoDisposeNotifier<MultiplayerRoomState> {
  Timer? _timer;
  Timer? _advanceTimer;
  Timer? _lobbyTimer;

  @override
  MultiplayerRoomState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _advanceTimer?.cancel();
      _lobbyTimer?.cancel();
    });
    return const MultiplayerRoomState();
  }

  String _currentPlayerName() {
    final user = ref.read(authControllerProvider).valueOrNull;
    final name = user?.displayName.trim() ?? '';
    return name.isNotEmpty ? name : 'You';
  }

  String _currentPlayerId() {
    return ref.read(authControllerProvider).valueOrNull?.id ?? 'local-player';
  }

  void createRoom({
    required String subjectLabel,
    required MultiplayerGameMode mode,
  }) {
    _cancelTimers();
    final code = _generateRoomCode();
    final players = [
      RoomPlayer(
        id: _currentPlayerId(),
        displayName: _currentPlayerName(),
        isHost: true,
        isReady: true,
        isCurrentUser: true,
      ),
      const RoomPlayer(
        id: 'bot-1',
        displayName: 'Aarav',
        isHost: false,
        isReady: true,
      ),
      const RoomPlayer(
        id: 'bot-2',
        displayName: 'Diya',
        isHost: false,
        isReady: false,
      ),
    ];

    state = MultiplayerRoomState(
      phase: MultiplayerPhase.lobby,
      roomCode: code,
      subjectLabel: subjectLabel,
      mode: mode,
      players: players,
      questions: _sampleQuestions(mode),
      isPreviewMode: true,
    );
  }

  void joinRoom(String rawCode) {
    final code = rawCode.trim().toUpperCase();
    if (code.length < 4) {
      state = state.copyWith(
        errorMessage: () => 'Enter a valid 4–6 character room code.',
      );
      return;
    }

    _cancelTimers();
    final adminBattle = ref.read(adminLiveBattleProvider);
    final isAdminBattle =
        adminBattle != null && code == adminBattle.roomCode.toUpperCase();

    final players = isAdminBattle
        ? [
            const RoomPlayer(
              id: 'admin-host',
              displayName: 'Teacher (Host)',
              isHost: true,
              isReady: true,
            ),
            RoomPlayer(
              id: _currentPlayerId(),
              displayName: _currentPlayerName(),
              isHost: false,
              isReady: false,
              isCurrentUser: true,
            ),
            const RoomPlayer(
              id: 'classmate-1',
              displayName: 'Rohan Sharma',
              isHost: false,
              isReady: true,
            ),
            const RoomPlayer(
              id: 'classmate-2',
              displayName: 'Priya Singh',
              isHost: false,
              isReady: true,
            ),
            const RoomPlayer(
              id: 'classmate-3',
              displayName: 'Aman Verma',
              isHost: false,
              isReady: false,
            ),
          ]
        : [
            const RoomPlayer(
              id: 'host-1',
              displayName: 'Riya (Host)',
              isHost: true,
              isReady: true,
            ),
            RoomPlayer(
              id: _currentPlayerId(),
              displayName: _currentPlayerName(),
              isHost: false,
              isReady: false,
              isCurrentUser: true,
            ),
          ];

    state = MultiplayerRoomState(
      phase: MultiplayerPhase.lobby,
      roomCode: code,
      subjectLabel: isAdminBattle
          ? adminBattle.subjectLabel
          : state.subjectLabel,
      mode: isAdminBattle ? adminBattle.mode : state.mode,
      players: players,
      maxPlayers: isAdminBattle ? adminBattle.maxPlayers : 50,
      totalJoinedCount: isAdminBattle ? adminBattle.joinedPlayers + 1 : null,
      lobbyCountdownSeconds: 30,
      questions: _sampleQuestions(isAdminBattle ? adminBattle.mode : state.mode),
      isPreviewMode: true,
    );
    _startLobbyCountdown();
  }

  void _startLobbyCountdown() {
    _lobbyTimer?.cancel();
    _lobbyTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.phase != MultiplayerPhase.lobby) {
        timer.cancel();
        return;
      }
      if (state.lobbyCountdownSeconds <= 1) {
        timer.cancel();
        state = state.copyWith(lobbyCountdownSeconds: 0);
        return;
      }
      state = state.copyWith(
        lobbyCountdownSeconds: state.lobbyCountdownSeconds - 1,
      );
    });
  }

  void toggleReady() {
    final updated = state.players
        .map(
          (p) => p.isCurrentUser ? p.copyWith(isReady: !p.isReady) : p,
        )
        .toList(growable: false);
    state = state.copyWith(players: updated, errorMessage: () => null);
  }

  void startMatch() {
    if (state.questions.isEmpty) return;
    _cancelTimers();
    final resetPlayers = state.players
        .map((p) => p.copyWith(score: 0, correctCount: 0, isReady: true))
        .toList(growable: false);
    final firstTime = state.questions.first.timeLimitSec;
    state = state.copyWith(
      phase: MultiplayerPhase.playing,
      players: resetPlayers,
      currentQuestionIndex: 0,
      remainingSeconds: firstTime,
      selectedOptionId: () => null,
      errorMessage: () => null,
    );
    _startQuestionTimer();
  }

  void submitAnswer(String optionId) {
    if (state.phase != MultiplayerPhase.playing ||
        state.selectedOptionId != null) {
      return;
    }
    final question = state.currentQuestion;
    if (question == null) return;

    _timer?.cancel();
    final isCorrect = optionId == question.correctOptionId;
    final speedBonus = isCorrect ? (state.remainingSeconds ~/ 2) : 0;
    final earned = isCorrect ? 10 + speedBonus : 0;

    final updatedPlayers = _applyRoundScores(
      currentUserEarned: earned,
      currentUserCorrect: isCorrect,
    );

    state = state.copyWith(
      players: updatedPlayers,
      selectedOptionId: () => optionId,
    );

    _scheduleNextQuestion();
  }

  void leaveRoom() {
    _cancelTimers();
    state = const MultiplayerRoomState();
  }

  void playAgain() {
    if (state.roomCode.isEmpty) {
      leaveRoom();
      return;
    }
    _cancelTimers();
    final resetPlayers = state.players
        .map(
          (p) => p.copyWith(
            score: 0,
            correctCount: 0,
            isReady: p.isHost || !p.isCurrentUser,
          ),
        )
        .toList(growable: false);
    state = state.copyWith(
      phase: MultiplayerPhase.lobby,
      players: resetPlayers,
      currentQuestionIndex: 0,
      selectedOptionId: () => null,
      errorMessage: () => null,
    );
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: () => null);
    }
  }

  void _startQuestionTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.phase != MultiplayerPhase.playing ||
          state.selectedOptionId != null) {
        _timer?.cancel();
        return;
      }
      final next = state.remainingSeconds - 1;
      if (next <= 0) {
        _timer?.cancel();
        final updatedPlayers = _applyRoundScores(
          currentUserEarned: 0,
          currentUserCorrect: false,
        );
        state = state.copyWith(
          remainingSeconds: 0,
          players: updatedPlayers,
          selectedOptionId: () => '__timeout__',
        );
        _scheduleNextQuestion();
        return;
      }
      state = state.copyWith(remainingSeconds: next);
    });
  }

  void _scheduleNextQuestion() {
    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 900), () {
      if (state.phase != MultiplayerPhase.playing) return;
      final nextIdx = state.currentQuestionIndex + 1;
      if (nextIdx >= state.questions.length) {
        state = state.copyWith(
          phase: MultiplayerPhase.finished,
          selectedOptionId: () => null,
        );
        return;
      }
      state = state.copyWith(
        currentQuestionIndex: nextIdx,
        remainingSeconds: state.questions[nextIdx].timeLimitSec,
        selectedOptionId: () => null,
      );
      _startQuestionTimer();
    });
  }

  List<RoomPlayer> _applyRoundScores({
    required int currentUserEarned,
    required bool currentUserCorrect,
  }) {
    final rng = math.Random(state.currentQuestionIndex + 7);
    return state.players
        .map((p) {
          if (p.isCurrentUser) {
            return p.copyWith(
              score: p.score + currentUserEarned,
              correctCount: p.correctCount + (currentUserCorrect ? 1 : 0),
            );
          }
          final oppCorrect = rng.nextInt(10) >= 3;
          final oppEarned = oppCorrect ? (10 + rng.nextInt(5)) : 0;
          return p.copyWith(
            score: p.score + oppEarned,
            correctCount: p.correctCount + (oppCorrect ? 1 : 0),
          );
        })
        .toList(growable: false);
  }

  void _cancelTimers() {
    _timer?.cancel();
    _advanceTimer?.cancel();
    _lobbyTimer?.cancel();
  }

  static String _generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = math.Random();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static List<MultiplayerQuestion> _sampleQuestions(MultiplayerGameMode mode) {
    if (mode == MultiplayerGameMode.suddenDeath) {
      return const [
        MultiplayerQuestion(
          id: 'mp-sd-1',
          prompt:
              'Which account is debited when goods are purchased for cash?',
          options: [
            MultiplayerOption(
              id: 'a',
              label: 'A',
              text: 'Purchases Account',
            ),
            MultiplayerOption(id: 'b', label: 'B', text: 'Cash Account'),
          ],
          correctOptionId: 'a',
          timeLimitSec: 12,
        ),
        MultiplayerQuestion(
          id: 'mp-sd-2',
          prompt:
              'Under the Written Down Value Method, depreciation is calculated each year on:',
          options: [
            MultiplayerOption(
              id: 'a',
              label: 'A',
              text: 'Original cost throughout its life',
            ),
            MultiplayerOption(
              id: 'b',
              label: 'B',
              text: 'Opening balance / book value of each year',
            ),
          ],
          correctOptionId: 'b',
          timeLimitSec: 12,
        ),
      ];
    }

    return const [
      MultiplayerQuestion(
        id: 'mp-mcq-1',
        prompt: 'Which financial statement shows a company\'s position on a specific date?',
        options: [
          MultiplayerOption(id: 'a', label: 'A', text: 'Trading Account'),
          MultiplayerOption(id: 'b', label: 'B', text: 'Balance Sheet'),
          MultiplayerOption(id: 'c', label: 'C', text: 'Cash Flow Statement'),
          MultiplayerOption(
            id: 'd',
            label: 'D',
            text: 'Profit and Loss Account',
          ),
        ],
        correctOptionId: 'b',
      ),
      MultiplayerQuestion(
        id: 'mp-mcq-2',
        prompt: 'Goodwill is classified under which category of assets?',
        options: [
          MultiplayerOption(id: 'a', label: 'A', text: 'Current Asset'),
          MultiplayerOption(id: 'b', label: 'B', text: 'Fictitious Asset'),
          MultiplayerOption(id: 'c', label: 'C', text: 'Intangible Fixed Asset'),
          MultiplayerOption(id: 'd', label: 'D', text: 'Wasting Asset'),
        ],
        correctOptionId: 'c',
      ),
      MultiplayerQuestion(
        id: 'mp-mcq-3',
        prompt: 'What is the Golden Rule for a Nominal Account?',
        options: [
          MultiplayerOption(
            id: 'a',
            label: 'A',
            text: 'Debit the receiver, Credit the giver',
          ),
          MultiplayerOption(
            id: 'b',
            label: 'B',
            text: 'Debit what comes in, Credit what goes out',
          ),
          MultiplayerOption(
            id: 'c',
            label: 'C',
            text: 'Debit all expenses and losses, Credit all incomes and gains',
          ),
          MultiplayerOption(
            id: 'd',
            label: 'D',
            text: 'Debit all assets, Credit all liabilities',
          ),
        ],
        correctOptionId: 'c',
      ),
    ];
  }
}

final multiplayerRoomControllerProvider =
    AutoDisposeNotifierProvider<MultiplayerRoomController, MultiplayerRoomState>(
      MultiplayerRoomController.new,
    );

/// Live/upcoming Admin-hosted Battle Room shown on the Homepage when
/// `ENABLE_MULTIPLAYER` is enabled. Replace with backend `/battles/live`
/// fetch once the multiplayer API is published.
final adminLiveBattleProvider = Provider<AdminBattleAnnouncement?>((ref) {
  return const AdminBattleAnnouncement(
    id: 'admin-battle-1',
    title: 'Mega Class Battle',
    subjectLabel: 'Accountancy',
    mode: MultiplayerGameMode.mcq,
    roomCode: 'ADM582',
    questionCount: 10,
    joinedPlayers: 24,
    maxPlayers: 50,
    startsInLabel: 'Live Now',
    isLiveNow: true,
  );
});
