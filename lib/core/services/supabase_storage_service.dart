import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseStorageService {
  static SupabaseClient get _supabase => Supabase.instance.client;
  static const String bucketName = 'vortex-media';

  /// Uploads a file to Supabase Storage (vortex-media bucket) and returns its public URL.
  /// Falls back to Firebase Storage if Supabase bucket RLS blocks anonymous client uploads.
  static Future<String> uploadFile(File file, String path) async {
    final ext = path.split('.').last.toLowerCase();
    final contentType = _contentTypeForExtension(ext);

    try {
      final bytes = await file.readAsBytes();
      await _supabase.storage.from(bucketName).uploadBinary(
            path,
            bytes,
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

  static String _contentTypeForExtension(String ext) {
    switch (ext) {
      case 'm4a':
        return 'audio/mp4';
      case 'mp3':
        return 'audio/mpeg';
      case 'mp4':
        return 'video/mp4';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}
