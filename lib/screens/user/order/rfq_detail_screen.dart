import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/models/custom_order_model.dart';
import '../../../core/models/order_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_picker_helper.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../providers/app_state.dart';
import '../../../widgets/bank_account_card.dart';
import '../../../widgets/status_badge.dart';
import '../../../widgets/upload_field_card.dart';
import 'order_detail_screen.dart';

class RfqDetailScreen extends StatefulWidget {
  final CustomOrderModel rfq;

  const RfqDetailScreen({super.key, required this.rfq});

  @override
  State<RfqDetailScreen> createState() => _RfqDetailScreenState();
}

class _RfqDetailScreenState extends State<RfqDetailScreen> {
  bool _isAccepting = false;
  bool _isRejecting = false;
  bool _isPickingDp = false;
  UploadResult? _dpProofFile;
  String _selectedBank = '';

  @override
  void initState() {
    super.initState();
    final banks = context.read<AppState>().company.bankAccounts;
    if (banks.isNotEmpty) {
      _selectedBank = banks.first.label;
    }
  }

  Future<void> _pickDpProof() async {
    if (_isPickingDp || _isAccepting || _isRejecting) return;
    setState(() => _isPickingDp = true);
    try {
      final picked = await FilePickerHelper.showUploadSourceSheet(
        context: context,
        title: 'Unggah Bukti Transfer DP 50%',
        subtitle: 'Unggah tangkapan layar m-Banking atau bukti transfer (JPG, PNG, PDF)',
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        maxSizeBytes: 5 * 1024 * 1024,
      );
      if (!mounted) return;
      if (picked != null) {
        setState(() => _dpProofFile = picked);
      }
    } finally {
      if (mounted) setState(() => _isPickingDp = false);
    }
  }

