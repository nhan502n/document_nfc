import 'dart:async';
import 'dart:typed_data';
import 'dart:io' show Platform;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'nfc_scanner_page.dart';

const double scanWCrop = 0.86;
const double scanHCrop = 0.14;
const double scanWUi = 0.86;
const double scanHUi = 0.25;

class MrzScanner extends StatefulWidget {
  const MrzScanner({super.key});
  @override
  State<MrzScanner> createState() => _MrzScannerState();
}

class _MrzScannerState extends State<MrzScanner> {
  late final TextRecognizer _recognizer;
  CameraController? _cam;
  bool _ready = false;
  bool _busy = false;
  bool _navigating = false;
  int _frame = 0;
  int _skipEvery = 2;
  final _minSkip = 2, _maxSkip = 4;
  int _lastOcrMs = 20;
  double _viewW = 0, _viewH = 0;
  String _hint = 'Fit the document into the frame';
  bool _success = false;
  Rect? _scanRectCache;

  @override
  void initState() {
    super.initState();
    _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    _initCam();
  }

  Future<void> _initCam() async {
    try {
      final cams = await availableCameras();
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      _cam = CameraController(
        back,
        ResolutionPreset.high,
        imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
        enableAudio: false,
      );
      await _cam!.initialize();
      try { await _cam!.setFocusMode(FocusMode.auto); } catch (_) {}
      try { await _cam!.setExposureMode(ExposureMode.auto); } catch (_) {}
      await _cam!.startImageStream(_onImage);
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _hint = 'Camera init error: $e');
    }
  }

  @override
  void dispose() {
    _cam?.dispose();
    _recognizer.close();
    super.dispose();
  }

  Rect _computeScanRect(double w, double h, String hint, TextStyle style, EdgeInsets pad, double gap) {
    final tp = TextPainter(text: TextSpan(text: hint, style: style), textDirection: TextDirection.ltr, maxLines: 2);
    tp.layout(maxWidth: w * 0.9);
    final pillH = tp.height + pad.vertical;
    final fw = w * scanWUi;
    final fh = h * scanHUi;
    final total = fh + gap + pillH;
    final top = (h - total) / 2.0;
    final left = (w - fw) / 2.0;
    final rect = Rect.fromLTWH(left, top, fw, fh);
    _scanRectCache = rect;
    return rect;
  }

  Future<void> _onImage(CameraImage img) async {
    if ((_frame++ % _skipEvery) != 0) return;
    if (_busy || !_ready || _viewW == 0 || _viewH == 0) return;
    if (_scanRectCache == null) return;
    _busy = true;
    final sw = Stopwatch()..start();
    try {
      final int sensorDeg = _cam!.description.sensorOrientation;
      final rotation = InputImageRotationValue.fromRawValue(sensorDeg) ?? InputImageRotation.rotation0deg;
      final bool rotated90or270 = sensorDeg % 180 != 0;
      final int dispW = rotated90or270 ? img.height : img.width;
      final int dispH = rotated90or270 ? img.width : img.height;
      final double scale = (_viewW / dispW > _viewH / dispH) ? (_viewW / dispW) : (_viewH / dispH);
      final double shownW = dispW * scale;
      final double shownH = dispH * scale;
      final double leftPad = (_viewW - shownW) / 2.0;
      final double topPad = (_viewH - shownH) / 2.0;

      final Rect frameOnView = _scanRectCache!;
      double rx = (frameOnView.left - leftPad) / scale;
      double ry = (frameOnView.top - topPad) / scale;
      double rw = frameOnView.width / scale;
      double rh = frameOnView.height / scale;

      rx = rx.clamp(0, dispW.toDouble() - 1);
      ry = ry.clamp(0, dispH.toDouble() - 1);
      if (rx + rw > dispW) rw = dispW - rx;
      if (ry + rh > dispH) rh = dispH - ry;

      final int pw = img.width;
      final int ph = img.height;
      int cx, cy, cw, ch;

      switch (sensorDeg) {
        case 0:
          cx = rx.toInt(); cy = ry.toInt(); cw = rw.toInt(); ch = rh.toInt(); break;
        case 90:
          cx = (pw - (ry + rh)).toInt(); cy = rx.toInt(); cw = rh.toInt(); ch = rw.toInt(); break;
        case 180:
          cx = (pw - (rx + rw)).toInt(); cy = (ph - (ry + rh)).toInt(); cw = rw.toInt(); ch = rh.toInt(); break;
        case 270:
          cx = ry.toInt(); cy = (ph - (rx + rw)).toInt(); cw = rh.toInt(); ch = rw.toInt(); break;
        default:
          cx = rx.toInt(); cy = ry.toInt(); cw = rw.toInt(); ch = rh.toInt();
      }

      cx = cx.clamp(0, pw - 1);
      cy = cy.clamp(0, ph - 1);
      if (cx + cw > pw) cw = pw - cx;
      if (cy + ch > ph) ch = ph - cy;

      if ((cx & 1) == 1) cx -= 1;
      if ((cy & 1) == 1) cy -= 1;
      if ((cw & 1) == 1) cw -= 1;
      if ((ch & 1) == 1) ch -= 1;

      cx = cx.clamp(0, pw - 2);
      cy = cy.clamp(0, ph - 2);
      cw = cw.clamp(2, pw - cx);
      ch = ch.clamp(2, ph - cy);
      if (cw < 2 || ch < 2) { _busy = false; return; }

      final Uint8List croppedNv21 = _cropToNv21(img, cx, cy, cw, ch);

      final vt = await _recognizer.processImage(
        InputImage.fromBytes(
          bytes: croppedNv21,
          metadata: InputImageMetadata(
            size: Size(cw.toDouble(), ch.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: cw,
          ),
        ),
      );

      final lines = <String>[];
      for (final b in vt.blocks) {
        for (final l in b.lines) {
          final n = _norm(l.text);
          if (n.isNotEmpty) lines.add(n);
        }
      }

      final mrz = _findMrzStrict(lines);
      if (mrz != null && _mrzValidStrict(mrz)) {
        if (!_success) {
          _success = true;
          if (!mounted) return;
          setState(() { _hint = 'MRZ detected'; _navigating = true; _ready = false; });
          try { await _cam?.stopImageStream(); } catch (_) {}
          try { await _cam?.dispose(); } catch (_) {}
          _cam = null;
          try { await _recognizer.close(); } catch (_) {}
          if (!mounted) return;
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => NfcScanner(mrz: mrz)));
        }
      } else {
        if (!_success && mounted) setState(() => _hint = 'Fit the document into the frame');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _hint = 'OCR error: $e');
    } finally {
      _busy = false;
      _lastOcrMs = (0.7 * _lastOcrMs + 0.3 * sw.elapsedMilliseconds).round();
      if (_lastOcrMs <= 12 && _skipEvery > _minSkip) _skipEvery--;
      if (_lastOcrMs >= 28 && _skipEvery < _maxSkip) _skipEvery++;
    }
  }

  Uint8List _cropToNv21(CameraImage image, int x, int y, int w, int h) {
    final int ySize = w * h;
    final Uint8List out = Uint8List(ySize + (w * h ~/ 2));

    if (image.planes.length == 3) {
      final Plane yPlane = image.planes[0];
      final Plane uPlane = image.planes[1];
      final Plane vPlane = image.planes[2];

      final int yRowStride = yPlane.bytesPerRow;
      int dst = 0;
      for (int r = 0; r < h; r++) {
        final int src = (y + r) * yRowStride + x;
        final int end = src + w;
        out.setRange(dst, dst + w, yPlane.bytes.sublist(src, end));
        dst += w;
      }

      final int uRowStride = uPlane.bytesPerRow;
      final int vRowStride = vPlane.bytesPerRow;
      final int uPixStride = uPlane.bytesPerPixel ?? 1;
      final int vPixStride = vPlane.bytesPerPixel ?? 1;

      final int uvX = x ~/ 2, uvY = y ~/ 2, uvW = w ~/ 2, uvH = h ~/ 2;

      int uvDst = ySize;
      for (int r = 0; r < uvH; r++) {
        final int uRow = (uvY + r) * uRowStride;
        final int vRow = (uvY + r) * vRowStride;
        for (int c = 0; c < uvW; c++) {
          final int uIdx = uRow + (uvX + c) * uPixStride;
          final int vIdx = vRow + (uvX + c) * vPixStride;
          out[uvDst++] = vPlane.bytes[vIdx];
          out[uvDst++] = uPlane.bytes[uIdx];
        }
      }
      return out;
    }

    if (image.planes.length == 2) {
      final Plane yPlane = image.planes[0];
      final Plane uvPlane = image.planes[1];

      final int yRowStride = yPlane.bytesPerRow;
      int dst = 0;
      for (int r = 0; r < h; r++) {
        final int src = (y + r) * yRowStride + x;
        final int end = src + w;
        out.setRange(dst, dst + w, yPlane.bytes.sublist(src, end));
        dst += w;
      }

      final int uvRowStride = uvPlane.bytesPerRow;
      final int uvPixStride = uvPlane.bytesPerPixel ?? 2;
      final int uvX = x ~/ 2, uvY = y ~/ 2, uvW = w ~/ 2, uvH = h ~/ 2;

      int uvDst = ySize;
      for (int r = 0; r < uvH; r++) {
        final int rowBase = (uvY + r) * uvRowStride;
        for (int c = 0; c < uvW; c++) {
          final int idx = rowBase + (uvX + c) * uvPixStride;
          final int cb = uvPlane.bytes[idx];
          final int cr = uvPlane.bytes[idx + 1];
          out[uvDst++] = cr;
          out[uvDst++] = cb;
        }
      }
      return out;
    }

    final Plane bgra = image.planes[0];
    final int rowStride = bgra.bytesPerRow;
    final Uint8List bytes = bgra.bytes;

    int yDst = 0;
    for (int r = 0; r < h; r++) {
      int src = (y + r) * rowStride + x * 4;
      for (int c = 0; c < w; c++) {
        final int b = bytes[src];
        final int g = bytes[src + 1];
        final int rC = bytes[src + 2];
        final int Y = ((0.299 * rC) + (0.587 * g) + (0.114 * b)).round().clamp(0, 255);
        out[yDst++] = Y;
        src += 4;
      }
    }

    int uvDst = ySize;
    for (int r = 0; r < h; r += 2) {
      for (int c = 0; c < w; c += 2) {
        double rSum = 0, gSum = 0, bSum = 0;
        for (int dy = 0; dy < 2; dy++) {
          for (int dx = 0; dx < 2; dx++) {
            final int sx = x + c + dx;
            final int sy = y + r + dy;
            final int idx = sy * rowStride + sx * 4;
            bSum += bytes[idx].toDouble();
            gSum += bytes[idx + 1].toDouble();
            rSum += bytes[idx + 2].toDouble();
          }
        }
        final double rA = rSum / 4.0;
        final double gA = gSum / 4.0;
        final double bA = bSum / 4.0;
        int U = (-0.169 * rA - 0.331 * gA + 0.5 * bA + 128).round();
        int V = (0.5 * rA - 0.419 * gA - 0.081 * bA + 128).round();
        U = U.clamp(0, 255);
        V = V.clamp(0, 255);
        out[uvDst++] = V;
        out[uvDst++] = U;
      }
    }
    return out;
  }

  String _norm(String s0) {
    var s = s0.toUpperCase();
    s = s.replaceAll('’', '\'').replaceAll(' ', '').replaceAll('«', '<').replaceAll('‹', '<').replaceAll('⟨', '<').replaceAll('/', '<').replaceAll('\\', '<').replaceAll('【', '<').replaceAll(']', '<').replaceAll('[', '<').replaceAll('·', '.');
    s = s.replaceAll(RegExp(r'[^A-Z0-9<]'), '');
    return s;
  }

  String? _findMrzStrict(List<String> ls) {
    final re = RegExp(r'^[A-Z0-9<]+$');
    for (int i = 0; i + 1 < ls.length; i++) {
      final a = ls[i], b = ls[i + 1];
      if (a.length == 44 && b.length == 44 && re.hasMatch(a) && re.hasMatch(b) && a.startsWith('P')) return '$a\n$b';
    }
    for (int i = 0; i + 1 < ls.length; i++) {
      final a = ls[i], b = ls[i + 1];
      if (a.length == 36 && b.length == 36 && re.hasMatch(a) && re.hasMatch(b)) return '$a\n$b';
    }
    for (int i = 0; i + 2 < ls.length; i++) {
      final a = ls[i], b = ls[i + 1], c = ls[i + 2];
      if (a.length == 30 && b.length == 30 && c.length == 30 && re.hasMatch(a) && re.hasMatch(b) && re.hasMatch(c)) return '$a\n$b\n$c';
    }
    return null;
  }

  bool _mrzValidStrict(String mrz) {
    final parts = mrz.split('\n');
    if (parts.length == 2) {
      final l1 = parts[0], l2 = parts[1];
      if (l1.length == 44 && l2.length == 44 && l1.startsWith('P')) {
        final doc = l2.substring(0, 9), docCd = l2[9];
        final dob = l2.substring(13, 19), dobCd = l2[19];
        final doe = l2.substring(21, 27), doeCd = l2[27];
        int pass = 0;
        if (_checkDigit(doc) == docCd) pass++;
        if (_checkDigit(dob) == dobCd) pass++;
        if (_checkDigit(doe) == doeCd) pass++;
        return pass >= 2;
      }
      if (l1.length == 36 && l2.length == 36) {
        final doc = l2.substring(0, 9), docCd = l2[9];
        final dob = l2.substring(13, 19), dobCd = l2[19];
        final doe = l2.substring(21, 27), doeCd = l2[27];
        int pass = 0;
        if (_checkDigit(doc) == docCd) pass++;
        if (_checkDigit(dob) == dobCd) pass++;
        if (_checkDigit(doe) == doeCd) pass++;
        return pass >= 2;
      }
    } else if (parts.length == 3) {
      final l1 = parts[0], l2 = parts[1];
      if (l1.length == 30 && l2.length == 30) {
        final doc = l1.substring(5, 14), docCd = l1[14];
        final dob = l2.substring(0, 6), dobCd = l2[6];
        final doe = l2.substring(8, 14), doeCd = l2[14];
        int pass = 0;
        if (_checkDigit(doc) == docCd) pass++;
        if (_checkDigit(dob) == dobCd) pass++;
        if (_checkDigit(doe) == doeCd) pass++;
        return pass >= 2;
      }
    }
    return false;
  }

  String _checkDigit(String s) {
    const w = [7, 3, 1];
    int sum = 0;
    for (int i = 0; i < s.length; i++) {
      final c = s[i];
      int v;
      if (c == '<') {
        v = 0;
      } else if (c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) {
        v = int.parse(c);
      } else {
        v = c.codeUnitAt(0) - 55;
      }
      sum += v * w[i % 3];
    }
    return (sum % 10).toString();
  }

  Widget _cameraView() {
    final ok = _ready && !_navigating && _cam != null;
    if (!ok) return const ColoredBox(color: Colors.black);
    try {
      if (!_cam!.value.isInitialized) return const ColoredBox(color: Colors.black);
    } catch (_) {
      return const ColoredBox(color: Colors.black);
    }
    return CameraPreview(_cam!);
  }

  @override
  Widget build(BuildContext context) {
    const dimColor = Color(0xE61A1B1F);
    const pillBg = Color(0xFFECDFCC);
    const pillFg = Color(0xFF111111);
    const pillPad = EdgeInsets.symmetric(horizontal: 18, vertical: 6);
    const pillStyle = TextStyle(color: pillFg, fontSize: 13);
    const gap = 24.0;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (ctx, cons) {
            _viewW = cons.maxWidth;
            _viewH = cons.maxHeight;
            final rect = _computeScanRect(_viewW, _viewH, _hint, pillStyle, pillPad, gap);
            final pillTop = rect.bottom + gap;
            return Stack(
              children: [
                Positioned.fill(child: _cameraView()),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OverlayPainter(
                      success: _success,
                      dimColor: dimColor,
                      scanRect: rect,
                      pillBg: pillBg,
                      pillFg: pillFg,
                      pillText: _hint,
                      pillPad: pillPad,
                      pillTop: pillTop,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  final bool success;
  final Color dimColor;
  final Rect scanRect;
  final Color pillBg;
  final Color pillFg;
  final String pillText;
  final EdgeInsets pillPad;
  final double pillTop;

  _OverlayPainter({
    required this.success,
    required this.dimColor,
    required this.scanRect,
    required this.pillBg,
    required this.pillFg,
    required this.pillText,
    required this.pillPad,
    required this.pillTop,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Rect.fromLTWH(0, 0, size.width, size.height);
    final bg = Paint()..color = dimColor..style = PaintingStyle.fill;
    final r = 16.0;
    final path = Path()
      ..addRect(outer)
      ..addRRect(RRect.fromRectAndRadius(scanRect, Radius.circular(r)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, bg);
    final clr = success ? const Color(0xFF00C853) : const Color(0xFFECDFCC);
    final border = Paint()..color = clr..style = PaintingStyle.stroke..strokeWidth = success ? 4 : 3;
    canvas.drawRRect(RRect.fromRectAndRadius(scanRect, Radius.circular(r)), border);

    final tp = TextPainter(
      text: TextSpan(text: pillText, style: const TextStyle(color: Color(0xFF111111), fontSize: 13)),
      textDirection: TextDirection.ltr,
      maxLines: 2,
    );
    tp.layout(maxWidth: size.width * 0.9);
    final pillW = tp.width + pillPad.horizontal;
    final pillH = tp.height + pillPad.vertical;
    final pillLeft = (size.width - pillW) / 2.0;
    final pillRect = RRect.fromRectAndRadius(Rect.fromLTWH(pillLeft, pillTop, pillW, pillH), const Radius.circular(999));
    final pillPaint = Paint()..color = pillBg..style = PaintingStyle.fill;
    canvas.drawRRect(pillRect, pillPaint);
    tp.paint(canvas, Offset(pillLeft + pillPad.left, pillTop + pillPad.top));
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter old) {
    return old.success != success ||
        old.dimColor != dimColor ||
        old.scanRect != scanRect ||
        old.pillText != pillText ||
        old.pillTop != pillTop ||
        old.pillBg != pillBg ||
        old.pillFg != pillFg ||
        old.pillPad != pillPad;
  }
}
