import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:noir_pulse/audio/fft_analyzer.dart';
import 'package:noir_pulse/lyrics/lrc_parser.dart';

enum BrickKind {
  standard,
  bassCrystal, // Only breakable during bass beat window
  shadowPhase, // Toggles visible/solid vs invisible on bass beats
  prismCore, // 2-hit high-contrast core
}

class NoirBrick {
  NoirBrick({
    required this.rect,
    required this.kind,
    this.hp = 1,
    this.phaseOffset = 0,
  });

  final Rect rect;
  final BrickKind kind;
  int hp;
  final int phaseOffset;
  double hitFlash = 0.0;
  double shieldFlash = 0.0;
  bool destroyed = false;

  bool isSolidAtBeatPhase(int beatPhase) {
    if (destroyed) return false;
    if (kind == BrickKind.shadowPhase) {
      return ((beatPhase ~/ 2) + phaseOffset) % 2 == 0;
    }
    return true;
  }
}

class NoirSpark {
  NoirSpark({
    required this.position,
    required this.velocity,
    required this.life,
    required this.maxLife,
    required this.size,
  });

  Offset position;
  Offset velocity;
  double life;
  final double maxLife;
  final double size;
}

/// A launched ball currently bouncing through the arena.
class ActiveBall {
  ActiveBall({
    required this.position,
    required this.velocity,
    this.isBonusClone = false,
  });

  Offset position;
  Offset velocity;
  bool hitAnyWord = false;
  final bool isBonusClone;
  final List<Offset> trail = [];
}

enum PowerUpType {
  tripleShot,
  pierceBall,
  giantBall,
  slowMotion,
  allSidesOpen,
  explosiveBall,
  doubleScore,
  magnetBall,
  fastBall,
  bottomShield,
  laserCross,
  extraAmmo,
}

extension PowerUpMeta on PowerUpType {
  String get label => switch (this) {
        PowerUpType.tripleShot => '3x TOP',
        PowerUpType.pierceBall => 'DELİCİ',
        PowerUpType.giantBall => 'DEV TOP',
        PowerUpType.slowMotion => 'YAVAŞLAT',
        PowerUpType.allSidesOpen => 'AÇIK KUTU',
        PowerUpType.explosiveBall => 'PATLAYICI',
        PowerUpType.doubleScore => '2x SKOR',
        PowerUpType.magnetBall => 'MIKNATIS',
        PowerUpType.fastBall => 'TURBO',
        PowerUpType.bottomShield => 'KALKAN',
        PowerUpType.laserCross => 'IŞIN KESİM',
        PowerUpType.extraAmmo => '+2 TOP',
      };

  String get badge => switch (this) {
        PowerUpType.tripleShot => '3x',
        PowerUpType.pierceBall => '»',
        PowerUpType.giantBall => '◎',
        PowerUpType.slowMotion => '⧗',
        PowerUpType.allSidesOpen => '□',
        PowerUpType.explosiveBall => '✦',
        PowerUpType.doubleScore => '2x',
        PowerUpType.magnetBall => 'Ω',
        PowerUpType.fastBall => '⚡',
        PowerUpType.bottomShield => '▬',
        PowerUpType.laserCross => '┼',
        PowerUpType.extraAmmo => '+2',
      };

  double get durationSeconds => switch (this) {
        PowerUpType.tripleShot => 9.0,
        PowerUpType.pierceBall => 8.0,
        PowerUpType.giantBall => 9.0,
        PowerUpType.slowMotion => 8.0,
        PowerUpType.allSidesOpen => 9.0,
        PowerUpType.explosiveBall => 8.0,
        PowerUpType.doubleScore => 10.0,
        PowerUpType.magnetBall => 8.0,
        PowerUpType.fastBall => 8.0,
        PowerUpType.bottomShield => 9.0,
        PowerUpType.laserCross => 7.0,
        PowerUpType.extraAmmo => 9.0,
      };

