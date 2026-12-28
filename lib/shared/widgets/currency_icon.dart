import 'package:flutter/material.dart';

/// Bespoke 3D minted gold medallion icon for SkillVerse Coins.
class SkillverseCoinIcon extends StatelessWidget {
  final double size;

  const SkillverseCoinIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icons/skillverse_coin.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}

/// Bespoke 3D faceted sapphire gem icon for SkillVerse Gems.
class SkillverseGemIcon extends StatelessWidget {
  final double size;

  const SkillverseGemIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icons/skillverse_gem.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}
