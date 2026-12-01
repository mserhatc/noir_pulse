import 'dart:ui' as ui;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class GameUtils {
  static const String _uuidKey = 'deviceUuid';
  static const String _userNameKey = 'userName';
  static const String _bestScoreKey = 'bestScore';
  static const String _lastSentScoreKey = 'lastSentScore';

  /// Cihazın UUID değerini SharedPreferences'tan okur.
  static Future<String> getDeviceUuid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_uuidKey) ?? '';
  }

  /// Oyuncu adını kaydeder.
  static Future<void> saveProfile(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, name.trim());
  }

  /// En yüksek skoru kaydeder.
  static Future<void> saveBestScore(int score) async {
    if (score <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final currentBest = prefs.getInt(_bestScoreKey) ?? 0;
    if (score > currentBest) {
      await prefs.setInt(_bestScoreKey, score);
    }
  }

  /// En yüksek skoru döner.
  static Future<int> getBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_bestScoreKey) ?? 0;
  }

  /// Sunucuya gönderilen son skoru kaydeder.
  static Future<void> saveLastSentScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastSentScoreKey, score);
  }

  /// Sunucuya gönderilen son skoru döner.
  static Future<int> getLastSentScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_lastSentScoreKey) ?? 0;
  }

  /// Kayıtlı kullanıcı adını döner.
  static Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userNameKey);
  }

  /// API'ye gönderilecek varsayılan dil/ülke kodu (kullanıcıdan seçim istenmez).
  static String getDefaultLanguageCode() {
    final code = ui.PlatformDispatcher.instance.locale.countryCode;
    if (code != null && code.isNotEmpty) {
      return code.toUpperCase();
    }
    return 'TR';
  }

  /// Profil oluşturulup oluşturulmadığını kontrol eder.
  static Future<bool> hasProfile() async {
    final name = await getUserName();
    return name != null && name.isNotEmpty;
  }

  /// Uygulama ilk açıldığında UUID yoksa üretir ve kaydeder.
  static Future<String> initializeDeviceUuid() async {
    final prefs = await SharedPreferences.getInstance();
    String? uuid = prefs.getString(_uuidKey);

    if (uuid == null || uuid.isEmpty) {
      uuid = const Uuid().v4();
      await prefs.setString(_uuidKey, uuid);
    }

    return uuid;
  }
}
