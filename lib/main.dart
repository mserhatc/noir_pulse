import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noir_pulse/ui/noir_menu_screen.dart';
import 'package:noir_pulse/ui/noir_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF050507),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const NoirPulseApp());
}

class NoirPulseApp extends StatelessWidget {
  const NoirPulseApp({super.key, this.showSplash = true});

  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Noir Pulse',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050507),
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          secondary: Color(0xFFBDBDC7),
          surface: Color(0xFF0D0D11),
        ),
        useMaterial3: true,
      ),
      home: showSplash ? const NoirSplashScreen() : const NoirMenuScreen(),
    );
  }
}
