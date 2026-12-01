import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class SavedWordSnapshot {
  const SavedWordSnapshot({
    required this.text,
    required this.normX,
    required this.normY,
    required this.speed,
    required this.weakSideIndices,
  });

  final String text;
  final double normX;
  final double normY;
  final double speed;
  final List<int> weakSideIndices;

  Map<String, dynamic> toJson() => {
        't': text,
        'x': normX,
        'y': normY,
        's': speed,
        'w': weakSideIndices,
      };

  static SavedWordSnapshot? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final text = raw['t'];
    final x = raw['x'];
    final y = raw['y'];
    final s = raw['s'];
    final w = raw['w'];
    if (text is! String || x is! num || y is! num || s is! num || w is! List) {
      return null;
    }
    return SavedWordSnapshot(
      text: text,
      normX: x.toDouble(),
      normY: y.toDouble(),
      speed: s.toDouble(),
      weakSideIndices: w.whereType<num>().map((e) => e.toInt()).toList(),
    );
  }
}

class SavedGameSession {
  const SavedGameSession({
    required this.chapterIndex,
    required this.positionMs,
    required this.score,
    required this.combo,
    required this.totalBalls,
    required this.missedWords,
    required this.words,
  });

  final int chapterIndex;
  final int positionMs;
  final int score;
  final int combo;
  final int totalBalls;
  final int missedWords;
  final List<SavedWordSnapshot> words;

  Map<String, dynamic> toJson() => {
        'chapterIndex': chapterIndex,
        'positionMs': positionMs,
        'score': score,
        'combo': combo,
        'totalBalls': totalBalls,
        'missedWords': missedWords,
        'words': words.map((w) => w.toJson()).toList(),
      };

  static SavedGameSession? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final chapterIndex = raw['chapterIndex'];
    final positionMs = raw['positionMs'];
    final score = raw['score'];
    final combo = raw['combo'];
    final totalBalls = raw['totalBalls'];
    final missedWords = raw['missedWords'];
    final wordsRaw = raw['words'];
    if (chapterIndex is! num ||
        positionMs is! num ||
        score is! num ||
        combo is! num ||
        totalBalls is! num ||
        missedWords is! num) {
      return null;
    }
    final words = <SavedWordSnapshot>[];
    if (wordsRaw is List) {
      for (final item in wordsRaw) {
        final parsed = SavedWordSnapshot.fromJson(item);
        if (parsed != null) words.add(parsed);
      }
    }
    return SavedGameSession(
      chapterIndex: chapterIndex.toInt(),
      positionMs: positionMs.toInt(),
      score: score.toInt(),
      combo: combo.toInt(),
      totalBalls: totalBalls.toInt(),
      missedWords: missedWords.toInt(),
      words: words,
    );
  }
}

/// Persists the highest unlocked chapter index (0-based; Chapter 1 = index 0)
/// and the active mid-song game session so players resume right where they left off.
class ChapterProgress {
  static const String _fileName = 'noir_pulse_progress.txt';
  static const String _sessionFileName = 'noir_pulse_session.json';
  static int _cachedHighestUnlocked = 0;
  static SavedGameSession? _cachedSession;

  static int get cachedHighestUnlocked => _cachedHighestUnlocked;
  static SavedGameSession? get cachedSession => _cachedSession;

  static Future<int> loadHighestUnlocked() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (await file.exists()) {
        final raw = (await file.readAsString()).trim();
        final parsed = int.tryParse(raw);
        if (parsed != null && parsed >= 0) {
          _cachedHighestUnlocked = parsed;
          return _cachedHighestUnlocked;
        }
      }
    } catch (_) {
      // Fallback to in-memory value (e.g. headless widget tests)
    }
    return _cachedHighestUnlocked;
  }

  static Future<int> unlockUpTo(int chapterIndex) async {
    if (chapterIndex <= _cachedHighestUnlocked) {
      return _cachedHighestUnlocked;
    }
    _cachedHighestUnlocked = chapterIndex;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      await file.writeAsString('$_cachedHighestUnlocked', flush: true);
    } catch (_) {
      // Ignore disk errors in test environments
    }
    return _cachedHighestUnlocked;
  }

  static Future<SavedGameSession?> loadSavedSession() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_sessionFileName');
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        _cachedSession = SavedGameSession.fromJson(decoded);
        return _cachedSession;
      }
    } catch (_) {
      // Fallback to in-memory cache
    }
    return _cachedSession;
  }

  static Future<void> saveSession(SavedGameSession session) async {
    _cachedSession = session;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_sessionFileName');
      await file.writeAsString(jsonEncode(session.toJson()), flush: true);
    } catch (_) {}
  }

  static Future<void> clearSession() async {
    _cachedSession = null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_sessionFileName');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
