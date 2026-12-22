import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/game_scaffold.dart';
import '../../domain/entities/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

/// Multiplayer Battle Room experience:
/// Hub -> Room Passport & Lobby -> Live Battle Arena -> Podium & Share Card.
class MultiplayerScreen extends ConsumerStatefulWidget {
  const MultiplayerScreen({super.key});

  @override
  ConsumerState<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends ConsumerState<MultiplayerScreen> {
  @override
  Widget build(BuildContext context) {
    final roomState = ref.watch(multiplayerRoomControllerProvider);
    final colors = context.themeColors;

    ref.listen<MultiplayerRoomState>(multiplayerRoomControllerProvider, (
      previous,
      next,
    ) {
      final err = next.errorMessage;
      if (err != null && err != previous?.errorMessage) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(err),
              backgroundColor: colors.surfaceElevated,
            ),
          );
        ref.read(multiplayerRoomControllerProvider.notifier).clearError();
      }
    });

    return GameScaffold(
      body: SafeArea(
        child: switch (roomState.phase) {
          MultiplayerPhase.hub => _MultiplayerHubView(
            onBack: () => context.pop(),
          ),
          MultiplayerPhase.lobby => _MultiplayerLobbyView(state: roomState),
          MultiplayerPhase.playing => _MultiplayerArenaView(state: roomState),
          MultiplayerPhase.finished => _MultiplayerPodiumView(state: roomState),
        },
      ),
    );
  }
}

class _MultiplayerHubView extends ConsumerStatefulWidget {
  final VoidCallback onBack;

  const _MultiplayerHubView({required this.onBack});

  @override
  ConsumerState<_MultiplayerHubView> createState() =>
      _MultiplayerHubViewState();
}

class _MultiplayerHubViewState extends ConsumerState<_MultiplayerHubView> {
  static const List<String> _subjects = [
    'Accountancy',
    'Business Studies',
    'Economics',
    'Mathematics',
  ];

  final _codeController = TextEditingController();
  String _selectedSubject = _subjects.first;
  MultiplayerGameMode _selectedMode = MultiplayerGameMode.mcq;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;

