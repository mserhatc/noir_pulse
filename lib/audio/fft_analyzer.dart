import 'dart:math' as math;
import 'dart:typed_data';

/// Immutable snapshot of real-time audio spectrum bands and beat state.
class SpectrumSnapshot {
  const SpectrumSnapshot({
    required this.bassEnergy,
    required this.midEnergy,
    required this.highEnergy,
    required this.isBeat,
    required this.beatIntensity,
    required this.beatPhase,
    required this.visualizerBars,
  });

  static final SpectrumSnapshot zero = SpectrumSnapshot(
    bassEnergy: 0,
    midEnergy: 0,
    highEnergy: 0,
    isBeat: false,
    beatIntensity: 0,
    beatPhase: 0,
    visualizerBars: Float32List(32),
  );

  /// Normalized 0..1 energy in 0–150 Hz (Bass / Kick).
  final double bassEnergy;

  /// Normalized 0..1 energy in 300 Hz–3 kHz (Vocals / Melody).
  final double midEnergy;

  /// Normalized 0..1 energy above 3 kHz (Rain / Hi-hats / Air).
  final double highEnergy;

  /// True on the exact frame a bass beat crosses the adaptive threshold.
  final bool isBeat;

  /// Smoothly decaying 0..1 pulse peaking at 1.0 on every beat.
  final double beatIntensity;

  /// Monotonically increasing beat counter used to toggle phase-shifting blocks.
  final int beatPhase;

  /// 32-band downsampled spectrum for HUD visualization (0..1).
  final Float32List visualizerBars;

  /// Whether we are currently inside the active beat window for Bass-Beat blocks.
  bool get inBeatWindow => beatIntensity >= 0.42;
}

/// Real-time FFT frequency band extractor & adaptive bass beat detector.
///
/// Designed for 44.1 kHz audio (Nyquist = 22,050 Hz) with 256 or 512 FFT bins.
class FftAnalyzer {
  FftAnalyzer({
    this.sampleRate = 44100.0,
    this.beatThresholdRatio = 1.28,
    this.minBassThreshold = 0.22,
    this.beatCooldownSeconds = 0.22,
    this.visualizerBarCount = 32,
  }) : _bars = Float32List(visualizerBarCount);

  final double sampleRate;
  final double beatThresholdRatio;
  final double minBassThreshold;
  final double beatCooldownSeconds;
  final int visualizerBarCount;

  final Float32List _bars;

  double _smoothedBass = 0.0;
  double _smoothedMid = 0.0;
  double _smoothedHigh = 0.0;
  double _bassAverage = 0.15;
  double _beatIntensity = 0.0;
  double _timeSinceLastBeat = 1.0;
  int _beatPhase = 0;

  SpectrumSnapshot _latest = SpectrumSnapshot.zero;
  SpectrumSnapshot get latest => _latest;

