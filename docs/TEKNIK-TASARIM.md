# Teknik tasarım

Bu belge Condu'nun **bugün kodda olan** tasarımını anlatır: Faz 0–1'in tamamı ve
Faz 2'nin yazılmış üç sekmesi (commit `9c43d83` itibarıyla). Henüz yazılmamış
kısımlar "Planlanan" başlığı altında ayrı durur. Kod değişince bu belge de
değişmelidir.

## 1. Genel bakış

Condu tek süreçli bir AppKit uygulamasıdır. Dock'ta görünmez (`LSUIElement`,
etkinleştirme politikası `.accessory`); ekranın tepesinde bir pencere, menü
çubuğunda bir simge ve istendiğinde bir Ayarlar penceresi gösterir.

| Hedef | İçerik | Bağımlı olduğu |
|---|---|---|
| `ConduCore` | Saf mantık: yerleşim, görünürlük, hareket, ayarlar, TOML, isabet testi, pop-up kuyruğu, tema, i18n, `FileGate`, `Kept` | yalnızca Foundation |
| `ConduKit` | Ada penceresi, `Painter`, sekme altyapısı, Ayarlar penceresi, macOS bağdaştırıcıları, denetim sunucusu | `ConduCore`, AppKit |
| `Condu` | `main.swift`: `ConduApp.main()` | `ConduKit` |

Ayrımın amacı: karar veren her şey `ConduCore`'da, ekransız sınanabilir halde
durur; `ConduKit` bu kararları AppKit'e taşıyan ince katmandır.

`Package.swift`: araç sürümü 5.9, `platforms: [.macOS(.v11)]`, bağımlılık yok.
`ConduKit` ileride gerekecek sistem çerçevelerine şimdiden bağlanır (CoreAudio,
CoreWLAN, IOBluetooth, IOKit, Carbon, ServiceManagement, AVFoundation, PDFKit,
CryptoKit, Security, `sqlite3`); hepsi macOS'in kendi parçasıdır.

## 2. İş parçacığı modeli

- Her şey ana iş parçacığında yaşar: `ConduApp`, `IslandController`, sekmeler,
  çizim, ayar okuma.
- Zamanlayıcılar `Timer`, dosya izleme ve denetim soketi `DispatchSource`
  (kuyruk `.main`) ile yapılır.
- Yavaş iş (ağ, disk taraması, AppleScript) arka `DispatchQueue`'da yapılacak ve
  sonucu ana kuyruğa dönecek. `PanelHost.redraw()`, `show(_:)` ve `liveChanged()`
  her iş parçacığından çağrılabilir; kendileri ana kuyruğa geçer.
- `async/await` kullanılmaz: Swift eşzamanlılık kütüphanesi macOS 11'de yoktur ve
  pakete gömülmesi gerekir. `check-compat.sh` ikilinin ona bağlanmadığını denetler.
- `FileGate` ve `I18n` kilitlidir (`NSLock`); arka iş parçacığından kullanılabilir.

Plandaki `AppEvent` türü (kaynaktaki gibi tek bir olay kuyruğu) kodda yok; şimdiye
kadar gereken her şey doğrudan geri çağrılarla çözüldü.

## 3. Başlangıç akışı

`ConduApp.main()` (`Sources/ConduKit/App/ConduApp.swift`):

1. `LaunchOptions.parse`: `--data-dir <klasör>`, `--settings`, `--version`,
   `--help`, `--e2e <soket>`. Bilinmeyen argümanda yardım yazılır, çıkış kodu 2.
   macOS'in kendi eklediği argümanlar (`-NS…`, `-psn…`, `-Apple…`) yok sayılır.
2. **Tek kopya:** `--data-dir` ve `--e2e` verilmemişse ve aynı paket kimliğiyle
   başka bir kopya çalışıyorsa, ona "Ayarlar'ı aç" dağıtık bildirimi gönderilir ve
   yeni kopya çıkar.
3. Veri klasörü belirlenir; `FileGate.canHoldData` kabul etmezse çıkılır.
   `FileGate.open(dataDir:)` kapıyı kurar; veri ve geçici klasör oluşturulur.
4. `ConfigStore` `config.toml`'u okur (yoksa yorumlardan oluşan bir başlangıç
   dosyası yazar). `I18nLoader` dili seçer. `PanelRegistry.registerAll()`.
5. `IslandController` ve `SettingsController` kurulur; `store.onChange` ikisini ve
   menü çubuğu simgesini günceller. `store.watch()`, `island.start()`.
