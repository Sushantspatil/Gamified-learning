import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/widgets/animated_count_text.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/currency_icon.dart';
import '../../../../shared/widgets/theme_mode_menu.dart';
import '../providers/wallet_providers.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(walletControllerProvider);
    final colors = context.themeColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet'),
        actions: const [ThemeModeMenu()],
      ),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.paddingMd,
          children: [
            balanceAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Text(
                'Could not load your balance.',
                style: context.appTextStyles.bodyLarge,
              ),
              data: (balance) => Container(
                width: double.infinity,
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: AppDimensions.radiusMd,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _BalanceStat(
                      icon: const SkillverseCoinIcon(size: 36),
                      label: 'Coins',
                      value: balance.coins,
                    ),
                    _BalanceStat(
                      icon: const SkillverseGemIcon(size: 36),
                      label: 'Gems',
                      value: balance.gems,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Visit Shop',
              onPressed: () => context.push(RouteNames.shop),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Open Chests',
              variant: AppButtonVariant.secondary,
              onPressed: () => context.push(RouteNames.chest),
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceStat extends StatelessWidget {
  final Widget icon;
  final String label;
  final int value;

  const _BalanceStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        icon,
        const SizedBox(height: AppSpacing.xs),
        AnimatedCountText(
          value: value,
          style: context.appTextStyles.displayMedium,
        ),
        Text(label, style: context.appTextStyles.bodyMedium),
      ],
    );
  }
}
