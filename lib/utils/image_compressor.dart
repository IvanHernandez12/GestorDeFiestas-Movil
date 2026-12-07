/*
 * @empresa Bigbitbyte
 * @descripción Redimensiona y comprime fotografías de cámara antes de subirlas al backend.
 */

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

typedef CompressImageCallback =
    Future<Uint8List?> Function(
      String filePath, {
      required int maxWidth,
      required int maxHeight,
      required int quality,
    });

class ImageCompressor {
  ImageCompressor({
    CompressImageCallback? compressCallback,
    this.tempDirectory,
  }) : _compressCallback = compressCallback ?? _defaultCompress;

  static const int maxDimension = 1280;
  static const int initialQuality = 80;
  static const int maxSizeBytes = 1992294; // 1.9 MB (1.9 * 1024 * 1024)
  static const List<int> qualitySteps = <int>[80, 65, 50, 35, 25];

  final CompressImageCallback _compressCallback;
  final Directory? tempDirectory;

  static Future<Uint8List?> _defaultCompress(
    String filePath, {
    required int maxWidth,
    required int maxHeight,
    required int quality,
  }) {
    return FlutterImageCompress.compressWithFile(
      filePath,
      minWidth: maxWidth,
      minHeight: maxHeight,
      quality: quality,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
    );
  }

  /// Redimensiona [sourceFile] a un máximo de 1280 px por lado y lo comprime en
  /// JPEG comenzando en calidad 80%, reduciendo calidad si excede 1.9 MB.
  Future<File> compressForUpload(File sourceFile) async {
    if (!sourceFile.existsSync()) {
      throw const ImageCompressionException(
        'No se encontró la fotografía capturada.',
      );
    }

    Uint8List? selectedBytes;
    for (final quality in qualitySteps) {
      final compressed = await _compressCallback(
        sourceFile.absolute.path,
        maxWidth: maxDimension,
        maxHeight: maxDimension,
        quality: quality,
      );

      if (compressed == null || compressed.isEmpty) {
        continue;
      }

      selectedBytes = compressed;
      if (compressed.lengthInBytes <= maxSizeBytes) {
        break;
      }
    }

    if (selectedBytes == null || selectedBytes.isEmpty) {
      throw const ImageCompressionException(
        'No fue posible comprimir la fotografía.',
      );
    }

    if (selectedBytes.lengthInBytes > maxSizeBytes) {
      throw const ImageCompressionException(
        'La fotografía supera el límite de 2 MB incluso después de comprimirla.',
      );
    }

    final targetDir = tempDirectory ?? Directory.systemTemp;
    if (!targetDir.existsSync()) {
      targetDir.createSync(recursive: true);
    }

    final outputFile = File(
      '${targetDir.path}${Platform.pathSeparator}'
      'event_photo_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    outputFile.writeAsBytesSync(selectedBytes, flush: true);
    return outputFile;
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(0)} KB';
    }
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }
}

class ImageCompressionException implements Exception {
  const ImageCompressionException(this.message);

  final String message;

  @override
  String toString() => message;
}
