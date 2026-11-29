import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_state.dart';
import '../../../core/models/service_ticket_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_picker_helper.dart';
import '../../../core/utils/input_validators.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../widgets/address_selector.dart';
import '../../../widgets/upload_field_card.dart';

class WarrantyClaimScreen extends StatefulWidget {
  final bool asStandalonePage;
  final String? initialSerialNumber;
  final String? initialMachineModel;
  final String? initialPurchaseDate;
  final String? initialOrderId;
  final String? initialAddress;

  const WarrantyClaimScreen({
    super.key,
    this.asStandalonePage = false,
    this.initialSerialNumber,
    this.initialMachineModel,
    this.initialPurchaseDate,
    this.initialOrderId,
    this.initialAddress,
  });

  @override
  State<WarrantyClaimScreen> createState() => _WarrantyClaimScreenState();
}

class _WarrantyClaimScreenState extends State<WarrantyClaimScreen> {
  // Sub-view: 0 = Form Pengajuan, 1 = Riwayat Klaim
  int _claimSubTab = 0;

  final _serialController = TextEditingController(text: '');
  final _modelController = TextEditingController(text: '');
  final _purchaseDateController = TextEditingController(text: '');
  final _addressController = TextEditingController(text: '');
  final _descriptionController = TextEditingController(text: '');