  Color get accentColor => switch (this) {
        PowerUpType.tripleShot => const Color(0xFFFFD54F),
        PowerUpType.pierceBall => const Color(0xFF40C4FF),
        PowerUpType.giantBall => const Color(0xFFFFAB40),
        PowerUpType.slowMotion => const Color(0xFF80DEEA),
        PowerUpType.allSidesOpen => const Color(0xFF69F0AE),
        PowerUpType.explosiveBall => const Color(0xFFFF6E40),
        PowerUpType.doubleScore => const Color(0xFFFFE57F),
        PowerUpType.magnetBall => const Color(0xFFCE93D8),
        PowerUpType.fastBall => const Color(0xFF80D8FF),
        PowerUpType.bottomShield => const Color(0xFFA7FFEB),
        PowerUpType.laserCross => const Color(0xFFEA80FC),
        PowerUpType.extraAmmo => const Color(0xFFB9F6CA),
      };
}

class FallingGift {
  FallingGift({
    required this.type,
    required this.center,
    required this.speed,
    required this.badgePainter,
    this.radius = 20.0,
  });

  final PowerUpType type;
  Offset center;
  final double speed;
  final TextPainter badgePainter;
  final double radius;
  double opacity = 0.0;
  double phase = 0.0;
}

class ActivePowerUpHud {
  const ActivePowerUpHud({
    required this.type,
    required this.label,
    required this.remainingSeconds,
    required this.durationSeconds,
    required this.accentColor,
  });

  final PowerUpType type;
  final String label;
  final double remainingSeconds;
  final double durationSeconds;
  final Color accentColor;
}

class ShockwaveRing {
  ShockwaveRing({
    required this.center,
    required this.maxRadius,
    required this.color,
  });

  final Offset center;
  final double maxRadius;
  final Color color;
  double progress = 0.0;
}

class LaserSweepBeam {
  LaserSweepBeam({
    required this.y,
    required this.color,
  });

  final double y;
  final Color color;
  double life = 0.28;
  final double maxLife = 0.28;
}

enum WordSide { top, right, bottom, left }

/// A single synchronized lyric word descending from the top of the arena.
class FallingWord {
  FallingWord({
    required this.text,
    required this.center,
    required this.width,
    required this.height,
    required this.speed,
    required this.weakSides,
    required this.textPainter,
  });

  final String text;
  Offset center;
  final double width;
  final double height;
  final double speed;
  final Set<WordSide> weakSides;
  final TextPainter textPainter;
  double opacity = 0.0;
  double hitFlash = 0.0;
  bool destroyed = false;

  Rect get rect => Rect.fromCenter(center: center, width: width, height: height);
}

class AimTrajectory {
  const AimTrajectory({
    required this.launchDirection,
    required this.origin,
    required this.primaryEnd,
    this.reflectionEnd,
  });

  final Offset launchDirection;
  final Offset origin;
  final Offset primaryEnd;
  final Offset? reflectionEnd;

