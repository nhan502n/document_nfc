import 'package:doc_cccd/pages/document/mrz_scanner_page.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_layout.dart';

class DocumentScanPage extends StatelessWidget {
  const DocumentScanPage({super.key});

  ButtonStyle _primaryCtaStyle() {
    final base = ElevatedButton.styleFrom(
      elevation: 0,
      foregroundColor: AppColors.ctaFg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
    return base.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) return AppColors.ctaBgPressed;
        if (states.contains(WidgetState.hovered)) return AppColors.ctaBgHover;
        return AppColors.ctaBg;
      }),
    );
  }

  Widget _closeButton(BuildContext context) => IconButton(
    onPressed: () => Navigator.pop(context),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 38, height: 38),
    icon: const Icon(Icons.close, color: AppColors.brandOrange, size: 20),
  );

  Widget _badgeImg({
    required String asset,
    required bool ok,
    double imgSize = 40,
    double badgeSize = 14,
    double iconSize = 10,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: imgSize,
          height: imgSize,
          child: Image.asset(asset, fit: BoxFit.contain),
        ),
        Positioned(
          right: -5,
          top: -5,
          child: Container(
            width: badgeSize,
            height: badgeSize,
            decoration: BoxDecoration(
              color: ok ? Colors.green : Colors.red,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.bg, width: 1.5),
            ),
            child: Icon(
              ok ? Icons.check : Icons.close,
              color: Colors.white,
              size: iconSize,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 380;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: AppLayout.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              SizedBox(
                height: 38,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Text(
                        'Scan time!',
                        style: TextStyle(
                          color: AppColors.title,
                          fontSize: isNarrow ? 22 : 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _closeButton(context),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              const Text(
                'Prepare your document',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 24),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _badgeImg(asset: 'assets/images/face_1.png', ok: true),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Have a valid identity document ready',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _badgeImg(asset: 'assets/images/id-card_1.png', ok: false),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          height: 1.35,
                        ),
                        children: [
                          TextSpan(text: 'Ensure the document is '),
                          TextSpan(
                            text: 'not damaged, not expired,',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(text: '\nand '),
                          TextSpan(
                            text: 'clearly visible.',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const Spacer(),
              AppLayout.gapBeforeCtaBox,

              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: _primaryCtaStyle(),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MrzScanner()),
                    );
                  },
                  child: const Text(
                    'Go',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
