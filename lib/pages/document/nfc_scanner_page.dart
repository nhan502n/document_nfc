import 'dart:async';
import 'dart:convert';
import 'package:doc_cccd/pages/document/nfc_result_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:dmrtd/dmrtd.dart';
import 'package:lottie/lottie.dart';

class NfcScanner extends StatefulWidget {
  final String mrz;
  const NfcScanner({super.key, required this.mrz});

  @override
  State<NfcScanner> createState() => _NfcScannerState();
}

class _NfcScannerState extends State<NfcScanner> {
  final _nfc = NfcProvider();

  bool _busy = false;
  String _status = "";
  MRZ? _mrz;
  Uint8List? _faceBytes;
  String? _faceMime;

  static const _titleColor = Color(0xFFE75E28);
  static const _bgColor = Colors.black;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _safeStart());
  }

  Future<void> _safeStart() async {
    try {
      final bac = _parseMrzToBac(widget.mrz);
      if (bac == null) {
        if (!mounted) return;
        setState(() => _status = "Invalid MRZ");
        return;
      }
      await _readWithBac(bac);
      if (!mounted) return;
      if (_mrz != null && _status == "Done") {
        final data = _buildResultDataMap();
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => NfcResultPage(data: data)));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = "Unexpected error");
    }
  }

  Future<void> _readWithBac(_BacKey bac) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = "Hold passport";
      _mrz = null;
      _faceBytes = null;
      _faceMime = null;
    });

    try {
      await _nfc.connect(iosAlertMessage: "Hold phone near passport");
      final p = Passport(_nfc);
      final key = DBAKey(bac.docNumber, bac.dob, bac.doe);
      await p.startSession(key);

      if (!mounted) return;
      setState(() => _status = "Reading...");

      MRZ? mrzLocal;
      Uint8List? faceLocal;
      String? mimeLocal;

      final com = await p.readEfCOM();
      if (com.dgTags.contains(EfDG1.TAG)) {
        final dg1 = await p.readEfDG1();
        mrzLocal = dg1.mrz;
      }
      if (com.dgTags.contains(EfDG2.TAG)) {
        final dg2 = await p.readEfDG2();
        final fx = _extractFaceSafe(dg2);
        faceLocal = fx.bytes;
        mimeLocal = fx.mime;
      }

      if (!mounted) return;
      setState(() {
        _mrz = mrzLocal;
        _faceBytes = faceLocal;
        _faceMime = mimeLocal;
        _status = "Done";
      });
    } on PlatformException catch (e) {
      final s = (e.message ?? '').toLowerCase();
      var msg = "Read error";
      if (s.contains("security status") || s.contains("not satisfied")) {
        msg = "Check MRZ";
      }
      if (s.contains("timeout")) msg = "Timeout";
      if (s.contains("tag was lost")) msg = "Tag lost";
      if (!mounted) return;
      setState(() => _status = msg);
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = "Read error");
    } finally {
      try {
        await _nfc.disconnect(iosAlertMessage: _status.isEmpty ? "" : _status);
      } catch (_) {}
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _buildResultDataMap() {
    final m = _mrz;
    final hasDG2 = _faceBytes != null;

    String? b64;
    String? faceHint;
    if (_faceBytes != null) {
      if (_faceMime == 'image/jpeg' || _faceMime == 'image/png') {
        b64 = base64Encode(_faceBytes!);
        faceHint = 'renderable';
      } else if (_faceMime == 'image/jp2') {
        b64 = null;
        faceHint = 'jp2 (not directly renderable)';
      }
    }

    String fmtDate(DateTime? d) =>
        (d == null) ? '' : DateFormat('yyyy-MM-dd').format(d);

    return <String, dynamic>{
      'faceImageBase64': b64 ?? '',
      'faceImageFilePath': '',
      'faceImageUri': '',
      'givenNames': m?.firstName ?? '',
      'surname': m?.lastName ?? '',
      'fullNameFromMRZ': [
        (m?.firstName ?? '').trim(),
        (m?.lastName ?? '').trim(),
      ].where((e) => e.isNotEmpty).join(' '),
      'sex': m?.gender ?? '',
      'nationality': m?.nationality ?? '',
      'dateOfBirth': fmtDate(m?.dateOfBirth),
      'documentCode': m?.documentCode ?? '',
      'documentNumber': m?.documentNumber ?? '',
      'issuingCountry': m?.country ?? '',
      'dateOfExpiry': fmtDate(m?.dateOfExpiry),
      'mrz': widget.mrz,
      'hasDG2': hasDG2,
      '_faceMime': _faceMime ?? '',
      '_faceHint': faceHint ?? '',
    };
  }

  @override
  void dispose() {
    _nfc.disconnect(iosAlertMessage: "").catchError((_) {});
    super.dispose();
  }

  // ---------------------------- UI ----------------------------

  String _statusLabel() => _status.isEmpty ? 'Ready' : _status;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('NFC Scan', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    height: 280,
                    child: Lottie.asset(
                      'assets/gif/nfc_animation.json',
                      repeat: true,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.nfc_rounded,
                        size: 120,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'NFC Scan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _titleColor,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        child: _busy
                            ? const SizedBox(
                                key: ValueKey('spinner'),
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const SizedBox(key: ValueKey('no-spinner')),
                      ),
                      if (_busy) const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _statusLabel(),
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------ MRZ/BAC utils & face extract ------------------

class _BacKey {
  final String docNumber;
  final DateTime dob;
  final DateTime doe;
  _BacKey(this.docNumber, this.dob, this.doe);
}

_BacKey? _parseMrzToBac(String mrz) {
  final parts = mrz.trim().split('\n');
  if (parts.length == 2 &&
      parts[0].length == 44 &&
      parts[1].length == 44 &&
      parts[0].startsWith('P')) {
    final l2 = parts[1];
    final doc = l2.substring(0, 9).replaceAll('<', '');
    final dobYYMMDD = l2.substring(13, 19);
    final doeYYMMDD = l2.substring(21, 27);
    final dob = _yymmdd(dobYYMMDD, isDob: true);
    final doe = _yymmdd(doeYYMMDD, isDob: false);
    if (dob == null || doe == null) return null;
    return _BacKey(doc, dob, doe);
  }
  if (parts.length == 2 && parts[0].length == 36 && parts[1].length == 36) {
    final l2 = parts[1];
    final doc = l2.substring(0, 9).replaceAll('<', '');
    final dobYYMMDD = l2.substring(13, 19);
    final doeYYMMDD = l2.substring(21, 27);
    final dob = _yymmdd(dobYYMMDD, isDob: true);
    final doe = _yymmdd(doeYYMMDD, isDob: false);
    if (dob == null || doe == null) return null;
    return _BacKey(doc, dob, doe);
  }
  if (parts.length == 3 &&
      parts[0].length == 30 &&
      parts[1].length == 30 &&
      parts[2].length == 30) {
    final l1 = parts[0];
    final l2 = parts[1];
    final doc = l1.substring(5, 14).replaceAll('<', '');
    final dobYYMMDD = l2.substring(0, 6);
    final doeYYMMDD = l2.substring(8, 14);
    final dob = _yymmdd(dobYYMMDD, isDob: true);
    final doe = _yymmdd(doeYYMMDD, isDob: false);
    if (dob == null || doe == null) return null;
    return _BacKey(doc, dob, doe);
  }
  return null;
}

DateTime? _yymmdd(String s, {required bool isDob}) {
  if (s.length != 6) return null;
  final yy = int.tryParse(s.substring(0, 2));
  final mm = int.tryParse(s.substring(2, 4));
  final dd = int.tryParse(s.substring(4, 6));
  if (yy == null || mm == null || dd == null) return null;
  final year = (yy >= 50) ? 1900 + yy : 2000 + yy;
  try {
    return DateTime(year, mm, dd);
  } catch (_) {
    return null;
  }
}

class _Fx {
  final Uint8List? bytes;
  final String? mime;
  const _Fx(this.bytes, this.mime);
}

_Fx _extractFaceSafe(EfDG2 dg2) {
  try {
    final d = dg2 as dynamic;
    final infos = d.faceInfos;
    if (infos != null && infos.isNotEmpty) {
      final img = infos.first.images.first;
      return _Fx(
        img.imageData as Uint8List,
        (img.mimeType as String?) ?? 'image/jpeg',
      );
    }
  } catch (_) {}
  try {
    final data = dg2.toBytes();
    // JPEG
    for (int i = 0; i + 1 < data.length; i++) {
      if (data[i] == 0xFF && data[i + 1] == 0xD8) {
        int j = i + 2;
        while (j + 1 < data.length &&
            !(data[j] == 0xFF && data[j + 1] == 0xD9)) {
          j++;
        }
        if (j + 1 < data.length) {
          return _Fx(data.sublist(i, j + 2), 'image/jpeg');
        }
        break;
      }
    }
    // JP2
    for (int i = 0; i + 7 < data.length; i++) {
      if (data[i] == 0x00 &&
          data[i + 1] == 0x00 &&
          data[i + 2] == 0x00 &&
          data[i + 3] == 0x0C &&
          data[i + 4] == 0x6A &&
          data[i + 5] == 0x50 &&
          data[i + 6] == 0x20 &&
          data[i + 7] == 0x20) {
        return _Fx(data.sublist(i), 'image/jp2');
      }
    }
  } catch (_) {}
  return const _Fx(null, null);
}