  /// Computes a primary aim ray from [origin] toward [target] up to the arena
  /// edge, and a reflected secondary ray when it hits a side or top wall.
  static AimTrajectory compute({
    required Offset origin,
    required Offset target,
    required Size arenaSize,
    required double ballRadius,
  }) {
    final dx = target.dx - origin.dx;
    final rawDy = target.dy - origin.dy;

    // Always aim upward into the arena with a minimum elevation angle so the
    // ball cannot be fired horizontally or downward into the floor.
    const minUpwardRatio = 0.16;
    double dy = rawDy;
    if (dy >= -12.0) {
      dy = -math.max(12.0, dx.abs() * minUpwardRatio);
    } else if (dy.abs() < dx.abs() * minUpwardRatio) {
      dy = -dx.abs() * minUpwardRatio;
    }

    final len = math.sqrt(dx * dx + dy * dy);
    final dir = len < 1e-6 ? const Offset(0, -1) : Offset(dx / len, dy / len);

    final minX = ballRadius;
    final maxX = math.max(ballRadius + 1.0, arenaSize.width - ballRadius);
    final minY = ballRadius;
    final maxY = math.max(ballRadius + 1.0, arenaSize.height - ballRadius);

    double bestT = double.infinity;
    String hitWall = 'none';

    if (dir.dx < -1e-6) {
      final t = (minX - origin.dx) / dir.dx;
      if (t > 0 && t < bestT) {
        bestT = t;
        hitWall = 'left';
      }
    } else if (dir.dx > 1e-6) {
      final t = (maxX - origin.dx) / dir.dx;
      if (t > 0 && t < bestT) {
        bestT = t;
        hitWall = 'right';
      }
    }

    if (dir.dy < -1e-6) {
      final t = (minY - origin.dy) / dir.dy;
      if (t > 0 && t < bestT) {
        bestT = t;
        hitWall = 'top';
      }
    }

    if (!bestT.isFinite) {
      return AimTrajectory(
        launchDirection: dir,
        origin: origin,
        primaryEnd: origin + dir * 240.0,
      );
    }

    final hitPoint = origin + dir * bestT;
    Offset reflectDir;
    if (hitWall == 'left' || hitWall == 'right') {
      reflectDir = Offset(-dir.dx, dir.dy);
    } else if (hitWall == 'top') {
      reflectDir = Offset(dir.dx, -dir.dy);
    } else {
      return AimTrajectory(
        launchDirection: dir,
        origin: origin,
        primaryEnd: hitPoint,
      );
    }

    // Trace secondary reflected line to the next arena edge (capped for clean visual preview)
    double t2 = double.infinity;
    if (reflectDir.dx < -1e-6) {
      final t = (minX - hitPoint.dx) / reflectDir.dx;
      if (t > 0.5 && t < t2) t2 = t;
    } else if (reflectDir.dx > 1e-6) {
      final t = (maxX - hitPoint.dx) / reflectDir.dx;
      if (t > 0.5 && t < t2) t2 = t;
    }
    if (reflectDir.dy < -1e-6) {
      final t = (minY - hitPoint.dy) / reflectDir.dy;
      if (t > 0.5 && t < t2) t2 = t;
    } else if (reflectDir.dy > 1e-6) {
      final t = (maxY - hitPoint.dy) / reflectDir.dy;
      if (t > 0.5 && t < t2) t2 = t;
    }

    Offset? reflectionEnd;
    if (t2.isFinite && t2 > 1.0) {
      final previewLen = math.min(t2, arenaSize.shortestSide * 0.95);
      reflectionEnd = hitPoint + reflectDir * previewLen;
    }

    return AimTrajectory(
      launchDirection: dir,
      origin: origin,
      primaryEnd: hitPoint,
      reflectionEnd: reflectionEnd,
    );
  }
}

class _RainDrop {
  _RainDrop(this.x, this.y, this.length, this.speed, this.alpha);
  double x;
  double y;
  double length;
  double speed;
  double alpha;
}

class _AshMote {
  _AshMote(this.x, this.y, this.vx, this.vy, this.radius, this.alpha);
  double x;
  double y;
  double vx;
  double vy;
  double radius;
  double alpha;
}

/// Renders Film Noir volumetric spotlights, rain streaks, and drifting ash/smoke
/// whose intensity and velocity scale dynamically with Mid/Vocal (300 Hz–3 kHz) energy.
class NoirAtmosphere {
  NoirAtmosphere() {
    final rng = math.Random(42);
    for (int i = 0; i < 65; i++) {
      _rain.add(
        _RainDrop(
          rng.nextDouble(),
          rng.nextDouble(),
          12 + rng.nextDouble() * 26,
          0.45 + rng.nextDouble() * 0.75,
          0.08 + rng.nextDouble() * 0.16,
        ),
      );
    }
    for (int i = 0; i < 36; i++) {
      _ash.add(
        _AshMote(
          rng.nextDouble(),
          rng.nextDouble(),
          (rng.nextDouble() - 0.5) * 0.04,
          -0.015 - rng.nextDouble() * 0.035,
          1.0 + rng.nextDouble() * 2.2,
          0.06 + rng.nextDouble() * 0.18,
        ),
      );
    }
  }

  final List<_RainDrop> _rain = [];
  final List<_AshMote> _ash = [];
  double _time = 0.0;

