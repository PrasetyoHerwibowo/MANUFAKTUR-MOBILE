import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/file_picker_helper.dart';

/// Kartu unggah berkas (foto / video / PDF) dengan tampilan seragam di seluruh aplikasi.
///
/// Tiga kondisi: kosong, sedang memproses/mengunggah ([isLoading]), dan berkas terpilih ([file]).
/// Tombol hanya aktif saat tidak [isLoading], sehingga customer tidak bisa menekan ganda.
class UploadFieldCard extends StatelessWidget {
  final String title;
  final String formatHint;
  final UploadResult? file;
  final bool isLoading;
  final String loadingLabel;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;
  final IconData icon;

  const UploadFieldCard({
    super.key,
    required this.title,
    required this.formatHint,
    required this.onPick,
    this.file,
    this.onRemove,
    this.isLoading = false,
    this.loadingLabel = 'Memproses berkas...',
    this.icon = Icons.cloud_upload_outlined,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) return _buildLoading();
    if (file != null) return _buildPicked(context, file!);
    return _buildEmpty();
  }

  Widget _frame({required Widget child, Color? borderColor, VoidCallback? onTap}) {
    return Material(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor ?? AppColors.border),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return _frame(
      onTap: onPick,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, color: AppColors.textSecondary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatHint,
                  style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(Icons.add_circle_outline_rounded, color: AppColors.textSecondary, size: 22),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return _frame(
      child: Row(
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loadingLabel,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Mohon tunggu, jangan tutup halaman ini.',
                  style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPicked(BuildContext context, UploadResult f) {
    return _frame(
      borderColor: AppColors.success.withValues(alpha: 0.5),
      child: Row(
        children: [
          _thumb(f),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 13, color: AppColors.success),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Terverifikasi • ${f.fileSize}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ganti berkas',
            visualDensity: VisualDensity.compact,
            onPressed: onPick,
            icon: const Icon(Icons.sync_rounded, size: 20, color: AppColors.textSecondary),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Hapus berkas',
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error),
            ),
        ],
      ),
    );
  }

  Widget _thumb(UploadResult f) {
    Widget inner;
    if (f.isImage && f.fileBytes != null) {
      inner = Image.memory(f.fileBytes!, fit: BoxFit.cover);
    } else if (f.isImage && f.filePath != null && !kIsWeb && File(f.filePath!).existsSync()) {
      inner = Image.file(File(f.filePath!), fit: BoxFit.cover);
    } else {
      inner = Icon(
        f.isVideo ? Icons.videocam_rounded : (f.isPdf ? Icons.picture_as_pdf_rounded : Icons.insert_drive_file_rounded),
        color: f.isPdf ? AppColors.error : AppColors.textSecondary,
        size: 24,
      );
    }
    return Container(
      width: 44,
      height: 44,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(child: inner),
    );
  }
}
