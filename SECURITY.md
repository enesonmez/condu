# Güvenlik

Condu'nun güvenlik modeli tek cümleyle şudur: **uygulama sistem dosyalarına ve
başka uygulamaların verisine dokunamaz; dokunmaya kalkarsa bunu üç ayrı katman
yakalar.** Bu sayfa o modeli, bugün kodda olanla ve sonraki fazlarda gelecek
olanla ayrı ayrı anlatır.

## Condu'nun hiçbir zaman yapmadıkları

- Yönetici parolası istemez. `sudo`, ayrıcalıklı yardımcı (`SMJobBless`),
  sistem uzantısı, çekirdek uzantısı, LaunchDaemon kullanmaz.
- Private framework kullanmaz; `dlopen`, `dlsym`, `NSClassFromString` ile
  belgelenmemiş bir şeye ulaşmaz.
- Başka uygulamaların ayarına yazmaz (`defaults write`, `CFPreferencesSet…`
  yok). Sistem Ayarları'nda kullanıcı adına bir şey değiştirmez; yalnızca
  ilgili sayfayı açar.
- `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`, `/var`, `/opt`,
  `/Applications` ve kullanıcının `~/Library` klasörünün kendisine ait olmayan
  hiçbir yerine yazmaz.
- macOS Dock'unu değiştirmez, gizlemez. Başka uygulamaların pencerelerini
  taşımaz, gizlemez, kapatmaz.
- Kendi dosyasına günlük yazmaz. Hata ayıklama çıktısı yalnızca
  `CONDU_LOG` ortam değişkeni verilince stderr'e gider ve kullanıcıya ait içerik
  (pano metni, başlık, ağ adı) taşımaz.
- Kendiliğinden güncellenmez (aşağıda).

## Neden App Sandbox değil

App Sandbox açık olsaydı bu güvenceyi macOS verirdi. Kullanılamıyor: AppleScript
ile Music/Spotify'a sormak, Bildirim Merkezi'ni okumak ve ses tuşlarını yakalamak
sandbox içinde mümkün değil. Yerine aşağıdaki üç katman var. Karar ve
değerlendirilen seçenekler: [docs/adr/0004-sandbox-yerine-filegate.md](docs/adr/0004-sandbox-yerine-filegate.md).

## Katman 1: `FileGate`, tek yazma kapısı

Uygulamadaki her yazma, klasör oluşturma, taşıma, kopyalama ve silme
`Sources/ConduCore/FileGate.swift` içinden geçer. Kapı bir yolu, bağlantıları
(symlink) izleyip `..` parçalarını çözdükten sonra değerlendirir; yani veri
klasörünün içinden dışarı çıkan bir bağlantı kapıyı açmaz.

**Her zaman kabul edilenler**

| Yer | Ne için |
|---|---|
| Veri klasörü: `~/Library/Application Support/Condu/` (ya da `--data-dir` ile verilen) ve altı | ayarlar, sekmelerin verisi |
| Geçici klasör: `$TMPDIR/dev.condu.mac/` ve altı | ara dosyalar |
| Tam olarak `~/Library/LaunchAgents/dev.condu.mac.plist` | macOS 11–12'de "oturum açınca başlat" |

**Yalnızca güncelleme sırasında** (güncelleyici `grantOwnBundle` çağırdıysa):
uygulamanın kendi paketi ve onun yanındaki `<paket>.new` ile `<paket>.old`.
Güncelleyici henüz yazılmadı; bu izin bugün hiç verilmiyor.

**Her zaman reddedilenler** (kullanıcı seçmiş olsa bile)

- `/` ve ev klasörünün kendisi
- `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`, `/var`,
  `/private/etc`, `/private/var`, `/opt`, `/cores`, `/dev`, `/Applications`,
  `/Network`, `/Volumes/Recovery` ve altları
- `~/Library` altındaki her şey (yukarıdaki iki istisna dışında): orası başka
  uygulamaların ayar ve veri yeridir

**Kullanıcı seçtiyse kabul edilenler:** kullanıcının bir sonuç için seçtiği dosya
ya da klasör (`grant`), örneğin dönüştürülen dosyanın yazılacağı yer. Yukarıdaki
ret listesi bu durumda da geçerlidir. Dönüştürücü Faz 5'te gelecek; bugün hiçbir
yer için `grant` çağrılmıyor.

Ek kurallar:

- Yazma atomiktir: dosya önce yanına yazılır, sonra yerine taşınır.
- Kopyalamada yalnızca hedef denetlenir; kaynak yalnızca okunur.
- `freeName` var olan bir adı asla vermez ("rapor.pdf", "rapor 2.pdf"…): hiçbir
  dosyanın üstüne yazılmaz.
- `--data-dir` her yeri kabul etmez: sistem klasörleri, `/private` altı (geçici
  klasörlerin alt klasörleri dışında), ev klasörünün kendisi ve `~/Library`
  altındaki başka bir yer veri klasörü olamaz. Uygulama böyle bir yolla
  başlatılırsa bunu söyleyip çıkar.

