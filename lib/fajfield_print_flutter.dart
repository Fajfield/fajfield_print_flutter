/// Flutter add-on: real fonts for every script, and widgets to preview and debug prints.
library fajfield_print_flutter;

import 'dart:ui' as ui;

import 'package:fajfield_print/fajfield_print.dart';
import 'package:flutter/widgets.dart';

export 'package:fajfield_print/fajfield_print.dart';

/// Draws text with Flutter's text engine, so Malayalam, Hindi, Tamil, Arabic, Chinese and emoji print correctly.
/// Use a font you bundle (pubspec `fonts:`) by passing [fontFamily]; otherwise the phone's fonts are used.
class FlutterTextRenderer implements TextRenderer {
  FlutterTextRenderer({this.fontFamily, this.fontFamilyFallback, this.fontScale = 0.8, this.threshold = 150});

  final String? fontFamily;
  final List<String>? fontFamilyFallback;

  /// Font size as a share of the text height in dots. Raise it for bigger letters, lower it if tall scripts get clipped.
  final double fontScale;

  /// 0–255: pixels darker than this print. Lower = thinner text, higher = bolder.
  final int threshold;

  ui.Paragraph _para(String text, TextStyleSpec s) {
    final size = s.height * fontScale;
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: size, maxLines: 1))
      ..pushStyle(ui.TextStyle(
        color: const ui.Color(0xFF000000),
        fontSize: size,
        fontFamily: s.font ?? fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontWeight: s.bold ? ui.FontWeight.bold : ui.FontWeight.normal,
      ))
      ..addText(text);
    return b.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
  }

  @override
  Future<double> measure(String text, TextStyleSpec style) async {
    final p = _para(text, style);
    final w = p.maxIntrinsicWidth;
    p.dispose();
    return w;
  }

  @override
  Future<MonoBitmap> draw(String text, TextStyleSpec style) async {
    final h = style.height < 1 ? 1 : style.height;
    final p = _para(text, style);
    final w = p.maxIntrinsicWidth.ceil() + 1;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    c.drawParagraph(p, ui.Offset(0, (h - p.height) / 2));
    final pic = rec.endRecording();
    final img = await pic.toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    pic.dispose();
    img.dispose();
    p.dispose();
    final out = MonoBitmap(w, h);
    if (bytes == null) return out;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final lum = (bytes.getUint8(i) * 299 + bytes.getUint8(i + 1) * 587 + bytes.getUint8(i + 2) * 114) ~/ 1000;
        if (lum < threshold) out.set(x, y);
      }
    }
    return out;
  }
}

/// Shows exactly what will print. With [debug], every element is outlined in red.
class FajPreview extends StatelessWidget {
  const FajPreview({super.key, required this.result, this.debug = false});
  final RenderResult result;
  final bool debug;

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFFFFFFFF),
        child: Image.memory(result.preview(debug: debug), filterQuality: FilterQuality.none, fit: BoxFit.contain, gaplessPlayback: true),
      );
}

/// A ready-made debug panel: preview, warnings and the full log of a print job. Drop it on a debug screen.
class FajDebugPanel extends StatelessWidget {
  const FajDebugPanel({super.key, required this.job, this.showPreview = true});
  final PrintJobResult job;
  final bool showPreview;

  @override
  Widget build(BuildContext context) {
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 11, color: Color(0xFF222222));
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (showPreview) SizedBox(height: 320, child: FajPreview(result: job.render, debug: true)),
      const SizedBox(height: 8),
      for (final w in job.warnings) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('⚠ $w', style: const TextStyle(color: Color(0xFFB45309), fontSize: 13))),
      Text(job.report(), style: mono),
      const SizedBox(height: 8),
      Text(job.hex(max: 128), style: mono),
    ]);
  }
}
