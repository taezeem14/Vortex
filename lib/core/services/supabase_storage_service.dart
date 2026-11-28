import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseStorageService {
  static SupabaseClient get _supabase => Supabase.instance.client;
  static const String bucketName = 'vortex-media';

  /// Streams a File to Supabase Storage (`vortex-media` bucket) without loading
  /// large videos fully into RAM, falling back to Firebase Storage if needed.
  static Future<String> uploadFile(File file, String path) async {
    final ext = _extractExtension(path);
    final contentType = _contentTypeForExtension(ext);

    try {
      await _supabase.storage.from(bucketName).upload(
            path,
            file,
            fileOptions: FileOptions(
              upsert: true,
              contentType: contentType,
            ),
          );

      final publicUrl = _supabase.storage.from(bucketName).getPublicUrl(path);
      debugPrint('Uploaded to Supabase Storage: $publicUrl');
      return publicUrl;
    } catch (e) {
      debugPrint('Supabase Storage upload error ($e). Falling back to Firebase Storage...');
      try {
        final ref = FirebaseStorage.instance.ref().child(path);
        final task = await ref.putFile(
          file,
          SettableMetadata(contentType: contentType),
        );
        final fallbackUrl = await task.ref.getDownloadURL();
        debugPrint('Uploaded to Firebase Storage fallback: $fallbackUrl');
        return fallbackUrl;
      } catch (fbError) {
        debugPrint('Firebase Storage fallback also failed: $fbError');
        rethrow;
      }
    }
  }

  /// Uploads raw bytes (Web-safe) to Supabase Storage with Firebase Storage fallback.
  static Future<String> uploadBytes(Uint8List bytes, String path) async {
    final ext = _extractExtension(path);
    final contentType = _contentTypeForExtension(ext);

    try {
      await _supabase.storage.from(bucketName).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: contentType,
            ),
          );
      return _supabase.storage.from(bucketName).getPublicUrl(path);
    } catch (e) {
      debugPrint('Supabase Storage uploadBytes error ($e). Falling back to Firebase Storage...');
      final ref = FirebaseStorage.instance.ref().child(path);
      final task = await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      return await task.ref.getDownloadURL();
    }
  }

  static String _extractExtension(String path) {
    final clean = path.split('?').first;
    final lastDot = clean.lastIndexOf('.');
    if (lastDot == -1 || lastDot == clean.length - 1) return '';
    return clean.substring(lastDot + 1).toLowerCase();
  }

  static String _contentTypeForExtension(String ext) {
    switch (ext) {
      case 'm4a':
        return 'audio/mp4';
      case 'mp3':
        return 'audio/mpeg';
      case 'aac':
        return 'audio/aac';
      case 'wav':
        return 'audio/wav';
      case 'ogg':
        return 'audio/ogg';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
        return 'image/heic';
      case 'heif':
        return 'image/heif';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}
