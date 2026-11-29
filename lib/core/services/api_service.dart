import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/product_model.dart';

class ApiService {
  // Candidate URLs in priority order
  static final List<String> candidateBaseUrls = [
    'http://127.0.0.1:8000/api', // Fast via ADB reverse on physical Android or Windows/Web
    'http://192.168.1.4:8000/api', // Active Wi-Fi network (Physical Android)
    'http://192.168.1.5:8000/api', // Secondary Wi-Fi fallback
    'http://10.0.2.2:8000/api', // Android Emulator
    'http://localhost/MANUFAKTUR/public/api',
  ];

  static String baseUrl = 'http://127.0.0.1:8000/api';
  static String? authToken;
  static bool _baseUrlVerified = false;
  // Persistent HTTP client (Keep-Alive) agar tidak buka-tutup koneksi TCP di setiap request
  static final http.Client _client = http.Client();

  static void setBaseUrl(String url) {
    baseUrl = url;
    _baseUrlVerified = true;
  }

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (authToken != null) 'Authorization': 'Bearer $authToken',
  };

  /// Helper untuk mengirim POST request dengan auto-fallback jika koneksi pertama gagal
  static Future<http.Response> _postRequest(
    String endpoint,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final payload = jsonEncode(body);
    // Jika baseUrl sudah terverifikasi sebelumnya, langsung pakai baseUrl agar tidak
    // membuang waktu ratusan detik mencoba IP LAN mati.
    final List<String> urlsToTry = _baseUrlVerified
        ? [baseUrl]
        : [
            baseUrl,
            for (final u in candidateBaseUrls)
              if (u != baseUrl) u,
          ];

    Exception? lastException;
    for (int i = 0; i < urlsToTry.length; i++) {
      final base = urlsToTry[i];
      final attemptTimeout = (i == 0 || _baseUrlVerified)
          ? timeout
          : const Duration(seconds: 5);
      try {
        final uri = Uri.parse('$base$endpoint');
        final res = await _client
            .post(uri, headers: _headers, body: payload)
            .timeout(attemptTimeout);
        baseUrl = base;
        _baseUrlVerified = true;
        return res;
      } catch (e) {
        lastException = e is Exception ? e : Exception(e.toString());
        debugPrint('ApiService POST connection failed on $base$endpoint: $e');
      }
    }
    throw lastException ??
        Exception('Semua jalur koneksi backend gagal dihubungi.');
  }

  /// Helper untuk mengirim GET request dengan auto-fallback jika koneksi pertama gagal
  static Future<http.Response> _getRequest(
    String endpoint, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final List<String> urlsToTry = _baseUrlVerified
        ? [baseUrl]
        : [
            baseUrl,
            for (final u in candidateBaseUrls)
              if (u != baseUrl) u,
          ];

    Exception? lastException;
    for (int i = 0; i < urlsToTry.length; i++) {
      final base = urlsToTry[i];
      final attemptTimeout = (i == 0 || _baseUrlVerified)
          ? timeout
          : const Duration(seconds: 4);
      try {
        final uri = Uri.parse('$base$endpoint');
        final res = await _client
            .get(uri, headers: _headers)
            .timeout(attemptTimeout);
        baseUrl = base;
        _baseUrlVerified = true;
        return res;
      } catch (e) {
        lastException = e is Exception ? e : Exception(e.toString());
        debugPrint('ApiService GET connection failed on $base$endpoint: $e');
      }
    }
    throw lastException ??
        Exception('Semua jalur koneksi backend gagal dihubungi.');
  }

  // ==========================================
  // 1. AUTENTIKASI, AKTIVASI & SANCTUM
  // ==========================================

  /// Login Akun (Terproteksi cek aktivasi akun & hash password)
  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    try {
      final response = await _postRequest('/login', {
        'email': email.trim(),
        'password': password,
      });

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        authToken = data['token'];
        return {
          'success': true,
          'token': data['token'],
          'user': data['user'],
          'message': data['message'] ?? 'Login berhasil',
        };
      } else if (response.statusCode == 403 &&
          data['needs_activation'] == true) {
        return {
          'success': false,
          'needs_activation': true,
          'email': data['email'] ?? email,
          'message': data['message'] ?? 'Akun Anda belum diaktivasi. Silakan masukkan kode verifikasi 10 digit.',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Email atau kata sandi tidak valid.',
        };
      }
    } catch (e) {
      debugPrint('ApiService login exception: $e');
      return {
        'success': false,
        'message': 'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      };
    }
  }

  /// Registrasi Akun Baru (Memicu pengiriman 10 digit kode acak ke email aktif)
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? company,
    String? phone,
    String? address,
  }) async {
    try {
      final response = await _postRequest('/register', {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'company': company,
        'phone': phone,
        if (address != null && address.trim().isNotEmpty)
          'address': address.trim(),
      }, timeout: const Duration(seconds: 30));

      final data = jsonDecode(response.body);

      if (response.statusCode == 201 ||
          (response.statusCode == 200 && data['success'] == true)) {
        return {
          'success': true,
          'needs_activation': true,
          'email': data['email'] ?? email,
          'message':
              data['message'] ??
              'Pendaftaran berhasil. Silakan periksa email Anda.',
        };
      } else {
        return {
          'success': false,
          'message':
              data['message'] ??
              'Pendaftaran gagal. Periksa kembali kelengkapan data.',
          'errors': data['errors'],
        };
      }
    } catch (e) {
      debugPrint('ApiService register exception: $e');
      return {'success': false, 'message': 'Koneksi ke server gagal: $e'};
    }
  }

  /// Verifikasi Aktivasi Akun dengan 10 Digit Kode Acak dari Email
  static Future<Map<String, dynamic>> verifyActivation({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _postRequest('/auth/verify-activation', {
        'email': email.trim(),
        'code': code.trim().toUpperCase(),
      });

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        authToken = data['token'];
        return {
          'success': true,
          'token': data['token'],
          'user': data['user'],
          'needs_profile_completion': data['needs_profile_completion'] == true,
          'message': data['message'] ?? 'Akun berhasil diaktivasi!',
        };
      } else {
        return {
          'success': false,
          'message':
              data['message'] ??
              'Kode verifikasi tidak cocok atau kadaluwarsa.',
        };
      }
    } catch (e) {
      debugPrint('ApiService verifyActivation exception: $e');
      return {'success': false, 'message': 'Gagal melakukan verifikasi: $e'};
    }
  }

  /// Memulai alur Google OAuth 2.0 resmi via browser/Custom Tabs
  static Future<Map<String, dynamic>> initGoogleOAuth() async {
    try {
      final response = await _postRequest('/auth/google/init', {});
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return {
          'success': true,
          'auth_url': data['auth_url'],
          'state': data['state'],
        };
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memulai autentikasi Google.',
      };
    } catch (e) {
      debugPrint('ApiService initGoogleOAuth exception: $e');
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server untuk Google OAuth: $e',
      };
    }
  }

  /// Polling status hasil callback Google OAuth 2.0 berdasarkan state
  static Future<Map<String, dynamic>> pollGoogleOAuthStatus(
    String state,
  ) async {
    try {
      final response = await _getRequest(
        '/auth/google/status/$state',
        timeout: const Duration(seconds: 10),
      );
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) {
        if (data['token'] != null) {
          authToken = data['token'].toString();
        }
        return data;
      }
      return {'success': false, 'status': 'failed', 'message': 'Respon server tidak valid.'};
    } catch (e) {
      debugPrint('ApiService pollGoogleOAuthStatus exception: $e');
      return {'success': true, 'status': 'pending'};
    }
  }

  /// Melengkapi profil (Nama Lengkap, No. Telepon, Alamat Lengkap) setelah aktivasi OAuth Google
  static Future<Map<String, dynamic>> completeOAuthProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    try {
      final response = await _postRequest('/auth/complete-profile', {
        'name': name.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
      });
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return {
          'success': true,
          'user': data['user'],
          'message': data['message'] ?? 'Profil berhasil dilengkapi!',
        };
      }
      String errMsg = data['message'] ?? 'Gagal menyimpan data profil.';
      if (data['errors'] != null && data['errors'] is Map) {
        final errorsMap = data['errors'] as Map;
        if (errorsMap.isNotEmpty) {
          final firstError = errorsMap.values.first;
          if (firstError is List && firstError.isNotEmpty) {
            errMsg = firstError.first.toString();
          }
        }
      }
      return {'success': false, 'message': errMsg};
    } catch (e) {
      debugPrint('ApiService completeOAuthProfile exception: $e');
      return {'success': false, 'message': 'Gagal menghubungi server: $e'};
    }
  }

  /// Kirim Ulang 10 Digit Kode Aktivasi ke Email
  static Future<Map<String, dynamic>> resendActivationCode(String email) async {
    try {
      final response = await _postRequest('/auth/resend-code', {
        'email': email.trim(),
      }, timeout: const Duration(seconds: 25));

      final data = jsonDecode(response.body);
      return {
        'success': data['success'] == true,
        'message':
            data['message'] ?? 'Kode baru telah dikirimkan ke email Anda.',
      };
    } catch (e) {
      debugPrint('ApiService resendActivationCode exception: $e');
      return {'success': false, 'message': 'Gagal mengirim ulang kode: $e'};
    }
  }

  /// Permintaan Reset Password (Kirim 10 digit kode acak ke email)
  static Future<Map<String, dynamic>> forgotPassword(String email) async {
    try {
      final response = await _postRequest('/auth/forgot-password', {
        'email': email.trim(),
      }, timeout: const Duration(seconds: 25));

      final data = jsonDecode(response.body);
      return {
        'success':
            (response.statusCode == 200 || response.statusCode == 201) &&
            data['success'] == true,
        'message':
            data['message'] ?? 'Kode pemulihan telah dikirimkan ke email Anda.',
      };
    } catch (e) {
      debugPrint('ApiService forgotPassword exception: $e');
      return {
        'success': false,
        'message': 'Gagal memproses permintaan reset password: $e',
      };
    }
  }

  /// Verifikasi 10 Digit Kode Reset Password dari Email
  static Future<Map<String, dynamic>> verifyResetCode({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _postRequest('/auth/verify-reset-code', {
        'email': email.trim(),
        'code': code.trim().toUpperCase(),
      });

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ?? 'Kode verifikasi valid.',
      };
    } catch (e) {
      debugPrint('ApiService verifyResetCode exception: $e');
      return {'success': false, 'message': 'Gagal memverifikasi kode: $e'};
    }
  }

  /// Reset Password Baru dengan 10 Digit Kode
  static Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await _postRequest('/auth/reset-password', {
        'email': email.trim(),
        'code': code.trim().toUpperCase(),
        'password': newPassword,
        'password_confirmation': passwordConfirmation,
      }, timeout: const Duration(seconds: 25));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ?? 'Kata sandi berhasil diperbarui.',
      };
    } catch (e) {
      debugPrint('ApiService resetPassword exception: $e');
      return {'success': false, 'message': 'Gagal memperbarui kata sandi: $e'};
    }
  }

  /// Autentikasi Google OAuth (Registrasi / Login Langsung)
  static Future<Map<String, dynamic>> googleAuth({
    required String email,
    required String name,
    String? googleId,
    String? avatar,
    String? phone,
    String? company,
  }) async {
    try {
      final response = await _postRequest('/auth/google', {
        'email': email.trim(),
        'name': name.trim(),
        'google_id': googleId,
        'avatar': avatar,
        'phone': phone,
        'company': company,
      });

      final data = jsonDecode(response.body);

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['success'] == true) {
        authToken = data['token'];
        return {
          'success': true,
          'token': data['token'],
          'user': data['user'],
          'message': data['message'] ?? 'Autentikasi Google berhasil!',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Gagal masuk menggunakan akun Google.',
        };
      }
    } catch (e) {
      debugPrint('ApiService googleAuth exception: $e');
      return {
        'success': false,
        'message': 'Gagal menghubungkan akun Google: $e',
      };
    }
  }

  /// Logout Akun
  static Future<void> logout() async {
    try {
      if (authToken != null) {
        await _postRequest('/logout', {}, timeout: const Duration(seconds: 5));
      }
    } catch (e) {
      debugPrint('ApiService logout fallback: $e');
    } finally {
      authToken = null;
    }
  }

  /// Cek data pengguna yang sedang aktif
  static Future<Map<String, dynamic>?> getMe() async {
    try {
      if (authToken == null) return null;
      final response = await _getRequest(
        '/me',
        timeout: const Duration(seconds: 8),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (e) {
      debugPrint('ApiService getMe exception: $e');
    }
    return null;
  }

  // ==========================================
  // 1B. PROFIL PERUSAHAAN & ALAMAT CUSTOMER
  // ==========================================

  /// Profil perusahaan (nama, alamat, nomor telepon admin, rekening) dari backend.
  static Future<Map<String, dynamic>?> fetchCompanyInfo() async {
    try {
      final response = await _getRequest(
        '/company-info',
        timeout: const Duration(seconds: 10),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is Map) {
          return Map<String, dynamic>.from(body['data'] as Map);
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchCompanyInfo error: $e');
    }
    return null;
  }

  /// Daftar alamat tersimpan milik customer.
  static Future<List<Map<String, dynamic>>?> fetchAddresses({
    String? email,
  }) async {
    try {
      final query = (email != null && email.isNotEmpty)
          ? '?email=${Uri.encodeQueryComponent(email)}'
          : '';
      final response = await _getRequest(
        '/addresses$query',
        timeout: const Duration(seconds: 10),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchAddresses error: $e');
    }
    return null;
  }

  /// Tambah alamat baru customer. Mengembalikan response backend (`success`, `data`, `message`).
  static Future<Map<String, dynamic>?> addAddress({
    required String address,
    String? label,
    bool isDefault = false,
    String? email,
  }) async {
    try {
      final response = await _postRequest('/addresses', {
        'address': address.trim(),
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        'is_default': isDefault,
        if (email != null && email.isNotEmpty) 'email': email,
      }, timeout: const Duration(seconds: 15));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (e) {
      debugPrint('ApiService addAddress error: $e');
    }
    return null;
  }

  // ==========================================
  // 2. KATALOG PRODUK MESIN (PUBLIC)
  // ==========================================

  /// Mengambil daftar mesin yang tersedia dari backend Laravel
  static Future<List<ProductModel>?> fetchMachines() async {
    try {
      final response = await _getRequest(
        '/machines',
        timeout: const Duration(seconds: 15),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          final List rawList = body['data'];
          return rawList.map((item) => ProductModel.fromJson(item)).toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchMachines fallback to mock: $e');
    }
    return null;
  }

  // ==========================================
  // 3. PURCHASE ORDERS & SERVIS (PROTECTED)
  // ==========================================

  static Future<List<Map<String, dynamic>>?> fetchOrders() async {
    try {
      final response = await _getRequest(
        '/orders',
        timeout: const Duration(seconds: 15),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          final List rawList = body['data'];
          return rawList.map((e) => e as Map<String, dynamic>).toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchOrders error: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>?> createOrder({
    required dynamic machineId,
    required int quantity,
    required String deliveryAddress,
    String? customNotes,
    String? bankMethod,
    String? dpProof,
    String? modelCode,
    String? productName,
    double? unitPrice,
    String? contactName,
    String? phone,
    String? companyName,
    String? email,
  }) async {
    try {
      final response = await _postRequest('/orders', {
        'machine_id': machineId,
        if (modelCode != null && modelCode.isNotEmpty) 'model_code': modelCode,
        if (productName != null && productName.isNotEmpty)
          'product_name': productName,
        if (unitPrice != null && unitPrice > 0) 'unit_price': unitPrice,
        'quantity': quantity,
        'delivery_address': deliveryAddress,
        if (customNotes != null && customNotes.isNotEmpty)
          'custom_notes': customNotes,
        if (bankMethod != null && bankMethod.isNotEmpty)
          'bank_method': bankMethod,
        if (dpProof != null && dpProof.isNotEmpty) 'dp_proof': dpProof,
        if (contactName != null && contactName.isNotEmpty)
          'contact_name': contactName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (companyName != null && companyName.isNotEmpty)
          'company_name': companyName,
        if (email != null && email.isNotEmpty) 'email': email,
      }, timeout: const Duration(seconds: 35));

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return decoded is Map<String, dynamic>
            ? decoded
            : {'success': true, 'data': decoded};
      } else {
        debugPrint(
          'createOrder server responded with status ${response.statusCode}: ${response.body}',
        );
        return decoded is Map<String, dynamic> ? decoded : null;
      }
    } catch (e) {
      debugPrint('ApiService createOrder error: $e');
    }
    return null;
  }

  static Future<bool> uploadDpProof(
    String orderId,
    String proof, {
    String? bankMethod,
  }) async {
    try {
      final payload = <String, dynamic>{'proof': proof};
      if (bankMethod != null && bankMethod.isNotEmpty) {
        payload['bank_method'] = bankMethod;
      }
      final response = await _postRequest(
        '/orders/$orderId/pay-dp',
        payload,
        timeout: const Duration(seconds: 35),
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('ApiService uploadDpProof error: $e');
      return false;
    }
  }

  static Future<bool> uploadPelunasanProof(
    String orderId,
    String proof, {
    String? bankMethod,
  }) async {
    try {
      final payload = <String, dynamic>{'proof': proof};
      if (bankMethod != null && bankMethod.isNotEmpty) {
        payload['bank_method'] = bankMethod;
      }
      final response = await _postRequest(
        '/orders/$orderId/pay-pelunasan',
        payload,
        timeout: const Duration(seconds: 35),
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('ApiService uploadPelunasanProof error: $e');
      return false;
    }
  }

  /// Konfirmasi Unit Terpasang oleh Customer (Tahap 6 -> Tahap 7)
  static Future<Map<String, dynamic>?> confirmInstallation(
    String orderId,
  ) async {
    try {
      final response = await _postRequest(
        '/orders/$orderId/confirm-installation',
        {},
        timeout: const Duration(seconds: 25),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded['success'] == true) {
        return decoded;
      } else {
        debugPrint(
          'confirmInstallation server responded with status ${response.statusCode}: ${response.body}',
        );
        return decoded is Map<String, dynamic> ? decoded : null;
      }
    } catch (e) {
      debugPrint('ApiService confirmInstallation error: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>?> fetchInvoiceData(String orderId) async {
    try {
      final response = await _getRequest(
        '/orders/$orderId/invoice',
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['data'];
      }
    } catch (e) {
      debugPrint('ApiService fetchInvoiceData error: $e');
    }
    return null;
  }

  static Future<List<dynamic>?> fetchPaymentLogs({String? email}) async {
    try {
      final query = (email != null && email.isNotEmpty)
          ? '?email=${Uri.encodeQueryComponent(email)}'
          : '';
      final response = await _getRequest(
        '/payments$query',
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['data'];
      }
    } catch (e) {
      debugPrint('ApiService fetchPaymentLogs error: $e');
    }
    return null;
  }

  /// Ambil daftar unit mesin yang dimiliki / dipesan oleh customer
  static Future<List<Map<String, dynamic>>?> fetchMyMachines() async {
    try {
      final response = await _getRequest(
        '/services/my-machines',
        timeout: const Duration(seconds: 15),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          return List<Map<String, dynamic>>.from(body['data']);
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchMyMachines error: $e');
    }
    return null;
  }

  static Future<List<dynamic>?> fetchServiceBookings() async {
    try {
      final response = await _getRequest(
        '/services/bookings',
        timeout: const Duration(seconds: 15),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['data'];
      }
    } catch (e) {
      debugPrint('ApiService fetchServiceBookings error: $e');
    }
    return null;
  }

  /// Ambil jadwal ketersediaan servis, status hari & teknisi standby dari backend
  static Future<List<Map<String, dynamic>>?> fetchAvailableServiceDates({
    int days = 21,
  }) async {
    try {
      final response = await _getRequest(
        '/services/available-dates?days=$days',
        timeout: const Duration(seconds: 15),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          final List rawList = body['data'];
          return rawList
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchAvailableServiceDates error: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>?> bookingService({
    required String serialNumber,
    required String machineModel,
    String? orderId,
    required String serviceType,
    required String scheduledDate,
    String? scheduledTime,
    required String address,
    required String issueDescription,
    String? companyName,
    String? photo,
  }) async {
    try {
      final response = await _postRequest('/services/bookings', {
        'serial_number': serialNumber,
        'machine_model': machineModel,
        if (orderId != null && orderId.isNotEmpty) 'order_id': orderId,
        'service_type': serviceType,
        'scheduled_date': scheduledDate,
        if (scheduledTime != null && scheduledTime.isNotEmpty)
          'scheduled_time': scheduledTime,
        'address': address,
        'issue_description': issueDescription,
        if (companyName != null && companyName.isNotEmpty)
          'company_name': companyName,
        if (photo != null && photo.isNotEmpty) 'photo': photo,
      }, timeout: const Duration(seconds: 35));

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return decoded is Map<String, dynamic>
            ? decoded
            : {'success': true, 'data': decoded};
      } else {
        debugPrint(
          'bookingService error ${response.statusCode}: ${response.body}',
        );
        return decoded is Map<String, dynamic>
            ? decoded
            : {'success': false, 'message': 'Gagal menjadwalkan servis'};
      }
    } catch (e) {
      debugPrint('ApiService bookingService error: $e');
    }
    return null;
  }

  static Future<List<dynamic>?> fetchWarrantyClaims() async {
    try {
      final response = await _getRequest(
        '/services/warranty-claims',
        timeout: const Duration(seconds: 15),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['data'];
      }
    } catch (e) {
      debugPrint('ApiService fetchWarrantyClaims error: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>?> submitWarrantyClaim({
    required String serialNumber,
    String? machineModel,
    String? orderId,
    required String purchaseDate,
    required String damageDescription,
    String? photo,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
    String? address,
  }) async {
    try {
      if ((filePath != null && filePath.isNotEmpty) ||
          (fileBytes != null && fileBytes.isNotEmpty)) {
        final urlsToTry = <String>[baseUrl];
        for (final u in candidateBaseUrls) {
          if (!urlsToTry.contains(u)) urlsToTry.add(u);
        }

        Exception? lastException;
        for (final base in urlsToTry) {
          try {
            final uri = Uri.parse('$base/services/warranty-claims');
            final request = http.MultipartRequest('POST', uri);
            request.headers.addAll({
              'Accept': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            });
            request.fields['serial_number'] = serialNumber;
            if (machineModel != null && machineModel.isNotEmpty) {
              request.fields['machine_model'] = machineModel;
            }
            if (orderId != null && orderId.isNotEmpty) {
              request.fields['order_id'] = orderId;
            }
            request.fields['purchase_date'] = purchaseDate;
            request.fields['damage_description'] = damageDescription;
            if (address != null && address.isNotEmpty) {
              request.fields['address'] = address;
            }

            if (filePath != null && filePath.isNotEmpty) {
              request.files.add(
                await http.MultipartFile.fromPath(
                  'photo',
                  filePath,
                  filename: fileName,
                ),
              );
            } else if (fileBytes != null) {
              request.files.add(
                http.MultipartFile.fromBytes(
                  'photo',
                  fileBytes,
                  filename: fileName ?? 'evidence.jpg',
                ),
              );
            }

            final streamed = await request.send().timeout(
              const Duration(seconds: 60),
            );
            final response = await http.Response.fromStream(streamed);
            baseUrl = base;
            _baseUrlVerified = true;

            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic>) {
              if (response.statusCode == 201 || response.statusCode == 200) {
                return decoded;
              }
              debugPrint(
                'submitWarrantyClaim error ${response.statusCode}: ${response.body}',
              );
              return {
                'success': false,
                'message':
                    decoded['message']?.toString() ??
                    'Gagal mengirim klaim garansi (${response.statusCode}).',
              };
            }
          } catch (e) {
            lastException = e is Exception ? e : Exception(e.toString());
            debugPrint(
              'ApiService submitWarrantyClaim multipart failed on $base: $e',
            );
          }
        }
        if (lastException != null) {
          throw lastException;
        }
      } else {
        final response = await _postRequest('/services/warranty-claims', {
          'serial_number': serialNumber,
          if (machineModel != null && machineModel.isNotEmpty)
            'machine_model': machineModel,
          if (orderId != null && orderId.isNotEmpty) 'order_id': orderId,
          'purchase_date': purchaseDate,
          'damage_description': damageDescription,
          if (photo != null && photo.isNotEmpty) 'photo': photo,
          if (address != null && address.isNotEmpty) 'address': address,
        }, timeout: const Duration(seconds: 35));

        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (response.statusCode == 201 || response.statusCode == 200) {
            return decoded;
          }
          debugPrint(
            'submitWarrantyClaim error ${response.statusCode}: ${response.body}',
          );
          return {
            'success': false,
            'message':
                decoded['message']?.toString() ??
                'Gagal mengirim klaim garansi (${response.statusCode}).',
          };
        }
      }
    } catch (e) {
      debugPrint('ApiService submitWarrantyClaim error: $e');
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda dan coba lagi.',
      };
    }
    return null;
  }

  // ==========================================
  // 4. CUSTOM ORDERS / RFQ (OPTION 1)
  // ==========================================

  /// Ambil daftar pengajuan Custom Order milik customer dari backend.
  static Future<List<Map<String, dynamic>>?> fetchCustomOrders({
    String? email,
  }) async {
    try {
      final query = (email != null && email.isNotEmpty)
          ? '?email=${Uri.encodeQueryComponent(email)}'
          : '';
      final response = await _getRequest(
        '/custom-orders$query',
        timeout: const Duration(seconds: 15),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService fetchCustomOrders error: $e');
    }
    return null;
  }

  /// Kirim pengajuan Custom Order baru ke backend (tanpa input budget dari customer).
  static Future<Map<String, dynamic>?> createCustomOrder({
    dynamic machineId,
    required String machineName,
    required String desiredCapacity,
    String? desiredDimension,
    required String powerSource,
    required int quantity,
    required String deliveryAddress,
    String? notes,
    String? attachment,
    String? email,
    String? phone,
    String? companyName,
    String? contactName,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (machineId != null && machineId.toString().isNotEmpty)
          'machine_id': machineId,
        'machine_name': machineName.trim(),
        'desired_capacity': desiredCapacity.trim(),
        if (desiredDimension != null && desiredDimension.trim().isNotEmpty)
          'desired_dimension': desiredDimension.trim(),
        'power_source': powerSource.trim(),
        'quantity': quantity,
        'delivery_address': deliveryAddress.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (attachment != null && attachment.isNotEmpty)
          'attachment': attachment,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (companyName != null && companyName.trim().isNotEmpty)
          'company_name': companyName.trim(),
        if (contactName != null && contactName.trim().isNotEmpty)
          'contact_name': contactName.trim(),
      };

      final response = await _postRequest(
        '/custom-orders',
        payload,
        timeout: const Duration(seconds: 35),
      );

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 201 || response.statusCode == 200) {
          return decoded;
        }
        debugPrint(
          'createCustomOrder error ${response.statusCode}: ${response.body}',
        );
        return {
          'success': false,
          'message':
              decoded['message']?.toString() ??
              'Gagal mengirim pengajuan custom order (${response.statusCode}).',
          'errors': decoded['errors'],
        };
      }
    } catch (e) {
      debugPrint('ApiService createCustomOrder error: $e');
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda dan coba lagi.',
      };
    }
    return null;
  }

  /// Customer menyetujui penawaran harga Admin -> otomatis membuat Order PO (DP 50%).
  static Future<Map<String, dynamic>?> acceptCustomOrder(
    String id, {
    String? email,
    String? bankMethod,
    String? dpProof,
  }) async {
    try {
      final response = await _postRequest('/custom-orders/$id/accept', {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (bankMethod != null && bankMethod.trim().isNotEmpty)
          'bank_method': bankMethod.trim(),
        if (dpProof != null && dpProof.trim().isNotEmpty)
          'dp_proof': dpProof.trim(),
      }, timeout: const Duration(seconds: 35));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          return decoded;
        }
        return {
          'success': false,
          'message':
              decoded['message']?.toString() ??
              'Gagal menyetujui penawaran (${response.statusCode}).',
        };
      }
    } catch (e) {
      debugPrint('ApiService acceptCustomOrder error: $e');
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server. Silakan coba lagi.',
      };
    }
    return null;
  }

  /// Customer menolak penawaran harga Admin.
  static Future<Map<String, dynamic>?> rejectCustomOrder(
    String id, {
    String? reason,
  }) async {
    try {
      final response = await _postRequest('/custom-orders/$id/reject', {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      }, timeout: const Duration(seconds: 20));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200) {
          return decoded;
        }
        return {
          'success': false,
          'message':
              decoded['message']?.toString() ??
              'Gagal menolak penawaran (${response.statusCode}).',
        };
      }
    } catch (e) {
      debugPrint('ApiService rejectCustomOrder error: $e');
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server. Silakan coba lagi.',
      };
    }
    return null;
  }
}
