import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/input_validators.dart';
import '../providers/app_state.dart';
import 'add_address_sheet.dart';

/// Isian "Alamat Lengkap" yang otomatis terisi alamat milik customer.
///
/// - Saat pertama tampil, [controller] diisi alamat utama customer bila masih kosong.
/// - Customer dapat memilih alamat tersimpan lain lewat chip, atau menekan
///   "Tambah Alamat Baru" untuk mengetik alamat baru (opsional disimpan ke akun).
/// - Teks tetap dapat diedit langsung pada kolom isian.
class AddressSelectorField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final int minLines;
  final ValueChanged<String>? onChanged;

  const AddressSelectorField({
    super.key,
    required this.controller,
    this.label = 'Alamat Lengkap',
    this.hint = 'Tuliskan alamat lengkap (jalan, kelurahan, kecamatan, kota)',
    this.minLines = 2,
    this.onChanged,
  });

  @override
  State<AddressSelectorField> createState() => _AddressSelectorFieldState();
}

class _AddressSelectorFieldState extends State<AddressSelectorField> {
  bool _autoFilled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoFill());
  }

  void _autoFill() {
    if (!mounted || _autoFilled) return;
    final appState = context.read<AppState>();
    if (widget.controller.text.trim().isEmpty && appState.defaultAddress.isNotEmpty) {
      widget.controller.text = appState.defaultAddress;
      widget.onChanged?.call(widget.controller.text);
      _autoFilled = true;
      setState(() {});
    }
  }

  void _select(String address) {
    widget.controller.text = address;
    widget.onChanged?.call(address);
    setState(() {});
  }

  Future<void> _addNewAddress() async {
    final appState = context.read<AppState>();
    final input = await AddAddressSheet.show(context);
    if (input == null || !mounted) return;

    _select(input.address);
    if (input.checked) {
      final saved = await appState.addAddress(
        address: input.address,
        label: input.label,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved != null ? 'Alamat baru disimpan ke akun Anda.' : 'Alamat dipakai untuk transaksi ini (belum tersimpan ke akun).'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final addresses = appState.addresses;
    // Isi otomatis ketika data alamat baru selesai dimuat.
    if (!_autoFilled && widget.controller.text.trim().isEmpty && appState.defaultAddress.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoFill());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: widget.controller,
          minLines: widget.minLines,
          maxLines: 5,
          maxLength: InputValidators.maxAddressLength,
          inputFormatters: InputValidators.addressFormatters,
          onChanged: widget.onChanged,
          style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final a in addresses)
              ChoiceChip(
                label: Text(
                  a.label.isEmpty ? 'Alamat' : a.label,
                  style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                avatar: Icon(a.isDefault ? Icons.home_rounded : Icons.place_outlined, size: 16),
                selected: widget.controller.text.trim() == a.address.trim(),
                onSelected: (_) => _select(a.address),
              ),
            ActionChip(
              avatar: const Icon(Icons.add_location_alt_outlined, size: 16),
              label: Text(
                'Tambah Alamat Baru',
                style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              onPressed: _addNewAddress,
            ),
          ],
        ),
      ],
    );
  }
}
