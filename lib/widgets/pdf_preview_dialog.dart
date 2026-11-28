import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/models/company_info.dart';
import '../core/services/api_service.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/invoice_pdf_builder.dart';
import '../core/utils/manual_book_pdf_builder.dart';
import '../core/utils/pdf_saver.dart';
import '../providers/app_state.dart';

class PdfPreviewModal extends StatefulWidget {
  final String title;
  final String subtitle;
  final String pdfType; // 'INVOICE', 'MANUAL_BOOK', 'QUOTATION'
  final Map<String, dynamic>? data;

  const PdfPreviewModal({
    super.key,
    required this.title,
    required this.subtitle,
    required this.pdfType,
    this.data,
  });

  @override
  State<PdfPreviewModal> createState() => _PdfPreviewModalState();
}

class _PdfPreviewModalState extends State<PdfPreviewModal> {
  Map<String, dynamic>? _remoteInvoice;
  bool _isLoadingInvoice = false;
  bool _isDownloading = false;

  bool get _isInvoice =>
      widget.pdfType == 'INVOICE' || widget.pdfType == 'FAKTUR_PAJAK';

  bool get _isManualBook => widget.pdfType == 'MANUAL_BOOK';

  @override
  void initState() {
    super.initState();
    if (_isInvoice) {
      _loadInvoiceFromBackend();
    }
  }

