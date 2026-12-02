import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Launches a Spotify track or artist URL in the Spotify app or external browser.
Future<void> launchSpotifyUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  } catch (_) {}
}

/// Minimalist Film Noir vector Spotify emblem (circular ring + 3 curved sound waves).
class SpotifyIcon extends StatelessWidget {
  const SpotifyIcon({
    super.key,
    this.size = 18.0,
    this.color = Colors.white,
    this.filled = false,
  });

  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SpotifyIconPainter(color: color, filled: filled),
    );
  }
}

class _SpotifyIconPainter extends CustomPainter {
  const _SpotifyIconPainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = s * 0.46;

    if (filled) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    } else {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.085,
      );
    }

    final wavePaint = Paint()
      ..color = filled ? const Color(0xFF050507) : color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Top wave (widest, thickest)
    wavePaint.strokeWidth = s * 0.095;
    final p1 = Path()
      ..moveTo(s * 0.25, s * 0.39)
      ..quadraticBezierTo(s * 0.50, s * 0.30, s * 0.76, s * 0.42);
    canvas.drawPath(p1, wavePaint);

    // Middle wave
    wavePaint.strokeWidth = s * 0.082;
    final p2 = Path()
      ..moveTo(s * 0.29, s * 0.53)
      ..quadraticBezierTo(s * 0.50, s * 0.46, s * 0.72, s * 0.56);
    canvas.drawPath(p2, wavePaint);

    // Bottom wave (shortest, thinnest)
    wavePaint.strokeWidth = s * 0.072;
    final p3 = Path()
      ..moveTo(s * 0.33, s * 0.67)
      ..quadraticBezierTo(s * 0.50, s * 0.62, s * 0.68, s * 0.69);
    canvas.drawPath(p3, wavePaint);
  }

  @override
  bool shouldRepaint(covariant _SpotifyIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.filled != filled;
  }
}
