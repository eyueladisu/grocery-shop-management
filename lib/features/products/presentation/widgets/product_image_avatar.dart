import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

class ProductImageAvatar extends StatelessWidget {
  const ProductImageAvatar({
    super.key,
    required this.imagePath,
    this.imageBytes,
    this.size = 52,
  });

  final String? imagePath;
  final Uint8List? imageBytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = imageBytes;
    final path = imagePath;
    final Widget image;
    if (bytes != null) {
      image = Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else if (path != null && path.isNotEmpty) {
      image = Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else {
      image = _placeholder();
    }

    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(child: SizedBox.expand(child: image)),
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: const Color(0xFFCAFCE5),
      child: Icon(
        Icons.inventory_2_outlined,
        color: const Color(0xFF0B3D2E),
        size: size * 0.48,
      ),
    );
  }
}