6. `AppServices.start` (uygulama genelindeki hizmetler; bugün boş).
7. `--e2e` verildiyse `ControlServer` açılır. `--settings` verildiyse Ayarlar.

Çıkışta: `atExit` kapanışları, `island.shutdown()`, `store.stop()`,
`control.stop()`.

## 4. Ada penceresi

`IslandWindow` (`Island/IslandCanvas.swift`) bir `NSPanel`'dir:

- `[.borderless, .nonactivatingPanel]`: uygulamayı öne getirmez.
- Düzey `statusBar + 1`: menü çubuğunun üstünde.
- `[.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]`.
- Saydam, gölgesiz, taşınamaz. `becomesKeyOnlyIfNeeded`: klavyeyi yalnızca içindeki
  bir metin alanı isteyince alır.

İçinde iki görünüm vardır: cam zemin için `NSVisualEffectView` ve her şeyi çizen
tek `IslandCanvas`. Cam yalnızca tema `glass` ise görünür; gövdeye (omuzlar
hariç) oturtulur ve köşeleri katman maskesiyle yuvarlanır.

Pencere adanın o anki dikdörtgeni kadardır. Hareket sırasında eski ve yeni
dikdörtgenin birleşimine büyür, hareket bitince (`settle`) yeniden küçülür. İnce
çizgi halinde pencere çizilenden biraz büyüktür (`catchZone`: en az 120×6), yoksa
imleçle yakalamak zor olurdu.

## 5. Yerleşim

### Ekranı ölçmek

`Screens.info(_:)` (`System/Screens.swift`) bir `NSScreen`'i `ScreenInfo`'ya
çevirir:

- **Çentik:** macOS 12+'da `safeAreaInsets.top > 0` ise ve
  `auxiliaryTopLeftArea` ile `auxiliaryTopRightArea` varsa, çentik bu iki alanın
  arasında kalan yerdir; yüksekliği `safeAreaInsets.top`. macOS 11'de bu API'ler
  yoktur; orada çentikli Mac de yoktur, ekran çentiksiz sayılır.
- **Menü çubuğu yüksekliği:** `frame.maxY − visibleFrame.maxY`.
- Ölçek, yerleşik ekran mı, ana ekran mı.

Hiçbir yerde model adı ya da model tablosu yoktur. Yeni çıkan bir Mac, ekranı ne
bildiriyorsa ona göre yerleşir.

### Hangi ekran

`Placement.pickScreen`: `general.follow` değeri `follow` ise imlecin olduğu
ekran, `primary` ise ana ekran, `fixed` ise `general.fixed_screen` ile adı verilen
ekran (yoksa ana ekran). Birden çok ekran varken ve `follow` seçiliyken, ada
kapalıyken 0,6 saniyede bir imlecin hangi ekranda olduğuna bakılır; tek ekranda bu
zamanlayıcı hiç kurulmaz. Ekran düzeni, etkin Space ve öndeki uygulama değişince
0,35 sn beklenip yeniden yerleşilir.

### Boyutlar

`Placement.size` her `SizeClass` için genişlik ve yükseklik verir. "Asılı" ada
(`shape = auto` ya da `hanging`) üst kenara yapışıktır ve iki yanında 12
noktalık kavisli "omuz" vardır; "yüzen" ada (`floating`) menü çubuğunun altında,
`top_offset` kadar aşağıda durur ve omuzsuzdur.

