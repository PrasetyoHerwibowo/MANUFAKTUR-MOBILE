import 'dart:async';

import 'package:flutter/material.dart';

import '../core/models/product_model.dart';
import '../core/models/company_info.dart';
import '../core/models/order_model.dart';
import '../core/models/custom_order_model.dart';
import '../core/models/service_ticket_model.dart';
import '../core/models/sparepart_model.dart';
import '../core/constants/mock_data.dart';
import '../core/services/api_service.dart';
import '../core/utils/session_storage.dart';

class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime time;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
  });
}

class AppState extends ChangeNotifier {
  Timer? _orderPollingTimer;
  bool _isFetchingOrders = false;
  bool _isFetchingProducts = false;
  int _catalogPollCounter = 0;

  AppState() {
    _initSessionAndPolling();
    loadProductsFromBackend();
    loadCompanyInfo();
  }

  /// Inisialisasi sesi login persisten & polling status dari server
  Future<void> _initSessionAndPolling() async {
    try {
      final session = await SessionStorage.loadSession();
      if (session != null) {
        final token = session['token']?.toString();
        if (token != null && token.isNotEmpty) {
          ApiService.authToken = token;
          _isLoggedIn = true;
          _userEmail = session['email']?.toString() ?? '';
          _userName = session['name']?.toString() ?? '';
          _companyName =
              session['company']?.toString() ?? 'PT Kopi Nusantara Jaya';
          _userPhone = session['phone']?.toString() ?? '';
          _authProvider = session['auth_provider']?.toString() ?? 'email';
          notifyListeners();

          await Future.wait([
            loadOrdersFromBackend(),
            loadCustomOrdersFromBackend(),
            loadServiceBookingsFromBackend(),
            loadWarrantyClaimsFromBackend(),
            loadAddresses(),
          ]);
          _startOrderPolling();

          // Validasi sesi aktif di server Laravel secara background
          try {
            final me = await ApiService.getMe();
            if (me != null && me['success'] == true && me['user'] != null) {
              final u = me['user'];
              _userName = u['name'] ?? _userName;
              _companyName = u['company'] ?? _companyName;
              _userPhone = u['phone'] ?? _userPhone;
              notifyListeners();
            } else if (me != null && me['success'] == false) {
              await logout();
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('AppState _initSessionAndPolling error: $e');
    }
  }

  /// Mulai polling berkala saat pengguna login (interval 30 detik agar tidak membebani server lokal)
  void _startOrderPolling() {
    _orderPollingTimer?.cancel();
    _orderPollingTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await loadProductsFromBackend(silent: true);
      if (_isLoggedIn) {
        await loadOrdersFromBackend();
        await loadCustomOrdersFromBackend();
        _catalogPollCounter++;
        if (_catalogPollCounter >= 2) {
          _catalogPollCounter = 0;
          await loadCompanyInfo();
          await loadServiceBookingsFromBackend();
          await loadAvailableServiceDates();
          await loadWarrantyClaimsFromBackend();
        }
      }
    });
  }

  /// Hentikan polling saat logout
  void _stopOrderPolling() {
    _orderPollingTimer?.cancel();
    _orderPollingTimer = null;
  }

  @override
  void dispose() {
    _stopOrderPolling();
    super.dispose();
  }

  // Navigation Tab State (0: Home, 1: Pesanan, 2: Servis, 3: Profil)
  int _userTabIndex = 0;
  int get userTabIndex => _userTabIndex;
  final Map<int, DateTime> _lastTabRefreshAt = {};

  void setUserTabIndex(int index) {
    _userTabIndex = index;
    notifyListeners();

    final now = DateTime.now();
    final last = _lastTabRefreshAt[index];
    if (last != null && now.difference(last).inSeconds < 8) {
      return;
    }
    _lastTabRefreshAt[index] = now;

    if (index == 0) {
      loadProductsFromBackend(silent: true);
    } else if (index == 2) {
      loadAvailableServiceDates();
      if (_isLoggedIn) {
        loadServiceBookingsFromBackend();
        loadWarrantyClaimsFromBackend();
      }
    }
  }

  // ==========================================
  // AUTH STATE & SANCTUM INTEGRATION
  // Default is FALSE (harus register/login untuk Pesanan & Servis)
  // ==========================================
  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;

  String _authProvider = 'email'; // 'email', 'google'
  String get authProvider => _authProvider;
  bool get isSsoUser => _authProvider == 'google';

  String _userName = '';
  String get userName => _userName;

  String _companyName = '';
  String get companyName => _companyName;

  String _userEmail = '';
  String get userEmail => _userEmail;

  String? _pendingActivationEmail;
  String? get pendingActivationEmail => _pendingActivationEmail;

  void setPendingActivationEmail(String? email) {
    final cleaned = email?.trim();
    _pendingActivationEmail =
        (cleaned != null && cleaned.isNotEmpty) ? cleaned : null;
    notifyListeners();
  }

  String _userPhone = '';
  String get userPhone => _userPhone;

  // ==========================================
  // PROFIL PERUSAHAAN (sinkron dengan dashboard admin) & ALAMAT CUSTOMER
  // ==========================================
  CompanyInfo _company = CompanyInfo.fallback;
  CompanyInfo get company => _company;

  Future<void> loadCompanyInfo() async {
    final data = await ApiService.fetchCompanyInfo();
    if (data != null) {
      _company = CompanyInfo.fromJson(data);
      notifyListeners();
    }
  }

  List<SavedAddress> _addresses = [];
  List<SavedAddress> get addresses => List.unmodifiable(_addresses);

  /// Alamat utama customer (untuk pengisian otomatis semua form alamat).
  String get defaultAddress {
    if (_addresses.isEmpty) return '';
    final main = _addresses.firstWhere(
      (a) => a.isDefault,
      orElse: () => _addresses.first,
    );
    return main.address;
  }

  Future<void> loadAddresses() async {
    if (!_isLoggedIn) return;
    final data = await ApiService.fetchAddresses(email: _userEmail);
    if (data != null) {
      _addresses = data
          .map(SavedAddress.fromJson)
          .where((a) => a.address.trim().isNotEmpty && a.address.trim() != '-')
          .toList();
      notifyListeners();
    }
  }

  /// Simpan alamat baru ke akun customer. Mengembalikan alamat tersimpan atau `null` bila gagal.
  Future<SavedAddress?> addAddress({
    required String address,
    String? label,
    bool setDefault = false,
  }) async {
    final res = await ApiService.addAddress(
      address: address,
      label: label,
      isDefault: setDefault || _addresses.isEmpty,
      email: _userEmail,
    );
    if (res != null && res['success'] == true) {
      await loadAddresses();
      final saved = res['data'] is Map
          ? SavedAddress.fromJson(Map<String, dynamic>.from(res['data'] as Map))
          : null;
      return saved;
    }
    return null;
  }

  /// Login Akun (Memanggil Laravel Sanctum API)
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await ApiService.login(email, password);

    if (res['success'] == true) {
      _pendingActivationEmail = null;
      _isLoggedIn = true;
      _authProvider = 'email';
      _userEmail = res['user']?['email'] ?? email;
      _userName = res['user']?['name'] ?? email.split('@').first;
      _companyName =
          res['user']?['company'] ?? 'PT Manufactur Dynamic Indonesia';
      _userPhone = res['user']?['phone'] ?? '';

      if (res['token'] != null) {
        SessionStorage.saveSession(
          token: res['token'].toString(),
          email: _userEmail,
          name: _userName,
          company: _companyName,
          phone: _userPhone,
          authProvider: _authProvider,
        );
      }

      _startOrderPolling();
      loadOrdersFromBackend();
      loadCustomOrdersFromBackend();
      loadAddresses();

      addNotification(
        'Login Berhasil',
        'Selamat datang kembali di Aplikasi Manufaktur, $_userName!',
      );
      notifyListeners();
    }
    return res;
  }

  /// Registrasi Akun Baru (Wajib email aktif -> kode 10 digit acak dikirim)
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? company,
    String? phone,
    String? address,
  }) async {
    return await ApiService.register(
      name: name,
      email: email,
      password: password,
      company: company,
      phone: phone,
      address: address,
    );
  }

  /// Verifikasi Aktivasi Akun dengan 10 digit kode acak
  Future<Map<String, dynamic>> verifyActivation({
    required String email,
    required String code,
  }) async {
    final res = await ApiService.verifyActivation(email: email, code: code);

    if (res['success'] == true) {
      _pendingActivationEmail = null;
      _isLoggedIn = true;
      _authProvider = res['user']?['auth_provider']?.toString() ?? 'email';
      _userEmail = res['user']?['email'] ?? email;
      _userName = res['user']?['name'] ?? email.split('@').first;
      _companyName =
          res['user']?['company'] ?? 'PT Manufactur Dynamic Indonesia';
      _userPhone = res['user']?['phone'] ?? '';

      if (res['token'] != null) {
        SessionStorage.saveSession(
          token: res['token'].toString(),
          email: _userEmail,
          name: _userName,
          company: _companyName,
          phone: _userPhone,
          authProvider: _authProvider,
        );
      }

      _startOrderPolling();
      loadOrdersFromBackend();
      loadCustomOrdersFromBackend();
      loadAddresses();

      if (res['needs_profile_completion'] != true) {
        addNotification(
          'Aktivasi Berhasil',
          'Akun $_userName telah aktif dan siap melakukan pemesanan serta servis mesin.',
        );
      }
      notifyListeners();
    }
    return res;
  }

  /// Kirim Ulang Kode Verifikasi
  Future<Map<String, dynamic>> resendActivationCode(String email) async {
    return await ApiService.resendActivationCode(email);
  }

  /// Lupa Password - Kirim 10 digit kode acak ke email
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    return await ApiService.forgotPassword(email);
  }

  /// Verifikasi 10 Digit Kode Reset Password
  Future<Map<String, dynamic>> verifyResetCode({
    required String email,
    required String code,
  }) async {
    return await ApiService.verifyResetCode(email: email, code: code);
  }

  /// Ganti Password Baru dengan Kode 10 Digit
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
    required String passwordConfirmation,
  }) async {
    return await ApiService.resetPassword(
      email: email,
      code: code,
      newPassword: newPassword,
      passwordConfirmation: passwordConfirmation,
    );
  }

  /// Menerapkan sesi login dari hasil Google OAuth 2.0 callback
  void applyGoogleOAuthSession(Map<String, dynamic> res) {
    final user = res['user'];
    if (user is! Map) return;

    _isLoggedIn = true;
    _authProvider = user['auth_provider']?.toString() ?? 'google';
    _userEmail = user['email']?.toString() ?? '';
    _userName = user['name']?.toString() ?? '';
    _companyName = user['company']?.toString() ?? 'Mitra $_userName';
    _userPhone = user['phone']?.toString() ?? '';

    if (res['token'] != null) {
      ApiService.authToken = res['token'].toString();
      SessionStorage.saveSession(
        token: res['token'].toString(),
        email: _userEmail,
        name: _userName,
        company: _companyName,
        phone: _userPhone,
        authProvider: _authProvider,
      );
    }

    _startOrderPolling();
    loadOrdersFromBackend();
    loadCustomOrdersFromBackend();
    loadAddresses();

    if (res['needs_profile_completion'] != true) {
      addNotification(
        'Login Google Berhasil',
        'Selamat datang, $_userName!',
      );
    }
    notifyListeners();
  }

  /// Melengkapi Nama Lengkap, Nomor Telepon, dan Alamat Lengkap setelah verifikasi kode email OAuth
  Future<Map<String, dynamic>> completeOAuthProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    final res = await ApiService.completeOAuthProfile(
      name: name,
      phone: phone,
      address: address,
    );

    if (res['success'] == true) {
      final user = res['user'];
      _userName = user?['name']?.toString() ?? name.trim();
      _userPhone = user?['phone']?.toString() ?? phone.trim();
      _companyName = user?['company']?.toString() ?? 'Mitra $_userName';

      if (ApiService.authToken != null) {
        SessionStorage.saveSession(
          token: ApiService.authToken!,
          email: _userEmail,
          name: _userName,
          company: _companyName,
          phone: _userPhone,
          authProvider: _authProvider,
        );
      }

      await loadAddresses();
      addNotification(
        'Profil Lengkap',
        'Selamat datang di Aplikasi Manufaktur, $_userName!',
      );
      notifyListeners();
    }

    return res;
  }

  /// Login / Registrasi Google OAuth
  Future<Map<String, dynamic>> loginWithGoogle({
    required String email,
    required String name,
    String? googleId,
    String? avatar,
    String? phone,
    String? company,
  }) async {
    final res = await ApiService.googleAuth(
      email: email,
      name: name,
      googleId: googleId,
      avatar: avatar,
      phone: phone,
      company: company,
    );

    if (res['success'] == true) {
      _pendingActivationEmail = null;
      _isLoggedIn = true;
      _authProvider = 'google';
      _userEmail = res['user']?['email'] ?? email;
      _userName = res['user']?['name'] ?? name;
      _companyName = res['user']?['company'] ?? 'Mitra $name';
      _userPhone = res['user']?['phone'] ?? (phone ?? '');

      if (res['token'] != null) {
        SessionStorage.saveSession(
          token: res['token'].toString(),
          email: _userEmail,
          name: _userName,
          company: _companyName,
          phone: _userPhone,
          authProvider: _authProvider,
        );
      }

      _startOrderPolling();
      loadOrdersFromBackend();
      loadCustomOrdersFromBackend();
      loadAddresses();

      addNotification(
        'Google Sign-In Berhasil',
        'Autentikasi akun Google terverifikasi. Selamat datang, $_userName!',
      );
      notifyListeners();
    }
    return res;
  }

  /// Logout Akun & Hapus Sesi Persisten
  Future<void> logout() async {
    _stopOrderPolling();
    await SessionStorage.clearSession();
    await ApiService.logout();
    _isLoggedIn = false;
    _authProvider = 'email';
    _userName = '';
    _userEmail = '';
    _companyName = '';
    _userPhone = '';
    _addresses = [];
    _orders.clear();
    _customOrders.clear();
    addNotification('Logout Berhasil', 'Sesi Anda telah berhasil diakhiri.');
    notifyListeners();
  }

  // ==========================================
  // PRODUCTS / KATALOG MESIN DARI BACKEND
  // ==========================================
  List<ProductModel>? _products;
  bool _isLoadingProducts = false;
  bool get isLoadingProducts => _isLoadingProducts;

  List<ProductModel> get products {
    if (_products == null || _products!.isEmpty) {
      return List<ProductModel>.from(MockData.initialProducts);
    }
    return _products!;
  }

  /// Memuat daftar mesin dari Laravel REST API secara real-time
  Future<void> loadProductsFromBackend({bool silent = false}) async {
    if (_isFetchingProducts) return;
    _isFetchingProducts = true;
    if (!silent && (_products == null || _products!.isEmpty)) {
      _isLoadingProducts = true;
      notifyListeners();
    }

    try {
      final backendMachines = await ApiService.fetchMachines();
      if (backendMachines != null && backendMachines.isNotEmpty) {
        _products = backendMachines;
      }
    } catch (e) {
      debugPrint('Fallback loading products: $e');
    } finally {
      _isFetchingProducts = false;
      _isLoadingProducts = false;
      notifyListeners();
    }
  }

  String? _searchQuery = '';
  String get searchQuery => _searchQuery ?? '';

  String? _selectedCommodity = 'Semua';
  String get selectedCommodity => _selectedCommodity ?? 'Semua';

  String? _selectedProcessStage = 'Semua';
  String get selectedProcessStage => _selectedProcessStage ?? 'Semua';

  String? _selectedMachineType = 'Semua';
  String get selectedMachineType => _selectedMachineType ?? 'Semua';

  String? _selectedCapacityScale = 'Semua';
  String get selectedCapacityScale => _selectedCapacityScale ?? 'Semua';

  String? _selectedCategory = 'Semua';
  String get selectedCategory => _selectedCategory ?? 'Semua';

  String? _selectedPowerSource = 'Semua';
  String get selectedPowerSource => _selectedPowerSource ?? 'Semua';

  String? _sortBy = 'Populer';
  String get sortBy => _sortBy ?? 'Populer';

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setCommodityFilter(String commodity) {
    _selectedCommodity = commodity;
    _selectedMachineType = 'Semua';
    if (commodity == 'Kakao') {
      _selectedCapacityScale = 'Semua';
    }
    notifyListeners();
  }

  void setProcessStageFilter(String stage) {
    _selectedProcessStage = stage;
    _selectedMachineType = 'Semua';
    notifyListeners();
  }

  void setMachineTypeFilter(String type) {
    _selectedMachineType = type;
    notifyListeners();
  }

  void setCapacityScaleFilter(String scale) {
    _selectedCapacityScale = scale;
    notifyListeners();
  }

  void setCategoryFilter(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setPowerSourceFilter(String power) {
    _selectedPowerSource = power;
    notifyListeners();
  }

  void setSortBy(String sort) {
    _sortBy = sort;
    notifyListeners();
  }

  List<String> get availableCommodities => const [
    'Semua',
    'Roaster Kopi',
    'Mesin Kopi',
    'Kakao',
  ];
  List<String> get availableProcessStages => const ['Semua', 'Hulu', 'Hilir'];

  List<String> get availableMachineTypes {
    final curCommodity = selectedCommodity;
    final curStage = selectedProcessStage;
    final filtered = products.where((p) {
      final matchCommodity =
          curCommodity == 'Semua' ||
          p.commodity.toLowerCase() == curCommodity.toLowerCase();
      final matchStage =
          curStage == 'Semua' ||
          p.processStage.toLowerCase() == curStage.toLowerCase();
      return matchCommodity && matchStage;
    });

    final Set<String> types = {};
    for (final p in filtered) {
      if (p.machineType.isNotEmpty) {
        types.add(p.machineType);
      }
    }
    final sortedTypes = types.toList()..sort();
    return ['Semua', ...sortedTypes];
  }

  List<String> get availableCapacityScales => const [
    'Semua',
    'Mikro / Lab (< 3 kg)',
    'Komersial / UMKM (3 - 10 kg)',
    'Industri (> 10 kg)',
  ];

  bool get hasActiveFilters =>
      searchQuery.isNotEmpty ||
      selectedCommodity != 'Semua' ||
      selectedProcessStage != 'Semua' ||
      selectedMachineType != 'Semua' ||
      selectedCapacityScale != 'Semua' ||
      selectedCategory != 'Semua' ||
      selectedPowerSource != 'Semua' ||
      sortBy != 'Populer';

  int get activeFiltersCount {
    int count = 0;
    if (selectedCommodity != 'Semua') count++;
    if (selectedProcessStage != 'Semua') count++;
    if (selectedMachineType != 'Semua') count++;
    if (selectedCapacityScale != 'Semua') count++;
    if (selectedCategory != 'Semua') count++;
    if (selectedPowerSource != 'Semua') count++;
    if (sortBy != 'Populer') count++;
    return count;
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedCommodity = 'Semua';
    _selectedProcessStage = 'Semua';
    _selectedMachineType = 'Semua';
    _selectedCapacityScale = 'Semua';
    _selectedCategory = 'Semua';
    _selectedPowerSource = 'Semua';
    _sortBy = 'Populer';
    notifyListeners();
  }

  List<ProductModel> get filteredProducts {
    final query = searchQuery.toLowerCase().trim();
    final curCommodity = selectedCommodity;
    final curStage = selectedProcessStage;
    final curMachineType = selectedMachineType;
    final curCapacityScale = selectedCapacityScale;
    final curCategory = selectedCategory;
    final curPower = selectedPowerSource;
    final curSort = sortBy;

    final list = products.where((prod) {
      final matchesSearch =
          query.isEmpty ||
          prod.name.toLowerCase().contains(query) ||
          prod.commodity.toLowerCase().contains(query) ||
          prod.processStage.toLowerCase().contains(query) ||
          prod.machineType.toLowerCase().contains(query) ||
          (prod.modelName != null &&
              prod.modelName!.toLowerCase().contains(query)) ||
          prod.category.toLowerCase().contains(query) ||
          prod.specifications.tipe.toLowerCase().contains(query) ||
          prod.specifications.kapasitas.toLowerCase().contains(query) ||
          prod.specifications.sumberListrik.toLowerCase().contains(query) ||
          prod.description.toLowerCase().contains(query) ||
          prod.capacityModels.any(
            (m) =>
                m.modelName.toLowerCase().contains(query) ||
                m.shortLabel.toLowerCase().contains(query) ||
                m.capacity.toLowerCase().contains(query),
          );

      final matchesCommodity =
          curCommodity == 'Semua' ||
          (curCommodity == 'Roaster Kopi' &&
              prod.name.toLowerCase().contains('roast')) ||
          (curCommodity == 'Mesin Kopi' &&
              prod.commodity.toLowerCase() == 'kopi') ||
          prod.commodity.toLowerCase() == curCommodity.toLowerCase();

      final matchesStage =
          curStage == 'Semua' ||
          prod.processStage.toLowerCase() == curStage.toLowerCase();

      final matchesMachineType =
          curMachineType == 'Semua' ||
          prod.machineType.toLowerCase() == curMachineType.toLowerCase();

      final matchesCapacityScale =
          curCapacityScale == 'Semua' ||
          prod.capacityScale == curCapacityScale ||
          prod.capacityModels.any((m) => m.scale == curCapacityScale);

      final matchesCategory =
          curCategory == 'Semua' ||
          prod.category.toLowerCase() == curCategory.toLowerCase();

      final matchesPower =
          curPower == 'Semua' ||
          prod.specifications.sumberListrik.toLowerCase().contains(
            curPower.toLowerCase(),
          );

      return matchesSearch &&
          matchesCommodity &&
          matchesStage &&
          matchesMachineType &&
          matchesCapacityScale &&
          matchesCategory &&
          matchesPower;
    }).toList();

    if (curSort == 'Harga Terendah') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (curSort == 'Harga Tertinggi') {
      list.sort((a, b) => b.price.compareTo(a.price));
    } else if (curSort == 'Rating') {
      list.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return list;
  }

  // Orders
  final List<OrderModel> _orders = [];
  List<OrderModel> get orders => _orders;

  Future<OrderModel> createStandardPO({
    required ProductModel product,
    required int quantity,
    required String deliveryAddress,
    required String customNotes,
    required String bankAccount,
    required String proofPath,
    String? contactPerson,
    String? phone,
    String? companyName,
    String? email,
  }) async {
    final effectiveContact = (contactPerson != null && contactPerson.isNotEmpty)
        ? contactPerson
        : (_userName.isNotEmpty ? _userName : 'Pelanggan Procurement');
    final effectivePhone = (phone != null && phone.isNotEmpty)
        ? phone
        : _userPhone;
    final effectiveCompany = (companyName != null && companyName.isNotEmpty)
        ? companyName
        : (_companyName.isNotEmpty ? _companyName : 'Mitra $effectiveContact');
    final effectiveEmail = (email != null && email.isNotEmpty)
        ? email
        : _userEmail;

    final total = product.price * quantity;
    final dp = total * 0.5;
    final pelunasan = total * 0.5;

    // Resolusi machine id secara dinamis & akurat (mendukung UUID maupun kode model)
    String? resolvedMachineId = product.id.trim().isNotEmpty
        ? product.id.trim()
        : null;
    if (resolvedMachineId == null && _products != null) {
      for (final p in _products!) {
        if (p.name.trim().toLowerCase() == product.name.trim().toLowerCase() ||
            (p.modelCode != null && p.modelCode == product.modelCode)) {
          if (p.id.trim().isNotEmpty) {
            resolvedMachineId = p.id.trim();
          }
          break;
        }
      }
    }
    final dynamic finalMachineId =
        resolvedMachineId ?? product.modelCode ?? product.id;

    // Kirim Purchase Order resmi ke Backend Laravel & Supabase Storage
    final apiRes = await ApiService.createOrder(
      machineId: finalMachineId,
      modelCode: product.modelCode,
      productName: product.name,
      unitPrice: product.price,
      quantity: quantity,
      deliveryAddress: deliveryAddress,
      customNotes: customNotes,
      bankMethod: bankAccount,
      dpProof: proofPath,
      contactName: effectiveContact,
      phone: effectivePhone,
      companyName: effectiveCompany,
      email: effectiveEmail,
    );

    if (apiRes == null || apiRes['data'] == null) {
      final msg =
          apiRes?['message'] ??
          'Gagal membuat Purchase Order ke server admin backend pabrik.';
      throw Exception(msg);
    }

    final d = apiRes['data'];
    final OrderModel realOrder = OrderModel(
      id: d['id']?.toString() ?? d['po_number']?.toString() ?? '',
      poNumber:
          d['po_number']?.toString() ??
          'PO-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      companyName: d['company_name']?.toString() ?? effectiveCompany,
      contactPerson: d['contact_person']?.toString() ?? effectiveContact,
      productName: d['product_name']?.toString() ?? product.name,
      category: d['category']?.toString() ?? product.category,
      quantity: d['quantity'] is int ? d['quantity'] : quantity,
      pricePerUnit: (d['price_per_unit'] is num
          ? d['price_per_unit'].toDouble()
          : product.price),
      totalAmount: (d['total_amount'] is num
          ? d['total_amount'].toDouble()
          : total),
      dpAmount: (d['dp_amount'] is num ? d['dp_amount'].toDouble() : dp),
      pelunasanAmount: (d['pelunasan_amount'] is num
          ? d['pelunasan_amount'].toDouble()
          : pelunasan),
      orderDate: d['order_date']?.toString() ?? 'Hari ini',
      estimatedCompletionDate:
          d['estimated_completion_date']?.toString() ?? '24 Hari Kerja',
      status: OrderStatus.verifikasiDp,
      dpProofPath: d['dp_proof_path']?.toString() ?? proofPath,
      deliveryAddress: d['delivery_address']?.toString() ?? deliveryAddress,
      customNotes: d['custom_notes']?.toString() ?? customNotes,
      serialNumber:
          d['serial_number']?.toString() ??
          'SN-${DateTime.now().year}-MDI-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
      imageUrl: product.imageUrl,
      description: product.description,
    );

    // Simpan pesanan riil ke memori aplikasi
    final existingIdx = _orders.indexWhere(
      (o) => o.poNumber == realOrder.poNumber || o.id == realOrder.id,
    );
    if (existingIdx == -1) {
      _orders.insert(0, realOrder);
    } else {
      _orders[existingIdx] = realOrder;
    }

    // Sinkronisasi ulang dengan backend secara real-time
    await loadOrdersFromBackend();

    addNotification(
      'Purchase Order Diterbitkan!',
      'PO ${realOrder.poNumber} berhasil dibuat dan tercatat di dashboard pabrik. Bukti transfer DP 50% tersimpan untuk verifikasi tim finance.',
    );
    notifyListeners();
    return realOrder;
  }

  /// Sinkronisasi daftar pesanan dari backend Laravel & status Supabase
  Future<void> loadOrdersFromBackend() async {
    if (_isFetchingOrders) return;
    _isFetchingOrders = true;

    try {
      final orderData = await ApiService.fetchOrders();
      if (orderData != null) {
        if (orderData.isNotEmpty) {
          final List<OrderModel> backendOrders = [];
          for (final item in orderData) {
            OrderStatus parsedStatus = OrderStatus.verifikasiDp;
            final prodStatus = (item['production_status'] ?? item['status'])
                ?.toString()
                .toLowerCase()
                .trim();
            final paymentStatus = item['payment_status']
                ?.toString()
                .toLowerCase()
                .trim();
            final pelunasanProof =
                item['pelunasan_proof_path']?.toString() ??
                item['pelunasan_proof']?.toString();
            final dpProof =
                item['dp_proof_path']?.toString() ??
                item['dp_proof']?.toString();
            final rejectionReason =
                item['rejection_reason']?.toString() ??
                item['catatan_penolakan']?.toString() ??
                item['catatan_admin']?.toString();

            switch (prodStatus) {
              case 'verifikasi_dp':
              case 'pending_dp':
              case 'menunggu_verifikasi_dp':
                if (item['is_dp_rejected'] == true) {
                  parsedStatus = OrderStatus.dpDitolak;
                } else {
                  parsedStatus = OrderStatus.verifikasiDp;
                }
                break;
              case 'dp_ditolak':
              case 'rejected_dp':
              case 'dp_rejected':
                parsedStatus = OrderStatus.dpDitolak;
                break;
              case 'persiapan_bahan':
              case 'material_prep':
                parsedStatus = OrderStatus.persiapanBahan;
                break;
              case 'proses_produksi':
              case 'in_production':
              case 'assembly':
                parsedStatus = OrderStatus.prosesProduksi;
                break;
              case 'quality_control':
              case 'qc':
                parsedStatus = OrderStatus.qualityControl;
                break;
              case 'menunggu_pelunasan':
              case 'pending_final_payment':
                if (item['is_pelunasan_rejected'] == true) {
                  parsedStatus = OrderStatus.pelunasanDitolak;
                } else if (pelunasanProof != null &&
                    pelunasanProof.isNotEmpty) {
                  parsedStatus = OrderStatus.verifikasiPelunasan;
                } else {
                  parsedStatus = OrderStatus.menungguPelunasan;
                }
                break;
              case 'verifikasi_pelunasan':
              case 'menunggu_verifikasi_pelunasan':
              case 'pending_pelunasan':
                parsedStatus = OrderStatus.verifikasiPelunasan;
                break;
              case 'pelunasan_ditolak':
              case 'rejected_pelunasan':
              case 'pelunasan_rejected':
                parsedStatus = OrderStatus.pelunasanDitolak;
                break;
              case 'pengiriman_instalasi':
              case 'shipping':
              case 'delivery':
                parsedStatus = OrderStatus.pengirimanInstalasi;
                break;
              case 'after_sales_service':
              case 'completed':
              case 'selesai':
                parsedStatus = OrderStatus.afterSalesService;
                break;
              default:
                if (paymentStatus == 'dp_ditolak') {
                  parsedStatus = OrderStatus.dpDitolak;
                } else if (paymentStatus == 'pelunasan_ditolak') {
                  parsedStatus = OrderStatus.pelunasanDitolak;
                } else if (pelunasanProof != null &&
                    pelunasanProof.isNotEmpty &&
                    prodStatus != 'pengiriman_instalasi' &&
                    prodStatus != 'after_sales_service') {
                  parsedStatus = OrderStatus.verifikasiPelunasan;
                } else {
                  parsedStatus = OrderStatus.verifikasiDp;
                }
            }

            // Cek jika order sudah ada di memori lokal dan sedang menunggu verifikasi pelunasan
            final orderIdStr = item['id']?.toString() ?? '';
            final localIdx = _orders.indexWhere(
              (o) =>
                  o.id == orderIdStr ||
                  o.poNumber == item['po_number']?.toString(),
            );
            if (localIdx != -1) {
              final local = _orders[localIdx];
              if (parsedStatus == OrderStatus.menungguPelunasan &&
                  item['is_pelunasan_rejected'] != true &&
                  (local.status == OrderStatus.verifikasiPelunasan ||
                      (local.pelunasanProofPath != null &&
                          local.pelunasanProofPath!.isNotEmpty))) {
                parsedStatus = OrderStatus.verifikasiPelunasan;
              }
            }

            backendOrders.add(
              OrderModel(
                id: item['id']?.toString() ?? '',
                poNumber: item['po_number']?.toString() ?? 'PO-2026',
                companyName:
                    item['company_name']?.toString() ??
                    'PT Kopi Nusantara Jaya',
                contactPerson:
                    item['contact_person']?.toString() ??
                    'Perwakilan Procurement',
                productName:
                    item['product_name']?.toString() ?? 'Mesin Industri',
                category: item['category']?.toString() ?? 'Commercial',
                quantity: item['quantity'] is int ? item['quantity'] : 1,
                pricePerUnit: (item['price_per_unit'] is num
                    ? item['price_per_unit'].toDouble()
                    : 0.0),
                totalAmount: (item['total_amount'] is num
                    ? item['total_amount'].toDouble()
                    : 0.0),
                dpAmount: (item['dp_amount'] is num
                    ? item['dp_amount'].toDouble()
                    : 0.0),
                pelunasanAmount: (item['pelunasan_amount'] is num
                    ? item['pelunasan_amount'].toDouble()
                    : 0.0),
                orderDate: item['order_date']?.toString() ?? '06 Okt 2026',
                estimatedCompletionDate:
                    item['estimated_completion_date']?.toString() ??
                    '24 Okt 2026',
                status: parsedStatus,
                dpProofPath:
                    dpProof ??
                    (localIdx != -1 ? _orders[localIdx].dpProofPath : null),
                pelunasanProofPath:
                    pelunasanProof ??
                    (localIdx != -1
                        ? _orders[localIdx].pelunasanProofPath
                        : null),
                rejectionReason: rejectionReason,
                deliveryAddress: item['delivery_address']?.toString() ?? '',
                customNotes: item['custom_notes']?.toString() ?? '',
                serialNumber:
                    item['serial_number']?.toString() ?? 'SN-2026-MDI-8820',
                warrantyPeriodMonths: item['warranty_period_months'] is int
                    ? item['warranty_period_months']
                    : 24,
                warrantyExpiryDate: item['warranty_expiry_date']?.toString(),
                isWarrantyActive: item['is_warranty_active'] != false,
                isCustom: item['is_custom'] == true || item['is_custom'] == 1,
                customOrderCode: item['custom_order_code']?.toString(),
              ),
            );
          }

          // Deteksi perubahan status tiap pesanan untuk memicu notifikasi real-time ke mobile app!
          if (_orders.isNotEmpty) {
            for (final newOrder in backendOrders) {
              OrderModel? oldOrder;
              for (final o in _orders) {
                if (o.poNumber == newOrder.poNumber || o.id == newOrder.id) {
                  oldOrder = o;
                  break;
                }
              }
              if (oldOrder != null && oldOrder.status != newOrder.status) {
                _notifyStatusChange(oldOrder, newOrder);
              }
            }
          }

          _orders.clear();
          if (backendOrders.isNotEmpty) {
            _orders.addAll(backendOrders);
          }
          notifyListeners();
        } else {
          // Hanya hapus jika backend secara eksplisit mengembalikan list kosong []
          _orders.clear();
          notifyListeners();
        }
      }
      // PENTING: Jika orderData == null (timeout/koneksi terputus sesaat),
      // JANGAN hapus _orders lokal agar pesanan tidak "tiba-tiba hilang" dari layar.
    } catch (e) {
      debugPrint('loadOrdersFromBackend error: $e');
    } finally {
      _isFetchingOrders = false;
    }
  }

  /// Membuat notifikasi saat terdeteksi perubahan status pesanan oleh admin
  void _notifyStatusChange(OrderModel oldOrder, OrderModel newOrder) {
    String title = "Update Status: ${newOrder.poNumber}";
    String message =
        "Status produksi mesin telah diperbarui menjadi: ${newOrder.statusTitle}.";

    switch (newOrder.status) {
      case OrderStatus.dpDitolak:
        title = "Peringatan: Bukti DP Ditolak!";
        message =
            "Pesanan ${newOrder.poNumber}: Bukti transfer DP dinyatakan TIDAK VALID oleh admin. Alasan: ${newOrder.rejectionReason ?? 'Mutasi tidak ditemukan'}. Silakan unggah ulang bukti transfer yang valid.";
        break;
      case OrderStatus.persiapanBahan:
        title = "Bukti DP Diverifikasi Sah (Valid)!";
        message =
            "Pesanan ${newOrder.poNumber}: Pembayaran DP 50% disetujui sah oleh finance pabrik. Tim memulai Persiapan Bahan Baku.";
        break;
      case OrderStatus.prosesProduksi:
        title = "Proses Produksi / Assembly Dimulai";
        message =
            "Pesanan ${newOrder.poNumber}: Unit ${newOrder.productName} telah memasuki jalur perakitan dan fabrikasi pabrik.";
        break;
      case OrderStatus.qualityControl:
        title = "Uji Quality Control (QC)";
        message =
            "Pesanan ${newOrder.poNumber}: Mesin sedang menjalani pengujian QC, kalibrasi suhu & uji tekanan boiler.";
        break;
      case OrderStatus.menungguPelunasan:
        title = "Mesin Lolos QC Pabrik (Menunggu Pelunasan)";
        message =
            "Pesanan ${newOrder.poNumber}: Mesin telah lulus QC & siap dikirim. Silakan selesaikan pelunasan sisa 50%.";
        break;
      case OrderStatus.verifikasiPelunasan:
        title = "Bukti Pelunasan Sedang Diverifikasi";
        message =
            "Pesanan ${newOrder.poNumber}: Bukti transfer pelunasan 50% Anda sedang diverifikasi oleh Tim Finance Pabrik.";
        break;
      case OrderStatus.pelunasanDitolak:
        title = "Peringatan: Bukti Pelunasan Ditolak!";
        message =
            "Pesanan ${newOrder.poNumber}: Bukti transfer pelunasan dinyatakan TIDAK VALID. Alasan: ${newOrder.rejectionReason ?? 'Mutasi tidak ditemukan'}. Silakan unggah ulang bukti yang valid.";
        break;
      case OrderStatus.pengirimanInstalasi:
        title = "Pelunasan Diterima & Pengiriman Dijadwalkan";
        message =
            "Pesanan ${newOrder.poNumber}: Pembayaran lunas. Mesin dalam perjalanan kargo & teknisi pabrik siap instalasi.";
        break;
      case OrderStatus.afterSalesService:
        title = "Selamat! Garansi Resmi 2 Tahun Aktif";
        message =
            "Pesanan ${newOrder.poNumber}: Mesin aktif beroperasi. Layanan purna jual After-Sales & garansi 2 tahun telah aktif.";
        break;
      default:
        break;
    }

    _latestStatusNotification = "$title: $message";
    addNotification(title, message);
  }

  String? _latestStatusNotification;
  String? get latestStatusNotification => _latestStatusNotification;

  void clearLatestStatusNotification() {
    _latestStatusNotification = null;
  }

  /// Customer mengunggah bukti pelunasan sisa 50%
  /// Status berubah menjadi `verifikasiPelunasan` (Menunggu Verifikasi/ACC Admin Website).
  /// PENTING: Jangan langsung berpindah ke `pengirimanInstalasi` sebelum Admin menyatakan valid!
  Future<bool> uploadPelunasanProof(
    String orderId,
    String proofPath, {
    String? bankMethod,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      _orders[index].pelunasanProofPath = proofPath;
      _orders[index].status = OrderStatus.verifikasiPelunasan;
      _orders[index].rejectionReason = null;
      addNotification(
        'Bukti Pelunasan Terkirim!',
        'Bukti pelunasan 50% untuk ${_orders[index].poNumber} berhasil diunggah. Menunggu verifikasi dan validasi dari Admin Finance Pabrik.',
      );
      notifyListeners();

      try {
        await ApiService.uploadPelunasanProof(
          orderId,
          proofPath,
          bankMethod: bankMethod,
        );
      } catch (e) {
        debugPrint('uploadPelunasanProof ApiService error: $e');
      }
      return true;
    }
    return false;
  }

  /// Customer mengunggah ulang bukti DP 50% setelah ditolak oleh Admin
  Future<bool> reuploadDpProof(
    String orderId,
    String proofPath, {
    String? bankMethod,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      _orders[index].dpProofPath = proofPath;
      _orders[index].status = OrderStatus.verifikasiDp;
      _orders[index].rejectionReason = null;
      addNotification(
        'Bukti DP Baru Terkirim!',
        'Bukti DP 50% untuk ${_orders[index].poNumber} berhasil diperbarui. Tim finance pabrik akan memverifikasi kembali.',
      );
      notifyListeners();

      try {
        await ApiService.uploadDpProof(
          orderId,
          proofPath,
          bankMethod: bankMethod,
        );
      } catch (e) {
        debugPrint('reuploadDpProof ApiService error: $e');
      }
      return true;
    }
    return false;
  }

  Future<bool> completeDeliveryAndOpenAfterSales(String orderId) async {
    final index = _orders.indexWhere(
      (o) => o.id == orderId || o.poNumber == orderId,
    );
    if (index != -1) {
      _orders[index].status = OrderStatus.afterSalesService;
      _orders[index].isWarrantyActive = true;
      notifyListeners();
    }

    try {
      final res = await ApiService.confirmInstallation(orderId);
      if (res != null && res['success'] == true) {
        await loadOrdersFromBackend();
        addNotification(
          'Unit Telah Diterima & Terpasang!',
          'Pesanan $orderId telah aktif. Masa garansi 2 tahun & layanan after-sales purna jual kini dapat digunakan.',
        );
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('completeDeliveryAndOpenAfterSales backend sync error: $e');
    }

    addNotification(
      'Unit Telah Diterima & Terpasang!',
      'Pesanan $orderId telah aktif. Masa garansi 2 tahun & layanan after-sales purna jual kini dapat digunakan.',
    );
    notifyListeners();
    return true;
  }

  // Custom Orders / RFQ (Backend Real-time)
  final List<CustomOrderModel> _customOrders = [];
  List<CustomOrderModel> get customOrders => _customOrders;
  bool _isFetchingCustomOrders = false;
  String? lastCustomOrderError;

  Future<void> loadCustomOrdersFromBackend() async {
    if (_isFetchingCustomOrders) return;
    _isFetchingCustomOrders = true;
    try {
      final list = await ApiService.fetchCustomOrders(email: _userEmail);
      if (list != null) {
        final parsed = list.map(CustomOrderModel.fromJson).toList();
        _customOrders
          ..clear()
          ..addAll(parsed);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadCustomOrdersFromBackend error: $e');
    } finally {
      _isFetchingCustomOrders = false;
    }
  }

  Future<bool> submitRFQ({
    dynamic machineId,
    required String machineName,
    required String desiredCapacity,
    String desiredDimension = '',
    required String powerSource,
    int quantity = 1,
    required String deliveryAddress,
    String notes = '',
    String? attachment,
    String? contactName,
    String? phone,
    String? companyName,
    String? email,
  }) async {
    lastCustomOrderError = null;
    final effectiveContact =
        (contactName != null && contactName.trim().isNotEmpty)
        ? contactName.trim()
        : (_userName.isNotEmpty ? _userName : 'Tim Procurement');
    final effectivePhone = (phone != null && phone.trim().isNotEmpty)
        ? phone.trim()
        : _userPhone;
    final effectiveCompany =
        (companyName != null && companyName.trim().isNotEmpty)
        ? companyName.trim()
        : (_companyName.isNotEmpty ? _companyName : 'Perusahaan Mitra');
    final effectiveEmail = (email != null && email.trim().isNotEmpty)
        ? email.trim()
        : _userEmail;

    try {
      final res = await ApiService.createCustomOrder(
        machineId: machineId,
        machineName: machineName,
        desiredCapacity: desiredCapacity,
        desiredDimension: desiredDimension,
        powerSource: powerSource,
        quantity: quantity,
        deliveryAddress: deliveryAddress,
        notes: notes,
        attachment: attachment,
        email: effectiveEmail,
        phone: effectivePhone,
        companyName: effectiveCompany,
        contactName: effectiveContact,
      );

      if (res != null && res['success'] == true) {
        await loadCustomOrdersFromBackend();
        final rfqCode = res['data'] is Map
            ? (res['data']['rfq_code']?.toString() ?? 'RFQ')
            : 'RFQ';
        addNotification(
          'Pengajuan Custom Order Terkirim',
          'Pengajuan $rfqCode ($machineName) telah diterima. Tim Admin Pabrik akan menghitung dan mengirimkan penawaran harga resmi.',
        );
        notifyListeners();
        return true;
      }

      String? errMsg = res?['message']?.toString();
      if ((errMsg == null || errMsg.trim().isEmpty) && res?['errors'] is Map) {
        final errs = res!['errors'] as Map;
        if (errs.isNotEmpty) {
          final firstVal = errs.values.first;
          errMsg = (firstVal is List && firstVal.isNotEmpty)
              ? firstVal.first.toString()
              : firstVal?.toString();
        }
      }
      lastCustomOrderError = (errMsg != null && errMsg.trim().isNotEmpty)
          ? errMsg.trim()
          : 'Gagal mengirim pengajuan custom order. Silakan coba lagi.';
    } catch (e) {
      debugPrint('submitRFQ error: $e');
      lastCustomOrderError =
          'Tidak dapat terhubung ke server backend. Silakan coba lagi.';
    }

    notifyListeners();
    return false;
  }

  Future<OrderModel?> acceptCustomOrder(
    String id, {
    String? bankMethod,
    String? dpProof,
  }) async {
    lastCustomOrderError = null;
    try {
      final res = await ApiService.acceptCustomOrder(
        id,
        email: _userEmail,
        bankMethod: bankMethod,
        dpProof: dpProof,
      );
      if (res != null && res['success'] == true) {
        await loadOrdersFromBackend();
        await loadCustomOrdersFromBackend();

        final data = res['data'] is Map
            ? Map<String, dynamic>.from(res['data'] as Map)
            : null;
        final createdOrderId = data?['order_id']?.toString();
        final createdOrderCode = data?['order_code']?.toString();

        OrderModel? matchedOrder;
        for (final o in _orders) {
          if ((createdOrderId != null &&
                  createdOrderId.isNotEmpty &&
                  o.id == createdOrderId) ||
              (createdOrderCode != null &&
                  createdOrderCode.isNotEmpty &&
                  o.poNumber == createdOrderCode)) {
            matchedOrder = o;
            break;
          }
        }

        addNotification(
          'Penawaran Disetujui — PO Diterbitkan!',
          'Custom order berhasil dikonversi menjadi pesanan ${createdOrderCode ?? ''}. Silakan lanjutkan pembayaran DP 50%.',
        );
        notifyListeners();
        return matchedOrder;
      }

      lastCustomOrderError =
          res?['message']?.toString() ?? 'Gagal menyetujui penawaran harga.';
    } catch (e) {
      debugPrint('acceptCustomOrder error: $e');
      lastCustomOrderError = 'Tidak dapat terhubung ke server backend.';
    }
    notifyListeners();
    return null;
  }

  Future<bool> rejectCustomOrder(String id, {String? reason}) async {
    lastCustomOrderError = null;
    try {
      final res = await ApiService.rejectCustomOrder(id, reason: reason);
      if (res != null && res['success'] == true) {
        await loadCustomOrdersFromBackend();
        addNotification(
          'Penawaran Custom Order Ditolak',
          'Penawaran harga telah ditandai sebagai ditolak.',
        );
        notifyListeners();
        return true;
      }
      lastCustomOrderError =
          res?['message']?.toString() ?? 'Gagal menolak penawaran harga.';
    } catch (e) {
      debugPrint('rejectCustomOrder error: $e');
      lastCustomOrderError = 'Tidak dapat terhubung ke server backend.';
    }
    notifyListeners();
    return false;
  }

  // ==========================================
  // SERVICE TICKETS & BACKEND SYNC
  // ==========================================
  final List<ServiceTicketModel> _serviceTickets = [];
  List<ServiceTicketModel> get serviceTickets => _serviceTickets;

  final List<Map<String, dynamic>> _myCustomerMachines = [];
  List<Map<String, dynamic>> get myCustomerMachines {
    if (_myCustomerMachines.isNotEmpty) {
      return _myCustomerMachines;
    }
    // Dynamic fallback dari pesanan (_orders) jika cache backend belum terisi
    return _orders
        .map(
          (o) => {
            'order_id': o.id,
            'order_code': o.poNumber,
            'model': o.productName,
            'serial_number': o.serialNumber,
            'delivery_address': o.deliveryAddress,
            'is_warranty_active': o.isWarrantyActive,
            'warranty_expiry_date': o.warrantyExpiryDate,
            'purchase_date': o.orderDate,
            'category': o.category,
          },
        )
        .toList();
  }

  /// Memuat daftar unit mesin milik customer dari backend
  Future<void> loadMyCustomerMachines() async {
    try {
      final machines = await ApiService.fetchMyMachines();
      if (machines != null) {
        _myCustomerMachines.clear();
        _myCustomerMachines.addAll(machines);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadMyCustomerMachines error: $e');
    }
  }

  final List<Map<String, dynamic>> _availableServiceDates = [];
  List<Map<String, dynamic>> get availableServiceDates =>
      _availableServiceDates;

  /// Memuat kalender ketersediaan hari servis dan teknisi standby dari admin
  Future<void> loadAvailableServiceDates() async {
    try {
      final dates = await ApiService.fetchAvailableServiceDates(days: 30);
      if (dates != null && dates.isNotEmpty) {
        _availableServiceDates.clear();
        _availableServiceDates.addAll(dates);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadAvailableServiceDates error: $e');
    }
  }

  Future<void> loadServiceBookingsFromBackend() async {
    try {
      final list = await ApiService.fetchServiceBookings();
      if (list != null) {
        final parsed = <ServiceTicketModel>[];
        for (final item in list) {
          TicketStatus parsedStatus = TicketStatus.menungguVerifikasi;
          final statusStr = item['status']?.toString().toLowerCase() ?? '';
          if (statusStr.contains('menunggu') || statusStr.contains('pending')) {
            parsedStatus = TicketStatus.menungguVerifikasi;
          } else if (statusStr.contains('confirmed') ||
              statusStr.contains('jadwal') ||
              statusStr.contains('dijadwalkan')) {
            parsedStatus = TicketStatus.dijadwalkan;
          } else if (statusStr.contains('otw')) {
            parsedStatus = TicketStatus.teknisiOtw;
          } else if (statusStr.contains('pengerjaan') ||
              statusStr.contains('proses')) {
            parsedStatus = TicketStatus.dalamPengerjaan;
          } else if (statusStr.contains('selesai')) {
            parsedStatus = TicketStatus.selesai;
          } else if (statusStr.contains('batal')) {
            parsedStatus = TicketStatus.dibatalkan;
          } else {
            parsedStatus = TicketStatus.menungguVerifikasi;
          }

          ServiceTicketType parsedType = ServiceTicketType.maintenanceRutin;
          final typeStr = item['service_type']?.toString().toLowerCase() ?? '';
          if (typeStr.contains('kalibrasi')) {
            parsedType = ServiceTicketType.kalibrasiBoiler;
          } else if (typeStr.contains('repair') ||
              typeStr.contains('perbaikan')) {
            parsedType = ServiceTicketType.repairMesin;
          } else if (typeStr.contains('emergency')) {
            parsedType = ServiceTicketType.emergencyService;
          }

          final techName = item['technician_name']?.toString();
          final techPhone = item['technician_phone']?.toString();

          parsed.add(
            ServiceTicketModel(
              id: item['id']?.toString() ?? '',
              orderId: item['order_id']?.toString(),
              ticketNumber: item['ticket_number']?.toString() ?? 'SRV-2026',
              companyName:
                  item['company_name']?.toString() ?? 'PT Kopi Nusantara Jaya',
              serialNumber: item['serial_number']?.toString() ?? '',
              machineModel:
                  item['machine_model']?.toString() ?? 'Mesin Industri',
              type: parsedType,
              preferredDate: item['preferred_date']?.toString() ?? '-',
              preferredTime: item['preferred_time']?.toString() ?? '',
              address: item['address']?.toString() ?? '',
              issueDescription: item['issue_description']?.toString() ?? '',
              status: parsedStatus,
              technicianName:
                  (techName != null &&
                      techName.isNotEmpty &&
                      techName != 'null')
                  ? techName
                  : null,
              technicianPhone:
                  (techPhone != null &&
                      techPhone.isNotEmpty &&
                      techPhone != 'null')
                  ? techPhone
                  : null,
              adminNotes: item['admin_notes']?.toString(),
              photoUrl: item['photo_url']?.toString(),
              createdAt: item['created_at']?.toString(),
            ),
          );
        }

        _serviceTickets.clear();
        _serviceTickets.addAll(parsed);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadServiceBookingsFromBackend error: $e');
    }
  }

  String? lastServiceError;

  Future<bool> createServiceTicket({
    required String serialNumber,
    required String machineModel,
    String? orderId,
    required ServiceTicketType type,
    required String preferredDate,
    String preferredTime = '',
    required String address,
    required String issueDescription,
    String? photo,
  }) async {
    lastServiceError = null;
    String typeStr = 'maintenance_rutin';
    switch (type) {
      case ServiceTicketType.maintenanceRutin:
        typeStr = 'maintenance_rutin';
        break;
      case ServiceTicketType.kalibrasiBoiler:
        typeStr = 'kalibrasi';
        break;
      case ServiceTicketType.repairMesin:
        typeStr = 'repair';
        break;
      case ServiceTicketType.emergencyService:
        typeStr = 'emergency';
        break;
    }

    try {
      final res = await ApiService.bookingService(
        serialNumber: serialNumber,
        machineModel: machineModel,
        orderId: orderId,
        serviceType: typeStr,
        scheduledDate: preferredDate,
        scheduledTime: preferredTime,
        address: address,
        issueDescription: issueDescription,
        companyName: _companyName,
        photo: photo,
      );

      if (res != null && res['success'] == true) {
        addNotification(
          'Booking Servis Terkirim',
          'Permintaan booking servis untuk unit $serialNumber pada $preferredDate berhasil diajukan. Status Pending menunggu konfirmasi admin pabrik.',
        );
        // Refresh riwayat & tanggal secara non-blocking agar UI langsung selesai loading
        unawaited(loadServiceBookingsFromBackend());
        unawaited(loadAvailableServiceDates());
        notifyListeners();
        return true;
      }

      String? errorMsg = res?['message']?.toString();
      if ((errorMsg == null || errorMsg.trim().isEmpty) &&
          res?['errors'] is Map) {
        final errorsMap = res!['errors'] as Map;
        if (errorsMap.isNotEmpty) {
          final firstVal = errorsMap.values.first;
          if (firstVal is List && firstVal.isNotEmpty) {
            errorMsg = firstVal.first.toString();
          } else {
            errorMsg = firstVal?.toString();
          }
        }
      }

      lastServiceError = (errorMsg != null && errorMsg.trim().isNotEmpty)
          ? errorMsg.trim()
          : 'Gagal menjadwalkan servis. Silakan periksa kembali tanggal atau data Anda.';
    } catch (e) {
      debugPrint('createServiceTicket error: $e');
      lastServiceError = 'Tidak dapat terhubung ke server. Silakan coba lagi.';
    }

    notifyListeners();
    return false;
  }

  void updateTicketStatus(
    String ticketId,
    TicketStatus newStatus,
    String technician,
  ) {
    final index = _serviceTickets.indexWhere((t) => t.id == ticketId);
    if (index != -1) {
      _serviceTickets[index].status = newStatus;
      if (technician.isNotEmpty) {
        _serviceTickets[index].technicianName = technician;
      }
      addNotification(
        'Update Tiket Servis',
        'Status tiket ${_serviceTickets[index].ticketNumber} telah diubah ke: ${_serviceTickets[index].statusTitle}.',
      );
      notifyListeners();
    }
  }

  // ==========================================
  // WARRANTY CLAIMS & BACKEND SYNC
  // ==========================================
  final List<WarrantyClaimModel> _warrantyClaims = [];
  List<WarrantyClaimModel> get warrantyClaims => _warrantyClaims;
  String? lastWarrantyError;

  /// Daftar klaim garansi yang telah disetujui & memiliki jadwal kunjungan perbaikan teknisi
  List<WarrantyClaimModel> get scheduledWarrantyVisits =>
      _warrantyClaims.where((c) => c.hasScheduledVisit).toList();

  Future<void> loadWarrantyClaimsFromBackend() async {
    try {
      final list = await ApiService.fetchWarrantyClaims();
      if (list != null) {
        final parsed = <WarrantyClaimModel>[];
        for (final item in list) {
          parsed.add(
            WarrantyClaimModel(
              id: item['id']?.toString() ?? '',
              orderId: item['order_id']?.toString(),
              claimNumber: item['claim_number']?.toString() ?? 'CLM-2026',
              serialNumber: item['serial_number']?.toString() ?? '',
              machineModel:
                  item['machine_model']?.toString() ?? 'Mesin Industri MDI',
              purchaseDate: item['purchase_date']?.toString() ?? '-',
              damageDescription: item['damage_description']?.toString() ?? '',
              photoPath:
                  item['photo_path']?.toString() ?? 'bukti_kerusakan.jpg',
              fileType: item['file_type']?.toString() ?? 'image',
              status:
                  item['status_label']?.toString() ??
                  (item['status']?.toString() ?? 'Dalam Peninjauan'),
              verificationStatus:
                  item['verification_status']?.toString() ??
                  'menunggu_verifikasi',
              warrantyStatus:
                  item['warranty_status']?.toString() ?? 'dalam_garansi',
              scheduledVisitDate: item['scheduled_visit_date']?.toString(),
              scheduledVisitTime: item['scheduled_visit_time']?.toString(),
              visitAddress: item['visit_address']?.toString(),
              technicianName: item['technician_name']?.toString(),
              technicianPhone: item['technician_phone']?.toString(),
              responseNotes: item['response_notes']?.toString(),
              createdAt: item['created_at']?.toString(),
            ),
          );
        }

        _warrantyClaims.clear();
        _warrantyClaims.addAll(parsed);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadWarrantyClaimsFromBackend error: $e');
    }
  }

  Future<bool> submitWarrantyClaim({
    required String serialNumber,
    String? machineModel,
    String? orderId,
    required String purchaseDate,
    required String damageDescription,
    required String photoPath,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
    String? address,
  }) async {
    lastWarrantyError = null;
    try {
      final res = await ApiService.submitWarrantyClaim(
        serialNumber: serialNumber,
        machineModel: machineModel,
        orderId: orderId,
        purchaseDate: purchaseDate,
        damageDescription: damageDescription,
        photo: photoPath,
        filePath: filePath,
        fileBytes: fileBytes,
        fileName: fileName,
        address: address,
      );

      if (res != null && res['success'] == true) {
        addNotification(
          'Klaim Garansi Diterima Pabrik',
          'Pengajuan klaim unit $serialNumber berhasil dikirim. Tim Engineering sedang memeriksa keabsahan bukti foto/video.',
        );
        await loadWarrantyClaimsFromBackend();
        return true;
      }

      lastWarrantyError =
          res?['message']?.toString() ??
          'Gagal mengirim klaim garansi ke server.';
    } catch (e) {
      debugPrint('submitWarrantyClaim error: $e');
      lastWarrantyError = 'Terjadi kesalahan saat mengirim klaim garansi.';
    }

    notifyListeners();
    return false;
  }

  // Spareparts
  final List<SparepartModel> _spareparts = MockData.initialSpareparts;
  List<SparepartModel> get spareparts => _spareparts;

  // Notifications
  final List<AppNotification> _notifications = [];
  List<AppNotification> get notifications => _notifications;

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  void addNotification(String title, String message) {
    _notifications.insert(
      0,
      AppNotification(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        message: message,
        time: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void markAllNotificationsAsRead() {
    for (var n in _notifications) {
      n.isRead = true;
    }
    notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1 && !_notifications[idx].isRead) {
      _notifications[idx].isRead = true;
      notifyListeners();
    }
  }
}
