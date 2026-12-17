# Kaynak proje analizi: PixelPerch → Condu

Bu belge Condu'nun uyarladığı kaynak projeyi inceler: ne olduğunu, nasıl
kurulduğunu, Windows'ta sisteme nerelerde müdahale ettiğini ve her biri için
macOS'te verilen kararı. Sonunda özelliklerin tam eşleme tablosu ve taşınmayanlar
vardır.

İncelenen sürüm: [PixelPerch](https://github.com/Rover1218/PixelPerch) 1.3.0,
commit `9691df0`, MIT lisanslı. Kaynak yalnızca okundu; derlenmedi ve
çalıştırılmadı.

## 1. PixelPerch nedir

Windows 11 için "Dynamic Island" tarzı bir uygulama. Ekranın üstünde saati
gösteren küçük bir hap olarak durur; imleç üzerine gelince açılır ve 15 sekme
sunar. İsteğe bağlı ikinci parçası, Windows görev çubuğunun yerine geçen cam bir
"dock"tur.

| | |
|---|---|
| Dil | Rust 2024, tek program |
| Boyut | yaklaşık 62 bin satır (`src/`), 1095 test, indirilen dosya yaklaşık 3 MB |
| Bağımlılıklar | `windows` (Win32 + WinRT bağları), `serde`, `serde_json`, `toml`, `chrono`; web görünümü ya da arayüz çatısı yok |
| Dağıtım | kurulum dosyası, taşınabilir zip, Microsoft Store paketi (aynı kod, `store` özelliği) |
| Diller | İngilizce + 11 çeviri |

Projenin kendine koyduğu ilkeler Condu için de yol göstericidir: her şeyden önce
hafiflik; bütün veri tek klasörde; istenmeden hiçbir şey internete gitmez;
güncelleme asla sessiz değildir; dönüştürücü hiçbir dosyanın üstüne yazmaz;
eksik donanımda özellik gri görünür.

## 2. Mimarisi

- **Tek UI iş parçacığı, tek `App`** (`src/app.rs`). Ayarları, grafik aygıtlarını,
  sekmeleri ve tepsi simgesini o tutar. Yavaş her iş ayrı bir iş parçacığında
  yapılır ve sonucu `AppEvent` olarak UI iş parçacığına döner (`events.rs`).
- **Çizim iki katmandır.** Cam zemin, boyutlar ve yaylar Windows.UI.Composition
  görselleridir; animasyonu Windows yürütür, uygulama kare başına iş yapmaz
  (`render/island.rs`). İçerik Direct2D ve DirectWrite ile, `Painter` üzerinden,
  yalnızca bir şey değiştiğinde çizilir (`ui/painter.rs`).
- **Tıklama.** Sekme çizerken `HitRegion` kaydeder; tıklama bu listeyle
  eşleştirilir (`ui/hit.rs`).
- **Sekmeler.** Her sekme `Panel` arayüzünü uygular: `draw`, `on_open`,
  `on_close`, `on_action`, `on_event`. Kapalı sekme hiçbir şeye mal olmaz. İki
  istisna baştan çalışır: hatırlatıcıların beklenmesi ve ekran süresi sayımı.
- **Saklama.** `kept.rs`: bütün olarak yazılan ya da hiç yazılmayan JSON
  dosyaları; okunamayan dosya `.bad` olarak kenara alınır.
- **Ayarlar.** Programın yanındaki `data\config.toml`. Her anahtar isteğe bağlı,
  bilinmeyen anahtar raporlanır, düzenleme anında etkili olur. Ayarlar penceresi
  metinde yalnızca tek anahtarı değiştirir; yorumlar ve sıra kalır.
- **Yerleşim ve görünürlük** saf fonksiyonlardır (`layout.rs`, `presence.rs`,
  `monitors.rs`) ve testleri oradadır; Win32 kısmı incedir.
- **Çeviri.** Anahtar İngilizce metnin kendisidir; dil dosyaları sekmeyle
  ayrılmış satırlardır (`i18n/`).
- **Tek program, birkaç iş.** Aynı `.exe` adına ve argümanına göre kurulum
  penceresi, sessiz kurulum, güncelleme, kaldırma, sertifika ekleme/çıkarma,
  bekçi süreci (watchdog) ya da uygulamanın kendisi olur (`setup/mod.rs`).
- **Güncelleme.** Her on dakikada GitHub'daki `update.json` okunur; sürüm, boyut,
  SHA-256 ve bunların üzerinde ECDSA P-256 imzası taşır. Yenisi indirilir,
  doğrulanır ve önerilir; yalnızca tıklamayla kurulur.
- **Ekran dışı çizim.** `painter::shot` pencere açmadan çizer; README görselleri
  ve "resim" testleri böyle üretilir.

Condu bu mimariyi korur; karşılıkları [TEKNIK-TASARIM.md](TEKNIK-TASARIM.md)
içindedir. İki bilinçli fark:

- Kaynak, ada görünürken imleci 100 ms'de bir yoklar. Condu yoklamaz; AppKit'in
  izleme alanını (tracking area) kullanır.
- Kaynakta ada, ekranı kaplayan pencerenin üzerinde ince çizgiye iner
  (`dodge`). macOS'te ekranı kaplayan pencere menü çubuğunu örtmediği için Condu'da
  yalnızca "gizli" ve "normal" durumları vardır; tam ekranda gizlenir.

İnternetten gelen özelliklerde (Faz 3) bilerek yapılan farklar bölüm 5'in
altında, "Faz 3'te kaynak projeden sapmalar" başlığındadır.

## 3. Özellikleri

### 15 sekme

| Sekme | Ne yapar |
|---|---|
| Music | Windows'un medya denetimlerinde görünen her uygulamada çalanı gösterir; ilerleme çubuğu, ses, isteğe bağlı eşzamanlı sözler |
| Search (Alt+Space) | Uygulamalar, Windows ayar sayfaları, dosyalar (Windows arama dizini), hesap; boşken son 10 açılan; web'de ara |
| AI | ChatGPT, Claude, Gemini ve diğerleri tarayıcıda bir tık uzakta; kullanıcının kendi uygulamaları |
| Calendar | Ay görünümü ve hatırlatıcılar ("call mum 6pm"); bağlantıyla takip edilen takvimler (ICS) |
| Todo | İşaretlenecek görevler; "pay rent friday" o günü alır |
| Notes | Kendiliğinden kaydedilen kısa notlar |
| Widgets | Hava durumu, sürücüler, sayaç |
| Wallpapers | Bölümlere ayrılmış resimler; "Daily" her gün yenisini getirir |
| Tools | Ekran görüntüsü ve dosya dönüştürme |
| File shelf | Adaya bırakılan dosyalar başka yere sürüklenene kadar bekler; yalnızca yol tutulur |
| Task Manager | Makinenin durumu, en çok kaynak kullanan uygulamalar, uygulama sonlandırma |
| Screen time | Uygulama başına önde geçen süre, bugün ve son 7 gün; en fazla 14 gün tutulur |
| Clipboard | Kopyalananlar: yapıştır, sabitle, ara, dışarı sürükle |
| Notifications | Windows bildirim merkezindekiler, uygulamaya göre gruplu |
| Quick Controls | Ses, parlaklık, Wi-Fi, Bluetooth, gece ışığı ve diğer hızlı ayar kutucukları |

### Diğerleri

- **Pop-up'lar:** ses, parlaklık, mikrofon, Caps Lock, Bluetooth aygıtı,
  hatırlatıcı, yeni bildirim; isteğe bağlı Wi-Fi ve Bluetooth ayrılması.
- **Görünüm:** renk takımları, masaüstü resminden renk alan "wallpaper" takımı,
  Windows vurgu rengi, opaklık; boşta saat, ince çizgi, boş hap ya da gizli.
- **Ayarlar penceresi** ve 12 dil.
- **Dock:** görev çubuğunun yerine geçer; sabitlenmiş ve çalışan uygulamalar,
  pencere önizlemeleri, tepsi simgeleri, Jump List, Win+1–9.
- **Dosya önizleme:** Explorer'da seçili dosyada Space.
- **Kurulum, kaldırma, imzalı güncelleme, Windows ile başlatma.**

## 4. Windows'ta yaptığı sistem müdahaleleri ve macOS kararı

Kaynak proje özelliklerinin bir kısmını sistemin kendi parçalarına dokunarak
sağlar. Condu'nun en katı kuralı sistem dosyalarına müdahale etmemek olduğu için
her biri ayrı ayrı değerlendirildi.

| # | Windows'ta ne yapıyor | Nerede | macOS kararı |
|---|---|---|---|
| 1 | **Görev çubuğunu gizler:** Windows'un çubuğunu otomatik gizlemeye alır ve pencerelerini saklar; eski durumu önce bir işaret dosyasına yazar, bir bekçi süreç (watchdog) çökme halinde geri getirir | `taskbar/explorer.rs`, `taskbar/watchdog.rs` | **Yapılmıyor.** Dock'un değiştirilmesine izin verilmedi; dock özelliği kapsam dışı ([ADR 0003](adr/0003-dock-yok.md)) |
| 2 | **Çalışma alanını değiştirir:** ekranı kaplayan pencerelere ayrılan alanı sessizce yeniden ayarlar, kaplamış pencereleri taşır | `taskbar/workarea.rs`, `taskbar/appbar.rs` | **Yapılmıyor.** Condu başka uygulamaların pencerelerine ve ekran alanına dokunmaz |
| 3 | **Tepsi simgelerini araya girerek alır:** kendi `Shell_TrayWnd` penceresini en üste koyar, uygulamaların simge iletilerini yakalayıp Windows'a aktarır | `taskbar/tray/` | **Yapılmıyor.** Condu yalnızca kendi menü çubuğu simgesini (`NSStatusItem`) gösterir |
| 4 | **Kayıt defterine Run anahtarı yazar** (oturum açılışında başlatma) | `autostart.rs` | macOS 13+: `SMAppService.mainApp` (macOS'in kendi anahtarı, Oturum Açma Öğeleri'nde görünür). macOS 11–12: kullanıcının kendi `~/Library/LaunchAgents` klasöründe tek dosya. Varsayılan kapalı |
| 5 | **Kayıt defterine kurulum kaydı ve Başlat menüsü kısayolu yazar** | `setup/install.rs` | **Gereksiz.** macOS'te uygulama tek klasördür; kurulum programı yok |
| 6 | **Hızlı ayar anahtarlarını kayıt defteri değerleriyle çevirir** (mono ses, yakın paylaşım…); Store kopyasında `reg.exe` çalıştırarak | `controls/registry.rs`, `controls/access.rs`, `controls/system.rs` | **Yapılmıyor.** Karşılığı `defaults write` olurdu; yasak. Yalnızca public API'si olan anahtarlar çevrilir, diğerleri Sistem Ayarları sayfasını açar |
| 7 | **Gece ışığını belgelenmemiş bir ikili veriyi (CloudStore) yeniden yazarak açıp kapatır** | `controls/nightlight.rs` | **Yapılmıyor.** Night Shift'in public API'si yok; kutucuk Sistem Ayarları'nı açar |
| 8 | **Yönetici onayıyla sertifika kurar:** bildirimleri okuyabilmek için "paket kimliği" gerekir; küçük bir imzalı paket ve sertifikası "Güvenilen Kişiler"e eklenir | `setup/identity.rs` | **Yapılmıyor.** Condu hiçbir durumda yönetici istemez. Bildirimler için kullanıcı isterse Tam Disk Erişimi verir; veritabanı salt-okunur açılır |
| 9 | **Düşük seviyeli klavye kancaları:** ses tuşlarını yutar, Explorer'da Space'i izler, Win+1–9'u yakalar | `window/keyhook.rs`, `popups/volume_keys.rs`, `preview/keys.rs`, `taskbar/numkeys.rs` | **Kısmen.** Yalnızca ses ve sessiz tuşları `CGEventTap` ile yakalanır; kullanıcı Erişilebilirlik izni verirse. Space önizleme ve Win+1–9 taşınmıyor |
| 10 | **Windows'un kendi ses/parlaklık göstergesini gizler** (Explorer'ın küçük penceresini saklar) | `popups/osd.rs` | **Yapılmıyor.** Başka sürecin penceresi gizlenmez. Ses tuşları yakalandığında macOS'in göstergesi zaten çıkmaz; parlaklık tuşları macOS'e bırakılır |
| 11 | **Genel kısayollar** (Alt+Space, Ctrl+Print Screen) | `window/hotkeys.rs` | Carbon `RegisterEventHotKey` (public, izin gerektirmez). Varsayılanlar ⌥Space ve ⌃⇧4; değiştirilebilir ya da kapatılabilir |
| 12 | **Duvar kağıdını değiştirir** | `wallpaper/desk.rs` | `NSWorkspace.setDesktopImageURL` (public, kullanıcı düzeyi). İzin verildi. Faz 3'te yapıldı: yalnızca kullanıcı bir resme tıklayınca ya da "her gün yeni duvar kağıdı"nı açınca; kullanıcının kendi resminin dosyasına dokunulmaz |
| 13 | **Uygulama sonlandırır:** onay → kibarca kapat → zorla | `taskmgr/endtask.rs` | `NSRunningApplication.terminate`, gerekirse `forceTerminate`. Onay ister, önce kibarca dener, yalnızca kullanıcının kendi uygulamaları |
| 14 | **Wi-Fi ve Bluetooth radyolarını açıp kapatır** | `controls/radios.rs` | Wi-Fi: CoreWLAN ile aç/kapa. Bluetooth gücü: public API yok, Sistem Ayarları açılır; aygıt bağlama/ayırma IOBluetooth ile |
| 15 | **Parlaklığı ayarlar** (WMI, harici ekranda DDC/CI) | `controls/display.rs` | Seviye için public API yok: yalnızca adım düğmeleri |
| 16 | **Başka pencereleri izler:** öndeki pencere, tam ekran, ekranı kaplama | `window/foreground.rs`, `taskbar/winwatch.rs` | Yalnızca tam ekran denetimi: pencere listesinden boyut ve katman okunur, ad ve içerik okunmaz |
| 17 | **Explorer'daki seçili dosyayı okur** (önizleme için) | `preview/selection.rs` | **Yapılmıyor.** macOS'te Quick Look yerleşik |
| 18 | **Kendini günceller:** çalışan `.exe` yeniden adlandırılır, yenisi yerine konur | `update/`, `setup/install.rs` | İmzalı (P-256), yalnızca tıklamayla, besleme adresi verilene kadar kapalı. `FileGate` kendi paketine yazmaya yalnızca güncelleme sırasında izin verir |
| 19 | **Gizli pano metnini DPAPI ile mühürler** | `clipboard/secret.rs` | CryptoKit AES-GCM; anahtar oturum Anahtar Zinciri'nde. Faz 3'ten beri takip edilen takvimlerin gizli bağlantıları da aynı anahtarla mühürlenir |
| 20 | **Office'i gizli bir süreçte sürer** (belge dönüştürme) | `tools/office.rs`, `tools/libre.rs` | `NSAttributedString`, PDFKit, ImageIO, AVFoundation. Excel/PowerPoint yalnızca LibreOffice kuruluysa. Office sürülmez |

