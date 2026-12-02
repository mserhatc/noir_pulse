import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:noir_pulse/audio/fft_analyzer.dart';
import 'package:noir_pulse/game/noir_components.dart';
import 'package:noir_pulse/game/noir_game.dart';
import 'package:noir_pulse/lyrics/lrc_parser.dart';
import 'package:noir_pulse/main.dart';

void main() {
  group('FftAnalyzer', () {
    test('extracts bass (0-150 Hz) and triggers beat phase', () {
      final analyzer = FftAnalyzer(sampleRate: 44100.0);
      final bins = Float32List(512);
      // Strong bass kick in bins 0..3 (~0-172 Hz)
      bins[0] = 0.85;
      bins[1] = 0.78;
      bins[2] = 0.65;
      bins[3] = 0.50;

      final snap = analyzer.process(bins, 0.016);
      expect(snap.bassEnergy, greaterThan(0.4));
      expect(snap.isBeat, isTrue);
      expect(snap.beatPhase, 1);
      expect(snap.inBeatWindow, isTrue);
    });

    test('separates vocal/mid band (300 Hz-3 kHz) from bass', () {
      final analyzer = FftAnalyzer(sampleRate: 44100.0);
      final bins = Float32List(512);
      // Fill mid bins (7..70) with vocal energy, keep bass at 0
      for (int i = 7; i < 70; i++) {
        bins[i] = 0.45;
      }

      final snap = analyzer.process(bins, 0.016);
      expect(snap.bassEnergy, lessThan(0.05));
      expect(snap.midEnergy, greaterThan(0.25));
      expect(snap.isBeat, isFalse);
    });
  });

  group('LrcParser', () {
    test('parses timestamps, metadata, and resolves active line', () {
      const sample = '''
[ti:Midnight Rain]
[ar:Noir Pulse]
[00:01.00]RAIN FALLS IN MONOCHROME
[00:04.50]SHADOWS BREAK THE SILENCE
[00:08.000]EVERY BEAT SHATTERS GLASS
''';
      final doc = LrcParser.parse(sample);
      expect(doc.title, 'Midnight Rain');
      expect(doc.artist, 'Noir Pulse');
      expect(doc.lines.length, 3);
      expect(doc.activeLineAt(500), isNull);
      expect(doc.activeLineAt(1200)?.text, 'RAIN FALLS IN MONOCHROME');
      expect(doc.activeLineAt(5000)?.text, 'SHADOWS BREAK THE SILENCE');
      expect(doc.activeLineAt(9000)?.text, 'EVERY BEAT SHATTERS GLASS');
    });

    test('splits timed lines into synchronized word cues with Turkish uppercase', () {
      const sample = '''
[00:10.00]Kalbim yoksun,
[00:14.00]Zehir tadın?
''';
      final doc = LrcParser.parse(sample);
      final cues = doc.buildWordCues();
      expect(cues.length, 4);
      expect(cues[0].word, 'KALBİM');
      expect(cues[0].timestampMs, 10000);
      expect(cues[1].word, 'YOKSUN');
      expect(cues[1].timestampMs, greaterThan(10000));
      expect(cues[1].timestampMs, lessThan(14000));
      expect(cues[2].word, 'ZEHİR');
      expect(cues[2].timestampMs, 14000);
      expect(cues[3].word, 'TADIN');
    });
  });

  group('AimTrajectory', () {
    test('computes primary dashed ray to side wall and reflected bounce ray', () {
      const arena = Size(400, 800);
      const origin = Offset(200, 688);
      // Aim toward upper-right so ray hits right wall (x = 392)
      final traj = AimTrajectory.compute(
        origin: origin,
        target: const Offset(350, 500),
        arenaSize: arena,
        ballRadius: 8.0,
      );

      expect(traj.launchDirection.dx, greaterThan(0));
      expect(traj.launchDirection.dy, lessThan(0));
      expect(traj.primaryEnd.dx, closeTo(392.0, 0.5));
      expect(traj.reflectionEnd, isNotNull);
      // Reflected ray must head back toward the left (dx < primaryEnd.dx) and upward
      expect(traj.reflectionEnd!.dx, lessThan(traj.primaryEnd.dx));
      expect(traj.reflectionEnd!.dy, lessThan(traj.primaryEnd.dy));
      expect(NoirPulseGame.initialBalls, 6);
      expect(PowerUpType.values.length, greaterThan(10));
    });
  });

  testWidgets('NoirPulseApp renders chapters ordered by difficulty with locks',
      (tester) async {
    await tester.pumpWidget(const NoirPulseApp(showSplash: false));
    expect(find.text('NOIR PULSE'), findsOneWidget);
    expect(find.text('BEKLEDİM'), findsOneWidget);
    expect(find.text('BÖLÜM 1 BAŞLAT'), findsOneWidget);
    expect(find.text('LAZER BULMACA'), findsNothing);
    expect(find.text('TUĞLA KIRMA'), findsNothing);
  });
}
