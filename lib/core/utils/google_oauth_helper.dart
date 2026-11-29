import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../../providers/app_state.dart';
import '../../screens/user/auth/activation_code_screen.dart';
import '../../screens/user/auth/complete_profile_screen.dart';

class GoogleOAuthHelper {
  /// Memulai Google OAuth 2.0 resmi via browser/Custom Tabs + polling hasil callback dari backend Laravel.
  static Future<void> startGoogleOAuth(
    BuildContext context,
    AppState appState,
  ) async {
    final initRes = await ApiService.initGoogleOAuth();

    if (!context.mounted) return;

    if (initRes['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            initRes['message'] ?? 'Gagal memulai autentikasi Google.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final authUrl = initRes['auth_url']?.toString() ?? '';
    final state = initRes['state']?.toString() ?? '';

    if (authUrl.isEmpty || state.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('URL autentikasi Google tidak valid.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final uri = Uri.tryParse(authUrl);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memulai autentikasi Google. Silakan coba lagi.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!context.mounted) return;

    if (!launched) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal membuka browser untuk login Google.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // Tampilkan dialog StatefulWidget + WidgetsBindingObserver agar hanya pop saat app sudah kembali ke foreground
    final finalResult = await showDialog<Map<String, dynamic>?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GoogleOAuthWaitingDialog(stateToken: state),
    );

    if (!context.mounted || finalResult == null) return;

    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!context.mounted) return;

    final status = finalResult['status']?.toString() ?? 'failed';
    final message = finalResult['message']?.toString();

    if (status == 'needs_activation') {
      final email = finalResult['email']?.toString() ?? '';
      if (email.isNotEmpty) {
        appState.setPendingActivationEmail(email);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message ??
                'Kode aktivasi 10 digit telah dikirim ke email Google Anda.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ActivationCodeScreen(email: email),
        ),
      );
    } else if (status == 'needs_profile') {
      appState.setPendingActivationEmail(null);
      appState.applyGoogleOAuthSession(finalResult);
      final user = finalResult['user'] as Map?;
      final email = user?['email']?.toString() ?? '';
      final name = user?['name']?.toString() ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message ??
                'Silakan lengkapi Nama Lengkap, No. Telepon, dan Alamat Lengkap Anda.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CompleteProfileScreen(
            email: email,
            initialName: name,
          ),
        ),
      );
    } else if (status == 'completed') {
      appState.setPendingActivationEmail(null);
      appState.applyGoogleOAuthSession(finalResult);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message ?? 'Berhasil masuk dengan Google!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message ?? 'Autentikasi Google gagal. Silakan coba lagi.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}

class _GoogleOAuthWaitingDialog extends StatefulWidget {
  final String stateToken;

  const _GoogleOAuthWaitingDialog({required this.stateToken});

  @override
  State<_GoogleOAuthWaitingDialog> createState() =>
      _GoogleOAuthWaitingDialogState();
}

class _GoogleOAuthWaitingDialogState extends State<_GoogleOAuthWaitingDialog>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  bool _isPolling = false;
  bool _hasPopped = false;
  bool _isAppResumed = true;
  Map<String, dynamic>? _pendingResult;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkStatus(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppResumed = true;
      if (_pendingResult != null) {
        _safePop(_pendingResult);
      } else {
        // Langsung cek status saat user kembali dari Chrome tanpa tunggu 2 detik
        _checkStatus();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _isAppResumed = false;
    }
  }

  void _safePop(Map<String, dynamic>? result) {
    if (_hasPopped || !mounted) return;
    _hasPopped = true;
    _pollTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop(result);
      }
    });
  }

  Future<void> _checkStatus() async {
    if (_isPolling || _hasPopped || !mounted) return;
    _isPolling = true;

    try {
      _elapsedSeconds += 2;
      if (_elapsedSeconds >= 180) {
        final expired = {
          'success': false,
          'status': 'expired',
          'message': 'Waktu autentikasi Google habis. Silakan coba lagi.',
        };
        if (_isAppResumed) {
          _safePop(expired);
        } else {
          _pendingResult = expired;
          _pollTimer?.cancel();
        }
        return;
      }

      final statusRes = await ApiService.pollGoogleOAuthStatus(
        widget.stateToken,
      );
      final status = statusRes['status']?.toString() ?? 'pending';

      if (status != 'pending') {
        _pollTimer?.cancel();
        if (_isAppResumed) {
          _safePop(statusRes);
        } else {
          // Tunggu sampai user benar-benar kembali dari Chrome ke aplikasi
          _pendingResult = statusRes;
        }
      }
    } finally {
      _isPolling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: Colors.white,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Menunggu Autentikasi Google',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pilih akun Google Anda di browser, lalu kembali ke aplikasi ini untuk melanjutkan.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => _safePop(null),
            child: Text(
              'Batalkan',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
