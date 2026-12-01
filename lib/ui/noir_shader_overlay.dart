import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen GPU Film Noir post-processing wrapper using Flutter's
/// `FragmentProgram` + `ImageFilter.shader` (Impeller on iOS & Android).
///
/// Uniform layout in `shaders/noir_post.frag`:
/// - [0, 1]: `uSize` (vec2, populated by ImageFilter.shader)
/// - [2]: `uTime` (float)
/// - [3]: `uBass` (float, 0..1)
/// - [4]: `uMid` (float, 0..1)
/// - [5]: `uBeatFlash` (float, 0..1)
/// - sampler 0: `uTexture` (populated by ImageFilter.shader)
class NoirShaderOverlay extends StatefulWidget {
  const NoirShaderOverlay({
    super.key,
    required this.bassEnergy,
    required this.midEnergy,
    required this.beatFlash,
    required this.enabled,
    required this.child,
  });

  final double bassEnergy;
  final double midEnergy;
  final double beatFlash;
  final bool enabled;
  final Widget child;

  @override
  State<NoirShaderOverlay> createState() => _NoirShaderOverlayState();
}

class _NoirShaderOverlayState extends State<NoirShaderOverlay>
    with SingleTickerProviderStateMixin {
  ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  double _elapsedSec = 0.0;

  @override
  void initState() {
    super.initState();
    _loadShader();
    _ticker = createTicker((elapsed) {
      if (!mounted || !widget.enabled) return;
      setState(() {
        _elapsedSec = elapsed.inMicroseconds / 1e6;
      });
    })
      ..start();
  }

  Future<void> _loadShader() async {
    try {
      final program =
          await ui.FragmentProgram.fromAsset('shaders/noir_post.frag');
      if (!mounted) return;
      setState(() {
        _program = program;
        _shader = program.fragmentShader();
      });
    } catch (e) {
      debugPrint('Noir shader unavailable, using fallback: $e');
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (!widget.enabled ||
        shader == null ||
        _program == null ||
        !ui.ImageFilter.isShaderFilterSupported) {
      return widget.child;
    }

    // Indices 0 & 1 are uSize (auto-filled by ImageFilter.shader)
    shader.setFloat(2, _elapsedSec);
    shader.setFloat(3, widget.bassEnergy.clamp(0.0, 1.0));
    shader.setFloat(4, widget.midEnergy.clamp(0.0, 1.0));
    shader.setFloat(5, widget.beatFlash.clamp(0.0, 1.0));

    return ImageFiltered(
      imageFilter: ui.ImageFilter.shader(shader),
      child: widget.child,
    );
  }
}