  void update(double dt, SpectrumSnapshot spectrum) {
    _time += dt;
    // Vocal / melody mid-band accelerates rain & ash drift
    final speedScale = 0.75 + spectrum.midEnergy * 1.9 + spectrum.bassEnergy * 0.4;

    for (final drop in _rain) {
      drop.y += drop.speed * speedScale * dt;
      drop.x -= 0.06 * speedScale * dt;
      if (drop.y > 1.08) {
        drop.y = -0.08;
        drop.x = (drop.x + 0.37) % 1.0;
      }
      if (drop.x < -0.05) drop.x += 1.1;
    }

    for (final mote in _ash) {
      mote.x += (mote.vx + math.sin(_time + mote.y * 6.0) * 0.012) * speedScale * dt;
      mote.y += mote.vy * speedScale * dt;
      if (mote.y < -0.05) mote.y = 1.05;
      if (mote.x < -0.05) mote.x = 1.05;
      if (mote.x > 1.05) mote.x = -0.05;
    }
  }

  void render(Canvas canvas, Size size, SpectrumSnapshot spectrum) {
    // 1. Deep Film Noir background gradient
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF0A0A0D),
          Color(0xFF050507),
          Color(0xFF101014),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // 2. Sweeping Volumetric Noir Spotlights (brightness driven by mid/vocal energy)
    final beamAlpha = (0.045 + spectrum.midEnergy * 0.11 + spectrum.beatIntensity * 0.05)
        .clamp(0.0, 0.24);
    for (int i = 0; i < 2; i++) {
      final sway = math.sin(_time * (0.35 + i * 0.18) + i * 2.1) * size.width * 0.24;
      final topX = size.width * (i == 0 ? 0.25 : 0.75);
      final bottomCenter = size.width * (i == 0 ? 0.42 : 0.58) + sway;
      final coneWidth = size.width * (0.28 + spectrum.midEnergy * 0.14);

      final path = Path()
        ..moveTo(topX - 18, -10)
        ..lineTo(topX + 18, -10)
        ..lineTo(bottomCenter + coneWidth, size.height)
        ..lineTo(bottomCenter - coneWidth, size.height)
        ..close();

      final beamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, beamAlpha),
            Color.fromRGBO(210, 210, 220, beamAlpha * 0.25),
            const Color.fromRGBO(255, 255, 255, 0.0),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawPath(path, beamPaint);
    }

    // 3. Subtle bass pulse ring from center
    if (spectrum.beatIntensity > 0.05) {
      final radius =
          size.shortestSide * (0.18 + (1.0 - spectrum.beatIntensity) * 0.52);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 + spectrum.beatIntensity * 2.0
        ..color = Color.fromRGBO(255, 255, 255, spectrum.beatIntensity * 0.18);
      canvas.drawCircle(
        Offset(size.width * 0.5, size.height * 0.5),
        radius,
        ringPaint,
      );
    }

    // 4. Rain streaks
    final rainPaint = Paint()..strokeCap = StrokeCap.round;
    for (final drop in _rain) {
      final x = drop.x * size.width;
      final y = drop.y * size.height;
      final len = drop.length * (0.85 + spectrum.midEnergy * 0.65);
      rainPaint
        ..strokeWidth = 1.0
        ..color = Color.fromRGBO(
          235,
          235,
          245,
          (drop.alpha * (0.7 + spectrum.midEnergy * 0.8)).clamp(0.0, 0.45),
        );
      canvas.drawLine(Offset(x, y), Offset(x - len * 0.14, y + len), rainPaint);
    }

    // 5. Drifting ash / dust motes
    final ashPaint = Paint();
    for (final mote in _ash) {
      ashPaint.color = Color.fromRGBO(
        240,
        240,
        240,
        (mote.alpha * (0.65 + spectrum.midEnergy * 0.9)).clamp(0.0, 0.4),
      );
      canvas.drawCircle(
        Offset(mote.x * size.width, mote.y * size.height),
        mote.radius,
        ashPaint,
      );
    }
  }
}

/// Synchronized LRC Lyric Silhouette that enters with a smooth smoke/shadow animation
/// and forms a live physical obstacle (ball platform or laser refractor).
class LyricSilhouetteObstacle {
  String _currentText = '';
  double _opacity = 0.0;
  double _smokeOffsetY = 14.0;
  double _impactGlow = 0.0;
  Rect? _activeRect;