    return SingleChildScrollView(
      padding: AppSpacing.paddingMd,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar
              Row(
                children: [
                  IconButton(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Multiplayer Rooms',
                      style: textStyles.headingMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _StatusBadge(
                    label: 'UI Preview',
                    color: colors.warning,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Engaging Battle Arena Hero Banner
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  borderRadius: AppDimensions.radiusCard,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.primary,
                      colors.secondary.withValues(alpha: 0.9),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.28),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.textInverse.withValues(alpha: 0.16),
                        border: Border.all(
                          color: AppColors.coinGold.withValues(alpha: 0.7),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.emoji_events_rounded,
                        color: AppColors.coinGold,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Battle Arena',
                      style: textStyles.headingLarge.copyWith(
                        color: colors.textInverse,
                        fontWeight: FontWeight.w900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Challenge your class, race the clock, and claim the #1 podium!',
                      style: textStyles.bodySmall.copyWith(
                        color: colors.textInverse.withValues(alpha: 0.9),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: colors.textInverse.withValues(alpha: 0.12),
                        borderRadius: AppDimensions.radiusMd,
                      ),
                      child: Row(
                        children: [
                          _HeroStatColumn(
                            icon: Icons.groups_rounded,
                            value: 'Up to 50',
                            label: 'Players',
                            textColor: colors.textInverse,
                          ),
                          _HeroStatDivider(color: colors.textInverse),
                          _HeroStatColumn(
                            icon: Icons.quiz_rounded,
                            value: 'Live Qs',
                            label: 'Timed',
                            textColor: colors.textInverse,
                          ),
                          _HeroStatDivider(color: colors.textInverse),
                          _HeroStatColumn(
                            icon: Icons.bolt_rounded,
                            value: 'Instant',
                            label: 'Podium',
                            textColor: colors.textInverse,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Create Battle Room Card
              AppCard(
                variant: AppCardVariant.surface,
                padding: AppSpacing.paddingLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.14),
                            borderRadius: AppDimensions.radiusSm,
                          ),
                          child: Icon(
                            Icons.add_circle_rounded,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Create a Room',
                                style: textStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Host a live quiz battle for friends or class',
                                style: textStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    Text(
                      'Select Subject',
                      style: textStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final subject in _subjects)
                          ChoiceChip(
                            label: Text(subject),
                            selected: _selectedSubject == subject,
                            onSelected: (_) {
                              setState(() => _selectedSubject = subject);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    Text(
                      'Choose Battle Format',
                      style: textStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        for (var i = 0; i < MultiplayerGameMode.values.length; i++) ...[
                          if (i > 0) const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _ModeTileCard(
                              mode: MultiplayerGameMode.values[i],
                              selected:
                                  _selectedMode == MultiplayerGameMode.values[i],
                              onTap: () {
                                setState(
                                  () => _selectedMode =
                                      MultiplayerGameMode.values[i],
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    AppButton(
                      key: const Key('mp-create-room-btn'),
                      label: 'Create Battle Room',
                      leadingIcon: const Icon(Icons.bolt_rounded),
                      onPressed: () {
                        ref
                            .read(multiplayerRoomControllerProvider.notifier)
                            .createRoom(
                              subjectLabel: _selectedSubject,
                              mode: _selectedMode,
                            );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Join Battle Card
              AppCard(
                variant: AppCardVariant.outlined,
                padding: AppSpacing.paddingLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.secondary.withValues(alpha: 0.14),
                            borderRadius: AppDimensions.radiusSm,
                          ),
                          child: Icon(
                            Icons.qr_code_scanner_rounded,
                            color: colors.secondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Join with Code',
                                style: textStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Enter a host code to jump straight into battle',
                                style: textStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      key: const Key('mp-join-code-field'),
                      controller: _codeController,
                      label: 'Room Code',
                      hint: 'e.g. SKV92A',
                      leadingIcon: const Icon(Icons.key_rounded),
                      textCapitalization: TextCapitalization.characters,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      key: const Key('mp-join-room-btn'),
                      label: 'Join Battle',
                      variant: AppButtonVariant.secondary,
                      leadingIcon: const Icon(Icons.login_rounded),
                      onPressed: () {
                        ref
                            .read(multiplayerRoomControllerProvider.notifier)
                            .joinRoom(_codeController.text);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStatColumn extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color textColor;

  const _HeroStatColumn({
    required this.icon,
    required this.value,
    required this.label,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final textStyles = context.appTextStyles;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.coinGold, size: 18),
          const SizedBox(height: 2),
          Text(
            value,
            style: textStyles.labelLarge.copyWith(
              color: textColor,
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            label,
            style: textStyles.caption.copyWith(
              color: textColor.withValues(alpha: 0.8),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _HeroStatDivider extends StatelessWidget {
  final Color color;

  const _HeroStatDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      color: color.withValues(alpha: 0.2),
    );
  }
}

class _ModeTileCard extends StatelessWidget {
  final MultiplayerGameMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTileCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final isSuddenDeath = mode == MultiplayerGameMode.suddenDeath;
    final accent = isSuddenDeath ? colors.error : colors.primary;
    final icon = isSuddenDeath
        ? Icons.local_fire_department_rounded
        : Icons.quiz_rounded;

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.radiusMd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: AppSpacing.paddingMd,
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.14)
              : colors.surfaceElevated,
          borderRadius: AppDimensions.radiusMd,
          border: Border.all(
            color: selected ? accent : colors.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: accent, size: 18),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              mode.label,
              style: textStyles.bodySmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              mode.subtitle,
              style: textStyles.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _MultiplayerLobbyView extends ConsumerWidget {
  final MultiplayerRoomState state;

  const _MultiplayerLobbyView({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final notifier = ref.read(multiplayerRoomControllerProvider.notifier);
    final me = state.currentUser;
    final isHost = me?.isHost ?? false;
    final isReady = me?.isReady ?? false;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: AppSpacing.paddingMd,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: notifier.leaveRoom,
                          icon: const Icon(Icons.arrow_back_rounded),
                          tooltip: 'Leave room',
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Room Lobby',
                            style: textStyles.headingMedium.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _StatusBadge(
                          label: state.mode.label,
                          color: colors.secondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Room Passport Card (Reference Screen 2)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: AppDimensions.radiusCard,
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.35),
                        ),
                        color: colors.surface,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: AppSpacing.paddingLg,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  colors.primary,
                                  colors.primary.withValues(alpha: 0.8),
                                ],
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.emoji_events_rounded,
                                  color: AppColors.coinGold,
                                  size: 36,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'ROOM CODE',
                                  style: textStyles.labelSmall.copyWith(
                                    color: colors.textInverse.withValues(
                                      alpha: 0.8,
                                    ),
                                    letterSpacing: 1.8,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SelectableText(
                                      state.roomCode,
                                      style: textStyles.displayMedium.copyWith(
                                        letterSpacing: 3.5,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.coinGold,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    IconButton(
                                      tooltip: 'Copy room code',
                                      icon: Icon(
                                        Icons.copy_rounded,
                                        color: colors.textInverse,
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: state.roomCode),
                                        );
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Copied room code ${state.roomCode}',
                                              ),
                                            ),
                                          );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.textInverse.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: colors.success,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Room Live • ${state.players.length} Joined',
                                        style: textStyles.caption.copyWith(
                                          color: colors.textInverse,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: AppSpacing.paddingMd,
                            child: Column(
                              children: [
                                _PassportDetailRow(
                                  icon: Icons.menu_book_rounded,
                                  label: 'Subject',
                                  value: state.subjectLabel,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _PassportDetailRow(
                                  icon: Icons.sports_esports_rounded,
                                  label: 'Format',
                                  value: state.mode.label,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _PassportDetailRow(
                                  icon: Icons.help_outline_rounded,
                                  label: 'Questions',
                                  value: '${state.questions.length} Questions',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Players Header
                    Row(
                      children: [
                        Text(
                          'Players (${state.players.length})',
                          style: textStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${state.players.where((p) => p.isReady).length}/${state.players.length} Ready',
                          style: textStyles.caption.copyWith(
                            color: colors.success,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    for (final player in state.players) ...[
                      _LobbyPlayerTile(player: player),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom Action Bar
        Padding(
          padding: AppSpacing.paddingMd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isHost) ...[
                  AppButton(
                    key: const Key('mp-start-match-btn'),
                    label: 'Start Battle',
                    leadingIcon: const Icon(Icons.play_arrow_rounded),
                    onPressed: notifier.startMatch,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ] else ...[
                  AppButton(
                    key: const Key('mp-toggle-ready-btn'),
                    label: isReady ? 'Ready ✓ (Tap to unready)' : 'Get Ready',
                    variant: isReady
                        ? AppButtonVariant.secondary
                        : AppButtonVariant.primary,
                    onPressed: notifier.toggleReady,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                AppButton(
                  label: 'Leave Room',
                  variant: AppButtonVariant.outline,
                  onPressed: notifier.leaveRoom,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PassportDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _PassportDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;

    return Row(
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: AppSpacing.sm),
        Text(label, style: textStyles.bodySmall),
        const Spacer(),
        Text(
          value,
          style: textStyles.bodySmall.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LobbyPlayerTile extends StatelessWidget {
  final RoomPlayer player;

  const _LobbyPlayerTile({required this.player});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final statusColor = player.isReady ? colors.success : colors.warning;

    return AppCard(
      variant: player.isCurrentUser
          ? AppCardVariant.tinted
          : AppCardVariant.surface,
      tintColor: player.isCurrentUser ? colors.primary : null,
      padding: AppSpacing.paddingMd,
      child: Row(
        children: [
          AppAvatar(size: 42),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.isCurrentUser
                      ? '${player.displayName} (You)'
                      : player.displayName,
                  style: textStyles.body.copyWith(fontWeight: FontWeight.w700),
                ),
                if (player.isHost)
                  Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        size: 14,
                        color: AppColors.coinGold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Room Host',
                        style: textStyles.caption.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          _StatusBadge(
            label: player.isReady ? 'Ready' : 'Waiting',
            color: statusColor,
          ),
        ],
      ),
    );
  }
}

class _MultiplayerArenaView extends ConsumerWidget {
  final MultiplayerRoomState state;

  const _MultiplayerArenaView({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final notifier = ref.read(multiplayerRoomControllerProvider.notifier);
    final question = state.currentQuestion;
    if (question == null) return const SizedBox.shrink();

    final isUrgent = state.remainingSeconds <= 5;
    final timerColor = isUrgent ? colors.error : colors.secondary;
    final totalQuestions = state.questions.length;
    final progress = totalQuestions > 0
        ? (state.currentQuestionIndex + 1) / totalQuestions
        : 0.0;
    final ranked = state.rankedPlayers;

    return SingleChildScrollView(
      padding: AppSpacing.paddingMd,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top HUD
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Question ${state.currentQuestionIndex + 1} / $totalQuestions',
                          style: textStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor: colors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: timerColor.withValues(alpha: 0.14),
                      borderRadius: AppDimensions.radiusSm,
                      border: Border.all(
                        color: timerColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_rounded,
                          size: 16,
                          color: timerColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '00:${state.remainingSeconds.toString().padLeft(2, '0')}',
                          style: textStyles.labelLarge.copyWith(
                            color: timerColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Live Standings Strip
              AppCard(
                variant: AppCardVariant.surface,
                padding: AppSpacing.paddingSm,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (var i = 0; i < ranked.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ranked[i].isCurrentUser
                              ? colors.primary.withValues(alpha: 0.14)
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: ranked[i].isCurrentUser
                                ? colors.primary
                                : colors.border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (i == 0 && ranked[i].score > 0) ...[
                              const Icon(
                                Icons.workspace_premium_rounded,
                                size: 15,
                                color: AppColors.coinGold,
                              ),
                              const SizedBox(width: 3),
                            ],
                            AppAvatar(size: 22),
                            const SizedBox(width: 6),
                            Text(
                              '${ranked[i].displayName}: ${ranked[i].score}',
                              style: textStyles.caption.copyWith(
                                fontWeight: ranked[i].isCurrentUser
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: ranked[i].isCurrentUser
                                    ? colors.primary
                                    : colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Question & Options Card
              AppCard(
                variant: AppCardVariant.tinted,
                tintColor: colors.primary,
                padding: AppSpacing.paddingLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _StatusBadge(
                          label: state.mode.label,
                          color: colors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            state.subjectLabel,
                            style: textStyles.caption.copyWith(
                              color: colors.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      question.prompt,
                      style: textStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final option in question.options) ...[
                      _ArenaOptionTile(
                        option: option,
                        selectedOptionId: state.selectedOptionId,
                        correctOptionId: question.correctOptionId,
                        onTap: () => notifier.submitAnswer(option.id),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Motivational Footer Micro-copy
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      size: 16,
                      color: AppColors.coinGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Be Fast. Be Accurate!',
                      style: textStyles.caption.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArenaOptionTile extends StatelessWidget {
  final MultiplayerOption option;
  final String? selectedOptionId;
  final String correctOptionId;
  final VoidCallback onTap;

  const _ArenaOptionTile({
    required this.option,
    required this.selectedOptionId,
    required this.correctOptionId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final hasAnswered = selectedOptionId != null;
    final isSelected = selectedOptionId == option.id;
    final isCorrect = option.id == correctOptionId;

    Color borderColor = colors.border;
    Color bgColor = colors.surface;
    IconData? trailingIcon;

    if (hasAnswered) {
      if (isCorrect) {
        borderColor = colors.success;
        bgColor = colors.success.withValues(alpha: 0.14);
        trailingIcon = Icons.check_circle_rounded;
      } else if (isSelected) {
        borderColor = colors.error;
        bgColor = colors.error.withValues(alpha: 0.14);
        trailingIcon = Icons.cancel_rounded;
      }
    }

    return InkWell(
      onTap: hasAnswered ? null : onTap,
      borderRadius: AppDimensions.radiusMd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: AppSpacing.paddingMd,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: AppDimensions.radiusMd,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: borderColor.withValues(alpha: 0.18),
              ),
              child: Text(
                option.label,
                style: textStyles.labelLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                option.text,
                style: textStyles.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(trailingIcon, color: borderColor, size: 22),
            ],
          ],
        ),
      ),
    );
  }
}

class _MultiplayerPodiumView extends ConsumerWidget {
  final MultiplayerRoomState state;

  const _MultiplayerPodiumView({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final notifier = ref.read(multiplayerRoomControllerProvider.notifier);
    final ranked = state.rankedPlayers;
    final me = state.currentUser;
    final myRank = me == null ? -1 : ranked.indexWhere((p) => p.id == me.id) + 1;
    final isWinner = myRank == 1;
    final totalQuestions = state.questions.length;
    final accuracy = (me != null && totalQuestions > 0)
        ? ((me.correctCount / totalQuestions) * 100).round()
        : 0;

    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.paddingMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Winning Moment Hero Card
              AppCard(
                variant: AppCardVariant.tinted,
                tintColor: colors.warning,
                padding: AppSpacing.paddingLg,
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [colors.warning, AppColors.accentGold],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.coinGold.withValues(alpha: 0.35),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.emoji_events_rounded,
                        color: colors.textInverse,
                        size: 42,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isWinner ? "You're a Winner!" : 'Match Complete!',
                      style: textStyles.displayMedium.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (isWinner) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Match Complete!',
                        style: textStyles.caption.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (me != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          _ResultStatPill(
                            label: 'Rank',
                            value: myRank > 0 ? '#$myRank' : '-',
                            color: AppColors.coinGold,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ResultStatPill(
                            label: 'Score',
                            value: '${me.score} pts',
                            color: colors.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ResultStatPill(
                            label: 'Accuracy',
                            value: '$accuracy%',
                            color: colors.success,
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),

                    // Visual 2nd - 1st - 3rd Podium Stage
                    if (ranked.isNotEmpty) _TopThreePodium(ranked: ranked),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Full Standings
              if (ranked.isNotEmpty) ...[
                Text(
                  'Battle Standings',
                  style: textStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < ranked.length; i++) ...[
                  _PodiumRow(rank: i + 1, player: ranked[i]),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
              const SizedBox(height: AppSpacing.sm),

              // Action Buttons
              AppButton(
                label: 'Share Result',
                variant: AppButtonVariant.secondary,
                leadingIcon: const Icon(Icons.share_rounded),
                onPressed: () => _showShareResultSheet(
                  context,
                  playerName: me?.displayName ?? 'Player',
                  score: me?.score ?? 0,
                  rank: myRank > 0 ? myRank : 1,
                  subject: state.subjectLabel,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                key: const Key('mp-play-again-btn'),
                label: 'Play Again',
                leadingIcon: const Icon(Icons.replay_rounded),
                onPressed: notifier.playAgain,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Back to Hub',
                variant: AppButtonVariant.outline,
                onPressed: notifier.leaveRoom,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShareResultSheet(
    BuildContext context, {
    required String playerName,
    required int score,
    required int rank,
    required String subject,
  }) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final shareText =
        'Just finished #$rank in a SkillNova $subject Battle with $score pts! #SkillNovaBattle #LearnPlayExcel';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: AppSpacing.paddingLg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  borderRadius: AppDimensions.radiusCard,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.primary, colors.secondary],
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: AppColors.coinGold,
                      size: 40,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      rank == 1 ? "I'm a Winner!" : 'Battle Complete!',
                      style: textStyles.headingSmall.copyWith(
                        color: colors.textInverse,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppAvatar(size: 54),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      playerName,
                      style: textStyles.titleMedium.copyWith(
                        color: colors.textInverse,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '$score pts • #$rank in $subject',
                      style: textStyles.bodySmall.copyWith(
                        color: AppColors.coinGold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '#SkillNovaBattle #LearnPlayExcel',
                      style: textStyles.caption.copyWith(
                        color: colors.textInverse.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Copy Share Caption',
                leadingIcon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: shareText));
                  Navigator.of(sheetContext).pop();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Result caption copied to clipboard!'),
                      ),
                    );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ResultStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ResultStatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.7),
          borderRadius: AppDimensions.radiusMd,
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: textStyles.titleMedium.copyWith(
                color: color,
                fontWeight: FontWeight.w900,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(label, style: textStyles.caption),
          ],
        ),
      ),
    );
  }
}

class _TopThreePodium extends StatelessWidget {
  final List<RoomPlayer> ranked;

  const _TopThreePodium({required this.ranked});

  @override
  Widget build(BuildContext context) {
    final first = ranked[0];
    final second = ranked.length > 1 ? ranked[1] : null;
    final third = ranked.length > 2 ? ranked[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: second != null
              ? _PodiumPedestal(
                  rank: 2,
                  player: second,
                  pedestalHeight: 62,
                  accentColor: context.themeColors.secondary,
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _PodiumPedestal(
            rank: 1,
            player: first,
            pedestalHeight: 84,
            accentColor: AppColors.coinGold,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: third != null
              ? _PodiumPedestal(
                  rank: 3,
                  player: third,
                  pedestalHeight: 48,
                  accentColor: AppColors.streakFire,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _PodiumPedestal extends StatelessWidget {
  final int rank;
  final RoomPlayer player;
  final double pedestalHeight;
  final Color accentColor;

  const _PodiumPedestal({
    required this.rank,
    required this.player,
    required this.pedestalHeight,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final textStyles = context.appTextStyles;
    final colors = context.themeColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (rank == 1)
          const Icon(
            Icons.workspace_premium_rounded,
            color: AppColors.coinGold,
            size: 24,
          ),
        AppAvatar(size: rank == 1 ? 48 : 38),
        const SizedBox(height: 4),
        Text(
          player.displayName,
          style: textStyles.caption.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
        Text(
          '${player.score} pts',
          style: textStyles.caption.copyWith(
            color: accentColor,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: pedestalHeight,
          width: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.22),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border.all(color: accentColor.withValues(alpha: 0.6)),
          ),
          child: Text(
            '#$rank',
            style: textStyles.titleMedium.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

class _PodiumRow extends StatelessWidget {
  final int rank;
  final RoomPlayer player;

  const _PodiumRow({required this.rank, required this.player});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final textStyles = context.appTextStyles;
    final rankColor = switch (rank) {
      1 => AppColors.coinGold,
      2 => colors.secondary,
      3 => AppColors.streakFire,
      _ => colors.textSecondary,
    };

    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.75),
        borderRadius: AppDimensions.radiusMd,
        border: Border.all(
          color: player.isCurrentUser
              ? colors.primary
              : rankColor.withValues(alpha: 0.35),
          width: player.isCurrentUser ? 1.8 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withValues(alpha: 0.16),
            ),
            child: Text(
              '#$rank',
              style: textStyles.labelSmall.copyWith(
                color: rankColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              player.isCurrentUser
                  ? '${player.displayName} (You)'
                  : player.displayName,
              style: textStyles.body.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '${player.score} pts',
            style: textStyles.body.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final textStyles = context.appTextStyles;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppDimensions.radiusSm,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: textStyles.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