Bunların hepsi `Tests/ConduCoreTests/FileGateTests.swift` içinde sınanır.

## Katman 2: `scripts/check-forbidden.sh`, kaynak ve ikili taraması

`make gates` her çalıştığında kaynak kodu ve derlenmiş ikili şunlar için taranır;
biri bulunursa kapı düşer:

| Ne aranır | Örnekler |
|---|---|
| Yönetici isteme | `AuthorizationExecuteWithPrivileges`, `AuthorizationCreate`, `SMJobBless`, `SMAppService.daemon`, `with administrator privileges`, `sudo` |
| Private framework | `PrivateFrameworks`, `dlopen(`, `dlsym(`, `NSClassFromString`, `_CGS`, `MRMediaRemote`, `CBBlueLightClient`, `DisplayServices`, `CoreBrightness` |
| Başka uygulamanın ayarını değiştirme | `defaults write`, `CFPreferencesSetValue`, `CFPreferencesSetAppValue`, `UserDefaults(suiteName` |
| Bütün Mac'e kurulum | `/Library/LaunchDaemons`, `/Library/LaunchAgents/`, `/etc/`, `kextload`, `systemextensionsctl`, `csrutil`, `spctl`, `tccutil` |
| `FileGate` dışında dosya yazma | `.write(to:`, `createFile(atPath`, `createDirectory(at`, `removeItem(at`, `moveItem(at`, `copyItem(at`, `replaceItem`, `FileHandle(forWritingTo`, `fopen(`, `trashItem`, `setAttributes` (yalnızca `FileGate.swift` içinde serbest) |
| Listede olmayan süreç başlatma | `Process()`, `NSTask`, `posix_spawn`, `system(` (yalnızca `Sources/ConduKit/System/Run.swift` içinde serbest; bu dosya henüz yok, yani bugün uygulama hiçbir süreç başlatmıyor) |
| İkilide | `PrivateFrameworks`, `AuthorizationExecuteWithPrivileges`, `SMJobBless` dizeleri |
| İmzadaki yetkiler | `cs.disable-library-validation`, `cs.allow-unsigned-executable-memory`, `get-task-allow`, `files.all` |

`scripts/check-compat.sh` buna ek olarak ikilinin yalnızca
`/System/Library/Frameworks/` ve `/usr/lib/` altındaki kütüphanelere bağlandığını
denetler: pakete gömülü ya da sonradan kurulan hiçbir kütüphane yoktur.

## Katman 3: yazma çiti testi (planlanan, Faz 6)

Uçtan uca testlerin sonuncusu uygulamayı, izinli yollar dışındaki her yazmayı
reddeden bir `sandbox-exec` profiliyle çalıştıracak ve bütün sekmeleri gezecek.
Uygulama çit dışına yazmaya kalkarsa test düşer. `sandbox-exec` o macOS
sürümünde çalışmıyorsa test **atlandı** diye raporlanır, geçti sayılmaz.

Bu test henüz yazılmadı. Bugün uçtan uca düzeyde yalnızca
`onlyItsOwnFilesAppearInTheDataFolder` senaryosu var: veri klasöründe beklenen
dosyalar dışında bir şey oluşmadığını denetler.

## İmza ve yetkiler

- Uygulama geçici (ad hoc) imzalıdır, hardened runtime açıktır.
- Tek yetki (entitlement) `com.apple.security.automation.apple-events`
  değeridir: Music, Spotify ve System Events'e Apple Events göndermek için.
  Bugün hiçbir Apple Event gönderilmiyor; yetki Faz 4 için duruyor.
- Geçici imza nedeniyle macOS, uygulama her yeniden derlendiğinde verilmiş
  izinleri sıfırlayabilir.

## İzin verilen sistem müdahaleleri

Kullanıcı şu müdahalelere izin verdi. Hepsi kullanıcı düzeyindedir, public API
ile yapılır ve ilgili fazda gelecektir; **bugün hiçbiri kodda yok.**

| Müdahale | Nasıl | Faz |
|---|---|---|
| Ses seviyesi, çıkış aygıtı, mikrofon | CoreAudio | 4 |
| Wi-Fi aç/kapa, ağ listesi | CoreWLAN | 4 |
| Bluetooth aygıtı bağla/ayır | IOBluetooth | 4 |
| Karanlık mod | System Events'e Apple Event (Otomasyon izni) | 4 |
| Parlaklık | yalnızca adım düğmeleri; seviye için public API yok | 4 |
| Duvar kağıdı | `NSWorkspace.setDesktopImageURL` | 3 |
| Ses ve sessiz tuşlarını yakalama | `CGEventTap` (Erişilebilirlik izni); seviye adada gösterilir | 4 |
| Bildirim Merkezi'ni okuma | veritabanı salt-okunur açılır (Tam Disk Erişimi) | 4 |
| Uygulama sonlandırma | `NSRunningApplication`; onay ister, önce kibarca kapatır, yalnızca kullanıcının kendi uygulamaları | 4 |

