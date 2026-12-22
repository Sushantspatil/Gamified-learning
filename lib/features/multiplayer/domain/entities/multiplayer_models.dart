import 'package:flutter/foundation.dart';

enum MultiplayerPhase { hub, lobby, playing, finished }

enum MultiplayerGameMode {
  mcq('MCQ Quiz', 'Classic 4-option live race'),
  suddenDeath('Sudden Death', 'Fast 2-option knockout');

  final String label;
  final String subtitle;

  const MultiplayerGameMode(this.label, this.subtitle);
}

@immutable
class MultiplayerOption {
  final String id;
  final String label;
  final String text;

  const MultiplayerOption({
    required this.id,
    required this.label,
    required this.text,
  });
}

@immutable
class MultiplayerQuestion {
  final String id;
  final String prompt;
  final List<MultiplayerOption> options;
  final String correctOptionId;
  final int timeLimitSec;

  const MultiplayerQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctOptionId,
    this.timeLimitSec = 15,
  });
}

@immutable
class RoomPlayer {
  final String id;
  final String displayName;
  final String avatarId;
  final bool isHost;
  final bool isReady;
  final int score;
  final int correctCount;
  final bool isCurrentUser;

  const RoomPlayer({
    required this.id,
    required this.displayName,
    this.avatarId = 'user',
    this.isHost = false,
    this.isReady = false,
    this.score = 0,
    this.correctCount = 0,
    this.isCurrentUser = false,
  });

  RoomPlayer copyWith({
    bool? isHost,
    bool? isReady,
    int? score,
    int? correctCount,
  }) {
    return RoomPlayer(
      id: id,
      displayName: displayName,
      avatarId: avatarId,
      isHost: isHost ?? this.isHost,
      isReady: isReady ?? this.isReady,
      score: score ?? this.score,
      correctCount: correctCount ?? this.correctCount,
      isCurrentUser: isCurrentUser,
    );
  }
}

@immutable
class MultiplayerRoomState {
  final MultiplayerPhase phase;
  final String roomCode;
  final String subjectLabel;
  final MultiplayerGameMode mode;
  final List<RoomPlayer> players;
  final int maxPlayers;
  final int? totalJoinedCount;
  final List<MultiplayerQuestion> questions;
  final int currentQuestionIndex;
  final int remainingSeconds;
  final int lobbyCountdownSeconds;
  final String? selectedOptionId;
  final bool isPreviewMode;
  final String? errorMessage;

  const MultiplayerRoomState({
    this.phase = MultiplayerPhase.hub,
    this.roomCode = '',
    this.subjectLabel = 'Accountancy',
    this.mode = MultiplayerGameMode.mcq,
    this.players = const [],
    this.maxPlayers = 50,
    this.totalJoinedCount,
    this.questions = const [],
    this.currentQuestionIndex = 0,
    this.remainingSeconds = 15,
    this.lobbyCountdownSeconds = 30,
    this.selectedOptionId,
    this.isPreviewMode = true,
    this.errorMessage,
  });

  int get displayJoinedCount => totalJoinedCount ?? players.length;

  MultiplayerQuestion? get currentQuestion =>
      currentQuestionIndex >= 0 && currentQuestionIndex < questions.length
      ? questions[currentQuestionIndex]
      : null;

  RoomPlayer? get currentUser {
    for (final p in players) {
      if (p.isCurrentUser) return p;
    }
    return null;
  }

  bool get allPlayersReady =>
      players.length >= 2 && players.every((p) => p.isReady);

  List<RoomPlayer> get rankedPlayers {
    final sorted = List<RoomPlayer>.from(players);
    sorted.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return b.correctCount.compareTo(a.correctCount);
    });
    return sorted;
  }

  MultiplayerRoomState copyWith({
    MultiplayerPhase? phase,
    String? roomCode,
    String? subjectLabel,
    MultiplayerGameMode? mode,
    List<RoomPlayer>? players,
    int? maxPlayers,
    int? Function()? totalJoinedCount,
    List<MultiplayerQuestion>? questions,
    int? currentQuestionIndex,
    int? remainingSeconds,
    int? lobbyCountdownSeconds,
    String? Function()? selectedOptionId,
    bool? isPreviewMode,
    String? Function()? errorMessage,
  }) {
    return MultiplayerRoomState(
      phase: phase ?? this.phase,
      roomCode: roomCode ?? this.roomCode,
      subjectLabel: subjectLabel ?? this.subjectLabel,
      mode: mode ?? this.mode,
      players: players ?? this.players,
      maxPlayers: maxPlayers ?? this.maxPlayers,
      totalJoinedCount: totalJoinedCount != null
          ? totalJoinedCount()
          : this.totalJoinedCount,
      questions: questions ?? this.questions,
      currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      lobbyCountdownSeconds:
          lobbyCountdownSeconds ?? this.lobbyCountdownSeconds,
      selectedOptionId: selectedOptionId != null
          ? selectedOptionId()
          : this.selectedOptionId,
      isPreviewMode: isPreviewMode ?? this.isPreviewMode,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

@immutable
class AdminBattleAnnouncement {
  final String id;
  final String title;
  final String subjectLabel;
  final MultiplayerGameMode mode;
  final String roomCode;
  final int questionCount;
  final int joinedPlayers;
  final int maxPlayers;
  final String startsInLabel;
  final bool isLiveNow;

  const AdminBattleAnnouncement({
    required this.id,
    required this.title,
    required this.subjectLabel,
    required this.mode,
    required this.roomCode,
    required this.questionCount,
    required this.joinedPlayers,
    required this.maxPlayers,
    required this.startsInLabel,
    this.isLiveNow = true,
  });
}
