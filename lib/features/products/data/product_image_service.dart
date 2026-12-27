import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class ProductImageService {
  ProductImageService({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  static bool get cameraAvailable =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.linux;

  Future<Uint8List?> chooseImageFile() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return null;
    return compress(await files.single.xFile.readAsBytes());
  }

  Future<Uint8List?> takePhoto() async {
    if (!cameraAvailable) {
      throw UnsupportedError('Camera capture is not available on this device.');
    }
    final photo = await _imagePicker.pickImage(source: ImageSource.camera);
    if (photo == null) return null;
    return compress(await photo.readAsBytes());
  }

  Future<String> saveImage(String productId, Uint8List bytes) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final imagesDirectory = Directory(
      p.join(supportDirectory.path, 'product_images'),
    );
    await imagesDirectory.create(recursive: true);
    final imageFile = File(
      p.join(imagesDirectory.path, '${productId}_${const Uuid().v4()}.jpg'),
    );
    await imageFile.writeAsBytes(bytes, flush: true);
    return imageFile.path;
  }

  Future<void> deleteImage(String? imagePath) async {
    if (imagePath == null) return;
    final imageFile = File(imagePath);
    if (await imageFile.exists()) await imageFile.delete();
  }

  static Uint8List compress(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('The selected file is not a readable image.');
    }
    final scale = 512 / decoded.width > 512 / decoded.height
        ? 512 / decoded.height
        : 512 / decoded.width;
    final resized = scale < 1
        ? img.copyResize(
            decoded,
            width: (decoded.width * scale).round(),
            height: (decoded.height * scale).round(),
          )
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: 82));
  }
}
