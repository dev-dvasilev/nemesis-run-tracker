import 'package:flutter/material.dart';

/// The Nemesis logomark — a dark rounded square with a white "N"
/// whose diagonal stroke is replaced by a red lightning bolt.
class NemesisLogo extends StatelessWidget {
  final double size;
  const NemesisLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0C),
        borderRadius: BorderRadius.circular(size * 0.20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE53935).withAlpha(90),
            blurRadius: size * 0.35,
            spreadRadius: size * 0.02,
          ),
          BoxShadow(
            color: Colors.black.withAlpha(180),
            blurRadius: size * 0.15,
            offset: Offset(0, size * 0.06),
          ),
        ],
        border: Border.all(
          color: const Color(0xFFE53935).withAlpha(60),
          width: 1.2,
        ),
      ),
      child: CustomPaint(painter: _NLogoMark()),
    );
  }
}

class _NLogoMark extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s      = size.width;
    final white  = const Color(0xFFF2F2F2);
    final red    = const Color(0xFFE53935);

    final fillW = Paint()..color = white..style = PaintingStyle.fill;
    final fillR = Paint()..color = red..style = PaintingStyle.fill;

    // Shared measurements
    final barW  = s * 0.145;
    final top   = s * 0.13;
    final bot   = s * 0.87;
    final leftX = s * 0.155;
    final rightX = s * 0.700;

    // ── Left vertical bar ───────────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(leftX, top, barW, bot - top),
        Radius.circular(barW * 0.35),
      ),
      fillW,
    );

    // ── Right vertical bar ──────────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rightX, top, barW, bot - top),
        Radius.circular(barW * 0.35),
      ),
      fillW,
    );

    // ── Lightning bolt diagonal (red) ────────────────────────────────────────
    // This replaces the straight N diagonal with a zigzag lightning shape.
    // The bolt goes: top-left → mid-right jag → mid-left kink → bottom-right
    final lx = leftX + barW;   // right edge of left bar
    final rx = rightX;          // left edge of right bar

    // Jag point x-coords
    final jx1 = lx + (rx - lx) * 0.62; // first jag (right)
    final jx2 = lx + (rx - lx) * 0.38; // second jag (left, creating the bolt)

    // Y positions
    final jy1 = top + (bot - top) * 0.44; // mid-upper
    final jy2 = top + (bot - top) * 0.56; // mid-lower

    final bolt = Path();
    bolt.moveTo(lx,  top);           // top-left start
    bolt.lineTo(jx1, jy1);           // sweep right-down to first point
    bolt.lineTo(jx2, jy1);           // jag back left (lightning kink)
    bolt.lineTo(rx,  bot);           // sweep right-down to bottom
    bolt.lineTo(rx - (rx - lx) * 0.10, bot); // slight trim bottom-right
    bolt.lineTo(jx2 + (rx - lx) * 0.10, jy2); // back-fill lower kink
    bolt.lineTo(jx1 - (rx - lx) * 0.10, jy2); // across the kink
    bolt.lineTo(lx + (rx - lx) * 0.08, top);   // back to top
    bolt.close();

    // Subtle red glow under the bolt
    final glowPaint = Paint()
      ..color = red.withAlpha(35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(bolt, glowPaint);

    canvas.drawPath(bolt, fillR);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
