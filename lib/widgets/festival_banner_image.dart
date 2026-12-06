import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

final Map<String, Uint8List> _base64ImageCache = {};

/// Decodes and caches base64 data URIs or raw base64 strings in memory so
/// repeated widget rebuilds and animations never re-decode images on the UI thread.
Uint8List? decodeBase64Cached(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final key = raw.trim();
  final cached = _base64ImageCache[key];
  if (cached != null) return cached;
  try {
    final base64String = key.contains(',') ? key.split(',').last : key;
    final bytes = base64Decode(base64String);
    _base64ImageCache[key] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// Robust universal widget for displaying festival banner images.
/// Safely handles:
/// - Base64 Data URIs (`data:image/...;base64,...` and `data:application/octet-stream;base64,...`)
/// - Remote HTTP/HTTPS URLs
/// - Local File system paths (iOS / Android)
/// Includes error handling on all decoders to prevent crashes or blank cards.
Widget buildFestivalBannerImage(
  String? bannerPath, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  Widget? fallbackWidget,
}) {
  if (bannerPath == null || bannerPath.trim().isEmpty) {
    return fallbackWidget ?? const SizedBox.shrink();
  }

  final cleanPath = bannerPath.trim();

  // 1. Data URI (Base64) - cached in memory to eliminate UI thread decode hitches
  if (cleanPath.startsWith('data:')) {
    try {
      Uint8List? bytes = _base64ImageCache[cleanPath];
      if (bytes == null) {
        final base64String =
            cleanPath.contains(',') ? cleanPath.split(',').last : cleanPath;
        bytes = base64Decode(base64String);
        _base64ImageCache[cleanPath] = bytes;
      }
      return Image.memory(
        bytes,
        fit: fit,
        width: width,
        height: height,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) {
          return fallbackWidget ?? const SizedBox.shrink();
        },
      );
    } catch (_) {
      return fallbackWidget ?? const SizedBox.shrink();
    }
  }

  // 2. Remote Network URL
  if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
    return Image.network(
      cleanPath,
      fit: fit,
      width: width,
      height: height,
      cacheWidth: 900,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return Container(
          width: width,
          height: height,
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1A1432)
              : const Color(0xFFE9E0F2),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return fallbackWidget ?? const SizedBox.shrink();
      },
    );
  }

  // 3. Asset Image (bundled in app)
  if (cleanPath.startsWith('assets/')) {
    return Image.asset(
      cleanPath,
      fit: fit,
      width: width,
      height: height,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) {
        return fallbackWidget ?? const SizedBox.shrink();
      },
    );
  }

  // 4. Local File Path (Mobile / Desktop)
  if (!kIsWeb) {
    try {
      final file = File(cleanPath);
      return Image.file(
        file,
        fit: fit,
        width: width,
        height: height,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) {
          return fallbackWidget ?? const SizedBox.shrink();
        },
      );
    } catch (_) {
      return fallbackWidget ?? const SizedBox.shrink();
    }
  }

  return fallbackWidget ?? const SizedBox.shrink();
}
