import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:noir_pulse/audio/fft_analyzer.dart';
import 'package:noir_pulse/models/track_info.dart';

/// Low-latency audio & real-time FFT spectrum engine powered by `flutter_soloud`.
///
/// - Enables SoLoud's C++ FFT pipeline (`windowSize: 1024` -> 512 FFT bins at 44.1 kHz).
/// - Exposes exact playback position in milliseconds via `SoLoud.instance.getPosition(handle)`.
/// - Falls back to a deterministic beat clock if native audio is unavailable (e.g. headless tests).
class NoirAudioEngine {
  NoirAudioEngine({FftAnalyzer? analyzer})
      : analyzer = analyzer ?? FftAnalyzer(sampleRate: 44100.0);

  final FftAnalyzer analyzer;

  AudioSource? _currentSource;
  SoundHandle? _currentHandle;
  StreamSubscription<AudioVisualizationData>? _vizSub;
  Float32List? _latestRawFft;

  bool _initialized = false;
  bool _fallbackMode = false;
  bool _isPlaying = false;
  bool _isPaused = false;
  double _fallbackElapsedSec = 0.0;
  double _trackBpm = 120.0;
  int _trackDurationMs = 180000;
  double _glitchTimer = 0.0;
  static const double _glitchDuration = 0.42;

  bool get isPlaying => _isPlaying && !_isPaused;
  bool get isPaused => _isPaused;
  bool get isUsingFallback => _fallbackMode;
  SpectrumSnapshot get snapshot => analyzer.latest;

  /// True once the currently loaded non-looping track has reached its end.
  bool get isTrackFinished {
    if (!_isPlaying || _isPaused) return false;
    if (_fallbackMode) {
      return (_fallbackElapsedSec * 1000).round() >= _trackDurationMs;
    }
    final handle = _currentHandle;
    if (handle == null || !SoLoud.instance.isInitialized) {
      return false;
    }
    try {
      if (!SoLoud.instance.getIsValidVoiceHandle(handle)) {
        return true;
      }
      final pos = SoLoud.instance.getPosition(handle).inMilliseconds;
      return _trackDurationMs > 0 && pos >= _trackDurationMs - 300;
    } catch (_) {
      return false;
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      final soloud = SoLoud.instance;
      if (!soloud.isInitialized) {
        await soloud.init(sampleRate: 44100, channels: Channels.stereo);
      }
      soloud.setVisualizationEnabled(
        true,
        windowSize: 1024, // 512 FFT bins (~43.06 Hz/bin at 44.1 kHz)
        kind: VisualizationKind.waveAndFft,
        channel: VisualizationChannel.merged,
      );
      _vizSub?.cancel();
      _vizSub = soloud.audioVisualizationEvents.listen((event) {
        final fft = event.fftData;
        if (fft != null && fft.isNotEmpty) {
          _latestRawFft = fft;
        }
      });
      _initialized = true;
      _fallbackMode = false;
    } catch (e) {
      debugPrint('SoLoud init fallback activated: $e');
      _initialized = true;
      _fallbackMode = true;
    }
  }

  Future<void> loadAndPlay(TrackInfo track, {int startPositionMs = 0}) async {
    await init();
    await stop();
    analyzer.reset();
    _trackBpm = track.bpm;
    _trackDurationMs = track.durationMs;
    final clampedStartMs =
        startPositionMs.clamp(0, math.max(0, track.durationMs - 500)).toInt();
    _fallbackElapsedSec = clampedStartMs / 1000.0;
    _glitchTimer = 0.0;

    if (_fallbackMode) {
      _isPlaying = true;
      _isPaused = false;
      return;
    }

    try {
      final soloud = SoLoud.instance;
      final source = track.isAsset
          ? await soloud.loadAsset(track.audioPath, mode: LoadMode.memory)
          : await soloud.loadFile(track.audioPath, mode: LoadMode.memory);
      final handle = soloud.play(source, looping: false, volume: 0.9);
      if (clampedStartMs > 0) {
        soloud.seek(handle, Duration(milliseconds: clampedStartMs));
      }
      _currentSource = source;
      _currentHandle = handle;
      _isPlaying = true;
      _isPaused = false;
    } catch (e) {
      debugPrint('SoLoud load/play fallback for ${track.audioPath}: $e');
      _fallbackMode = true;
      _isPlaying = true;
      _isPaused = false;
    }
  }

  /// Triggers a brief vinyl-drag / audio stutter distortion (e.g. when a box
  /// reaches the bottom of the screen).
  void triggerMissGlitch() {
    if (!_isPlaying || _isPaused) return;
    _glitchTimer = _glitchDuration;
    _applyGlitchAudio(0.0);
  }

