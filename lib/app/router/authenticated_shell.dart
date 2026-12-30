import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/app_update/presentation/app_update_host.dart';
import '../../features/profile/presentation/achievements.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_elevation.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme_colors.dart';
import '../theme/app_typography.dart';
import 'route_names.dart';

class AuthenticatedShell extends StatelessWidget {
  final Widget child;

  const AuthenticatedShell({super.key, required this.child});

  Future<void> _handleBack(BuildContext context) async {
    final location = GoRouterState.of(context).matchedLocation;
    if (location != RouteNames.dashboard) {
      context.go(RouteNames.dashboard);
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('exit_app_dialog'),
        title: const Text('Exit SkillVerse?'),
        content: const Text('Are you sure you want to close the app?'),
        actions: [
          TextButton(
            key: const Key('exit_app_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('exit_app_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: ctx.themeColors.error),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (shouldExit == true) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack(context);
      },
      child: AppUpdateHost(
        child: Scaffold(
          body: child,
          bottomNavigationBar: const _AuthenticatedBottomNavigation(),
        ),
      ),
    );
  }
}

class _AuthenticatedBottomNavigation extends ConsumerWidget {
  const _AuthenticatedBottomNavigation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final location = GoRouterState.of(context).matchedLocation;
    final unclaimedAchievements = ref.watch(unclaimedAchievementsCountProvider);

    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.surface, colors.surfaceElevated],
          ),
          border: Border(top: BorderSide(color: colors.borderStrong)),
          boxShadow: AppElevation.shadows(colors, 2),
        ),
        child: Row(
          children: [
            _BottomNavItem(
              icon: Icons.home_rounded,
              label: 'Home',
              tooltip: 'Home',
              isActive: location == RouteNames.dashboard,
              onTap: () => context.go(RouteNames.dashboard),
            ),
            _BottomNavItem(
              icon: Icons.route_rounded,
              label: 'Career',
              tooltip: 'Career',
              isActive: location == RouteNames.career,
              onTap: () => context.go(RouteNames.career),
            ),
            _PracticeNavItem(
              isActive: location == RouteNames.practice,
              onTap: () => context.go(RouteNames.practice),
            ),
            _BottomNavItem(
              icon: Icons.leaderboard_outlined,
              label: 'Leaderboard',
              tooltip: 'Leaderboard',
              isActive: location == RouteNames.leaderboard,
              onTap: () => context.go(RouteNames.leaderboard),
            ),
            _BottomNavItem(
              icon: Icons.person_outline,
              label: 'Profile',
              tooltip: 'Profile',
              isActive: location == RouteNames.profile,
              badgeCount: unclaimedAchievements > 0
                  ? unclaimedAchievements
                  : null,
              onTap: () => context.go(RouteNames.profile),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final bool isActive;
  final int? badgeCount;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.isActive,
    this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = isActive ? colors.primary : colors.textSecondary;

    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 42,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isActive
                            ? colors.primary.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: AppDimensions.radiusCircular,
                      ),
                      child: Icon(icon, color: color, size: 22),
                    ),
                    if (badgeCount != null)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 1.6,
                            ),
                          ),
                          child: Text(
                            '$badgeCount',
                            style: context.appTextStyles.labelSmall.copyWith(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appTextStyles.labelSmall.copyWith(
                    color: color,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w700,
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

class _PracticeNavItem extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _PracticeNavItem({required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    return Expanded(
      child: Center(
        child: Tooltip(
          message: 'Play',
          child: InkWell(
            borderRadius: AppDimensions.radiusCircular,
            onTap: onTap,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primary, colors.violet],
                ),
                border: Border.all(
                  color: colors.primaryForeground.withValues(alpha: 0.24),
                ),
                boxShadow: AppElevation.shadows(colors, 2),
              ),
              child: Icon(
                Icons.sports_esports,
                color: colors.primaryForeground,
                size: isActive ? 28 : 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
