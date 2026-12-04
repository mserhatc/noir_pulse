# Google Play Store — Yayın ve Veri Güvenliği Rehberi (Noir Pulse)

## Uygulama Bilgileri
- **Uygulama Adı:** Noir Pulse
- **Paket Adı (Application ID):** `com.noirpulse.noir_pulse`
- **Sürüm:** `1.0.0` (`versionCode: 1`)
- **Tür / Kategori:** Oyun → Müzik (`Music`)
- **Fiyat:** Ücretsiz (Reklam yok, Uygulama İçi Satın Alma yok)
- **Varsayılan Dil:** Türkçe (`tr-TR`) + İngilizce (`en-US`)

## Veri Güvenliği (Data Safety Form)
Kod tabanı analizine ([score_provider.dart](../../lib/api/score_provider.dart), [game_utils.dart](../../lib/utils/game_utils.dart)) göre doldurulması gereken cevaplar:

1. **Uygulamanız gerekli kullanıcı veri türlerinden herhangi birini topluyor veya paylaşıyor mu?** → **Evet**
2. **Uygulamanızın topladığı tüm kullanıcı verileri aktarım sırasında şifreleniyor mu?**
   - ⚠️ **ÖNEMLİ:** [api.dart](../../lib/api/api.dart) şu anda `http://zmagames.com/nine/api/` (HTTP) kullanıyor. Sunucu HTTPS destekliyorsa `https://` adresine geçip bunu **Evet** işaretleyin; aksi halde **Hayır** işaretlenmelidir.
3. **Kullanıcıların verilerinin silinmesini istemesi için bir yol sunuyor musunuz?** → **Evet** (İletişim e-postası `mserhatc@gmail.com` üzerinden veya cihaz verisi sıfırlama ile).
4. **Toplanan Veri Türleri:**
   - **Kişisel Bilgiler → Ad:** Yalnızca kullanıcı skor tablosuna katılmak isterse girdiği oyuncu takma adı (isteğe bağlı, Uygulama İşlevselliği).
   - **Cihaz veya diğer kimlikler:** Uygulama içinde rastgele üretilen anonim UUID (`uuid v4`), skor eşleştirmesi için (Uygulama İşlevselliği).
   - **Uygulama Etkinliği → Diğer eylemler:** En yüksek oyun skoru ve cihaz ülke/dil kodu (`TR` vb.) (Uygulama İşlevselliği).
5. **Üçüncü taraflarla veri paylaşımı:** **Hayır**.

## İçerik Derecelendirmesi (IARC)
- Şiddet / Kan: Hayır
- Cinsellik / Çıplaklık: Hayır
- Küfür / Argo: Hayır
- Kumar / Bahis: Hayır
- Kullanıcılar arası sohbet / içerik paylaşımı: Hayır (sadece skor tablosu takma adı)
- Konum paylaşımı: Hayır
- **Beklenen Derecelendirme:** PEGI 3 / ESRB Everyone (E) / USK 0

## Yayın Öncesi Teknik Kontrol Listesi
- [ ] `android/key.properties` ve release keystore (`.jks`) oluşturulup imzalanmış `.aab` (`flutter build appbundle --release`) alınması
- [ ] `store/privacy_policy.html` dosyasının herkese açık bir HTTPS URL'de yayınlanması (ör. `https://zmagames.com/noir-pulse/privacy-policy.html`)
- [ ] `lib/api/api.dart` sunucusunun mümkünse `https://` üzerinden çalışmasının doğrulanması
- [ ] Müzik hakları: 12 gömülü MP3 parçasının telif/kullanım haklarına sahip olunduğunun gerekirse inceleme notunda belirtilmesi