  Future<String?> _encodeDpProof(UploadResult file) async {
    try {
      List<int>? bytes = file.fileBytes;
      if ((bytes == null || bytes.isEmpty) &&
          file.filePath != null &&
          file.filePath!.isNotEmpty) {
        bytes = await File(file.filePath!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) return null;
      final lower = file.fileName.toLowerCase();
      String mime = 'image/jpeg';
      if (lower.endsWith('.pdf')) {
        mime = 'application/pdf';
      } else if (lower.endsWith('.png')) {
        mime = 'image/png';
      }
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

  String _resolveRfqImage(AppState appState, CustomOrderModel rfq) {
    if (rfq.imageUrl != null && rfq.imageUrl!.trim().isNotEmpty) {
      return rfq.imageUrl!.trim();
    }
    if (rfq.machineId != null && rfq.machineId!.trim().isNotEmpty) {
      final byId = appState.products.where((p) => p.id == rfq.machineId!.trim());
      if (byId.isNotEmpty && byId.first.imageUrl.isNotEmpty) {
        return byId.first.imageUrl;
      }
    }
    final typeLower = rfq.machineType.toLowerCase().trim();
    if (typeLower.isNotEmpty) {
      final byName = appState.products.where(
        (p) =>
            p.name.toLowerCase().trim() == typeLower ||
            p.name.toLowerCase().contains(typeLower) ||
            typeLower.contains(p.name.toLowerCase()),
      );
      if (byName.isNotEmpty && byName.first.imageUrl.isNotEmpty) {
        return byName.first.imageUrl;
      }
    }
    if (typeLower.contains('espresso')) {
      return 'https://images.unsplash.com/photo-1517256064527-09c73fc73e38?w=800&auto=format&fit=crop&q=80';
    } else if (typeLower.contains('roast')) {
      return 'https://images.unsplash.com/photo-1518832553480-cd0e625ed3e6?w=800&auto=format&fit=crop&q=80';
    } else if (typeLower.contains('grind')) {
      return 'https://images.unsplash.com/photo-1589396575653-c09c794ff6a6?w=800&auto=format&fit=crop&q=80';
    }
    return 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?w=800&auto=format&fit=crop&q=80';
  }

  Future<void> _handleAcceptQuotation(
    AppState appState,
    CustomOrderModel rfq,
  ) async {
    if (_isAccepting || _isRejecting) return;
    if (_dpProofFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          content: Text(
            "Harap unggah bukti transfer DP 50% terlebih dahulu sebelum menyetujui penawaran.",
            style: GoogleFonts.inter(
              fontSize: 12,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _isAccepting = true);
    try {
      final dpDataUri = await _encodeDpProof(_dpProofFile!);
      final banks = appState.company.bankAccounts;
      final effectiveBank = _selectedBank.isNotEmpty
          ? _selectedBank
          : (banks.isNotEmpty ? banks.first.label : 'BCA Corporate (088-2930-112)');

      final createdOrder = await appState.acceptCustomOrder(
        rfq.id,
        bankMethod: effectiveBank,
        dpProof: dpDataUri,
      );
      if (!mounted) return;
      if (createdOrder != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: Text(
              "Penawaran disetujui! Pesanan ${createdOrder.poNumber} siap untuk pembayaran DP 50%.",
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(order: createdOrder),
          ),
        );
      } else if (appState.lastCustomOrderError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: Text(
              appState.lastCustomOrderError!,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: Text(
              "Penawaran disetujui! Silakan cek tab Pesanan Mesin untuk membayar DP 50%.",
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAccepting = false);
    }
  }

  Future<void> _showRejectDialog(
    AppState appState,
    CustomOrderModel rfq,
  ) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Tolak Penawaran Harga?",
          style: GoogleFonts.outfit(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Apakah Anda yakin ingin menolak penawaran harga untuk ${rfq.rfqNumber}? Anda dapat menyertakan alasan penolakan (opsional).",
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText:
                    "Contoh: Harga belum sesuai rencana anggaran saat ini...",
                hintStyle: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
                filled: true,
                fillColor: const Color(0xFFF4F4F5),
                contentPadding: const EdgeInsets.all(10),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              "Batal",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              "Ya, Tolak",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      reasonController.dispose();
      return;
    }

    final reason = reasonController.text.trim();
    reasonController.dispose();

    setState(() => _isRejecting = true);
    try {
      final ok = await appState.rejectCustomOrder(rfq.id, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ok
              ? const Color(0xFF0F172A)
              : const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          content: Text(
            ok
                ? "Penawaran harga telah ditolak."
                : (appState.lastCustomOrderError ?? "Gagal menolak penawaran."),
            style: GoogleFonts.inter(
              fontSize: 12,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isRejecting = false);
    }
  }

  Future<void> _openLinkedOrder(AppState appState, CustomOrderModel rfq) async {
    OrderModel? findMatch() {
      for (final o in appState.orders) {
        if ((rfq.orderId != null &&
                rfq.orderId!.isNotEmpty &&
                o.id == rfq.orderId) ||
            (rfq.orderCode != null &&
                rfq.orderCode!.isNotEmpty &&
                o.poNumber == rfq.orderCode)) {
          return o;
        }
      }
      return null;
    }

    var matched = findMatch();
    if (matched == null) {
      await appState.loadOrdersFromBackend();
      if (!mounted) return;
      matched = findMatch();
    }

    if (matched != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => OrderDetailScreen(order: matched!)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          content: Text(
            "Pesanan belum ditemukan di daftar lokal. Silakan buka tab Pesanan Mesin dan tarik untuk memuat ulang.",
            style: GoogleFonts.inter(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);

    final rfq = appState.customOrders.firstWhere(
      (item) =>
          item.id == widget.rfq.id || item.rfqNumber == widget.rfq.rfqNumber,
      orElse: () => widget.rfq,
    );

    const cardBg = Colors.white;
    const borderColor = Color(0xFFE2E8F0);
    const textColor = Color(0xFF0F172A);
    const subtextColor = Color(0xFF64748B);
    final imageUrl = _resolveRfqImage(appState, rfq);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Detail Custom Order",
          style: GoogleFonts.outfit(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF16A34A),
              size: 20,
            ),
            tooltip: "Chat WhatsApp Admin Pabrik",
            onPressed: () {
              WhatsappLauncher.open(
                context,
                context.read<AppState>().company.contactNumber,
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await appState.loadCustomOrdersFromBackend();
          await appState.loadOrdersFromBackend();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ================= 1. KARTU HEADER & IDENTITAS MESIN =================
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: 185,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: double.infinity,
                        height: 150,
                        color: const Color(0xFFF1F5F9),
                        child: const Center(
                          child: Icon(
                            Icons.precision_manufacturing_rounded,
                            size: 42,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDE9FE),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFFDDD6FE),
                                  ),
                                ),
                                child: Text(
                                  "CUSTOM ORDER",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: const Color(0xFF6D28D9),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: borderColor,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  rfq.rfqNumber,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              CustomOrderStatusBadge(status: rfq.status),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            rfq.machineType,
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  "${rfq.quantity} Unit",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "Diajukan: ${rfq.requestDate}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: subtextColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ================= 2. STATUS & PENAWARAN HARGA ADMIN =================
              _buildStatusActionSection(
                context,
                appState,
                rfq,
                textColor,
                subtextColor,
                borderColor,
              ),

              const SizedBox(height: 20),

              // ================= 3. SPESIFIKASI & KEBUTUHAN CUSTOM =================
              _buildSectionHeader("Spesifikasi & Kebutuhan Custom", textColor),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow(
                      icon: Icons.inventory_2_outlined,
                      label: "Jumlah Unit",
                      value: "${rfq.quantity} Unit",
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.speed_rounded,
                      label: "Kapasitas yang Diinginkan",
                      value: rfq.targetCapacity,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    if (rfq.desiredDimension.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.straighten_rounded,
                        label: "Ukuran / Dimensi Mesin",
                        value: rfq.desiredDimension,
                        textColor: textColor,
                        subtextColor: subtextColor,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.bolt_rounded,
                      label: "Sumber Daya",
                      value: rfq.electricalSpecs,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    if (rfq.deliveryAddress.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.location_on_outlined,
                        label: "Alamat Pengiriman / Workshop",
                        value: rfq.deliveryAddress,
                        textColor: textColor,
                        subtextColor: subtextColor,
                      ),
                    ],

                    // Catatan Tambahan Customer
                    if (rfq.customFeatures.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFFDE68A),
                            width: 0.8,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.tune_rounded,
                                  size: 15,
                                  color: Color(0xFFD97706),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    "Catatan Tambahan Customer:",
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              rfq.customFeatures,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                height: 1.4,
                                color: const Color(0xFF78350F),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Lampiran Sketsa / Referensi
                    if (rfq.attachmentUrl != null ||
                        (rfq.attachmentFileName != null &&
                            rfq.attachmentFileName!.isNotEmpty)) ...[
                      const SizedBox(height: 14),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 12),
                      Text(
                        "Lampiran Sketsa / Referensi",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: subtextColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (rfq.attachmentUrl != null &&
                          !rfq.attachmentUrl!.toLowerCase().endsWith('.pdf'))
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            rfq.attachmentUrl!,
                            width: double.infinity,
                            height: 160,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _buildAttachmentChip(
                              rfq.attachmentFileName ?? 'Lampiran Sketsa',
                              subtextColor,
                            ),
                          ),
                        )
                      else
                        _buildAttachmentChip(
                          rfq.attachmentFileName ?? 'Dokumen Lampiran',
                          subtextColor,
                        ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ================= 4. INFORMASI PEMESAN =================
              _buildSectionHeader("Informasi Pemesan", textColor),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      icon: Icons.business_rounded,
                      label: "Perusahaan Pemesan",
                      value: rfq.companyName.isNotEmpty ? rfq.companyName : '-',
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.person_outline_rounded,
                      label: "Kontak PIC & WhatsApp",
                      value:
                          "${rfq.contactPerson.isNotEmpty ? rfq.contactPerson : '-'} (${rfq.phone.isNotEmpty ? rfq.phone : '-'})",
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    if (rfq.email.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.mail_outline_rounded,
                        label: "Email",
                        value: rfq.email,
                        textColor: textColor,
                        subtextColor: subtextColor,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ================= 5. BUTTON KONSULTASI WHATSAPP =================
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    WhatsappLauncher.open(
                      context,
                      context.read<AppState>().company.contactNumber,
                    );
                  },
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                    color: Color(0xFF16A34A),
                  ),
                  label: Text(
                    "KONSULTASI TIM ADMIN & TEKNIK PABRIK",
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 0.4,
                      color: textColor,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusActionSection(
    BuildContext context,
    AppState appState,
    CustomOrderModel rfq,
    Color textColor,
    Color subtextColor,
    Color borderColor,
  ) {
    // 1. PENDING / DALAM REVIEW
    if (rfq.status == CustomOrderStatus.diajukan ||
        rfq.status == CustomOrderStatus.dalamReview) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.hourglass_top_rounded,
              color: Color(0xFFD97706),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Menunggu Penawaran Harga Admin",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "Menunggu Tim Admin menghitung & menetapkan harga penawaran.",
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF78350F),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 2. QUOTED (PENAWARAN HARGA RESMI DARI ADMIN)
    if (rfq.status == CustomOrderStatus.quotationTerkirim) {
      final quotedAmt = rfq.quotedPriceAmount ?? 0;
      final dpPreview = quotedAmt > 0
          ? CustomOrderModel.formatRupiah(quotedAmt * 0.5)
          : null;

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF6D28D9), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6D28D9).withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE9FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: Color(0xFF6D28D9),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Penawaran Harga Resmi dari Admin",
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Total Harga Penawaran",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: subtextColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rfq.quotationPrice ?? '-',
                        style: GoogleFonts.outfit(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  if (dpPreview != null) ...[
                    const SizedBox(height: 8),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Uang Muka (DP 50%)",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: subtextColor,
                          ),
                        ),
                        Text(
                          dpPreview,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF6D28D9),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (rfq.quotationNotes != null &&
                rfq.quotationNotes!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.engineering_outlined,
                          size: 15,
                          color: Color(0xFF6D28D9),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "Catatan Teknis / Rincian Penawaran",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      rfq.quotationNotes!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF334155),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            BankAccountSelector(
              heading: 'Pilih Rekening Tujuan Transfer DP 50%',
              description: 'Transfer sesuai nominal DP 50%, lalu unggah bukti transfer di bawah.',
              selectedLabel: _selectedBank.isNotEmpty
                  ? _selectedBank
                  : (appState.company.bankAccounts.isNotEmpty
                      ? appState.company.bankAccounts.first.label
                      : null),
              onChanged: (_isAccepting || _isRejecting)
                  ? null
                  : (account) => setState(() => _selectedBank = account.label),
            ),
            const SizedBox(height: 6),
            Text(
              "Bukti Transfer DP 50% *",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            UploadFieldCard(
              title: 'Unggah Bukti Transfer DP 50%',
              formatHint: 'JPG, PNG, atau PDF • Maks. 5 MB',
              file: _dpProofFile,
              isLoading: _isPickingDp || _isAccepting,
              loadingLabel: _isAccepting
                  ? 'Mengunggah bukti DP & menerbitkan PO...'
                  : 'Memverifikasi berkas...',
              onPick: (_isPickingDp || _isAccepting || _isRejecting)
                  ? null
                  : _pickDpProof,
              onRemove: (_isPickingDp || _isAccepting || _isRejecting)
                  ? null
                  : () => setState(() => _dpProofFile = null),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: (_isAccepting || _isRejecting)
                    ? null
                    : () => _handleAcceptQuotation(appState, rfq),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09090B),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF71717A),
                  disabledForegroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isAccepting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  _isAccepting
                      ? "Mengirim Bukti DP & Pesanan..."
                      : "Setuju & Kirim Bukti DP 50%",
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: (_isAccepting || _isRejecting)
                    ? null
                    : () => _showRejectDialog(appState, rfq),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isRejecting
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFFDC2626),
                          ),
                        ),
                      )
                    : const Icon(Icons.close_rounded, size: 18),
                label: Text(
                  _isRejecting ? "Memproses..." : "Tolak Penawaran",
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 3. ACCEPTED (DISETUJUI -> MENJADI PO) — desain konsisten dengan kartu pesanan biasa
    if (rfq.status == CustomOrderStatus.disetujui) {
      OrderModel? linkedOrder;
      for (final o in appState.orders) {
        if ((rfq.orderId != null &&
                rfq.orderId!.isNotEmpty &&
                o.id == rfq.orderId) ||
            (rfq.orderCode != null &&
                rfq.orderCode!.isNotEmpty &&
                o.poNumber == rfq.orderCode)) {
          linkedOrder = o;
          break;
        }
      }

      final needsInitialDp = linkedOrder != null &&
          linkedOrder.status == OrderStatus.verifikasiDp &&
          (linkedOrder.dpProofPath == null ||
              linkedOrder.dpProofPath!.trim().isEmpty);

      final buttonLabel =
          needsInitialDp ? "Lihat Pesanan & Bayar DP" : "Lihat Pesanan";

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: Color(0xFF16A34A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Penawaran Disetujui — Menjadi Pesanan PO",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      if (linkedOrder != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          "Status Pesanan: ${linkedOrder.statusTitle}",
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (rfq.quotationPrice != null ||
                (rfq.orderCode != null && rfq.orderCode!.isNotEmpty)) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (rfq.orderCode != null && rfq.orderCode!.isNotEmpty)
                      Flexible(
                        child: Text(
                          "No. PO: ${rfq.orderCode}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                    if (rfq.quotationPrice != null)
                      Text(
                        rfq.quotationPrice!,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => _openLinkedOrder(appState, rfq),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  needsInitialDp
                      ? Icons.payment_rounded
                      : Icons.receipt_long_rounded,
                  size: 18,
                ),
                label: Text(
                  buttonLabel,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 4. REJECTED (DITOLAK)
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Penawaran Ditolak",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF991B1B),
                  ),
                ),
                if (rfq.quotationNotes != null &&
                    rfq.quotationNotes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    rfq.quotationNotes!,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF7F1D1D),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentChip(String label, Color subtextColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(Icons.attach_file_rounded, size: 15, color: subtextColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                color: subtextColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.outfit(
          fontSize: 14.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: const Color(0xFF64748B)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: subtextColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
