# Değişiklik günlüğü

Bu dosya [Keep a Changelog](https://keepachangelog.com/tr/1.1.0/) düzenini izler;
sürüm numaraları [Anlamsal Sürümleme](https://semver.org/lang/tr/) kurallarına
uyar. Henüz yayımlanmış bir sürüm yok.

## [Yayımlanmadı]

Koddaki sürüm numarası 0.1.0. Faz 0 ve Faz 1 tamamlandı. Faz 2 sürüyor: üç
sekme commit edildi (`9c43d83`); AI, Arama, Raf, Pano ve Widget'lar yazılıyor ve
burada henüz yer almıyor. Sonraki fazların yedi sekmesi "Coming in a later
version" gösterir.

### Eklendi: Faz 2, Yerel sekmeler (sürüyor, faz kapısından henüz geçmedi)

- **Notlar:** solda liste, sağda açık not; yazılan kendiliğinden kaydedilir
  (`notes.json`). Boş not saklanmaz; en fazla 100 not.
- **Todo:** görev satırı ve liste. Sözcüklerdeki gün ya da saat ("pay rent
  friday") görevin tarihi olur; süresi geçen kırmızı görünür; bitenler "3 done"
  altında katlanır ve topluca silinebilir (`todos.json`, en fazla 300 görev).
- **Takvim ve hatırlatıcılar:** ay görünümü, seçili gün, "call mum 6pm" gibi
  İngilizce cümleleri okuyan satır (kurallar kaynak projeden aynen taşındı).
  Zamanı gelen hatırlatıcıyı ada, açık ya da kapalı, bir kez söyler; uygulama
  kapalıyken kaçırılan bir sonraki açılışta söylenir. Söylenenler takvimde bir
  hafta daha kalır (`reminders.json`, en fazla 200).
- Ortak yardımcılar: `DateText` (dile göre gün ve ay adları), `Debounce`,
  `WallClock` (yerel saatin dakikaları).
- Bu sekmeler için birim, çizim ve uçtan uca testler.

### Eklendi: Faz 0, Temel

- SwiftPM iskeleti: `ConduCore` (saf mantık), `ConduKit` (AppKit), `Condu`
  (`main.swift`) ve üç test hedefi. Dağıtım hedefi macOS 11.0, yalnızca arm64,
  üçüncü taraf bağımlılık yok.
- `Makefile` ve betikler: `build-app.sh` (sürüm derlemesi, geçici imza),
  `test.sh` (Command Line Tools ile Swift Testing), `e2e.sh`, `check-size.sh`
  (10 MB sınırı), `check-compat.sh` (`minos 11.0`, arm64, yalnızca macOS'in
  kendi kütüphaneleri), `check-forbidden.sh` (yasaklı API ve yol taraması).
- `FileGate`: uygulamanın bütün dosya yazmalarının geçtiği tek kapı. Veri
  klasörü, kendi geçici klasörü ve kullanıcının seçtiği yer dışındaki her yolu
  reddeder; sistem klasörleri seçilmiş olsa da reddedilir.
- `Kept`: veri klasöründe atomik yazılan JSON dosyaları; okunamayan dosya
  `.bad` uzantısıyla kenara alınır.
- `config.toml`: küçük bir TOML okuyucu, bütün ayar tipleri ve varsayılanları,
  bilinmeyen anahtar ve yanlış değer raporu, yorumları (değerin ardındakiler
  dahil) ve sırayı koruyan tek anahtar düzenleme (`ConfigEdit`).
- i18n: `tr` / `trf`, sekmeyle ayrılmış dil dosyaları, 11 çeviri dosyası
  (kaynak projeden, MIT) ve Mac'in diline göre seçim.
- Uygulama simgesi (Condu için yeniden çizildi) ve onu üreten
  `scripts/make-icon.swift`.

### Eklendi: Faz 1, Ada kabuğu

- Ekrandan ölçülen yerleşim: çentikli ekranda ada çentiğin genişletilmiş hali,
  içerik iki "kulakta", aşağı doğru açılır; çentiksiz ekranda üst-ortada menü
  çubuğu yüksekliğinde hap. Model tablosu yok.
- Ada penceresi: etkinleşmeyen kenarlıksız panel, menü çubuğunun üstünde, tüm
  Space'lerde; cam (bulanık) ya da düz zemin.
- Yay tabanlı boyut animasyonu; yalnızca hareket sürerken çalışan zamanlayıcı.
- Görünürlük kuralları: tam ekran uygulamada gizlenme, duraklatma, boşta dört
  görünüm (saat, ince çizgi, boş hap, gizli), imlecin bekleme süresi.
- Çoklu ekran: imlecin olduğu ekran, ana ekran ya da sabit ekran.
- `Painter` çizim araç takımı, isabet bölgeleri, kayan liste, gerçek metin
  alanları, sürükle-bırak altyapısı (dosya alma ve dışarı sürükleme).
- 15 sekmeli sekme satırı; açık sekme yeniden başlatmada hatırlanır. Sekmeler
  için `Panel` taban sınıfı, `PanelHost`, `Services` ve kayıt noktası; içeriği
  yazılmamış sekme için yer tutucu.
- Temalar: otomatik (çentikte siyah, diğerinde cam), 11 yerleşik takım,
  kullanıcının kendi takımları, opaklık, Mac'in vurgu rengi.
- Pop-up kuyruğu ve çizimi (seviye, tek sözcük, iki satırlı ileti).
- Ayarlar penceresi iskeleti: 11 sayfa, her değişiklik doğrudan `config.toml`'a.
- `config.toml` canlı izleme: dosya düzenlenince ada hemen uyar.
- Menü çubuğu simgesi (Ayarlar, Duraklat, Yeniden başlat, Çık); tek kopya
  denetimi; uygulamayı yeniden açmak Ayarlar'ı getirir.
- Oturum açılışında başlatma bağdaştırıcısı (`SMAppService`, macOS 11–12'de
  kullanıcı LaunchAgent'ı); varsayılan kapalı, henüz sınanmadı.
- Komut satırı: `--data-dir`, `--settings`, `--version`, `--help`, `--e2e`.
- Uçtan uca test altyapısı: yalnızca `--e2e <soket>` ile açılan, satır başına
  bir JSON komutu alan denetim soketi ve 15 kabuk senaryosu.
- Ekran dışı çizim testleri ve `make shots`.

### Bilinen eksikler

- "Wallpaper" renk takımı henüz masaüstü resminden renk almıyor; cam gibi görünür.
- Pop-up'ları tetikleyen sistem kaynakları (ses, Caps Lock…) yok; Faz 4.
- `make measure` ve `make package` hedeflerinin betikleri henüz yazılmadı; Faz 6.
- Condu'ya özgü yeni metinlerin çevirileri eksik; İngilizce görünür.
- Hatırlatıcı cümleleri yalnızca İngilizce okunur.
- Takvim sekmesi bağlantıyla takip edilen takvimleri göstermeye hazır, ama onları
  getiren kısım yok; Faz 3.
- Uygulama yalnızca MacBook Air M2 (Mac14,2), macOS 26.3.1 üzerinde
  çalıştırıldı.
