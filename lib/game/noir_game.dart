import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:noir_pulse/audio/fft_analyzer.dart';
import 'package:noir_pulse/audio/noir_audio_engine.dart';
import 'package:noir_pulse/game/noir_components.dart';
import 'package:noir_pulse/lyrics/lrc_parser.dart';
import 'package:noir_pulse/models/chapter_progress.dart';
import 'package:noir_pulse/models/track_info.dart';

class GameHudState {
  const GameHudState({
    required this.score,
    required this.combo,
    required this.lives,
    required this.readyBalls,
    required this.missedWords,
    required this.stage,
    required this.trackTitle,
    required this.positionMs,
    required this.durationMs,
    required this.isPaused,
    required this.isGameOver,
    required this.stageCleared,
    required this.spectrum,
    required this.beatFlash,
    required this.activeLyric,
    required this.activePowerUps,
  });

  final int score;
  final int combo;
  final int lives;
  final int readyBalls;
  final int missedWords;
  final int stage;
  final String trackTitle;
  final int positionMs;
  final int durationMs;
  final bool isPaused;
  final bool isGameOver;
  final bool stageCleared;
  final SpectrumSnapshot spectrum;
  final double beatFlash;
  final String activeLyric;
  final List<ActivePowerUpHud> activePowerUps;
}

/// Core 60 FPS Flame Game:
/// Noir Word Shooter with bottom-center multi-ball launcher, dashed aim &
/// wall-reflection trajectory, and song-synchronized descending lyric words.
class NoirPulseGame extends FlameGame {
  static const int initialBalls = 6;
  static const int maxMissedWords = 3;
  static const int _lyricSyncDelayMs = 120;

  NoirPulseGame({
    required this.audioEngine,
    required this.track,
    required this.lrcDocument,
    this.initialScore = 0,
    this.resumeSession,
    this.onTrackCompleted,
    this.onGameOver,
  }) : _wordCues = lrcDocument.buildWordCues(),
       _score = resumeSession?.score ?? initialScore,
       _combo = resumeSession?.combo ?? 0,
       _stage = track.chapterNumber,
       _availableBalls =
           (resumeSession?.totalBalls ?? initialBalls).clamp(1, initialBalls),
       _missedWords =
           (resumeSession?.missedWords ?? 0).clamp(0, maxMissedWords - 1),
       hudNotifier = ValueNotifier<GameHudState>(
         GameHudState(
           score: resumeSession?.score ?? initialScore,
           combo: resumeSession?.combo ?? 0,
           lives: (resumeSession?.totalBalls ?? initialBalls)
               .clamp(1, initialBalls),
           readyBalls: (resumeSession?.totalBalls ?? initialBalls)
               .clamp(1, initialBalls),
           missedWords:
               (resumeSession?.missedWords ?? 0).clamp(0, maxMissedWords - 1),
           stage: track.chapterNumber,
           trackTitle: track.title,
           positionMs: resumeSession?.positionMs ?? 0,
           durationMs: track.durationMs,
           isPaused: false,
           isGameOver: false,
           stageCleared: false,
           spectrum: SpectrumSnapshot.zero,
           beatFlash: 0,
           activeLyric: '',
           activePowerUps: const [],
         ),
       );

  final NoirAudioEngine audioEngine;
  final TrackInfo track;
  final LrcDocument lrcDocument;
  final int initialScore;
  final SavedGameSession? resumeSession;
  final void Function(int score)? onTrackCompleted;
  final VoidCallback? onGameOver;
  final List<LrcWordCue> _wordCues;

  final ValueNotifier<GameHudState> hudNotifier;

  final NoirAtmosphere _atmosphere = NoirAtmosphere();
  final List<NoirSpark> _sparks = [];
  final math.Random _rng = math.Random();

  // Game state
  int _score;
  int _combo;
  int _stage;
  bool _isPaused = false;
  bool _isGameOver = false;
  bool _stageCleared = false;
  double _shakeAmount = 0.0;
  double _beatFlash = 0.0;
  double _missFlash = 0.0;

  // Multi-ball Word Shooter state
  final List<FallingWord> _fallingWords = [];
  final List<FallingGift> _fallingGifts = [];
  final Map<PowerUpType, double> _activePowerUps = {};
  final List<ShockwaveRing> _shockwaves = [];
  final List<LaserSweepBeam> _laserBeams = [];
  final List<ActiveBall> _activeBalls = [];
  int _availableBalls;
  int _missedWords;
  double _giftSpawnTimer = 24.0;
  int _nextWordCueIndex = 0;
  int _lastEffectivePosMs = 0;
  double _lastWordSpawnX = -1.0;
  double _fallbackWordTimer = 0.0;
  int _fallbackWordIndex = 0;
  static const List<String> _fallbackWords = [
    'NOIR',
    'PULSE',
    'GÖLGE',
    'YAĞMUR',
    'IŞIK',
    'YANKI',
    'RİTİM',
    'GECE',
  ];

  static const double _ballRadius = 8.0;
  static const double _ballLaunchSpeed = 560.0;
  bool _isAiming = false;
  int? _activePointerId;
  AimTrajectory? _aimTrajectory;

  int get _totalBalls =>
      _availableBalls + _activeBalls.where((b) => !b.isBonusClone).length;

  bool _hasPowerUp(PowerUpType type) => (_activePowerUps[type] ?? 0.0) > 0.0;

  double get _effectiveBallRadius =>
      _hasPowerUp(PowerUpType.giantBall) ? _ballRadius * 1.85 : _ballRadius;

  double get _effectiveLaunchSpeed => _hasPowerUp(PowerUpType.fastBall)
      ? _ballLaunchSpeed * 1.42
      : _ballLaunchSpeed;

  int get _maxBallCap =>
      _hasPowerUp(PowerUpType.extraAmmo) ? initialBalls + 2 : initialBalls;

  bool _layoutReady = false;
  GameHudState? _pendingHudState;
  bool _hudPostFrameScheduled = false;
  double _hudEmitAccum = 0.0;

