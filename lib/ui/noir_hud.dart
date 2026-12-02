import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:noir_pulse/game/noir_game.dart';

class NoirHud extends StatelessWidget {
  const NoirHud({
    super.key,
    required this.state,
    required this.onTogglePause,
    required this.onBackToMenu,
  });

  final GameHudState state;
  final VoidCallback onTogglePause;
  final VoidCallback onBackToMenu;

  String _formatTime(int ms) {
    final totalSec = (ms ~/ 1000).clamp(0, 3599);
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final spectrum = state.spectrum;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar: Back, Score / Stage, Mode & Shader toggle, Pause
            Row(
              children: [
                _NoirIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Menü',
                  onTap: onBackToMenu,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.trackTitle} • ${_formatTime((state.durationMs - state.positionMs).clamp(0, state.durationMs))}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: 10,
                          letterSpacing: 1.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            state.score.toString().padLeft(6, '0'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.2,
                            ),
                          ),
                          if (state.combo > 1) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white70),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                'x${state.combo}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                _NoirIconButton(
                  icon: state.isPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  tooltip: 'Duraklat',
                  onTap: onTogglePause,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Second row: Chapter, 6 ball dots on the left, 3 life/missed boxes on the right
            Row(
              children: [
                Text(
                  'BÖLÜM ${state.stage}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 2.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  children: List.generate(NoirPulseGame.initialBalls, (i) {
                    final isReady = i < state.readyBalls;
                    final isInFlight = !isReady && i < state.lives;
                    return Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isReady
                              ? Colors.white
                              : isInFlight
                              ? Colors.transparent
                              : Colors.white24,
                          border: isInFlight
                              ? Border.all(color: Colors.white70, width: 1.3)
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
                const Spacer(),
                // Remaining life boxes on the right edge (3 red boxes -> empty as lives are lost)
                Row(
                  children: List.generate(
                    NoirPulseGame.maxMissedWords,
                    (i) {
                      final remainingLives =
                          (NoirPulseGame.maxMissedWords - state.missedWords)
                              .clamp(0, NoirPulseGame.maxMissedWords);
                      final hasLife = i < remainingLives;
                      return Padding(
                        padding: EdgeInsets.only(
                          left: i == 0 ? 0 : 5,
                        ),
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(1.5),
                            color: hasLife
                                ? const Color(0xFFFF3B4E)
                                : Colors.transparent,
                            border: Border.all(
                              color: hasLife
                                  ? const Color(0xFFFF3B4E)
                                  : Colors.white54,
                              width: 1.2,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // Active timed power-up pills
            if (state.activePowerUps.isNotEmpty) ...[
              const SizedBox(height: 8),
              IgnorePointer(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: state.activePowerUps.map((p) {
                    final ratio = (p.remainingSeconds / p.durationSeconds)
                        .clamp(0.0, 1.0);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xAA0D0D12),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: p.accentColor.withValues(alpha: 0.85),
                          width: 1.0,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.label} ${p.remainingSeconds.toStringAsFixed(1)}s',
                            style: TextStyle(
                              color: p.accentColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            width: 68,
                            height: 2,
                            child: LinearProgressIndicator(
                              value: ratio,
                              backgroundColor: Colors.white12,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                p.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],

            const Spacer(),

            // Bottom live 32-band FFT Spectrum Visualizer
            IgnorePointer(
              child: SizedBox(
                height: 36,
                child: CustomPaint(
                  painter: _FftVisualizerPainter(
                    bars: spectrum.visualizerBars,
                    beatIntensity: spectrum.beatIntensity,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FftVisualizerPainter extends CustomPainter {
  const _FftVisualizerPainter({
    required this.bars,
    required this.beatIntensity,
  });

  final Float32List bars;
  final double beatIntensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final count = bars.length;
    final slotW = size.width / count;
    final barW = (slotW * 0.56).clamp(2.0, 8.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final h = (bars[i] * size.height).clamp(2.0, size.height);
      final x = i * slotW + (slotW - barW) * 0.5;
      final isBassBar = i < 4;
      paint.color = isBassBar
          ? Color.fromRGBO(255, 255, 255, 0.55 + beatIntensity * 0.45)
          : Color.fromRGBO(220, 220, 230, 0.25 + bars[i] * 0.55);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, barW, h),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FftVisualizerPainter oldDelegate) => true;
}

class _NoirIconButton extends StatelessWidget {
  const _NoirIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0x66000000),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white38),
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
      ),
    );
  }
}
