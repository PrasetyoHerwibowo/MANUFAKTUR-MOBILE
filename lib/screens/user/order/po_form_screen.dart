import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_state.dart';
import '../../../core/models/product_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_picker_helper.dart';
import '../../../core/utils/input_validators.dart';
import '../../../widgets/address_selector.dart';
import '../../../widgets/bank_account_card.dart';
import '../../../widgets/upload_field_card.dart';

class PoFormScreen extends StatefulWidget {
  final ProductModel product;

  const PoFormScreen({super.key, required this.product});

  @override
  State<PoFormScreen> createState() => _PoFormScreenState();
}

class _PoFormScreenState extends State<PoFormScreen> {
  int _quantity = 1;
  late String _selectedBank;
  String? _uploadedProofName;
  UploadResult? _uploadedProof;
  bool _isSubmitting = false;

  late final TextEditingController _picNameController;
  late final TextEditingController _picPhoneController;
  late final TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    final appState = Provider.of<AppState>(context, listen: false);
    final banks = appState.company.bankAccounts;
    _selectedBank = banks.isNotEmpty ? banks.first.label : '';

    _picNameController = TextEditingController(
      text: appState.userName.isNotEmpty
          ? appState.userName.replaceAll(RegExp(r'[^a-zA-Z\s]'), '').trim()
          : '',
    );
    _picPhoneController = TextEditingController(
      text: appState.userPhone.isNotEmpty
          ? appState.userPhone.replaceAll(RegExp(r'\D'), '')
          : '',
    );
    _addressController = TextEditingController(text: appState.defaultAddress);
  }

  @override
  void dispose() {
    _picNameController.dispose();
    _picPhoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  String _formatRupiah(double amount) {
    return 'Rp${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final p = widget.product;

    final double totalHarga = p.price * _quantity;
    final double dp50 = totalHarga * 0.5;

    final cardBg = Colors.white;
    final borderColor = AppColors.border;
    final textColor = AppColors.textPrimary;
    final subtextColor = AppColors.textMuted;
    final inputFill = const Color(0xFFF4F4F5);
    final brandColor = AppColors.primary;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: cardBg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: textColor, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            "Formulir Pre-Order (PO)",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: textColor,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(color: borderColor, height: 1),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header Banner Ringkas (Industrial Zinc Monokrom)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF09090B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.assignment_turned_in_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Pre-Order Resmi Pabrikasi",
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "Masa fabrikasi 30 hari kalender dengan komitmen DP 50%. Sisa 50% dilunasi setelah uji QC pabrik.",
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 2. KARTU MESIN & JUMLAH PESANAN
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            p.imageUrl,
                            width: 68,
                            height: 68,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  width: 68,
                                  height: 68,
                                  color: AppColors.surfaceVariant,
                                  child: Icon(
                                    Icons.precision_manufacturing,
                                    color: subtextColor,
                                    size: 26,
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: borderColor,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      p.commodity == 'Kakao'
                                          ? 'MD-COCOA'
                                          : 'MD-COFFEE',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF4F4F5),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: borderColor,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      p.stockStatus,
                                      style: GoogleFonts.inter(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                p.name,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                  letterSpacing: -0.2,
                                  height: 1.25,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (p.modelCodeDisplay.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  "KODE MODEL: ${p.modelCodeDisplay}",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                "Harga Basis: ${_formatRupiah(p.price)}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: borderColor, height: 1),
                    const SizedBox(height: 12),

                    // Integrated Stepper Kuantitas
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Jumlah Unit Pesanan",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                "Subtotal: ${_formatRupiah(totalHarga)}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: subtextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: inputFill,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: _quantity > 1
                                    ? () => setState(() => _quantity--)
                                    : null,
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(999),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: Icon(
                                    Icons.remove,
                                    size: 15,
                                    color: _quantity > 1
                                        ? textColor
                                        : (Colors.black26),
                                  ),
                                ),
                              ),
                              Container(
                                constraints: const BoxConstraints(minWidth: 32),
                                alignment: Alignment.center,
                                child: Text(
                                  "$_quantity",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(() => _quantity++),
                                borderRadius: const BorderRadius.horizontal(
                                  right: Radius.circular(999),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: Icon(
                                    Icons.add,
                                    size: 15,
                                    color: textColor,
                                  ),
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

              const SizedBox(height: 14),

              // 3. DATA PIC PENGADAAN & PENGIRIMAN
              _buildSectionLabel(
                "Informasi PIC & Alamat Pengiriman",
                textColor,
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Nama Lengkap PIC Pemesan",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _picNameController,
                      maxLength: InputValidators.maxNameLength,
                      inputFormatters: InputValidators.nameFormatters,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: "Contoh: Bambang Hendrawan",
                        counterText: '',
                        hintStyle: GoogleFonts.inter(
                          fontSize: 12,
                          color: subtextColor,
                        ),
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: subtextColor,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        filled: true,
                        fillColor: inputFill,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: brandColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text(
                      "Nomor WhatsApp PIC (Ekspedisi & Koordinasi)",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _picPhoneController,
                      keyboardType: TextInputType.number,
                      maxLength: InputValidators.maxPhoneLength,
                      inputFormatters: InputValidators.phoneFormatters,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: "Contoh: 081234567890",
                        counterText: '',
                        hintStyle: GoogleFonts.inter(
                          fontSize: 12,
                          color: subtextColor,
                        ),
                        prefixIcon: Icon(
                          Icons.phone_outlined,
                          size: 18,
                          color: subtextColor,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        filled: true,
                        fillColor: inputFill,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: brandColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    AddressSelectorField(
                      controller: _addressController,
                      label: "Alamat Lengkap Pengiriman Pabrik / Workshop",
                      hint: "Masukkan nama jalan, nomor gedung, blok, kawasan industri, kota/provinsi...",
                      minLines: 2,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 4. PILIHAN REKENING PEMBAYARAN DP 50%
              _buildSectionLabel("Rekening Pembayaran DP 50%", textColor),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: BankAccountSelector(
                  description:
                      "Silakan transfer DP 50% ke rekening resmi korporat ${appState.company.name}:",
                  selectedLabel: _selectedBank,
                  onChanged: (account) =>
                      setState(() => _selectedBank = account.label),
                ),
              ),

              const SizedBox(height: 14),

              // 5. UPLOAD BUKTI TRANSFER DP 50%
              _buildSectionLabel("Bukti Transfer DP 50%", textColor),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UploadFieldCard(
                      title: "Unggah Bukti Transfer DP 50%",
                      formatHint: "Struk ATM, Screenshot m-Banking, atau Dokumen PDF (Maks. 5 MB)",
                      file: _uploadedProof,
                      isLoading: _isSubmitting,
                      loadingLabel:
                          "Mengunggah bukti transfer & menerbitkan PO...",
                      onPick: _isSubmitting
                          ? null
                          : () async {
                              final result =
                                  await FilePickerHelper.showUploadSourceSheet(
                                    context: context,
                                    title: "Unggah Bukti Transfer DP 50%",
                                    subtitle: "Pilih foto struk ATM, screenshot m-Banking, atau file PDF",
                                    brandColor: brandColor,
                                    allowedExtensions: ['pdf'],
                                    maxSizeBytes: 5 * 1024 * 1024,
                                  );
                              if (result != null) {
                                setState(() {
                                  _uploadedProof = result;
                                  _uploadedProofName = result.fileName;
                                });
                              }
                            },
                      onRemove: _isSubmitting
                          ? null
                          : () {
                              setState(() {
                                _uploadedProofName = null;
                                _uploadedProof = null;
                              });
                            },
                    ),

                    if (_uploadedProofName != null && !_isSubmitting) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            FilePickerHelper.showProofPreviewDialog(
                              context: context,
                              fileName: _uploadedProofName!,
                              amount: dp50,
                              bankAccount: _selectedBank,
                              uploadResult: _uploadedProof,
                              brandColor: brandColor,
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined, size: 14),
                          label: Text(
                            "Lihat Pratinjau Bukti",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: textColor,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),

        // Fixed Bottom Bar CTA (Zinc Industrial Monokrom)
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: borderColor, width: 1)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              "Total DP 50%",
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: subtextColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                "(Saat Pesan)",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  color: subtextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _formatRupiah(dp50),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          "Sisa 50% dilunasi pasca uji QC pabrik",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            color: subtextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () async {
                            final picName = _picNameController.text.trim();
                            final picPhone = _picPhoneController.text.trim();
                            final address = _addressController.text.trim();

                            final validationError =
                                InputValidators.validateName(
                                  picName,
                                  fieldLabel: 'Nama Lengkap PIC',
                                ) ??
                                InputValidators.validatePhone(
                                  picPhone,
                                  fieldLabel: 'Nomor WhatsApp PIC',
                                ) ??
                                InputValidators.validateAddress(
                                  address,
                                  minLength: 10,
                                  fieldLabel: 'Alamat pengiriman',
                                );
                            if (validationError != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: const Color(0xFF09090B),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  content: Text(
                                    validationError,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              );
                              return;
                            }

                            if (_uploadedProof == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: const Color(0xFF09090B),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  content: Text(
                                    "Harap unggah bukti transfer DP 50% terlebih dahulu.",
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              );
                              return;
                            }

                            setState(() => _isSubmitting = true);

                            try {
                              Uint8List? bytes = _uploadedProof!.fileBytes;
                              if (bytes == null &&
                                  _uploadedProof!.filePath != null) {
                                try {
                                  bytes = await File(_uploadedProof!.filePath!)
                                      .readAsBytes();
                                } catch (_) {}
                              }

                              String proof =
                                  _uploadedProofName ?? 'bukti_dp.jpg';
                              if (bytes != null) {
                                final name = _uploadedProof!.fileName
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

                              await appState.createStandardPO(
                                product: p,
                                quantity: _quantity,
                                deliveryAddress: address,
                                customNotes: '',
                                bankAccount: _selectedBank,
                                proofPath: proof,
                                contactPerson: picName,
                                phone: picPhone,
                                companyName: appState.companyName.isNotEmpty
                                    ? appState.companyName
                                    : 'Mitra $picName',
                                email: appState.userEmail,
                              );

                              if (mounted) {
                                setState(() => _isSubmitting = false);
                              }
                              if (context.mounted) {
                                _showSuccessDialog(context, p, dp50, picName);
                              }
                            } catch (err) {
                              if (mounted) {
                                setState(() => _isSubmitting = false);
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: const Color(0xFF991B1B),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    content: Text(
                                      "Gagal membuat pesanan: ${err.toString().replaceAll('Exception: ', '')}",
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF09090B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            "Kirim Pesanan (PO)",
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              letterSpacing: -0.2,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: textColor,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  void _showSuccessDialog(
    BuildContext context,
    ProductModel p,
    double dpAmount,
    String picName,
  ) {
    final appState = Provider.of<AppState>(context, listen: false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFF09090B),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Pesanan PO Berhasil Dibuat!",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    appState.setUserTabIndex(
                      1,
                    ); // Navigasikan langsung ke Tab Pesanan Saya
                    Navigator.pop(ctx); // Tutup dialog sukses
                    Navigator.of(context).popUntil(
                      (route) => route.isFirst,
                    ); // Kembali ke Root Main Layout
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF09090B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    "Selesai & Lihat Status Pesanan",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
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
}