  // Reusable Paint objects to avoid per-frame GC allocations
  final Paint _sparkPaint = Paint();
  final Paint _beatFlashPaint = Paint();
  final Paint _wordHaloPaint = Paint();
  final Paint _wordPlatePaint = Paint();
  final Paint _wordBorderPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _redGlowPaint = Paint()
    ..strokeWidth = 6.0
    ..strokeCap = StrokeCap.round;
  final Paint _redEdgePaint = Paint()
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round;
  final Paint _aimPrimaryPaint = Paint()
    ..color = const Color(0xDDFFFFFF)
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round;
  final Paint _aimBounceDotPaint = Paint()..color = const Color(0xCCFFFFFF);
  final Paint _aimSecondaryPaint = Paint()
    ..color = const Color(0x88FFFFFF)
    ..strokeWidth = 1.7
    ..strokeCap = StrokeCap.round;
  final Paint _anchorRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _ballHaloPaint = Paint()..color = const Color(0x28FFFFFF);
  final Paint _ballCorePaint = Paint()..color = const Color(0xFFFFFFFF);
  final Paint _trailPaint = Paint();
  final Paint _giftFillPaint = Paint();
  final Paint _giftBorderPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _shieldPaint = Paint()..strokeCap = StrokeCap.round;
  final Paint _fxStrokePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _missGlitchPaint = Paint();

