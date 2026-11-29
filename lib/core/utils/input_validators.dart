import 'package:flutter/services.dart';

/// Validator & TextInputFormatter terpusat untuk form aplikasi mobile.
class InputValidators {
  InputValidators._();

  static const int maxNameLength = 150;
  static const int maxEmailLength = 150;
  static const int minPhoneLength = 8;
  static const int maxPhoneLength = 20;
  static const int maxAddressLength = 255;
  static const int maxShortTextLength = 150;
  static const int maxNotesLength = 1000;

  static final RegExp _nameAllowed = RegExp(r'[a-zA-Z\s]');
  static final RegExp _nameFull = RegExp(r'^[a-zA-Z\s]+$');
  static final RegExp _emailAllowed = RegExp(r'[a-zA-Z0-9@._\-]');
  static final RegExp _emailFull = RegExp(
    r'^[a-zA-Z0-9._\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _addressAllowed = RegExp(r'[a-zA-Z0-9\s.,/()\-]');
  static final RegExp _addressFull = RegExp(r'^[a-zA-Z0-9\s.,/()\-]+$');
  static final RegExp _generalTextAllowed = RegExp(
    r"[a-zA-Z0-9\s.,/():;!?'\-%]",
  );
  static final RegExp _forbiddenSymbols = RegExp(r'[<>\[\]{}~^|$\\@#=*]');

  static List<TextInputFormatter> get nameFormatters => [
    FilteringTextInputFormatter.allow(_nameAllowed),
    LengthLimitingTextInputFormatter(maxNameLength),
  ];

  static List<TextInputFormatter> get emailFormatters => [
    FilteringTextInputFormatter.allow(_emailAllowed),
    LengthLimitingTextInputFormatter(maxEmailLength),
  ];

  static List<TextInputFormatter> get phoneFormatters => [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(maxPhoneLength),
  ];

  static List<TextInputFormatter> get addressFormatters => [
    FilteringTextInputFormatter.allow(_addressAllowed),
    LengthLimitingTextInputFormatter(maxAddressLength),
  ];

  static List<TextInputFormatter> get generalTextFormatters => [
    FilteringTextInputFormatter.allow(_generalTextAllowed),
    LengthLimitingTextInputFormatter(maxNotesLength),
  ];

  static List<TextInputFormatter> get shortGeneralTextFormatters => [
    FilteringTextInputFormatter.allow(_generalTextAllowed),
    LengthLimitingTextInputFormatter(maxShortTextLength),
  ];

  static String? validateName(
    String? value, {
    String fieldLabel = 'Nama lengkap',
  }) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return '$fieldLabel wajib diisi.';
    }
    if (v.length > maxNameLength) {
      return '$fieldLabel maksimal $maxNameLength karakter.';
    }
    if (!_nameFull.hasMatch(v)) {
      return '$fieldLabel hanya boleh berisi huruf dan spasi.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (!_emailFull.hasMatch(v)) {
      return 'Format email tidak valid. Contoh: nama@email.com';
    }
    return null;
  }

  static String? validatePhone(
    String? value, {
    bool required = true,
    String fieldLabel = 'Nomor telepon',
  }) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return required ? '$fieldLabel wajib diisi.' : null;
    }
    if (!_digitsOnly.hasMatch(v)) {
      return '$fieldLabel hanya boleh berisi angka tanpa spasi atau simbol (+, -).';
    }
    if (v.length < minPhoneLength || v.length > maxPhoneLength) {
      return '$fieldLabel harus terdiri dari $minPhoneLength hingga $maxPhoneLength digit angka.';
    }
    return null;
  }

  static String? validateAddress(
    String? value, {
    bool required = true,
    int minLength = 10,
    String fieldLabel = 'Alamat lengkap',
  }) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return required ? '$fieldLabel wajib diisi.' : null;
    }
    if (v.length < minLength) {
      return '$fieldLabel minimal $minLength karakter.';
    }
    if (v.length > maxAddressLength) {
      return '$fieldLabel maksimal $maxAddressLength karakter.';
    }
    if (!_addressFull.hasMatch(v)) {
      return '$fieldLabel hanya boleh berisi huruf, angka, spasi, dan tanda baca standar (., / ( ) -).';
    }
    return null;
  }

  static String? validateGeneralText(
    String? value, {
    bool required = false,
    int maxLength = maxNotesLength,
    String fieldLabel = 'Catatan',
  }) {
    final v = (value ?? '').trim();
    if (v.isEmpty) {
      return required ? '$fieldLabel wajib diisi.' : null;
    }
    if (v.length > maxLength) {
      return '$fieldLabel maksimal $maxLength karakter.';
    }
    if (_forbiddenSymbols.hasMatch(v)) {
      return '$fieldLabel tidak boleh mengandung simbol khusus.';
    }
    return null;
  }
}