  String? _selectedOrderId;
  UploadResult? _uploadedEvidence;
  bool _isPickingFile = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSerialNumber != null &&
        widget.initialSerialNumber!.isNotEmpty) {
      _serialController.text = widget.initialSerialNumber!;
    }
    if (widget.initialMachineModel != null &&
        widget.initialMachineModel!.isNotEmpty) {
      _modelController.text = widget.initialMachineModel!;
    }
    if (widget.initialPurchaseDate != null &&
        widget.initialPurchaseDate!.isNotEmpty) {
      _purchaseDateController.text = widget.initialPurchaseDate!;
    }
    if (widget.initialAddress != null && widget.initialAddress!.isNotEmpty) {
      _addressController.text = widget.initialAddress!;
    }
    if (widget.initialOrderId != null && widget.initialOrderId!.isNotEmpty) {
      _selectedOrderId = widget.initialOrderId;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final appState = Provider.of<AppState>(context, listen: false);
      await appState.loadMyCustomerMachines();
      await appState.loadWarrantyClaimsFromBackend();
    });
  }

  @override
  void dispose() {
    _serialController.dispose();
    _modelController.dispose();
    _purchaseDateController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _contactTechnician(String? phone) async {
    final cleaned = (phone ?? '').trim();
    if (cleaned.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor WhatsApp teknisi belum tersedia.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await WhatsappLauncher.open(context, cleaned);
  }

  Future<void> _pickWarrantyEvidence() async {
    if (_isPickingFile || _isSubmitting) return;
    setState(() => _isPickingFile = true);
    try {
      final result = await FilePickerHelper.showUploadSourceSheet(
        context: context,
        title: "Unggah Foto / Video Bukti Kerusakan",
        subtitle: "Format didukung: JPG, PNG, JPEG, MP4 (Maksimal 25 MB)",
        brandColor: const Color(0xFF047857),
        allowedExtensions: ['jpg', 'jpeg', 'png', 'mp4'],
        maxSizeBytes: 25 * 1024 * 1024,
        allowVideo: true,
      );
      if (!mounted || result == null) return;

      final bytesLen = result.fileBytes?.length ?? 0;
      if (bytesLen > 25 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Ukuran file melebihi batas maksimal 25 MB! Silakan pilih foto atau video yang lebih kecil.",
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      final ext = result.fileName.toLowerCase().split('.').last;
      if (!['jpg', 'jpeg', 'png', 'mp4'].contains(ext)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Format file tidak didukung! Harap unggah foto (JPG/PNG) atau video (MP4).",
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      setState(() => _uploadedEvidence = result);
    } finally {
      if (mounted) {
        setState(() => _isPickingFile = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final claims = appState.warrantyClaims;
    final canPop = widget.asStandalonePage || Navigator.canPop(context);

    final content = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sub-Switcher: [Ajukan Klaim Baru] vs [Riwayat Klaim (N)]
          _buildSubSwitcher(claims.length),

          const SizedBox(height: 12),

          // Show Form View or Direct Claim List View (No Stacking Banners on History!)
          if (_claimSubTab == 0) ...[
            _buildCompactWarrantyHeader(),
            const SizedBox(height: 12),
            _buildClaimFormView(context, appState),
          ] else ...[
            _buildCleanClaimListView(claims),
          ],
        ],
      ),
    );

    if (widget.asStandalonePage) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: canPop
              ? IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: const Color(0xFF0F172A),
                  ),
                  onPressed: () => Navigator.pop(context),
                )
              : null,
          title: Text(
            "Klaim Garansi Resmi",
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
        body: SafeArea(child: content),
      );
    }

    return content;
  }

  /// Compact, Elegant Warranty Header (Warm, Soft, No Overflows)
  Widget _buildCompactWarrantyHeader() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5), // Soft mint tint
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.verified_rounded,
              color: Color(0xFF047857), // Forest green
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Garansi Resmi Pabrik 2 Tahun",
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Penggantian komponen original & perbaikan tanpa biaya untuk kerusakan manufaktur.",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Sub-Switcher: [Ajukan Klaim Baru] vs [Riwayat Klaim]
  Widget _buildSubSwitcher(int claimCount) {
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSubTabItem(
              title: "Ajukan Klaim Baru",
              icon: Icons.shield_outlined,
              isSelected: _claimSubTab == 0,
              badgeCount: null,
              onTap: () {
                setState(() {
                  _claimSubTab = 0;
                });
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _buildSubTabItem(
              title: "Riwayat Klaim",
              icon: Icons.assignment_outlined,
              isSelected: _claimSubTab == 1,
              badgeCount: claimCount,
              onTap: () {
                setState(() {
                  _claimSubTab = 1;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubTabItem({
    required String title,
    required IconData icon,
    required bool isSelected,
    required int? badgeCount,
    required VoidCallback onTap,
  }) {
    final activeBg = Colors.white;
    final activeFg = const Color(0xFF0F172A);
    final inactiveFg = const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: isSelected ? activeFg : inactiveFg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? activeFg : inactiveFg,
                ),
              ),
            ),
            if (badgeCount != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (const Color(0xFFE2E8F0))
                      : (const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  "$badgeCount",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? (const Color(0xFF0F172A))
                        : (const Color(0xFF475569)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 3A. Modern Claim Form (Grouped, Non-Stacked)
  Widget _buildClaimFormView(BuildContext context, AppState appState) {
    final myMachines = appState.myCustomerMachines;
    final bool hasSelectedMachine =
        _serialController.text.isNotEmpty && _modelController.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --- CARD 1: Unit Mesin & Tanggal Pembelian ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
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
              _buildFormSectionHeader(
                icon: Icons.precision_manufacturing_rounded,
                iconColor: const Color(0xFFC07F42), // Warm Coffee Accent
                iconBg: const Color(0xFFFEF3C7),
                title: "1. Data Mesin & Pembelian",
                subtitle: "Nomor seri unit dan tanggal serah terima untuk verifikasi garansi",
              ),
              const SizedBox(height: 14),

              if (hasSelectedMachine) ...[
                // Kartu Unit Mesin Terpilih (Bersih, Elegan, Tidak Perlu Input Manual)
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFC07F42).withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC07F42)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.precision_manufacturing_rounded,
                          size: 22,
                          color: Color(0xFFC07F42),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    _modelController.text,
                                    style: GoogleFonts.outfit(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _serialController.text = '';
                                      _modelController.text = '';
                                      _purchaseDateController.text = '';
                                      _selectedOrderId = null;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 13,
                                          color: Color(0xFF2563EB),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          "Ganti",
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF2563EB),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.qr_code_scanner_rounded,
                                        size: 12,
                                        color: Color(0xFF2563EB),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "SN: ${_serialController.text}",
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_purchaseDateController.text.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 11,
                                          color: Color(0xFF10B981),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Garansi Terverifikasi",
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF10B981),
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
                    ],
                  ),
                ),
              ] else ...[
                // Belum Memilih Mesin: Tampilkan Opsi Pilih Cepat Mesin Customer
                Text(
                  "Pilih Cepat Dari Mesin Anda:",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Pilih unit mesin yang mengalami kendala kerusakan fisik:",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 8),

                if (myMachines.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Belum ada unit mesin yang terdaftar di akun Anda.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: myMachines.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final m = myMachines[idx];
                      final model =
                          m['model']?.toString() ?? 'Mesin Manufaktur';
                      final sn = m['serial_number']?.toString() ?? '-';
                      final orderCode = m['order_code']?.toString() ?? '';
                      final purchaseDate =
                          m['purchase_date']?.toString() ?? '15 Jan 2026';
                      final address = m['delivery_address']?.toString() ?? '';

                      return InkWell(
                        onTap: () {
                          setState(() {
                            _serialController.text = sn;
                            _modelController.text = model;
                            _purchaseDateController.text = purchaseDate;
                            _selectedOrderId = m['order_id']?.toString();
                            if (_addressController.text.trim().isEmpty &&
                                address.isNotEmpty) {
                              _addressController.text = address;
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC07F42)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.precision_manufacturing_rounded,
                                  size: 18,
                                  color: Color(0xFFC07F42),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      model,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF0F172A),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "SN: $sn ${orderCode.isNotEmpty ? '• PO: $orderCode' : ''}",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        color: const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  "Pilih",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // --- CARD 2: Deskripsi Kendala & Bukti Foto/Video ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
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
              _buildFormSectionHeader(
                icon: Icons.report_problem_rounded,
                iconColor: const Color(0xFFE11D48), // Rose red accent
                iconBg: const Color(0xFFFFE4E6),
                title: "2. Kendala Kerusakan & Bukti Fisik",
                subtitle: "Jelaskan gejala kerusakan komponen dan lampirkan foto/video unit",
              ),
              const SizedBox(height: 14),

              _buildInputLabel("Deskripsi Kendala / Kerusakan Komponen"),
              TextField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                maxLength: InputValidators.maxNotesLength,
                inputFormatters: InputValidators.generalTextFormatters,
                style: TextStyle(color: const Color(0xFF0F172A), fontSize: 13),
                decoration: InputDecoration(
                  fillColor: const Color(0xFFF8F9FA),
                  filled: true,
                  prefixIcon: const Icon(
                    Icons.notes_rounded,
                    size: 19,
                    color: Color(0xFFE11D48),
                  ), // Distinct Rose red icon
                  hintText: "Jelaskan bagian komponen atau modul yang mengalami malfungsi...",
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: const Color(0xFF0F172A)),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              AddressSelectorField(
                controller: _addressController,
                label: 'Alamat Kunjungan Teknisi',
                hint: 'Tuliskan alamat lengkap lokasi unit mesin untuk kunjungan teknisi',
                minLines: 2,
              ),

              const SizedBox(height: 14),

              _buildInputLabel("Lampiran Bukti Foto / Video Unit"),
              UploadFieldCard(
                title: 'Unggah Foto / Video Bukti Kerusakan',
                formatHint: 'Format JPG, PNG, MP4 (Maks. 25 MB)',
                file: _uploadedEvidence,
                isLoading: _isPickingFile || _isSubmitting,
                loadingLabel: _isSubmitting
                    ? 'Mengunggah bukti & mengirim klaim...'
                    : 'Memproses berkas...',
                icon: Icons.add_a_photo_outlined,
                onPick: (_isPickingFile || _isSubmitting)
                    ? null
                    : _pickWarrantyEvidence,
                onRemove: (_isPickingFile || _isSubmitting)
                    ? null
                    : () => setState(() => _uploadedEvidence = null),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Submit Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () async {
                    if (_serialController.text.trim().isEmpty ||
                        _modelController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Harap pilih mesin yang mengalami kendala terlebih dahulu!",
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }

                    final inputErr =
                        InputValidators.validateGeneralText(
                          _descriptionController.text.trim(),
                          required: true,
                          fieldLabel: 'Deskripsi kendala kerusakan',
                        ) ??
                        InputValidators.validateAddress(
                          _addressController.text.trim(),
                          required: false,
                          minLength: 10,
                          fieldLabel: 'Alamat kunjungan teknisi',
                        );
                    if (inputErr != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(inputErr),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }

                    final messenger = ScaffoldMessenger.of(context);
                    setState(() => _isSubmitting = true);

                    try {
                      final photo =
                          _uploadedEvidence?.fileName ?? 'bukti_kerusakan.jpg';
                      final visitAddr = _addressController.text.trim();

                      final success = await appState.submitWarrantyClaim(
                        serialNumber: _serialController.text.trim(),
                        machineModel: _modelController.text.trim(),
                        orderId: _selectedOrderId ?? widget.initialOrderId,
                        purchaseDate: _purchaseDateController.text.trim(),
                        damageDescription: _descriptionController.text.trim(),
                        photoPath: photo,
                        filePath: _uploadedEvidence?.filePath,
                        fileBytes: _uploadedEvidence?.fileBytes,
                        fileName: _uploadedEvidence?.fileName,
                        address: visitAddr.isNotEmpty
                            ? visitAddr
                            : widget.initialAddress,
                      );

                      if (!mounted) return;
                      if (success) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              "Klaim garansi & bukti fisik berhasil dikirim ke pabrik! Tim Engineering akan memverifikasi keabsahannya.",
                              style: TextStyle(fontSize: 12.5),
                            ),
                            backgroundColor: Color(0xFF047857),
                            duration: Duration(seconds: 3),
                          ),
                        );
                        setState(() {
                          _descriptionController.clear();
                          _uploadedEvidence = null;
                          _claimSubTab = 1;
                        });
                      } else {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              appState.lastWarrantyError ??
                                  "Gagal mengirim klaim garansi. Silakan coba lagi.",
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            backgroundColor: AppColors.error,
                            duration: const Duration(seconds: 4),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) {
                        setState(() => _isSubmitting = false);
                      }
                    }
                  },
            icon: _isSubmitting
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 17),
            label: Text(
              _isSubmitting
                  ? "MENGIRIM KLAIM GARANSI..."
                  : "KIRIM PENGAJUAN KLAIM GARANSI",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 0.3,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF64748B),
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
          ),
        ),

        const SizedBox(height: 20),
      ],
    );
  }

  /// 3B. Direct Clean Claim List View (No Role: User, No Stacking)
  Widget _buildCleanClaimListView(List<WarrantyClaimModel> claims) {
    if (claims.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          children: [
            Icon(
              Icons.verified_outlined,
              size: 44,
              color: const Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            Text(
              "Belum Ada Riwayat Klaim",
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Ajukan klaim baru jika unit mesin mengalami kendala selama masa garansi aktif.",
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _claimSubTab = 0;
                });
              },
              icon: const Icon(Icons.shield_outlined, size: 16),
              label: const Text("Ajukan Klaim Sekarang"),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0F172A),
                side: BorderSide(color: const Color(0xFF0F172A)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Clean Title without Role: User
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Riwayat Pengajuan Garansi (${claims.length})",
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "Seluruh klaim diverifikasi langsung oleh Departemen Teknik & Suku Cadang Pabrik.",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: claims.length,
          itemBuilder: (context, index) {
            final clm = claims[index];
            return _buildCompactClaimCard(clm);
          },
        ),

        const SizedBox(height: 20),
      ],
    );
  }

  /// Compact, Clean Claim Card (Menampilkan keputusan terbaru: Disetujui / Ditolak / Menunggu Verifikasi)
  Widget _buildCompactClaimCard(WarrantyClaimModel clm) {
    final statusLower = clm.status.toLowerCase();
    final verifLower = clm.verificationStatus.toLowerCase();

    final isRejected = verifLower == 'tidak_valid' ||
        statusLower.contains('ditolak') ||
        statusLower.contains('tolak');
    final isApproved = !isRejected &&
        (verifLower == 'valid' ||
            statusLower.contains('disetujui') ||
            statusLower.contains('dijadwalkan') ||
            statusLower.contains('kunjungan') ||
            statusLower.contains('otw') ||
            statusLower.contains('perbaikan') ||
            statusLower.contains('selesai'));

    final statusLabel = isApproved
        ? 'Disetujui'
        : isRejected
        ? 'Ditolak'
        : 'Menunggu Verifikasi';

    final statusBg = isApproved
        ? const Color(0xFFECFDF5)
        : isRejected
        ? const Color(0xFFFEF2F2)
        : const Color(0xFFFEF3C7);

    final statusFg = isApproved
        ? const Color(0xFF047857)
        : isRejected
        ? const Color(0xFFDC2626)
        : const Color(0xFFB45309);

    final statusIcon = isApproved
        ? Icons.check_circle_rounded
        : isRejected
        ? Icons.cancel_rounded
        : Icons.hourglass_top_rounded;

    final hasTechnician = (clm.technicianName != null &&
            clm.technicianName!.trim().isNotEmpty) ||
        (clm.technicianPhone != null && clm.technicianPhone!.trim().isNotEmpty);
    final hasNotes = clm.responseNotes != null &&
        clm.responseNotes!.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isApproved
              ? const Color(0xFFA7F3D0)
              : isRejected
              ? const Color(0xFFFECACA)
              : const Color(0xFFE5E7EB),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Claim Number & Status Badge
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clm.claimNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      if (clm.machineModel.trim().isNotEmpty)
                        Text(
                          clm.machineModel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF52525B),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12, color: statusFg),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: statusFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14),

          // Body
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.confirmation_number_outlined,
                          size: 13,
                          color: Color(0xFFC07F42),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          "No. Seri: ${clm.serialNumber}",
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    Text("•", style: TextStyle(color: const Color(0xFFCBD5E1))),
                    Text(
                      "Beli: ${clm.purchaseDate}",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: const Color(0xFF52525B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  clm.damageDescription,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: const Color(0xFF3F3F46),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),

                // Ringkasan Keputusan Terbaru Admin (Disetujui / Ditolak / Menunggu Verifikasi)
                if (isApproved) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: Color(0xFF047857),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                "Pengajuan Klaim Disetujui",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF065F46),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (clm.hasScheduledVisit) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 13,
                                color: Color(0xFF047857),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  "Jadwal Kunjungan: ${clm.scheduledVisitDate}${(clm.scheduledVisitTime != null && clm.scheduledVisitTime!.trim().isNotEmpty) ? ' • ${clm.scheduledVisitTime}' : ''}",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (hasTechnician) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.engineering_rounded,
                                size: 14,
                                color: Color(0xFF047857),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  "${(clm.technicianName != null && clm.technicianName!.trim().isNotEmpty) ? clm.technicianName! : 'Teknisi Pabrik'}${(clm.technicianPhone != null && clm.technicianPhone!.trim().isNotEmpty) ? ' (${clm.technicianPhone})' : ''}",
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E293B),
                                  ),
                                ),
                              ),
                              if (clm.technicianPhone != null &&
                                  clm.technicianPhone!.trim().isNotEmpty) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () =>
                                      _contactTechnician(clm.technicianPhone),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.chat_rounded,
                                          size: 12,
                                          color: Color(0xFF15803D),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Hubungi",
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF15803D),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        if (clm.visitAddress != null &&
                            clm.visitAddress!.trim().isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 13,
                                color: Color(0xFFE11D48),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  clm.visitAddress!.trim(),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: const Color(0xFF3F3F46),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (hasNotes) ...[
                          const SizedBox(height: 6),
                          Text(
                            "Catatan Pabrik: ${clm.responseNotes!.trim()}",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: const Color(0xFF3F3F46),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ] else if (isRejected) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.cancel_rounded,
                              size: 14,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                "Pengajuan Klaim Ditolak",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF991B1B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (hasNotes) ...[
                          const SizedBox(height: 5),
                          Text(
                            "Alasan: ${clm.responseNotes!.trim()}",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: const Color(0xFF7F1D1D),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.hourglass_top_rounded,
                          size: 13,
                          color: Color(0xFFB45309),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            "Sedang menunggu verifikasi bukti oleh tim teknis pabrik.",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildFormSectionHeader({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5.0),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          color: const Color(0xFF334155),
        ),
      ),
    );
  }
}
