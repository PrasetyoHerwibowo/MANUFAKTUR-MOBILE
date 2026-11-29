import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/input_validators.dart';

/// Hasil pengisian form "Tambah Alamat Baru".
class NewAddressInput {
  final String address;
  final String label;

  /// Untuk sheet dengan opsi simpan: apakah alamat disimpan ke akun.
  /// Untuk sheet profil: apakah dijadikan alamat utama.
  final bool checked;

  const NewAddressInput({
    required this.address,
    required this.label,
    required this.checked,
  });
}

/// Bottom sheet "Tambah Alamat Baru" yang dipakai bersama di seluruh aplikasi.
///
/// Controller teks dimiliki oleh [State] sehingga di-dispose setelah animasi
/// penutupan sheet selesai (menghindari error `_dependents.isEmpty`).
class AddAddressSheet extends StatefulWidget {
  final String checkboxLabel;
  final bool checkboxInitial;
  final String submitLabel;

  const AddAddressSheet({
    super.key,
    this.checkboxLabel = 'Simpan ke daftar alamat saya',
    this.checkboxInitial = true,
    this.submitLabel = 'Gunakan Alamat Ini',
  });

  /// Tampilkan sheet. Mengembalikan input customer, atau `null` bila dibatalkan.
  static Future<NewAddressInput?> show(
    BuildContext context, {
    String checkboxLabel = 'Simpan ke daftar alamat saya',
    bool checkboxInitial = true,
    String submitLabel = 'Gunakan Alamat Ini',
  }) {
    return showModalBottomSheet<NewAddressInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddAddressSheet(
        checkboxLabel: checkboxLabel,
        checkboxInitial: checkboxInitial,
        submitLabel: submitLabel,
      ),
    );
  }

  @override
  State<AddAddressSheet> createState() => _AddAddressSheetState();
}

class _AddAddressSheetState extends State<AddAddressSheet> {
  final TextEditingController _labelCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  late bool _checked = widget.checkboxInitial;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final address = _addressCtrl.text.trim();
    final addressError = InputValidators.validateAddress(
      address,
      minLength: 10,
    );
    if (addressError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(addressError), backgroundColor: AppColors.error),
      );
      return;
    }
    final label = _labelCtrl.text.trim();
    final labelError = InputValidators.validateGeneralText(
      label,
      required: false,
      maxLength: 60,
      fieldLabel: 'Nama alamat',
    );
    if (labelError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(labelError), backgroundColor: AppColors.error),
      );
      return;
    }
    Navigator.pop(
      context,
      NewAddressInput(
        address: address,
        label: label.isEmpty ? 'Alamat Baru' : label,
        checked: _checked,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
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
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Tambah Alamat Baru',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _labelCtrl,
            maxLength: 60,
            inputFormatters: InputValidators.shortGeneralTextFormatters,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Nama alamat (opsional)',
              hintText: 'Contoh: Pabrik Cabang, Gudang',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addressCtrl,
            minLines: 3,
            maxLines: 5,
            maxLength: InputValidators.maxAddressLength,
            inputFormatters: InputValidators.addressFormatters,
            decoration: const InputDecoration(
              labelText: 'Alamat lengkap',
              hintText: 'Jalan, kelurahan, kecamatan, kota/kabupaten, provinsi',
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _checked,
            onChanged: (v) => setState(() => _checked = v ?? false),
            title: Text(
              widget.checkboxLabel,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: _submit,
              child: Text(widget.submitLabel),
            ),
          ),
        ],
      ),
    );
  }
}
