import 'package:flutter/foundation.dart';

/// Lightweight stream/music logger adapted from Sine's LogService.
class MusicLogService {
  MusicLogService._();

  static void d(String tag, String message) {
    if (kDebugMode) debugPrint('[DEBUG][$tag] $message');
  }

  static void i(String tag, String message) {
    if (kDebugMode) debugPrint('[INFO][$tag] $message');
  }

  static void w(String tag, String message) {
    if (kDebugMode) debugPrint('[WARN][$tag] $message');
  }

  static void e(String tag, String message, [Object? err]) {
    if (kDebugMode) debugPrint('[ERROR][$tag] $message ${err ?? ''}');
  }

  static void stream(String tag, String message) {
    if (kDebugMode) debugPrint('[STREAM][$tag] $message');
  }
}