Public API'si olmayanlar (Bluetooth gücü, Night Shift, Odak, parlaklık seviyesi)
için Sistem Ayarları'nın sayfası açılır. Dock'a dokunmak izin verilmeyenler
arasındadır ve yapılmaz.

## macOS izinleri

Hepsi isteğe bağlıdır. İzin verilmezse yalnızca o özellik gri görünür ve nedenini
söyler. Bugün uygulama hiçbir izin istemiyor.

| İzin | Hangi özellik | Faz |
|---|---|---|
| Erişilebilirlik | ses tuşlarını yakalayıp seviyeyi adada gösterme | 4 |
| Otomasyon | Music ve Spotify'da çalanı sorma; karanlık mod | 4 |
| Tam Disk Erişimi | Bildirim Merkezi'ni okuma | 4 |
| Konum | Wi-Fi ağ adları (macOS bunları konum sayar) | 4 |
| Bluetooth | aygıt listesi | 4 |
| Ekran Kaydı | ekran görüntüsü | 5 |

## Bugün uygulamanın kendi klasörü dışında okudukları

Yazmıyor, yalnızca okuyor:

- Ekranların ölçüleri (çentik, menü çubuğu yüksekliği).
- Ekrandaki pencerelerin **boyutu ve katmanı**: bir uygulamanın tam ekran olup
  olmadığını anlamak için. Pencere adı ve içeriği okunmaz; bu yüzden Ekran Kaydı
  izni gerekmez.
- Ada açıkken, başka bir yere tıklandığı bilgisi (adayı kapatmak için). Nereye
  ya da neye tıklandığı kullanılmaz; tuş vuruşları dinlenmez.
- Mac'in vurgu rengi ve tercih edilen diller.

## Ağ

**Bugün uygulama hiçbir ağ bağlantısı kurmuyor;** kodda ağ çağrısı yok.

Planlananların tamamı (her biri kullanıcının açtığı bir özellik içindir, çerez
ve önbellek tutulmaz):

| Uç nokta | Özellik | Faz |
|---|---|---|
| Open-Meteo | hava durumu | 3 |
| LRCLIB | eşzamanlı şarkı sözleri (varsayılan kapalı) | 3 |
| Bing, Wallhaven, Picsum | duvar kağıtları | 3 |
| Kullanıcının eklediği ICS adresleri | takvimler | 3 |
| Güncelleme beslemesi | yalnızca adres verildiyse ve "Look for updates" açıksa | 6 |

Listeye yeni bir uç nokta eklemek README'deki "What goes online" tablosuna ve
[PRIVACY.md](PRIVACY.md) dosyasına satır eklemeyi gerektirir.

## Uçtan uca denetim soketi

Testler uygulamayı yerel bir Unix soketi üzerinden sürer
(`Sources/ConduKit/App/ControlServer.swift`).

- Soket **yalnızca** uygulama `--e2e <yol>` ile başlatıldığında açılır. Normal
  başlatmada böyle bir kanal yoktur; ağ portu hiçbir durumda açılmaz.
- Soketin yolu `FileGate`'in izin verdiği bir yerde olmalıdır; değilse açılmaz.
- Dosya kipi `0600`'dür: yalnızca uygulamayı başlatan kullanıcı bağlanabilir.
- Uygulama kapanırken soket dosyası silinir.
- Komutlar imlecin ve klavyenin yapabildiğini yapar; ek bir yetki vermez.
  Sekmelerin testlere verdiği özet (`debugState`) sayı ve ad içerir, içerik değil.

## Gizli veriler (planlanan)

Takvim bağlantıları ve (kullanıcı açarsa) parola yöneticilerinden gelen pano
kopyaları CryptoKit AES-GCM ile şifrelenecek; anahtar oturum Anahtar Zinciri'nde
duracak. Bugün uygulama böyle bir veri tutmuyor.

## Güncellemeler (planlanan, Faz 6)

- Varsayılan kapalı; besleme adresi (`[update] feed`) boşken hiç çalışmaz.
- Yalnızca projenin anahtarıyla (CryptoKit P-256) imzalanmış güncelleme kabul
  edilir.
- Hiçbir şey kullanıcı tıklamadan kurulmaz.

## Açık bildirme

Yalnızca en güncel sürüm düzeltme alır.

Güvenlik açığı için lütfen herkese açık bir kayıt **açmayın.** Deponun
"Security" sekmesindeki özel güvenlik bildirimi (private advisory) yolunu
kullanın; bu yol kapalıysa, ayrıntı vermeden bir kayıt açıp özel bir kanal
isteyin.

Bildirimde şunlar olsun:

- sorunun ne olduğu ve biriyle ne yapılabileceği,
- gösteren adımlar,
- Condu sürümü, macOS sürümü ve Mac modeli.

Kayıtlara özel hiçbir şey (dosya yolu, ağ adı, pano içeriği) koymayın.

Yukarıdaki kurallardan birinin çiğnendiğini gösteren her bulgu (örneğin
uygulamanın kendi klasörleri dışına yazabildiği bir yol) güvenlik açığı sayılır.
