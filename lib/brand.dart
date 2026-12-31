import 'package:flutter/material.dart';

/// medfolio's Pulse ring logo, the same art as the launcher icon.
class MedfolioLogo extends StatelessWidget {
  final double size;
  const MedfolioLogo({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'medfolio',
      );
}
