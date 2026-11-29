import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/product_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../widgets/pdf_preview_dialog.dart';
import '../../../widgets/video_player_mock.dart';
import '../order/po_form_screen.dart';
import '../order/rfq_custom_order_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final ProductModel product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _selectedModelIndex = 0;

  String _formatCurrency(double amount) {
    return "Rp${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}";
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final hasModels = p.capacityModels.isNotEmpty;
    final selectedModel = hasModels
        ? p.capacityModels[_selectedModelIndex]
        : null;
    final activePrice = selectedModel != null ? selectedModel.price : p.price;
    final formattedPrice = _formatCurrency(activePrice);

    final activeSpec = selectedModel != null
        ? TechnicalSpec(
            tipe: p.specifications.tipe,
            kapasitas: selectedModel.capacity,
            sumberListrik: p.specifications.sumberListrik,
            dayaListrik: selectedModel.power,
            dimensi: p.specifications.dimensi,
            berat: p.specifications.berat,
            materialBoiler: p.specifications.material,
            kapasitasBoiler: p.specifications.kapasitasBoiler,
            extraSpecs: p.specifications.extraSpecs,
          )
        : p.specifications;

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Clean SliverAppBar for Hero Image
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.white.withValues(alpha: 0.9),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.textPrimary,
                    size: 20,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                color: const Color(0xFFF8FAFC),
                child: Image.network(
                  p.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Center(
                    child: Icon(
                      Icons.precision_manufacturing_rounded,
                      color: Colors.black26,
                      size: 72,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 2. Clean, Linear Content Flow (Zero Redundancy)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // A. Category Pill (Web Aligned)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant, // Zinc 100
                          borderRadius: BorderRadius.circular(
                            999,
                          ), // Web Pill Shape
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          p.category.toUpperCase(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // B. Machine Name (Plus Jakarta Sans Extra Bold)
                  Text(
                    p.name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.4,
                      height: 1.25,
                    ),
                  ),

                  // C. Official Model Code (Web .card-model)
                  if (p.modelCodeDisplay.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      "KODE MODEL: ${p.modelCodeDisplay}",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // D. Price & PO Terms (Zinc Monochrome Aligned)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      Text(
                        formattedPrice,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          "Termin DP 50% • Sistem PO",
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // E. Official Warranty Row
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        "Garansi Resmi 2 Tahun PT MDI",
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),

                  // F. Official Function Box (Web Aligned: "FUNGSI MESIN")
                  if (p.functionPreview.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant, // Zinc 100
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.settings_suggest_rounded,
                                size: 15,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "FUNGSI MESIN",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            p.functionPreview,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              height: 1.55,
                              color: const Color(0xFF3F3F46),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // G. Capacity Model Selector (Zinc Monochrome Pills)
                  if (hasModels) ...[
                    const SizedBox(height: 18),
                    Text(
                      "Pilihan Model Kapasitas",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(p.capacityModels.length, (idx) {
                        final model = p.capacityModels[idx];
                        final isSelected = _selectedModelIndex == idx;
                        return ChoiceChip(
                          label: Text(
                            "${model.shortLabel} (${_formatCurrency(model.price)})",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: isSelected
                                  ? (Colors.white)
                                  : (AppColors.textSecondary),
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.surfaceVariant,
                          side: BorderSide(
                            color: isSelected
                                ? (AppColors.primary)
                                : (AppColors.border),
                            width: 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              999,
                            ), // Pill shape
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedModelIndex = idx;
                            });
                          },
                        );
                      }),
                    ),
                  ],

                  // H. Technical Specifications Section (Web Aligned)
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Icon(
                        Icons.fact_check_outlined,
                        size: 16,
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        "Spesifikasi Teknis",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildCleanSpecsTable(activeSpec),

                  // I. Description & Advantages Section (Web Aligned)
                  if (p.description.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Icon(
                          Icons.article_outlined,
                          size: 16,
                          color: AppColors.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          "Deskripsi & Keunggulan",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border, width: 1),
                      ),
                      child: Text(
                        p.description,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          height: 1.6,
                          color: const Color(0xFF3F3F46),
                        ),
                      ),
                    ),
                  ],

                  // J. Documentation & Review (Brosur PDF & Video Demo)
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      // PDF Brochure Button
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => PdfPreviewModal(
                                  title: "Brosur & Manual Book",
                                  subtitle: p.name,
                                  pdfType: "MANUAL_BOOK",
                                  data: {
                                    'productName': p.name,
                                    'modelCode': p.modelCodeDisplay,
                                    'capacity': activeSpec.kapasitas,
                                    'power': activeSpec.dayaListrik,
                                    'powerSource': activeSpec.sumberListrik,
                                    'dimension': activeSpec.dimensi,
                                    'weight': activeSpec.berat,
                                    'material': activeSpec.materialBoiler,
                                  },
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 16,
                                    color: Color(0xFFEF4444),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      "Brosur PDF",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Video Demo Button
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => VideoPlayerModal(
                                  videoTitle: p.videoReviewTitle,
                                  duration: p.videoReviewDuration,
                                  imageUrl: p.imageUrl,
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.play_circle_outline_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      "Video Demo",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),

      // 3. Fixed Bottom Action Bar (Zinc Monochrome Inverted Pill CTA)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                // Custom Order / RFQ (Outlined Pill)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      final activeProduct = hasModels
                          ? ProductModel(
                              id: p.id,
                              name: "${p.name} (${selectedModel!.shortLabel})",
                              category: p.category,
                              commodity: p.commodity,
                              processStage: p.processStage,
                              machineType: p.machineType,
                              modelName: selectedModel.modelName,
                              capacityScale: selectedModel.scale,
                              capacityModels: p.capacityModels,
                              price: selectedModel.price,
                              rating: p.rating,
                              reviewsCount: p.reviewsCount,
                              imageUrl: p.imageUrl,
                              description: p.description,
                              specifications: activeSpec,
                              manualBookPdfName: p.manualBookPdfName,
                              videoReviewTitle: p.videoReviewTitle,
                              videoReviewDuration: p.videoReviewDuration,
                              stockStatus: p.stockStatus,
                            )
                          : p;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              RfqCustomOrderScreen(baseProduct: activeProduct),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(color: AppColors.border, width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999), // Pill Shape
                      ),
                    ),
                    child: Text(
                      "Pesan Mesin (Custom)",
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Form PO Standar Button (Solid Zinc 950 Inverted Pill)
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final activeProduct = hasModels
                          ? ProductModel(
                              id: p.id,
                              name: "${p.name} (${selectedModel!.shortLabel})",
                              category: p.category,
                              commodity: p.commodity,
                              processStage: p.processStage,
                              machineType: p.machineType,
                              modelName: selectedModel.modelName,
                              capacityScale: selectedModel.scale,
                              capacityModels: p.capacityModels,
                              price: selectedModel.price,
                              rating: p.rating,
                              reviewsCount: p.reviewsCount,
                              imageUrl: p.imageUrl,
                              description: p.description,
                              specifications: activeSpec,
                              manualBookPdfName: p.manualBookPdfName,
                              videoReviewTitle: p.videoReviewTitle,
                              videoReviewDuration: p.videoReviewDuration,
                              stockStatus: p.stockStatus,
                            )
                          : p;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              PoFormScreen(product: activeProduct),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary, // Zinc 950
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999), // Pill Shape
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      "Pesan Mesin (PO)",
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        letterSpacing: -0.2,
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
  }

  // ================= CLEAN SPECIFICATIONS TABLE (ZERO DUPLICATION) =================
  Widget _buildCleanSpecsTable(TechnicalSpec spec) {
    final rawItems = [
      {'label': 'Kapasitas Produksi', 'val': spec.kapasitas},
      {'label': 'Daya Penggerak / Listrik', 'val': spec.dayaListrik},
      {'label': 'Dimensi Mesin', 'val': spec.dimensi},
      {'label': 'Bobot Mesin', 'val': spec.berat},
      {'label': 'Material Kontak Produk', 'val': spec.material},
    ];

    // Omit '-' or empty values so irrelevant attributes never clutter the table
    final items = rawItems.where((i) {
      final v = (i['val'] ?? '').trim();
      return v.isNotEmpty && v != '-';
    }).toList();

    final extraSpecLines = (spec.extraSpecs ?? '')
        .split(RegExp(r'\r\n|\r|\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant, // Zinc 100
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            children: List.generate(items.length, (idx) {
              final it = items[idx];
              final isLast = idx == items.length - 1;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  border: isLast
                      ? null
                      : Border(
                          bottom: BorderSide(
                            color: AppColors.border.withValues(alpha: 0.6),
                            width: 0.8,
                          ),
                        ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        it['label']!,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: Text(
                        it['val']!,
                        textAlign: TextAlign.end,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
        if (extraSpecLines.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "Catatan Spesifikasi Tambahan",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...extraSpecLines.map((line) {
                  final colonIdx = line.indexOf(':');
                  if (colonIdx != -1) {
                    final label = line.substring(0, colonIdx).trim();
                    final value = line.substring(colonIdx + 1).trim();
                    if (label.isNotEmpty && value.isNotEmpty && value != '-') {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$label: ',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: value,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: const Color(0xFF3F3F46),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final cleaned = label.isNotEmpty ? label : line;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        cleaned,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      line,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