  Future<void> _loadInvoiceFromBackend() async {
    final orderIdOrCode =
        (widget.data?['orderId'] ?? widget.data?['poNumber'] ?? widget.subtitle)
            .toString()
            .trim();
    if (orderIdOrCode.isEmpty) return;

    setState(() => _isLoadingInvoice = true);
    try {
      final fetched = await ApiService.fetchInvoiceData(orderIdOrCode);
      if (mounted && fetched != null) {
        setState(() => _remoteInvoice = fetched);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingInvoice = false);
      }
    }
  }

  String _formatRupiah(num value) {
    final formatted = value
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'Rp $formatted';
  }

  String _todayFormatted() {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final now = DateTime.now();
    final day = now.day.toString().padLeft(2, '0');
    return '$day ${months[now.month - 1]} ${now.year}';
  }

  String get _displayHeaderTitle {
    if (_isInvoice) {
      if (widget.title.toLowerCase().contains('faktur')) {
        return 'Invoice Pembayaran';
      }
      return widget.title.trim().isEmpty ? 'Invoice Pembayaran' : widget.title;
    }
    return widget.title;
  }

  String get _badgeLabel {
    if (_isInvoice) return 'INVOICE';
    return widget.pdfType;
  }

  List<BankAccountInfo> _resolveBankAccounts(CompanyInfo company) {
    final remoteBanks = _remoteInvoice?['bank_accounts'];
    if (remoteBanks is List && remoteBanks.isNotEmpty) {
      final parsed = <BankAccountInfo>[];
      for (final item in remoteBanks) {
        if (item is Map) {
          parsed.add(BankAccountInfo.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      if (parsed.isNotEmpty) return parsed;
    }
    return company.bankAccounts;
  }

  BankAccountInfo? _matchBankAccount(
    String? hint,
    List<BankAccountInfo> banks,
  ) {
    if (hint == null || hint.trim().isEmpty) return null;
    final lower = hint.toLowerCase();
    final digits = hint.replaceAll(RegExp(r'[^0-9]'), '');
    for (final b in banks) {
      if (digits.length >= 6 &&
          b.rawNumber.isNotEmpty &&
          digits.contains(b.rawNumber)) {
        return b;
      }
      if (lower.contains(b.code.toLowerCase()) ||
          lower.contains(b.shortName.toLowerCase()) ||
          lower.contains(b.bankName.toLowerCase())) {
        return b;
      }
    }
    return null;
  }

  _ResolvedInvoice _resolveInvoiceData(CompanyInfo company) {
    final remote = _remoteInvoice;
    final local = widget.data;
    final banks = _resolveBankAccounts(company);

    final orderCode =
        (remote?['po_number'] ?? local?['poNumber'] ?? widget.subtitle)
            .toString()
            .trim();
    final invoiceNumber = (remote?['invoice_number'] ?? 'INV/$orderCode')
        .toString()
        .trim();
    final date = (remote?['date'] ?? local?['orderDate'] ?? _todayFormatted())
        .toString()
        .trim();
    final customerCompany =
        (remote?['customer_company'] ?? local?['company'] ?? '-')
            .toString()
            .trim();
    final customerName = (remote?['customer_name'] ?? local?['customerName'])
        ?.toString()
        .trim();
    final customerAddress =
        (remote?['customer_address'] ?? local?['deliveryAddress'])
            ?.toString()
            .trim();

    final totalText = remote?['total_amount'] is num
        ? _formatRupiah(remote!['total_amount'] as num)
        : (local?['total'] ?? 'Rp 0').toString();
    final dpText = remote?['dp_amount'] is num
        ? _formatRupiah(remote!['dp_amount'] as num)
        : (local?['dp'] ?? 'Rp 0').toString();
    final pelunasanText = remote?['pelunasan_amount'] is num
        ? _formatRupiah(remote!['pelunasan_amount'] as num)
        : (local?['pelunasan'] ?? 'Rp 0').toString();

    final items = <InvoiceItemEntry>[];
    final remoteItems = remote?['items'];
    if (remoteItems is List && remoteItems.isNotEmpty) {
      for (final raw in remoteItems) {
        if (raw is Map) {
          final qty = raw['quantity'] is num
              ? (raw['quantity'] as num).toInt()
              : 1;
          final unitPrice = raw['unit_price'] is num
              ? _formatRupiah(raw['unit_price'] as num)
              : totalText;
          final subtotal = raw['subtotal'] is num
              ? _formatRupiah(raw['subtotal'] as num)
              : totalText;
          items.add(
            InvoiceItemEntry(
              name: (raw['name'] ?? local?['productName'] ?? 'Mesin Industri')
                  .toString(),
              quantity: qty,
              unitPriceText: unitPrice,
              subtotalText: subtotal,
            ),
          );
        }
      }
    }
    if (items.isEmpty) {
      final qty = local?['quantity'] is int ? local!['quantity'] as int : 1;
      items.add(
        InvoiceItemEntry(
          name: (local?['productName'] ?? 'Mesin Industri PT MDI').toString(),
          quantity: qty,
          unitPriceText: totalText,
          subtotalText: totalText,
        ),
      );
    }

    final payments = <InvoicePaymentEntry>[];
    final remotePayments = remote?['payments'];
    if (remotePayments is List && remotePayments.isNotEmpty) {
      for (final raw in remotePayments) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final type = (map['type'] ?? '').toString().toLowerCase();
        final label =
            (map['label'] ??
                    (type == 'dp'
                        ? 'Uang Muka (DP 50%)'
                        : type == 'pelunasan'
                        ? 'Pelunasan Sisa 50%'
                        : 'Pembayaran'))
                .toString();
        final amountText = map['amount'] is num
            ? _formatRupiah(map['amount'] as num)
            : (map['amount']?.toString() ?? '-');
        final statusRaw = (map['status'] ?? '').toString().toLowerCase();
        final isPaid =
            statusRaw == 'lunas' ||
            statusRaw == 'paid' ||
            statusRaw == 'verified' ||
            statusRaw == 'terverifikasi' ||
            map['is_paid'] == true ||
            map['is_success'] == true;
        final statusLabel =
            (map['status_label'] ??
                    (isPaid
                        ? 'Lunas / Terverifikasi'
                        : (statusRaw == 'gagal' || statusRaw == 'ditolak'
                              ? 'Ditolak'
                              : 'Menunggu Verifikasi')))
                .toString();
        final paidAt = map['paid_at']?.toString();
        final paymentCode = map['payment_code']?.toString();

        String? bankName = map['bank_name']?.toString().trim();
        String? accountNumber = map['account_number']?.toString().trim();
        String? accountHolder = map['account_holder']?.toString().trim();

        final rawBankAcc = map['bank_account'];
        if (rawBankAcc is Map) {
          bankName ??= (rawBankAcc['bank_name'] ?? rawBankAcc['bank'])
              ?.toString()
              .trim();
          accountNumber ??=
              (rawBankAcc['account_number'] ?? rawBankAcc['account'])
                  ?.toString()
                  .trim();
          accountHolder ??=
              (rawBankAcc['account_holder'] ?? rawBankAcc['holder'])
                  ?.toString()
                  .trim();
        } else if (rawBankAcc is String && rawBankAcc.trim().isNotEmpty) {
          final matched = _matchBankAccount(rawBankAcc, banks);
          if (matched != null) {
            bankName ??= matched.bankName;
            accountNumber ??= matched.accountNumber;
            accountHolder ??= matched.holder;
          } else {
            bankName ??= rawBankAcc.trim();
          }
        }

        if ((bankName == null || bankName.isEmpty) &&
            (accountNumber == null || accountNumber.isEmpty)) {
          final hint = '${map['method'] ?? ''} ${map['notes'] ?? ''}';
          final matched = _matchBankAccount(hint, banks);
          if (matched != null) {
            bankName = matched.bankName;
            accountNumber = matched.accountNumber;
            accountHolder ??= matched.holder;
          }
        }

        if (bankName != null &&
            bankName.isNotEmpty &&
            (accountHolder == null || accountHolder.isEmpty)) {
          accountHolder = company.name;
        }

        payments.add(
          InvoicePaymentEntry(
            label: label,
            amountText: amountText,
            statusLabel: statusLabel,
            isPaid: isPaid,
            paidAt: paidAt,
            bankName: bankName,
            accountNumber: accountNumber,
            accountHolder: accountHolder,
            paymentCode: paymentCode,
          ),
        );
      }
    }

    final isDpPaid =
        remote?['is_dp_paid'] == true ||
        local?['dpPaid'] == true ||
        payments.any((p) => p.label.toLowerCase().contains('dp') && p.isPaid);
    final isFullyPaid =
        remote?['is_fully_paid'] == true ||
        local?['pelunasanPaid'] == true ||
        payments.any(
          (p) => p.label.toLowerCase().contains('pelunasan') && p.isPaid,
        );

    if (payments.isEmpty) {
      final dpBank =
          _matchBankAccount(
            (local?['dpBank'] ?? local?['bankAccount'])?.toString(),
            banks,
          ) ??
          (isDpPaid && banks.isNotEmpty ? banks.first : null);
      final pelunasanBank =
          _matchBankAccount(
            (local?['pelunasanBank'] ?? local?['bankAccount'])?.toString(),
            banks,
          ) ??
          (isFullyPaid && banks.isNotEmpty ? banks.first : null);

      payments.add(
        InvoicePaymentEntry(
          label: 'Uang Muka (DP 50%)',
          amountText: dpText,
          statusLabel: isDpPaid ? 'Terbayar' : 'Menunggu Pembayaran',
          isPaid: isDpPaid,
          bankName: dpBank?.bankName,
          accountNumber: dpBank?.accountNumber,
          accountHolder: dpBank?.holder,
        ),
      );
      payments.add(
        InvoicePaymentEntry(
          label: 'Pelunasan Sisa 50%',
          amountText: pelunasanText,
          statusLabel: isFullyPaid ? 'Lunas' : 'Belum Dibayar',
          isPaid: isFullyPaid,
          bankName: pelunasanBank?.bankName,
          accountNumber: pelunasanBank?.accountNumber,
          accountHolder: pelunasanBank?.holder,
        ),
      );
    }

    return _ResolvedInvoice(
      invoiceNumber: invoiceNumber,
      orderCode: orderCode,
      date: date,
      customerCompany: customerCompany,
      customerName: customerName,
      customerAddress: customerAddress,
      items: items,
      totalText: totalText,
      dpText: dpText,
      pelunasanText: pelunasanText,
      isDpPaid: isDpPaid,
      isFullyPaid: isFullyPaid,
      payments: payments,
      bankAccounts: banks,
    );
  }

  Future<void> _handleDownloadPdf(CompanyInfo company) async {
    if (_isDownloading) return;
    setState(() => _isDownloading = true);

    try {
      if (_isManualBook) {
        final machineName = (widget.data?['productName'] ?? widget.subtitle)
            .toString()
            .trim();
        final bytes = await ManualBookPdfBuilder.build(
          company: company,
          machineName: machineName,
          modelCode: (widget.data?['modelCode'] ?? '').toString(),
          capacity: (widget.data?['capacity'] ?? '-').toString(),
          power: (widget.data?['power'] ?? '-').toString(),
          powerSource: (widget.data?['powerSource'] ?? '').toString(),
          dimension: (widget.data?['dimension'] ?? '').toString(),
          weight: (widget.data?['weight'] ?? '').toString(),
          material: (widget.data?['material'] ?? '').toString(),
        );
        final safeName = machineName
            .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
            .replaceAll(RegExp(r'^-+|-+$'), '');
        if (!mounted) return;
        await PdfSaver.save(
          context,
          bytes,
          'ManualBook-${safeName.isEmpty ? 'Mesin' : safeName}.pdf',
        );
      } else {
        final inv = _resolveInvoiceData(company);
        final bytes = await InvoicePdfBuilder.build(
          company: company,
          invoiceNumber: inv.invoiceNumber,
          orderCode: inv.orderCode,
          date: inv.date,
          customerCompany: inv.customerCompany,
          customerName: inv.customerName,
          customerAddress: inv.customerAddress,
          items: inv.items,
          totalText: inv.totalText,
          dpText: inv.dpText,
          pelunasanText: inv.pelunasanText,
          isDpPaid: inv.isDpPaid,
          isFullyPaid: inv.isFullyPaid,
          payments: inv.payments,
          bankAccounts: inv.bankAccounts,
        );
        final safeCode = inv.orderCode
            .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')
            .replaceAll(RegExp(r'^-+|-+$'), '');
        if (!mounted) return;
        await PdfSaver.save(
          context,
          bytes,
          'Invoice-${safeCode.isEmpty ? 'Pembayaran' : safeCode}.pdf',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat dokumen PDF: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final company = context.watch<AppState>().company;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 680),
        child: Column(
          children: [
            // Modal Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _displayHeaderTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            if (_isLoadingInvoice)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
                backgroundColor: Color(0xFFE2E8F0),
              ),

            // Document Canvas (A4 Paper Simulation)
            Expanded(
              child: Container(
                color: const Color(0xFFF1F5F9),
                padding: const EdgeInsets.all(14),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!_isManualBook) ...[
                          _buildCompanyHeader(company),
                          const Divider(
                            height: 22,
                            thickness: 1,
                            color: Color(0xFFE2E8F0),
                          ),
                        ],
                        if (_isInvoice)
                          _buildInvoiceContent(company)
                        else if (_isManualBook)
                          _buildManualBookContent()
                        else
                          _buildQuotationContent(),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Footer Action Bar (Hanya tombol Unduh PDF)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isDownloading
                      ? null
                      : () => _handleDownloadPdf(company),
                  icon: _isDownloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_rounded, size: 18),
                  label: Text(
                    _isDownloading ? 'Menyiapkan PDF...' : 'Unduh PDF',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: 0.6,
                    ),
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyHeader(CompanyInfo company) {
    final contactParts = <String>[
      if (company.contactNumber.trim().isNotEmpty)
        'Telp/WA: ${company.contactNumber.trim()}',
      if (company.email.trim().isNotEmpty) company.email.trim(),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                company.name.toUpperCase(),
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  letterSpacing: 0.3,
                ),
              ),
              if (company.fullAddress.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  company.fullAddress,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
              if (contactParts.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  contactParts.join(' • '),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 8.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.secondary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: AppColors.secondary.withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            _badgeLabel,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: AppColors.secondary,
            ),
          ),
        ),
      ],
    );
  }

  // ================= INVOICE PEMBAYARAN CONTENT =================
  Widget _buildInvoiceContent(CompanyInfo company) {
    final inv = _resolveInvoiceData(company);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Metadata Invoice (responsif, bebas overflow)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'INVOICE PEMBAYARAN',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              _buildMetaLine('No. Invoice', inv.invoiceNumber),
              const SizedBox(height: 3),
              _buildMetaLine('No. Pesanan', inv.orderCode),
              const SizedBox(height: 3),
              _buildMetaLine('Tanggal', inv.date),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Info Customer
        Text(
          'DITERBITKAN UNTUK:',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          inv.customerCompany,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        if (inv.customerName != null && inv.customerName!.isNotEmpty)
          Text(
            'UP: ${inv.customerName}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: const Color(0xFF475569),
            ),
          ),
        if (inv.customerAddress != null && inv.customerAddress!.isNotEmpty)
          Text(
            inv.customerAddress!,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              color: const Color(0xFF64748B),
            ),
          ),

        const SizedBox(height: 14),

        // Tabel Item Mesin
        Table(
          border: TableBorder.all(color: Colors.grey.shade300),
          columnWidths: const {
            0: FlexColumnWidth(3),
            1: FlexColumnWidth(0.9),
            2: FlexColumnWidth(2.1),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade100),
              children: const [
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    'Item Mesin',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: Colors.black,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    'Qty',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: Colors.black,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    'Total Harga',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
            for (final item in inv.items)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      '${item.quantity}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      item.subtotalText,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),

        const SizedBox(height: 14),

        // Rincian Pembayaran & Rekening Tujuan
        Text(
          'RINCIAN PEMBAYARAN & REKENING TUJUAN',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.4,
            color: const Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),

        for (final p in inv.payments) _buildPaymentCard(p),

        const SizedBox(height: 8),
        Divider(color: Colors.grey.shade300),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'TOTAL TAGIHAN',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Flexible(
              child: Text(
                inv.totalText,
                textAlign: TextAlign.right,
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: AppColors.success,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bukti pembayaran sah dari ${company.name}. Simpan dokumen ini sebagai arsip transaksi Anda.',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetaLine(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: const Color(0xFF64748B),
            ),
          ),
        ),
        const Text(
          ': ',
          style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentCard(InvoicePaymentEntry p) {
    final accentColor = p.isPaid ? AppColors.success : AppColors.warning;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  p.label,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                p.amountText,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  p.statusLabel,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
              if (p.paidAt != null && p.paidAt!.trim().isNotEmpty)
                Text(
                  'Tgl Bayar: ${p.paidAt}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
            ],
          ),
          if (p.bankName != null && p.bankName!.isNotEmpty ||
              p.accountNumber != null && p.accountNumber!.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap:
                  (p.accountNumber != null &&
                      p.accountNumber!.trim().isNotEmpty)
                  ? () async {
                      final raw = p.accountNumber!.replaceAll(
                        RegExp(r'[^0-9]'),
                        '',
                      );
                      final text = raw.isNotEmpty
                          ? raw
                          : p.accountNumber!.trim();
                      await Clipboard.setData(ClipboardData(text: text));
                      HapticFeedback.lightImpact();
                      if (!mounted) return;
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(
                          content: Text(
                            'No. rekening ${p.bankName ?? ''} ($text) disalin',
                          ),
                          backgroundColor: AppColors.success,
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  : null,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rekening Tujuan:',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (p.bankName != null && p.bankName!.isNotEmpty)
                                p.bankName!,
                              if (p.accountNumber != null &&
                                  p.accountNumber!.isNotEmpty)
                                p.accountNumber!,
                            ].join(' • '),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (p.accountHolder != null &&
                              p.accountHolder!.isNotEmpty)
                            Text(
                              'a.n. ${p.accountHolder}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 9.5,
                                color: const Color(0xFF475569),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (p.accountNumber != null &&
                        p.accountNumber!.trim().isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: Color(0xFF64748B),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ================= MANUAL BOOK CONTENT =================
  Widget _buildManualBookContent() {
    final machineName = (widget.data?['productName'] ?? widget.subtitle)
        .toString();
    final capacity = (widget.data?['capacity'] ?? '-').toString();
    final power = (widget.data?['power'] ?? '-').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PANDUAN OPERASIONAL & PERAWATAN MESIN',
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          machineName,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 12),

        // Parameter Ringkas
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kapasitas Kerja',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      capacity,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 26, color: const Color(0xFFCBD5E1)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kebutuhan Daya',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      power,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        Text(
          'PANDUAN STANDAR PENGOPERASIAN (SOP):',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.4,
            color: const Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),

        for (final step in ManualBookPdfBuilder.sopSteps)
          _buildGuidePoint(step['title']!, step['desc']!),

        const SizedBox(height: 14),

        // Note Garansi Resmi (tanpa kata Pre-Order / PO)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: Color(0xFF059669),
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ManualBookPdfBuilder.footerNote,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuidePoint(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 14,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: const Color(0xFF334155),
                  height: 1.35,
                ),
                children: [
                  TextSpan(
                    text: '$title: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  TextSpan(text: desc),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= QUOTATION CONTENT =================
  Widget _buildQuotationContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SURAT PENAWARAN HARGA (QUOTATION)',
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Spesifikasi Custom Machine:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const Text(
          '- Custom Dual Boiler Brass Accent\n- Logo Engraving Laser\n- Garansi Pabrik 2 Tahun',
          style: TextStyle(fontSize: 11, color: Colors.black87),
        ),
        const SizedBox(height: 16),
        Text(
          'Harga Penawaran: ${widget.data?['price'] ?? widget.data?['total'] ?? 'Rp 115.000.000'}',
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.secondary,
          ),
        ),
      ],
    );
  }
}

class _ResolvedInvoice {
  final String invoiceNumber;
  final String orderCode;
  final String date;
  final String customerCompany;
  final String? customerName;
  final String? customerAddress;
  final List<InvoiceItemEntry> items;
  final String totalText;
  final String dpText;
  final String pelunasanText;
  final bool isDpPaid;
  final bool isFullyPaid;
  final List<InvoicePaymentEntry> payments;
  final List<BankAccountInfo> bankAccounts;

  const _ResolvedInvoice({
    required this.invoiceNumber,
    required this.orderCode,
    required this.date,
    required this.customerCompany,
    required this.customerName,
    required this.customerAddress,
    required this.items,
    required this.totalText,
    required this.dpText,
    required this.pelunasanText,
    required this.isDpPaid,
    required this.isFullyPaid,
    required this.payments,
    required this.bankAccounts,
  });
}
