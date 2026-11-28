import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Membuka aplikasi WhatsApp langsung ke nomor tujuan (tanpa teks chat bawaan).
class WhatsappLauncher {
  /// Normalisasi nomor ke format internasional tanpa tanda `+` (contoh: 6281234567890).
  static String normalize(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    } else if (digits.startsWith('8')) {
      digits = '62$digits';
    }
    return digits;
  }

  /// Buka chat WhatsApp ke [phone]. Mengembalikan `true` jika berhasil membuka aplikasi.
  static Future<bool> open(BuildContext context, String? phone) async {
    final number = normalize(phone ?? '');
    if (number.length < 9) {
      _toast(context, 'Nomor WhatsApp tujuan belum tersedia.');
      return false;
    }

    final targets = <Uri>[
      Uri.parse('whatsapp://send?phone=$number'),
      Uri.parse('https://wa.me/$number'),
    ];

    for (final uri in targets) {
      try {
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (ok) return true;
      } catch (e) {
        debugPrint('WhatsappLauncher gagal membuka $uri: $e');
      }
    }

    if (context.mounted) {
      _toast(context, 'Tidak dapat membuka WhatsApp. Pastikan aplikasi WhatsApp terpasang.');
    }
    return false;
  }

  static void _toast(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
