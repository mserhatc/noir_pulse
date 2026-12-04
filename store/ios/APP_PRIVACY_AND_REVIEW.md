# App Store Connect — Yayın, Gizlilik ve İnceleme Rehberi (Noir Pulse)

## Uygulama Bilgileri
- **Uygulama Adı:** Noir Pulse
- **Bundle ID:** `com.noirpulse.noirPulse`
- **SKU:** `noir-pulse-ios-001`
- **Sürüm / Build:** `1.0.0` (`1`)
- **Birincil Dil:** Türkçe (`tr`) + İngilizce (`en-US`)
- **Kategori:** Oyunlar → Müzik (Birincil) / Arcade (İkincil)
- **Yaş Derecelendirmesi:** `4+`
- **Fiyat:** Ücretsiz (Reklam yok, Uygulama İçi Satın Alma yok)

## App Privacy (Gizlilik Etiketleri)
- **Uygulama veri topluyor mu?** → **Evet**
- **Kullanıcıyı takip ediyor mu (Tracking)?** → **Hayır**
- **Kullanıcıya Bağlı Olmayan Veriler (Data Not Linked to You):**
  1. **Ad (Name — isteğe bağlı takma ad):** Uygulama İşlevselliği (Global skor tablosu görünür adı)
  2. **Tanımlayıcılar (Device ID — anonim UUID v4):** Uygulama İşlevselliği (Skor kaydı eşleştirme)
  3. **Oyun İçeriği / Skor:** Uygulama İşlevselliği (En yüksek skor ve ülke kodu)

## App Review Notları (İngilizce — Doğrudan Yapıştırılabilir)
> Noir Pulse is a Film Noir rhythm and lyric-shooting game with 12 progressive chapters synced to music. No account sign-in is required to play. Entering a nickname is completely optional and only used to submit high scores to the leaderboard. All 12 bundled audio tracks are original/licensed tracks belonging to the artist linked via the in-app Spotify button.

## ⚠️ Yayın Öncesi Kritik iOS Kontrolleri
1. **Apple Developer Portal:** `com.noirpulse.noirPulse` Bundle ID'sinin Apple Developer hesabında kayıtlı olması ve Xcode'da `DEVELOPMENT_TEAM` atanması gerekir.
2. **ATS (HTTP vs HTTPS) Uyarısı:** [lib/api/api.dart](../../lib/api/api.dart) şu anda `http://zmagames.com/nine/api/` (şifresiz HTTP) kullanıyor. iOS'ta **App Transport Security (ATS)** varsayılan olarak HTTP isteklerini engeller (skor tablosu çalışmaz). Sunucu HTTPS destekliyorsa `https://zmagames.com/nine/api/` olarak güncellenmeli; desteklemiyorsa `Info.plist`'e `NSExceptionDomains` eklenmelidir.
3. **Export Compliance:** `ios/Runner/Info.plist` içine `<key>ITSAppUsesNonExemptEncryption</key><false/>` eklenmesi her TestFlight/App Store yüklemesinde şifreleme sorusunu otomatik geçer.
4. **File Sharing Kontrolü:** `ios/Runner/Info.plist` içinde `UIFileSharingEnabled = true` ve `LSSupportsOpeningDocumentsInPlace = true` açık durumda; oyun kullanıcıya Dosyalar uygulaması üzerinden dosya erişimi sunmuyorsa Apple incelemesinde sorulabilir (gerekmiyorsa kaldırılması önerilir).
5. **iPad Ekran Görüntüleri:** `Info.plist` şu anda iPad destekliyor (`UISupportedInterfaceOrientations~ipad`). App Store Connect iPad destekli uygulamalarda 13" iPad ekran görüntüsü ister (hazır klasör: `graphics/screenshots/ipad_13_inch/`).
