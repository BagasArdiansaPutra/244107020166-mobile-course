import 'package:flutter/material.dart';

/// Gambar lampiran detail.
///
/// Optimasi:
/// - `cacheWidth`/`cacheHeight` membatasi hasil decode (720 px) sehingga
///   gambar 1200x1200 tidak disimpan penuh di memori;
/// - `RepaintBoundary` mengisolasi repaint gambar dari teks di sekitarnya.
class DetailImage extends StatelessWidget {
  const DetailImage({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Image.asset(
        asset,
        width: double.infinity,
        cacheWidth: 720,
        cacheHeight: 720,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
