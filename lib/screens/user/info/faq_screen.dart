import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../providers/app_state.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = [
      {
        'q': 'Bagaimana skema pembayaran PO Standar (DP 50%)?',
        'a': 'Pemesanan PO mewajibkan pembayaran DP 50% di awal untuk mengunci slot produksi. Sisa pelunasan 50% dibayarkan setelah unit mesin dinyatakan LULUS Quality Control (QC) & siap dikirim.'
      },
      {
        'q': 'Berapa lama estimasi masa garansi mesin?',
        'a': 'Seluruh mesin espresso komersial & roaster mendapatkan garansi manufaktur resmi selama 2 tahun (mencakup suku cadang & kunjungan teknisi).'
      },
      {
        'q': 'Apakah harga sudah termasuk instalasi & training barista?',
        'a': 'Ya, setiap pembelian unit komersial sudah gratis jasa instalasi on-site serta sesi training pengoperasian & pemeliharaan untuk tim barista Anda.'
      },
      {
        'q': 'Bagaimana cara mengajukan mesin dengan spesifikasi Custom?',
        'a': 'Anda dapat mengisi formulir Request for Quotation (RFQ) di menu Custom Order. Tim Engineer kami akan menghubungi Anda dalam 1x24 jam dengan Surat Penawaran Resmi.'
      },
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Pertanyaan Umum (FAQ)"),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: faqs.length + 1,
        itemBuilder: (context, index) {
          if (index == faqs.length) {
            return Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Masih ada pertanyaan lain?",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Hubungi langsung tim support kami melalui WhatsApp untuk konsultasi cepat.",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        WhatsappLauncher.open(
                          context,
                          context.read<AppState>().company.contactNumber,
                        );
                      },
                      icon: const Icon(Icons.chat_bubble_rounded, size: 16),
                      label: Text(
                        "Kontak WhatsApp Tim Support",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final item = faqs[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              title: Text(
                item['q']!,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.primary,
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    item['a']!,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
