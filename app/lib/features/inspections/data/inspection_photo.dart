import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:imcodec/imcodec.dart' as codec;
import 'package:imcodec_native/imcodec_native.dart' as native_codec;
import 'package:mime/mime.dart';

import 'inspection_device_resources.dart';

class InspectionPhoto {
  const InspectionPhoto._(this.name, this.bytes, this.isHeic);

  static const maxBytes = 8 * 1024 * 1024;
  static const _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/heic': 'heic',
    'image/heif': 'heic',
  };

  final String name;
  final Uint8List bytes;
  final bool isHeic;

  static Future<InspectionPhoto> read(XFile file) async {
    if (await file.length() > maxBytes) throw _tooLarge;
    final bytes = await file.readAsBytes();
    if (bytes.length > maxBytes) throw _tooLarge;
    final mime = lookupMimeType('', headerBytes: bytes);
    final extension = _extensions[mime];
    if (extension == null) {
      throw const DeviceResourceException(
        'Elige una foto JPG, PNG, WebP o HEIC.',
      );
    }
    final basename = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
    final name = basename.isEmpty ? 'evidencia' : basename;
    return InspectionPhoto._('$name.$extension', bytes, extension == 'heic');
  }

  static const _tooLarge = DeviceResourceException(
    'La foto supera el límite de 8 MiB.',
  );

  Future<Uint8List> preview() async {
    return isHeic ? decodeHeicPreview(bytes) : bytes;
  }

  static Future<Uint8List> decodeHeicPreview(Uint8List bytes) async {
    if (kIsWeb) {
      await native_codec.ImcodecNative.initialize(
        avif: false,
        jpegXl: false,
        webP: false,
        png: false,
        jpeg: false,
        qoi: false,
        tiff: false,
        openExr: false,
      );
    }
    final image = await native_codec.decodeHeicAsync(
      bytes,
      options: const native_codec.HeifDecodeOptions(maxPixels: 50000000),
    );
    return codec.encodePng(image);
  }
}
