import 'dart:convert';
import 'dart:io';
import 'package:doc_cccd/pages/document/document_scan_page.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class NfcResultPage extends StatelessWidget {
  const NfcResultPage({super.key, required this.data});
  final Map<String, dynamic> data;

  Widget _faceImage() {
    final b64 = (data['faceImageBase64'] ?? '').toString();
    final filePath = (data['faceImageFilePath'] ?? '').toString();
    final uri = (data['faceImageUri'] ?? '').toString();

    if (b64.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(b64),
          width: 160,
          height: 160,
          fit: BoxFit.cover,
        );
      } catch (_) {}
    }
    if (filePath.isNotEmpty) {
      try {
        return Image.file(
          File(filePath),
          width: 160,
          height: 160,
          fit: BoxFit.cover,
        );
      } catch (_) {}
    }
    if (uri.startsWith('file://')) {
      try {
        return Image.file(
          File(Uri.parse(uri).toFilePath()),
          width: 160,
          height: 160,
          fit: BoxFit.cover,
        );
      } catch (_) {}
    }
    return const CircleAvatar(
      radius: 80,
      backgroundColor: Colors.white10,
      child: Icon(Icons.person, size: 60, color: Colors.white70),
    );
  }

  Widget _row(String l, String r) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 160,
          child: Text(
            l,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            r.isEmpty ? '-' : r,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final givenNames = (data['givenNames'] ?? '').toString();
    final surname = (data['surname'] ?? '').toString();
    final fullName = (data['fullNameFromMRZ'] ?? '').toString().trim();
    final gender = (data['sex'] ?? '').toString();
    final nationality = (data['nationality'] ?? '').toString();
    final dob = (data['dateOfBirth'] ?? '').toString();
    final docCode = (data['documentCode'] ?? '').toString();
    final docNumber = (data['documentNumber'] ?? '').toString();
    final issuing = (data['issuingCountry'] ?? data['issuingState'] ?? '')
        .toString();
    final expiry = (data['dateOfExpiry'] ?? '').toString();
    final mrzRaw = (data['mrz'] ?? '').toString();

    final hasDG2 =
        data['hasDG2'] == true || data['hasDG2']?.toString() == 'true';
    final faceHint = (data['_faceHint'] ?? '').toString();
    final faceMime = (data['_faceMime'] ?? '').toString();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const DocumentScanPage()),
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: const Text(
            'Document details',
            style: TextStyle(color: Colors.white),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const DocumentScanPage()),
              );
            },
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _faceImage(),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Personal information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            _row(
              'Full name',
              fullName.isNotEmpty ? fullName : '$givenNames $surname'.trim(),
            ),
            _row('Given name', givenNames),
            _row('Name', surname),
            _row('Gender', gender),
            _row('Nationality', nationality),
            _row('Date of birth', dob),

            const SizedBox(height: 24),
            const Text(
              'Document information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            _row('Document code', docCode),
            _row('Document number', docNumber),
            _row('Issuing country', issuing),
            _row('Date of expiry', expiry),
            const SizedBox(height: 12),
            _row(
              'DG2 Face',
              hasDG2 ? 'present ($faceMime, $faceHint)' : 'missing',
            ),

            const SizedBox(height: 16),
            const Text(
              'MRZ',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                mrzRaw.isEmpty ? '-' : mrzRaw,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  height: 1.25,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
