# App Store Connect — Guideline 2.1 Review Response (Noir Pulse)

Aşağıdaki İngilizce metin App Store Connect → **1.0 Prepare for Submission → App Review Information → Notes** alanına doğrudan yapıştırılmak üzere hazırlanmıştır. Fiziksel iPhone ekran kaydı yüklendikten ve 6. maddedeki müzik hakları bilgisi doğrulandıktan sonra gönderilebilir.

---

```text
Thank you for reviewing Noir Pulse. Below is all requested information for Guideline 2.1:

1. Physical Device Screen Recording:
Attached in App Review Information / Resolution Center (and also accessible at: [DEMO_VIDEO_URL]). The recording was captured on a physical iPhone running the latest iOS, starting from launching the app on the Home Screen and demonstrating the Splash screen, Chapter Selection menu, active Chapter gameplay (aiming, wall-bounce trajectory, shooting descending lyric words, FFT audio visualization, scoring, pause/resume), optional Leaderboard nickname setup and High Scores list, and opening a track link externally.
- Account Registration / Login / Account Deletion: Not applicable. Noir Pulse does not support or require user accounts, passwords, or sign-in.
- User-Generated Content (UGC): Not applicable. There is no chat, posting, comments, or user-generated media; players may optionally enter a simple display nickname solely to submit their high score to the leaderboard.
- Paid Content / IAP: Not applicable. The app is 100% free with no In-App Purchases, subscriptions, or advertisements.

2. App Purpose & Target Audience:
Noir Pulse is a minimalist Film Noir rhythm and lyric-shooting arcade game designed for casual mobile gamers and music/rhythm game enthusiasts (ages 4+, target audience 13+). It combines real-time FFT audio analysis with time-synchronized song lyrics: players aim from a bottom-center launcher, bounce shots off the arena walls, and shatter descending lyric blocks in sync with the music across 12 progressively harder chapters (68 BPM to 134 BPM).

3. Setup & Accessing Main Features:
No setup, login credentials, or external sample files are required.
- Launch the app to reach the main Chapter Selection menu (Chapter 1 "BEKLEDİM" is unlocked immediately).
- Tap "BÖLÜM 1 BAŞLAT" to start playing.
- Drag anywhere in the arena to aim the dashed wall-reflection trajectory and release to fire orbs at the descending lyric words before they reach the bottom.
- Tap the Pause button (top-right) to pause or exit; unfinished sessions auto-save and can be resumed from the menu.
- Completing a chapter unlocks the next chapter (Chapters 1 to 12).
- Tap the Profile icon (top-right in menu) to optionally enter a player nickname, and tap the Leaderboard icon next to it to view global high scores.
- Tap the Spotify icon on any chapter card to open the corresponding song externally.

4. External Services, Tools, and Platforms:
- Leaderboard Backend API (first-party, operated by the developer at http://zmagames.com/nine/api/): Used solely to submit and fetch global high scores (`sendScore`, `highScores`) using the player's optional display nickname, a locally generated anonymous UUID v4, score, and device locale code.
- External Music Links (Spotify web/app links via iOS system URL launcher): Opens the artist's published tracks externally in Safari/Spotify. No Spotify SDK, OAuth, or user data exchange is used.
- No third-party authentication, no payment processors, no ad networks, no analytics/tracking SDKs, and no AI/synthetic content services are used. All audio playback and FFT analysis run locally on-device via Flutter/Flame and SoLoud.

5. Regional Differences:
There are no regional differences. Noir Pulse provides identical features, chapters, audio tracks, and leaderboard functionality across all countries and regions.

6. Protected Material / Music Rights Authorization:
[CONFIRM_MUSIC_RIGHTS — e.g.: All 12 bundled audio tracks and synchronized lyrics are 100% original works owned and published by the developer / artist (Spotify Artist ID: 0CsIKCYHcjN5XOc6Q7iJhb). Proof of ownership / distributor documentation is attached in App Review Information.]
```
