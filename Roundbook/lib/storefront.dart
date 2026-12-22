import 'package:flutter/material.dart';

const ink = Color(0xff123e36);
const orange = Color(0xffff7745);
const paper = Color(0xfff8f7f1);

class Storefront extends CustomPainter {
  const Storefront();
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 180, size.height / 140);
    final brush = Paint();
    const mint = Color(0xff93d6ac);
    const butter = Color(0xffffe8af);
    void block(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double r = 0,
    ]) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        brush..color = color,
      );
    }

    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, brush..color = color);
    dot(129, 33, 24, butter);
    block(4, 121, 172, 4, mint, 2);
    block(25, 37, 120, 84, butter, 3);
    block(33, 76, 60, 36, ink, 3);
    block(38, 81, 23, 26, mint);
    block(65, 81, 23, 26, mint);
    block(101, 76, 34, 45, ink, 3);
    block(106, 81, 24, 23, mint);
    dot(109, 111, 2, butter);
    block(23, 27, 124, 12, orange, 4);
    for (int i = 0; i < 9; i++) {
      final color = i.isEven ? orange : paper;
      final x = 13.0 + 16 * i;
      final top = 25.0 + i * 120 / 9;
      c.drawPath(
        Path()
          ..moveTo(top, 39)
          ..lineTo(top + 13.5, 39)
          ..lineTo(x + 16, 60)
          ..lineTo(x, 60)
          ..close(),
        brush..color = color,
      );
      dot(x + 8, 60, 8, color);
    }
    dot(153, 96, 12, mint);
    dot(165, 103, 9, mint);
    block(146, 108, 23, 13, orange, 2);
    block(44, 94, 14, 13, orange, 2);
    block(68, 99, 16, 8, butter, 1);
  }

  @override
  bool shouldRepaint(Storefront oldDelegate) => false;
}
