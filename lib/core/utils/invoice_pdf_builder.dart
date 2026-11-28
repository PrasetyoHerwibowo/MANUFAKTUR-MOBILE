import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/company_info.dart';

/// Satu baris item mesin pada invoice pembayaran.
class InvoiceItemEntry {
  final String name;
  final int quantity;
  final String unitPriceText;
  final String subtotalText;

  const InvoiceItemEntry({
    required this.name,
    required this.quantity,
    required this.unitPriceText,
    required this.subtotalText,
  });
}

/// Satu baris termin pembayaran (DP 50% / Pelunasan 50%) beserta rekening tujuan.
class InvoicePaymentEntry {
  final String label;
  final String amountText;
  final String statusLabel;
  final bool isPaid;
  final String? paidAt;
  final String? bankName;
  final String? accountNumber;
  final String? accountHolder;
  final String? paymentCode;

  const InvoicePaymentEntry({
    required this.label,
    required this.amountText,
    required this.statusLabel,
    required this.isPaid,
    this.paidAt,
    this.bankName,
    this.accountNumber,
    this.accountHolder,
    this.paymentCode,
  });

  String get bankSummary {
    final parts = <String>[];
    if (bankName != null && bankName!.trim().isNotEmpty) {
      parts.add(bankName!.trim());
    }
    if (accountNumber != null && accountNumber!.trim().isNotEmpty) {
      parts.add(accountNumber!.trim());
    }
    if (accountHolder != null && accountHolder!.trim().isNotEmpty) {
      parts.add('a.n. ${accountHolder!.trim()}');
    }
    return parts.join(' | ');
  }
}

/// Pembuat berkas PDF asli untuk Invoice Pembayaran (tanpa faktur pajak / NPWP).
class InvoicePdfBuilder {
  static Future<Uint8List> build({
    required CompanyInfo company,
    required String invoiceNumber,
    required String orderCode,
    required String date,
    required String customerCompany,
    String? customerName,
    String? customerAddress,
    required List<InvoiceItemEntry> items,
    required String totalText,
    required String dpText,
    required String pelunasanText,
    required bool isDpPaid,
    required bool isFullyPaid,
    required List<InvoicePaymentEntry> payments,
    List<BankAccountInfo> bankAccounts = const [],
  }) async {
    final doc = pw.Document(
      title: 'Invoice Pembayaran $orderCode',
      author: company.name,
    );

    const darkText = PdfColor.fromInt(0xFF09090B);
    const mutedText = PdfColor.fromInt(0xFF52525B);
    const borderColor = PdfColor.fromInt(0xFFE4E4E7);
    const surfaceBg = PdfColor.fromInt(0xFFF4F4F5);
    const successColor = PdfColor.fromInt(0xFF16A34A);
    const warningColor = PdfColor.fromInt(0xFFD97706);

    final statusSummary = isFullyPaid
        ? 'LUNAS'
        : (isDpPaid ? 'DP 50% TERBAYAR' : 'MENUNGGU PEMBAYARAN');
    final statusColor = isFullyPaid
        ? successColor
        : (isDpPaid ? const PdfColor.fromInt(0xFF0284C7) : warningColor);

    final effectiveBanks =
        bankAccounts.isNotEmpty ? bankAccounts : company.bankAccounts;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header Perusahaan
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      company.name.toUpperCase(),
                      style: const pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    if (company.fullAddress.isNotEmpty)
                      pw.Text(
                        company.fullAddress,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: mutedText,
                        ),
                      ),
                    if (company.contactNumber.isNotEmpty ||
                        company.email.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          [
                            if (company.contactNumber.isNotEmpty)
                              'Telp/WA: ${company.contactNumber}',
                            if (company.email.isNotEmpty) company.email,
                          ].join('  |  '),
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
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
                      'INVOICE PEMBAYARAN',
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: statusColor, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      statusSummary,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 14),
          pw.Divider(color: borderColor, thickness: 1),
          pw.SizedBox(height: 12),

