import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:timeline_tile/timeline_tile.dart';

import '../../../core/utils/file_picker_helper.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../providers/app_state.dart';
import '../../../core/models/order_model.dart';
import '../../../core/models/product_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../widgets/bank_account_card.dart';
import '../../../widgets/pdf_preview_dialog.dart';
import '../../../widgets/upload_field_card.dart';
import '../service/booking_service_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  String? _pelunasanProofName;
  UploadResult? _pelunasanUploadResult;
  String? _dpProofName;
  UploadResult? _dpUploadResult;

  String _formatCurrency(double amount) {
    return "Rp${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}";
  }

  ProductModel? _findMatchingProduct(AppState appState, String productName) {
    final matches = appState.products.where(
      (p) =>
          p.name.toLowerCase().contains(productName.toLowerCase()) ||
          productName.toLowerCase().contains(p.name.toLowerCase()),
    );
    if (matches.isNotEmpty) return matches.first;
    return null;
  }

  String _resolveImageUrl(ProductModel? matchedProduct, OrderModel order) {
    if (order.imageUrl != null && order.imageUrl!.isNotEmpty) {
      return order.imageUrl!;
    }
    if (matchedProduct != null && matchedProduct.imageUrl.isNotEmpty) {
      return matchedProduct.imageUrl;
    }
    return 'https://images.unsplash.com/photo-1517256064527-09c73fc73e38?w=800&auto=format&fit=crop&q=80';
  }

  String _resolveDescription(ProductModel? matchedProduct, OrderModel order) {
    if (order.description != null && order.description!.isNotEmpty) {
      final desc = order.description!.trim();
      return desc.length > 150 ? "${desc.substring(0, 145)}..." : desc;
    }
    if (matchedProduct != null && matchedProduct.description.isNotEmpty) {
      final desc = matchedProduct.description.trim();
      return desc.length > 150 ? "${desc.substring(0, 145)}..." : desc;
    }
    return "Unit mesin manufaktur presisi berstandar industri dengan material food-grade stainless steel 304 dan garansi resmi pabrik.";
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    // Ambil order secara reaktif dari AppState agar update status langsung tampil realtime di layar
    final o = appState.orders.firstWhere(
      (item) =>
          item.id == widget.order.id || item.poNumber == widget.order.poNumber,
      orElse: () => widget.order,
    );

    final totalFormatted = _formatCurrency(o.totalAmount);
    final dpFormatted = _formatCurrency(o.dpAmount);
    final sisaFormatted = _formatCurrency(o.pelunasanAmount);

    final matchedProduct = _findMatchingProduct(appState, o.productName);
    final imageUrl = _resolveImageUrl(matchedProduct, o);
    final description = _resolveDescription(matchedProduct, o);

    final grayIconColor = const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          "Detail Pesanan ${o.poNumber}",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded),
            tooltip: "Hubungi WhatsApp Pabrik",
            onPressed: () {
              WhatsappLauncher.open(
                context,
                context.read<AppState>().company.contactNumber,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ================= 1. BAGIAN PALING ATAS: GAMBAR & DESKRIPSI PRODUK =================
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Foto Produk Bersih (Tanpa Teks Menempel di Gambar)
                  Image.network(
                    imageUrl,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: double.infinity,
                      height: 180,
                      color: const Color(0xFFF1F5F9),
                      child: Center(
                        child: Icon(
                          Icons.precision_manufacturing_rounded,
                          size: 48,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),

                  // Detail & Deskripsi Mesin
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Teks Kategori & Jumlah Unit Dipindahkan ke SINI (Di Atas Nama Produk)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                    width: 0.6,
                                  ),
                                ),
                                child: Text(
                                  o.category.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF475569),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                "${o.quantity} Unit Dipesan",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Nama Produk Mesin (Misal: Artisan Espresso Craft Pro 2G)
                        Text(
                          o.productName,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Deskripsi Mesin (Proporsional: tidak terlalu panjang/pendek)
                        Text(
                          description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ================= 2. DIBAWAHNYA: CARD DETAIL PESANAN & PENGIRIMAN =================
            _buildSectionTitle("Detail Pesanan & Pengiriman"),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 2A. Header PO
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.description_rounded,
                                size: 18,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    o.poNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  if (o.isCustom)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEDE9FE),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFFDDD6FE),
                                        ),
                                      ),
                                      child: Text(
                                        o.customOrderCode != null &&
                                                o.customOrderCode!.isNotEmpty
                                            ? "CUSTOM ORDER • ${o.customOrderCode}"
                                            : "CUSTOM ORDER",
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                          color: const Color(0xFF6D28D9),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: _buildInfoColumn(
                                "Tanggal PO Terbit",
                                o.orderDate,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildInfoColumn(
                                "Nomor Seri Mesin",
                                o.serialNumber,
                                crossAlignEnd: true,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: AppColors.border),

                  // 2B. Detail Pemesan & Alamat Pengiriman Menjadi SATU Bagian (Icon Abu-Abu, Tanpa Email)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person_pin_circle_rounded,
                                color: grayIconColor,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Informasi Pemesan & Alamat Pengiriman",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade800,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Perusahaan Pemesan
                        _buildDetailRow(
                          icon: Icons.business_rounded,
                          label: "Perusahaan Pemesan",
                          value: o.companyName,
                          isBold: true,
                          iconColor: grayIconColor,
                        ),
                        const SizedBox(height: 10),

                        // Nama Kontak / PIC Pemesan
                        _buildDetailRow(
                          icon: Icons.person_outline_rounded,
                          label: "Nama Kontak Pemesan (PIC)",
                          value: o.contactPerson,
                          iconColor: grayIconColor,
                        ),
                        const SizedBox(height: 10),

                        // Nomor Telepon / WhatsApp Pemesan
                        _buildDetailRow(
                          icon: Icons.phone_outlined,
                          label: "Nomor Telepon / WhatsApp",
                          value: o.buyerPhone,
                          iconColor: grayIconColor,
                        ),
                        const SizedBox(height: 10),

                        // Alamat Tujuan Pengiriman (Icon abu-abu)
                        _buildDetailRow(
                          icon: Icons.location_on_outlined,
                          label: "Alamat Tujuan Pengiriman",
                          value: o.deliveryAddress,
                          iconColor: grayIconColor,
                        ),
                      ],
                    ),
                  ),

                  // Catatan Kustomisasi (jika ada)
                  if (o.customNotes.isNotEmpty) ...[
                    Divider(height: 1, color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.edit_note_rounded,
                              color: Color(0xFFD97706),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Catatan Kustomisasi Produksi:",
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    o.customNotes,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      height: 1.35,
                                      color: const Color(0xFF78350F),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ================= 3. CARD TIMELINE PELACAKAN PRODUKSI (7 TAHAP) =================
            _buildSectionTitle("Timeline Pelacakan Produksi (7 Tahap)"),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildTimelineTile(
                    title: "1. Verifikasi DP 50%",
                    subtitle:
                        "DP $dpFormatted telah terverifikasi oleh Finance.",
                    isFirst: true,
                    isDone: o.currentStageIndex >= 0,
                    isActive: o.currentStageIndex == 0,
                  ),
                  _buildTimelineTile(
                    title: "2. Persiapan Bahan Baku & Sourcing",
                    subtitle: "Pemotongan frame stainless 304, penyiapan drum & komponen kelistrikan.",
                    isDone: o.currentStageIndex >= 1,
                    isActive: o.currentStageIndex == 1,
                  ),
                  _buildTimelineTile(
                    title: "3. Proses Produksi / Assembly",
                    subtitle: "Pengelasan boiler, perakitan wiring PID & pompa rotari presisi.",
                    isDone: o.currentStageIndex >= 2,
                    isActive: o.currentStageIndex == 2,
                  ),
                  _buildTimelineTile(
                    title: "4. Quality Control (QC) & Pressure Test",
                    subtitle: "Pengujian tekanan hidrostatik 100 Bar & kestabilan suhu extraction.",
                    isDone: o.currentStageIndex >= 3,
                    isActive: o.currentStageIndex == 3,
                  ),
                  _buildTimelineTile(
                    title: "5. Menunggu Pelunasan Sisa 50%",
                    subtitle:
                        "Tagihan pelunasan $sisaFormatted terbit sebelum pengiriman kargo.",
                    isDone: o.currentStageIndex >= 4,
                    isActive: o.currentStageIndex == 4,
                  ),
                  _buildTimelineTile(
                    title: "6. Pengiriman & Instalasi Teknisi",
                    subtitle: "Pengiriman kargo industri, pengantaran on-site & instalasi teknisi pabrik.",
                    isDone: o.currentStageIndex >= 5,
                    isActive: o.currentStageIndex == 5,
                  ),
                  _buildTimelineTile(
                    title: "7. After-Sales Service & Garansi Aktif",
                    subtitle: "Unit mesin aktif beroperasi, garansi 2 tahun & servis berkala.",
                    isLast: true,
                    isDone: o.currentStageIndex >= 6,
                    isActive: o.currentStageIndex == 6,
                  ),

                  // 1. Banner Pembayaran / Verifikasi DP 50%
                  if (o.status == OrderStatus.verifikasiDp &&
                      (o.dpProofPath == null ||
                          o.dpProofPath!.trim().isEmpty)) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6D28D9).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF6D28D9),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.payments_outlined,
                                color: Color(0xFF6D28D9),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  "STATUS: MENUNGGU PEMBAYARAN DP (50%)",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                    color: const Color(0xFF6D28D9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Silakan transfer DP 50% ($dpFormatted) ke rekening resmi perusahaan lalu unggah bukti transfer agar proses produksi dapat segera dimulai.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF4C1D95),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _showReuploadDpModal(context, appState, o),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF09090B),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(
                                Icons.upload_file_rounded,
                                size: 18,
                              ),
                              label: Text(
                                "BAYAR & UNGGAH BUKTI DP 50%",
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (o.status == OrderStatus.verifikasiDp) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD97706),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            color: Color(0xFFD97706),
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "STATUS: MENUNGGU VERIFIKASI DP (50%)",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                    color: const Color(0xFFD97706),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  "Bukti transfer DP 50% ($dpFormatted) sedang diverifikasi oleh Tim Finance & Admin Pabrik. Mohon menunggu konfirmasi.",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10.5,
                                    color: const Color(0xFF92400E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 2. Banner & Tombol Upload Ulang DP jika Ditolak Admin
                  if (o.status == OrderStatus.dpDitolak) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red, width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.cancel_rounded,
                                color: Colors.red,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "BUKTI TRANSFER DP DITOLAK ADMIN",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            o.rejectionReason != null &&
                                    o.rejectionReason!.isNotEmpty
                                ? "Catatan Admin: ${o.rejectionReason}"
                                : "Bukti transfer tidak terbaca atau nominal tidak sesuai (Wajib 50%: $dpFormatted). Silakan unggah bukti transfer yang valid.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF991B1B),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _showReuploadDpModal(context, appState, o),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.upload_file, size: 18),
                              label: const Text(
                                "UNGGAH ULANG BUKTI DP (50%)",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 3. Tombol Pelunasan jika tahap 5
                  if (o.status == OrderStatus.menungguPelunasan) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD97706),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: Color(0xFFD97706),
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "STATUS: MENUNGGU PELUNASAN SISA 50%",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: const Color(0xFFD97706),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Mesin telah lulus Quality Control (QC) & siap dikirim. Silakan unggah bukti transfer pelunasan sisa 50% ($sisaFormatted).",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _showPelunasanModal(context, appState, o),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.upload_file, size: 18),
                              label: const Text(
                                "FORMULIR UPLOAD PELUNASAN (50%)",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 4. Banner Menunggu Verifikasi Pelunasan (Menunggu ACC Admin Website)
                  if (o.status == OrderStatus.verifikasiPelunasan) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF0284C7),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.hourglass_top_rounded,
                                color: Color(0xFF0284C7),
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "STATUS: MENUNGGU VERIFIKASI PELUNASAN",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: const Color(0xFF0284C7),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Bukti transfer pelunasan 50% ($sisaFormatted) telah diterima dan sedang divalidasi oleh Tim Finance Pabrik. Status pengiriman akan aktif setelah disetujui admin.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF0369A1),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _showPelunasanModal(context, appState, o),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0284C7),
                                side: const BorderSide(
                                  color: Color(0xFF0284C7),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.edit_document, size: 16),
                              label: const Text(
                                "UNGGAH ULANG BUKTI PELUNASAN",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 5. Banner Bukti Pelunasan Ditolak Admin
                  if (o.status == OrderStatus.pelunasanDitolak) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red, width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.cancel_rounded,
                                color: Colors.red,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "BUKTI TRANSFER PELUNASAN DITOLAK ADMIN",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            o.rejectionReason != null &&
                                    o.rejectionReason!.isNotEmpty
                                ? "Catatan Admin: ${o.rejectionReason}"
                                : "Bukti transfer pelunasan tidak valid atau nominal tidak sesuai ($sisaFormatted). Silakan unggah bukti yang benar.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF991B1B),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  _showPelunasanModal(context, appState, o),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.upload_file, size: 18),
                              label: const Text(
                                "UNGGAH ULANG BUKTI PELUNASAN (50%)",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Tombol Konfirmasi Pengiriman jika tahap 6
                  if (o.status == OrderStatus.pengirimanInstalasi) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              title: const Text(
                                "Konfirmasi Unit Terpasang",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              content: const Text(
                                "Apakah unit mesin telah tiba di lokasi dan selesai diinstalasi oleh tim teknisi pabrik?",
                                style: TextStyle(fontSize: 13),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text(
                                    "Batal",
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue.shade700,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text("Ya, Konfirmasi"),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Memproses konfirmasi unit terpasang...",
                                ),
                                duration: Duration(seconds: 1),
                              ),
                            );

                            await appState.completeDeliveryAndOpenAfterSales(
                              o.id,
                            );

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    "Instalasi Selesai! Layanan After-Sales Service & Garansi Aktif.",
                                  ),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const Text(
                          "KONFIRMASI UNIT TERPASANG",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],

                  // Tombol Servis & Garansi jika tahap 7
                  if (o.status == OrderStatus.afterSalesService) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => BookingServiceScreen(
                                    initialTab: 0,
                                    initialSerialNumber: o.serialNumber,
                                    initialMachineModel: o.productName,
                                    initialAddress: o.deliveryAddress,
                                    initialOrderId: o.id,
                                    initialPurchaseDate: o.orderDate,
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF047857),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.handyman, size: 16),
                            label: const Text(
                              "Booking Servis",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              _handleWarrantyClaimClick(context, o);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF047857),
                              side: const BorderSide(
                                color: Color(0xFF047857),
                                width: 1.5,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.shield, size: 16),
                            label: const Text(
                              "Klaim Garansi",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ================= 4. CARD TERAKHIR: RINCIAN PEMBAYARAN & INVOICE =================
            _buildSectionTitle("Rincian Pembayaran & Invoice"),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "Total Nilai PO (${o.quantity} Unit)",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        totalFormatted,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 13,
                              color: const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                "DP 50% (Lunas Terverifikasi):",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dpFormatted,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              o.pelunasanProofPath != null
                                  ? Icons.check_circle_rounded
                                  : Icons.hourglass_top_rounded,
                              size: 13,
                              color: const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                "Pelunasan Sisa 50%:",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        sisaFormatted,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 18, color: AppColors.border),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "TOTAL TAGIHAN PO",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        totalFormatted,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => PdfPreviewModal(
                            title: "Invoice Pembayaran (PDF)",
                            subtitle: o.poNumber,
                            pdfType: "INVOICE",
                            data: {
                              'poNumber': o.poNumber,
                              'company': o.companyName,
                              'productName': o.productName,
                              'total': totalFormatted,
                              'dp': dpFormatted,
                              'pelunasan': sisaFormatted,
                            },
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        side: BorderSide(color: const Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                      label: const Text(
                        "Unduh Invoice Pembayaran (PDF)",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Logika verifikasi status garansi otomatis saat customer mengklik tombol Klaim Garansi
  void _handleWarrantyClaimClick(BuildContext context, OrderModel o) {
    if (o.isWarrantyActive) {
      // 1. Status: MASIH DALAM MASA GARANSI RESMI AKTIF
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Color(0xFF047857),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF047857)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              "STATUS: MASIH DALAM GARANSI RESMI",
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            o.productName,
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Nomor Seri Mesin:",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              o.serialNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Masa Garansi Pabrik:",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              "${o.warrantyPeriodMonths} Bulan Resmi",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (o.warrantyExpiryDate != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Berlaku Hingga:",
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                o.warrantyExpiryDate!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => BookingServiceScreen(
                            initialTab: 1, // Tab Klaim Garansi
                            initialSerialNumber: o.serialNumber,
                            initialMachineModel: o.productName,
                            initialAddress: o.deliveryAddress,
                            initialOrderId: o.id,
                            initialPurchaseDate: o.orderDate,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF047857),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: const Text(
                      "Lanjut Klaim Garansi",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    } else {
      // 2. Status: SUDAH TIDAK DALAM MASA GARANSI -> Tampilkan dialog peringatan & opsi beralih ke Booking Servis
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD97706),
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Masa Garansi Berakhir",
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            "Pesanan unit ${o.productName} (No. Seri: ${o.serialNumber}) sudah tidak dalam masa garansi resmi pabrik.\n\nApakah Anda ingin melanjutkan ke Booking Servis berbayar untuk perawatan mesin ini?",
            style: TextStyle(
              fontSize: 13,
              color: const Color(0xFF475569),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                "Batal",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BookingServiceScreen(
                      initialTab: 0, // Beralih ke Booking Servis
                      initialSerialNumber: o.serialNumber,
                      initialMachineModel: o.productName,
                      initialAddress: o.deliveryAddress,
                      initialOrderId: o.id,
                      initialPurchaseDate: o.orderDate,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF047857),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                "Lanjut ke Booking Servis",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4),
      child: Text(
        title,
        style: GoogleFonts.outfit(
          fontSize: 14.5,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildInfoColumn(
    String label,
    String value, {
    bool crossAlignEnd = false,
  }) {
    return Column(
      crossAxisAlignment: crossAlignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,

    bool isBold = false,
    Color? iconColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: iconColor ?? (const Color(0xFF64748B))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                value,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineTile({
    required String title,
    required String subtitle,
    bool isFirst = false,
    bool isLast = false,
    bool isDone = false,
    bool isActive = false,
  }) {
    return TimelineTile(
      isFirst: isFirst,
      isLast: isLast,
      beforeLineStyle: LineStyle(
        color: isDone ? const Color(0xFF10B981) : (Colors.grey.shade300),
        thickness: 2.5,
      ),
      indicatorStyle: IndicatorStyle(
        width: 22,
        height: 22,
        indicator: Container(
          decoration: BoxDecoration(
            color: isDone
                ? const Color(0xFF10B981)
                : (isActive ? AppColors.secondary : (Colors.grey.shade300)),
            shape: BoxShape.circle,
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppColors.secondary.withValues(alpha: 0.4),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            isDone
                ? Icons.check_rounded
                : (isActive ? Icons.autorenew_rounded : Icons.circle),
            color: Colors.white,
            size: 13,
          ),
        ),
      ),
      endChild: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: isActive || isDone
                    ? FontWeight.bold
                    : FontWeight.w500,
                fontSize: 12.5,
                color: isActive
                    ? AppColors.secondary
                    : (isDone
                          ? (AppColors.textPrimary)
                          : (AppColors.textMuted)),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPelunasanModal(
    BuildContext context,
    AppState appState,
    OrderModel order,
  ) {
    bool isSubmitting = false;
    final banks = context.read<AppState>().company.bankAccounts;
    String selectedBank = banks.isNotEmpty ? banks.first.label : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) => SafeArea(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Header with Title & Close button (Bebas Overflow)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Formulir Pelunasan Sisa 50%",
                                style: GoogleFonts.outfit(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "PO: ${order.poNumber} • ${order.productName}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF475569),
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: const Color(0xFFE2E8F0)),
                    const SizedBox(height: 12),

                    // Info Tagihan Box (Bebas Overflow)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Total Tagihan Pelunasan (50%)",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Rp${order.pelunasanAmount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Text(
                              "Tahap 5/7",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Rekening Tujuan Transfer Pabrik
                    BankAccountSelector(
                      heading: "Pilih Rekening Tujuan Transfer Pelunasan",
                      selectedLabel: selectedBank,
                      onChanged: (account) =>
                          setModalState(() => selectedBank = account.label),
                    ),

                    const SizedBox(height: 8),

                    // Upload Bukti Box
                    Text(
                      "Unggah Bukti Transfer Pelunasan:",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),

                    UploadFieldCard(
                      title: "Pilih File Bukti Transfer Pelunasan",
                      formatHint: "Format JPG, PNG, atau PDF (Maks. 5 MB)",
                      file: _pelunasanUploadResult,
                      isLoading: isSubmitting,
                      loadingLabel: "Mengunggah bukti pelunasan...",
                      onPick: isSubmitting
                          ? null
                          : () async {
                              final result =
                                  await FilePickerHelper.showUploadSourceSheet(
                                    context: context,
                                    title: "Unggah Bukti Pelunasan 50%",
                                    subtitle: "Pilih foto struk ATM, screenshot m-Banking, atau file PDF",
                                    brandColor: AppColors.primary,
                                    allowedExtensions: ['pdf'],
                                    maxSizeBytes: 5 * 1024 * 1024,
                                  );
                              if (result != null) {
                                setModalState(() {
                                  _pelunasanProofName = result.fileName;
                                  _pelunasanUploadResult = result;
                                });
                              }
                            },
                      onRemove: isSubmitting
                          ? null
                          : () => setModalState(() {
                              _pelunasanProofName = null;
                              _pelunasanUploadResult = null;
                            }),
                    ),

                    const SizedBox(height: 22),

                    // Tombol Konfirmasi
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (_pelunasanProofName == null &&
                                    _pelunasanUploadResult == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        "Silakan pilih file bukti transfer pelunasan terlebih dahulu!",
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() => isSubmitting = true);

                                try {
                                  Uint8List? bytes =
                                      _pelunasanUploadResult?.fileBytes;
                                  if (bytes == null &&
                                      _pelunasanUploadResult?.filePath !=
                                          null) {
                                    try {
                                      bytes = await File(
                                        _pelunasanUploadResult!.filePath!,
                                      ).readAsBytes();
                                    } catch (_) {}
                                  }

                                  String proof =
                                      _pelunasanProofName ??
                                      'bukti_pelunasan_50_percent.jpg';
                                  if (bytes != null) {
                                    final name =
                                        (_pelunasanUploadResult?.fileName ?? '')
                                            .toLowerCase();
                                    String mime = 'jpeg';
                                    if (name.endsWith('.png')) {
                                      mime = 'png';
                                    } else if (name.endsWith('.webp')) {
                                      mime = 'webp';
                                    } else if (name.endsWith('.pdf')) {
                                      mime = 'pdf';
                                    }

                                    final prefix = mime == 'pdf'
                                        ? 'data:application/pdf;base64,'
                                        : 'data:image/$mime;base64,';
                                    proof = '$prefix${base64Encode(bytes)}';
                                  }

                                  await appState.uploadPelunasanProof(
                                    order.id,
                                    proof,
                                    bankMethod: selectedBank,
                                  );

                                  if (context.mounted) {
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Bukti pelunasan terkirim! Status: Menunggu verifikasi admin.",
                                        ),
                                        backgroundColor: AppColors.success,
                                        duration: Duration(seconds: 4),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    setModalState(() => isSubmitting = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          "Gagal mengunggah bukti pelunasan: ${e.toString().replaceAll('Exception: ', '')}",
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: isSubmitting
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                "KONFIRMASI UPLOAD PELUNASAN",
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showReuploadDpModal(
    BuildContext context,
    AppState appState,
    OrderModel order,
  ) {
    bool isSubmitting = false;
    final banks = context.read<AppState>().company.bankAccounts;
    String selectedBank = banks.isNotEmpty ? banks.first.label : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) => SafeArea(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Header with Title & Close button
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Formulir Unggah Ulang Bukti DP 50%",
                                style: GoogleFonts.outfit(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "PO: ${order.poNumber} • ${order.productName}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF475569),
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: const Color(0xFFE2E8F0)),
                    const SizedBox(height: 12),

                    // Info DP Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Nominal Wajib DP 50%",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Rp${order.dpAmount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Text(
                              "Tahap 1/7",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Rekening Tujuan Transfer Pabrik
                    BankAccountSelector(
                      heading: "Pilih Rekening Tujuan Transfer DP",
                      selectedLabel: selectedBank,
                      onChanged: (account) =>
                          setModalState(() => selectedBank = account.label),
                    ),

                    const SizedBox(height: 8),

                    // Upload Bukti Box
                    Text(
                      "Unggah Bukti Transfer DP Baru:",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),

                    UploadFieldCard(
                      title: "Pilih File Bukti Transfer DP Baru",
                      formatHint: "Format JPG, PNG, atau PDF (Maks. 5 MB)",
                      file: _dpUploadResult,
                      isLoading: isSubmitting,
                      loadingLabel: "Mengunggah bukti DP...",
                      onPick: isSubmitting
                          ? null
                          : () async {
                              final result =
                                  await FilePickerHelper.showUploadSourceSheet(
                                    context: context,
                                    title: "Unggah Bukti Transfer DP 50%",
                                    subtitle: "Pilih foto struk ATM, screenshot m-Banking, atau file PDF",
                                    brandColor: AppColors.primary,
                                    allowedExtensions: ['pdf'],
                                    maxSizeBytes: 5 * 1024 * 1024,
                                  );
                              if (result != null) {
                                setModalState(() {
                                  _dpProofName = result.fileName;
                                  _dpUploadResult = result;
                                });
                              }
                            },
                      onRemove: isSubmitting
                          ? null
                          : () => setModalState(() {
                              _dpProofName = null;
                              _dpUploadResult = null;
                            }),
                    ),

                    const SizedBox(height: 22),

                    // Tombol Konfirmasi Unggah Ulang DP
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (_dpProofName == null &&
                                    _dpUploadResult == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        "Silakan pilih file bukti transfer DP terlebih dahulu!",
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() => isSubmitting = true);

                                try {
                                  Uint8List? bytes = _dpUploadResult?.fileBytes;
                                  if (bytes == null &&
                                      _dpUploadResult?.filePath != null) {
                                    try {
                                      bytes = await File(
                                        _dpUploadResult!.filePath!,
                                      ).readAsBytes();
                                    } catch (_) {}
                                  }

                                  String proof =
                                      _dpProofName ?? 'bukti_dp_50_percent.jpg';
                                  if (bytes != null) {
                                    final name =
                                        (_dpUploadResult?.fileName ?? '')
                                            .toLowerCase();
                                    String mime = 'jpeg';
                                    if (name.endsWith('.png')) {
                                      mime = 'png';
                                    } else if (name.endsWith('.webp')) {
                                      mime = 'webp';
                                    } else if (name.endsWith('.pdf')) {
                                      mime = 'pdf';
                                    }

                                    final prefix = mime == 'pdf'
                                        ? 'data:application/pdf;base64,'
                                        : 'data:image/$mime;base64,';
                                    proof = '$prefix${base64Encode(bytes)}';
                                  }

                                  await appState.reuploadDpProof(
                                    order.id,
                                    proof,
                                    bankMethod: selectedBank,
                                  );

                                  if (context.mounted) {
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Bukti DP baru terkirim! Status: Menunggu verifikasi admin.",
                                        ),
                                        backgroundColor: AppColors.success,
                                        duration: Duration(seconds: 4),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    setModalState(() => isSubmitting = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          "Gagal mengunggah bukti DP: ${e.toString().replaceAll('Exception: ', '')}",
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: isSubmitting
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                "KONFIRMASI UNGGAH ULANG DP",
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
