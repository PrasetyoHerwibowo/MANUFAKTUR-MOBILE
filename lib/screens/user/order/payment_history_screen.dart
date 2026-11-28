import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/models/company_info.dart';
import '../../../core/models/order_model.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/app_state.dart';
import '../../../widgets/bank_account_card.dart';
import '../../../widgets/pdf_preview_dialog.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  List<Map<String, dynamic>> _paymentLogs = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final appState = context.read<AppState>();
    try {
      await Future.wait([
        appState.loadOrdersFromBackend(),
        appState.loadCompanyInfo(),
      ]);

      final logs = await ApiService.fetchPaymentLogs(email: appState.userEmail);
      if (!mounted) return;

      if (logs == null) {
        setState(() {
          _errorMessage = 'Gagal memuat log pembayaran terbaru dari server. Menampilkan data pesanan tersimpan.';
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _paymentLogs = logs
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat riwayat pembayaran: $e';
        _isLoading = false;
      });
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

  String _resolveBankDisplay(
    Map<String, dynamic> log,
    List<BankAccountInfo> banks,
  ) {
    String? bankName = log['bank_name']?.toString().trim();
    String? accountNumber = log['account_number']?.toString().trim();
    String? accountHolder = log['account_holder']?.toString().trim();

    final rawBankAcc = log['bank_account'];
    if (rawBankAcc is Map) {
      bankName ??= (rawBankAcc['bank_name'] ?? rawBankAcc['bank'])
          ?.toString()
          .trim();
      accountNumber ??= (rawBankAcc['account_number'] ?? rawBankAcc['account'])
          ?.toString()
          .trim();
      accountHolder ??= (rawBankAcc['account_holder'] ?? rawBankAcc['holder'])
          ?.toString()
          .trim();
    } else if (rawBankAcc is String && rawBankAcc.trim().isNotEmpty) {
      final matched = _matchBankAccount(rawBankAcc, banks);
      if (matched != null) {
        bankName ??= matched.bankName;
        accountNumber ??= matched.accountNumber;
        accountHolder ??= matched.holder;
      } else {
        return rawBankAcc.trim();
      }
    }

    if ((bankName == null || bankName.isEmpty) &&
        (accountNumber == null || accountNumber.isEmpty)) {
      final hint = '${log['method'] ?? ''} ${log['notes'] ?? ''}';
      final matched = _matchBankAccount(hint, banks);
      if (matched != null) {
        bankName = matched.bankName;
        accountNumber = matched.accountNumber;
        accountHolder ??= matched.holder;
      }
    }

    final parts = <String>[
      if (bankName != null && bankName.isNotEmpty) bankName,
      if (accountNumber != null && accountNumber.isNotEmpty) accountNumber,
      if (accountHolder != null && accountHolder.isNotEmpty)
        'a.n. $accountHolder',
    ];
    if (parts.isNotEmpty) return parts.join(' • ');

    final method = (log['method'] ?? '').toString().trim();
    return method.isNotEmpty ? method : 'Transfer Bank';
  }

  bool _isPelunasanPaid(OrderModel o) {
    return o.pelunasanProofPath != null ||
        o.status == OrderStatus.pengirimanInstalasi ||
        o.status == OrderStatus.afterSalesService;
  }

  bool _isDpPaid(OrderModel o) {
    return o.dpProofPath != null || o.status != OrderStatus.dpDitolak;
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final orders = appState.orders;
    final company = appState.company;

    // Kelompokkan log pembayaran dari API berdasarkan nomor PO/order_code
    final Map<String, List<Map<String, dynamic>>> logsByPo = {};
    for (final log in _paymentLogs) {
      final key = (log['po_number'] ?? log['order_code'] ?? '')
          .toString()
          .trim();
      if (key.isEmpty) continue;
      logsByPo.putIfAbsent(key, () => []).add(log);
    }

    final knownOrderCodes = orders.map((o) => o.poNumber.trim()).toSet();
    final orphanLogs = _paymentLogs.where((log) {
      final key = (log['po_number'] ?? log['order_code'] ?? '')
          .toString()
          .trim();
      return key.isEmpty || !knownOrderCodes.contains(key);
    }).toList();

    double totalPaid = 0;
    double totalPending = 0;

    for (final o in orders) {
      if (_isDpPaid(o)) {
        totalPaid += o.dpAmount;
      } else {
        totalPending += o.dpAmount;
      }
      if (_isPelunasanPaid(o)) {
        totalPaid += o.pelunasanAmount;
      } else {
        totalPending += o.pelunasanAmount;
      }
    }

    final fmtPaid = _formatRupiah(totalPaid);
    final fmtPending = _formatRupiah(totalPending);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Log Semua Pembayaran & Transaksi')),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  color: AppColors.primary,
                  backgroundColor: Color(0xFFE4E4E7),
                ),
              ),

            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: const Color(0xFF991B1B),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _loadData,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),

            // Corporate Finance Summary Card
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'RINGKASAN PEMBAYARAN',
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          company.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Pembayaran Masuk',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fmtPaid,
                              style: GoogleFonts.outfit(
                                color: Colors.greenAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 36, color: Colors.white24),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sisa Menunggu Pelunasan',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fmtPending,
                              style: GoogleFonts.outfit(
                                color: Colors.amberAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Rekening Resmi Perusahaan
            if (company.bankAccounts.isNotEmpty) ...[
              Text(
                'Rekening Resmi Perusahaan',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              for (final account in company.bankAccounts) ...[
                BankAccountCard(account: account),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
            ],

            Text(
              'Daftar Transaksi Pesanan',
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            if (orders.isEmpty && orphanLogs.isEmpty && !_isLoading)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      size: 40,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada transaksi pembayaran',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Riwayat pembayaran DP 50% dan pelunasan pesanan Anda akan tampil di sini.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),

            ...orders.map((o) {
              final orderLogs = logsByPo[o.poNumber.trim()] ?? const [];
              return _buildOrderPaymentCard(context, o, orderLogs, company);
            }),

            if (orphanLogs.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Transaksi Pembayaran Lainnya',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              for (final log in orphanLogs)
                _buildStandaloneLogCard(log, company),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOrderPaymentCard(
    BuildContext context,
    OrderModel o,
    List<Map<String, dynamic>> orderLogs,
    CompanyInfo company,
  ) {
    final dp = _formatRupiah(o.dpAmount);
    final pelunasan = _formatRupiah(o.pelunasanAmount);
    final total = _formatRupiah(o.totalAmount);
    final dpPaid = _isDpPaid(o);
    final pelunasanPaid = _isPelunasanPaid(o);

    final hasPelunasanLog = orderLogs.any((log) {
      final text =
          '${log['type'] ?? ''} ${log['label'] ?? ''} ${log['notes'] ?? ''}'
              .toLowerCase();
      return text.contains('pelunasan');
    });

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            o.poNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          o.orderDate,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Action: Launch Invoice PDF
                InkWell(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => PdfPreviewModal(
                        title: 'Invoice Pembayaran',
                        subtitle: o.poNumber,
                        pdfType: 'INVOICE',
                        data: {
                          'orderId': o.id,
                          'poNumber': o.poNumber,
                          'orderDate': o.orderDate,
                          'company': o.companyName,
                          'customerName': o.contactPerson,
                          'deliveryAddress': o.deliveryAddress,
                          'productName': o.productName,
                          'quantity': o.quantity,
                          'total': total,
                          'dp': dp,
                          'pelunasan': pelunasan,
                          'dpPaid': dpPaid,
                          'pelunasanPaid': pelunasanPaid,
                        },
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 14,
                          color: AppColors.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Invoice PDF',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              o.productName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'No. Seri: ${o.serialNumber} • Total: $total',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
            const Divider(height: 20),

            if (orderLogs.isNotEmpty) ...[
              for (int i = 0; i < orderLogs.length; i++) ...[
                _buildLogItemFromApi(orderLogs[i], company.bankAccounts),
                if (i < orderLogs.length - 1 || !hasPelunasanLog)
                  const SizedBox(height: 12),
              ],
              if (!hasPelunasanLog)
                _buildLogItem(
                  title: 'Pelunasan Sisa 50%',
                  refCode: pelunasanPaid ? 'LUNAS' : 'MENUNGGU PELUNASAN',
                  amount: pelunasan,
                  status: pelunasanPaid
                      ? 'TERVERIFIKASI (LUNAS)'
                      : 'BELUM DIBAYAR',
                  isSuccess: pelunasanPaid,
                  bankInfo: null,
                  paidAt: null,
                ),
            ] else ...[
              _buildLogItem(
                title: 'Uang Muka (DP 50%)',
                refCode: 'DP-${o.poNumber}',
                amount: dp,
                status: dpPaid
                    ? (o.status == OrderStatus.verifikasiDp
                          ? 'MENUNGGU VERIFIKASI'
                          : 'TERVERIFIKASI')
                    : 'BUKTI DP DITOLAK',
                isSuccess: dpPaid && o.status != OrderStatus.verifikasiDp,
                bankInfo: null,
                paidAt: null,
              ),
              const SizedBox(height: 12),
              _buildLogItem(
                title: 'Pelunasan Sisa 50%',
                refCode: 'LUNAS-${o.poNumber}',
                amount: pelunasan,
                status: pelunasanPaid
                    ? (o.status == OrderStatus.verifikasiPelunasan
                          ? 'MENUNGGU VERIFIKASI'
                          : 'TERVERIFIKASI (LUNAS)')
                    : 'MENUNGGU PELUNASAN',
                isSuccess:
                    pelunasanPaid &&
                    o.status != OrderStatus.verifikasiPelunasan,
                bankInfo: null,
                paidAt: null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLogItemFromApi(
    Map<String, dynamic> log,
    List<BankAccountInfo> banks,
  ) {
    final notes = (log['notes'] ?? '').toString();
    final type = (log['type'] ?? '').toString().toLowerCase();
    final isPelunasan =
        type == 'pelunasan' || notes.toLowerCase().contains('pelunasan');
    final title =
        (log['label'] ??
                (isPelunasan ? 'Pelunasan Sisa 50%' : 'Uang Muka (DP 50%)'))
            .toString();
    final refCode = (log['payment_code'] ?? '-').toString();
    final amountNum = log['amount'] is num
        ? log['amount'] as num
        : (num.tryParse(log['amount']?.toString() ?? '0') ?? 0);
    final amountText = _formatRupiah(amountNum);
    final statusLabel = (log['status_label'] ?? log['status'] ?? 'Menunggu')
        .toString();
    final statusLower = statusLabel.toLowerCase();
    final isSuccess =
        log['is_success'] == true ||
        statusLower.contains('lunas') ||
        statusLower.contains('verif');
    final bankInfo = _resolveBankDisplay(log, banks);
    final paidAt = (log['paid_at'] ?? log['created_at'])?.toString();

    return _buildLogItem(
      title: title,
      refCode: refCode,
      amount: amountText,
      status: statusLabel.toUpperCase(),
      isSuccess: isSuccess,
      bankInfo: bankInfo,
      paidAt: paidAt,
    );
  }

  Widget _buildStandaloneLogCard(
    Map<String, dynamic> log,
    CompanyInfo company,
  ) {
    final poNumber = (log['po_number'] ?? log['order_code'] ?? '-').toString();
    final productName = (log['product_name'] ?? 'Pesanan Mesin Industri')
        .toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$poNumber • $productName',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _buildLogItemFromApi(log, company.bankAccounts),
        ],
      ),
    );
  }

  Widget _buildLogItem({
    required String title,
    required String refCode,
    required String amount,
    required String status,
    required bool isSuccess,
    String? bankInfo,
    String? paidAt,
  }) {
    final accentColor = isSuccess ? AppColors.success : AppColors.warning;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.schedule_rounded,
            color: accentColor,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      refCode,
                      style: GoogleFonts.robotoMono(
                        fontSize: 9.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    status,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              if (bankInfo != null && bankInfo.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Rekening Tujuan: $bankInfo',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (paidAt != null && paidAt.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Tanggal: $paidAt',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: accentColor,
          ),
        ),
      ],
    );
  }
}
