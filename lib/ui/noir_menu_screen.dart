import 'package:material_ui/material_ui.dart';
import 'package:noir_pulse/api/score_provider.dart';
import 'package:noir_pulse/models/chapter_progress.dart';
import 'package:noir_pulse/models/track_info.dart';
import 'package:noir_pulse/ui/noir_game_screen.dart';
import 'package:noir_pulse/ui/score_overlays.dart';
import 'package:noir_pulse/ui/spotify_icon.dart';
import 'package:noir_pulse/utils/game_utils.dart';

class NoirMenuScreen extends StatefulWidget {
  const NoirMenuScreen({super.key});

  @override
  State<NoirMenuScreen> createState() => _NoirMenuScreenState();
}

class _NoirMenuScreenState extends State<NoirMenuScreen> {
  final List<TrackInfo> _tracks = TrackInfo.bundledTracks;
  final ScoreProvider _scoreProvider = ScoreProvider();
  int _selectedTrackIndex = 0;
  int _highestUnlocked = ChapterProgress.cachedHighestUnlocked;
  SavedGameSession? _savedSession = ChapterProgress.cachedSession;
  int _bestScore = 0;

  @override
  void initState() {
    super.initState();
    _initScoreAndProgress();
  }

  Future<void> _initScoreAndProgress() async {
    try {
      await GameUtils.initializeDeviceUuid();
      _scoreProvider.sendScoreToApi();
    } catch (_) {
      // Headless widget tests without SharedPreferences plugin
    }
    await _refreshProgress();
  }

  Future<void> _refreshProgress() async {
    final unlocked = await ChapterProgress.loadHighestUnlocked();
    final saved = await ChapterProgress.loadSavedSession();
    int best = _bestScore;
    try {
      best = await GameUtils.getBestScore();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _highestUnlocked = unlocked.clamp(0, _tracks.length - 1);
      _savedSession = saved;
      _bestScore = best;
      if (saved != null && saved.chapterIndex <= _highestUnlocked) {
        _selectedTrackIndex = saved.chapterIndex;
      } else if (_selectedTrackIndex > _highestUnlocked) {
        _selectedTrackIndex = _highestUnlocked;
      }
    });
  }

  void _openProfileDialog({bool openScoresAfter = false}) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (_) => ProfileDialog(
        scoreProvider: _scoreProvider,
        onSaved: () {
          if (openScoresAfter && mounted) {
            _showScoreListDialog();
          }
        },
      ),
    );
  }

  void _showScoreListDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (_) => ScoreListDialog(scoreProvider: _scoreProvider),
    );
  }

  Future<void> _openHighScores() async {
    if (await GameUtils.hasProfile()) {
      await _scoreProvider.sendScoreToApi();
      if (mounted) {
        _showScoreListDialog();
      }
    } else if (mounted) {
      _openProfileDialog(openScoresAfter: true);
    }
  }

  String _formatMs(int ms) {
    final totalSec = (ms ~/ 1000).clamp(0, 3599);
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  Future<void> _resumeSavedGame() async {
    final session = _savedSession;
    if (session == null) return;
    final chapterIdx = session.chapterIndex.clamp(0, _tracks.length - 1);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NoirGameScreen(
          initialChapterIndex: chapterIdx,
          resumeSession: session,
        ),
      ),
    );
    await _refreshProgress();
  }

  Future<void> _startGame() async {
    if (_selectedTrackIndex > _highestUnlocked) return;
    await ChapterProgress.clearSession();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NoirGameScreen(
          initialChapterIndex: _selectedTrackIndex,
          resumeSession: null,
        ),
      ),
    );
    await _refreshProgress();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              // Title Header
              const Text(
                'FLUTTER • FLAME • SOLOUD FFT • FILM NOIR',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 2.6,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(
                    child: Text(
                      'NOIR PULSE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6.5,
                        height: 1.0,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _openProfileDialog(),
                    tooltip: 'Profil',
                    icon: const Icon(
                      Icons.person_outline_rounded,
                      color: Colors.white70,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    onPressed: _openHighScores,
                    tooltip: 'Skor Sıralaması',
                    icon: const Icon(
                      Icons.leaderboard_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ),
              if (_bestScore > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'EN İYİ SKOR • $_bestScore',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.0,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Text(
                'Gerçek zamanlı FFT ses analizi ve şarkı sözü senkronlu Film Noir ritim oyunu. Her şarkı bir bölüm; kolaydan zora ilerle.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),

              // Chapter List Header
              Row(
                children: [
                  const Text(
                    'BÖLÜMLER • KOLAYDAN ZORA',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      letterSpacing: 2.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_highestUnlocked + 1}/${_tracks.length} AÇIK',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: _tracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final track = _tracks[index];
                    final unlocked = index <= _highestUnlocked;
                    final selected = unlocked && index == _selectedTrackIndex;

                    return InkWell(
                      onTap: () {
                        if (!unlocked) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Önce Bölüm $index (${_tracks[index - 1].title}) tamamlanmalı.',
                                ),
                                duration: const Duration(milliseconds: 1600),
                              ),
                            );
                          return;
                        }
                        setState(() => _selectedTrackIndex = index);
                      },
                      borderRadius: BorderRadius.circular(4),
                      child: Opacity(
                        opacity: unlocked ? 1.0 : 0.45,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0x1FFFFFFF)
                                : const Color(0xFF0D0D11),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: selected
                                  ? Colors.white
                                  : unlocked
                                      ? Colors.white24
                                      : Colors.white12,
                              width: selected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                !unlocked
                                    ? Icons.lock_outline_rounded
                                    : selected
                                        ? Icons.graphic_eq_rounded
                                        : Icons.music_note_rounded,
                                color: selected ? Colors.white : Colors.white54,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.8,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      (_savedSession != null &&
                                              _savedSession!.chapterIndex ==
                                                  index)
                                          ? '${track.artist} • DEVAM ${_formatMs(_savedSession!.positionMs)}'
                                          : track.artist,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 10,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: unlocked
                                        ? Colors.white38
                                        : Colors.white24,
                                  ),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  track.difficultyLabel,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              if (!unlocked) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.lock_rounded,
                                  size: 16,
                                  color: Colors.white60,
                                ),
                              ],
                              const SizedBox(width: 8),
                              Tooltip(
                                message: "Spotify'da Dinle",
                                child: InkWell(
                                  onTap: () =>
                                      launchSpotifyUrl(track.spotifyUrl),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: SpotifyIcon(
                                      size: 20,
                                      color: selected
                                          ? Colors.white
                                          : Colors.white70,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Resume unfinished game CTA (shown whenever a saved session exists)
              if (_savedSession != null &&
                  _savedSession!.chapterIndex >= 0 &&
                  _savedSession!.chapterIndex < _tracks.length) ...[
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _resumeSavedGame,
                    icon: const Icon(Icons.play_arrow_rounded, size: 22),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    label: Text(
                      'DEVAM ET • BÖLÜM ${_savedSession!.chapterIndex + 1} (${_formatMs(_savedSession!.positionMs)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Start selected chapter CTA
              SizedBox(
                height: 52,
                child: _savedSession != null
                    ? OutlinedButton(
                        onPressed: _startGame,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(
                            color: Colors.white70,
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Text(
                          'BÖLÜM ${_selectedTrackIndex + 1} BAŞLAT',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.6,
                          ),
                        ),
                      )
                    : ElevatedButton(
                        onPressed: _startGame,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Text(
                          'BÖLÜM ${_selectedTrackIndex + 1} BAŞLAT',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 3.0,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
