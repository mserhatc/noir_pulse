import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noir_pulse/api/score_provider.dart';
import 'package:noir_pulse/audio/noir_audio_engine.dart';
import 'package:noir_pulse/game/noir_game.dart';
import 'package:noir_pulse/lyrics/lrc_parser.dart';
import 'package:noir_pulse/models/chapter_progress.dart';
import 'package:noir_pulse/models/track_info.dart';
import 'package:noir_pulse/ui/noir_hud.dart';
import 'package:noir_pulse/ui/score_overlays.dart';
import 'package:noir_pulse/ui/spotify_icon.dart';
import 'package:noir_pulse/utils/game_utils.dart';

class NoirGameScreen extends StatefulWidget {
  const NoirGameScreen({
    super.key,
    required this.initialChapterIndex,
    this.resumeSession,
  });

  final int initialChapterIndex;
  final SavedGameSession? resumeSession;

  @override
  State<NoirGameScreen> createState() => _NoirGameScreenState();
}

class _NoirGameScreenState extends State<NoirGameScreen>
    with WidgetsBindingObserver {
  final NoirAudioEngine _audioEngine = NoirAudioEngine();
  final ScoreProvider _scoreProvider = ScoreProvider();
  NoirPulseGame? _game;
  late int _currentChapterIndex;
  bool _loading = true;
  bool _allChaptersCompleted = false;
  bool _transitioningChapter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentChapterIndex = widget.initialChapterIndex;
    _loadChapter(
      _currentChapterIndex,
      carryScore: widget.resumeSession?.score ?? 0,
      resumeSession: widget.resumeSession,
    );
  }

  Future<void> _saveCurrentSession() async {
    final game = _game;
    if (game == null) return;
    final currentScore = game.hudNotifier.value.score;
    if (currentScore > 0) {
      _persistAndSyncScore(currentScore);
    }
    final snapshot = game.exportSession(_currentChapterIndex);
    if (snapshot != null) {
      await ChapterProgress.saveSession(snapshot);
    }
  }

  Future<void> _exitToMenu() async {
    await _saveCurrentSession();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _persistAndSyncScore(int score) async {
    if (score <= 0) return;
    try {
      await GameUtils.saveBestScore(score);
      await _scoreProvider.sendScoreToApi();
    } catch (_) {}
  }

  Future<void> _openHighScores(int currentScore) async {
    if (currentScore > 0) {
      await GameUtils.saveBestScore(currentScore);
    }
    if (await GameUtils.hasProfile()) {
      await _scoreProvider.sendScoreToApi();
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierColor: Colors.black.withValues(alpha: 0.88),
          builder: (_) => ScoreListDialog(scoreProvider: _scoreProvider),
        );
      }
    } else if (mounted) {
      showDialog<void>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.88),
        builder: (_) => ProfileDialog(
          scoreProvider: _scoreProvider,
          onSaved: () {
            if (mounted) {
              showDialog<void>(
                context: context,
                barrierColor: Colors.black.withValues(alpha: 0.88),
                builder: (_) => ScoreListDialog(scoreProvider: _scoreProvider),
              );
            }
          },
        ),
      );
    }
  }

  Future<void> _loadChapter(
    int chapterIndex, {
    required int carryScore,
    SavedGameSession? resumeSession,
  }) async {
    setState(() {
      _loading = true;
      _allChaptersCompleted = false;
      _transitioningChapter = false;
      _currentChapterIndex = chapterIndex;
    });

    final track = TrackInfo.bundledTracks[chapterIndex];
    LrcDocument lrc = LrcDocument.empty;
    final lrcPath = track.lrcPath;
    if (lrcPath != null) {
      try {
        final raw = track.lrcIsAsset
            ? await rootBundle.loadString(lrcPath)
            : await File(lrcPath).readAsString();
        lrc = LrcParser.parse(raw);
      } catch (e) {
        debugPrint('LRC load failed: $e');
      }
    }

    final game = NoirPulseGame(
      audioEngine: _audioEngine,
      track: track,
      lrcDocument: lrc,
      initialScore: carryScore,
      resumeSession: resumeSession,
      onTrackCompleted: (score) => _handleChapterCompleted(chapterIndex, score),
      onGameOver: () {
        ChapterProgress.clearSession();
        final finalScore = _game?.hudNotifier.value.score ?? 0;
        _persistAndSyncScore(finalScore);
      },
    );

    if (!mounted) return;
    setState(() {
      _game = game;
      _loading = false;
    });
  }

  Future<void> _handleChapterCompleted(int finishedIndex, int score) async {
    if (_transitioningChapter) return;
    _transitioningChapter = true;
    await ChapterProgress.clearSession();
    _persistAndSyncScore(score);

    final nextIndex = finishedIndex + 1;
    final hasNext = nextIndex < TrackInfo.bundledTracks.length;
    if (hasNext) {
      await ChapterProgress.unlockUpTo(nextIndex);
    } else {
      if (!mounted) return;
      setState(() {
        _allChaptersCompleted = true;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final game = _game;
    if (game == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _saveCurrentSession();
      if (!game.hudNotifier.value.isPaused &&
          !game.hudNotifier.value.isGameOver &&
          !game.hudNotifier.value.stageCleared) {
        game.togglePause();
      }
    }
  }

  @override
  void dispose() {
    _saveCurrentSession();
    WidgetsBinding.instance.removeObserver(this);
    _audioEngine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    if (_loading || game == null) {
      final track = TrackInfo.bundledTracks[_currentChapterIndex];
      return Scaffold(
        backgroundColor: const Color(0xFF050507),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BÖLÜM ${track.chapterNumber}',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                track.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3.2,
                ),
              ),
              const SizedBox(height: 20),
              const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 1.5,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: ValueListenableBuilder<GameHudState>(
        valueListenable: game.hudNotifier,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => game.handlePointerDown(e.pointer, e.localPosition),
          onPointerMove: (e) => game.handlePointerMove(e.pointer, e.localPosition),
          onPointerUp: (e) => game.handlePointerUp(e.pointer, e.localPosition),
          onPointerCancel: (e) => game.handlePointerCancel(e.pointer),
          child: GameWidget(
            key: ValueKey<int>(_currentChapterIndex),
            game: game,
          ),
        ),
        builder: (context, hudState, gameChild) {
          final hasNextChapter =
              _currentChapterIndex + 1 < TrackInfo.bundledTracks.length;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Flame Canvas
              gameChild!,

              // Minimalist Noir HUD & live 32-band FFT Spectrum
              NoirHud(
                state: hudState,
                onTogglePause: game.togglePause,
                onBackToMenu: _exitToMenu,
              ),

              // Pause / Chapter Clear / Game Over Modal Overlay
              if (hudState.isPaused ||
                  hudState.isGameOver ||
                  hudState.stageCleared)
                _NoirStateOverlay(
                  hudState: hudState,
                  hasNextChapter: hasNextChapter,
                  allCompleted: _allChaptersCompleted,
                  onResume: game.togglePause,
                  onRestart: () {
                    ChapterProgress.clearSession();
                    game.restartGame();
                  },
                  onNextStage: () {
                    if (hasNextChapter) {
                      _loadChapter(
                        _currentChapterIndex + 1,
                        carryScore: hudState.score,
                      );
                    }
                  },
                  onLeaderboard: () => _openHighScores(hudState.score),
                  onListenSpotify: () => launchSpotifyUrl(
                    TrackInfo.bundledTracks[_currentChapterIndex].spotifyUrl,
                  ),
                  onMenu: _exitToMenu,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _NoirStateOverlay extends StatelessWidget {
  const _NoirStateOverlay({
    required this.hudState,
    required this.hasNextChapter,
    required this.allCompleted,
    required this.onResume,
    required this.onRestart,
    required this.onNextStage,
    required this.onLeaderboard,
    required this.onListenSpotify,
    required this.onMenu,
  });

  final GameHudState hudState;
  final bool hasNextChapter;
  final bool allCompleted;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onNextStage;
  final VoidCallback onLeaderboard;
  final VoidCallback onListenSpotify;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;
    if (hudState.stageCleared) {
      if (allCompleted || !hasNextChapter) {
        title = 'TÜM BÖLÜMLER BİTTİ';
        subtitle = 'TOPLAM SKOR ${hudState.score}';
      } else {
        title = 'BÖLÜM ${hudState.stage} TAMAMLANDI';
        subtitle = 'TOPLAM SKOR ${hudState.score}';
      }
    } else if (hudState.isGameOver) {
      title = 'PERDE KAPANDI';
      subtitle = 'TOPLAM SKOR ${hudState.score}';
    } else {
      title = 'DURAKLATILDI';
      subtitle = hudState.trackTitle;
    }

    return Container(
      color: const Color(0xCC050507),
      alignment: Alignment.center,
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E12),
          border: Border.all(color: Colors.white70, width: 1.2),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 3.0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 22),
            if (hudState.stageCleared && hasNextChapter)
              _OverlayButton(
                label: 'SONRAKİ BÖLÜM',
                primary: true,
                onTap: onNextStage,
              )
            else if (hudState.isPaused && !hudState.isGameOver)
              _OverlayButton(
                label: 'DEVAM ET',
                primary: true,
                onTap: onResume,
              ),
            if (!hudState.stageCleared || !hasNextChapter) ...[
              const SizedBox(height: 10),
              _OverlayButton(
                label: 'YENİDEN BAŞLAT',
                primary: hudState.isGameOver,
                onTap: onRestart,
              ),
            ],
            if (hudState.isGameOver || hudState.stageCleared) ...[
              const SizedBox(height: 10),
              _OverlayButton(
                label: "SPOTIFY'DA DİNLE",
                primary: false,
                leading: const SpotifyIcon(size: 16, color: Colors.white),
                onTap: onListenSpotify,
              ),
              const SizedBox(height: 10),
              _OverlayButton(
                label: 'SKOR SIRALAMASI',
                primary: false,
                onTap: onLeaderboard,
              ),
            ],
            const SizedBox(height: 10),
            _OverlayButton(
              label: 'ANA MENÜ',
              primary: false,
              onTap: onMenu,
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({
    required this.label,
    required this.primary,
    required this.onTap,
    this.leading,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: primary ? Colors.white : Colors.transparent,
          foregroundColor: primary ? Colors.black : Colors.white,
          side: const BorderSide(color: Colors.white70),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 2.2,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
