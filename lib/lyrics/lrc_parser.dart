class LrcLine {
  const LrcLine({
    required this.timestampMs,
    required this.text,
  });

  final int timestampMs;
  final String text;
}

class LrcWordCue {
  const LrcWordCue({
    required this.timestampMs,
    required this.word,
    required this.lineIndex,
  });

  final int timestampMs;
  final String word;
  final int lineIndex;
}

String toTurkishUpper(String input) {
  return input
      .replaceAll('i', 'İ')
      .replaceAll('ı', 'I')
      .toUpperCase();
}

class LrcDocument {
  const LrcDocument({
    required this.lines,
    this.title,
    this.artist,
    this.album,
  });

  static const LrcDocument empty = LrcDocument(lines: []);

  final List<LrcLine> lines;
  final String? title;
  final String? artist;
  final String? album;

  /// Returns the currently active lyric line index for [positionMs], or -1 if none.
  int activeIndexAt(int positionMs) {
    if (lines.isEmpty || positionMs < lines.first.timestampMs) {
      return -1;
    }
    int low = 0;
    int high = lines.length - 1;
    int result = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lines[mid].timestampMs <= positionMs) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  /// Returns the active [LrcLine] at [positionMs], or null before the first cue.
  LrcLine? activeLineAt(int positionMs) {
    final idx = activeIndexAt(positionMs);
    return idx >= 0 ? lines[idx] : null;
  }

  /// Returns normalized life progress (0..1) of the active line for smoke/fade animation.
  double lineProgressAt(int positionMs, {int defaultDurationMs = 3500}) {
    final idx = activeIndexAt(positionMs);
    if (idx < 0) return 0.0;
    final start = lines[idx].timestampMs;
    final end = idx + 1 < lines.length
        ? lines[idx + 1].timestampMs
        : start + defaultDurationMs;
    final span = (end - start).clamp(500, 15000);
    return ((positionMs - start) / span).clamp(0.0, 1.0);
  }

  /// Splits each timed lyric line into individual word cues distributed
  /// proportionally by word length and punctuation pauses so words spawn
  /// in sync with the vocal delivery.
  List<LrcWordCue> buildWordCues({int defaultLineDurationMs = 3400}) {
    final cues = <LrcWordCue>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final words = line.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      if (words.isEmpty) continue;

      final startMs = line.timestampMs;
      final endMs = i + 1 < lines.length
          ? lines[i + 1].timestampMs
          : startMs + defaultLineDurationMs;
      final spanMs = (endMs - startMs).clamp(500, 4200);

      // Weight each word by character length + natural breath pause after punctuation
      final weights = <double>[];
      double totalWeight = 0.0;
      for (final w in words) {
        double weight = w.length.clamp(2, 12).toDouble() + 2.0;
        if (RegExp(r'[,?!.;:]$').hasMatch(w)) {
          weight += 4.5;
        }
        weights.add(weight);
        totalWeight += weight;
      }

      double cumulative = 0.0;
      final stripPunctuation = RegExp(r'[^\p{L}\p{N}]', unicode: true);
      for (int w = 0; w < words.length; w++) {
        final offsetMs = totalWeight > 0
            ? ((spanMs * 0.90) * (cumulative / totalWeight)).round()
            : 0;
        final cleanWord = words[w].replaceAll(stripPunctuation, '');
        if (cleanWord.isNotEmpty) {
          cues.add(
            LrcWordCue(
              timestampMs: startMs + offsetMs,
              word: toTurkishUpper(cleanWord),
              lineIndex: i,
            ),
          );
        }
        cumulative += weights[w];
      }
    }
    cues.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return cues;
  }
}

/// Parses standard `.lrc` synchronized lyric files (`[mm:ss.xx]` / `[mm:ss.xxx]`).
class LrcParser {
  static final RegExp _timeTagRegex =
      RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _metaTagRegex = RegExp(r'^\[(ti|ar|al):(.*)\]$');

  static LrcDocument parse(String rawContent) {
    final lines = <LrcLine>[];
    String? title;
    String? artist;
    String? album;

    for (final rawLine in rawContent.split(RegExp(r'\r?\n'))) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      final metaMatch = _metaTagRegex.firstMatch(trimmed);
      if (metaMatch != null) {
        final key = metaMatch.group(1);
        final value = metaMatch.group(2)?.trim();
        if (key == 'ti') title = value;
        if (key == 'ar') artist = value;
        if (key == 'al') album = value;
        continue;
      }

      final matches = _timeTagRegex.allMatches(trimmed).toList();
      if (matches.isEmpty) continue;

      final text = trimmed.replaceAll(_timeTagRegex, '').trim();
      if (text.isEmpty) continue;

      for (final m in matches) {
        final minutes = int.parse(m.group(1)!);
        final seconds = int.parse(m.group(2)!);
        final fracStr = m.group(3) ?? '0';
        final millis = switch (fracStr.length) {
          1 => int.parse(fracStr) * 100,
          2 => int.parse(fracStr) * 10,
          _ => int.parse(fracStr.substring(0, 3)),
        };
        final totalMs = (minutes * 60 + seconds) * 1000 + millis;
        lines.add(LrcLine(timestampMs: totalMs, text: text));
      }
    }

    lines.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return LrcDocument(
      lines: lines,
      title: title,
      artist: artist,
      album: album,
    );
  }
}
