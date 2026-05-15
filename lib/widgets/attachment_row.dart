import 'package:flutter/material.dart';

import '../theme/tokens.dart';

// Extension badge color map per DESIGN_TOKENS.md § Attachment colors
// PDF → #D14545 on #FBE6E6, PNG → blue on blueSoft, JPG/JPEG → amber on amberSoft
class _ExtColors {
  const _ExtColors({required this.text, required this.bg});
  final Color text;
  final Color bg;
}

_ExtColors _extColors(String ext) {
  switch (ext.toLowerCase()) {
    case 'pdf':
      return const _ExtColors(text: Color(0xFFD14545), bg: Color(0xFFFBE6E6));
    case 'png':
      return const _ExtColors(text: AppColors.blue, bg: AppColors.blueSoft);
    case 'jpg':
    case 'jpeg':
      return const _ExtColors(text: AppColors.amber, bg: AppColors.amberSoft);
    default:
      return const _ExtColors(text: AppColors.textMuted, bg: AppColors.surfaceAlt);
  }
}

String _formatBytes(int? bytes) {
  if (bytes == null || bytes == 0) return '';
  if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

/// Reusable attachment list row — matches COMPONENTS.md § AttachmentRow.
/// Used in ItemDetailScreen and Add Item flow.
class AttachmentRow extends StatelessWidget {
  const AttachmentRow({
    super.key,
    required this.filename,
    this.sizeBytes,
    required this.extension,
    this.onKebabTap,
  });

  final String filename;
  final int? sizeBytes;

  /// Extension without leading dot, e.g. "pdf", "png", "jpg".
  final String extension;

  /// Called when the ··· kebab is tapped.
  final VoidCallback? onKebabTap;

  @override
  Widget build(BuildContext context) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final colors = _extColors(ext);
    final sizeStr = _formatBytes(sizeBytes);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Extension badge — 32×32, radius 8
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: AppRadius.smBorder,
            ),
            alignment: Alignment.center,
            child: Text(
              ext.toUpperCase(),
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: colors.text,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          // Filename + size
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  filename,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                    height: 1.2,
                  ),
                ),
                if (sizeStr.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    sizeStr,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Kebab
          GestureDetector(
            onTap: onKebabTap,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs, AppSpacing.xs, AppSpacing.xs),
              child: Text(
                '···',
                style: TextStyle(
                  fontSize: 18,
                  letterSpacing: 1,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