  String get currentText => _currentText;
  double get opacity => _opacity;

  /// Non-null when the lyric silhouette is solidified enough to deflect balls or refract lasers.
  Rect? get activeObstacleRect => _opacity >= 0.35 ? _activeRect : null;

  void triggerImpact() {
    _impactGlow = 1.0;
  }

  void update({
    required double dt,
    required LrcDocument lrc,
    required int positionMs,
    required Size arenaSize,
    required bool isLaserMode,
  }) {
    _impactGlow = math.max(0.0, _impactGlow - dt * 3.2);

    final line = lrc.activeLineAt(positionMs);
    if (line == null) {
      _opacity = math.max(0.0, _opacity - dt * 2.5);
      _activeRect = null;
      return;
    }

    _currentText = line.text.toUpperCase();
    final progress = lrc.lineProgressAt(positionMs);

    // Smooth smoke entrance (0..0.18), solid plateau (0.18..0.82), shadow dissolve (0.82..1.0)
    if (progress < 0.18) {
      final t = (progress / 0.18).clamp(0.0, 1.0);
      _opacity = Curves.easeOutCubic.transform(t);
      _smokeOffsetY = (1.0 - _opacity) * 18.0;
    } else if (progress > 0.82) {
      final t = ((1.0 - progress) / 0.18).clamp(0.0, 1.0);
      _opacity = Curves.easeInCubic.transform(t);
      _smokeOffsetY = -(1.0 - _opacity) * 14.0;
    } else {
      _opacity = 1.0;
      _smokeOffsetY = 0.0;
    }

    // Position the lyric obstacle in the mid-lower arena for Brick Breaker,
    // or center optical corridor for Laser Puzzle.
    final barY = isLaserMode ? arenaSize.height * 0.50 : arenaSize.height * 0.56;
    final barWidth = (arenaSize.width * 0.72).clamp(180.0, 340.0);
    const barHeight = 30.0;
    _activeRect = Rect.fromCenter(
      center: Offset(arenaSize.width * 0.5, barY + _smokeOffsetY),
      width: barWidth,
      height: barHeight,
    );
  }

  void render(Canvas canvas, Size size, SpectrumSnapshot spectrum) {
    if (_currentText.isEmpty || _opacity <= 0.02 || _activeRect == null) {
      return;
    }

    final rect = _activeRect!;
    final alpha = _opacity.clamp(0.0, 1.0);

    // Soft smoke / shadow halo behind the typography
    final smokeBlur = 10.0 + (1.0 - alpha) * 16.0;
    final haloPaint = Paint()
      ..color = Color.fromRGBO(255, 255, 255, (0.08 + _impactGlow * 0.22) * alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, smokeBlur);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(8), const Radius.circular(6)),
      haloPaint,
    );

    // Subtle crisp architectural platform rail under the high-contrast letters
    final railPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 + _impactGlow * 1.8
      ..color = Color.fromRGBO(
        255,
        255,
        255,
        (0.32 + spectrum.midEnergy * 0.35 + _impactGlow * 0.33).clamp(0.0, 1.0) *
            alpha,
      );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.right, rect.bottom),
      railPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.right, rect.top),
      railPaint..strokeWidth = 0.7,
    );

    // High-contrast white Noir typography
    final textPainter = TextPainter(
      text: TextSpan(
        text: _currentText,
        style: TextStyle(
          color: Color.fromRGBO(255, 255, 255, alpha),
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.8,
          shadows: [
            Shadow(
              color: Color.fromRGBO(255, 255, 255, (0.45 + _impactGlow * 0.4) * alpha),
              blurRadius: 8 + (1.0 - alpha) * 14,
            ),
            const Shadow(
              color: Color(0xCC000000),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: rect.width + 24);

    textPainter.paint(
      canvas,
      Offset(
        rect.center.dx - textPainter.width * 0.5,
        rect.center.dy - textPainter.height * 0.5,
      ),
    );
  }
}