| Boyut | Çentikli (asılı) | Çentiksiz |
|---|---|---|
| `slim` (ince çizgi) | çentiğin kendisi | `slim_w` × `slim_h` (2–12 arası) |
| `idle` (saat) | çentik + 2×62 + omuzlar; çentik yüksekliği | en fazla 148 + omuzlar; en fazla 30 yüksek |
| `collapsed` (boş hap) | çentik + 2×40 + omuzlar | `collapsed_w` × kapalı yükseklik |
| `music` | çentik + 2×(40+75) + omuzlar | `collapsed_w` + 150 |
| `level` (seviye pop-up'ı) | çentik + 2×92 + omuzlar | 230 + omuzlar × en az 38 |
| `popup` (ileti) | en az 380 + omuzlar; çentik + 60 yüksek | 380 + omuzlar × 60 |
| `expanded` (açık) | en az 520 genişlik; çentik + `expanded_h` | en az 520 × `expanded_h` |

- Kapalı yükseklik: çentikte çentiğin yüksekliği; çentiksizde menü çubuğununki
  (en fazla 40); menü çubuğu gizliyse `collapsed_h` (en fazla 30); yüzen adada
  `collapsed_h`.
- Hiçbir boyut ekrandan taşmaz: genişlik en fazla ekran − 16, sol kenar ekran
  içinde kalacak şekilde kırpılır. Ada çentiğin ortasına, çentik yoksa ekranın
  ortasına hizalanır.
- `IslandLayout` ayrıca şunları verir: `leftEar` ve `rightEar` (çentiğin iki
  yanındaki ya da hapın iki yarısındaki yer), `topInset` (açık adada çentiğin
  kapladığı, çizilmeyen yükseklik), `content` (sekmenin çizebileceği alan).
- Ölçülen örnek, MacBook Air M2 (ekran 1470×956, çentik 179×32): kapalı hap
  `(594, 0, 283, 32)`, açık ada `(455, 0, 560, 292)`, içerik alanı 536×260.
  `PlacementTests.theMeasuredMacBookAirM2IsPlacedExactly` bunu sabitler.

## 6. Görünürlük ve imleç

`PresenceRules` (`ConduCore/Presence.swift`):

- `presence`: duraklatılmışsa ya da (tam ekran ve `hide_in_fullscreen`) ise
  `hidden`, değilse `normal`. Gizliyken pencere ekrandan kaldırılır.
- `restSize`: kapalı adanın boyutu. Canlı bir şey yoksa `idle` ayarına göre
  `slim` (line, hidden), `idle` (clock) ya da `collapsed` (pill). Canlı bir şey
  (müzik) varsa `music_line` → `slim`, `music_title` → `music`, yoksa `collapsed`.
- `unseen`: `idle = "hidden"` iken hiçbir şey çizilmez, ama pencere ince çizginin
  yerinde durur; oraya gelen imleç adayı açar.

Tam ekran denetimi (`Screens.isFullscreen`): ekrandaki pencereler
`CGWindowListCopyWindowInfo` ile listelenir; o ekranda menü çubuğu penceresi yoksa
ve ekranı kaplayan sıfırıncı katmanda bir pencere varsa tam ekrandır. Yalnızca
sınırlar, katman ve sahibin süreç numarası okunur; pencere adı okunmaz, bu yüzden
Ekran Kaydı izni gerekmez.

İmleç bir `NSTrackingArea` ile izlenir (`mouseEntered/Exited/Moved`); kapalıyken
imleç yoklanmaz. `HoverDwell` imlecin `hover_delay_ms` (varsayılan 250) kadar
durmasını bekler. Ada kapandıktan sonra imleç hâlâ üzerindeyse, bir kez dışarı
çıkmadan yeniden açılmaz. İmleç çıkınca `collapse_delay_ms` (varsayılan 350) sonra
kapanır; bir metin alanı klavyedeyse, dosya sürükleniyorsa ya da sekme
`holdsOpen` diyorsa açık kalır. Ada açıkken başka yere yapılan tıklama (genel
fare olayı izleyicisi) onu hemen kapatır; izleyici yalnızca ada açıkken kuruludur.

## 7. Hareket

- `Spring` (`ConduCore/Motion.swift`): sönümlü yay; sertlik 320, sönüm 0,82.
  Uzun adımlar 1/240 sn'lik parçalara bölünür, böylece takılan bir kare yayı
  savurmaz.
- `ShapeAnim`: x, y, genişlik, yükseklik, köşe yarıçapı ve omuz için altı yay.
- Kare zamanlayıcısı 60 Hz'dir ve yalnızca bir şey hareket ederken çalışır; her
  şey durunca iptal edilir. Durağan adada kare zamanlayıcısı çalışmaz; saat
  gösterilirken yalnızca dakika değişince yeniden çizilir.
- İçerik, ada boyutuna ulaştıkça belirir (opaklık ilerlemenin karesi).
- `Scroll`: tekerleğin istediği yere süzülen, sınırlarında duran kaydırma konumu.
- `Now`: her şeyin zamanı okuduğu yer. E2E testleri `Now.offset` ile saati ileri
  sarar; bu yüzden kodda `Date()` yerine `Now.date` kullanılır.

## 8. Çizim: `Painter`, isabet bölgeleri, metin alanları

`IslandCanvas.draw` → `IslandController.draw`: adanın şekli (`IslandShape.path`)
tema rengiyle doldurulur, içerik o şekle kırpılır, sonra `drawContent` boyuta göre
açık adayı, pop-up'ı ya da kapalı adayı çizer.

`Painter` (`UI/Painter.swift`) Core Graphics ve Core Text üzerinde küçük bir araç
takımıdır. Koordinatlar nokta cinsindendir, başlangıç sol üsttedir.

- Şekiller: `fill`, `stroke`, `line`, `polyline`, `circle`, `ring`, `clip`.
- Metin: `text` (dikey ortalar, sığmayanı "…" ile keser), `measure`.
- Resim: `symbol` (SF Symbols; verilen adlardan bu macOS'te olan ilki; hiçbiri
  yoksa küçük bir nokta), `image`.
- Denetimler: `button`, `iconButton`, `chip`, `toggle`, `slider`, `progress`,
  `card`, `divider`, `empty`, `scroll`, `field`.

Çizim üç yan ürün verir:

1. **`HitMap`:** `p.hit(rect, action)` ile kaydedilen tıklanabilir bölgeler.
   Tıklama en son çizilenden başlayarak eşleştirilir. Kayan listenin dışında
   kalan bölgeler kırpılır. E2E testleri aynı bölgelere adıyla basar; yani testin
   geçtiği yol gerçek tıklamanın yoludur.
2. **`FieldRequest` listesi:** `p.field(...)` ile istenen metin alanları.
   Görünüm çizimden sonra oraya gerçek `NSTextField` (tek satır) ya da
   `NSTextView` (çok satır) yerleştirir; klavye, seçim ve geri alma macOS'ten
   gelir. Pencere açmadan çizilen görselde alan metin olarak çizilir.
3. **Taşma kaydı:** `bounds` verildiyse, onun dışına taşan her metin ve alan
   `overflow` listesine yazılır; çizim testleri bu liste boş değilse düşer.

`Painter.picture` aynı kodu pencere olmadan bir bit eşleme çizer; çizim testleri,
E2E'nin `shot` komutu ve ileride README görselleri bunu kullanır.

Sekme satırı (`Tabs.draw`): 34 nokta yüksek, sekme başına en fazla 34 genişlik;
çok sekme varsa genişliği paylaşırlar. Satırın üzerinde tekerlek sekmeler
arasında gezer.

## 9. Pop-up kuyruğu

`PopupQueue` (`ConduCore/Popups.swift`) saf bir durum makinesidir; saati çağıran
söyler.

- Üç tür: `level` (simge + çubuk), `word` (simge + tek sözcük), `message` (simge,
  başlık, alt satır).
- Aynı anda bir pop-up gösterilir. Aynı `key`'i taşıyan yenisi eskisinin yerine
  geçer ve süresi baştan başlar (ses seviyesinin her adımı).
- Ada açık, gizli ya da duraklatılmışken gelen pop-up atılır; `canWait` olanı
  kuyruğa girer (en fazla 8) ve ada boşalınca gösterilir.
- Bekleyebilen bir pop-up (hatırlatıcı) bekleyemeyen biri (ses) tarafından
  itilmez.
- Süre `popups.duration_ms` (varsayılan 1500); ileti türü bunun üç katı kalır.
- Tıklanan pop-up hemen kalkar; `action` taşıyorsa o yapılır (örneğin
  `tab:calendar` o sekmeyi açar).

Bugün pop-up'ı yalnızca testler tetikler; sistem kaynakları Faz 4'te gelir.

## 10. Ayarlar: `config.toml`

- **`TOML.swift`:** `config.toml`'un kullandığı alt küme için okuyucu: tablolar,
  tablo dizileri, dizeler, sayılar, mantıksal değerler, diziler. Tarih ve satır
  içi tablo yok. Hata satır numarasıyla bildirilir.
- **`Config.parse`:** her anahtar isteğe bağlıdır. Bilinmeyen anahtar, yanlış
  tür ve aralık dışı değer `ConfigProblem` olarak toplanır; o anahtar için
  varsayılan (ya da aralığa çekilmiş değer) kullanılır. Dosya hiç okunamıyorsa
  tümü varsayılandır. Sorunlar Ayarlar'ın "Data & about" sayfasında gösterilir.
- **`ConfigStore`:** dosyayı açılışta okur ve veri klasörünü
  `DispatchSource` ile izler (dosyayı değil: düzenleyiciler yeni dosya yazıp
  eskisinin üstüne taşır). Değişiklik 0,2 sn bekletilip okunur; gerçekten bir şey
  değiştiyse `onChange` çağrılır.
- **`ConfigEdit.set/remove`:** metinde tek bir `anahtar = değer` satırını
  değiştirir, ekler ya da siler. Yorumlar, sıra, satır sonu biçimi ve değerin
  ardındaki yorum (`# koyu olsun`) korunur. Eksik tablo dosyanın sonuna eklenir.
- **Güvenlik ağı:** `ConfigStore.set`, yeni metni önce ayrıştırır; sorun sayısı
  artıyorsa dosyaya yazmaz.
- **Sekme listesi:** `panels` sırayı ve hangi sekmelerin açık olduğunu tutar.
  Sonradan eklenecek sekmeler `laterPanels` ve `panels_version` ile eski listelere
  bir kez eklenir.

Tablolar: üst düzey (`theme`, `panels`, `panels_version`), `[general]`,
`[island]`, `[popups]`, `[music]`, `[ai]`, `[calendar]`, `[clipboard]`,
`[notifications]`, `[taskmgr]`, `[widgets]`, `[wallpapers]`, `[search]`,
`[screenshots]`, `[update]`, `[themes.<ad>]`. Bugün etkisi olanlar: `theme`,
`panels`, `[general]` içinden `language`, `show_menu_icon`, `follow`,
`fixed_screen` ve `system_accent`, `[island]`, `[themes]` ve
`popups.duration_ms`. Diğerleri okunur ve doğrulanır ama kullanan özellik henüz
yoktur.

## 11. Temalar

`Theme`: zemin türü (`glass`/`solid`), ton rengi, metin, alt metin, vurgu.
Yerleşik takımlar: wallpaper, glass, mono, black, graphite, light, ocean, forest,
sunset, rose, violet. `theme = "auto"` çentikli asılı adada `black` (ada ile
çentik tek parça görünür), diğer durumlarda `glass` seçer.

- `[themes.<ad>]` ile kullanıcı kendi takımını tanımlar.
- `island.opacity` (20–100) herhangi bir takımı o kadar opak yapar; 100 düz
  renktir.
- `general.system_accent` açıksa ve takımın kendi vurgusu yoksa Mac'in vurgu rengi
  kullanılır; renk değişince ada yeniden çizilir.
- Açık renkli takımda cam ve pencere görünümü `aqua`, koyuda `darkAqua` olur.
- `Theme.fromPicture` bir resmin ana renginden koyu bir takım üretir; onu
  besleyecek masaüstü resmi örnekleyicisi henüz yazılmadı
  (`IslandController.setWallpaperTheme` çağrılmıyor), bu yüzden "wallpaper" bugün
  `glass` ile aynıdır.

## 12. `FileGate`, `Kept`, `Log`

- **`FileGate`** uygulamanın yazdığı, taşıdığı ve sildiği her dosyanın geçtiği tek
  kapıdır. Kabul ve ret listesi ile gerekçesi [SECURITY.md](../SECURITY.md) ve
  [ADR 0004](adr/0004-sandbox-yerine-filegate.md) içindedir. Yollar bağlantılar
  izlenerek çözülür (henüz var olmayan son parçalar dahil).
- **`Kept<T>`** veri klasöründeki küçük bir JSON dosyasıdır: `load(fallback)`,
  `save`, `delete`. Yazma atomiktir. Çözülemeyen dosya `.bad` uzantısıyla kenara
  alınır ve varsayılan döner; kullanıcının verisi sessizce silinmez. Bugünkü
  dosyalar: `state.json` (son açık sekme), `notes.json`, `todos.json`,
  `reminders.json`.
- **`Log.debug`** dosyaya yazmaz. `CONDU_LOG` verilmişse stderr'e yazar. İçine
  kullanıcıya ait içerik konmaz.

## 13. Çeviri

`I18n` (`ConduCore/I18n.swift`): anahtar İngilizce metindir. `tr("…")` geçerli
dildeki karşılığı, yoksa anahtarın kendisini verir; `trf("{} items", n)`
yer tutucuları doldurur (`{}` sırayla, `{0}` `{1}` konumla).

Dil `general.language` ile seçilir; `system` ise Mac'in tercih listesinden
eşleştirilir (`Lang.matching`; örneğin `zh-Hans-CN` → `zh-CN`, `pt-PT` → `pt-BR`).
Dosyalar `Resources/lang/<kod>.txt`; pakette `Contents/Resources/lang`.
Geliştirme ve test sırasında depodaki `Resources` klasörü kullanılır
(`AppResources.folder`). Dil, ayar değişince yeniden başlatmadan değişir.

## 14. Ayarlar penceresi

`SettingsModel` (`ConduCore`) saf veridir: sayfalar, satırlar, her satırın bağlı
olduğu tablo ve anahtar, denetim türü (anahtar, seçim, kaydırıcı, metin, düğme,
bilgi). `SettingsController` (`ConduKit`) bunu olağan bir Mac penceresine dizer:
solda sayfa listesi, sağda satırlar.

- "Uygula" düğmesi yoktur: her değişiklik `ConfigStore.set` ile hemen dosyaya
  yazılır; ada zaten dosyayı izlediği için kendiliğinden uyar.
- Sekme anahtarları `panels` listesini yeniden yazar; sekme, olağan sırasındaki
  yerine eklenir.
- Dosyada karşılığı olmayan satırlar (`action` tablosu) uygulamaya iletilir:
  veri klasörünü Finder'da göstermek, `config.toml`'u açmak, Sistem Ayarları'nın
  bir sayfasını açmak.
- "Start when I log in" hem dosyaya yazılır hem `LoginItem.set` ile macOS'e
  bildirilir; macOS reddederse anahtar geri döner.

Sayfalar: General, Appearance, Tabs, Popups, Music, Calendar, Clipboard, Search,
Widgets, Notifications, Data & about.

## 15. Menü çubuğu simgesi

`NSStatusItem`; menüsü her açılışta kurulur: Settings…, Pause the island / Show
the island again, Restart Condu, Quit Condu. `general.show_menu_icon` kapalıysa
simge kaldırılır; o zaman Ayarlar'a uygulamayı yeniden açarak ulaşılır
(`applicationShouldHandleReopen` ve tek kopya bildirimi).

## 16. Denetim sunucusu (yalnızca `--e2e`)

`ControlServer` (`App/ControlServer.swift`) bir Unix alan soketidir: her satır bir
JSON komutu, her yanıt bir satır JSON. Yalnızca `--e2e <yol>` ile açılır; yol
`FileGate`'in kabul ettiği bir yerde olmalıdır; dosya kipi `0600`'dür.

| Komut | Ne yapar |
|---|---|
| `ping`, `state` | sürüm; adanın durumu (açık mı, boyut, sekme, dikdörtgenler, tema, ekran ölçüleri, isabet bölgeleri, alanlar, dil) |
| `hover`, `open`, `close`, `finish` | imleci içeri/dışarı say; sekme aç; kapat; animasyonu bitir |
| `click`, `press` | adı verilen isabet bölgesine bas (press: sürükleyerek) |
| `type`, `key`, `scroll`, `drop` | alana yaz; tuş; tekerlek; dosya bırak |
| `shot` | adanın görselini PNG olarak yaz (yol `FileGate`'ten geçer) |
| `popup`, `clock`, `fullscreen`, `pause` | pop-up göster; saati ileri sar; tam ekran say; duraklat |
| `setting`, `settings`, `config` | bir ayarı pencerenin yaptığı gibi yaz; pencereyi aç/kapat; geçerli değerler ve sorunlar |
| `panel`, `opened`, `service`, `quit` | sekmenin özeti (`debugState`); açılmak istenen bağlantılar; uygulama hizmetleri; çık |

Komutlar yeni bir yol açmaz: tıklama, çizilen bölgeler arasında aranır ve gerçek
tıklamanın gittiği `pressed` fonksiyonuna gider; metin gerçek alana yazılır.
Test kipinde `host.open(url)` bağlantıyı açmak yerine kaydeder.

## 17. Sekme yaşam döngüsü

`Panel` (`Panels/Panel.swift`) taban sınıftır; `PanelHost` sekmenin adadan
isteyebildikleridir (ayarlar, kapı, tema, hizmetler, yeniden çiz, kapat, pop-up,
bağlantı aç, ayar yaz, sekme değiştir, alana odaklan).

| Çağrı | Ne zaman |
|---|---|
| `start()` / `stop()` | sekme açık konuma getirildiğinde / kapatıldığında ya da uygulama çıkarken. Ada kapalıyken de sürecek işler burada |
| `opened()` / `closed()` | sekme adada görünür olduğunda / görünmez olduğunda. Sekmenin maliyetli işi yalnızca bu arada çalışır |
| `draw(p, r)` | her çizimde |
| `press` → `act` | sekmenin çizdiği bir bölgeye basıldığında |
| `fieldChanged` / `fieldCommitted` | metin alanı değişince / Enter'da |
| `key`, `scrolled` | tuş, tekerlek |
| `accepts` / `dropped`, `dragItems` / `dragEnded` | dosya bırakma ve dışarı sürükleme |
| `isLive` / `drawClosed`, `badge`, `holdsOpen` | kapalı adada gösterim, sayaç, açık tutma |
| `configChanged()` | ayarlar değişince |
| `debugState()` | E2E için özet: sayılar ve adlar, içerik değil |

`PanelFactory.makers` sekme kimliğinden sınıfa gider; kayıt
`PanelRegistry.registerAll()` içindedir. Kaydı olmayan sekme `ComingPanel` olur.
Commit `9c43d83` itibarıyla kayıtlı sekmeler: `notes`, `todo`, `calendar`
(çalışma kopyasında `ai`, `search`, `shelf`, `clipboard`, `widgets` de
ekleniyor; bu belge onları henüz anlatmaz). `Services` bağdaştırıcıların tutulduğu sözlüktür:
`get(anahtar) { gerçeği kur }`; testler önceden sahtesini koyar.

## 18. Yazılmış sekmeler (Faz 2, faz henüz kapanmadı)

### Zaman modeli

Takvimdeki bütün zamanlar "1970'ten beri yerel saatin dakikaları"dır
(`WallClock`, `ConduCore/Calendar/Dates.swift`): duvardaki saatin gösterdiği
değer. 18:00'e kurulan hatırlatıcı, saat dilimi ne yaparsa yapsın 18:00'de kalır.
`Day` ve `Month` saf Gregoryen hesap yapar (gün numarası, hafta günü, altı
haftalık ay ızgarası). Gün ve ay adları `DateText` ile, uygulamanın konuştuğu
dile göre Foundation'dan alınır; 12/24 saat biçimi Mac'in bölge ayarından.

### Notlar

`NotesPanel` + `Notes` (`ConduCore/NotesTodos.swift`). Solda liste (başlık notun
ilk dolu satırıdır), sağda çok satırlı metin alanı. Yazılan, son tuştan 0,5 sn
sonra kaydedilir (`Debounce`); sekme kapanırken ve uygulama çıkarken bekleyen
hemen yazılır. Boş not dosyaya girmez ve aynı anda yalnızca bir boş not olur.
Üzerinde yazılan not listenin başına geçer. Sınırlar: 100 not, not başına 20 000
karakter.

### Todo

`TodoPanel` + `Todos`. Üstte yazma satırı, altında kayan liste. Satırdaki gün ya
da saat `ReminderWords` ile okunur ve görevin tarihi olur; yazarken anlaşılan
tarih satırın sağında etiket olarak görünür. Okunamayan ya da geçmiş bir zaman
sözcükleri olduğu gibi bırakır, tarihsiz. Sıra: açık görevler önce (tarihliler
zamanına göre, sonra en yeniler), bitenler sonda ve "N done" altında katlı.
Sınırlar: 300 görev, görev başına 300 karakter.

### Takvim ve hatırlatıcılar

`CalendarPanel` + `ReminderWords` + `ReminderList`.

- **Cümle okuma** (`Calendar/Words.swift`): kaynak projenin `calendar/words.rs`
  dosyasından kural kural taşındı; aynı cümle aynı anlama gelir. Yalnızca
  İngilizce sözcükleri tanır ("6pm", "tomorrow 9:30", "friday", "in 10 min",
  "tonight"…). Zaman yoksa ya da geçmişse nedenini söyler (`noTime`, `past`) ve
  sekme bunu satırın altında gösterir. Gün adı verilmemişse takvimde seçili gün
  geçerlidir.
- **Liste** (`Calendar/Reminders.swift`): zamana göre sıralı, en fazla 200.
  `takeDue` zamanı gelenleri bir kez verir ve "söylendi" diye işaretler;
  söylenenler takvimde bir hafta daha kalır, sonra düşer.
- **Bekleme:** sekme `start()` içinde yalnızca sıradaki hatırlatıcı için tek bir
  zamanlayıcı kurar; ne kadar uzakta olursa olsun başka yoklama yoktur. Sistem
  saati ya da saat dilimi değişince, Mac uykudan uyanınca ve testler saati ileri
  sarınca yeniden bakılır. Hatırlatıcı yoksa zamanlayıcı da yoktur.
- **Söyleme:** zamanı gelen, `canWait` olan bir ileti pop-up'ı olarak gösterilir;
  ada açıksa kapanınca gösterilir. Tıklanınca Takvim sekmesi açılır. Uygulama
  kapalıyken kaçırılan, bir sonraki açılışta "Was due …" notuyla söylenir.
  Söylenmiş ama görülmemiş hatırlatıcılar kapalı adada sayaç (`badge`) olur;
  sekme açılınca sıfırlanır.
- **Ay görünümü:** haftanın ilk günü `calendar.first_weekday` ayarından ya da
  bölgeden; hatırlatıcısı olan günlerin altında nokta. Yazma satırı boşken ok
  tuşları günler arasında gezer.
- Bağlantıyla takip edilen takvimler için sekmede yer hazır (`entries`,
  `entryDays`, `onOpen`), ama onları dolduran kısım Faz 3'tedir.

## 19. Planlanan bağdaştırıcılar

Hiçbiri henüz yazılmadı. Her biri bir protokolün arkasında duracak ve
`host.services` üzerinden alınacak. Hepsi public API'dir.

| Özellik | macOS tarafı | Faz |
|---|---|---|
| Arama | `NSMetadataQuery` (dosyalar), uygulama klasörleri, Sistem Ayarları sayfa adresleri | 2 |
| Genel kısayollar | Carbon `RegisterEventHotKey` | 2 |
| Pano | `NSPasteboard.changeCount` (tek yoklama; macOS değişiklik bildirimi vermez) | 2 |
| Sürücüler | bağlı birimlerin `URLResourceValues` değerleri; Finder'da açma | 2 |
| Şifreleme | CryptoKit AES-GCM; anahtar Anahtar Zinciri'nde (Security) | 2–3 |
| Ağ istekleri | çerezsiz, önbelleksiz `URLSession` | 3 |
| Duvar kağıdı | `NSWorkspace.setDesktopImageURL` | 3 |
| Müzik | AppleScript (Music, Spotify) + dağıtık bildirimler | 4 |
| Ses | CoreAudio (seviye, çıkış aygıtı, mikrofon) | 4 |
| Wi-Fi | CoreWLAN (aç/kapa, ağ listesi; adlar için Konum izni) | 4 |
| Bluetooth | IOBluetooth (aygıt listesi, bağla/ayır) | 4 |
| Karanlık mod | System Events'e Apple Event | 4 |
| Ses tuşları | `CGEventTap` (Erişilebilirlik izni) | 4 |
| Görev yöneticisi | `host_statistics`, libproc, `NSRunningApplication` | 4 |
| Ekran süresi | `NSWorkspace.didActivateApplicationNotification` (yoklama yok) | 4 |
| Bildirimler | Bildirim Merkezi veritabanı, SQLite3 ile salt-okunur | 4 |
| Ekran görüntüsü | `/usr/sbin/screencapture`, `Run.swift` üzerinden | 5 |
| Dönüştürme | ImageIO, AVFoundation, PDFKit, `NSAttributedString`; varsa LibreOffice | 5 |
| Güncelleme | CryptoKit P-256 imza doğrulama | 6 |

Süreç başlatan her şey (`screencapture`, `osascript` gerekiyorsa, LibreOffice)
tek dosyadan, `Sources/ConduKit/System/Run.swift` içindeki izin listesinden
geçecek.

Oturum açılışında başlatma bağdaştırıcısı (`System/LoginItem.swift`) yazıldı:
macOS 13+'da `SMAppService.mainApp`, 11–12'de `FileGate` üzerinden yazılan
kullanıcı LaunchAgent'ı. Henüz sınanmadı.

## 20. Uyumluluk stratejisi

Hedef: Apple Silicon'un çalıştırabildiği her macOS (11.0 ve sonrası).

- **Derleyici zorlar.** Dağıtım hedefi 11.0 olduğu için daha yeni bir API
  `#available` olmadan derlenmez. Bugünkü korumalar: çentik ölçümü (12.0),
  `SMAppService` (13.0).
- **`check-compat.sh` doğrular:** ikili yalnızca arm64; `minos` 11.0; private
  framework bağlantısı yok; bağlanan her şey `/System/Library/Frameworks/` ya da
  `/usr/lib/` altında; `libswift_Concurrency` yok.
- **SF Symbols yedekli.** Simge adları liste olarak verilir; bu macOS'te olan
  ilki kullanılır.
- **Yerleşim sabit verilerle sınanır.** `PlacementTests` dört çentikli, altı
  çentiksiz ekran tanımıyla her boyutu denetler. Bunlardan yalnızca MacBook Air
  M2 gerçek ölçümdür; diğerleri mantığı sınar, gerçeği kanıtlamaz.

**Kanıtlanmayan:** uygulama yalnızca MacBook Air M2 (Mac14,2), macOS 26.3.1
üzerinde çalıştırıldı. macOS 11–15'te ve başka modellerde gerçek çalıştırma
yapılmadı; denetim listesi [TEST-PLANI.md](TEST-PLANI.md) içindedir.

## 21. Derleme ve paketleme

`scripts/build-app.sh`:

1. `swift build -c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone`.
2. `build/Condu.app` kurulur: ikili (`strip -x`), sürümü `Version.swift`'ten
   alınmış `Info.plist`, `lang/`, varsa `brands/` ve `AppIcon.icns`.
3. Geçici (ad hoc) imza, hardened runtime, tek yetki: Apple Events.

`.zip` ve `.dmg` paketleme ile bellek/işlemci ölçümü Faz 6'dadır.
