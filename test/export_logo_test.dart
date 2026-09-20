import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orin/widgets/logo.dart'; // adjust if package name differs

void main() {
  test('export logo png', () async {
    const size = 1024.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    YorubaLogoPainter().paint(canvas, const Size(size, size));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

    File('/home/gbemiga/Desktop/program/orin/logo_1024.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());

    expect(bytes.lengthInBytes, greaterThan(0));
  });
}
