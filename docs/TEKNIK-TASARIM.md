# Teknik tasarım

Bu belge Condu'nun **bugün kodda olan** tasarımını anlatır: Faz 0, 1, 2, 3, 4 ve
5'in tamamı (Faz 5'i kapatan commit itibarıyla; ada kabuğu, on beş sekmenin
hepsi, internetten gelenler, macOS ile konuşan sekmeler ve Araçlar sekmesi).
Henüz yazılmamış kısımlar "Planlanan" başlığı altında ayrı durur. Kod değişince
bu belge de değişmelidir.

Faz 4'ün tasarımı bölüm 20'dedir. Orada anlatılan gerçek bağdaştırıcıların
izin isteyen kısımları yalnızca betikli ikizleriyle sınandı; gerçek macOS'e
karşı çalıştırılmadı (bölüm 20'nin sonu ve [TEST-PLANI.md](TEST-PLANI.md)).

Faz 5'in tasarımı bölüm 21'dedir: Araçlar sekmesi, süreç başlatan tek dosya
(`Run.swift`), `FileGate`'in sonuç teslimi ve dönüştürücü. Karar ve elenen
seçenekler: [ADR 0008](adr/0008-surec-baslatma-ve-sonuc-teslimi.md). Ekran
Kaydı akışı, LibreOffice ve gerçek dünyadaki dosyalar için de yalnızca betikli
ikizler ve testlerin kendi yaptığı dosyalar vardır; gerçeğine karşı
çalıştırılmadı (bölüm 21'in sonu).

## 1. Genel bakış

Condu tek süreçli bir AppKit uygulamasıdır. Dock'ta görünmez (`LSUIElement`,
etkinleştirme politikası `.accessory`); ekranın tepesinde bir pencere, menü
çubuğunda bir simge ve istendiğinde bir Ayarlar penceresi gösterir.

| Hedef | İçerik | Bağımlı olduğu |
|---|---|---|
| `ConduCore` | Saf mantık: yerleşim, görünürlük, hareket, ayarlar, TOML, isabet testi, pop-up kuyruğu, tema, i18n, `FileGate`, `Kept`; takvim ve cümle okuma, not ve görev kuralları, hesap, arama sıralaması, raf, pano deposu, sayaç; takvim dosyası okuma, tekrar kuralları, saat dilimleri, ağ kuralları, hava durumu, duvar kağıdı kuralları, şarkı sözleri; müzik mantığı ve AppleScript metinleri, Hızlı Kontroller mantığı ve pop-up sözcükleri, görev yöneticisi hesapları ve sonlandırma adımları, ekran süresi sayımı, bildirim listesi | yalnızca Foundation |
| `ConduKit` | Ada penceresi, `Painter`, sekme altyapısı, Ayarlar penceresi, macOS ve internet bağdaştırıcıları, denetim sunucusu | `ConduCore`, AppKit |
| `Condu` | `main.swift`: `ConduApp.main()` | `ConduKit` |

Ayrımın amacı: karar veren her şey `ConduCore`'da, ekransız sınanabilir halde
durur; `ConduKit` bu kararları AppKit'e taşıyan ince katmandır.

`Package.swift`: araç sürümü 5.9, `platforms: [.macOS(.v11)]`, bağımlılık yok.
`ConduKit` ileride gerekecek sistem çerçevelerine şimdiden bağlanır (CoreAudio,
CoreWLAN, IOBluetooth, IOKit, Carbon, ServiceManagement, AVFoundation, PDFKit,
CryptoKit, Security, `sqlite3`); hepsi macOS'in kendi parçasıdır. Bunlardan
bugün kullanılanlar: Carbon (genel kısayol), CryptoKit ve Security (mühürleme:
gizli pano kopyaları ve takvim bağlantıları), ServiceManagement (otomatik
başlatma). Faz 3 ile iki sistem çerçevesi daha kullanılır oldu: ağ istekleri
için Foundation'ın `URLSession`'ı ve resim kesmek için ImageIO. Faz 4 ile
kullanılır olanlar: CoreAudio (ses), CoreWLAN (Wi-Fi), CoreLocation (yalnızca
ağ adları için izin sormak), IOBluetooth (aygıtlar), IOKit (pil, disk
sayaçları, ekranı açık tutan şeyler), `sqlite3` (Bildirim Merkezi,
salt-okunur), Core Graphics'in olay dinleyicisi (ses tuşları) ve
Foundation'ın `NSAppleScript`'i. Faz 5 ile kullanılır olanlar: AVFoundation
(ses ve film dönüştürme), PDFKit (PDF okuma ve sayfa çizme), AppKit'in belge
okuyucuları ve yazıcıları (Word, RTF, OpenDocument, düz metin), ImageIO'nun
yazma tarafı ve Foundation'ın `Process`'i; sonuncusu yalnızca
`System/Run.swift` içinde.

## 2. İş parçacığı modeli

- Her şey ana iş parçacığında yaşar: `ConduApp`, `IslandController`, sekmeler,
  çizim, ayar okuma.
- Zamanlayıcılar `Timer`, dosya izleme ve denetim soketi `DispatchSource`
  (kuyruk `.main`) ile yapılır.
- Yavaş iş (ağ, resim okuma ve kesme, disk taraması; Faz 4 ile Mac'in
  ölçülmesi, ağ taraması, Bluetooth bağlama, Bildirim Merkezi'nin okunması)
  arka `DispatchQueue`'da yapılır ve sonucu ana kuyruğa döner. Tek istisna
  AppleScript'tir: `NSAppleScript` ana iş parçacığında çalışmak zorundadır;
  bu yüzden her betiğin içinde kısa bir zaman aşımı vardır (bölüm 20). Faz 3'ten beri bunun
  tek yolu `Work`'tür (bölüm 19): `work.run` arka planda, `work.inTurn` sırayla
  tek tek, `work.main` ana kuyruğa dönüş. `PanelHost.redraw()`, `show(_:)` ve
  `liveChanged()` her iş parçacığından çağrılabilir; kendileri ana kuyruğa
  geçer.
- Ağ isteği ana iş parçacığında yapılamaz: `URLNet` böyle bir isteği reddeder.
  Bağdaştırıcılar (`net`, `work`, `desktop`) ana iş parçacığında alınır ve arka
  plana taşınır; `Services` sözlüğü kilitli değildir.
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
   menü çubuğu simgesini günceller. `store.watch()`, `island.start()`. Ada,
   bağdaştırıcılarını `AppServices.adapters(options)`'tan alır: olağan
   başlatmada boş bir `Services` (gerçekleri ilk istendiğinde kurulur),
   `--e2e` ile başlatmada ağ yerine sahte sunucu ya da `NoNet`, masaüstü yerine
   `MemoryDesktop`, Faz 4'ün bütün bağdaştırıcıları ve Faz 5'in süreç
   başlatıcısı, ekran okuyucusu ve dosya seçicisi yerine betikli olanları
   (bölüm 20 ve 21); dönüştürücü gerçektir.
6. `AppServices.start`: genel kısayolu kaydeder, masaüstü resminden renk
   almayı kurar (Condu'nun "masaüstü değişti" bildirimi, etkin Space değişimi
   ve uyanma dinlenir; yalnızca `theme = "wallpaper"` iken bir şey yapılır) ve
   Mac'ten gelen pop-up'ları başlatır (`SystemPopups`, bölüm 20); ayar
   değişince `AppServices.configChanged` üçünü de yeniden uyarlar.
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
  Canlı olan sekme müzik değilse (bugün: çalışan sayaç) başlığa yer gerekmez;
  kapalı ada `collapsed` boyutunda kalır ve sekmenin `drawClosed` çizimini
  gösterir.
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

**Dosya sürükleme.** Ada penceresi dosya adreslerini kabul eder
(`registerForDraggedTypes([.fileURL])`). Üzerine dosya sürüklenince ada açılır
ve dosyaları alan sekme öne gelir: önce açık sekmeye, sonra sıradaki sekmelere
`accepts(urls)` sorulur (bugün yalnızca Raf evet der). Bırakılınca
`dropped(urls, on:)` çağrılır. Dışarı sürükleme, `p.hit(…, draggable: true)` ile
çizilmiş bir bölgeden başlar; sekme `dragItems` ile ne verileceğini,
`dragOperations` ile kopya mı taşıma mı olduğunu söyler, `dragEnded` sonucu
bildirir.

**Klavye.** Sekme `keyboardField` ile bir alan adı veriyorsa, sekme kendi
tuşuyla açıldığında ya da sekme satırında tıklandığında klavye o alana geçer
(bugün yalnızca Arama). Ada kendiliğinden öne gelmez; klavyeyi yalnızca bir
alan odaklanınca alır.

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

Bugün pop-up'ı hatırlatıcı, takip edilen bir takvimin yaklaşan etkinliği,
biten sayaç, "Copied" ve reddedilen arama kısayolu tetikler; Faz 4 ile Mac'in
kendi değişiklikleri de (ses, mikrofon, şarj aleti, Caps Lock, Wi-Fi,
Bluetooth: `SystemPopups`) ve yeni bildirimler (`NotificationsPanel`).

`word` türünde tek sözcüğe yer vardır ve yalnızca **başlık** çizilir: başlık
durumdur ("Muted", "On", "64%"), gövde neyin durumu olduğunu adlandırır
("Microphone", "Caps Lock") ve çizilmez. Görülmesi gereken, Condu'nun kendi
iletileri (`message` türü ve `canWait`) gösterilirken `IslandController.said`
bildirimi de yayımlanır; Bildirimler sekmesi bunları "Condu" başlığı altında
tutar.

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
`fixed_screen` ve `system_accent`, `[island]`, `[themes]`,
`popups.duration_ms`; Faz 2'nin sekmeleri için `[search]` (`hotkey`, `files`),
`[clipboard]`, `[ai]` ve `calendar.first_weekday`; Faz 3 ile
`calendar.event_reminders`, `[widgets]` içinden `place`, `unit`, `latitude` ve
`longitude`, `[wallpapers]` içinden `daily` ve `section`; Faz 4 ile `[popups]`'ın tamamı
(`volume`, `take_volume_keys`, `mic`, `caps_lock`, `bluetooth`,
`bluetooth_gone`, `wifi`, `power`, `notifications`), `[music]` (`player`,
`lyrics`), `[notifications]` (`system`, `mute`), `[taskmgr]` (`sort`) ve
`[island]` içinden `music_title` ile `music_line`; Faz 5 ile `[screenshots]`'ın
tamamı (`hotkey`, `folder`, `copy`, `sound`). Kalan `[update]` okunur ve
doğrulanır ama kullanan özellik henüz yoktur.

Faz 4'te bir varsayılan değişti: `[notifications] system` artık `false`
(önce `true` idi ve onu okuyan bir şey yoktu). Nedeni bölüm 20'de.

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
- `theme = "wallpaper"` renklerini masaüstünün resminden alır (Faz 3):
  `AppServices.syncWallpaperTheme` resmi arka planda 64×64'e küçültür
  (`PictureTools.pixels`), `WallColours.theme` en çok bulunan renk tonundan
  koyu bir ton ve okunur bir vurgu üretir, `IslandController.setWallpaperTheme`
  bunu uygular. Ayrıntısı bölüm 19'da. Resim okunamıyorsa (ya da henüz
  bakılmadıysa) takım varsayılan görünümdedir.

## 12. `FileGate`, `Kept`, `Log`

- **`FileGate`** uygulamanın yazdığı, taşıdığı ve sildiği her dosyanın geçtiği tek
  kapıdır. Kabul ve ret listesi ile gerekçesi [SECURITY.md](../SECURITY.md) ve
  [ADR 0004](adr/0004-sandbox-yerine-filegate.md) içindedir. Yollar bağlantılar
  izlenerek çözülür (henüz var olmayan son parçalar dahil).
- **`Kept<T>`** veri klasöründeki küçük bir JSON dosyasıdır: `load(fallback)`,
  `save`, `delete`. Yazma atomiktir. Çözülemeyen dosya `.bad` uzantısıyla kenara
  alınır ve varsayılan döner; kullanıcının verisi sessizce silinmez. Bugünkü
  dosyalar: `state.json` (son açık sekme), `notes.json`, `todos.json`,
  `reminders.json`, `search.json`, `shelf.json`, `clipboard.json`, `timer.json`,
  `calendars.json` (takip edilen takvimler; bağlantı mühürlü); Faz 4 ile
  `screentime.json` (uygulama adları, yolları ve milisaniyeler) ve `controls.json`
  (yalnızca `{"bluetooth": true}`).
  `Kept` dışında yazılanlar da `FileGate`'ten geçer: panodaki resimler
  (`clipboard/<parmak izi>.png`), `wallpapers/` klasöründekiler
  (`list-<bölüm>.json`, `kept.json`, `small/<resim>.jpg`,
  `<resim>_<genişlik>x<yükseklik>.jpg`) ve, yalnızca `--data-dir` verildiğinde,
  mühür anahtarı (`seal.key`, `writePrivate` ile `0600`).
- **Kullanıcıya sonuç teslimi (Faz 5).** Kullanıcının klasörüne giden her şey
  (ekran görüntüsü, dönüştürülmüş dosya) önce `workFolder()` ile alınan, geçici
  klasörün altındaki Condu'ya ait bir klasörde yapılır ve oradan yalnızca
  `deliver(_:to:base:ext:create:)` ile teslim edilir. Ayrıntısı bölüm 21'de.
- **`Log.debug`** dosyaya yazmaz. `CONDU_LOG` verilmişse stderr'e yazar. İçine
  kullanıcıya ait içerik konmaz; istenen adres de konmaz (takvim bağlantısı
  gizlidir, takvim günlükte o çalıştırma için verilmiş bir numarayla anılır).
  Bildirimlerin, çalan parçanın, ağ ve aygıt adlarının hiçbiri günlüğe
  yazılmaz.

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
Tools (Faz 5; ekran görüntüsü kısayolu Search sayfasından buraya taşındı,
anahtarı `[screenshots] hotkey` aynı kaldı), Widgets, Notifications, Data &
about.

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
Test kipinde `host.open(url)` bağlantıyı açmak yerine kaydeder; `host.reveal`
("reveal <yol>") ve çalınacak ses ("sound <ad>") de yalnızca kaydedilir ve
`opened` komutuyla okunur. `service` komutu `{"hotkey": "search"}` (Faz 5 ile
`{"hotkey": "screenshot"}`) ile genel kısayolun yaptığı işi çağırır: `--e2e` ile başlayan uygulama gerçek kısayolu
kaydetmez (`AppServices.syncHotkeys`), böylece test kopyası kullanıcının
uygulamalarından tuş almaz. Aynı komut `{"settingsAction": "calendars"}` ile
Ayarlar'daki düğmenin yaptığını yapar ve `{"desktop": …}` ile hatırlanan
masaüstünü okur ya da değiştirir (ne gösteriyor, neler kondu, "macOS kabul
etmedi" durumu). Test kipinde uygulamanın ağı sahte sunucudur (`CONDU_NET`) ya
da hiçtir, masaüstü yalnızca hatırlanır (bölüm 19). E2E ayrıca `CONDU_PASTEBOARD` ile uygulamaya kendi
adlandırılmış panosunu verir; kullanıcının panosu okunmaz ve değişmez.

Faz 4 ile `service` komutu betikli bağdaştırıcılara ne yanıt vereceklerini de
söyler ve onlardan ne istendiğini geri verir (`AppServices.e2e`):

| Anahtar | Ne söylenir | Ne döner |
|---|---|---|
| `usage` | önde hangi uygulama (`front`), neler çalışıyor (`running`), `idleMs`; `say`: `front`, `away`, `back` | `watched` |
| `processes` | uygulamalar (yol, işlemci ms'si, bellek MB'ı; 600 ölçüm üretilir), `endable`, `stubborn` | `quits`, `forced` |
| `notices` | `list` (uygulama, başlık, metin) ya da `problem` (`needsAccess`, `unreadable`); `say` | `reads`, `watched` |
| `music` | çalışan çalarlar (`running`), çaların yanıtı, `notAllowed`, `unasked`, kullanıcının yanıtı (`reply`); `say` ile çaların bildirimi | `sent`, `asked`, `requested`, `surprises`, `watched` |
| `controls` | ses, sessiz, mikrofon, Wi-Fi, ağlar, aygıtlar, çıkışlar, pil, `trusted`, `refusesDark`; `say`: `volume`, `mic`, `wifi`, `bluetooth`, `power`, `key up`, `key down`, `key mute`, `caps on` | `did`, `listening`, `keys`, `took`, gösterilen pop-up |
| `screen` (Faz 5) | `permissionNow` ve `answer` (`allowed`, `unasked`, `refused`; izin şimdi ne ve macOS'in sorusuna ne yanıt verir), `result` (`taken`, `cancelled`, `failed`) | `questions`, `captures` |
| `picker` (Faz 5) | macOS'in dosya penceresinin sıradaki seçimi: `files` (yollar), `folder` (boş dize: vazgeçti) | `asked` |
| `runner` (Faz 5) | hiçbir şey; yalnızca sorulur | `ran`: başlatılması istenen programlar, boş olmalıdır |

Saat ileri sarılınca `ControlServer.clockMoved` yayımlanır; Ekran süresi
sekmesi bunu dinleyip bir bakış daha yapar.

## 17. Sekme yaşam döngüsü

`Panel` (`Panels/Panel.swift`) taban sınıftır; `PanelHost` sekmenin adadan
isteyebildikleridir (ayarlar, kapı, tema, hizmetler, yeniden çiz, kapat, pop-up,
bağlantı aç, Finder'da göster, ayar yaz, sekme değiştir, alana odaklan).

| Çağrı | Ne zaman |
|---|---|
| `start()` / `stop()` | sekme açık konuma getirildiğinde / kapatıldığında ya da uygulama çıkarken. Ada kapalıyken de sürecek işler burada |
| `opened()` / `closed()` | sekme adada görünür olduğunda / görünmez olduğunda. Sekmenin maliyetli işi yalnızca bu arada çalışır |
| `draw(p, r)` | her çizimde |
| `press` → `act` | sekmenin çizdiği bir bölgeye basıldığında |
| `fieldChanged` / `fieldCommitted` | metin alanı değişince / Enter'da |
| `key`, `scrolled` | tuş, tekerlek |
| `accepts` / `dropped`, `dragItems` / `dragOperations` / `dragEnded` | dosya bırakma ve dışarı sürükleme |
| `isLive` / `drawClosed`, `badge`, `holdsOpen` | kapalı adada gösterim, sayaç, açık tutma |
| `keyboardField` | sekme tuşla ya da tıklamayla açılınca klavyeyi alacak alan |
| `configChanged()` | ayarlar değişince |
| `debugState()` | E2E için özet: sayılar ve adlar, içerik değil |

`PanelFactory.makers` sekme kimliğinden sınıfa gider; kayıt
`PanelRegistry.registerAll()` içindedir. Kaydı olmayan sekme `ComingPanel` olur
(bugün böyle bir sekme yoktur; sınıf, ileride eklenecek bir sekme için durur).
Kayıtlı sekmeler (15): `music`, `notes`, `todo`, `calendar`, `ai`, `search`,
`shelf`, `clipboard`, `wallpapers`, `screentime`, `taskmgr`, `notifications`,
`controls`, `tools` (Faz 5), `widgets` (kayıt sırasında `WeatherTile` ona
bağlanır).
Ayarlarda kapatılan sekme durdurulur ve bırakılır (`syncPanels`): `stop()`
çağrılır, zamanlayıcıları ve izleyicileri kalmaz.

`Services` bağdaştırıcıların tutulduğu sözlüktür:
`get(anahtar) { gerçeği kur }`; testler önceden sahtesini koyar. Bugünkü
bağdaştırıcılar:

| Erişim | Protokol → gerçeği | macOS tarafı |
|---|---|---|
| `services.searchSources` | `SearchSources` → `MacSearchSources` | uygulama klasörleri, `NSMetadataQuery`, dosya simgeleri |
| `services.pasteboard` | `Clipboard` → `MacPasteboard` | `NSPasteboard` (genel pano ya da `CONDU_PASTEBOARD`) |
| `services.sealer(gate)` | `Sealer` → `KeychainSeal` | CryptoKit AES-GCM; anahtar Anahtar Zinciri'nde ya da `seal.key` |
| `services.volumes` | `VolumeSource` → `MacVolumes` | bağlı birimlerin kaynak değerleri; `NSWorkspace.unmountAndEjectDevice` |
| `services.chime` | `Chime` | `NSSound` |
| `services.net` | `NetSource` → `URLNet` (testte `NoNet`, `FakeNet`) | çerezsiz, önbelleksiz `URLSession` |
| `services.work` | `Work` (testte `Work.inline`) | `DispatchQueue` |
| `services.desktop` | `Desktop` → `MacDesktop` (testte `MemoryDesktop`) | `NSWorkspace.desktopImageURL`, `setDesktopImageURL` |
| `services.lyrics` | `LyricsSource` | `net` ve `work` üzerinden LRCLIB; Müzik sekmesi çağırır |
| `services.music` | `MusicSource` → `MacMusic` (testte `ScriptedMusic`) | çalarların dağıtık bildirimleri; `NSAppleScript` |
| `services.audio` | `AudioSource` → `MacAudio` | Core Audio: ana ses düzeyi, sessiz, varsayılan çıkış ve giriş, dinleyiciler |
| `services.wifi` | `WifiSource` → `MacWifi` | CoreWLAN: güç, ağ adı, tarama; CoreLocation yalnızca adlar için izin sormak |
| `services.bluetooth` | `BluetoothSource` → `MacBluetooth` | IOBluetooth: eşleşmiş aygıtlar, bağla, ayır, bağlanma/ayrılma bildirimleri |
| `services.power` | `PowerSource` → `MacPower` | I/O Kit güç kaynakları |
| `services.appearance` | `AppearanceSource` → `MacAppearance` | `AppleInterfaceStyle` kullanıcı varsayılanını okur; System Events ile değiştirir |
| `services.keys` | `KeySource` → `MacKeys` | `CGEventTap`; `AXIsProcessTrusted()` |
| `services.processes` | `ProcessSource` → `MacProcesses` (testte `ScriptedProcesses`) | Mach host istatistikleri, libproc, I/O Kit disk sayaçları, `getifaddrs`; `NSRunningApplication` |
| `services.usage` | `UsageSource` → `MacUsage` (testte `ScriptedUsage`) | `NSWorkspace` bildirimleri, öndeki uygulama, boşta süre, güç iddiaları |
| `services.notices` | `NoticeSource` → `MacNotices` (testte `ScriptedNotices`) | SQLite3 ile salt-okunur veritabanı; dosya sistemi izleyicisi |
| `services.runner` | `Runner` → `MacRunner` (testte `ScriptedRunner`) | `Process`; yalnızca `RunTool` listesindeki iki program (bölüm 21) |
| `services.screen` | `ScreenSource` → `MacScreen` (testte `ScriptedScreen`) | `screencapture` (`runner` ile); `CGPreflightScreenCaptureAccess`, `CGRequestScreenCaptureAccess` |
| `services.picker` | `FilePicker` → `MacPicker` (testte `ScriptedPicker`) | `NSOpenPanel` |
| `services.converter(gate)` | `Converter` → `MacConverter` (testte `ScriptedConverter`; `--e2e`'de gerçeği) | ImageIO, AVFoundation, PDFKit, AppKit belge okuyucuları; LibreOffice `runner` ile |

Ses, Wi-Fi, Bluetooth, pil, açık/koyu ve tuşların testteki ikizi tek bir
nesnedir: `ScriptedControls` (`services.scriptControls()` altısını birden
koyar).
Genel kısayollar (`System/Hotkeys.swift`) bir hizmet değil, tek bir paylaşılan
nesnedir ve `AppServices` tarafından yönetilir.

## 18. Sekmeler (Faz 2)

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
- Bağlantıyla takip edilen takvimler Faz 3'te geldi (`CalendarFeeds`, bölüm
  19): etkinlikler seçili günde, takvimin renginde, tüm gün sürenler önce,
  hatırlatıcılarla saate göre karışık çizilir; aydaki bir günün altında en çok
  üç nokta olur (biri hatırlatıcı, sonra takvim başına bir).

### Arama

`SearchPanel` + `SearchRank`, `SearchRecents`, `SettingsPages`
(`ConduCore/SearchLogic.swift`) + `Calc` + `SearchSources`.

- **Kaynaklar.** Uygulamalar, sekme açılınca arka planda uygulama
  klasörlerinden okunur (`/Applications`, `/System/Applications`, bunların
  `Utilities` klasörleri, `/System/Library/CoreServices/Applications`,
  `~/Applications`; bir düzey derine kadar) ve 120 sn bellekte tutulur. Sistem
  Ayarları sayfaları koddaki sabit bir listedir (`SettingsPages.all`); her
  sayfanın macOS 13 ve sonrası için bir, öncesi için bir adresi vardır. Dosyalar
  Mac'in kendi dizininden sorulur (`NSMetadataQuery`, ada göre, ev klasörü
  kapsamı, en yeni önce); `~/Library` altı, uygulama içleri ve gizli yollar
  atılır; en çok 60 yol alınır. Dosya sorgusu en az 2 harf yazılınca, son tuştan
  0,12 sn sonra başlar; yazılan bir hesapsa ya da `[search] files = false` ise
  hiç başlamaz. Yeni soru eskisini iptal eder; sekme kapanınca sorgu durur.
- **Uygulama satırı** (`AppRow`, `apps.json`): kutu boşken kullanıcının
  seçtiği en çok 7 uygulama durur; "Add"/"Edit" listeyi seçme kipine alır
  (tıklama ya da Return ekler, çıkarır). Nokta, sekme açıldığında çalışanı
  gösterir (`UsageSource.running(of:)`; iki yanda da bağlar izlenir, çünkü
  macOS Safari'nin yolunu `/Applications` dışında verir). Sürüklemek sırayı
  değiştirir ve uygulamayı açmaz. O an yerinde olmayan uygulama gösterilmez ama
  unutulmaz. Satırdaki bir uygulama "Opened lately"de yinelenmez. Dock'la ilgisi
  yoktur ([ADR 0003](adr/0003-dock-yok.md)). `[search] apps = false` kapatır.
- **Sıralama** (`SearchRank.score`, küçük olan iyi): adın tamamı 0, adın başı
  10, her sözcüğün bir sözcük başıyla eşleşmesi 20, baş harfler 30, üç ve daha
  çok harfte içinde geçme 50. Uygulama hem macOS'in kullanıcının dilinde
  gösterdiği adla hem dosyasının adıyla aranır. Ayar sayfası İngilizce adı,
  çevirisi ve halk arasındaki adlarıyla aranır. Eşit puanda uygulama önce gelir
  (sayfa +2, dosya +4). Aynı adlı dosyalardan en çok 2'si gösterilir. En çok 14
  sonuç; sonuncusu her zaman "Search the web for …" satırıdır.
- **Hesap** (`Calc`): kurallar kaynak projeninkiyle aynıdır. `+ - * / ^ %`,
  parantez, üs sağdan bağlanır, `x` yalnızca iki sayı arasında çarpıdır. Tek
  başına bir sayı ya da tarih ("12/12/2024") hesap değildir; sonucu olmayan
  hesap (1/0) yanıt vermez. Yanıt ilk satırdır; Return onu panoya koyar.
- **Açma.** Return seçili sonucu açar (`host.open`), ⌘Return dosyayı Finder'da
  gösterir (`host.reveal`); ok tuşları ve Tab seçimi gezdirir. Web satırı
  `https://www.google.com/search?q=…` adresini tarayıcıda açar; Condu'nun
  kendisi ağa çıkmaz. Bir şey açılınca ada kapanır.
- **Son açılanlar** (`search.json`): buradan açılan son 10 şey; hesap yanıtları
  ve web aramaları tutulmaz. Sekme açılırken artık var olmayanlar düşer. Hiçbir
  şey yazılmamışken bu liste gösterilir.
- **Genel kısayol** (`System/Hotkeys.swift`): Carbon `RegisterEventHotKey`; izin
  gerektirmez, uygulama yalnızca kendi bileşimine basıldığını öğrenir.
  `[search] hotkey` ("alt+space" varsayılan) `Hotkeys.parse` ile okunur; en az
  bir değiştirici tuş şarttır; boş değer kısayolu kaldırır. Arama sekmesi
  kapalıysa kısayol kaydedilmez. Bileşimi başka bir uygulama tutuyorsa macOS
  kaydı reddeder; ada bunu bir kez, bekleyebilen bir pop-up ile söyler ("The
  Search key doesn't work"). Ayar değişince kayıt yenilenir.
- `debugState` dosya ve klasör adlarını vermez; yalnızca türünü söyler.

### AI

`AIPanel` + `AILinks`. Koddaki 14 yardımcının (ad, logo, adres) ve kullanıcının
`[[ai.apps]]` ile eklediklerinin kutucukları; en çok 21 (yedişerden üç sıra).
`[ai] show` boşsa hepsi, değilse yalnızca adı geçenler gösterilir. Kullanıcının
kutucuğu bir web adresi (`http(s)://`) ya da var olan bir `.app` yoludur;
açılamayacak olan gösterilmez. Kutucuk yalnızca `host.open` çağırır; sekme
hiçbir şey göndermez ve hiçbir şey saklamaz.

Logolar `Resources/brands/*.svg` dosyalarıdır ve `SVGIcon` ile çizilir
(`UI/SVGIcon.swift`): `NSImage` SVG'yi ancak macOS 13'ten itibaren okuduğu için
küçük bir okuyucu projede yazıldı. Yalnızca bu dosyaların kullandığı kadarını
okur: yollar (yaylar dahil), daire, dikdörtgen, düz renk ya da doğrusal/dairesel
geçiş, dönüşüm, saydamlık. Rengi olmayan (tek renkli) logo temanın yazı rengiyle
çizilir. Okunan logo bellekte tutulur.

### Dosya rafı

`ShelfPanel` + `Shelf` (`ConduCore/ShelfClip.swift`). Adaya bırakılan
dosyaların **yolları** tutulur (`shelf.json`, en çok 60, en yeni önce, aynı yol
iki kez girmez); dosyaların kendisine dokunulmaz. Sekme açılırken artık yerinde
olmayanlar düşer. Tıklama dosyayı Finder'da gösterir. Dışarı sürükleme "Copy"
ya da "Move" kipindedir (kip de dosyada saklanır): Condu yalnızca dosya adresini
verir ve hangi işleme izin verdiğini söyler; kopyalamayı ya da taşımayı
bırakılan uygulama yapar. Taşıma gerçekleştiyse dosya raftan düşer, kopyada
kalır.

### Pano

`ClipboardPanel` + `ClipStore`, `ClipItem` + `Clipboard` (`MacPasteboard`) +
`Sealer` (`KeychainSeal`).

- **İzleme.** macOS pano değişince bildirim vermez; `start()` içinde 0,7 sn'lik
  bir zamanlayıcı `changeCount` sayacına bakar (tolerans 0,3 sn). Zamanlayıcı
  kurulurken sayaç not edilir: o anda panoda olan şey alınmaz.
  `[clipboard] enabled = false` iken zamanlayıcı yoktur ve hiçbir şey alınmaz.
- **Ne alınır.** Sırayla: dosya adresleri (yalnızca yolları), metin (en çok
  100 000 karakter; tek bir bağlantıysa tür "link"), PNG ya da TIFF resim (PNG'ye
  çevrilir, 24 MB'tan büyüğü alınmaz, `max_images_mb = 0` ise hiç alınmaz).
  "Geçici" ya da "kendiliğinden üretilmiş" diye işaretli kopyalar hiç alınmaz.
- **Gizli kopyalar.** `org.nspasteboard.ConcealedType` (ve 1Password'ün kendi
  türü) taşıyan kopya, `keep_private` kapalıyken hiç saklanmaz. Açıkken metin
  diske yazılmadan önce mühürlenir (aşağıda), listede noktalarla gösterilir,
  aramaya girmez, dışarı sürüklenemez; geri kopyalanırken yine "gizli" diye
  işaretlenir ve ikinci kez alınmaz.
- **Depo** (`ClipStore`, `clipboard.json`): en yeni önce. Aynı şey yeniden
  kopyalanırsa ikinci kez eklenmez, başa taşınır (iğnesi korunur). İğnelenmemiş
  kayıtlar `max_items` (varsayılan 200) ile, resimler toplam `max_images_mb`
  (varsayılan 200) ile sınırlanır; en eski iğnesizler önce gider. Resimler
  `clipboard/<SHA-256'nın ilk 10 baytı>.png` olarak durur; listede kalmayan
  resmin dosyası silinir.
- **Sekme.** Tür çipleri (All, Text, Links, Pictures, Files, Pinned), arama
  alanı, iğneleme, tek tek silme, iğnesizleri topluca temizleme. Satıra
  tıklamak onu panoya geri koyar, adayı kapatır ve "Copied" der.
- **Mühür** (`System/Seal.swift`): CryptoKit AES-GCM, 256 bit anahtar. Olağan
  veri klasöründe anahtar oturum Anahtar Zinciri'nde genel parola olarak durur
  (hizmet `dev.condu.mac`, hesap `clipboard-key`, ilk kilit açılışından sonra
  erişilebilir, yalnızca bu cihazda) ve ilk mühürlemede oluşturulur.
  `--data-dir` ile başka bir veri klasörü verildiğinde anahtar o klasörde
  `0600` kipli `seal.key` dosyasıdır; böylece testler kullanıcının Anahtar
  Zinciri'ne dokunmaz.
- **Anahtarın sessiz okunması.** Uygulamanın Apple takımı olmadığı için macOS
  anahtarı onu oluşturan derlemeye bağlar; yeniden derlenen ya da güncellenen
  Condu başka bir uygulama sayılır ve macOS parola sorar. `seal` ve `open` buna
  hiç yol açmaz: okuma süresince `SecKeychainSetUserInteractionAllowed(false)`
  geçerlidir, sorulması gereken yerde nil döner ve `asks` doğru olur.
  (`kSecUseAuthenticationUIFail` ve etkileşimsiz `LAContext` oturum Anahtar
  Zinciri'nde pencereyi engellemiyor; macOS 26'da denendi.) Yalnızca `unlock()`
  macOS'in sormasına izin verir: arka planda ve yalnızca kullanıcının
  tıklamasından sonra (Takvim'de "Unlock…", bağlantı yapıştırma, gizli bir
  kopyaya tıklama). Daha önce oluşturulmuş bir anahtarın "Condu clipboard
  key" adı değiştirilmez: ad değiştirmek, sorular kapalıyken bile macOS'e parola
  sordurur. Testler: `SealTests.swift`, kendi Anahtar Zinciri dosyasıyla; dosya
  testin kurduğu bir `~/Library/Keychains` klasöründedir, çünkü macOS yalnızca
  oradakileri bu kadar sıkı korur.

Mühürlenmeyen her şey (olağan metin, bağlantılar, yollar, resimler) veri
klasöründe düz dosyadır.

### Widget'lar

`WidgetsPanel` + `Countdown` (`ConduCore/ShelfClip.swift`) + `VolumeSource`
(`MacVolumes`) + `Chime`.

- **Sürücüler.** Sekme açılınca bağlı birimler okunur (ad, toplam ve boş alan,
  çıkarılabilir mi); birim takılıp çıkarılınca liste yenilenir
  (`NSWorkspace` bildirimleri, yalnızca sekme açıkken). Tıklama birimi Finder'da
  açar. Çıkarılabilir birimde çıkarma düğmesi vardır; macOS reddederse ada
  "… is in use" der. Doluluk %75'i geçince turuncu, %90'ı geçince kırmızı
  çizilir.
- **Sayaç.** `Countdown`: `idle`, `running`, `paused`, `ended`; 1 dakikadan 24
  saate; hazır süreler 5, 15, 25, 45 dakika; artı ve eksi birer dakika. Zamanlar
  duvar saatinin milisaniyeleridir, bu yüzden Mac uyurken de ilerler ve
  yeniden başlatmadan sonra kaldığı yerden sürer (`timer.json`). Çalışırken
  saniyede bir zamanlayıcı vardır, çalışmıyorken hiçbiri. Sekme `isLive` der;
  kapalı ada kalan süreyi gösterir. Bitince "Glass" sistem sesi çalınır ve
  bekleyebilen bir pop-up gösterilir; tıklanınca sekme açılır.
- **Hava durumu.** `WidgetTile` protokolü, hava durumu kutucuğunun (`weather`)
  bağlandığı yerdir; `PanelRegistry` kayıt sırasında `WeatherTile`'ı bağlar.
  Sekme artık üç kutucuk çizer: hava durumu (en geniş), sürücüler, sayaç. Dar
  sayaç kutucuğunda duraklat ve sıfırla düğmeleri sözcük yerine işaret
  gösterir; dar sürücü kutucuğu yalnızca "… free" der. Kutucuğun kendisi bölüm
  19'dadır.

## 19. Faz 3: internetten gelenler

Faz 3 ile uygulamada ağ kodu vardır. Kural değişmedi: kullanıcı istemeden
hiçbir şey sorulmaz. İstek yalnızca şunlardan biri olunca çıkar: bir
takvim bağlantısı yapıştırıldı, hava durumu için bir yer yazıldı, Duvar
Kağıtları sekmesi açıldı (ya da "her gün yeni duvar kağıdı" açıldı), şarkı
sözleri açıldı, ya da (Faz 4) Spotify çalarken Müzik sekmesi kullanıldı
(kapak resmi). Karar ve elenen seçenekler:
[ADR 0006](adr/0006-ag-istekleri.md).

### Ağ: `Net` ve `NetRules`

Bütün istekler tek bağdaştırıcıdan geçer: `NetSource` protokolü
(`System/Net.swift`), gerçeği `URLNet`. İki çağrısı vardır:
`bytes(adres, most:)` ve `json(adres)`; ikisi de eşzamanlıdır (çağıranı
bekletir) ve yanlış giden her şeyde `nil` döner. Kurallar saf koddur
(`ConduCore/NetRules.swift`) ve ağsız sınanır.

- **Oturum:** `URLSessionConfiguration.ephemeral`; çerez deposu, önbellek ve
  kimlik bilgisi deposu kapalı (`nil`), çerez kabul edilmez, önbellek her
  istekte yok sayılır. Kullanıcı adı ve parola hiçbir zaman gönderilmez:
  sunucunun kimlik sorusu iptal edilir, yalnızca sunucu sertifikasının olağan
  denetimi macOS'e bırakılır.
- **Yalnızca https:** `NetRules.allowed` başka şemayı, sunucu adı olmayan
  adresi ve içinde kullanıcı adı ya da parola taşıyan adresi reddeder.
  Yönlendirme yalnızca https'e izlenir (`NetRules.mayRedirect`).
- **Kimlik:** `User-Agent: Condu/0.1.0` (sürüm `Version.swift`'ten). Condu
  ayrıca `Accept-Language: en` ve `Accept: */*` başlıklarını kendisi yazar;
  yoksa `URLSession` her isteğe Mac'in tercih edilen diller listesini
  koyardı. Uçtan uca test bu başlığı sahte sunucuda denetler.
- **Boyut sınırı:** çağıran en çok kaç bayt istediğini söyler. Sunucu uzunluğu
  bildiriyorsa yanıt okunmadan, bildirmiyorsa sınırı aştığı anda reddedilir ve
  okunan atılır. Sınırlar: takvim dosyası 10 MB, tam resim 40 MB, küçük kart
  4 MB, JSON 8 MB; söylenmezse 40 MB.
- **Sabır:** istek başına 20 saniye. `Net` kendiliğinden yeniden denemez; ne
  zaman yeniden sorulacağına çağıran karar verir.
- **Ana iş parçacığı:** orada yapılan istek reddedilir (`nil`) ve hata ayıklama
  günlüğüne yazılır.
- **Günlük:** adres hiçbir zaman yazılmaz; takvim bağlantısı gizlidir.
- **Test kipi:** `URLNet(stub:)` her adresi `NetRules.rewritten` ile
  `http://127.0.0.1:<port>/<gerçek sunucu>/<yol>?<sorgu>` yapar; sahte sunucu
  127.0.0.1'de değilse istek hiç yapılmaz. `NoNet` her şeye `nil` der.

Sorulan sunucular: `geocoding-api.open-meteo.com`, `api.open-meteo.com`,
`wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc`, `www.bing.com`,
`picsum.photos`, kullanıcının yapıştırdığı her takvim bağlantısının sunucusu;
Faz 4 ile `lrclib.net` (yalnızca `[music] lyrics = true` iken) ve Spotify'ın
kendi resim sunucuları (`i.scdn.co`, `*.scdn.co`, `*.spotifycdn.com`; kapak,
en çok 3 MB).

### Yavaş iş: `Work`

`Work` (aynı dosyada) yavaş işin nerede yapıldığını ve sonucun nasıl döndüğünü
tek yerde toplar. Üç kapanışı vardır:

| Çağrı | Ne yapar |
|---|---|
| `work.run { … }` | arka planda, eşzamanlı bir kuyrukta (`utility`) |
| `work.inTurn { … }` | arka planda ama sırayla, tek tek: masaüstünü değiştiren ve dosya silen işler |
| `work.main { … }` | sonucu ana kuyruğa döndürür |

`Work.onMain { … }` yavaş işin ortasında AppKit'in ana iş parçacığında istediği
birkaç şeyi (ekranlar, masaüstü) orada yapar ve bekler. Testlerde `Work.inline`
üçünü de "istendiği yerde, hemen" yapar; test beklemez ve sıra bellidir.

Kalıp her yerde aynıdır: bağdaştırıcıları ana iş parçacığında al
(`let net = host.services.net, work = host.services.work`), işi `work.run`
içinde yap, `work.main` ile dön; dönüşte sonucun hâlâ istenip istenmediğine bak
(kullanıcı bu arada başka bir yer yazmış ya da takvimi silmiş olabilir).

### Takip edilen takvimler

`CalendarPanel` + `CalendarFeeds` (`Panels/CalendarFeeds.swift`) + `Feeds`,
`ICS`, `RepeatRule`, `Zones` (`ConduCore/Calendar/`).

- **Liste.** Seçili günün başlığının yanındaki takvim düğmesi (ya da Ayarlar →
  Calendar → "Your calendars" → "Manage…"; `AppServices.settingsAction`
  adayı Takvim sekmesinde açar) "Your calendars" listesini sekmenin içinde
  açar: Google, Outlook ve Todoist çipleri, her biri için gizli bağlantıyı
  bulmanın üç adımı (`FeedProvider`), hizmetin kendi ayar sayfasını tarayıcıda
  açan düğme (`host.open`) ve "Paste link". "Done" ya da Esc geri döner. Ada
  kapanıp açılınca liste yerinde kalır: kullanıcı bağlantıyı almak için arada
  tarayıcıya gider.
- **Bağlantı.** Panodan alınır (`services.pasteboard`). Yalnızca `https://` ve
  `webcal://` (https üzerinden sorulur), en çok 2048 karakter. Önce arka planda
  denetlenir; sonuç `FeedCheck` ile söylenir: N etkinlik bulundu, bağlantı
  değil, takvim yerine web sayfası (çoğunlukla gizli adres yerine herkese açık
  sayfa), yanıt yok, zaten takip ediliyor, en çok 8 takvim. Takvim olmayan
  hiçbir şey saklanmaz.
- **Saklama.** `calendars.json` (`Kept<[KeptFeed]>`): ad, renk sırası ve
  **mühürlü** bağlantı. Mühür panodaki gizli kopyalarınkiyle aynıdır
  (`services.sealer`, AES-GCM; anahtar Anahtar Zinciri'nde ya da `--data-dir`
  ile `seal.key`). Mühürlenemeyen bağlantı takip edilmez ve sekme nedenini
  söyler; açılamayan kayıt takip edilmez ama dosyada ve listede (kilitle)
  kalır. Anahtar için macOS'in sorması gerekiyorsa (`CalendarFeeds.lock`)
  sekmede rozet ve "Unlock…" düğmeli bir kart görünür. En çok 8 takvim, altı renkten biri.
- **Okuma.** Açılışta bir kez ve sonra her 30 dakikada (`Feeds.every`; tek
  atımlık bir zamanlayıcı, her okumadan sonra yeniden kurulur). Etkinlikler
  yalnızca bellekte durur: bugünden 62 gün geriye, 400 gün ileriye. Yanıt
  vermeyen takvim elindeki etkinlikleri korur (`FeedState.apply`). Hiç takvim
  yokken ne istek ne zamanlayıcı vardır.
- **Etkinlikten önce not.** Tüm gün sürmeyen bir etkinlikten 10 dakika önce ada
  bir kez söyler (`canWait` olan ileti pop-up'ı; tıklanınca Takvim açılır).
  Bunun için saate aralıklarla bakılmaz: `check()` yalnızca sıradaki etkinlik
  için tek bir zamanlayıcı kurar, ne kadar uzakta olursa olsun.
  `[calendar] event_reminders` (varsayılan açık) kapatır.
- **Sekme kapalıyken.** Okuma ve not `start()`/`stop()` içindedir; Takvim
  sekmesi Ayarlar'da kapatılırsa ikisi de durur.

### Takvim dosyası, tekrar kuralları, saat dilimleri

- **`ICS`** (`Calendar/ICS.swift`) iCalendar (RFC 5545) dosyasını okur: katlanmış
  satırlar açılır, iki zaman arasındaki etkinlikler çıkarılır. Zamanlar
  hatırlatıcılarla aynı birimdedir: 1970'ten beri yerel saatin dakikaları
  (`WallClock`). Sınırlar: dosya başına en çok 20 000 etkinlik, tekrar eden bir
  etkinlik en çok 1000 kez serilir, 1900–2200 dışındaki yıllar atılır, bir
  etkinlik en çok bir yıl sürer sayılır, takvimin adı en çok 40 karakter
  tutulur; adı olmayan etkinlik "Busy" diye gösterilir. İptal edilmiş
  etkinlikler atılır; taşınmış tekrarlar (RECURRENCE-ID) ve EXDATE uygulanır.
- **`RepeatRule`** (`Calendar/Repeat.swift`) RRULE'u hesaplar: FREQ günlük,
  haftalık, aylık, yıllık; INTERVAL, COUNT, UNTIL, WKST, BYDAY ("son cuma"
  dahil), BYMONTHDAY, BYYEARDAY, BYMONTH, BYSETPOS. Günlükten sık tekrar eden ya
  da izlenemeyen bir kural etkinliği bir kez gösterir. Hesap "duvar saati
  saniyeleri" ile yapılır (dilimsiz).
- **`Zones`** (`Calendar/Zones.swift`) saat dilimini adından bulur. Olağan
  adları ("Europe/Berlin") macOS bilir. Outlook, Windows'un kendi adlarını
  yazar ("W. Europe Standard Time"); bunlar koddaki 140 adlık bir tabloyla
  olağan adlara çevrilir. Farkların kendisi her zaman macOS'ten (Foundation)
  gelir.

Tekrar kurallarının nasıl sınandığı [TEST-PLANI.md](TEST-PLANI.md) içindedir.

### Hava durumu kutucuğu

`WeatherTile` (`Panels/WeatherTile.swift`, `SkyPicture` ile) + `Weather`
(`ConduCore/Weather.swift`).

- Yer yazılana kadar hiçbir şey sorulmaz. "Town or city" alanına yazılıp Return'e
  basılınca yer `[widgets] place` olarak dosyaya yazılır (Esc alanı bırakır).
- Open-Meteo'ya iki istek: önce yerin konumu (`geocoding-api…`, ad ile), sonra
  hava (`api…`, iki ondalığa yuvarlanmış konum ile). Konum bir kez bulunur ve
  bellekte tutulur; yer değişene ya da uygulama kapanana kadar yeniden
  sorulmaz. `[widgets]` altında `latitude` ve `longitude` verilmişse ad hiç
  sorulmaz.
- Hava, sekme açılınca ve en çok 30 dakikada bir sorulur; başarısız olursa 20
  saniye sonra yeniden sorulabilir. Sekme kapalıyken zamanlayıcı yoktur.
- Gösterilen: yer, şimdiki sıcaklık, gökyüzü sözle ve "hissedilen", bugünün en
  düşüğü ve en yükseği, sonraki üç gün. Gökyüzü resimleri (açık, parçalı
  bulutlu, bulutlu, sis, yağmur, kar, fırtına; güneş ya da ay) `Painter` ile
  çizilir, dosya değildir.
- Sıcaklığa tıklamak °C/°F değiştirir (`[widgets] unit`: `auto`, `celsius`,
  `fahrenheit`). `auto`, yerin ülkesine bakar: Amerika Birleşik Devletleri ve on
  bir ülke ya da bölgede °F, diğerlerinde °C.
- "No place by that name" ile "The weather service didn't answer" ayrı
  durumlardır (`WeatherTrouble`).

### Duvar Kağıtları

`WallpapersPanel` + `WallpaperJobs` (`Panels/`) + `WallSources`, `WallDesk`,
`WallChanges` (`ConduCore/Wallpapers.swift`) + `Desktop`, `PictureTools`
(`System/Desktop.swift`).

- **Bölümler.** Dokuz çip. Calm, Anime, Ghibli, Nature, Space, City, Minimal
  Wallhaven'dan (sabit arama sözcükleri, yalnızca "iş için güvenli" işaretliler,
  en az ekran kadar büyük; yanıttaki işaret yeniden denetlenir); Today Bing'in
  günün resmi ve önceki günler; Photos Picsum üzerinden Unsplash fotoğrafları
  (yatay olanlar). Hizmetlere kullanıcıyla ilgili hiçbir şey gitmez; giden,
  bölümün sabit sözcükleri, sayfa numarası ve ekranın boyutu ile biçimidir.
- **Resmin adı.** Hangi hizmette olduğunu söyler: `OHR.…` Bing, `wh-…`
  Wallhaven, `ps-…` Picsum. Ad dosya adının ve adresin parçası olduğu için
  yalnızca düz adlar alınır (`WallSources.safeID`).
- **Kartlar.** Üç sütun, aşağı yukarı kayar. İlk kart "Today's", ikincisi
  "Yours" (kullanıcının kendi duvar kağıdı). Yalnızca görünen bölümün kartları
  bellekte tutulur; bölüm değişince ve sekme kapanınca bırakılır, yeniden
  `wallpapers/small/` içinden okunur.
- **İşler** (`WallpaperJobs`) arka planda, `work.inTurn` ile tek tek yapılır:
  bölümün bugünkü listesi, küçük kartlar, tam resmi getirip kesmek, masaüstüne
  koymak, kullanıcınınkine dönmek, temizlik. Sekmeye sonuçları ana kuyrukta
  bildirir.
- **Tıklama.** Tam resim getirilir (en çok 40 MB; JPEG ya da PNG gibi
  başlamıyorsa reddedilir), ortasından en büyük ekranın piksel boyutuna tam
  kesilir, JPEG olarak yeniden yazılır (`PictureTools.cut`) ve
  `NSWorkspace.setDesktopImageURL` ile her ekrana konur. Çağrı hemen döner,
  ama macOS eski resmi bir süre daha bildirir (ölçülen: yaklaşık 0,13 sn). Bu
  yüzden değişiklik ancak masaüstü yeni dosyayı bildirince sayılır:
  `WallDesk.settled` 0,05 saniyede bir, en çok 5 saniye bakar (ana iş
  parçacığında değil; `work.pause`). Süre dolarsa "macOS didn't take the
  picture" denir. Kullanıcının kendi resmine dönüş de aynı biçimde bekler
  (`WallDesk.ownIsBack`). Bu sırada yapılan birkaç tıklamadan sonuncusu geçerlidir
  (`WallChanges`). Masaüstündeki kartta halka ve onay işareti, konmakta olanda
  "Changing…" vardır.
- **Kullanıcının kendi duvar kağıdı.** İlk değişiklikten önce her ekran için
  dosyanın yolu ve ekrana nasıl oturtulduğu hatırlanır (`wallpapers/kept.json`);
  bu yazılamazsa hiçbir şey değiştirilmez. Dosyanın kendisi kopyalanmaz,
  taşınmaz, değiştirilmez. "Yours" aynı yolu macOS'e yeniden verir. Dosya
  Masaüstü, Belgeler, İndirilenler, iCloud Drive ya da başka bir sürücüdeyse
  kartı çizilmez (`WallDesk.readsWithoutAsking`): macOS bunun için izin sorardı.
- **Her gün yeni resim.** Çiplerin sağındaki yuvarlak ok görünen bölümü seçer
  (`[wallpapers] daily = true`, `section`). Bölümün o günkü ilk resmi günde bir
  kez konur, ada kapalıyken de: Condu başlarken, saatte bir ve gün değişince
  bakılır (`start()` içinde; ayar kapalıyken saatlik zamanlayıcı yoktur). Aynı
  resim iki kez konmaz (`kept.json` içindeki `daily`), yani kendi resmine dönen
  kullanıcı o gün rahat bırakılır.
- **Dosyalar** (`wallpapers/`): `list-<bölüm>.json` (günün listesi), `small/`
  (kartlar), `<resim>_<genişlik>x<yükseklik>.jpg` (konan resimler), `kept.json`.
- **Temizlik** (`WallDesk.canGo`, `cardsToGo`): Condu'nun koyduğu resimlerden en
  yeni 12'si kalır, bir ekranın gösterdiği asla silinmez, macOS her ekranın ne
  gösterdiğini söyleyemiyorsa hiçbir şey silinmez; hiçbir bölümün listelemediği
  kartlar silinir.
- **Sekme açılmadan** hiçbir şey sorulmaz ("her gün" açık değilse).
- **Sınırlar.** macOS yalnızca öndeki Space'in resmini değiştirir ve diğer
  Space'lerin ne gösterdiğini söylemez. Dinamik ya da hareketli bir sistem duvar
  kağıdı public API ile tam eski haline dönmeyebilir. İkisi de gerçek masaüstünde
  denenmedi.

### Masaüstünün resminden renk

`theme = "wallpaper"` iken `AppServices.syncWallpaperTheme` resim gösteren ilk
ekranın dosyasına bakar. Dosya ve yazılma zamanı son bakılanla aynıysa
bir şey yapmaz; değilse arka planda resmi 64×64'e küçültür ve
`WallColours.theme` çalışır: renk tonları 24 kutuya dağıtılır, doygunluk ve
parlaklıkla ağırlıklı en dolu kutu (komşularıyla) kazanır; o tondan koyu, yarı
saydam bir zemin ve koyu yazının okunacağı kadar açık bir vurgu üretilir. Gri
bir resim nötr bir takım verir.

macOS, kullanıcı resmi değiştirdiğinde uygulamaya haber vermez. Bu yüzden
resme şu anlarda bakılır: Condu başlarken, Condu resmi kendisi değiştirince
(`WallpaperJobs.desktopChanged`), Space değişince, Mac uyanınca ve ayar
değişince. Başka yerden yapılan değişiklik bunların bir sonrakinde görünür.
Resim macOS'in koruduğu bir klasördeyse bu temada macOS klasör için izin
sorabilir.

### Şarkı sözleri

`Lyrics` (`ConduCore/Lyrics.swift`) zaman damgalı satırları okur, hangi satırın
söylendiğini bulur ve LRCLIB'e ne sorulacağını kurar (şarkının adı, sanatçı,
albüm, süre). `LyricsSource` (`System/LyricsSource.swift`) bunu arka planda
sorar ve son 30 parçanın yanıtını bellekte tutar; bulunamayan parça başka
zaman yeniden sorulur. Yalnızca `[music] lyrics = true` iken sorulur
(varsayılan kapalı). Faz 4'ten beri bunu Müzik sekmesi çağırır (bölüm 20):
gösterilen parça değişince sözler istenir, sekme açıkken söylenen satır ve
altındaki çizilir.

### Kaynak projeden bilinçli sapmalar

- **Takvim listesi Takvim sekmesindedir.** Kaynakta Ayarlar'dadır. Condu'da
  Ayarlar'da yalnızca oraya götüren bir düğme vardır; liste, kullanıcı
  bağlantıyı almak için tarayıcıya gidip dönerken açık kalır.
- **Kullanıcının kendi duvar kağıdının yalnızca yolu ve oturtma biçimi
  hatırlanır.** Kaynak dosyayı kopyalar. Neden: sistem duvar kağıtları büyüktür
  ve Condu, gerekmeyen kullanıcı dosyasını okumaz, kopyalamaz.
- **Kartlar aşağı yukarı kayan üç sütunluk bir ızgaradadır.** Kaynakta yana
  kayan iki sıradır.
- **"Her gün" etiketli bir anahtar değil, yuvarlak ok düğmesidir.** Dokuz çip
  yer bırakmıyor.
- **Resim konduktan sonra bekleme, kaynaktaki gibi vardır.** İlk sürümde
  "macOS hemen bildirir" varsayımıyla kaldırılmıştı; yanlıştı (elle denemede
  çıktı, ölçüldü). Kaynak 10 saniyeye kadar bekler, Condu 5 saniyeye kadar.
- **Temizlik en yeni 12 resmi tutar.** Kaynak Windows'a sanal masaüstlerinin ne
  gösterdiğini sorar; macOS diğer Space'lerin ne gösterdiğini söylemez.
- **Saat dilimleri Foundation'dan, Windows adları kendi tablomuzdan gelir.**
  Kaynak, Windows ile gelen ICU'yu kullanır.
- **Hava durumunun yeri çalıştırma başına bir kez aranır** ve bellekte tutulur.
- **Etkinlikten önceki not için sıradaki etkinliğe tek bir zamanlayıcı
  kurulur.** Kaynak saate 20 saniyede bir bakar.
- **Tekrar kuralları ikinci, yavaş bir hesapla karşılaştırılarak sınanır.**
  Kaynak bir dış kitaplıkla karşılaştırır; Condu'da dış kitaplık yoktur.
- **`--e2e` kipinde internet 127.0.0.1'deki sahte sunucudur, masaüstü yalnızca
  hatırlanır.** Test, kullanıcının ağına ve duvar kağıdına dokunmaz.

## 20. Faz 4: macOS ile konuşan sekmeler

Faz 4 altı şeyi gerçek yaptı: Müzik, Hızlı Kontroller, Görev Yöneticisi, Ekran
süresi, Bildirimler ve Mac'ten gelen kısa pop-up'lar. Hepsi public API
kullanır, hiçbiri süreç başlatmaz, hiçbiri yönetici istemez. Karar ve elenen
seçenekler: [ADR 0007](adr/0007-izinler-ve-sistem-erisimi.md).

### İzin kuralları

- **Her izin isteğe bağlıdır.** İzni olmayan özellik gösterebildiğini gösterir
  ve gerisi için nasıl izin verileceğini söyler; Sistem Ayarları'nın ilgili
  sayfasını açan bir düğmesi vardır. Uygulamanın geri kalanı etkilenmez.
- **Condu kendiliğinden izin sorusu çıkarmaz.** macOS'in sorusunu doğuran
  çağrı, ancak kullanıcı o sorunun ait olduğu şeyi yaptıktan sonra yapılır:

| İzin | Ne için | Soruyu doğuran çağrı ne zaman yapılır |
|---|---|---|
| Otomasyon (Music, Spotify) | parçadaki yer, kapak, çaların sesi, düğmeler | Müzik sekmesinde "Allow…" ya da çaların bir düğmesine basılınca; yalnızca o çalar çalışıyorsa. Sekmeyi açmak yetmez: ada son kullanılan sekmede açılır |
| Otomasyon (System Events) | karanlık mod | Dark mode kutucuğuna basılınca |
| Erişilebilirlik | ses ve sessiz tuşlarını almak, Caps Lock pop-up'ı | hiç: yalnızca `AXIsProcessTrusted()` ile bakılır, istenmez. Kullanıcı Condu'yu Sistem Ayarları'nda kendisi ekler (Ayarlar → Data & about'ta sayfayı açan düğme) |
| Tam Disk Erişimi | Bildirim Merkezi'ni okumak | hiç: macOS bunun için soru sormaz. Kullanıcı sekmede "Switch on" der ve Condu'yu kendisi ekler |
| Konum | Wi-Fi ağ adları | Wi-Fi listesinde "Allow…" düğmesine basılınca (`requestWhenInUseAuthorization`). Konumun kendisi hiç istenmez |
| Bluetooth | eşleşmiş aygıtlar, bağlama, ayırma | Bluetooth listesi açılınca; o ana kadar ve macOS'in sorması gerektiği sürece IOBluetooth'a dokunulmaz |

- **İznin verildiği hatırlanmaz, her seferinde sorusuz bakılır** (`Permission`:
  `allowed`, `unasked`, `refused`, `unknown`). macOS izni uygulamanın o
  derlemesine bağlar; yeniden derleme ya da güncellemeden sonra hatırlanan bir
  "evet" soruyu ortada neden yokken çıkarırdı. Çalarlar için
  `AEDeterminePermissionToAutomateTarget` (sormadan), Bluetooth için
  `CBManager.authorization`. Saklanan tek işaret Bluetooth listesinin
  kullanıldığıdır (`controls.json` içinde `{"bluetooth": true}`).
- "İzin yok" yanıtı tahmin edilmez, okunur: çalarlarda `permission` ve
  AppleScript'te macOS'in -1743 hatası (`MusicAnswer.notAllowed`), Wi-Fi'de `namesAllowed`, tuşlarda
  `trusted`, bildirimlerde `NoticeProblem.needsAccess`.
- Ekran Kaydı izni Faz 4'te gerekmedi; Faz 5'te ekran görüntüsü için eklendi
  ve aynı kurala uyar (bölüm 21).

### Birkaç dinleyicili kaynaklar: `Watchers`

Ses, Wi-Fi, Bluetooth ve pili hem Hızlı Kontroller sekmesi (açıkken) hem
`SystemPopups` (pop-up'ı açık olduğu sürece) dinler. Bu dört bağdaştırıcının
`watch` çağrısı bir jeton döndürür, `unwatch` o jetonu alır; `Watchers<Event>`
dinleyicileri tutar. macOS, en az bir dinleyici varken dinlenir; sonuncusu
gidince dinleme kapanır (Core Audio dinleyici blokları, CoreWLAN olay izleme,
IOBluetooth bildirim kayıtları, I/O Kit'in güç kaynağı run loop kaynağı
kaldırılır). Tek dinleyicisi olan kaynaklar (`music`, `usage`, `notices`)
jetonsuz, düz `watch`/`unwatch` kullanır.

### Müzik

`MusicPanel` + `MusicLogic`, `Track` (`ConduCore/MusicLogic.swift`) +
`MusicSource` (`MacMusic`, `System/MusicSource.swift`) + `LyricsSource`.

İki public yol kullanılır, başkası değil:

1. **Çaların herkese gönderdiği bildirim.** Music `com.apple.Music.playerInfo`,
   Spotify `com.spotify.client.PlaybackStateChanged` adlı dağıtık bildirimi,
   çalan şey değişince bütün uygulamalara gönderir. İçinde ad, sanatçı, albüm,
   durum ve süre gelir (Spotify'da konum da). İzin gerekmez, hiçbir şey
   sorulmaz. Sekme bunu `start()` içinde, ada kapalıyken de dinler; çalar
   kapatılınca (`NSWorkspace.didTerminateApplicationNotification`) "durdu"
   sayılır.
2. **AppleScript** (`NSAppleScript`, uygulamanın içinde; süreç başlatılmaz).
   Bildirimin söylemediği şeyler için (parçadaki tam yer, kapak, çaların sesi)
   ve düğmeler için (çal/duraklat, önceki, sonraki, ileri sarma, ses). macOS
   her çalar için bir kez Otomasyon sorusu sorar.

Kurallar:

- **Bildirimler bekletilmez** (`suspensionBehavior: .deliverImmediately`).
  macOS bu bildirimleri, bir kez öne gelip geri çekilmiş bir uygulamadan
  (Ayarlar penceresi açıldıysa Condu'dan) yeniden öne gelene kadar saklar;
  sekme o zaman eski parçayı gösterip kalıyordu. Ayrıca "sonraki" ve
  "önceki"den sonra sekme yarım saniyede bir, en çok dört kez kendisi bakar
  (`expectChange`); çok erken sorulduğu için hâlâ eski parçayı söyleyen çalara
  da böyle yeniden sorulur.
- **Çalara ancak izin varken sorulur.** `refresh` her seferinde önce
  `permission(player)` ile bakar. Kimse yanıtlamamışsa (`unasked`) çalar
  `waiting` kümesine girer: sekme bildirimlerin söylediğini ve bir "Allow…"
  düğmesini gösterir. macOS'in sorusu yalnızca bu düğmeden ya da çaların bir
  düğmesinden doğar (`request`, arka planda, çünkü yanıtı bekler); "evet"ten
  sonra basılan düğme yerine getirilir. İzin varken parça değişince çalara
  kendiliğinden sorulur.
- **Çalışmayan çalara hiçbir şey söylenmez.** `tell application` çalışmayan
  uygulamayı başlatırdı; her betikten önce `running(player)` bakılır.
- Betik metinleri `MusicLogic` içindedir (`askScript`, `script`, `artScript`)
  ve çaları paket kimliğiyle anar. İçlerine giren tek değişkenler ileri sarma
  saniyesi ve 0–100 arası sestir. Her betik `with timeout of 2 seconds` ile
  sarılıdır: `NSAppleScript` ana iş parçacığında çalışmak zorundadır, yanıt
  vermeyen bir çalar arayüzü uzun süre tutamaz.
- **İzin yoksa** (-1743) çalar `refused` kümesine girer: sekme bildirimlerin
  söylediğini göstermeye devam eder, altında nasıl izin verileceğini yazar ve
  Otomasyon sayfasını açan düğmeyi çizer. Çalara ulaşamayan bir düğme ekranda
  hiçbir şeyi değiştirmez (`send` başarısızsa `refresh` ile yeniden sorulur).
- **Hangi çalar gösterilir** (`MusicLogic.pick`): `[music] player` `music` ya
  da `spotify` ise ve o çaların bir şeyi varsa o; `auto` ise çalan, yoksa en
  son duyulan.
- **Konum** (`MusicLogic.position`, `steady`): çalarken son bilinen konuma
  geçen süre eklenir, duraklatılınca durur, parçanın sonunu aşmaz. Geç gelen
  bir bildirim gösterilen süreyi en çok 1,5 sn geriye çekebilecekken çekmez;
  gerçek bir ileri sarma hemen uygulanır. Sekme açık ve bir şey çalıyorken
  saniyede iki kez yeniden çizilir; başka zaman zamanlayıcı yoktur.
- **Düğme etkisini hemen gösterir** (`MusicLogic.after`); çaların kendi
  bildirimi sonra gelir ve üzerine yazar.
- **Kapak.** Music'te AppleScript ile resmin baytları olarak gelir. Spotify
  bir adres verir; adres `NetRules.allowed`'dan geçer ve yalnızca Spotify'ın
  kendi resim sunucularındaysa (`MusicLogic.artAllowed`: `i.scdn.co`,
  `*.scdn.co`, `*.spotifycdn.com`) `Net` ile, en çok 3 MB olarak getirilir.
  Kapak yalnızca bellekte durur.
- **Sözler.** `[music] lyrics = true` iken gösterilen parça değişince
  `LyricsSource`'tan istenir; sekme son 20 parçanınkini tutar. Söylenen satır
  ve bir sonraki çizilir; sözü olmayan parçada "No lyrics for this track".
- **Kapalı ada** (`isLive`, `drawClosed`): bir şey çalarken çentiğin solundaki
  kulakta kapak (kapak yoksa nota), sağındakinde üç çubuk; çentiksiz ekranda
  hapın içinde kapak, başlık ve çubuklar. Kapalı adanın boyutu `restSize`
  kuralıdır (bölüm 6): varsayılanda `collapsed`, `[island] music_title` ile
  geniş `music`, `music_line` ile ince çizgi.
- **Çubukların hareketi** (`Island/RhythmBars.swift`): sekme çubukları
  `p.rhythm(in:)` ile ister. Ada hareket ederken çubuklar her karede çizilir;
  ada durunca (`barsMoveAlone`) çizilmez, yerleri adanın üstündeki üç
  `CALayer`'a verilir. Bunların yinelenen animasyonunu pencere sunucusu
  oynatır; Condu'da zamanlayıcı da çizim de yoktur. Duraklatınca, ada
  açılınca ya da gizlenince animasyon kaldırılır. "Hareketi azalt" açıksa
  çubuklar sabit çizilir. Hareket adımlıdır (saniyede 15), ve her adım en çok
  3 nokta olacak kadar yavaştır (bir tur 3,6 sn): her adımda pencere sunucusu
  ekranı yeniden birleştirir; akıcı hâli onu iki kattan çok yoruyordu
  (`footprint.md`).
- Diske hiçbir şey yazılmaz (eski sürümün `music.json` dosyası silinir).
- Tarayıcıda çalan şey görülmez: macOS'te "şu an çalan" için public bir yol
  yoktur.

### Hızlı Kontroller

`ControlsPanel` + `ControlsLogic` (`ConduCore/ControlsLogic.swift`) +
`System/Controls.swift` içindeki altı bağdaştırıcı.

| Bağdaştırıcı | API | Okur | Değiştirir |
|---|---|---|---|
| `MacAudio` | Core Audio (`AudioObjectGetPropertyData` / `SetPropertyData`, dinleyici blokları) | kullanılan çıkışın ana ses düzeyi (`'vmvc'`) ve sessiz durumu, ses çıkışları ve adları, varsayılan girişin sessiz durumu | düzey, sessiz, varsayılan çıkış, mikrofonun sessiz durumu |
| `MacWifi` | CoreWLAN (`CWWiFiClient`, `CWInterface`); CoreLocation yalnızca izin durumu ve sorusu için | güç, bağlı ağın adı, menzildeki ağlar (`scanForNetworks`; arka planda) | güç (`setPower`) |
| `MacBluetooth` | IOBluetooth | denetleyicinin gücü, eşleşmiş aygıtlar (ad, adres, bağlı mı), bağlanma/ayrılma bildirimleri | aygıt bağlantısı (`openConnection`, `closeConnection`; arka planda) |
| `MacPower` | I/O Kit güç kaynakları (`IOPSCopyPowerSourcesInfo`) | yerleşik pilin yüzdesi, şarj oluyor mu, şarj aleti takılı mı | (hiçbir şey) |
| `MacAppearance` | `AppleInterfaceStyle` kullanıcı varsayılanı (okuma); System Events'e AppleScript (3 sn zaman aşımı) | koyu mu | açık/koyu |
| `MacKeys` | `AXIsProcessTrusted()`, `CGEvent.tapCreate` | izin var mı; üst sıradaki medya tuşları ve Caps Lock | ses/sessiz tuşunu macOS'ten alır |

Sekme:

- **Sekiz kutucuk** (`ControlsLogic.tiles`), üç türde: `toggle` (tıklama
  çevirir: Dark mode, Microphone), `list` (sekmenin içinde liste açar: Wi-Fi,
  Bluetooth), `settings` (macOS'te public bir anahtarı yok, Sistem
  Ayarları'nın sayfasını açar: Night Shift, Focus, Display, Battery). Pil
  kutucuğu yüzdeyi ve "charging" durumunu gösterir; pilsiz Mac'te "Power / No
  battery" der. Mikrofonu olmayan Mac'te mikrofon kutucuğu Ses ayarlarını açar.
- **Ses:** sessiz düğmesi, kaydırıcı ve yüzde; kendi düzeyi olmayan çıkışta
  "Not adjustable on this output". Altında çıkış listesi; tıklama kullanılan
  çıkışı değiştirir.
- **Wi-Fi listesi:** başlığında aç/kapa anahtarı. Menzildeki ağlar liste
  açılınca ve açık kaldıkça 8 saniyede bir arka planda aranır
  (`ControlsLogic.listEvery`); her ad bir kez (en güçlüsü), bağlı olan başta,
  "Secured" ya da "Open network". macOS ağ adlarını yalnızca Konum izniyle
  verir: izin yokken liste bunu söyler ve "Allow…" macOS'e sordurur. Ağa
  katılma yoktur (parola gerekir); "More Wi-Fi settings" macOS'in sayfasını
  açar. macOS anahtarı çevirtmezse sekme bunu söyler.
- **Bluetooth listesi:** eşleşmiş aygıtlar, bağlılar başta, "Connect" /
  "Disconnect" (arka planda; olmazsa sekme söyler). Bluetooth'un kendisi
  public API ile açılıp kapatılamaz: liste bunu söyler, "More Bluetooth
  settings" sayfayı açar. Aygıt pili gösterilmez (public API yok; `battery`
  alanı modelde durur ama `MacBluetooth` doldurmaz).
- **Karanlık mod:** macOS reddederse sekme bunu, nasıl izin verileceğiyle
  birlikte söyler ve kutucuk değişmez.
- **Yalnızca açıkken.** `opened()` dinlemeyi kurar ve okur, `closed()`
  dinlemeyi kaldırır ve listeleri boşaltır. Kapalıyken sekme hiçbir şeyi
  dinlemez.

### Mac'ten gelen pop-up'lar ve ses tuşları: `SystemPopups`

`App/SystemPopups.swift`; `AppServices.start` kurar, ayar değişince
`follow(config.popups)` çağrılır. Bir sekme değildir: Hızlı Kontroller sekmesi
kapalı olsa da çalışır.

- **Her kaynak yalnızca pop-up'ı açıkken dinlenir** (`want`): ses ve mikrofon
  (`volume` ya da `mic`), pil (`power`), Wi-Fi (`wifi`, varsayılan kapalı),
  Bluetooth (`bluetooth` ya da `bluetooth_gone`; **ve** kullanıcı Bluetooth
  listesini bir kez kullanmışsa ve macOS'in izni varsa;
  `ControlsPanel.usedBluetooth` bildirimi gelince yeniden bakılır).
- **Ne haberdir.** Ses: düzey ya da sessiz durumu gerçekten değiştiyse (başka
  bir çıkışa geçmek haber değildir). Mikrofon: sessiz durumu değiştiyse. Pil:
  yalnızca şarj aleti takılıp çıkınca (`ControlsLogic.powerChanged`). Wi-Fi:
  bir ağa katılınca ya da ayrılınca. Bluetooth: iki bakış arasında bağlanan
  ve (ayarı açıksa) ayrılan aygıtlar (`bluetoothChanges`).
- **Biçim.** Ses `level` türündedir; mikrofon, Caps Lock ve şarj tek
  sözcüklüktür (`word`); Wi-Fi ve Bluetooth iki satırlıktır (`message`) ve
  tıklanınca Hızlı Kontroller'i açar. Hiçbiri `canWait` değildir: ada
  açıkken gelen atılır.
- **Ses tuşları.** `(volume ve take_volume_keys) ya da caps_lock` açıksa
  `services.keys.start` denenir; `MacKeys` yalnızca `AXIsProcessTrusted()`
  doğruysa bir olay dinleyicisi kurar, değilse hiçbir şey yapmaz ve hiçbir
  soru çıkarmaz. İzne başlangıçta, Mac uyanınca ve ayar değişince bakılır;
  ayrıca kullanıcı Ayarlar'daki düğmeyle Erişilebilirlik sayfasını açtıysa beş
  dakika boyunca üç saniyede bir bakılır (`SystemPopups.expectTrust`), böylece
  izin verilince yeniden başlatmak gerekmez.
- **Dinleyicinin gördüğü.** Maske iki olay türüdür: üst sıradaki medya
  tuşlarının gönderdiği sistem olayı ve değiştirici tuş bayraklarının
  değişimi. Olağan tuş basışları maskede yoktur; yazılan hiçbir şey Condu'ya
  gelmez. Medya tuşlarından yalnızca ses açma, kısma ve sessiz ele alınır,
  diğerleri dokunulmadan geçer; bayrak değişimlerinden yalnızca Caps Lock'a
  bakılır ve olay her zaman geçirilir.
- **Tuşa yanıt.** Basış bir adımdır: 1/16, ⇧⌥ ile 1/64
  (`ControlsLogic.stepped`; düzey tam adımlara oturur). Sessizken "yukarı"
  sesi açar. Condu düzeyi kendisi değiştirdiyse tuş macOS'ten alınır (macOS'in
  kendi göstergesi çıkmaz); kendi düzeyi olmayan çıkışta ya da ayar kapalıyken
  tuş macOS'e bırakılır. Tuşun bırakılışı basılışıyla aynı kaderi paylaşır.
- **İzin yokken** hiçbir şey macOS'ten alınmaz; düzey, Core Audio değiştiğini
  söyleyince yine adada gösterilir (macOS'in göstergesiyle birlikte).
- Parlaklık tuşları macOS'e bırakılır.

### Görev Yöneticisi

`TaskPanel` + `TaskLogic`, `History`, `EndState` (`ConduCore/TaskLogic.swift`)
+ `ProcessSource` (`MacProcesses`, `System/Processes.swift`).

- **Ölçüm yalnızca sekme açıkken.** `opened()` hemen bir kez, 0,3 sn sonra bir
  kez daha, sonra saniyede bir ölçer (arka planda; bir ölçüm sürerken yenisi
  başlamaz). `closed()` zamanlayıcıyı kaldırır ve tutulan her şeyi bırakır:
  satırlar, önceki örnek, simgeler, grafikler.
- **Çağrılar:** işlemci ve bellek için Mach host istatistikleri
  (`host_statistics`, `host_statistics64`); süreçler için libproc
  (`proc_listallpids`, `proc_pid_rusage`, `proc_pidpath`); disk baytları için
  I/O Kit'in blok depolama istatistikleri; ağ baytları için arayüzlerin
  sayaçları (`getifaddrs`). Başka kullanıcının programı yönetici yetkisi
  olmadan okunamaz ve listeye girmez.
- **Dört grafik** (CPU %, RAM %, DISK ve NET bayt/sn), her biri son 60 okuma
  (`History`; ilk okuma bütün geçmişi doldurur, grafik baştan kutusunu
  kaplar). **GPU kutucuğu yoktur:** macOS bunun için belgelenmiş bir çağrı
  vermez; belgelenmemiş kayıt anahtarlarından okumak yerine kutucuk bırakıldı.
- **Satırlar** (`TaskLogic.group`): bir programın yolundaki en dıştaki `.app`
  klasörü o programın uygulamasıdır; bir tarayıcı ve yardımcıları tek satır
  olur. `.app` içinde olmayan program çıplak bir satırdır. İşlemci payı iki
  örnek arasındaki işlemci süresinden, bütün çekirdeklere bölünerek hesaplanır;
  süreç kimliği (numara + başlangıç zamanı) yeniden kullanılan numaraları
  ayırır. En çok 60 satır.
- **Sıra ve arama:** işlemciye ya da belleğe göre (`[taskmgr] sort`; sütun
  adına tıklama ayarı yazar); "Find an app" kutusu adın başını, bir sözcüğün
  başını, içinde geçmeyi ya da harflerin sırasını eşleştirir.
- **Uygulama sonlandırma** bir durum makinesidir (`EndState`):

| Durum | Olay | Sonraki durum | Ne yapılır |
|---|---|---|---|
| `idle` | × (`request`) | `confirm` | hiçbir şey; "End / Cancel" sorulur |
| `confirm` | "End" (`confirm`) | `closing` | `NSRunningApplication.terminate()`: uygulamanın kendi "Çık"ı gibi; uygulama kaydetmeyi sorabilir |
| `closing` | 3 sn geçti (`tick`) ve hâlâ çalışıyor | `offerForce` | hiçbir şey; "Force end / Cancel" sunulur |
| `offerForce` | "Force end" (`force`) | `closing` | `forceTerminate()` |
| `closing`, `offerForce` | uygulama gitti (`allExited`) | `done`, sonra `idle` | |
| herhangi | "Cancel" | `idle` | |

  × yalnızca sonlandırılabilir satırda çizilir: kullanıcının kendi, Dock'ta
  yeri olan uygulaması (`activationPolicy == .regular`); Condu'nun kendisi,
  Finder, Dock, loginwindow ve SystemUIServer asla; çıplak program asla.
  Düğmeye basıldığı anda bir kez daha bakılır (`canEnd`). Sinyal gönderilmez,
  `kill` kullanılmaz, yönetici yoktur. Akış sürerken ada açık kalır
  (`holdsOpen`); adımlar her ölçümle ilerler.

### Ekran süresi

`ScreenTimePanel` + `ScreenLog`, `ScreenCounter` (`ConduCore/ScreenTime.swift`)
+ `UsageSource` (`MacUsage`, `System/Usage.swift`).

- **Olaya dayalı.** macOS başka bir uygulama öne geldiğinde, Mac uyuyup
  uyandığında, ekran kapanıp açıldığında ve oturum el değiştirdiğinde haber
  verir (`NSWorkspace` bildirimleri). Bunların arasında, ekran açıkken, 15
  saniyede bir bakılır (`ScreenTime.every`, tolerans 3 sn); ekran kapalıyken
  zamanlayıcı yoktur.
- **Bir bakış** (`ScreenCounter.look`): son bakıştan bu yana geçen süre, o
  sırada önde olan uygulamaya yazılır. 40 saniyeden uzun aralık uyku sayılır
  ve kimseye yazılmaz. 2 dakikadır tuşa ve fareye dokunulmamışsa kimse "orada"
  değildir; ekranı açık tutan bir şey (video, görüşme: I/O Kit güç
  iddialarından `PreventUserIdleDisplaySleep`) varsa yine sayılır.
- **Arkada geçen süre:** her dördüncü bakışta Dock'ta yeri olan çalışan
  uygulamaların adları da sorulur; bilinen (daha önce önde olmuş) uygulamalar
  öndeki değilken "arkada" süresi alır.
- **Okunan:** öndeki uygulamanın adı ve paketinin yolu (simgesi için),
  çalışan uygulamaların adları, boşta geçen saniye, bir sayı. Pencere, başlık,
  belge ya da yazılan hiçbir şey okunmaz. Condu'nun kendisi, oturum penceresi
  ve ekran koruyucu uygulama sayılmaz.
- **Saklama** (`screentime.json`, `Kept<ScreenLog>`): gün ve uygulama başına
  önde ve arkada milisaniye, uygulama başına yol. 14 gün; fazlası olunca
  bugüne en uzak günler düşer (yanlış tarihle açılan bir Mac hepsini
  yitirmesin diye "en eski" değil "en uzak"). Diske en çok dakikada bir, ekran
  kapanınca ve Condu çıkarken yazılır.
- **Ne zaman sayar:** sekme açık konumdayken (`start()`/`stop()`), ada açık
  ya da kapalı. Sekme yeni bir ayar dosyasındaki listededir, yani varsayılanda
  sayar; Ayarlar'da sekmeyi kapatmak sayımı durdurur.
- **Sekme:** bugün, seçilen gün ya da son 7 gün; yedi günün çubukları (tıklama
  günü seçer); en çok 30 uygulama, her biri "+… background" ile. Çöp kutusu
  3 saniye içindeki ikinci tıklamada her şeyi unutur.

### Bildirimler

`NotificationsPanel` + `NoticeStore`, `Notices` (`ConduCore/Notices.swift`) +
`NoticeSource` (`MacNotices`, `System/NoticeSource.swift`).

- **Varsayılan kapalı** (`[notifications] system = false`). Sekme "Show your
  Mac's notifications here?" diye sorar; "Switch on" ayarı yazar. Neden:
  merkezi okumak macOS'in koruduğu bir dosyaya dokunmaktır ve Tam Disk
  Erişimi ister; izin gerektiren hiçbir şey kendiliğinden başlamaz. Ayar
  kapalıyken dosyaya hiç bakılmaz.
- **Dosya:** yeni macOS'te
  `~/Library/Group Containers/group.com.apple.usernoted/db2/db`, eskilerinde
  kullanıcının kendi geçici klasöründe
  `…/com.apple.notificationcenter/db2/db` (`confstr(_CS_DARWIN_USER_DIR)`).
  Var olan ilki kullanılır.
- **Salt-okunur.** `sqlite3_open_v2(…, SQLITE_OPEN_READONLY, …)`; tek bir
  sabit `SELECT` en yeni 200 kaydı (`record` ile `app` birleşimi) getirir.
  Hiçbir yazma ifadesi yoktur; merkezdeki hiçbir şey kapatılmaz ya da
  işaretlenmez. Her kaydın verisi bir özellik listesidir; `Notices.read`
  ondan başlığı, alt başlığı ve metni (`req` altında `titl`, `subt`, `body`)
  alır; sözcüğü olmayan kayıt atılır.
- **Düzen belgelenmemiştir.** Dosya okunamıyorsa `needsAccess`, sorgu
  beklenen tabloları bulamıyorsa `unreadable` döner; sekme ikincisinde "This
  macOS keeps its notifications in a way Condu can't read" der. Tahmin
  yürütülmez. Okuyucu önceki macOS sürümlerinden bilinen düzeni izler;
  macOS 26'daki düzen görülmedi.
- **Yeniden okuma:** dosyanın yanındaki `-wal` dosyası bir dosya sistemi
  izleyicisiyle (`DispatchSource`, veri taşımaz) izlenir; son değişiklikten
  0,6 sn sonra yeniden okunur (`Notices.settle`). Sekme açılınca da okunur.
  Okuma arka plandadır; bir okuma sürerken gelen istek sıraya girer. İzin
  sonradan verilirse ilk başarılı okumada izleme yeniden kurulur.
- **Liste** (`NoticeStore`): uygulamaya göre gruplu, en yeni önce. × bir
  bildirimi bu listeden çıkarır ve merkez onu tuttuğu sürece geri getirmez;
  "Clear all" 3 saniye içinde ikinci kez basılınca hepsini çıkarır. Merkezin
  kendisi değişmez. Merkezin artık tutmadığı bildirim listeden de düşer.
- **Pop-up ve sayaç:** ilk okumada orada olanlar haber değildir (`primed`).
  Sonra gelenlerden, sessize alınmamış uygulamalarınkilerin en yenisi bir kez
  pop-up olur (`[popups] notifications`; bir patlamada birden çok pop-up
  çıkmaz). Zil, uygulamayı `[notifications] mute` listesine ekler ya da
  çıkarır. Kapalı ada okunmamışları sayar (en çok 9); sekme açılınca sıfırlanır.
- **Condu'nun kendi bildirimleri:** `IslandController.said` ile gelen
  hatırlatıcı, yaklaşan etkinlik ve biten sayaç "Condu" başlığı altında aynı
  listede durur (eksi numaralarla), ayar kapalıyken de. Sessize alınamazlar.
- **Saklanan:** hiçbir şey. Liste yalnızca bellektedir; bildirimlerden hiçbir
  şey diske ya da günlüğe yazılmaz, `debugState()` yalnızca sayıları verir.

### Testte: betikli bağdaştırıcılar

Her gerçek bağdaştırıcının aynı dosyada betikli bir ikizi vardır:
`ScriptedMusic`, `ScriptedControls` (ses, Wi-Fi, açık/koyu, tuşlar; Bluetooth
ve pil için `ScriptedBluetooth`, `ScriptedPower` sarmalayıcıları),
`ScriptedProcesses`, `ScriptedUsage`, `ScriptedNotices`. Yalnızca testin
söylediğini yanıtlar ve kendilerinden ne istendiğini hatırlarlar.

- Çizim testleri bunları `services.slots` içine kendileri koyar
  (`host.fakeMusic()` ve benzerleri; `FakeHost` kendiliğinden koymaz).
- `--e2e` ile başlayan uygulamada `AppServices.adapters` hepsini koyar; test
  `service` komutuyla ne yanıt vereceklerini söyler (bölüm 16). Hiçbir uçtan
  uca test önde hangi uygulamanın olduğunu, nelerin çalıştığını ya da
  Bildirim Merkezi'ni okumaz, bir çalara sormaz, bir anahtarı okumaz ya da
  çevirmez, bir tuşu almaz, bir uygulamayı sonlandırmaz.

### Gerçeğine karşı çalıştırılmayanlar

Bu bölümde anlatılan gerçek bağdaştırıcıların aşağıdaki kısımları **hiçbir
zaman gerçek macOS'e karşı çalışmadı**; yalnızca betikli ikizleri ve çizim
testleri vardır. Nedeni: ya yalnızca kullanıcının verebileceği bir izin ister
ya da kullanıcının Mac'ini değiştirir.

- `MacMusic.ask`, `send`, `cover` Music ile (AppleScript, Otomasyon) ve
  Music'in bildirimlerinin bu macOS'te beklenen alanları taşıyıp taşımadığı.
  Spotify ile elle denendi ve çalışıyor (kapak, süre, düğmeler).
- `MacAppearance.setDark` (System Events).
- `MacKeys.start` ve dinleyicinin kendisi (Erişilebilirlik). İzin yokken
  başlamadığı sınandı.
- `MacNotices`'in gerçek dosyası (Tam Disk Erişimi). Okuyucu testin kendi
  kurduğu veritabanına karşı çalıştı. Ayrıca bakılmayan bir ayrıntı: yazma
  öncesi günlük (WAL) kipindeki bir veritabanında SQLite'ın salt-okunur
  okuyucusu kilitleri için yandaki `-shm` dosyasını kullanabilir; gerçek
  merkezde bunun olup olmadığı gözlenmedi.
- `MacBluetooth` (liste, bağlama, ayırma, bildirimler); `MacWifi.networks`,
  `setPower`, `askForNames`.
- `MacProcesses.quit` ve `force` (gerçek bir uygulamayı sonlandırmak).

Gerçek Mac'e karşı çalışanlar: `MacProcesses.sample` (iki ölçüm);
`MacUsage`'ın çağrıları; `MacAudio`'nun okuması ve dinleyicisi, `MacPower`,
`MacWifi().on`, `MacAppearance().dark`, `MacKeys().trusted`; ve istenince koşan
tek testle `MacAudio.setVolume` (gerçek düzey çeyrek adım oynatılıp geri
kondu). Ayrıntı [TEST-PLANI.md](TEST-PLANI.md) içindedir.

### Kaynak projeden bilinçli sapmalar

- **Müzik yalnızca Apple'ın Music'i ve Spotify'dır.** Kaynak, Windows'un medya
  oturumunun bildirdiği her şeyi gösterir (tarayıcılar dahil). macOS'te sistem
  genelinde "şu an çalan" için public bir yol yoktur. Ayrıca çalara ancak
  kullanıcı sekmeyi kullandıktan sonra sorulur.
- **Public anahtarı olmayan kutucuklar Sistem Ayarları'nı açar.** Parlaklık
  kaydırıcısı, Night Shift / Odak / uçak modu / erişim noktası / yakın
  paylaşım anahtarları, uygulama başına ses, bir Wi-Fi ağına katılma ve
  yayınlama / yansıtma listeleri yoktur. (Plan parlaklık için adım düğmeleri
  öngörüyordu; public bir yol olmadığı için onlar da yazılmadı.)
- **Görev Yöneticisi'nde GPU kutucuğu yoktur;** satırlar süreç adı değil
  uygulamadır (`.app` klasörüne göre); sonlandırma kullanıcının kendi, Dock'ta
  yeri olan uygulamalarıyla sınırlıdır ve önce uygulamanın kendi "Çık"ını
  dener.
- **Ekran süresi olaya dayalıdır,** arada 15 saniyelik bir bakışla. Kaynak 5
  saniyelik bir döngü kullanır.
- **Bildirimler merkezin veritabanından salt-okunur okunur** (Tam Disk
  Erişimi); kaynak Windows'un dinleyici API'sini kullanır. Açılana kadar
  kapalıdır; "kapat" yalnızca bu listeden çıkarır; kaydırarak kapatma yoktur.
- **Ses tuşları yalnızca Erişilebilirlik izniyle alınır;** parlaklık macOS'e
  bırakılır. Kaynak tuşları yutar ve Windows'un kendi göstergesini gizler.

## 21. Faz 5: Araçlar

Faz 5 on beşinci sekmeyi gerçek yaptı: Araçlar (ekran görüntüsü ve dosya
dönüştürücü). Hepsi public API ve yönetici hakkı gerektirmez. Yeni olan şey,
uygulamanın **program başlatabilmesi**dir: yalnızca iki program ve yalnızca tek
dosyadan (`Run.swift`). Karar ve elenen seçenekler:
[ADR 0008](adr/0008-surec-baslatma-ve-sonuc-teslimi.md).

### `Run.swift`: süreç başlatan tek yer

- **Liste bir `enum`'dur** (`RunTool`): `/usr/sbin/screencapture` ve
  `/Applications/LibreOffice.app/Contents/MacOS/soffice`. Çağıran bir durum
  adı verir, yol vermez; yeni bir program yeni bir durumdur ve yalnızca bu
  dosyada eklenir. `scripts/check-forbidden.sh` `Process()`, `NSTask`,
  `posix_spawn` ve `system(` için başka her dosyaya bakar.
- **Başlatma biçimi:** tam yol, bağımsız değişkenler dizi olarak, kabuk yok
  (bir dosya adındaki hiçbir şey komut olamaz). Küçük, kendi ortamı (`PATH`,
  `HOME`, `TMPDIR`, `USER`, `LOGNAME`, `LANG`; Condu'nun başka hiçbir şeyi
  geçmez). Girdi yok (`/dev/null`). Çıktı 64 KB ile sınırlıdır ve yalnızca
  günlük içindir; bağımsız değişkenler günlüğe yazılmaz.
- **Başlatılmadan önce bakılan:** program tam o yerde gerçek bir dosya olmalı
  (başka yere çıkan bir bağ olmamalı), çalıştırılabilir olmalı, grup ya da
  diğerleri tarafından yazılabilir olmamalı ve sahibi root ya da kullanıcı
  olmalı. Aksi hâlde `has` yanlış döner ve başlatılmaz.
- **Zaman sınırı ve durdurma:** seçici 300 sn, tam ekran 20 sn, LibreOffice
  120 sn. Süre dolunca ya da kullanıcı durdurunca program önce sonlanması için
  istenir, 2 saniye sonra zorla bitirilir (`RunResult.End`: `exited`,
  `timedOut`, `stopped`).
- **Ana iş parçacığında reddedilir:** bekler; ada donardı. Çağrı nil verir.
- `ScriptedRunner` hiçbir şey başlatmaz, yalnızca ne istendiğini not eder
  (`ran`). `RunTests` gerçek `MacRunner`'ı ama gerçek programlar yerine
  sistemin zararsız programlarıyla (`init(paths:)`) sınar.

### `FileGate`: sonuç teslimi

Kullanıcıya giden her sonuç iki adımda yazılır:

1. `workFolder()`: geçici klasörün altında Condu'ya ait yeni, boş bir klasör
   (`work-<12 karakter>`). Sonucu isteyen iş bitince onu kendisi siler
   (`defer`); bir çıkış ortada kalırsa `sweepWork()` bir günden eski olanları
   Araçlar sekmesi başlarken siler (başka bir Condu'nun çalışan işi
   silinmesin diye "bir günden eski").
2. `deliver(_:to:base:ext:create:)`: sonucu kullanıcının klasörüne **boş bir
   ada** taşır ("report.pdf", "report 2.pdf"…, en çok 1000 ad). Adın boş
   olduğuna bakmak ve taşımak sistemin tek adımıdır: `renamex_np` +
   `RENAME_EXCL`; başka diske `COPYFILE_EXCL` ile kopya (klasörde `mkdir`
   çıkışı); böylece araya başka bir programın yaptığı dosya hiçbir zaman
   ezilmez. Ad `/`, `:`, `\`, denetim karakteri taşıyamaz, noktayla
   başlayamaz (gizli dosya olmaz) ve 200 karakterde kesilir. Yalnızca Condu'nun
   veri ya da geçici klasöründe duran şey teslim edilir. Sistem yerleri ve
   Kitaplık, klasörü kim seçmiş olursa olsun reddedilir (`canDeliver`);
   `create` yalnızca ekran görüntüsü klasörü için klasörü yapar.

`scripts/check-forbidden.sh`'ın iki yeni kuralı: `renamex_np`, `copyfile(`,
`rename(`, `unlink(`, `mkdir(` gibi alt düzey çağrılar `FileGate.swift`
dışında yasaktır; ve "çerçeveye yazma yeri vermek"
(`CGImageDestinationCreateWithURL`, `AVAssetWriter(`, `AVAssetExportSession(`,
`AVAudioFile(forWriting`, `.outputURL =` ve benzerleri) yalnızca
`Convert.swift`'te olabilir, orada da hep bir iş klasörüne.

### Ekran görüntüsü

- **Görüntüyü macOS'in kendi aracı alır** (`ScreenSource` → `MacScreen`,
  `Capture.swift`): `-i` (alan ya da Boşluk ile pencere; Esc vazgeçmek), tam
  ekran için `-D<ekran numarası>`, ses kapalıysa `-x`, hep `-t png`. Condu
  ekranın pikselini veren hiçbir çağrı yapmaz. Çıktı: `ShotResult` (`taken`,
  `cancelled`, `failed`). Ada hangi ekrandaysa onun numarası `PanelHost.display`
  ile gelir (1 ana ekran).
- **Ekran Kaydı izni.** İzin yokken macOS'in aracı yalnızca masaüstü
  resmini ve Condu'nun kendi pencerelerini gösterir; bu yüzden izin yoksa
  resim alınmaz. `ScreenSource.permission` her resimden önce
  `CGPreflightScreenCaptureAccess` ile **sormadan** bakar. macOS'in sorusunu
  yalnızca `request()` (`CGRequestScreenCaptureAccess`) doğurur ve o yalnızca
  kullanıcının **Area**/**Screen** düğmesine ya da ekran görüntüsü tuşuna
  basmasıyla çağrılır (`ToolsPanel.take`); sekmeyi açmak asla çağırmaz.
  macOS sorunun sorulup sorulmadığını söylemez: izin yoksa durum `unasked`'tir,
  bu çalıştırmada `request()` çağrıldıysa `refused`. Hiçbir şey diske
  yazılmaz (izin derlemeye bağlıdır). İzin yoksa kutucuk nasıl izin verileceğini,
  izin zaten açık görünüyorsa Condu'nun listeden "−" ile çıkarılması
  gerektiğini (kayıt eski bir derlemeye aittir) söyler ve Sistem Ayarları'nın
  sayfasını açan bir düğmesi vardır. Verildikten sonra Condu'nun
  yeniden başlaması gerekir.
- **Akış:** düğme ya da tuş → izne bakılır → ada kapanır (`host.collapse()`:
  açık ada resme girerdi) → 0,4 sn sonra araç çalışır → resim bir iş
  klasörüne alınır → `deliver` ile ekran görüntüsü klasörüne "Screenshot
  2026-12-18 at 03.45.12.png" adıyla (aynı saniyede ikincisi " 2") teslim
  edilir (`ToolsJobs.shoot`) → `copy = true` ise (en çok 24 MB) pano'ya da
  konur → pop-up ("Screenshot taken" + dosya adı ya da "No screenshot" +
  nedeni). Seçiciden vazgeçmek hiçbir şey söylemez.
- **Klasör:** `[screenshots] folder` (tam yol ya da `~/` ile başlayan) ya da
  `~/Pictures/Screenshots`. `--data-dir` ile başlatılan uygulamada varsayılan
  `<veri klasörü>/screenshots`'tır; test kopyası kullanıcının Resimler
  klasörüne asla yazmaz (`Tools.shotFolder`). Klasör ilk resim teslim
  edilirken yapılır; yoksa "klasörü göster" düğmesi bir üstünü gösterir.
- **Kısayol** (`[screenshots] hotkey`, ⌃⇧4): Arama kısayoluyla aynı genel
  kısayol hizmetinden kaydedilir (izin gerektirmez, başka tuş görülmez) ve
  yalnızca Araçlar sekmesi açıkken kaydedilir (`AppServices.syncHotkeys`).
  `--e2e`'de kaydedilmez.
- **Sekme küçük resimler gösterir:** klasördeki en yeni iki PNG sekme açılınca
  küçük okunur (`ToolsJobs.newest`), kapanınca bırakılır; tıklamak açar,
  sürüklemek dışarı verir (`draggable`). Hepsi yalnızca okuma.

### Dönüştürücü

- **Durum saf koddadır** (`ConvertWork`, `ConduCore/ToolsLogic.swift`):
  `empty` → `ready(kind, files)` → `running(job, to, part, …)` → `done` ya da
  geri `ready`. Dosyalar bir bırakma ya da `FilePicker` ile gelir; **aynı türden
  olanlar birlikte** dönüştürülür (`Tools.together`: ilk dönüştürülebilir
  dosyanın türü). İş çalışırken yeni dosya alınmaz ("Wait for this one
  first"). Her işin bir numarası vardır; eski bir işin ilerlemesi ya da sonucu yok sayılır.
- **Sunulan biçimler** (`Tools.offers`): bir dosyanın zaten olduğu biçim
  sunulmaz (`jpeg`=`jpg`, `tif`=`tiff`, `heif`=`heic`); MP4 720p her zaman
  sunulur. MP3 sunulur ama soluk ve basılamaz (`Tools.unavailable`: macOS'te
  MP3 kodlayıcı yoktur). LibreOffice yoksa tablo ve sunum için hiçbir biçim
  sunulmaz, kutucuk "Needs LibreOffice (free)" der ve bir çip
  libreoffice.org'un indirme sayfasını **kullanıcının tarayıcısında** açar
  (Condu internete kendisi bir şey sormaz). LibreOffice'in varlığına sekme
  açılırken ve dosya gelirken bakılır (`hasOffice`), her çizimde değil.
- **Bırakma yalnızca sekme önde iken alınır** (`accepts`: `onView` ve dosyanın
  türü biliniyorsa). Ada önce öndeki sekmeye, sonra sıradaki sekmelere sorar;
  Araçlar Dosya rafından önce geldiği için, her zaman "evet" dese rafın
  bırakılan her resmi onun olurdu. Başka bir sekmedeyken bırakma eskisi gibi
  rafa gider.
- **Okunan biçimler ve nereye:** resimler (png, jpg/jpeg, heic/heif,
  tif/tiff, bmp, gif, webp) → PNG, JPG, HEIC, PDF (birkaç resim tek PDF, her
  biri bir sayfa), TIFF, BMP (`ConvertPictures`, ImageIO). Ses (mp3, m4a, wav,
  flac, aac, aiff/aif, caf) → M4A, WAV, FLAC (AVFoundation; en çok iki kanal).
  Film (mp4, mov, m4v, 3gp) → MP4 (sistemin dışa aktarıcısı, en yüksek
  kalite), MP4 720p (kısa kenar en çok 720, `Tools.smallFilm`; saniyedeki bit
  sayısı `Tools.smallFilmRate` ile hesaplanır), M4A, WAV. Belge (docx, doc, rtf, odt, txt) → PDF
  (TextKit ile A4, 1 inç kenar boşluğu; en çok 3000 sayfa), Word, Metin, RTF,
  JPG, PNG (`ConvertDocuments`, AppKit'in belge okuyucuları). PDF → Metin, JPG,
  PNG (PDFKit ve Core Graphics). Tablo (xlsx, xls, xlsm, ods, csv) → PDF,
  Excel, CSV (her sayfa için bir dosya) ve sunum (pptx, ppt, pptm, ppsx, pps,
  odp) → PDF, PowerPoint, JPG, PNG ile PDF → Word: **yalnızca LibreOffice
  varsa** (`ConvertOffice`; sunumdan JPG/PNG önce PDF yapılıp sayfaları
  çizilir).
- **Bilinçli kayıplar:** HTML ve web arşivi hiç okunmaz (okuyucusu internetten
  bir şey yükleyebilir). Word dosyası AppKit'in okuyucusuyla okunur: metin,
  yazı tipi, renk, kalın/italik, paragraf, liste ve basit tablo kalır; içindeki
  resimler, başlık/altbilgi, dipnot, sütun ve sayfa düzeni kalmaz. Bir resmin
  kendi verisi (makine, yer, tarih) taşınmaz; yönü pikseline uygulanır. Hareketli
  bir GIF'ten ilk kare alınır. Bir film ya da ses dosyası, başka yerde adı geçen
  ortam getirilmeyecek biçimde açılır. HEIC yazamayan bir Mac'te HEIC
  "yazılamadı" der.
- **Sonuç nereye:** her iş `workFolder()`'da yapılır, sonra `deliver` ile
  **asıl dosyanın yanına** ya da kullanıcının "Choose a folder…" ile seçtiği
  klasöre konur. Asıl dosya yalnızca okunur. Ad asıl dosyanın adından gelir
  ("report.pdf", "report 2.pdf"). Bir dosyadan birkaç sonuç çıkıyorsa (PDF ya da
  belgenin sayfaları, tablonun her sayfası) asıl dosyanın adını taşıyan bir
  klasöre konur ("report/report 01.png", `Tools.partName`,
  `Tools.sheetFileName`). Klasör yazılamıyorsa iş, yapılmadan önce
  (uzun bir film boşuna işlenmesin diye) `needsFolder` ile durur ve sekme
  klasör seçtirir. Durdurulan ya da başarısız iş kullanıcının klasöründe hiçbir
  şey bırakmaz.
- **LibreOffice** (`ConvertOffice`): asıl dosyanın bir **kopyası** iş
  klasöründe `source` adıyla yapılır; `soffice` `--headless --norestore
  --nolockcheck` ve iş klasörünün içindeki kendi ayar klasörüyle
  (`-env:UserInstallation=`) çalışır, böylece kullanıcının açık LibreOffice'i
  ne etkilenir ne beklenir. Çıkan dosya yine iş klasöründen `deliver` ile
  teslim edilir.
- **Nedenler** (`Tools.Why`, `ConvertRules.swift`): kullanıcının dilinde cümle;
  ayrıntı İngilizce olarak günlüğe gider ve **hiçbir dosya adı ya da yol
  içermez**.
- **Sekme kapalıyken** yalnızca dönüştürücünün durumu vardır; küçük resimler
  sekme açılınca okunur, kapanınca bırakılır. Çalışan iş ada kapalıyken de
  sürer ve bitince bir pop-up söyler ("Converted", "Not all converted", "Not
  converted"; kapalıyken `canWait`).

### Testte

- `FakeHost` her çizim testine betikli `runner`, `screen`, `picker` ve
  `converter`'ı koyar (`ScriptedRunner`, `ScriptedScreen`, `ScriptedPicker`,
  `ScriptedConverter`): hiçbir program başlamaz, ekran okunmaz, macOS'in
  penceresi açılmaz, hiçbir dosya dönüştürülmez. Gerçek dönüştürücüyü
  `ConvertTests` adıyla ister ve testin kendi klasöründeki uydurma dosyalarda
  çalıştırır.
- `--e2e`'de betikli: `runner`, `screen`, `picker`. **Gerçek:** `MacConverter`
  (betikli bir `runner`'ın arkasında): uçtan uca testler kendi yaptıkları
  uydurma resimleri gerçekten dönüştürür, hiçbir program başlamaz; `service`
  komutu `runner` ne istendiğini bildirir ve bu hep boştur (bölüm 16).
  Ekran görüntüsü klasörü veri klasörünün içindedir.
- `CONDU_LIVE_SCREEN=1`: gerçek `MacRunner` ile gerçek `screencapture`'ı ekranın
  sol üst köşesinde 8 × 8 noktalık bir kare için çalıştıran ve resmi silen tek
  test. 2026-12-18'de elle çalıştırıldı: 16 × 16 pikselik bir PNG yazıldı.

### Gerçeğine karşı çalıştırılmayanlar

- Condu'nun kendisi için **gerçek Ekran Kaydı akışı:** macOS'in sorusu, izni
  vermek, gereken yeniden başlatma ve Condu adına alınan resmin başka
  uygulamaların pencerelerini gösterip göstermediği. (Canlı test aracı, izni
  zaten olan test koşucusundan çalıştırdı.)
- macOS'in gerçek seçicisinin (`screencapture -i`) Condu tarafından
  başlatılması, 0,4 sn'nin adanın resimde olmaması için yetip yetmediği ve
  birden çok ekranla tam ekran (`-D`).
- Ekran görüntüsü tuşunun kendisi, macOS'in dosya penceresi, Finder'dan
  bırakma ve bir ekran görüntüsünü gerçek fareyle dışarı sürükleme.
- **LibreOffice:** test Mac'inde kurulu değil; gerçek program hiç çalışmadı.
  Yalnızca Condu'nun tarafı kanıtlandı (bağımsız değişkenler, kopya, ayar
  klasörü, süre sınırı, kullanıcının durdurması, çıkanı alma, teslim), LibreOffice'i
  oynayan bir taklitle.
- Gerçek dünyadaki dosyalar: dönüşümler testlerin kendi yaptığı dosyalarla
  (küçük resimler, bir saniyelik film, yarım saniyelik ses, kısa belge ve PDF)
  sınandı; bir makinenin HEIC'i, uzun bir film, büyük bir PDF ya da Word'ün
  yaptığı bir `.doc` denenmedi. HEIC yazamayan bir Mac denenmedi.
- Sonucun Masaüstü, Belgeler ya da İndirilenler'deki bir asıl dosyanın yanına
  konulduğunda macOS'in bir kez soracağı soru görülmedi.

### Kaynak projeden bilinçli sapmalar

- **Ekran görüntüsü için kendi seçicimiz yoktur;** macOS'in kendi aracı ve
  kendi seçici arayüzü kullanılır (alan, Boşluk ile pencere). Kaynak kendi
  bölge seçicisini çizer ve ekranı kendisi okur. Condu ekranı hiç okumaz.
- **MP3 yazılamaz** ve soluk gösterilir; macOS'te kodlayıcı yoktur ve uygulama
  10 MB sınırı ile üçüncü taraf kod kuralı yüzünden bir tane taşımaz.
- **Tablo ve sunum dönüşümü yalnızca LibreOffice varsa** çalışır; macOS'in bu
  biçimleri okuyan bir çerçevesi yoktur. Yoksa sekme bunu söyler ve indirme
  sayfasını tarayıcıda açan bir çip sunar.
- **Sonuç her zaman asıl dosyanın yanına** (ya da seçilen klasöre) yazılır ve
  hiçbir şey ezilmez; sabit bir çıktı klasörü ve her seferinde bir kaydetme
  penceresi yoktur.
- **Bırakma yalnızca sekme önde iken alınır;** başka sekmede Dosya rafına gider.

## 22. Planlanan bağdaştırıcılar

Aşağıdakinin hiçbiri henüz yazılmadı (yazılmış olanlar bölüm 17'deki
tablodadır). Her biri bir protokolün arkasında duracak ve `host.services`
üzerinden alınacak. Hepsi public API'dir.

| Özellik | macOS tarafı | Faz |
|---|---|---|
| Güncelleme | CryptoKit P-256 imza doğrulama | 6 |

Oturum açılışında başlatma bağdaştırıcısı (`System/LoginItem.swift`) yazıldı:
macOS 13+'da `SMAppService.mainApp`, 11–12'de `FileGate` üzerinden yazılan
kullanıcı LaunchAgent'ı. Henüz sınanmadı.

## 23. Uyumluluk stratejisi

Hedef: Apple Silicon'un çalıştırabildiği her macOS (11.0 ve sonrası).

- **Derleyici zorlar.** Dağıtım hedefi 11.0 olduğu için daha yeni bir API
  `#available` olmadan derlenmez. Bugünkü korumalar: çentik ölçümü (12.0),
  `SMAppService` (13.0), Sistem Ayarları sayfalarının yeni adresleri (13.0).
  SVG okumak için sistemin 13.0'da gelen desteği yerine kendi okuyucumuz
  kullanılır, böylece logolar her sürümde aynı yoldan çizilir.
- **`check-compat.sh` doğrular:** ikili yalnızca arm64; `minos` 11.0; private
  framework bağlantısı yok; bağlanan her şey `/System/Library/Frameworks/` ya da
  `/usr/lib/` altında; `libswift_Concurrency` yok.
- **SF Symbols yedekli.** Simge adları liste olarak verilir; bu macOS'te olan
  ilki kullanılır.
- **Yerleşim sabit verilerle sınanır.** `PlacementTests` dört çentikli, altı
  çentiksiz ekran tanımıyla her boyutu denetler. Bunlardan yalnızca MacBook Air
  M2 gerçek ölçümdür; diğerleri mantığı sınar, gerçeği kanıtlamaz.

Faz 3'ün kullandığı API'lerin hepsi macOS 11'de vardır (`URLSession`,
`NSWorkspace`'in masaüstü çağrıları, ImageIO, CryptoKit); bu fazda yeni bir
`#available` koruması gerekmedi.

Faz 4'ün kullandıkları da macOS 11'de vardır (Core Audio, CoreWLAN,
IOBluetooth, I/O Kit, libproc, `CGEventTap`, `NSAppleScript`, SQLite3,
`NSRunningApplication`); yeni bir sürüm koruması gerekmedi. `check-compat.sh`
kapıda "43 public kitaplık" dedi (Faz 3'te 39). Sürüme bağlı olan iki şey
koda değil macOS'e aittir ve denenmedi: Bildirim Merkezi veritabanının yeri
ve düzeni (iki yer denenir, düzen uymazsa sekme söyler) ve Sistem
Ayarları'nın gizlilik sayfalarının adresleri.

Faz 5'in kullandıkları da macOS 11'de vardır (ImageIO'nun yazma tarafı,
AVFoundation'ın eşzamanlı iz soruları, PDFKit, AppKit'in belge okuyucuları,
`NSOpenPanel`, `CGPreflightScreenCaptureAccess` ve `CGRequestScreenCaptureAccess`,
`renamex_np`, `Process`); yeni bir sürüm koruması gerekmedi.
AVAsset'in iz sorularının `async/await` kullanan yenileri (macOS 12+)
kullanılmaz (kural 8): eşzamanlı olanlar iş kuyruğunda çağrılır.
`check-compat.sh` kapıda "50 public kitaplık" dedi (Faz 4'te 43; beş yenisi
AVFoundation ve PDFKit'in Swift katmanlarıdır, macOS'in parçasıdır ve pakette
yoktur). Bir Mac'in HEIC yazıp yazamadığı koda değil makineye bağlıdır
(`ConvertPictures.canWrite`) ve denenmedi.

**Kanıtlanmayan:** uygulama yalnızca MacBook Air M2 (Mac14,2), macOS 26.3.1
üzerinde çalıştırıldı. macOS 11–15'te ve başka modellerde gerçek çalıştırma
yapılmadı; denetim listesi [TEST-PLANI.md](TEST-PLANI.md) içindedir.

## 24. Derleme ve paketleme

`scripts/build-app.sh`:

1. `swift build -c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone`.
   İkilinin yeri araç zincirine göre değişir (`.build/arm64-apple-macosx/release`,
   XCBuild'de `.build/apple/Products/Release`, Swift Build'de
   `.build/out/Products/Release`); betik yolu `--show-bin-path` ile SwiftPM'e
   sorar. Derleme başarısızsa betik durur: önceki derlemeden kalan program
   paketlenmez.
2. `build/Condu.app` kurulur: ikili (`strip -x`), sürümü `Version.swift`'ten
   alınmış `Info.plist`, `lang/`, varsa `brands/` ve `AppIcon.icns`.
3. İmza: kullanıcının anahtar zincirinde "Condu Local Signing" varsa onunla
   (`make signing` bir kez oluşturur), yoksa geçici (ad hoc); `CONDU_SIGN=-`
   geçici olanı ister. Hardened runtime, tek yetki: Apple Events. macOS izinleri
   imzanın gereğine (`designated requirement`) bağlar: geçici imzada bu,
   derlemenin kendi özetidir (her derleme başka uygulamadır), sertifikayla paket
   kimliği ve sertifikadır (izin derlemeden derlemeye kalır). Anahtar Zinciri
   böyle değildir: Apple takımı olmayan uygulamada anahtarı yine derlemeye
   bağlar; "Unlock…" her derlemeden sonra gerekir.

`.zip` ve `.dmg` paketleme ile bellek/işlemci ölçümü Faz 6'dadır.