Bu tablodaki "yapılmıyor" satırlarının hiçbiri bir eksiklik olarak sonradan
"bir yolunu bulup" eklenmez: private framework, belgelenmemiş dosya biçimine
yazma ve başka sürecin penceresine dokunma, kural olarak dışarıdadır.

## 5. Özellik eşleme tablosu

Onaylanan plandaki tablo; koda göre ayrışan tek yer notunda belirtildi. "Tam"
notu, özelliğin public API ile eksiksiz yapılabildiğini söyler; bugün kodda olup
olmadığını değil. Bugünkü durum için [ROADMAP.md](ROADMAP.md).

| Kaynak | macOS karşılığı | Not |
|---|---|---|
| Ada kabuğu, temalar (11 takım + duvar kağıdı rengi + sistem vurgusu + opaklık), boşta modları, sekme satırı | `NSVisualEffectView` + yay animasyonu + `Painter` | Tam. Faz 1'de yapıldı; duvar kağıdından renk alma Faz 3'te yapıldı (macOS resim değişince haber vermediği için resme belirli anlarda bakılır). Plan `CASpringAnimation` diyordu; kodda yay kendi `Spring` türüyle hesaplanıyor |
| Müzik, eşzamanlı sözler (LRCLIB) | Apple Music ve Spotify: AppleScript + dağıtık bildirimler | Tarayıcıda çalanı göremez (public API sınırı). Sözlerin LRCLIB'den istenmesi ve okunması Faz 3'te yapıldı ve sınandı; gösterilecekleri Müzik sekmesi Faz 4'te, o yüzden bugün ekranda görünmezler |
| Arama (⌥Space) | Uygulamalar, Sistem Ayarları sayfaları, dosyalar (`NSMetadataQuery`), hesap, son 10, web'de ara; kısayol Carbon `RegisterEventHotKey` ile | Tam. Faz 2'de yapıldı |
| AI, Notlar, Todo, Takvim + hatırlatıcılar, ICS takvimleri | Aynı mantık; saat dilimleri Foundation'dan | Tam. ICS dışında hepsi Faz 2'de yapıldı; logolar için küçük bir SVG okuyucu yazıldı (macOS 11–12 SVG okumaz). ICS takvimleri Faz 3'te yapıldı: tekrar eden, taşınmış ve iptal edilmiş etkinlikler dahil; Outlook'un yazdığı Windows dilim adları için koda 140 adlık bir tablo eklendi; liste Ayarlar'da değil Takvim sekmesinde |
| Widget'lar (hava, diskler, sayaç) | Open-Meteo, bağlı birimler (Finder'da açılır) | Tam. Diskler ve sayaç Faz 2'de, hava durumu Faz 3'te yapıldı |
| Duvar kağıtları | Bing/Wallhaven/Picsum; `NSWorkspace.setDesktopImageURL` | Faz 3'te yapıldı. Kullanıcının kendi duvar kağıdının yalnızca yolu hatırlanır (kaynak kopyalar). macOS yalnızca öndeki Space'i değiştirir ve diğer Space'lerin ne gösterdiğini söylemez; dinamik bir sistem duvar kağıdı tam eski haline dönmeyebilir. Gerçek masaüstünde henüz denenmedi |
| Araçlar: ekran görüntüsü | `/usr/sbin/screencapture` (macOS'in kendi seçim arayüzü) | Tam |
| Araçlar: dönüştürme | ImageIO, AVFoundation, PDFKit, `NSAttributedString` (Word/RTF/ODT/metin; Office gerekmez); Excel/PowerPoint için LibreOffice varsa | MP3 kodlama macOS'te yok → gri |
| Dosya rafı | Sürükle-bırak, yalnızca yol tutulur, kopyala/taşı | Tam. Faz 2'de yapıldı |
| Görev yöneticisi | `host_statistics`, libproc; sonlandırma `NSRunningApplication` ile, onaylı, önce kibarca; yalnızca kullanıcının kendi uygulamaları | Tam |
| Ekran süresi | Öne gelen uygulama bildirimi (yoklama yok), 14 gün | Tam |
| Pano | `NSPasteboard.changeCount` (tek yoklama; macOS'te bildirim yok), 200 öğe; gizli tipler varsayılan olarak hiç alınmaz, istenirse mühürlenerek saklanır | Tam. Faz 2'de yapıldı |
| Bildirimler | Kendi bildirimleri + Bildirim Merkezi veritabanı salt-okunur (Tam Disk Erişimi) | "Kapat" yalnızca adadan kaldırır; biçim belgelenmemiş, okunamazsa sekme bunu söyler |
| Hızlı Kontroller | Ses, çıkış aygıtı, mikrofon (CoreAudio); Wi-Fi aç/kapa + ağ listesi (CoreWLAN); Bluetooth aygıtları bağla/ayır (IOBluetooth); karanlık mod (System Events); pil | Bluetooth gücü, Night Shift, Odak, parlaklık seviyesi: public API yok → Sistem Ayarları sayfası açılır; parlaklık yalnızca adım düğmeleri |
| Pop-up'lar + tuş yakalama | Ses/sessiz tuşları `CGEventTap` ile yakalanır, macOS göstergesi yerine adada gösterilir; Caps Lock, Bluetooth, Wi-Fi, hatırlatıcı, bildirim | Parlaklık tuşları macOS'e bırakılır |
| Ayarlar penceresi, 12 dil | AppKit; kaynaktaki sekmeyle ayrılmış dil dosyası biçimi ve çevirileri (MIT) yeniden kullanılır | Tam |
| Windows ile başlat | `SMAppService` (13+), 11–12'de kullanıcı LaunchAgent'ı; varsayılan kapalı | Tam |
| İmzalı güncelleme | CryptoKit P-256, yalnızca tıklamayla; yerel besleme ile test edilir | Yayın adresi verilene kadar kapalı |
| Dock, Jump List, tepsi simgeleri, Win+1–9 | — | Kullanıcı kararıyla kapsam dışı |
| Space ile dosya önizleme | — | macOS'te yerleşik (Quick Look) |
| Kurulum, paket kimliği, sertifika | — | macOS'te gereksiz; `.app` olarak dağıtılır |

### Faz 3'te kaynak projeden sapmalar

İnternetten gelen özellikler kaynaktaki mantığı izler; şu noktalarda bilerek
ayrılır (tasarımın kendisi [TEKNIK-TASARIM.md](TEKNIK-TASARIM.md) bölüm 19'da):

| Konu | Kaynak proje | Condu |
|---|---|---|
| Takip edilen takvimlerin listesi | Ayarlar'da | Takvim sekmesinde; Ayarlar'da oraya götüren bir düğme |
| Kullanıcının kendi duvar kağıdı | dosya kopyalanır | yalnızca yolu ve ekrana oturtma biçimi hatırlanır: sistem duvar kağıtları büyüktür ve Condu gerekmeyen kullanıcı dosyasını okumaz, kopyalamaz |
| Duvar kağıdı kartları | yana kayan iki sıra | aşağı yukarı kayan üç sütun |
| "Her gün" | etiketli bir anahtar | yuvarlak ok düğmesi (dokuz çip yer bırakmıyor) |
| Resim konduktan sonra | masaüstü yeni resmi bildirene kadar bekler (en çok 10 sn) | aynısı, en çok 5 sn: macOS da eski resmi bir an daha bildirir (ölçülen yaklaşık 0,13 sn) |
| Eski resimlerin temizliği | Windows'a sanal masaüstlerinin ne gösterdiği sorulur | en yeni 12 resim tutulur, çünkü macOS diğer Space'lerin ne gösterdiğini söylemez |
| Saat dilimleri | Windows ile gelen ICU | Foundation ve Windows adları için koddaki tablo |
| Etkinlikten önceki not | saate 20 saniyede bir bakılır | sıradaki etkinlik için tek bir zamanlayıcı |
| Tekrar kurallarının sınanması | bir dış kitaplıkla karşılaştırma | Mac'in kendi takvimine gün gün soran ikinci, yavaş bir hesapla karşılaştırma (Condu'da dış kitaplık yok) |

İki not daha: Condu'da hava durumunun yeri çalıştırma başına bir kez aranır ve
bellekte tutulur; `--e2e` kipinde internet 127.0.0.1'deki sahte bir sunucudur
ve masaüstü yalnızca hatırlanır.

## 6. Taşınmayanlar ve nedenleri

| Ne | Neden |
|---|---|
| Dock (görev çubuğu yerine geçme), Jump List, tepsi simgeleri, Win+1–9, pencere önizlemeleri | Kullanıcı Dock'un değiştirilmesine izin vermedi. macOS'te bunu yapmanın public bir yolu da yok |
| Space ile dosya önizleme | Quick Look zaten bunu yapıyor |
| Kurulum programı, kaldırıcı, paket kimliği, sertifika | macOS'te uygulama tek pakettir; bildirim okumak için kimlik değil kullanıcı izni gerekir |
| Microsoft Store kopyası ve ona özgü farklar | Karşılığı yok |
| Gece ışığı, uçak modu, enerji tasarrufu, yakın paylaşım, canlı altyazı, mobil erişim noktası, yansıtma/yayınlama kutucukları | Plandaki eşlemede macOS karşılığı yok; çoğunun public API'si de yok. Night Shift ve Odak için Sistem Ayarları sayfası açılır |
| Ekranı kaplayan pencerede ince çizgiye inme (`dodge`) | macOS'te pencere menü çubuğunu örtmez; gerek yok |
| Tarayıcıda çalan müziği gösterme | Sistem genelinde "şu an çalan" bilgisinin public API'si yok; yalnızca Music ve Spotify sorulabilir |
| MP3'e dönüştürme | macOS'te MP3 kodlayıcı yok; seçenek gri görünür |
| Parlaklık seviyesini okuma/ayarlama | Public API yok; yalnızca adım düğmeleri |
| Bildirimi sistemden kapatma | Veritabanı yalnızca okunur; "Kapat" yalnızca adadan kaldırır |

## 7. Lisans ve atıf

PixelPerch MIT lisanslıdır (telif: Rover1218). Condu ondan şunları alır:
tasarım ve özellik kümesi, `config.toml` ve dil dosyası biçimleri, çeviriler.
Marka simgeleri kaynak projenin de kullandığı Lobe Icons (LobeHub, MIT) ve Simple
Icons (CC0) setlerindendir. Condu'nun Swift kodu yeniden yazılmıştır; uygulama
simgesi Condu için çizilmiştir, PixelPerch'in logosu kullanılmaz. Telif satırları
[LICENSE](../LICENSE) dosyasında korunur.

Condu resmi bir PixelPerch ürünü değildir ve yazarıyla bir bağı yoktur.
