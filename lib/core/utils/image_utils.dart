import 'dart:convert';
import 'dart:io' as io;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

class ImageUtils {
  static Future<io.File> compressImage(io.File file, {int quality = 78, int minWidth = 1080, int minHeight = 1080}) async {
    if (kIsWeb) return file;
    try {
      final tempDir = await getTemporaryDirectory();
      final outPath = '${tempDir.path}${io.Platform.pathSeparator}vortex_${DateTime.now().microsecondsSinceEpoch}.webp';

      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        outPath,
        quality: quality,
        format: CompressFormat.webp,
        minWidth: minWidth,
        minHeight: minHeight,
      );
      if (result != null) {
        return io.File(result.path);
      }
    } catch (e) {
      debugPrint('Error compressing image to WebP: $e');
    }
    return file;
  }

  static bool isBase64Image(String path) {
    return path.startsWith('data:image/') && path.contains(';base64,');
  }

  static bool isLocalFile(String path) {
    return !path.startsWith('http://') &&
        !path.startsWith('https://') &&
        !path.startsWith('data:');
  }

  static final Map<String, Uint8List> _base64Cache = {};

  static Uint8List decodeBase64Image(String path) {
    if (_base64Cache.containsKey(path)) {
      return _base64Cache[path]!;
    }
    final base64Part = path.split(';base64,').last;
    final bytes = base64Decode(base64Part);
    _base64Cache[path] = bytes;
    return bytes;
  }

  static ImageProvider getUniversalImageProvider(String url) {
    if (isBase64Image(url)) {
      try {
        return MemoryImage(decodeBase64Image(url));
      } catch (e) {
        debugPrint('Error decoding base64 image: $e');
        return const NetworkImage('https://picsum.photos/200');
      }
    } else if (isLocalFile(url)) {
      return FileImage(io.File(url));
    }
    return CachedNetworkImageProvider(url);
  }

  static Widget buildUniversalImage(
    String url, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
    Widget Function(BuildContext, String, dynamic)? errorWidget,
    Widget Function(BuildContext, String)? placeholder,
  }) {
    if (isBase64Image(url)) {
      try {
        final bytes = decodeBase64Image(url);
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) {
            if (errorWidget != null) {
              return errorWidget(context, url, error);
            }
            return Container(
              color: Colors.grey.shade900,
              child: const Icon(Icons.broken_image, color: Colors.grey),
            );
          },
        );
      } catch (e) {
        if (errorWidget != null) {
          return Builder(
            builder: (context) => errorWidget(context, url, e),
          );
        }
        return Container(
          color: Colors.grey.shade900,
          child: const Icon(Icons.broken_image, color: Colors.grey),
        );
      }
    } else if (isLocalFile(url)) {
      return Image.file(
        io.File(url),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) {
          if (errorWidget != null) {
            return errorWidget(context, url, error);
          }
          return Container(
            color: Colors.grey.shade900,
            child: const Icon(Icons.broken_image, color: Colors.grey),
          );
        },
      );
    }

    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      placeholder: placeholder,
      errorWidget: errorWidget,
    );
  }
}
