import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/company_info.dart';

/// Pembuat berkas PDF asli untuk Buku Panduan Operasional & Perawatan Mesin.
class ManualBookPdfBuilder {
  static const List<Map<String, String>> sopSteps = [
    {
      'title': '1. Pemasangan & Listrik',
      'desc':
          'Pastikan grounding terpasang baik dan tegangan listrik stabil sesuai spesifikasi daya sebelum menghidupkan mesin.',
    },
    {
      'title': '2. Uji Operasional Mesin',
      'desc':
          'Jalankan mesin tanpa beban (dry run) selama 3 menit untuk memeriksa putaran motor dan sensor suhu.',
    },
    {
      'title': '3. SOP Pengoperasian Harian',
      'desc':
          'Masukkan bahan baku secara bertahap sesuai kapasitas batch agar motor tidak kelebihan beban (overload).',
    },
    {
      'title': '4. Perawatan & Pelumasan',
      'desc':
          'Bersihkan sisa residu pasca-produksi dan lakukan pelumasan bearing berkala menggunakan grease food-grade.',
    },
    {
      'title': '5. Tombol Emergency Stop',
      'desc':
          'Gunakan tombol darurat bila terjadi lonjakan arus atau hambatan mekanis mendadak.',
    },
  ];

  static const String footerNote =
      'Dokumen panduan resmi PT Manufactur Dynamic Indonesia. Dilampirkan bersama unit & Kartu Garansi 2 Tahun.';

  static Future<Uint8List> build({
    required CompanyInfo company,
    required String machineName,
    String modelCode = '',
    String capacity = '-',
    String power = '-',
    String powerSource = '',
    String dimension = '',
    String weight = '',
    String material = '',
  }) async {
    final doc = pw.Document(
      title: 'Panduan Operasional & Perawatan Mesin - $machineName',
      author: company.name,
    );

    const darkText = PdfColor.fromInt(0xFF09090B);
    const mutedText = PdfColor.fromInt(0xFF52525B);
    const borderColor = PdfColor.fromInt(0xFFE4E4E7);
    const surfaceBg = PdfColor.fromInt(0xFFF4F4F5);
    const noteBg = PdfColor.fromInt(0xFFECFDF5);
    const noteBorder = PdfColor.fromInt(0xFFA7F3D0);
    const noteText = PdfColor.fromInt(0xFF065F46);

    final specRows = <Map<String, String>>[
      {'label': 'Kapasitas Kerja', 'value': capacity.trim().isEmpty ? '-' : capacity.trim()},
      {'label': 'Kebutuhan Daya', 'value': power.trim().isEmpty ? '-' : power.trim()},
      if (modelCode.trim().isNotEmpty && modelCode.trim() != '-')
        {'label': 'Kode Model', 'value': modelCode.trim()},
      if (powerSource.trim().isNotEmpty && powerSource.trim() != '-')
        {'label': 'Sumber Listrik', 'value': powerSource.trim()},
      if (dimension.trim().isNotEmpty && dimension.trim() != '-')
        {'label': 'Dimensi', 'value': dimension.trim()},
      if (weight.trim().isNotEmpty && weight.trim() != '-')
        {'label': 'Bobot Mesin', 'value': weight.trim()},
      if (material.trim().isNotEmpty && material.trim() != '-')
        {'label': 'Material Kontak Produk', 'value': material.trim()},
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header Perusahaan
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      company.name.toUpperCase(),
                      style: const pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                    if (company.fullAddress.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          company.fullAddress,
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: mutedText,
                          ),
                        ),
                      ),
                    if (company.contactNumber.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          'Layanan Teknis / WhatsApp: ${company.contactNumber}',
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: darkText,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'MANUAL BOOK',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 12),
          pw.Divider(color: borderColor, thickness: 1),
          pw.SizedBox(height: 14),

          // Judul Dokumen & Nama Mesin
          pw.Text(
            'Panduan Operasional & Perawatan Mesin',
            style: const pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            machineName,
            style: const pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: mutedText,
            ),
          ),

          pw.SizedBox(height: 16),

          // Spesifikasi Ringkas
          pw.Text(
            'SPESIFIKASI RINGKAS UNIT',
            style: const pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: borderColor, width: 0.8),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(5),
            },
            children: [
              for (final row in specRows)
                pw.TableRow(
                  children: [
                    pw.Container(
                      color: surfaceBg,
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      child: pw.Text(
                        row['label']!,
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: mutedText,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      child: pw.Text(
                        row['value']!,
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          pw.SizedBox(height: 20),

          // 5 Langkah SOP
          pw.Text(
            'PANDUAN STANDAR PENGOPERASIAN (SOP)',
            style: const pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 10),

          for (final step in sopSteps)
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: borderColor),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    step['title']!,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: darkText,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    step['desc']!,
                    style: const pw.TextStyle(
                      fontSize: 9.5,
                      color: mutedText,
                      lineSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),

          pw.SizedBox(height: 16),

          // Catatan Garansi Resmi
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: noteBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: noteBorder),
            ),
            child: pw.Text(
              footerNote,
              style: const pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: noteText,
              ),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