  void _applyGlitchAudio(double progress) {
    if (_fallbackMode || !SoLoud.instance.isInitialized) return;
    final handle = _currentHandle;
    if (handle == null) return;
    try {
      if (!SoLoud.instance.getIsValidVoiceHandle(handle)) return;
      if (progress >= 1.0) {
        SoLoud.instance.setRelativePlaySpeed(handle, 1.0);
        SoLoud.instance.setVolume(handle, 0.9);
        return;
      }
      // Abrupt tape-drag pitch drop + rapid stutter, then smooth recovery
      final double speed;
      final double vol;
      if (progress < 0.55) {
        final p = progress / 0.55;
        speed = (0.64 + math.sin(p * 26.0) * 0.14).clamp(0.45, 0.95);
        vol = (0.50 + math.sin(p * 34.0) * 0.35).clamp(0.18, 0.90);
      } else {
        final recover = (progress - 0.55) / 0.45;
        speed = 0.72 + recover * 0.28;
        vol = 0.55 + recover * 0.35;
      }
      SoLoud.instance.setRelativePlaySpeed(handle, speed);
      SoLoud.instance.setVolume(handle, vol);
    } catch (_) {}
  }

  /// Called at 60 FPS inside Flame's `update(double dt)`.
  SpectrumSnapshot tick(double dt) {
    if (!_isPlaying || _isPaused) {
      return analyzer.decay(dt);
    }

    if (_glitchTimer > 0.0) {
      _glitchTimer = math.max(0.0, _glitchTimer - dt);
      final progress = 1.0 - (_glitchTimer / _glitchDuration);
      _applyGlitchAudio(_glitchTimer <= 0.0 ? 1.0 : progress);
    }

    if (_fallbackMode) {
      _fallbackElapsedSec += dt;
      final syntheticFft = _generateSyntheticFft(_fallbackElapsedSec);
      return analyzer.process(syntheticFft, dt);
    }

    final fft = _latestRawFft;
    if (fft != null) {
      _latestRawFft = null;
      return analyzer.process(fft, dt);
    }
    return analyzer.decay(dt);
  }

  /// Exact playback position in milliseconds for LRC lyric synchronization.
  int get positionMs {
    if (!_isPlaying) return 0;
    if (_fallbackMode) {
      return (_fallbackElapsedSec * 1000).round().clamp(0, _trackDurationMs);
    }
    final handle = _currentHandle;
    if (handle == null || !SoLoud.instance.isInitialized) {
      return 0;
    }
    try {
      if (!SoLoud.instance.getIsValidVoiceHandle(handle)) {
        return _trackDurationMs;
      }
      return SoLoud.instance.getPosition(handle).inMilliseconds;
    } catch (_) {
      return 0;
    }
  }

  void togglePause() {
    if (!_isPlaying) return;
    _isPaused = !_isPaused;
    if (!_fallbackMode && _currentHandle != null) {
      try {
        SoLoud.instance.setPause(_currentHandle!, _isPaused);
      } catch (_) {}
    }
  }

  void setPaused(bool paused) {
    if (!_isPlaying || _isPaused == paused) return;
    _isPaused = paused;
    if (!_fallbackMode && _currentHandle != null) {
      try {
        SoLoud.instance.setPause(_currentHandle!, _isPaused);
      } catch (_) {}
    }
  }

  /// Seeks the currently playing track back to 00:00 and resumes playback.
  void restart() {
    analyzer.reset();
    _fallbackElapsedSec = 0.0;
    _glitchTimer = 0.0;
    _isPaused = false;
    if (!_fallbackMode && SoLoud.instance.isInitialized) {
      final handle = _currentHandle;
      final source = _currentSource;
      try {
        if (handle != null && SoLoud.instance.getIsValidVoiceHandle(handle)) {
          SoLoud.instance.setRelativePlaySpeed(handle, 1.0);
          SoLoud.instance.setVolume(handle, 0.9);
          SoLoud.instance.seek(handle, Duration.zero);
          SoLoud.instance.setPause(handle, false);
        } else if (source != null) {
          _currentHandle =
              SoLoud.instance.play(source, looping: false, volume: 0.9);
        }
      } catch (_) {}
    }
  }

  Future<void> stop() async {
    _isPlaying = false;
    _isPaused = false;
    _latestRawFft = null;
    if (!_fallbackMode && SoLoud.instance.isInitialized) {
      final handle = _currentHandle;
      final source = _currentSource;
      _currentHandle = null;
      _currentSource = null;
      if (handle != null) {
        try {
          await SoLoud.instance.stop(handle);
        } catch (_) {}
      }
      if (source != null) {
        try {
          await SoLoud.instance.disposeSource(source);
        } catch (_) {}
      }
    }
  }

  Future<void> dispose() async {
    await stop();
    await _vizSub?.cancel();
    _vizSub = null;
  }

  Float32List _generateSyntheticFft(double t) {
    final bins = Float32List(512);
    final beatDur = 60.0 / _trackBpm;
    final beatPos = (t % beatDur) / beatDur;
    final kickEnv = math.exp(-beatPos * 7.0);
    final vocalEnv = 0.35 + 0.55 * (0.5 + 0.5 * math.sin(t * 1.4));

    for (int i = 0; i < 4; i++) {
      bins[i] = (kickEnv * (0.85 - i * 0.14)).clamp(0.0, 1.0);
    }
    for (int i = 7; i < 70; i++) {
      final wave = 0.5 + 0.5 * math.sin(t * 3.1 + i * 0.25);
      bins[i] = (vocalEnv * wave * 0.42).clamp(0.0, 1.0);
    }
    for (int i = 70; i < 160; i++) {
      bins[i] = (0.08 + 0.08 * math.sin(t * 9.0 + i)).clamp(0.0, 1.0);
    }
    return bins;
  }
}
