import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Generates 16-bit / 44.1 kHz PCM WAV tracks tailored for Noir Pulse FFT bands:
/// - Strong 45-120 Hz bass kicks for beat detection (0-150 Hz band)
/// - Expressive 350 Hz-2.4 kHz melodic/vocal-range tones (300 Hz-3 kHz band)
/// - Subtle rain-like high-frequency texture (>4 kHz)
void main() {
  final outDir = Directory('assets/audio');
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }

  _generateTrack(
    path: 'assets/audio/midnight_rain.wav',
    bpm: 120.0,
    durationSeconds: 32.0,
    chordProgressionHz: const [
      [220.0, 261.63, 329.63, 440.0], // Am
      [174.61, 220.0, 261.63, 349.23], // F
      [196.0, 246.94, 293.66, 392.0], // G
      [164.81, 207.65, 246.94, 329.63], // E
    ],
    melodyHz: const [
      659.25,
      587.33,
      523.25,
      493.88,
      440.00,
      523.25,
      587.33,
      659.25,
      783.99,
      659.25,
      587.33,
      523.25,
      493.88,
      523.25,
      440.00,
      392.00,
    ],
    syncopatedKick: false,
  );

  _generateTrack(
    path: 'assets/audio/shadow_prism.wav',
    bpm: 105.0,
    durationSeconds: 32.0,
    chordProgressionHz: const [
      [146.83, 220.0, 293.66, 349.23], // Dm
      [130.81, 196.0, 261.63, 329.63], // C
      [116.54, 174.61, 233.08, 293.66], // Bb
      [110.0, 164.81, 220.0, 277.18], // A
    ],
    melodyHz: const [
      587.33,
      698.46,
      880.00,
      698.46,
      659.25,
      523.25,
      587.33,
      440.00,
      466.16,
      587.33,
      698.46,
      587.33,
      554.37,
      440.00,
      523.25,
      587.33,
    ],
    syncopatedKick: true,
  );

  stdout.writeln('Generated 16-bit 44.1 kHz WAV assets successfully.');
}

void _generateTrack({
  required String path,
  required double bpm,
  required double durationSeconds,
  required List<List<double>> chordProgressionHz,
  required List<double> melodyHz,
  required bool syncopatedKick,
}) {
  const sampleRate = 44100;
  const numChannels = 2;
  const bitsPerSample = 16;
  final totalFrames = (sampleRate * durationSeconds).round();
  final beatDuration = 60.0 / bpm;
  final rng = math.Random(path.hashCode);

  final pcm = Int16List(totalFrames * numChannels);
  double noiseLP = 0.0;

  for (int i = 0; i < totalFrames; i++) {
    final t = i / sampleRate;
    final beatIndex = (t / beatDuration).floor();
    final beatTime = t - beatIndex * beatDuration;

    // 1. Deep Kick Drum (pitch sweep 115 Hz -> 42 Hz) -> strong 0-150 Hz energy
    double kick = 0.0;
    final isKickBeat = syncopatedKick
        ? (beatIndex % 4 == 0 || beatIndex % 4 == 2 || (beatIndex % 8 == 7))
        : true;
    if (isKickBeat && beatTime < 0.24) {
      final env = math.exp(-beatTime * 14.0);
      final freq = 42.0 + 73.0 * math.exp(-beatTime * 28.0);
      kick = math.sin(2 * math.pi * freq * beatTime) * env * 0.65;
    }

    // 2. Sub-bass pulse synced to chord root
    final chordIdx = (beatIndex ~/ 4) % chordProgressionHz.length;
    final chord = chordProgressionHz[chordIdx];
    final subFreq = chord[0] * 0.5;
    final subEnv = 0.35 + 0.65 * math.exp(-beatTime * 3.5);
    final subBass = math.sin(2 * math.pi * subFreq * t) * 0.16 * subEnv;

    // 3. Melancholic Noir Pad / Rhodes Chords (300 Hz - 1.5 kHz)
    double pad = 0.0;
    final barTime = (t % (beatDuration * 4)) / (beatDuration * 4);
    final padEnv = math.sin(math.pi * barTime).clamp(0.15, 1.0);
    for (int c = 0; c < chord.length; c++) {
      final f = chord[c] * 2.0; // shift into 300-900 Hz mid band
      pad += math.sin(2 * math.pi * f * t + c * 0.4) * 0.055 * padEnv;
    }

    // 4. Vocal-range Lead Melody (400 Hz - 1.8 kHz) with vibrato & phrase swells
    final noteStep = (t / (beatDuration * 2)).floor();
    final noteTime = t - noteStep * (beatDuration * 2);
    final noteFreq = melodyHz[noteStep % melodyHz.length];
    final vibrato = 1.0 + 0.006 * math.sin(2 * math.pi * 5.2 * t);
    final noteEnv = math.sin(
      (noteTime / (beatDuration * 2)).clamp(0.0, 1.0) * math.pi,
    );
    // Expressive swell every 2 bars so vocal mid-band dynamically rises and falls
    final phraseSwell =
        0.45 + 0.55 * (0.5 + 0.5 * math.sin(2 * math.pi * t / 8.0));
    final lead =
        (math.sin(2 * math.pi * noteFreq * vibrato * t) * 0.14 +
            math.sin(2 * math.pi * noteFreq * 2.0 * vibrato * t) * 0.045) *
        noteEnv *
        phraseSwell;

    // 5. Film Noir Rain / Vinyl Crackle + Soft Brush Hi-Hat
    final white = rng.nextDouble() * 2.0 - 1.0;
    noiseLP = noiseLP * 0.85 + white * 0.15;
    final rain = (white - noiseLP) * 0.025;
    final hatTime = t % (beatDuration * 0.5);
    final hat = (hatTime < 0.045)
        ? (white * math.exp(-hatTime * 75.0) * 0.09)
        : 0.0;

    // Gentle stereo width for pad & lead
    final panL = 0.5 + 0.25 * math.sin(2 * math.pi * t * 0.25);
    final panR = 1.0 - panL;

    final left =
        (kick +
                subBass +
                pad * (0.8 + panL * 0.4) +
                lead * (0.7 + panR * 0.5) +
                rain +
                hat)
            .clamp(-0.98, 0.98);
    final right =
        (kick +
                subBass +
                pad * (0.8 + panR * 0.4) +
                lead * (0.7 + panL * 0.5) +
                rain +
                hat)
            .clamp(-0.98, 0.98);

    pcm[i * 2] = (left * 32767.0).round().clamp(-32768, 32767);
    pcm[i * 2 + 1] = (right * 32767.0).round().clamp(-32768, 32767);
  }

  // Write standard RIFF WAVE header + PCM data
  final dataBytes = pcm.lengthInBytes;
  final header = ByteData(44);
  void writeAscii(int offset, String s) {
    for (int i = 0; i < s.length; i++) {
      header.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeAscii(0, 'RIFF');
  header.setUint32(4, 36 + dataBytes, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little); // PCM chunk size
  header.setUint16(20, 1, Endian.little); // AudioFormat = PCM
  header.setUint16(22, numChannels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(
    28,
    sampleRate * numChannels * (bitsPerSample ~/ 8),
    Endian.little,
  );
  header.setUint16(32, numChannels * (bitsPerSample ~/ 8), Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  writeAscii(36, 'data');
  header.setUint32(40, dataBytes, Endian.little);

  final file = File(path);
  final bytes = BytesBuilder(copy: false)
    ..add(header.buffer.asUint8List())
    ..add(pcm.buffer.asUint8List());
  file.writeAsBytesSync(bytes.toBytes(), flush: true);
}
