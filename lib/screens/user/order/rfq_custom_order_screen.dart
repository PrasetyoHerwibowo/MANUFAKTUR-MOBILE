import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_state.dart';
import '../../../core/models/product_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/input_validators.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../widgets/address_selector.dart';

class RfqCustomOrderScreen extends StatefulWidget {
  final ProductModel? baseProduct;

  const RfqCustomOrderScreen({super.key, this.baseProduct});

  @override
  State<RfqCustomOrderScreen> createState() => _RfqCustomOrderScreenState();
}

class _RfqCustomOrderScreenState extends State<RfqCustomOrderScreen> {
  static const String _customMachineOption = '__custom_machine__';
  static const List<String> _powerOptions = [
    'Listrik 1 Phase',
    'Listrik 3 Phase',
    'Engine Diesel/Gas',
  ];

  late final TextEditingController _customMachineNameController;
  late final TextEditingController _capacityController;
  late final TextEditingController _dimensionController;
  late final TextEditingController _notesController;
  late final TextEditingController _picNameController;
  late final TextEditingController _picPhoneController;
  late final TextEditingController _picAddressController;

  String _selectedMachineKey = _customMachineOption;
  int _quantity = 1;
  String _selectedPowerSource = _powerOptions.first;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final appState = Provider.of<AppState>(context, listen: false);
    final base = widget.baseProduct;

    if (base != null) {
      final match = appState.products.where((p) => p.id == base.id);
      if (match.isNotEmpty) {
        _selectedMachineKey = base.id;
      } else {
        _selectedMachineKey = _customMachineOption;
      }
      final powerLower = base.specifications.sumberListrik.toLowerCase();
      if (powerLower.contains('3-phase') ||
          powerLower.contains('3 phase') ||
          powerLower.contains('380')) {
        _selectedPowerSource = 'Listrik 3 Phase';
      } else if (powerLower.contains('diesel') ||
          powerLower.contains('bensin') ||
          powerLower.contains('gas')) {
        _selectedPowerSource = 'Engine Diesel/Gas';
      } else {
        _selectedPowerSource = 'Listrik 1 Phase';
      }
    } else if (appState.products.isNotEmpty) {
      _selectedMachineKey = appState.products.first.id;
    }

