/// Rekening bank resmi perusahaan tujuan pembayaran customer.
class BankAccountInfo {
  /// Kode singkat, contoh: `BCA`, `MANDIRI`.
  final String code;

  /// Nama singkat untuk label pilihan, contoh: `BCA Corporate`.
  final String shortName;

  /// Nama lengkap bank, contoh: `Bank BCA Corporate`.
  final String bankName;
  final String accountNumber;
  final String holder;

  const BankAccountInfo({
    required this.code,
    required this.shortName,
    required this.bankName,
    required this.accountNumber,
    required this.holder,
  });

  /// Label yang dikirim ke backend sebagai `bank_method`, contoh: `BCA Corporate (088-2930-112)`.
  String get label => '$shortName ($accountNumber)';

  /// Nomor rekening tanpa tanda hubung (untuk disalin).
  String get rawNumber => accountNumber.replaceAll(RegExp(r'[^0-9]'), '');

  factory BankAccountInfo.fromJson(Map<String, dynamic> json) {
    final bank = (json['bank'] ?? json['bank_name'] ?? '').toString();
    final short = (json['short_name'] ?? bank).toString();
    return BankAccountInfo(
      code: (json['code'] ?? short.split(' ').first).toString().toUpperCase(),
      shortName: short,
      bankName: (json['bank_name'] ?? (bank.toLowerCase().startsWith('bank') ? bank : 'Bank $bank')).toString(),
      accountNumber: (json['account'] ?? json['account_number'] ?? '').toString(),
      holder: (json['holder'] ?? json['account_holder'] ?? 'PT Manufactur Dynamic Indonesia').toString(),
    );
  }
}

/// Profil perusahaan yang disinkronkan dari backend (dashboard admin).
/// Nomor telepon mengikuti nomor telepon akun admin (`/admin/akun`).
class CompanyInfo {
  final String name;
  final String address;
  final String city;
  final String phone;
  final String whatsapp;
  final String email;
  final List<BankAccountInfo> bankAccounts;

  const CompanyInfo({
    required this.name,
    required this.address,
    required this.city,
    this.phone = '',
    this.whatsapp = '',
    this.email = '',
    this.bankAccounts = defaultBankAccounts,
  });

  static const List<BankAccountInfo> defaultBankAccounts = [
    BankAccountInfo(
      code: 'BCA',
      shortName: 'BCA Corporate',
      bankName: 'Bank BCA Corporate',
      accountNumber: '088-2930-112',
      holder: 'PT Manufactur Dynamic Indonesia',
    ),
    BankAccountInfo(
      code: 'MANDIRI',
      shortName: 'Mandiri',
      bankName: 'Bank Mandiri',
      accountNumber: '137-009-881-221',
      holder: 'PT Manufactur Dynamic Indonesia',
    ),
  ];

  /// Nilai awal sebelum data backend berhasil dimuat.
  static const CompanyInfo fallback = CompanyInfo(
    name: 'PT Manufactur Dynamic Indonesia',
    address: 'Kali Oktak, Karangrejo, Sumbersari / Perum Jember Permai 2',
    city: 'Kabupaten Jember, Jawa Timur',
    email: 'info@manufacturdynamic.co.id',
  );

  String get fullAddress => [address, city].where((e) => e.trim().isNotEmpty).join(', ');

  /// Nomor yang dipakai untuk WhatsApp (WhatsApp bila ada, jika tidak telepon admin).
  String get contactNumber => whatsapp.trim().isNotEmpty ? whatsapp : phone;

  factory CompanyInfo.fromJson(Map<String, dynamic> json) {
    final banks = <BankAccountInfo>[];
    final rawBanks = json['bank_accounts'];
    if (rawBanks is List) {
      for (final b in rawBanks) {
        if (b is Map) banks.add(BankAccountInfo.fromJson(Map<String, dynamic>.from(b)));
      }
    }
    return CompanyInfo(
      name: (json['name'] ?? fallback.name).toString(),
      address: (json['address'] ?? fallback.address).toString(),
      city: (json['city'] ?? fallback.city).toString(),
      phone: (json['phone'] ?? '').toString(),
      whatsapp: (json['whatsapp'] ?? '').toString(),
      email: (json['email'] ?? fallback.email).toString(),
      bankAccounts: banks.isNotEmpty ? banks : defaultBankAccounts,
    );
  }
}

/// Alamat tersimpan milik customer (untuk pengisian otomatis form alamat).
class SavedAddress {
  final String id;
  final String label;
  final String address;
  final bool isDefault;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    this.isDefault = false,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: (json['id'] ?? '').toString(),
        label: (json['label'] ?? 'Alamat').toString(),
        address: (json['address'] ?? '').toString(),
        isDefault: json['is_default'] == true || json['is_default'] == 1,
      );
}
