# Noir Pulse — Store Release Package

Bu klasör, **Noir Pulse** uygulamasının Google Play Store ve Apple App Store yayın süreçleri için gerekli tüm metin, yapılandırma, gizlilik politikası ve görsel varlıklarını içerir.

## Klasör Yapısı

```text
store/
├── PRIVACY_POLICY.md                  # Gizlilik politikası (TR + EN, Markdown)
├── privacy_policy.html                # Web sitesine yüklenmeye hazır HTML gizlilik politikası
├── android/
│   ├── play_store_config.json         # Google Play Console yapılandırma özeti
│   ├── DATA_SAFETY.md                 # Veri Güvenliği, IARC ve yayın öncesi kontrol listesi
│   ├── metadata/
│   │   ├── tr-TR/                     # title.txt, short_description.txt, full_description.txt, changelogs/1.txt
│   │   └── en-US/                     # title.txt, short_description.txt, full_description.txt, changelogs/1.txt
│   └── graphics/
│       ├── icon_512x512.png           # 512×512 Hi-Res Uygulama İkonu
│       ├── feature_graphic_1024x500.png # 1024×500 Öne Çıkan Grafik
│       └── phone_screenshots/         # 1080×1920 telefon ekran görüntüleri (01–04)
└── ios/
    ├── app_store_connect.json         # App Store Connect yapılandırma özeti
    ├── APP_PRIVACY_AND_REVIEW.md      # App Privacy, Review notları ve kritik iOS kontrolleri
    ├── metadata/
    │   ├── copyright.txt              # Telif hakkı metni
    │   ├── tr/                        # name, subtitle, promotional_text, keywords, description, release_notes, support_url, privacy_url
    │   └── en-US/                     # name, subtitle, promotional_text, keywords, description, release_notes, support_url, privacy_url
    └── graphics/
        ├── app_icon_1024x1024.png     # 1024×1024 RGB (alfa kanalsız) App Store İkonu
        └── screenshots/
            ├── iphone_6_7_inch/       # 1290×2796 iPhone 6.7" ekran görüntüleri (01–04)
            └── ipad_13_inch/          # 2048×2732 iPad 13" ekran görüntüleri (01–04)
```

## Yayın Öncesi Önemli Notlar
- **Android İmzalı Build:** `android/key.properties` ve release keystore oluşturulup `flutter build appbundle --release` çalıştırılmalıdır.
- **iOS İmzalı Build:** Apple Developer Portal'da `com.noirpulse.noirPulse` Bundle ID'si kayıtlı olmalı, Xcode'da `DEVELOPMENT_TEAM` tanımlanmalı ve `flutter build ipa --release` ile yüklenmelidir.
- **Gizlilik Politikası URL:** `store/privacy_policy.html` dosyası herkese açık bir HTTPS adresine (ör. `https://zmagames.com/noir-pulse/privacy-policy.html`) yüklenmelidir.
- **HTTP → HTTPS (ATS):** `lib/api/api.dart` içindeki `http://zmagames.com/nine/api/` adresi iOS ATS uyumluluğu ve Google Play Veri Güvenliği için mümkünse `https://` olmalıdır.