    _customMachineNameController = TextEditingController(
      text: (_selectedMachineKey == _customMachineOption && base != null)
          ? base.name
          : '',
    );
    _capacityController = TextEditingController(
      text: base?.specifications.kapasitas ?? '',
    );
    _dimensionController = TextEditingController(
      text: base?.specifications.dimensi ?? '',
    );
    _notesController = TextEditingController();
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
    _picAddressController = TextEditingController();
  }

  @override
  void dispose() {
    _customMachineNameController.dispose();
    _capacityController.dispose();
    _dimensionController.dispose();
    _notesController.dispose();
    _picNameController.dispose();
    _picPhoneController.dispose();
    _picAddressController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(
          message,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _handleSubmit(AppState appState) async {
    if (_isSubmitting) return;

    ProductModel? selectedProduct;
    if (_selectedMachineKey != _customMachineOption) {
      for (final p in appState.products) {
        if (p.id == _selectedMachineKey) {
          selectedProduct = p;
          break;
        }
      }
    }

    final machineName = _selectedMachineKey == _customMachineOption
        ? _customMachineNameController.text.trim()
        : (selectedProduct?.name ?? widget.baseProduct?.name ?? '');
    final capacity = _capacityController.text.trim();
    final dimension = _dimensionController.text.trim();
    final notes = _notesController.text.trim();
    final picName = _picNameController.text.trim();
    final picPhone = _picPhoneController.text.trim();
    final address = _picAddressController.text.trim();

    if (machineName.isEmpty) {
      _showError(
        'Mohon pilih jenis mesin dasar atau tuliskan nama mesin custom.',
      );
      return;
    }
    if (_selectedMachineKey == _customMachineOption) {
      final machineErr = InputValidators.validateGeneralText(
        machineName,
        required: true,
        maxLength: InputValidators.maxShortTextLength,
        fieldLabel: 'Nama mesin custom',
      );
      if (machineErr != null) {
        _showError(machineErr);
        return;
      }
    }
    final specErr =
        InputValidators.validateGeneralText(
          capacity,
          required: true,
          maxLength: InputValidators.maxShortTextLength,
          fieldLabel: 'Kapasitas produksi',
        ) ??
        InputValidators.validateGeneralText(
          dimension,
          required: false,
          maxLength: InputValidators.maxShortTextLength,
          fieldLabel: 'Ukuran / dimensi mesin',
        ) ??
        InputValidators.validateGeneralText(
          notes,
          required: false,
          maxLength: InputValidators.maxNotesLength,
          fieldLabel: 'Catatan tambahan',
        );
    if (specErr != null) {
      _showError(specErr);
      return;
    }
    final contactErr =
        InputValidators.validateName(
          picName,
          fieldLabel: 'Nama Penanggung Jawab (PIC)',
        ) ??
        InputValidators.validatePhone(
          picPhone,
          fieldLabel: 'Nomor WhatsApp PIC',
        ) ??
        InputValidators.validateAddress(
          address,
          minLength: 10,
          fieldLabel: 'Alamat pengiriman / workshop',
        );
    if (contactErr != null) {
      _showError(contactErr);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final int? machineIdInt = selectedProduct != null
          ? int.tryParse(selectedProduct.id)
          : null;

      final ok = await appState.submitRFQ(
        machineId: machineIdInt,
        machineName: machineName,
        desiredCapacity: capacity,
        desiredDimension: dimension,
        powerSource: _selectedPowerSource,
        quantity: _quantity,
        deliveryAddress: address,
        notes: notes,
        contactName: picName,
        phone: picPhone,
      );

      if (!mounted) return;
      if (!ok) {
        _showError(
          appState.lastCustomOrderError ??
              'Gagal mengirim pengajuan custom order.',
        );
        return;
      }

      final ticketNo = appState.customOrders.isNotEmpty
          ? appState.customOrders.first.rfqNumber
          : 'RFQ';
      _showSuccessRfqDialog(context, machineName, ticketNo, picName);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final products = appState.products;

    // Pastikan dropdown value selalu valid terhadap items
    final validKeys = <String>{
      ...products.map((p) => p.id),
      _customMachineOption,
    };
    final effectiveMachineKey = validKeys.contains(_selectedMachineKey)
        ? _selectedMachineKey
        : _customMachineOption;

    const cardBg = Colors.white;
    const borderColor = AppColors.border;
    const textColor = AppColors.textPrimary;
    const subtextColor = AppColors.textMuted;
    const inputFill = Color(0xFFF4F4F5);
    const brandColor = AppColors.primary;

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
            "Pengajuan Custom Order",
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
              // 1. Header Banner Ringkas
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF09090B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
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
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.precision_manufacturing_rounded,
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
                            "Pabrikasi Mesin Sesuai Kebutuhan",
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "Kirimkan spesifikasi kapasitas, dimensi, dan sumber daya yang Anda butuhkan.",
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

              const SizedBox(height: 12),

              // 2. INFO BANNER PENETAPAN HARGA OLEH ADMIN
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFC7D2FE)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFF4338CA),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Harga penawaran akan dihitung dan ditetapkan oleh Tim Admin Pabrik berdasarkan spesifikasi yang Anda kirimkan.",
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF312E81),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 3. SPESIFIKASI MESIN CUSTOM
              _buildSectionLabel("Spesifikasi Mesin Custom", textColor),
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
                    // Jenis / Mesin Dasar
                    Text(
                      "Jenis / Mesin Dasar *",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: effectiveMachineKey,
                      isExpanded: true,
                      decoration: InputDecoration(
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
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      items: [
                        ...products.map(
                          (p) => DropdownMenuItem<String>(
                            value: p.id,
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DropdownMenuItem<String>(
                          value: _customMachineOption,
                          child: Text(
                            "Custom Mesin Lainnya (Tulis Manual)",
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF4338CA),
                            ),
                          ),
                        ),
                      ],
                      onChanged: _isSubmitting
                          ? null
                          : (val) {
                              if (val == null) return;
                              setState(() {
                                _selectedMachineKey = val;
                              });
                            },
                    ),

                    if (effectiveMachineKey == _customMachineOption) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _customMachineNameController,
                        enabled: !_isSubmitting,
                        maxLength: InputValidators.maxShortTextLength,
                        inputFormatters:
                            InputValidators.shortGeneralTextFormatters,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: textColor,
                        ),
                        decoration: InputDecoration(
                          hintText: "Tuliskan jenis / nama mesin custom yang diinginkan...",
                          counterText: '',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 12,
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
                    ],

                    const SizedBox(height: 14),

                    // Jumlah Unit (Stepper)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Jumlah Unit",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            Text(
                              "Kuantitas mesin yang akan diproduksi",
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: subtextColor,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: inputFill,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.remove_rounded,
                                  size: 18,
                                ),
                                onPressed: (_isSubmitting || _quantity <= 1)
                                    ? null
                                    : () => setState(() => _quantity--),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: Text(
                                  "$_quantity Unit",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                onPressed: _isSubmitting
                                    ? null
                                    : () => setState(() => _quantity++),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Kapasitas yang Diinginkan (Wajib)
                    Text(
                      "Kapasitas yang Diinginkan *",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _capacityController,
                      enabled: !_isSubmitting,
                      maxLength: InputValidators.maxShortTextLength,
                      inputFormatters:
                          InputValidators.shortGeneralTextFormatters,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: "Contoh: 15 kg/batch atau 200 kg/jam",
                        counterText: '',
                        hintStyle: GoogleFonts.inter(
                          fontSize: 12,
                          color: subtextColor,
                        ),
                        prefixIcon: Icon(
                          Icons.speed_rounded,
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

                    const SizedBox(height: 14),

                    // Ukuran / Dimensi Mesin (Opsional)
                    Text(
                      "Ukuran / Dimensi Mesin (Opsional)",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _dimensionController,
                      enabled: !_isSubmitting,
                      maxLength: InputValidators.maxShortTextLength,
                      inputFormatters:
                          InputValidators.shortGeneralTextFormatters,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            "Contoh: P 150cm x L 80cm (menyesuaikan ruang)",
                        counterText: '',
                        hintStyle: GoogleFonts.inter(
                          fontSize: 12,
                          color: subtextColor,
                        ),
                        prefixIcon: Icon(
                          Icons.straighten_rounded,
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

                    const SizedBox(height: 14),

                    // Sumber Daya (Choice Chips)
                    Text(
                      "Sumber Daya *",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _powerOptions.map((option) {
                        final isSelected = _selectedPowerSource == option;
                        return ChoiceChip(
                          label: Text(
                            option,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : textColor,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFF09090B),
                          backgroundColor: inputFill,
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF09090B)
                                : borderColor,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          onSelected: _isSubmitting
                              ? null
                              : (selected) {
                                  if (selected) {
                                    setState(
                                      () => _selectedPowerSource = option,
                                    );
                                  }
                                },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 14),

                    // Catatan Tambahan
                    Text(
                      "Catatan Tambahan (Opsional)",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Jelaskan material khusus (SS304/SS316), panel PLC/touchscreen, finishing warna, atau fitur tambahan.",
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: subtextColor,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notesController,
                      enabled: !_isSubmitting,
                      maxLines: 4,
                      maxLength: InputValidators.maxNotesLength,
                      inputFormatters: InputValidators.generalTextFormatters,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: "Contoh: Material kontak bahan full Stainless Steel 304, panel otomatisasi digital, dan roda heavy duty...",
                        hintStyle: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: subtextColor,
                          height: 1.35,
                        ),
                        contentPadding: const EdgeInsets.all(12),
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
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 4. KONTAK PIC & ALAMAT PENGIRIMAN / WORKSHOP
              _buildSectionLabel("Kontak PIC & Alamat Pengiriman", textColor),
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
                      "Nama Penanggung Jawab (PIC) *",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _picNameController,
                      enabled: !_isSubmitting,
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
                      "Nomor WhatsApp PIC *",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _picPhoneController,
                      enabled: !_isSubmitting,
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
                      controller: _picAddressController,
                      label: "Alamat Pengiriman / Workshop *",
                      hint: "Contoh: Jl. Raya Industri No. 12, Jember, Jawa Timur",
                      minLines: 2,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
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
                        Text(
                          "Penawaran Harga Resmi",
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: subtextColor,
                          ),
                        ),
                        Text(
                          "Dihitung Admin Pabrik",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          "$_quantity Unit • $_selectedPowerSource",
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            color: subtextColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _isSubmitting
                        ? null
                        : () => _handleSubmit(appState),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF09090B),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFF71717A),
                      disabledForegroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      elevation: 0,
                    ),
                    icon: _isSubmitting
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
                        : const Icon(
                            Icons.send_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                    label: Text(
                      _isSubmitting ? "Mengirim..." : "Kirim Pengajuan",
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

  void _showSuccessRfqDialog(
    BuildContext context,
    String machineName,
    String ticketNo,
    String picName,
  ) {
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
                decoration: const BoxDecoration(
                  color: Color(0xFF09090B),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "Pengajuan Custom Order Terkirim!",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                ),
                child: Text(
                  "NO. RFQ: $ticketNo",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: const Color(0xFF6D28D9),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Pengajuan custom order untuk $machineName atas nama $picName telah tercatat. Tim Admin Pabrik akan menghitung dan mengirimkan penawaran harga resmi.",
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.read<AppState>().setUserTabIndex(1);
                    Navigator.pop(context);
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
                  icon: const Icon(
                    Icons.list_alt_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    "Pantau di Daftar Custom RFQ",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    WhatsappLauncher.open(
                      context,
                      context.read<AppState>().company.contactNumber,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                  label: Text(
                    "Diskusi via WhatsApp Admin",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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
