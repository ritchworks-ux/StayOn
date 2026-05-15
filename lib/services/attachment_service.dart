import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class AttachmentPickResult {
  const AttachmentPickResult({required this.name, required this.path});

  final String name;
  final String path;
}

class AttachmentService {
  static const _uuid = Uuid();

  // Allowlist of safe extensions — no executables, scripts, or archives.
  static const _allowedExtensions = [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'pdf',
    'doc',
    'docx',
  ];

  // 50 MB ceiling prevents storage exhaustion.
  static const _maxFileSizeBytes = 52428800;

  static Future<AttachmentPickResult?> takePhoto() async {
    if (kIsWeb) return null;
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (photo == null) return null;
      return _copyToAppStorage(File(photo.path), photo.name);
    } catch (error) {
      debugPrint('StayOn: takePhoto failed. $error');
      return null;
    }
  }

  static Future<AttachmentPickResult?> pickImage() async {
    if (kIsWeb) return null;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (image == null) return null;
      return _copyToAppStorage(File(image.path), image.name);
    } catch (error) {
      debugPrint('StayOn: pickImage failed. $error');
      return null;
    }
  }

  static Future<AttachmentPickResult?> pickFile() async {
    if (kIsWeb) return null;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: false,
        withReadStream: false,
      );
      final picked = result?.files.firstOrNull;
      if (picked == null || picked.path == null) return null;
      if (!_isAllowedExtension(picked.extension)) return null;
      return _copyToAppStorage(File(picked.path!), picked.name);
    } catch (error) {
      debugPrint('StayOn: pickFile failed. $error');
      return null;
    }
  }

  // Copies the source file into the app's sandboxed documents directory,
  // renaming it to a UUID to prevent path-traversal via crafted filenames.
  static Future<AttachmentPickResult?> _copyToAppStorage(
    File source,
    String originalName,
  ) async {
    try {
      final fileSize = await source.length();
      if (fileSize > _maxFileSizeBytes) {
        debugPrint('StayOn: Attachment rejected — exceeds 50 MB limit.');
        return null;
      }

      final docsDir = await getApplicationDocumentsDirectory();
      final attachDir = Directory(p.join(docsDir.path, 'stayon_attachments'));
      if (!await attachDir.exists()) {
        await attachDir.create(recursive: true);
      }

      final ext = p.extension(originalName).toLowerCase();
      final rawExt = ext.replaceFirst('.', '');
      final safeExt = _isAllowedExtension(rawExt) ? ext : '';

      // Sanitize the display name: keep alphanumerics, spaces, hyphens, underscores.
      final baseName = p.basenameWithoutExtension(originalName)
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\s]'), '_')
          .trim();
      final displayName =
          '${baseName.isEmpty ? 'attachment' : baseName}$safeExt';

      // Storage uses UUID so the filesystem name is never attacker-controlled.
      final storageName = '${_uuid.v4()}$safeExt';
      final dest = File(p.join(attachDir.path, storageName));
      await source.copy(dest.path);

      return AttachmentPickResult(name: displayName, path: dest.path);
    } catch (error) {
      debugPrint('StayOn: _copyToAppStorage failed. $error');
      return null;
    }
  }

  static bool _isAllowedExtension(String? ext) {
    if (ext == null) return false;
    return _allowedExtensions.contains(ext.trim().toLowerCase());
  }

  static bool isImagePath(String path) {
    final lower = path.trim().toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif');
  }
}