          // Metadata Customer & Invoice
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DITERBITKAN UNTUK',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: mutedText,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      customerCompany,
                      style: const pw.TextStyle(
                        fontSize: 11.5,
                        fontWeight: pw.FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                    if (customerName != null && customerName.trim().isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          'UP: ${customerName.trim()}',
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: mutedText,
                          ),
                        ),
                      ),
                    if (customerAddress != null &&
                        customerAddress.trim().isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          customerAddress.trim(),
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                flex: 4,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: surfaceBg,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: borderColor),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _metaRow('No. Invoice', invoiceNumber, darkText, mutedText),
                      pw.SizedBox(height: 4),
                      _metaRow('No. Pesanan', orderCode, darkText, mutedText),
                      pw.SizedBox(height: 4),
                      _metaRow('Tanggal', date, darkText, mutedText),
                    ],
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 18),

          // Tabel Item Mesin
          pw.Table(
            border: pw.TableBorder.all(color: borderColor, width: 0.8),
            columnWidths: const {
              0: pw.FlexColumnWidth(4),
              1: pw.FlexColumnWidth(1),
              2: pw.FlexColumnWidth(2.2),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: surfaceBg),
                children: [
                  _tableHeaderCell('Item Mesin', darkText),
                  _tableHeaderCell('Qty', darkText, align: pw.TextAlign.center),
                  _tableHeaderCell('Harga Satuan', darkText, align: pw.TextAlign.right),
                  _tableHeaderCell('Subtotal', darkText, align: pw.TextAlign.right),
                ],
              ),
              for (final item in items)
                pw.TableRow(
                  children: [
                    _tableBodyCell(item.name, darkText),
                    _tableBodyCell(
                      '${item.quantity}',
                      darkText,
                      align: pw.TextAlign.center,
                    ),
                    _tableBodyCell(
                      item.unitPriceText,
                      mutedText,
                      align: pw.TextAlign.right,
                    ),
                    _tableBodyCell(
                      item.subtotalText,
                      darkText,
                      align: pw.TextAlign.right,
                      bold: true,
                    ),
                  ],
                ),
            ],
          ),

          pw.SizedBox(height: 14),

          // Ringkasan Total
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 240,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: surfaceBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: borderColor),
              ),
              child: pw.Column(
                children: [
                  _summaryRow('DP 50%', dpText, mutedText, darkText),
                  pw.SizedBox(height: 4),
                  _summaryRow('Pelunasan 50%', pelunasanText, mutedText, darkText),
                  pw.Divider(color: borderColor, height: 12),
                  _summaryRow(
                    'TOTAL TAGIHAN',
                    totalText,
                    darkText,
                    darkText,
                    bold: true,
                    fontSize: 11,
                  ),
                ],
              ),
            ),
          ),

          pw.SizedBox(height: 18),

          // Rincian Pembayaran & Rekening Tujuan
          pw.Text(
            'RINCIAN PEMBAYARAN & REKENING TUJUAN',
            style: const pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 8),

          for (final p in payments)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderColor),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          p.label,
                          style: const pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: darkText,
                          ),
                        ),
                      ),
                      pw.Text(
                        p.amountText,
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: p.isPaid ? successColor : warningColor,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Status: ${p.statusLabel}',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: p.isPaid ? successColor : warningColor,
                        ),
                      ),
                      if (p.paidAt != null && p.paidAt!.trim().isNotEmpty)
                        pw.Text(
                          'Tanggal Bayar: ${p.paidAt}',
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: mutedText,
                          ),
                        ),
                    ],
                  ),
                  if (p.bankSummary.isNotEmpty) ...[
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Rekening Tujuan: ${p.bankSummary}',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: darkText,
                      ),
                    ),
                  ],
                  if (p.paymentCode != null && p.paymentCode!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Kode Transaksi: ${p.paymentCode}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: mutedText,
                      ),
                    ),
                  ],
                ],
              ),
            ),

          if (effectiveBanks.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              'REKENING RESMI PERUSAHAAN',
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: mutedText,
              ),
            ),
            pw.SizedBox(height: 4),
            for (final bank in effectiveBanks)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text(
                  '- ${bank.bankName} | No. Rek: ${bank.accountNumber} | a.n. ${bank.holder}',
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: darkText,
                  ),
                ),
              ),
          ],

          pw.SizedBox(height: 16),

          // Catatan Kaki
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: surfaceBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: borderColor),
            ),
            child: pw.Text(
              'Dokumen ini merupakan bukti invoice pembayaran sah dari ${company.name}. Simpan dokumen ini sebagai arsip transaksi resmi Anda.',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: mutedText,
              ),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _metaRow(
    String label,
    String value,
    PdfColor darkText,
    PdfColor mutedText,
  ) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 66,
          child: pw.Text(
            label,
            style: pw.TextStyle(fontSize: 8.5, color: mutedText),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _tableHeaderCell(
    String text,
    PdfColor color, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _tableBodyCell(
    String text,
    PdfColor color, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor, {
    bool bold = false,
    double fontSize = 9,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: labelColor,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: pw.FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
