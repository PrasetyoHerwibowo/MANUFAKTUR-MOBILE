import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/input_validators.dart';
import '../../../providers/app_state.dart';

class CompleteProfileScreen extends StatefulWidget {
  final String email;
  final String? initialName;

  const CompleteProfileScreen({
    super.key,
    required this.email,
    this.initialName,
  });

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  late final TextEditingController _nameController;
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final rawName = (widget.initialName ?? '').trim();
    final sanitizedName = rawName
        .replaceAll(RegExp(r'[^A-Za-z\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    _nameController = TextEditingController(
      text: sanitizedName.length > 150
          ? sanitizedName.substring(0, 150)
          : sanitizedName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(AppState appState) async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    final nameErr = InputValidators.validateName(name);
    if (nameErr != null) {
      _showError(nameErr);
      return;
    }

    final phoneErr = InputValidators.validatePhone(
      phone,
      required: true,
      fieldLabel: 'Nomor telepon / WhatsApp',
    );
    if (phoneErr != null) {
      _showError(phoneErr);
      return;
    }

    final addressErr = InputValidators.validateAddress(
      address,
      minLength: 10,
    );
    if (addressErr != null) {
      _showError(addressErr);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final res = await appState.completeOAuthProfile(
        name: name,
        phone: phone,
        address: address,
      );

      if (!mounted) return;
      setState(() => _isSaving = false);

      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message'] ?? 'Profil berhasil dilengkapi! Selamat datang.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        _showError(res['message'] ?? 'Gagal menyimpan data profil.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showError('Terjadi kesalahan: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context, listen: false);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: true,
          title: Text(
            'Lengkapi Profil Akun',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.35),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: AppColors.success,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Email Terverifikasi!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Langkah terakhir: lengkapi Nama Lengkap, Nomor Telepon, dan Alamat Lengkap Anda untuk mulai memesan mesin.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.email,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Nama Lengkap'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameController,
                        maxLength: InputValidators.maxNameLength,
                        inputFormatters: InputValidators.nameFormatters,
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDecoration(
                          hint: 'Masukkan nama lengkap Anda',
                          icon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildLabel('Nomor Telepon / WhatsApp'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.number,
                        maxLength: 20,
                        inputFormatters: InputValidators.phoneFormatters,
                        decoration: _inputDecoration(
                          hint: '081234567890',
                          icon: Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildLabel('Alamat Lengkap'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _addressController,
                        maxLines: 3,
                        maxLength: InputValidators.maxAddressLength,
                        inputFormatters: InputValidators.addressFormatters,
                        decoration: _inputDecoration(
                          hint: 'Jalan, kelurahan, kecamatan, kota/kabupaten, provinsi',
                          icon: Icons.location_on_outlined,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isSaving
                              ? null
                              : () => _handleSave(appState),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'Simpan & Masuk ke Aplikasi',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 12.5,
        color: AppColors.textMuted,
      ),
      prefixIcon: Icon(icon, size: 19, color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.surfaceVariant,
      counterStyle: GoogleFonts.plusJakartaSans(
        fontSize: 10.5,
        color: AppColors.textMuted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}
