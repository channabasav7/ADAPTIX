import 'package:flutter/material.dart';

class AdaptixPalette {
  static const paper = Color(0xfff3f0e8);
  static const panel = Color(0xfffbf9f4);
  static const ink = Color(0xff252b29);
  static const mutedInk = Color(0xff706f68);
  static const accent = Color(0xffa64b34);
  static const accentWash = Color(0xfff2e6dd);
  static const rule = Color(0xffd9d2c7);
  static const grid = Color(0xffd4cec3);
}

class DraftingGridPainter extends CustomPainter {
  const DraftingGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 32.0;
    final fine = Paint()
      ..color = AdaptixPalette.grid.withValues(alpha: 0.28)
      ..strokeWidth = 0.55;
    final major = Paint()
      ..color = AdaptixPalette.grid.withValues(alpha: 0.42)
      ..strokeWidth = 0.8;

    for (var x = 0.0, index = 0; x <= size.width; x += spacing, index++) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        index % 4 == 0 ? major : fine,
      );
    }
    for (var y = 0.0, index = 0; y <= size.height; y += spacing, index++) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        index % 4 == 0 ? major : fine,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DraftingGridPainter oldDelegate) => false;
}

class AdaptixGlyph extends StatelessWidget {
  const AdaptixGlyph({this.size = 38, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: const AdaptixGlyphPainter()),
  );
}

class AdaptixGlyphPainter extends CustomPainter {
  const AdaptixGlyphPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48;
    canvas.save();
    canvas.scale(scale);
    final frame = Paint()
      ..color = AdaptixPalette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final rust = Paint()
      ..color = AdaptixPalette.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final ink = Paint()
      ..color = AdaptixPalette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawRect(const Rect.fromLTWH(2, 2, 44, 44), frame);
    canvas.drawCircle(const Offset(24, 24), 15, rust);
    final mark = Path()
      ..moveTo(15, 33)
      ..lineTo(24, 14)
      ..lineTo(33, 33)
      ..moveTo(19, 26)
      ..lineTo(29, 26);
    canvas.drawPath(mark, ink);
    canvas.drawLine(const Offset(24, 4), const Offset(24, 8), rust);
    canvas.drawLine(const Offset(40, 24), const Offset(44, 24), rust);
    canvas.drawLine(const Offset(24, 40), const Offset(24, 44), rust);
    canvas.drawLine(const Offset(4, 24), const Offset(8, 24), rust);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AdaptixGlyphPainter oldDelegate) => false;
}

class DraftingLabel extends StatelessWidget {
  const DraftingLabel(
    this.text, {
    this.color = AdaptixPalette.accent,
    super.key,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      color: color,
      fontFamily: 'monospace',
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1,
    ),
  );
}
