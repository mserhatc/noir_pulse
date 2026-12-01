import 'package:material_ui/material_ui.dart';

import '../api/score_provider.dart';
import '../utils/game_utils.dart';

/// Profil oluşturma / düzenleme ekranı (yalnızca oyuncu adı; ülke seçimi yok).
class ProfileDialog extends StatefulWidget {
  final ScoreProvider scoreProvider;
  final VoidCallback onSaved;

  const ProfileDialog({
    super.key,
    required this.scoreProvider,
    required this.onSaved,
  });

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  final TextEditingController _nameController = TextEditingController();
  bool _hasExistingProfile = false;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _loadExistingProfile();
  }

  Future<void> _loadExistingProfile() async {
    final name = await GameUtils.getUserName();
    if (name != null && name.isNotEmpty && mounted) {
      _nameController.text = name;
      setState(() => _hasExistingProfile = true);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Lütfen adınızı girin');
      return;
    }
    setState(() => _saving = true);
    await GameUtils.saveProfile(trimmed);
    await widget.scoreProvider.sendScoreToApi(force: true);
    if (mounted) {
      Navigator.of(context).pop();
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: 320,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white70, width: 1.2),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _hasExistingProfile
                    ? Icons.manage_accounts_rounded
                    : Icons.person_outline_rounded,
                size: 38,
                color: Colors.white,
              ),
              const SizedBox(height: 10),
              Text(
                _hasExistingProfile ? 'PROFİLİ DÜZENLE' : 'PROFİL OLUŞTUR',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.6,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Skorunun sıralamada görünmesi için adını gir.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (!_saving) _save();
                },
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  letterSpacing: 1.0,
                ),
                decoration: InputDecoration(
                  hintText: 'Adınız',
                  hintStyle: const TextStyle(
                    color: Colors.white38,
                    fontSize: 15,
                  ),
                  errorText: _errorText,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.white, width: 1.4),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.redAccent),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: const BorderSide(color: Colors.redAccent),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : Text(
                          _hasExistingProfile ? 'GÜNCELLE' : 'KAYDET',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.4,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                child: const Text(
                  'İPTAL',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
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

/// Sıralama (Yüksek Skorlar) ekranı.
class ScoreListDialog extends StatefulWidget {
  final ScoreProvider scoreProvider;

  const ScoreListDialog({super.key, required this.scoreProvider});

  @override
  State<ScoreListDialog> createState() => _ScoreListDialogState();
}

class _ScoreListDialogState extends State<ScoreListDialog> {
  late Future<List<dynamic>> _scoresFuture;

  @override
  void initState() {
    super.initState();
    _scoresFuture = widget.scoreProvider.getHighScoresFromApi();
  }

  void _refresh() {
    setState(() {
      _scoresFuture = widget.scoreProvider.getHighScoresFromApi();
    });
  }

  void _editProfile() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (_) =>
          ProfileDialog(scoreProvider: widget.scoreProvider, onSaved: _refresh),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: Container(
        width: 350,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white70, width: 1.2),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.leaderboard_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'SKOR SIRALAMASI',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.2,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _refresh,
                  tooltip: 'Yenile',
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white60,
                    size: 20,
                  ),
                ),
                IconButton(
                  onPressed: _editProfile,
                  tooltip: 'Profili Düzenle',
                  icon: const Icon(
                    Icons.edit_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 18),
            Flexible(
              child: FutureBuilder<List<dynamic>>(
                future: _scoresFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 1.8,
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          'Henüz skor bulunamadı',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 13,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    );
                  }
                  final items = snapshot.data!;
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final name = (item['name'] ?? 'Anonim').toString();
                      final score = int.tryParse(item['score'].toString()) ?? 0;
                      return _ScoreItem(
                        rank: index + 1,
                        name: name,
                        score: score,
                        isMe: item['isMe'] == true,
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  side: const BorderSide(color: Colors.white),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                child: const Text(
                  'KAPAT',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.4,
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

class _ScoreItem extends StatelessWidget {
  final int rank;
  final String name;
  final int score;
  final bool isMe;

  const _ScoreItem({
    required this.rank,
    required this.name,
    required this.score,
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isMe ? Colors.white : Colors.white12,
          width: isMe ? 1.2 : 1.0,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$rank.',
              style: TextStyle(
                color: isMe ? Colors.white : Colors.white54,
                fontWeight: FontWeight.w900,
                fontSize: 13,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Expanded(
            child: Text(
              name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                letterSpacing: 1.2,
                fontWeight: isMe ? FontWeight.w900 : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$score',
            style: TextStyle(
              color: isMe ? Colors.white : Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
