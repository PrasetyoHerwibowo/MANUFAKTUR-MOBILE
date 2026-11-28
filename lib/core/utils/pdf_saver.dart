import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Menyimpan berkas PDF hasil generate ke perangkat customer secara nyata.
class PdfSaver {
  /// Simpan [bytes] sebagai [fileName]. Android/iOS membuka dialog "Simpan ke..." sistem
  /// (misal folder Download). Jika dialog tidak tersedia, berkas disimpan ke folder aplikasi.
  /// Mengembalikan lokasi berkas bila berhasil, atau `null` bila dibatalkan/gagal.
  static Future<String?> save(
    BuildContext context,
    Uint8List bytes,
    String fileName,
  ) async {
    final safeName = fileName.toLowerCase().endsWith('.pdf') ? fileName : '$fileName.pdf';
    String? savedPath;

    try {
      savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan PDF',
        fileName: safeName,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: bytes,
      );

      if (savedPath == null) {
        _toast(context, 'Unduhan dibatalkan.', const Color(0xFFD97706));
        return null;
      }

      // Desktop/web mengembalikan path tanpa menulis berkas.
      if (!kIsWeb && !(Platform.isAndroid || Platform.isIOS)) {
        await File(savedPath).writeAsBytes(bytes, flush: true);
      }
    } catch (e) {
      debugPrint('PdfSaver saveFile gagal, fallback ke folder aplikasi: $e');
      try {
        final dir = (await getExternalStorageDirectory()) ?? await getApplicationDocumentsDirectory();
        final file = File('${dir.path}${Platform.pathSeparator}$safeName');
        await file.writeAsBytes(bytes, flush: true);
        savedPath = file.path;
      } catch (e2) {
        debugPrint('PdfSaver fallback gagal: $e2');
        _toast(context, 'Gagal menyimpan PDF ke perangkat.', const Color(0xFFDC2626));
        return null;
      }
    }

    _toast(context, 'PDF berhasil diunduh: $safeName', const Color(0xFF16A34A));
    return savedPath;
  }

  static void _toast(BuildContext context, String message, Color color) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
