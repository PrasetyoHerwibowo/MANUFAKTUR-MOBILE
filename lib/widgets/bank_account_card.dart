import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/models/company_info.dart';
import '../core/theme/app_colors.dart';
import '../providers/app_state.dart';

/// Daftar pilihan rekening bank tujuan pembayaran dengan desain seragam di seluruh aplikasi.
/// Data rekening mengikuti profil perusahaan dari backend.
///
/// Gunakan [selectedLabel] (contoh: `BCA Corporate (088-2930-112)`) dan [onChanged]
/// untuk mengelola pilihan. Jika [onChanged] null, kartu tampil hanya sebagai informasi.
class BankAccountSelector extends StatelessWidget {
  final String? heading;
  final String? description;
  final String? selectedLabel;
  final ValueChanged<BankAccountInfo>? onChanged;

  const BankAccountSelector({
    super.key,
    this.heading,
    this.description,
    this.selectedLabel,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accounts = context.watch<AppState>().company.bankAccounts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading != null) ...[
          Text(
            heading!,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (description != null) ...[
          Text(
            description!,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
        ],
        for (final account in accounts) ...[
          BankAccountCard(
            account: account,
            selected: selectedLabel != null && selectedLabel == account.label,
            selectable: onChanged != null,
            onTap: onChanged == null ? null : () => onChanged!(account),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Kartu satu rekening bank: nama bank, nomor rekening, atas nama, dan tombol salin.
/// Menekan tombol salin, nomor rekening, atau kartu (jika non-selectable) menyalin nomor rekening.
class BankAccountCard extends StatefulWidget {
  final BankAccountInfo account;
  final bool selected;
  final bool selectable;
  final VoidCallback? onTap;

  const BankAccountCard({
    super.key,
    required this.account,
    this.selected = false,
    this.selectable = false,
    this.onTap,
  });

  @override
  State<BankAccountCard> createState() => _BankAccountCardState();
}

class _BankAccountCardState extends State<BankAccountCard> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final number = widget.account.rawNumber.isNotEmpty
        ? widget.account.rawNumber
        : widget.account.accountNumber.trim();
    await Clipboard.setData(ClipboardData(text: number));
    HapticFeedback.lightImpact();

    if (!mounted) return;
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('No. rekening ${widget.account.shortName} ($number) disalin'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final highlight = widget.selectable && widget.selected;
    return Material(
      color: highlight ? AppColors.surfaceVariant : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: widget.selectable ? widget.onTap : _copy,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlight ? AppColors.primary : AppColors.border,
              width: highlight ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.bankName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    GestureDetector(
                      onTap: _copy,
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        account.accountNumber,
                        style: GoogleFonts.robotoMono(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'a.n. ${account.holder}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _copy,
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: _copied
                        ? AppColors.success.withValues(alpha: 0.12)
                        : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _copied
                          ? AppColors.success.withValues(alpha: 0.45)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _copied ? Icons.check_rounded : Icons.copy_rounded,
                        size: 14,
                        color: _copied ? AppColors.success : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _copied ? 'Disalin' : 'Salin',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _copied ? AppColors.success : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.selectable) ...[
                const SizedBox(width: 8),
                Icon(
                  widget.selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: widget.selected ? AppColors.primary : AppColors.textMuted,
                  size: 22,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
