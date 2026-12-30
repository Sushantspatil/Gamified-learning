import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_theme_colors.dart';
import '../../app/theme/app_typography.dart';

/// Visual tone for [showTopToast].
enum AppToastTone { info, success, warning, error }

_TopToastController? _activeToast;

/// Shows a floating notification pill at the top of the screen, above all
/// route content and bottom navigation bars.
///
/// Replaces any currently visible top toast immediately so rapid actions
/// never stack multiple banners.
void showTopToast(
  BuildContext context, {
  required String message,
  AppToastTone tone = AppToastTone.info,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 2800),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  _activeToast?.dismissImmediately();

  late final OverlayEntry entry;
  final controller = _TopToastController(onRemove: () {
    if (entry.mounted) {
      entry.remove();
    }
  });
  _activeToast = controller;

  entry = OverlayEntry(
    builder: (overlayContext) => _TopToastOverlay(
      controller: controller,
      message: message,
      tone: tone,
      icon: icon,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    ),
  );

  overlay.insert(entry);
}

class _TopToastController {
  final VoidCallback onRemove;
  VoidCallback? _animateOut;
  bool _removed = false;

  _TopToastController({required this.onRemove});

  void dismiss() {
    if (_removed) return;
    if (_animateOut != null) {
      _animateOut!();
    } else {
      dismissImmediately();
    }
  }

  void dismissImmediately() {
    if (_removed) return;
    _removed = true;
    if (identical(_activeToast, this)) {
      _activeToast = null;
    }
    onRemove();
  }
}

class _TopToastOverlay extends StatefulWidget {
  final _TopToastController controller;
  final String message;
  final AppToastTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;

  const _TopToastOverlay({
    required this.controller,
    required this.message,
    required this.tone,
    required this.icon,
    required this.actionLabel,
    required this.onAction,
    required this.duration,
  });

  @override
  State<_TopToastOverlay> createState() => _TopToastOverlayState();
}

class _TopToastOverlayState extends State<_TopToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;
  Timer? _autoDismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, -1.15), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animController,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    widget.controller._animateOut = _dismissWithAnimation;
    _animController.forward();
    _autoDismissTimer = Timer(widget.duration, _dismissWithAnimation);
  }

  Future<void> _dismissWithAnimation() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoDismissTimer?.cancel();
    await _animController.reverse();
    widget.controller.dismissImmediately();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    widget.controller._animateOut = null;
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeColors = Theme.of(context).extension<AppThemeColors>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    final accentColor = switch (widget.tone) {
      AppToastTone.info =>
        themeColors?.primary ?? Theme.of(context).colorScheme.primary,
      AppToastTone.success => themeColors?.success ?? const Color(0xFF16A34A),
      AppToastTone.warning => themeColors?.warning ?? const Color(0xFFD97706),
      AppToastTone.error =>
        themeColors?.error ?? Theme.of(context).colorScheme.error,
    };

    final defaultIcon = switch (widget.tone) {
      AppToastTone.info => Icons.info_rounded,
      AppToastTone.success => Icons.check_circle_rounded,
      AppToastTone.warning => Icons.lock_rounded,
      AppToastTone.error => Icons.error_rounded,
    };

    final bgColor =
        themeColors?.surfaceElevated ??
        (isDark ? const Color(0xFF1E2235) : Colors.white);
    final textColor =
        themeColors?.textPrimary ??
        (isDark ? Colors.white : const Color(0xFF0F172A));
    final borderColor = accentColor.withValues(alpha: isDark ? 0.55 : 0.35);

    return Positioned(
      top: topPadding + AppSpacing.sm,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Material(
            type: MaterialType.transparency,
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Dismissible(
                  key: ValueKey(widget.controller),
                  direction: DismissDirection.up,
                  onDismissed: (_) => widget.controller.dismissImmediately(),
                  child: GestureDetector(
                    onTap: widget.onAction == null ? _dismissWithAnimation : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.ms,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: AppDimensions.radiusLg,
                        border: Border.all(color: borderColor, width: 1.25),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.42 : 0.14,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              widget.icon ?? defaultIcon,
                              color: accentColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.ms),
                          Expanded(
                            child: Text(
                              widget.message,
                              style: AppTypography.bodySmall.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.actionLabel != null &&
                              widget.onAction != null) ...[
                            const SizedBox(width: AppSpacing.sm),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: accentColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                widget.onAction!();
                                _dismissWithAnimation();
                              },
                              child: Text(
                                widget.actionLabel!,
                                style: AppTypography.caption.copyWith(
                                  color: accentColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
