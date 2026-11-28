import 'package:flutter/material.dart';

// Molenstraat Fatbikes artwork, the same as in the Inventory and Offers
// apps (assets/brand/). App icons are made from the wheel by
// tool/app_icon/generate_icons.swift.

const logoAsset = 'assets/brand/logo.png';
const logoWhiteAsset = 'assets/brand/logo_white.png';
const wheelAsset = 'assets/brand/wheel.png';

/// The "MOLENSTRAAT FATBIKES" wordmark with the wheel.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 24, this.white = false});

  final double height;

  /// White artwork, for dark backgrounds.
  final bool white;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      white ? logoWhiteAsset : logoAsset,
      height: height,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      semanticLabel: 'Molenstraat Fatbikes',
      // Keeps the layout intact if the asset is missing.
      errorBuilder: (_, _, _) => const Text('Molenstraat Fatbikes'),
    );
  }
}

/// The Molenstraat wheel in white on a black tile, like the app icon.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.18),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Image.asset(
        wheelAsset,
        color: Colors.white,
        semanticLabel: 'Molenstraat',
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}