  /// Processes a raw FFT magnitude buffer (values typically in 0..1)
  /// and updates bass (0-150 Hz), mid (300 Hz-3 kHz), and high (>3 kHz) bands.
  SpectrumSnapshot process(Float32List fftBins, double dt) {
    if (fftBins.isEmpty) {
      return decay(dt);
    }

    final nyquist = sampleRate * 0.5;
    final binHz = nyquist / fftBins.length;

    // 0 - 150 Hz (Bass / Kick)
    final bassEnd = math.max(1, (150.0 / binHz).ceil()).clamp(1, fftBins.length);
    // 300 Hz - 3000 Hz (Vocal / Melody)
    final midStart = (300.0 / binHz).floor().clamp(0, fftBins.length - 1);
    final midEnd = math
        .max(midStart + 1, (3000.0 / binHz).ceil())
        .clamp(midStart + 1, fftBins.length);
    // 3000 Hz - 12000 Hz (Highs / Rain / Percussion)
    final highStart = midEnd.clamp(0, fftBins.length - 1);
    final highEnd = math
        .max(highStart + 1, (12000.0 / binHz).ceil())
        .clamp(highStart + 1, fftBins.length);

    final rawBass = _bandAverage(fftBins, 0, bassEnd);
    final rawMid = _bandAverage(fftBins, midStart, midEnd);
    final rawHigh = _bandAverage(fftBins, highStart, highEnd);

    // Apply slight gain curve so subtle 16-bit WAV dynamics read clearly.
    final normBass = (rawBass * 1.65).clamp(0.0, 1.0);
    final normMid = (rawMid * 2.10).clamp(0.0, 1.0);
    final normHigh = (rawHigh * 2.40).clamp(0.0, 1.0);

    // Fast attack, smooth release
    _smoothedBass = _lerpAttackRelease(_smoothedBass, normBass, 0.55, 0.18);
    _smoothedMid = _lerpAttackRelease(_smoothedMid, normMid, 0.40, 0.14);
    _smoothedHigh = _lerpAttackRelease(_smoothedHigh, normHigh, 0.45, 0.16);

    // Adaptive beat detection on bass energy
    _timeSinceLastBeat += dt;
    final dynamicThreshold =
        math.max(minBassThreshold, _bassAverage * beatThresholdRatio);
    bool isBeat = false;
    if (normBass >= dynamicThreshold &&
        _timeSinceLastBeat >= beatCooldownSeconds) {
      isBeat = true;
      _beatIntensity = 1.0;
      _timeSinceLastBeat = 0.0;
      _beatPhase++;
    } else {
      _beatIntensity = math.max(0.0, _beatIntensity - dt * 3.4);
    }

    // Update rolling bass average slowly
    _bassAverage = _bassAverage * 0.94 + normBass * 0.06;

    // Downsample FFT into logarithmic-ish bars for HUD visualizer
    final usableBins = math.min(fftBins.length, highEnd);
    for (int i = 0; i < visualizerBarCount; i++) {
      final t0 = math.pow(i / visualizerBarCount, 1.65).toDouble();
      final t1 = math.pow((i + 1) / visualizerBarCount, 1.65).toDouble();
      final b0 = (t0 * usableBins).floor().clamp(0, fftBins.length - 1);
      final b1 =
          math.max(b0 + 1, (t1 * usableBins).ceil()).clamp(b0 + 1, fftBins.length);
      final val = (_bandAverage(fftBins, b0, b1) * 1.9).clamp(0.0, 1.0);
      _bars[i] = _lerpAttackRelease(_bars[i], val, 0.5, 0.18);
    }

    _latest = SpectrumSnapshot(
      bassEnergy: _smoothedBass,
      midEnergy: _smoothedMid,
      highEnergy: _smoothedHigh,
      isBeat: isBeat,
      beatIntensity: _beatIntensity,
      beatPhase: _beatPhase,
      visualizerBars: Float32List.fromList(_bars),
    );
    return _latest;
  }

  /// Decays energies smoothly when no new FFT packet arrived on this frame.
  SpectrumSnapshot decay(double dt) {
    _timeSinceLastBeat += dt;
    _beatIntensity = math.max(0.0, _beatIntensity - dt * 3.4);
    _smoothedBass = math.max(0.0, _smoothedBass - dt * 2.2);
    _smoothedMid = math.max(0.0, _smoothedMid - dt * 1.8);
    _smoothedHigh = math.max(0.0, _smoothedHigh - dt * 2.0);
    for (int i = 0; i < _bars.length; i++) {
      _bars[i] = math.max(0.0, _bars[i] - dt * 2.4);
    }
    _latest = SpectrumSnapshot(
      bassEnergy: _smoothedBass,
      midEnergy: _smoothedMid,
      highEnergy: _smoothedHigh,
      isBeat: false,
      beatIntensity: _beatIntensity,
      beatPhase: _beatPhase,
      visualizerBars: Float32List.fromList(_bars),
    );
    return _latest;
  }

  void reset() {
    _smoothedBass = 0;
    _smoothedMid = 0;
    _smoothedHigh = 0;
    _bassAverage = 0.15;
    _beatIntensity = 0;
    _timeSinceLastBeat = 1.0;
    _beatPhase = 0;
    _bars.fillRange(0, _bars.length, 0);
    _latest = SpectrumSnapshot.zero;
  }

  double _bandAverage(Float32List bins, int start, int end) {
    if (end <= start) return 0.0;
    double sum = 0.0;
    for (int i = start; i < end; i++) {
      sum += bins[i].abs();
    }
    return sum / (end - start);
  }

  double _lerpAttackRelease(
    double current,
    double target,
    double attack,
    double release,
  ) {
    final k = target > current ? attack : release;
    return current + (target - current) * k;
  }
}
