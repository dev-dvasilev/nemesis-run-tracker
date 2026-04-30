import 'package:flutter/material.dart';

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      const Expanded(child: Divider(color: Colors.white12)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text('or', style: const TextStyle(color: Colors.white38, fontSize: 12)),
      ),
      const Expanded(child: Divider(color: Colors.white12)),
    ]);
  }
}

class SocialButton extends StatelessWidget {
  final VoidCallback? onTap;
  final String logoAsset; // 'google' | 'apple'
  final String label;
  final bool dark;

  const SocialButton({
    super.key,
    required this.onTap,
    required this.logoAsset,
    required this.label,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
        decoration: BoxDecoration(
          color: dark ? Colors.white : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: dark ? Colors.transparent : Colors.white12),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _SocialLogo(logoAsset: logoAsset, dark: dark),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: dark ? Colors.black : Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]),
      ),
    );
  }
}

class _SocialLogo extends StatelessWidget {
  final String logoAsset;
  final bool dark;
  const _SocialLogo({required this.logoAsset, required this.dark});

  @override
  Widget build(BuildContext context) {
    if (logoAsset == 'google') {
      return CustomPaint(size: const Size(18, 18), painter: GoogleGPainter());
    }
    return Icon(Icons.apple, size: 20, color: dark ? Colors.black : Colors.white);
  }
}

class GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.18;

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(Rect.fromLTWH(0, 0, s, s), -0.3, 1.9, false, paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(Rect.fromLTWH(0, 0, s, s), 1.6, 1.0, false, paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(Rect.fromLTWH(0, 0, s, s), 2.6, 0.8, false, paint);
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(Rect.fromLTWH(0, 0, s, s), 3.4, 1.2, false, paint);

    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, s * 0.38, s * 0.5, s * 0.24),
      Paint()..color = const Color(0xFF4285F4)..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