  @override
  Color backgroundColor() => const Color(0xFF050507);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await audioEngine.loadAndPlay(
      track,
      startPositionMs: resumeSession?.positionMs ?? 0,
    );
  }

  /// Exports current live progress so exiting the game/app resumes seamlessly.
  SavedGameSession? exportSession(int chapterIndex) {
    if (_isGameOver || _stageCleared) return null;
    final posMs = audioEngine.positionMs;
    if (posMs <= 0 && _score == initialScore && _fallingWords.isEmpty) {
      return null;
    }
    final w = size.x > 1 ? size.x : 1.0;
    final h = size.y > 1 ? size.y : 1.0;
    final savedWords = _fallingWords
        .where((fw) => !fw.destroyed)
        .map(
          (fw) => SavedWordSnapshot(
            text: fw.text,
            normX: (fw.center.dx / w).clamp(0.05, 0.95),
            normY: (fw.center.dy / h).clamp(0.10, 0.85),
            speed: fw.speed,
            weakSideIndices: fw.weakSides.map((s) => s.index).toList(),
          ),
        )
        .toList();

    return SavedGameSession(
      chapterIndex: chapterIndex,
      positionMs: posMs,
      score: _score,
      combo: _combo,
      totalBalls: _totalBalls.clamp(1, initialBalls),
      missedWords: _missedWords.clamp(0, maxMissedWords - 1),
      words: savedWords,
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x > 40 && size.y > 40 && !_layoutReady) {
      _layoutReady = true;
      _buildWordShooterStage();
    }
  }

  Offset get _ballOrigin => Offset(size.x * 0.5, size.y * 0.86);

  void togglePause() {
    _isPaused = !_isPaused;
    audioEngine.setPaused(_isPaused);
    _emitHud(audioEngine.snapshot);
  }

  void restartGame() {
    _score = initialScore;
    _combo = 0;
    _availableBalls = initialBalls;
    _activeBalls.clear();
    _stage = track.chapterNumber;
    _isGameOver = false;
    _stageCleared = false;
    _isPaused = false;
    audioEngine.restart();
    _buildWordShooterStage(resetFromStart: true);
    _emitHud(audioEngine.snapshot);
  }

  void nextStage() {
    _stage++;
    _stageCleared = false;
    _buildWordShooterStage();
  }

  void _buildWordShooterStage({bool resetFromStart = false}) {
    _sparks.clear();
    _fallingWords.clear();
    _fallingGifts.clear();
    _activePowerUps.clear();
    _shockwaves.clear();
    _laserBeams.clear();
    _activeBalls.clear();
    _missFlash = 0.0;
    _giftSpawnTimer = 24.0;
    _isAiming = false;
    _activePointerId = null;
    _aimTrajectory = null;
    _lastWordSpawnX = -1.0;
    _fallbackWordTimer = 0.0;
    _fallbackWordIndex = 0;

    if (resetFromStart) {
      _availableBalls = initialBalls;
      _missedWords = 0;
      _lastEffectivePosMs = 0;
      _nextWordCueIndex = 0;
      return;
    }

    final session = resumeSession;
    if (session != null) {
      _availableBalls = session.totalBalls.clamp(1, initialBalls);
      _missedWords = session.missedWords.clamp(0, maxMissedWords - 1);
      final effectivePosMs = math.max(
        0,
        session.positionMs - _lyricSyncDelayMs,
      );
      _lastEffectivePosMs = effectivePosMs;
      _nextWordCueIndex = 0;
      while (_nextWordCueIndex < _wordCues.length &&
          _wordCues[_nextWordCueIndex].timestampMs <= effectivePosMs) {
        _nextWordCueIndex++;
      }
      for (final sw in session.words) {
        _restoreFallingWord(sw);
      }
      return;
    }

    _availableBalls = initialBalls;
    _missedWords = 0;

    // Sync word cue index to current song position (with audio latency delay)
    final effectivePosMs = math.max(
      0,
      audioEngine.positionMs - _lyricSyncDelayMs,
    );
    _lastEffectivePosMs = effectivePosMs;
    _nextWordCueIndex = 0;
    while (_nextWordCueIndex < _wordCues.length &&
        _wordCues[_nextWordCueIndex].timestampMs < effectivePosMs) {
      _nextWordCueIndex++;
    }
  }

  void _restoreFallingWord(SavedWordSnapshot sw) {
    final w = size.x;
    final h = size.y;
    if (w <= 40 || h <= 40) return;
    final painter = TextPainter(
      text: TextSpan(
        text: sw.text,
        style: const TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w * 0.68);

    final boxW = (painter.width + 26.0).clamp(58.0, w * 0.74);
    final boxH = (painter.height + 14.0).clamp(30.0, 40.0);
    final sides = sw.weakSideIndices
        .where((i) => i >= 0 && i < WordSide.values.length)
        .map((i) => WordSide.values[i])
        .toSet();
    if (sides.length < 2) {
      sides.addAll([WordSide.top, WordSide.bottom]);
    }
    final fw = FallingWord(
      text: sw.text,
      center: Offset(sw.normX * w, sw.normY * h),
      width: boxW,
      height: boxH,
      speed: sw.speed,
      weakSides: sides,
      textPainter: painter,
    )..opacity = 1.0;
    _fallingWords.add(fw);
  }

  void _updateAim(Offset target) {
    if (!_layoutReady || _availableBalls <= 0) return;
    _aimTrajectory = AimTrajectory.compute(
      origin: _ballOrigin,
      target: target,
      arenaSize: Size(size.x, size.y),
      ballRadius: _effectiveBallRadius,
    );
  }

  void _launchAimedBall() {
    if (_availableBalls <= 0 || _isPaused || _isGameOver) return;
    final traj = _aimTrajectory;
    if (traj == null) return;
    _availableBalls--;
    final speed = _effectiveLaunchSpeed;
    final baseDir = traj.launchDirection;
    _activeBalls.add(
      ActiveBall(position: _ballOrigin, velocity: baseDir * speed),
    );

    // 3x TOP power-up: fire 2 additional angled spread balls alongside the main ball
    if (_hasPowerUp(PowerUpType.tripleShot)) {
      final baseAngle = math.atan2(baseDir.dy, baseDir.dx);
      for (final deltaAngle in const [-0.24, 0.24]) {
        final a = baseAngle + deltaAngle;
        _activeBalls.add(
          ActiveBall(
            position: _ballOrigin,
            velocity: Offset(math.cos(a) * speed, math.sin(a) * speed),
            isBonusClone: true,
          ),
        );
      }
    }

    _isAiming = false;
    _activePointerId = null;
    _aimTrajectory = null;
    _spawnSparks(_ballOrigin, 6);
  }

  /// Raw pointer handlers (zero gesture-arena conflict: tap without moving,
  /// hold-and-release, and drag-and-release all aim & fire reliably).
  void handlePointerDown(int pointerId, Offset localPos) {
    if (_isPaused || _isGameOver || _stageCleared) return;
    if (_availableBalls <= 0) return;
    _activePointerId = pointerId;
    _isAiming = true;
    _updateAim(localPos);
  }

  void handlePointerMove(int pointerId, Offset localPos) {
    if (_isPaused || _isGameOver || _stageCleared) return;
    if (_activePointerId != pointerId || _availableBalls <= 0) return;
    _isAiming = true;
    _updateAim(localPos);
  }

  void handlePointerUp(int pointerId, Offset localPos) {
    if (_activePointerId != pointerId) return;
    _activePointerId = null;
    if (!_isPaused &&
        !_isGameOver &&
        !_stageCleared &&
        _availableBalls > 0 &&
        _isAiming) {
      _updateAim(localPos);
      _launchAimedBall();
    } else {
      _isAiming = false;
      _aimTrajectory = null;
    }
  }

  void handlePointerCancel(int pointerId) {
    if (_activePointerId != pointerId) return;
    _activePointerId = null;
    _isAiming = false;
    _aimTrajectory = null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final clampedDt = dt.clamp(0.0, 0.05);
    final spectrum = audioEngine.tick(clampedDt);

    if (!_layoutReady || _isPaused) {
      _emitHud(spectrum);
      return;
    }

    // Bass threshold -> screen shake & black-and-white contrast flash
    if (spectrum.isBeat) {
      _shakeAmount = math.min(9.0, 3.5 + spectrum.bassEnergy * 6.0);
      _beatFlash = 0.75 + spectrum.bassEnergy * 0.25;
    } else {
      _shakeAmount = math.max(0.0, _shakeAmount - clampedDt * 24.0);
      _beatFlash = math.max(0.0, _beatFlash - clampedDt * 3.8);
    }

    if (_missFlash > 0.0) {
      _missFlash = math.max(0.0, _missFlash - clampedDt * 2.1);
    }

    // Update Film Noir atmosphere (rain/ash/light beams)
    _atmosphere.update(clampedDt, spectrum);

    // Update sparks
    for (int i = _sparks.length - 1; i >= 0; i--) {
      final s = _sparks[i];
      s.life -= clampedDt;
      if (s.life <= 0) {
        _sparks.removeAt(i);
      } else {
        s.position += s.velocity * clampedDt;
        s.velocity = Offset(
          s.velocity.dx * 0.96,
          s.velocity.dy + 260 * clampedDt,
        );
      }
    }

    if (!_isGameOver && !_stageCleared) {
      _updateWordShooter(clampedDt, spectrum, audioEngine.positionMs);
    }

    _hudEmitAccum += clampedDt;
    if (_hudEmitAccum >= 0.033 || _isGameOver) {
      _hudEmitAccum = 0.0;
      _emitHud(spectrum);
    }
  }

  void _triggerGameOver() {
    if (_isGameOver) return;
    _isGameOver = true;
    audioEngine.setPaused(true);
    onGameOver?.call();
    _emitHud(audioEngine.snapshot);
  }

  void _spawnFallingWord(String word) {
    final w = size.x;
    final h = size.y;
    if (w <= 40 || h <= 40) return;

    // Pre-layout TextPainter once on spawn instead of every frame in render()
    final painter = TextPainter(
      text: TextSpan(
        text: word,
        style: const TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w * 0.68);

    final boxW = (painter.width + 26.0).clamp(58.0, w * 0.74);
    final boxH = (painter.height + 14.0).clamp(30.0, 40.0);
    final minX = boxW * 0.5 + 14.0;
    final maxX = math.max(minX + 1.0, w - boxW * 0.5 - 14.0);

    // Pick a horizontal coordinate clearly distinct from the previous word
    // and avoiding immediate overlap with recently spawned top words.
    double chosenX = minX + _rng.nextDouble() * (maxX - minX);
    for (int attempt = 0; attempt < 10; attempt++) {
      final candidate = minX + _rng.nextDouble() * (maxX - minX);
      final normX = candidate / w;
      final farFromLast =
          _lastWordSpawnX < 0 || (normX - _lastWordSpawnX).abs() >= 0.22;
      bool overlapsTop = false;
      for (final existing in _fallingWords) {
        if (existing.center.dy < h * 0.28) {
          final dx = (existing.center.dx - candidate).abs();
          if (dx < (existing.width + boxW) * 0.52) {
            overlapsTop = true;
            break;
          }
        }
      }
      chosenX = candidate;
      if (farFromLast && !overlapsTop) break;
    }

    _lastWordSpawnX = chosenX / w;

    // Choose 2 hittable sides, ensuring neither is closer than 2x ball diameter
    // (4 * _ballRadius) to the screen edge.
    const minEdgeClearance = _ballRadius * 4.0;
    final leftGap = chosenX - boxW * 0.5;
    final rightGap = w - (chosenX + boxW * 0.5);
    final allowedSides = <WordSide>[WordSide.top, WordSide.bottom];
    if (leftGap >= minEdgeClearance) {
      allowedSides.add(WordSide.left);
    }
    if (rightGap >= minEdgeClearance) {
      allowedSides.add(WordSide.right);
    }
    allowedSides.shuffle(_rng);
    final weakSides = <WordSide>{allowedSides[0], allowedSides[1]};

    _fallingWords.add(
      FallingWord(
        text: word,
        center: Offset(chosenX, h * 0.13),
        width: boxW,
        height: boxH,
        speed: track.wordSpeed + _rng.nextDouble() * 8.0,
        weakSides: weakSides,
        textPainter: painter,
      ),
    );
  }

  void _spawnFallingGift() {
    final w = size.x;
    final h = size.y;
    if (w <= 60 || h <= 60) return;

    final types = PowerUpType.values;
    final type = types[_rng.nextInt(types.length)];
    const radius = 20.0;
    final minX = radius + 24.0;
    final maxX = math.max(minX + 1.0, w - radius - 24.0);
    final chosenX = minX + _rng.nextDouble() * (maxX - minX);

    final badgePainter = TextPainter(
      text: TextSpan(
        text: type.badge,
        style: TextStyle(
          color: type.accentColor,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    _fallingGifts.add(
      FallingGift(
        type: type,
        center: Offset(chosenX, h * 0.12),
        speed: 38.0 + _rng.nextDouble() * 10.0,
        badgePainter: badgePainter,
        radius: radius,
      ),
    );
  }

  void _activatePowerUp(PowerUpType type, Offset origin) {
    final wasActive = _hasPowerUp(type);
    _activePowerUps[type] = type.durationSeconds;

    if (type == PowerUpType.extraAmmo && !wasActive) {
      _availableBalls = math.min(_maxBallCap, _availableBalls + 2);
    }

    _shockwaves.add(
      ShockwaveRing(center: origin, maxRadius: 72.0, color: type.accentColor),
    );
    _spawnSparks(origin, 14);
    _shakeAmount = math.max(_shakeAmount, 4.0);
    _emitHud(audioEngine.snapshot);
  }

  void _destroyWord(
    FallingWord word,
    SpectrumSnapshot spectrum, {
    bool triggerEffects = true,
  }) {
    if (word.destroyed) return;
    word.destroyed = true;
    _combo++;
    final basePoints = spectrum.inBeatWindow ? 150 : 100;
    final mult = _hasPowerUp(PowerUpType.doubleScore) ? 2 : 1;
    _score += (basePoints + _combo * 25) * mult;
    _shakeAmount = math.max(_shakeAmount, 4.0);
    _spawnSparks(word.center, 14);

    if (!triggerEffects) return;

    // PATLAYICI power-up: shatter nearby words within blast radius
    if (_hasPowerUp(PowerUpType.explosiveBall)) {
      const blastRadius = 135.0;
      _shockwaves.add(
        ShockwaveRing(
          center: word.center,
          maxRadius: blastRadius,
          color: PowerUpType.explosiveBall.accentColor,
        ),
      );
      for (final other in _fallingWords) {
        if (!other.destroyed &&
            (other.center - word.center).distance <= blastRadius) {
          _destroyWord(other, spectrum, triggerEffects: false);
        }
      }
    }

    // IŞIN KESİM power-up: horizontal beam destroys words in the same row
    if (_hasPowerUp(PowerUpType.laserCross)) {
      _laserBeams.add(
        LaserSweepBeam(
          y: word.center.dy,
          color: PowerUpType.laserCross.accentColor,
        ),
      );
      for (final other in _fallingWords) {
        if (!other.destroyed &&
            (other.center.dy - word.center.dy).abs() <= 34.0) {
          _destroyWord(other, spectrum, triggerEffects: false);
        }
      }
    }
  }

  void _updateWordShooter(double dt, SpectrumSnapshot spectrum, int posMs) {
    final w = size.x;
    final h = size.y;

    // 0. Check if the chapter's song has finished -> advance to next chapter!
    if (audioEngine.isTrackFinished) {
      _stageCleared = true;
      _fallingWords.clear();
      _fallingGifts.clear();
      _activePowerUps.clear();
      _activeBalls.clear();
      _score += 500 * track.chapterNumber;
      _emitHud(spectrum);
      onTrackCompleted?.call(_score);
      return;
    }

    // 0b. Tick active timed power-ups & cleanly revert when expired
    if (_activePowerUps.isNotEmpty) {
      final expired = <PowerUpType>[];
      for (final entry in _activePowerUps.entries) {
        final next = entry.value - dt;
        if (next <= 0) {
          expired.add(entry.key);
        } else {
          _activePowerUps[entry.key] = next;
        }
      }
      for (final type in expired) {
        _activePowerUps.remove(type);
        if (type == PowerUpType.extraAmmo) {
          _availableBalls = math.min(_availableBalls, initialBalls);
        }
      }
    }

    // 0c. Tick shockwave rings & laser sweep beams
    for (int i = _shockwaves.length - 1; i >= 0; i--) {
      _shockwaves[i].progress += dt * 3.4;
      if (_shockwaves[i].progress >= 1.0) {
        _shockwaves.removeAt(i);
      }
    }
    for (int i = _laserBeams.length - 1; i >= 0; i--) {
      _laserBeams[i].life -= dt;
      if (_laserBeams[i].life <= 0) {
        _laserBeams.removeAt(i);
      }
    }

    // 0d. Periodically spawn falling gifts (power-ups) from the top (4x rarer)
    _giftSpawnTimer -= dt;
    if (_giftSpawnTimer <= 0 && _fallingGifts.length < 2) {
      _spawnFallingGift();
      _giftSpawnTimer = 30.0 + _rng.nextDouble() * 18.0;
    }

    // 1. Spawn words synchronized with the song's LRC timestamps
    if (_wordCues.isNotEmpty) {
      final effectivePosMs = posMs - _lyricSyncDelayMs;
      if (effectivePosMs < _lastEffectivePosMs - 1500) {
        _nextWordCueIndex = 0;
      }
      if (effectivePosMs >= 0) {
        _lastEffectivePosMs = effectivePosMs;
        while (_nextWordCueIndex < _wordCues.length &&
            _wordCues[_nextWordCueIndex].timestampMs <= effectivePosMs) {
          _spawnFallingWord(_wordCues[_nextWordCueIndex].word);
          _nextWordCueIndex++;
        }
      }
    } else {
      // Fallback for custom tracks without an LRC file
      _fallbackWordTimer += dt;
      if (_fallbackWordTimer >= 2.0) {
        _fallbackWordTimer = 0.0;
        _spawnFallingWord(
          _fallbackWords[_fallbackWordIndex % _fallbackWords.length],
        );
        _fallbackWordIndex++;
      }
    }

    // 2. Descend falling words calmly from top to bottom (slower under slowMotion)
    final slowMult = _hasPowerUp(PowerUpType.slowMotion) ? 0.45 : 1.0;
    final wordSpeedScale = (1.0 + spectrum.midEnergy * 0.10) * slowMult;
    for (int i = _fallingWords.length - 1; i >= 0; i--) {
      final word = _fallingWords[i];
      if (word.destroyed) {
        _fallingWords.removeAt(i);
        continue;
      }
      word.center = Offset(
        word.center.dx,
        word.center.dy + word.speed * wordSpeedScale * dt,
      );
      if (word.hitFlash > 0) {
        word.hitFlash = math.max(0.0, word.hitFlash - dt * 4.5);
      }

      if (word.center.dy > h * 0.86) {
        final fadeT = ((h - word.center.dy) / (h * 0.14)).clamp(0.0, 1.0);
        word.opacity = fadeT;
      } else {
        word.opacity = math.min(1.0, word.opacity + dt * 3.5);
      }

      if (word.center.dy - word.height * 0.5 > h) {
        final impactOrigin = Offset(word.center.dx, h - 8.0);
        _fallingWords.removeAt(i);
        _missedWords++;
        _combo = 0;
        _shakeAmount = 11.5;
        _missFlash = 1.0;
        audioEngine.triggerMissGlitch();
        _shockwaves.add(
          ShockwaveRing(
            center: impactOrigin,
            maxRadius: 125.0,
            color: const Color(0xFFFF3B4E),
          ),
        );
        _spawnSparks(impactOrigin, 16);
        if (_missedWords >= maxMissedWords) {
          _triggerGameOver();
          return;
        }
      }
    }

    // 2b. Descend falling gifts from top to bottom
    for (int i = _fallingGifts.length - 1; i >= 0; i--) {
      final gift = _fallingGifts[i];
      gift.phase += dt * 3.0;
      gift.center = Offset(
        (gift.center.dx + math.sin(gift.phase) * 14.0 * dt).clamp(
          gift.radius + 10.0,
          w - gift.radius - 10.0,
        ),
        gift.center.dy + gift.speed * dt,
      );
      if (gift.center.dy > h * 0.86) {
        gift.opacity = ((h - gift.center.dy) / (h * 0.14)).clamp(0.0, 1.0);
      } else {
        gift.opacity = math.min(1.0, gift.opacity + dt * 3.5);
      }
      if (gift.center.dy - gift.radius > h) {
        _fallingGifts.removeAt(i);
      }
    }

    if (_isGameOver) return;

    // 3. Update all launched balls simultaneously
    final ballRadius = _effectiveBallRadius;
    final pierce = _hasPowerUp(PowerUpType.pierceBall);
    final allOpen = _hasPowerUp(PowerUpType.allSidesOpen);
    final magnet = _hasPowerUp(PowerUpType.magnetBall);
    final hasShield = _hasPowerUp(PowerUpType.bottomShield);
    final shieldY = h * 0.92;
    final speedBoost =
        (1.0 + spectrum.midEnergy * 0.12) *
        (_hasPowerUp(PowerUpType.fastBall) ? 1.32 : 1.0);

    for (int bIdx = _activeBalls.length - 1; bIdx >= 0; bIdx--) {
      final ball = _activeBalls[bIdx];

      // MIKNATIS power-up: gently steer ball toward nearest word box
      if (magnet && _fallingWords.isNotEmpty) {
        FallingWord? nearest;
        double bestDist = double.infinity;
        for (final word in _fallingWords) {
          final d = (word.center - ball.position).distance;
          if (d < bestDist) {
            bestDist = d;
            nearest = word;
          }
        }
        if (nearest != null && bestDist > 1.0) {
          final desired = (nearest.center - ball.position) / bestDist;
          final curSpeed = ball.velocity.distance.clamp(420.0, 780.0);
          final curDir = ball.velocity / curSpeed;
          final steered = Offset(
            curDir.dx + desired.dx * dt * 2.6,
            curDir.dy + desired.dy * dt * 2.6,
          );
          final sLen = steered.distance;
          if (sLen > 1e-4) {
            ball.velocity = (steered / sLen) * curSpeed;
          }
        }
      }

      ball.position += ball.velocity * (dt * speedBoost);
      ball.trail.add(ball.position);
      if (ball.trail.length > 14) ball.trail.removeAt(0);

      // Bounce off left, right, and top arena walls
      if (ball.position.dx - ballRadius < 0) {
        ball.position = Offset(ballRadius, ball.position.dy);
        ball.velocity = Offset(ball.velocity.dx.abs(), ball.velocity.dy);
        _spawnSparks(ball.position, 5);
      } else if (ball.position.dx + ballRadius > w) {
        ball.position = Offset(w - ballRadius, ball.position.dy);
        ball.velocity = Offset(-ball.velocity.dx.abs(), ball.velocity.dy);
        _spawnSparks(ball.position, 5);
      }
      if (ball.position.dy - ballRadius < 0) {
        ball.position = Offset(ball.position.dx, ballRadius);
        ball.velocity = Offset(ball.velocity.dx, ball.velocity.dy.abs());
        _spawnSparks(ball.position, 5);
      }

      // KALKAN power-up: bounce balls off bottom safety barrier
      if (hasShield &&
          ball.velocity.dy > 0 &&
          ball.position.dy + ballRadius >= shieldY) {
        ball.position = Offset(ball.position.dx, shieldY - ballRadius - 1.0);
        ball.velocity = Offset(ball.velocity.dx, -ball.velocity.dy.abs());
        ball.hitAnyWord = true;
        _spawnSparks(ball.position, 6);
      }

      // Check collision with falling gifts (power-ups)
      for (int gIdx = _fallingGifts.length - 1; gIdx >= 0; gIdx--) {
        final gift = _fallingGifts[gIdx];
        final dist = (ball.position - gift.center).distance;
        if (dist <= ballRadius + gift.radius) {
          final collected = _fallingGifts.removeAt(gIdx);
          ball.hitAnyWord = true;
          _activatePowerUp(collected.type, collected.center);
        }
      }

      // Collide with descending words (mark destroyed first, remove safely after loop)
      bool anyWordDestroyed = false;
      for (int wIdx = _fallingWords.length - 1; wIdx >= 0; wIdx--) {
        final word = _fallingWords[wIdx];
        if (word.destroyed) continue;
        if (_circleIntersectsRect(ball.position, ballRadius, word.rect)) {
          if (pierce) {
            // DELİCİ TOP: passes straight through boxes and shatters them all!
            ball.hitAnyWord = true;
            _destroyWord(word, spectrum);
            anyWordDestroyed = true;
            continue;
          }

          final hitOpenSide = _bounceBallOffWord(ball, word, ballRadius);
          _ensureMinVerticalVelocity(ball);
          if (hitOpenSide || allOpen) {
            ball.hitAnyWord = true;
            _destroyWord(word, spectrum);
            anyWordDestroyed = true;
          } else {
            word.hitFlash = 1.0;
            _spawnSparks(ball.position, 6);
          }
          break;
        }
      }
      if (anyWordDestroyed) {
        _fallingWords.removeWhere((w) => w.destroyed);
      }

      // Ball reaches bottom of screen
      if (ball.position.dy - ballRadius > h) {
        _activeBalls.removeAt(bIdx);
        if (ball.isBonusClone) {
          continue;
        }
        if (ball.hitAnyWord || _hasPowerUp(PowerUpType.extraAmmo)) {
          _availableBalls = math.min(_maxBallCap, _availableBalls + 1);
        } else {
          _combo = 0;
          _shakeAmount = 8.0;
        }
      }
    }

    // 4. Game over only when all balls have reached the bottom AND total count is 0
    if (_availableBalls <= 0 &&
        _activeBalls.where((b) => !b.isBonusClone).isEmpty) {
      _triggerGameOver();
    }
  }

  void _ensureMinVerticalVelocity(ActiveBall ball) {
    const minVy = 95.0;
    if (ball.velocity.dy.abs() < minVy) {
      final speed = ball.velocity.distance.clamp(420.0, 620.0);
      final signY = ball.velocity.dy == 0 ? 1.0 : ball.velocity.dy.sign;
      final newVy = signY * minVy;
      final newVx =
          ball.velocity.dx.sign *
          math.sqrt(math.max(0.0, speed * speed - newVy * newVy));
      ball.velocity = Offset(newVx, newVy);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final arenaSize = Size(size.x, size.y);
    final spectrum = audioEngine.snapshot;

    canvas.save();
    if (_shakeAmount > 0.1) {
      final dx = (_rng.nextDouble() - 0.5) * 2.0 * _shakeAmount;
      final dy = (_rng.nextDouble() - 0.5) * 2.0 * _shakeAmount;
      canvas.translate(dx, dy);
    }

    // 1. Film Noir atmosphere (spotlights, rain, ash)
    _atmosphere.render(canvas, arenaSize, spectrum);

    // 2. Word shooter gameplay layer
    _renderWordShooter(canvas, arenaSize, spectrum);

    // 3. Sparks
    for (final s in _sparks) {
      final a = (s.life / s.maxLife).clamp(0.0, 1.0);
      _sparkPaint.color = Color.fromRGBO(255, 255, 255, a);
      canvas.drawCircle(s.position, s.size * a, _sparkPaint);
    }

    // 4. Bass beat high-contrast Noir flash overlay
    if (_beatFlash > 0.02) {
      _beatFlashPaint.color = Color.fromRGBO(255, 255, 255, _beatFlash * 0.11);
      canvas.drawRect(Offset.zero & arenaSize, _beatFlashPaint);
    }

    // 5. Missed-box crimson danger pulse & VHS glitch scanlines
    if (_missFlash > 0.02) {
      final a = _missFlash.clamp(0.0, 1.0);
      // Crimson bottom-edge impact glow
      _missGlitchPaint.shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          Color.fromRGBO(255, 45, 68, a * 0.42),
          Color.fromRGBO(255, 45, 68, a * 0.12),
          const Color(0x00FF2D44),
        ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(Offset.zero & arenaSize);
      canvas.drawRect(Offset.zero & arenaSize, _missGlitchPaint);
      _missGlitchPaint.shader = null;

      // Red frame border flash
      _fxStrokePaint
        ..strokeWidth = 6.0 * a
        ..color = Color.fromRGBO(255, 59, 78, a * 0.72);
      canvas.drawRect(Offset.zero & arenaSize, _fxStrokePaint);

      // Brief horizontal glitch scanline bars
      for (int g = 0; g < 3; g++) {
        final barY = _rng.nextDouble() * arenaSize.height;
        final barH = 2.0 + _rng.nextDouble() * 5.0;
        _missGlitchPaint.color = g == 0
            ? Color.fromRGBO(255, 59, 78, a * 0.45)
            : Color.fromRGBO(255, 255, 255, a * 0.22);
        canvas.drawRect(
          Rect.fromLTWH(0, barY, arenaSize.width, barH),
          _missGlitchPaint,
        );
      }
    }

    canvas.restore();
  }

  void _renderWordShooter(
    Canvas canvas,
    Size arenaSize,
    SpectrumSnapshot spectrum,
  ) {
    final pulseScale = 1.0 + spectrum.beatIntensity * 0.045;

    // 1. Descending synchronized lyric words (zero per-frame blur or TextPainter layout)
    for (final word in _fallingWords) {
      final alpha = word.opacity.clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;

      canvas.save();
      canvas.translate(word.center.dx, word.center.dy);
      canvas.scale(pulseScale, pulseScale);

      final localRect = Rect.fromCenter(
        center: Offset.zero,
        width: word.width,
        height: word.height,
      );
      final rrect = RRect.fromRectAndRadius(
        localRect,
        const Radius.circular(3),
      );

      // Lightweight soft outer halo (no expensive MaskFilter.blur)
      _wordHaloPaint.color = Color.fromRGBO(
        255,
        255,
        255,
        (0.06 + spectrum.midEnergy * 0.05) * alpha,
      );
      canvas.drawRRect(rrect.inflate(3.5), _wordHaloPaint);

      // Deep monochrome plate (subtle flash when bounced off a red blocked side)
      final plateColor = word.hitFlash > 0.01
          ? Color.lerp(
              Color.fromRGBO(14, 14, 18, 0.86 * alpha),
              Color.fromRGBO(110, 110, 120, 0.9 * alpha),
              word.hitFlash,
            )!
          : Color.fromRGBO(14, 14, 18, 0.86 * alpha);
      _wordPlatePaint.color = plateColor;
      canvas.drawRRect(rrect, _wordPlatePaint);

      // Crisp silver-white border (2 open/hittable sides stay clean white)
      _wordBorderPaint
        ..strokeWidth = spectrum.inBeatWindow ? 1.8 : 1.35
        ..color = Color.fromRGBO(
          255,
          255,
          255,
          (spectrum.inBeatWindow ? 0.95 : 0.82) * alpha,
        );
      canvas.drawRRect(rrect, _wordBorderPaint);

      // Highlight the 2 non-hittable (blocked) edges in red unless allSidesOpen is active
      if (!_hasPowerUp(PowerUpType.allSidesOpen)) {
        _redGlowPaint.color = Color.fromRGBO(255, 59, 78, 0.24 * alpha);
        _redEdgePaint.color = Color.fromRGBO(255, 68, 86, alpha);

        for (final side in WordSide.values) {
          if (word.weakSides.contains(side)) continue;
          final (Offset edgeStart, Offset edgeEnd) = switch (side) {
            WordSide.top => (
              Offset(localRect.left + 2, localRect.top),
              Offset(localRect.right - 2, localRect.top),
            ),
            WordSide.bottom => (
              Offset(localRect.left + 2, localRect.bottom),
              Offset(localRect.right - 2, localRect.bottom),
            ),
            WordSide.left => (
              Offset(localRect.left, localRect.top + 2),
              Offset(localRect.left, localRect.bottom - 2),
            ),
            WordSide.right => (
              Offset(localRect.right, localRect.top + 2),
              Offset(localRect.right, localRect.bottom - 2),
            ),
          };
          canvas.drawLine(edgeStart, edgeEnd, _redGlowPaint);
          canvas.drawLine(edgeStart, edgeEnd, _redEdgePaint);
        }
      }

      // Paint pre-laid-out typography (zero TextPainter.layout cost per frame)
      final tp = word.textPainter;
      tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));

      canvas.restore();
    }

    // 1b. Descending power-up gifts (diamond capsules)
    for (final gift in _fallingGifts) {
      final alpha = gift.opacity.clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;
      final accent = gift.type.accentColor;
      final r = gift.radius * (1.0 + math.sin(gift.phase * 1.5) * 0.06);

      canvas.save();
      canvas.translate(gift.center.dx, gift.center.dy);

      final diamond = Path()
        ..moveTo(0, -r)
        ..lineTo(r, 0)
        ..lineTo(0, r)
        ..lineTo(-r, 0)
        ..close();

      _giftFillPaint.color = Color.fromRGBO(14, 14, 20, 0.9 * alpha);
      canvas.drawPath(diamond, _giftFillPaint);

      _giftBorderPaint
        ..strokeWidth = 2.0
        ..color = accent.withValues(alpha: alpha);
      canvas.drawPath(diamond, _giftBorderPaint);

      final bp = gift.badgePainter;
      bp.paint(canvas, Offset(-bp.width * 0.5, -bp.height * 0.5));
      canvas.restore();
    }

    // 1c. Shockwave rings & horizontal laser sweep beams
    for (final ring in _shockwaves) {
      final a = (1.0 - ring.progress).clamp(0.0, 1.0);
      _fxStrokePaint
        ..strokeWidth = 2.5 * a + 0.5
        ..color = ring.color.withValues(alpha: a * 0.8);
      canvas.drawCircle(
        ring.center,
        ring.maxRadius * ring.progress,
        _fxStrokePaint,
      );
    }
    for (final beam in _laserBeams) {
      final a = (beam.life / beam.maxLife).clamp(0.0, 1.0);
      _shieldPaint
        ..strokeWidth = 10.0 * a
        ..color = beam.color.withValues(alpha: a * 0.35);
      canvas.drawLine(
        Offset(0, beam.y),
        Offset(arenaSize.width, beam.y),
        _shieldPaint,
      );
      _shieldPaint
        ..strokeWidth = 2.5 * a
        ..color = Color.fromRGBO(255, 255, 255, a);
      canvas.drawLine(
        Offset(0, beam.y),
        Offset(arenaSize.width, beam.y),
        _shieldPaint,
      );
    }

    // 1d. Bottom safety shield barrier (when KALKAN is active)
    if (_hasPowerUp(PowerUpType.bottomShield)) {
      final shieldY = arenaSize.height * 0.92;
      _shieldPaint
        ..strokeWidth = 7.0
        ..color = PowerUpType.bottomShield.accentColor.withValues(alpha: 0.25);
      canvas.drawLine(
        Offset(12, shieldY),
        Offset(arenaSize.width - 12, shieldY),
        _shieldPaint,
      );
      _shieldPaint
        ..strokeWidth = 2.4
        ..color = PowerUpType.bottomShield.accentColor.withValues(alpha: 0.9);
      canvas.drawLine(
        Offset(12, shieldY),
        Offset(arenaSize.width - 12, shieldY),
        _shieldPaint,
      );
    }

    // 2. Aiming dashed trajectory + reflected bounce dashed line
    final traj = _aimTrajectory;
    if (_availableBalls > 0 && _isAiming && traj != null) {
      _drawDashedLine(
        canvas,
        traj.origin,
        traj.primaryEnd,
        dashLength: 8.5,
        gapLength: 6.0,
        paint: _aimPrimaryPaint,
      );

      if (traj.reflectionEnd != null) {
        canvas.drawCircle(traj.primaryEnd, 3.8, _aimBounceDotPaint);
        _drawDashedLine(
          canvas,
          traj.primaryEnd,
          traj.reflectionEnd!,
          dashLength: 7.5,
          gapLength: 6.5,
          paint: _aimSecondaryPaint,
        );
      }
    }

    // 3. Bottom-center launch anchor ring & ready ball (when balls are available)
    final ballRadius = _effectiveBallRadius;
    final ballColor = _hasPowerUp(PowerUpType.pierceBall)
        ? PowerUpType.pierceBall.accentColor
        : _hasPowerUp(PowerUpType.explosiveBall)
        ? PowerUpType.explosiveBall.accentColor
        : const Color(0xFFFFFFFF);
    _ballCorePaint.color = ballColor;
    _ballHaloPaint.color = ballColor.withValues(alpha: 0.22);

    final anchorRadius = ballRadius + 6.0 + spectrum.beatIntensity * 3.0;
    _anchorRingPaint.color = Color.fromRGBO(
      255,
      255,
      255,
      _availableBalls > 0 ? (0.28 + spectrum.beatIntensity * 0.25) : 0.12,
    );
    canvas.drawCircle(_ballOrigin, anchorRadius, _anchorRingPaint);

    if (_availableBalls > 0) {
      canvas.drawCircle(_ballOrigin, ballRadius + 4.5, _ballHaloPaint);
      canvas.drawCircle(_ballOrigin, ballRadius, _ballCorePaint);
    }

    // 4. All active in-flight balls & their motion trails
    for (final ball in _activeBalls) {
      final trailLen = ball.trail.length;
      for (int i = 0; i < trailLen; i++) {
        final t = (i + 1) / trailLen;
        _trailPaint.color = ballColor.withValues(alpha: t * 0.28);
        canvas.drawCircle(ball.trail[i], ballRadius * t * 0.85, _trailPaint);
      }
      canvas.drawCircle(ball.position, ballRadius + 4.5, _ballHaloPaint);
      canvas.drawCircle(ball.position, ballRadius, _ballCorePaint);
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end, {
    required double dashLength,
    required double gapLength,
    required Paint paint,
  }) {
    final delta = end - start;
    final totalLength = delta.distance;
    if (totalLength < 1e-3) return;
    final dir = delta / totalLength;
    double dist = 0.0;
    while (dist < totalLength) {
      final segEnd = math.min(dist + dashLength, totalLength);
      canvas.drawLine(start + dir * dist, start + dir * segEnd, paint);
      dist += dashLength + gapLength;
    }
  }

  void _spawnSparks(Offset origin, int count) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2.0;
      final speed = 60 + _rng.nextDouble() * 190;
      final life = 0.25 + _rng.nextDouble() * 0.35;
      _sparks.add(
        NoirSpark(
          position: origin,
          velocity: Offset(math.cos(angle) * speed, math.sin(angle) * speed),
          life: life,
          maxLife: life,
          size: 1.5 + _rng.nextDouble() * 2.2,
        ),
      );
    }
  }

  bool _circleIntersectsRect(Offset c, double r, Rect rect) {
    final closestX = c.dx.clamp(rect.left, rect.right);
    final closestY = c.dy.clamp(rect.top, rect.bottom);
    final dx = c.dx - closestX;
    final dy = c.dy - closestY;
    return (dx * dx + dy * dy) <= r * r;
  }

  /// Bounces [ball] off [word.rect], pushes it cleanly outside the box,
  /// and returns true iff the ball struck one of [word.weakSides].
  bool _bounceBallOffWord(
    ActiveBall ball,
    FallingWord word,
    double ballRadius,
  ) {
    final rect = word.rect;
    final overlapLeft = (ball.position.dx + ballRadius) - rect.left;
    final overlapRight = rect.right - (ball.position.dx - ballRadius);
    final overlapTop = (ball.position.dy + ballRadius) - rect.top;
    final overlapBottom = rect.bottom - (ball.position.dy - ballRadius);

    double minOverlap = overlapLeft;
    WordSide hitSide = WordSide.left;
    if (overlapRight < minOverlap) {
      minOverlap = overlapRight;
      hitSide = WordSide.right;
    }
    if (overlapTop < minOverlap) {
      minOverlap = overlapTop;
      hitSide = WordSide.top;
    }
    if (overlapBottom < minOverlap) {
      minOverlap = overlapBottom;
      hitSide = WordSide.bottom;
    }

    // Small corner forgiveness if the ball grazes right on one of the open edges
    bool hitOpenSide = word.weakSides.contains(hitSide);
    if (!hitOpenSide) {
      for (final side in word.weakSides) {
        final weakOverlap = switch (side) {
          WordSide.left => overlapLeft,
          WordSide.right => overlapRight,
          WordSide.top => overlapTop,
          WordSide.bottom => overlapBottom,
        };
        if (weakOverlap <= minOverlap + 3.5) {
          hitOpenSide = true;
          break;
        }
      }
    }

    switch (hitSide) {
      case WordSide.left:
        ball.position = Offset(rect.left - ballRadius - 0.5, ball.position.dy);
        ball.velocity = Offset(-ball.velocity.dx.abs(), ball.velocity.dy);
      case WordSide.right:
        ball.position = Offset(rect.right + ballRadius + 0.5, ball.position.dy);
        ball.velocity = Offset(ball.velocity.dx.abs(), ball.velocity.dy);
      case WordSide.top:
        ball.position = Offset(ball.position.dx, rect.top - ballRadius - 0.5);
        ball.velocity = Offset(ball.velocity.dx, -ball.velocity.dy.abs());
      case WordSide.bottom:
        ball.position = Offset(
          ball.position.dx,
          rect.bottom + ballRadius + 0.5,
        );
        ball.velocity = Offset(ball.velocity.dx, ball.velocity.dy.abs());
    }

    return hitOpenSide;
  }

  void _emitHud(SpectrumSnapshot spectrum) {
    final activePills = _activePowerUps.entries
        .map(
          (e) => ActivePowerUpHud(
            type: e.key,
            label: e.key.label,
            remainingSeconds: e.value,
            durationSeconds: e.key.durationSeconds,
            accentColor: e.key.accentColor,
          ),
        )
        .toList(growable: false);

    final nextState = GameHudState(
      score: _score,
      combo: _combo,
      lives: _totalBalls,
      readyBalls: _availableBalls,
      missedWords: _missedWords,
      stage: _stage,
      trackTitle: track.title,
      positionMs: audioEngine.positionMs,
      durationMs: track.durationMs,
      isPaused: _isPaused,
      isGameOver: _isGameOver,
      stageCleared: _stageCleared,
      spectrum: spectrum,
      beatFlash: _beatFlash,
      activeLyric: '',
      activePowerUps: activePills,
    );

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      _pendingHudState = nextState;
      if (!_hudPostFrameScheduled) {
        _hudPostFrameScheduled = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          _hudPostFrameScheduled = false;
          final pending = _pendingHudState;
          _pendingHudState = null;
          if (pending != null) {
            hudNotifier.value = pending;
          }
        });
      }
      return;
    }

    _pendingHudState = null;
    hudNotifier.value = nextState;
  }
}
