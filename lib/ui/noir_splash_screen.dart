import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:noir_pulse/ui/noir_menu_screen.dart';

/// Cinematic Film Noir splash screen shown smoothly after native launch.
class NoirSplashScreen extends StatefulWidget {
  const NoirSplashScreen({super.key});

  @override
  State<NoirSplashScreen> createState() => _NoirSplashScreenState();
}

class _NoirSplashScreenState extends State<NoirSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    _navTimer = Timer(const Duration(milliseconds: 1650), _goToMenu);
  }

  void _goToMenu() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const NoirMenuScreen(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _navTimer?.cancel();
          _goToMenu();
        },
        child: FadeTransition(
          opacity: _opacity,
          child: SizedBox.expand(
            child: Image.asset(
              'assets/images/splash.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Center(
                child: Text(
                  'NOIR PULSE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
