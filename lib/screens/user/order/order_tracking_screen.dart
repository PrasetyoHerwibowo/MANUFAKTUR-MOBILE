import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_state.dart';
import '../../../core/models/order_model.dart';
import '../../../core/models/custom_order_model.dart';
import '../../../core/theme/app_colors.dart';
import 'order_detail_screen.dart';
import 'rfq_detail_screen.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({super.key});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging &&
          _tabController.index != _currentTab) {
        setState(() {
          _currentTab = _tabController.index;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final state = Provider.of<AppState>(context, listen: false);
        state.loadOrdersFromBackend();
        state.loadCustomOrdersFromBackend();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatCurrency(double amount) {
    return "Rp${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}";
  }

  String _resolveProductImage(AppState appState, OrderModel order) {
    if (order.imageUrl != null && order.imageUrl!.isNotEmpty) {
      return order.imageUrl!;
    }
    final nameLower = order.productName.toLowerCase();
    final catLower = order.category.toLowerCase();
    final matches = appState.products.where(
      (p) =>
          p.name.toLowerCase().contains(nameLower) ||
          nameLower.contains(p.name.toLowerCase()),
    );
    if (matches.isNotEmpty && matches.first.imageUrl.isNotEmpty) {
      return matches.first.imageUrl;
    }

    if (nameLower.contains('espresso') || catLower.contains('espresso')) {
      return 'https://images.unsplash.com/photo-1517256064527-09c73fc73e38?w=800&auto=format&fit=crop&q=80';
    } else if (nameLower.contains('roast') || catLower.contains('roast')) {
      return 'https://images.unsplash.com/photo-1518832553480-cd0e625ed3e6?w=800&auto=format&fit=crop&q=80';
    } else if (nameLower.contains('grind') || catLower.contains('grind')) {
      return 'https://images.unsplash.com/photo-1589396575653-c09c794ff6a6?w=800&auto=format&fit=crop&q=80';
    } else if (nameLower.contains('pulper') ||
        catLower.contains('pulper') ||
        nameLower.contains('pengolahan')) {
      return 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?w=800&auto=format&fit=crop&q=80';
    }
    return 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?w=800&auto=format&fit=crop&q=80';
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final regularOrders = appState.orders.where((o) => !o.isCustom).toList();
    final rfqOrders = appState.customOrders;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Modern Segmented Capsule Switcher matching Home and Servis design system
            _buildTopSegmentedTabs(appState),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // TAB 1: Standar PO Orders (khusus pesanan mesin reguler, tidak bercampur Custom Order)
                  RefreshIndicator(
                    onRefresh: () => appState.loadOrdersFromBackend(),
                    child: regularOrders.isEmpty
                        ? SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height * 0.65,
                              child: _buildEmptyState(
                                icon: Icons.inventory_2_outlined,
                                title: "Belum Ada Pesanan Mesin",
                                message: "Anda belum memiliki transaksi Purchase Order (PO) mesin saat ini.",
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            itemCount: regularOrders.length,
                            itemBuilder: (context, index) {
                              final order = regularOrders[index];
                              return _buildPoCard(context, appState, order);
                            },
                          ),
                  ),

                  // TAB 2: Custom Order
                  RefreshIndicator(
                    onRefresh: () async {
                      await appState.loadCustomOrdersFromBackend();
                      await appState.loadOrdersFromBackend();
                    },
                    child: rfqOrders.isEmpty
                        ? SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height * 0.65,
                              child: _buildEmptyState(
                                icon: Icons.settings_suggest_outlined,
                                title: "Belum Ada Custom Order",
                                message: "Pengajuan spesifikasi dan pesanan custom mesin Anda akan tampil di sini.",
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            itemCount: rfqOrders.length,
                            itemBuilder: (context, index) {
                              final rfq = rfqOrders[index];
                              return _buildRfqCard(context, appState, rfq);
                            },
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

  /// Modern Segmented Capsule Switcher (Smooth, Gentle on Eyes, matching BookingServiceScreen)
  Widget _buildTopSegmentedTabs(AppState appState) {
    final regularOrders = appState.orders.where((o) => !o.isCustom).toList();
    final rfqOrders = appState.customOrders;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: const Color(0xFFE5E7EB), width: 1),
        ),
      ),
      child: Container(
        height: 42,
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildTopTabButton(
                index: 0,
                icon: Icons.precision_manufacturing_outlined,
                activeIcon: Icons.precision_manufacturing_rounded,
                label: "Pesanan Mesin (${regularOrders.length})",
              ),
            ),
            Expanded(
              child: _buildTopTabButton(
                index: 1,
                icon: Icons.design_services_outlined,
                activeIcon: Icons.design_services_rounded,
                label: "Custom Order (${rfqOrders.length})",
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopTabButton({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentTab == index;
    final activeBg = Colors.white;
    final activeFg = const Color(0xFF0F172A);
    final inactiveFg = const Color(0xFF64748B);

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentTab = index;
          _tabController.animateTo(index);
        });
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              size: 15,
              color: isSelected ? activeFg : inactiveFg,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? activeFg : inactiveFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= 1. PO ORDER CARD =================
  Widget _buildPoCard(
    BuildContext context,
    AppState appState,
    OrderModel order,
  ) {
    final totalFormatted = _formatCurrency(order.totalAmount);
    final dpFormatted = _formatCurrency(order.dpAmount);
    final sisaFormatted = _formatCurrency(order.pelunasanAmount);
    final imageUrl = _resolveProductImage(appState, order);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1),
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
          // Header Card (HANYA PO Number & Date - Status Badge Dihapus dari Semua Pesanan)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.description_rounded,
                    size: 16,
                    color: const Color(0xFF475569),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            order.poNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppColors.primary,
                            ),
                          ),
                          if (order.isCustom)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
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
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: const Color(0xFF6D28D9),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        "Tgl Order: ${order.orderDate}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Mesin yang Dipesan
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OrderDetailScreen(order: order),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Machine Thumbnail (Menampilkan Foto Mesin Nyata seperti sebelumnya)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imageUrl,
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildPlaceholderImage(),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Machine details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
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
                                order.category.toUpperCase(),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.productName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    "${order.quantity} Unit",
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    order.serialNumber,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10.5,
                                      color: AppColors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            if (order.customNotes.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                "Catatan: ${order.customNotes}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  fontStyle: FontStyle.italic,
                                  color: const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                Divider(color: AppColors.border),
                const SizedBox(height: 8),

                // Total Tagihan & Action Button (Mengikuti Tema Home & Servis)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Total Tagihan PO",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            totalFormatted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            children: [
                              Text(
                                "DP 50%: $dpFormatted",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              Text(
                                "Sisa: $sisaFormatted",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Tombol Detail Pesanan (Kontras tinggi di dark mode agar tidak menyatu)
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                OrderDetailScreen(order: order),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            (order.status == OrderStatus.dpDitolak ||
                                order.status == OrderStatus.pelunasanDitolak)
                            ? Colors.red
                            : (order.status == OrderStatus.menungguPelunasan
                                  ? AppColors.warning
                                  : (const Color(0xFF0F172A))),
                        foregroundColor:
                            (order.status == OrderStatus.dpDitolak ||
                                order.status == OrderStatus.pelunasanDitolak ||
                                order.status == OrderStatus.menungguPelunasan)
                            ? Colors.white
                            : (Colors.white),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            order.status == OrderStatus.dpDitolak
                                ? "Unggah Ulang DP"
                                : (order.status == OrderStatus.pelunasanDitolak
                                      ? "Unggah Ulang Pelunasan"
                                      : (order.status ==
                                                OrderStatus.menungguPelunasan
                                            ? "Pelunasan"
                                            : "Detail Pesanan")),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: 76,
      height: 76,
      color: const Color(0xFFF1F5F9),
      child: Center(
        child: Icon(
          Icons.precision_manufacturing_rounded,
          size: 30,
          color: const Color(0xFF475569),
        ),
      ),
    );
  }

  String _resolveCustomOrderImage(AppState appState, CustomOrderModel rfq) {
    if (rfq.imageUrl != null && rfq.imageUrl!.trim().isNotEmpty) {
      return rfq.imageUrl!.trim();
    }
    if (rfq.machineId != null && rfq.machineId!.trim().isNotEmpty) {
      final byId = appState.products.where((p) => p.id == rfq.machineId!.trim());
      if (byId.isNotEmpty && byId.first.imageUrl.isNotEmpty) {
        return byId.first.imageUrl;
      }
    }
    final nameLower = rfq.machineType.toLowerCase().trim();
    if (nameLower.isNotEmpty) {
      final byName = appState.products.where(
        (p) =>
            p.name.toLowerCase().trim() == nameLower ||
            p.name.toLowerCase().contains(nameLower) ||
            nameLower.contains(p.name.toLowerCase()),
      );
      if (byName.isNotEmpty && byName.first.imageUrl.isNotEmpty) {
        return byName.first.imageUrl;
      }
    }
    return '';
  }

  // ================= 2. CUSTOM ORDER CARD (Format Sesuai Pesanan Mesin) =================
  Widget _buildRfqCard(
    BuildContext context,
    AppState appState,
    CustomOrderModel rfq,
  ) {
    final hasQuote =
        rfq.quotationPrice != null && rfq.quotationPrice!.isNotEmpty;
    final displayPrice = hasQuote ? rfq.quotationPrice! : "Menunggu Penawaran";
    final priceLabel = hasQuote ? "Penawaran Resmi Admin" : "Status Penawaran";
    final productImgUrl = _resolveCustomOrderImage(appState, rfq);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1),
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
          // Header Card (Icon, RFQ Number & Tanggal Pengajuan - Persis Desain PO)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE9FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.design_services_rounded,
                    size: 16,
                    color: Color(0xFF6D28D9),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            rfq.rfqNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppColors.primary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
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
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: const Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        "Tgl Pengajuan: ${rfq.requestDate}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Mesin yang Dipesan
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RfqDetailScreen(rfq: rfq),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                              width: 0.8,
                            ),
                          ),
                          child: productImgUrl.isNotEmpty
                              ? Image.network(
                                  productImgUrl,
                                  width: 84,
                                  height: 84,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(
                                      Icons.precision_manufacturing_rounded,
                                      size: 34,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                )
                              : const Center(
                                  child: Icon(
                                    Icons.precision_manufacturing_rounded,
                                    size: 34,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Machine details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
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
                                    "${rfq.quantity} UNIT",
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              rfq.machineType,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      rfq.targetCapacity,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    rfq.electricalSpecs,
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
                            if (rfq.desiredDimension.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                "Dimensi: ${rfq.desiredDimension}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                            if (rfq.customFeatures.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                "Catatan: ${rfq.customFeatures}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  fontStyle: FontStyle.italic,
                                  color: const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                Divider(color: AppColors.border),
                const SizedBox(height: 8),

                // Penawaran Harga Admin & Action Button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            priceLabel,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayPrice,
                            style: GoogleFonts.outfit(
                              fontSize: hasQuote ? 16 : 13.5,
                              fontWeight: FontWeight.bold,
                              color: hasQuote
                                  ? AppColors.primary
                                  : const Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rfq.statusTitle,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.5,
                              color:
                                  rfq.status ==
                                      CustomOrderStatus.quotationTerkirim
                                  ? const Color(0xFF6D28D9)
                                  : AppColors.textMuted,
                              fontWeight:
                                  rfq.status ==
                                      CustomOrderStatus.quotationTerkirim
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RfqDetailScreen(rfq: rfq),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            rfq.status == CustomOrderStatus.quotationTerkirim
                            ? const Color(0xFF6D28D9)
                            : const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            rfq.status == CustomOrderStatus.quotationTerkirim
                                ? "Lihat Penawaran"
                                : "Detail Custom",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= 3. EMPTY STATE =================
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
