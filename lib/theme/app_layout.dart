import 'package:flutter/widgets.dart';

class AppLayout {
  static const double padH = 40;
  static const double padV = 50;
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: padH,
    vertical: padV,
  );

  static const double gapBeforeCta = 32;
  static const SizedBox gapBeforeCtaBox = SizedBox(height: gapBeforeCta);

  static const SizedBox gapXS = SizedBox(height: 0);
  static const SizedBox gapSM = SizedBox(height: 6);
  static const SizedBox gapMD = SizedBox(height: 12);
  static const SizedBox gapLG = SizedBox(height: 16);

  static double fieldHeight(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final candidate = w * 0.1; // 10% width
    return candidate.clamp(40.0, 48.0);
  }
}
