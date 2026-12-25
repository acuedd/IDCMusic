import 'dart:io';

import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:flutter/material.dart';

/// Partitura en imagen a pantalla completa, con zoom hasta 5×.
class SheetMusicPage extends StatelessWidget {
  final SheetMusic sheet;
  final String title;

  const SheetMusicPage({super.key, required this.sheet, required this.title});

  static Future<void> open(BuildContext context, SheetMusic sheet, String title) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SheetMusicPage(sheet: sheet, title: title)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: Center(
          child: Image.file(
            File(sheet.path),
            fit: BoxFit.contain,
            semanticLabel: 'Partitura de $title',
            errorBuilder: (_, __, ___) =>
                const Text('No se pudo abrir la imagen', style: TextStyle(color: Colors.white70)),
          ),
        ),
      ),
    );
  }
}
