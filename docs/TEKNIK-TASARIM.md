# Teknik tasarım

Bu belge Condu'nun **bugün kodda olan** tasarımını anlatır; sırada ne olduğu
[ROADMAP.md](ROADMAP.md) içindedir. Kod değişince bu belge de değişmelidir.

Burada yalnızca *nasıl* yazılıdır. Kararların nedeni [adr/](adr/), izinler ve
koruma katmanları [SECURITY.md](../SECURITY.md), internete ne gittiği ve neyin
saklandığı [PRIVACY.md](PRIVACY.md), kaynak projeden farklar
[ANALIZ.md](ANALIZ.md), testler [TEST-PLANI.md](TEST-PLANI.md), gerçeğine karşı
neyin denenmediği [STATUS.md](STATUS.md) içindedir.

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

`Package.swift`: araç sürümü 5.9, `platforms: [.macOS(.v12)]`, bağımlılık yok.
Bağlanılan sistem çerçevelerinin hepsi macOS'in kendi parçasıdır; hangisinin ne
için kullanıldığı bölüm 17'deki bağdaştırıcı tablosundadır.

## 2. İş parçacığı modeli

- Her şey ana iş parçacığında yaşar: `ConduApp`, `IslandController`, sekmeler,
  çizim, ayar okuma.
- Zamanlayıcılar `Timer`, dosya izleme ve denetim soketi `DispatchSource`
  (kuyruk `.main`) ile yapılır.
- Yavaş iş (ağ, resim okuma ve kesme, disk taraması; Faz 4 ile Mac'in
  ölçülmesi, ağ taraması, Bluetooth bağlama, Bildirim Merkezi'nin okunması)
  arka `DispatchQueue`'da yapılır ve sonucu ana kuyruğa döner. Uygulamalara
  gönderilen Apple Event'ler de yanıtını orada bekler (bölüm 20). Bunun olağan yolu `Work`'tür (bölüm 19): `work.run` arka
  planda, `work.inTurn` sırayla tek tek, `work.main` ana kuyruğa dönüş. Uygulama
  listesinin okunması, sürücü çıkarma, çalara sorulan sorular ve küçük filmin
  kodlanması kendi kuyruklarındadır. `PanelHost.redraw()`, `show(_:)` ve
  `liveChanged()` her iş parçacığından çağrılabilir; kendileri ana kuyruğa
  geçer.
- Ağ isteği ana iş parçacığında yapılamaz: `URLNet` böyle bir isteği reddeder.
  Bağdaştırıcılar (`net`, `work`, `desktop`) ana iş parçacığında alınır ve arka
  plana taşınır; `Services` sözlüğü kilitli değildir.
- `async/await` kullanılmaz: arka plan işi her yerde kuyruklarla yapılır.
  `check-compat.sh` ikilinin ona bağlanmadığını denetler.
- `FileGate` ve `I18n` kilitlidir (`NSLock`); arka iş parçacığından kullanılabilir.

Plandaki `AppEvent` türü (kaynaktaki gibi tek bir olay kuyruğu) kodda yok; şimdiye
kadar gereken her şey doğrudan geri çağrılarla çözüldü.

## 3. Başlangıç akışı

`ConduApp.main()` (`Sources/ConduKit/App/ConduApp.swift`):

1. `LaunchOptions.parse` (`ConduCore`): `--data-dir <klasör>`, `--settings`, `--version`,
   `--help`, `--e2e <soket>`, `--replaces <süreç>`. Bilinmeyen argümanda yardım
   yazılır, çıkış kodu 2.
   macOS'in kendi eklediği argümanlar (`-NS…`, `-psn…`, `-Apple…`) yok sayılır.
2. **Tek kopya:** `--data-dir` ve `--e2e` verilmemişse ve aynı paket kimliğiyle
   başka bir kopya çalışıyorsa, ona "Ayarlar'ı aç" dağıtık bildirimi gönderilir ve
   yeni kopya çıkar. "Restart Condu" yeni kopyayı eskisi daha çalışırken başlatır ve
   ona `--replaces` ile eskinin süreç numarasını verir; o kopya sayılmaz.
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
   başlatıcısı, ekran okuyucusu ve dosya seçicisi ile mühür yerine betikli
   olanları (bölüm 20 ve 21); dönüştürücü gerçektir.
6. `AppServices.start`: genel kısayolları kaydeder, oturum açılışında
   başlatmayı izler (bölüm 14 ve 22), masaüstü resminden renk almayı kurar
   (Condu'nun "masaüstü değişti" bildirimi, etkin Space değişimi ve uyanma
   dinlenir; yalnızca `theme = "wallpaper"` iken bir şey yapılır),
   Mac'ten gelen pop-up'ları başlatır (`SystemPopups`, bölüm 20) ve
   güncelleyiciyi kurar (bölüm 22); ayar değişince
   `AppServices.configChanged` hepsini yeniden uyarlar.
7. `--e2e` verildiyse `ControlServer` açılır. `--settings` verildiyse Ayarlar.

Çıkışta: `AppServices.stop()`, `island.shutdown()`, `store.stop()`,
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

- **Çentik:** `safeAreaInsets.top > 0` ise ve
  `auxiliaryTopLeftArea` ile `auxiliaryTopRightArea` varsa, çentik bu iki alanın
  arasında kalan yerdir; yüksekliği `safeAreaInsets.top`.
- **Menü çubuğu yüksekliği:** `frame.maxY − visibleFrame.maxY`.
- Ölçek, yerleşik ekran mı, ana ekran mı.

Hiçbir yerde model adı ya da model tablosu yoktur. Yeni çıkan bir Mac, ekranı ne
bildiriyorsa ona göre yerleşir.

### Hangi ekran

`Placement.pickScreen`: `general.follow` değeri `follow` ise imlecin olduğu
ekran, `primary` ise ana ekran, `fixed` ise `general.fixed_screen` ile adı verilen
ekran (yoksa ana ekran). Birden çok ekran varken ve `follow` seçiliyken, ada
kapalıyken 0,6 saniyede bir imlecin hangi ekranda olduğuna bakılır; tek ekranda bu
zamanlayıcı yoktur, ikinci ekran takılınca kurulur ve çıkarılınca durur. Ekran düzeni, etkin Space ve öndeki uygulama değişince
0,35 sn beklenip yeniden yerleşilir.

### Kimse bakmıyorken

`IslandController.away`: ekranlar uyuyor ya da başka bir kullanıcının oturumu önde (`NSWorkspace`'in dört bildirimi).
`onView`: ada görünebilir; kimse yokken, gizliyken ve duraklatılmışken değil. İkisinden biri değişince sekmelere
`viewChanged()`, sekme olmayanlara `awayChanged` bildirimi gider (saat değişince ve Mac uyanınca da `viewChanged()`).
Ekranlar uyurken gelen pop-up dönüşte gösterilir. Kimse yokken ve Mac kilitlenince açık ada kapanır.
Uyanış bildirimi kaçarsa bir sonraki bakışta (`lookAround`) ekranın açık olduğu görülür.

### Boyutlar

`Placement.size` her `SizeClass` için genişlik ve yükseklik verir. "Asılı" ada
(`shape = auto` ya da `hanging`) üst kenara yapışıktır ve iki yanında 12
noktalık kavisli "omuz" vardır; "yüzen" ada (`floating`) menü çubuğunun altında,
`top_offset` kadar aşağıda durur ve omuzsuzdur.

| Boyut | Çentikli (asılı) | Çentiksiz |
|---|---|---|
| `slim` (ince çizgi) | çentiğin kendisi | `slim_w` × `slim_h` (2–12 arası) |
| `edge` (yalnızca kenar çizgisi) | çentik + omuzlar; çentikten 3 yüksek | yok: `slim` |
| `idle` (saat) | çentik + 2×62 + omuzlar; çentik yüksekliği | en fazla 148 + omuzlar; en fazla 30 yüksek |
| `collapsed` (boş hap) | çentik + 2×40 + omuzlar; çentikten 3 yüksek | `collapsed_w` × kapalı yükseklik |
| `music` | çentik + 2×(40+75) + omuzlar; çentikten 3 yüksek | `collapsed_w` + 150 |
| `level` (seviye pop-up'ı) | çentik + 2×92 + omuzlar | 230 + omuzlar × en az 38 |
| `popup` (ileti) | en az 380 + omuzlar; çentik + 60 yüksek | 380 + omuzlar × 60 |
| `expanded` (açık) | en az 520 genişlik; çentik + `expanded_h` − 34 | en az 520 × `expanded_h` |

- Kapalı yükseklik: çentikte çentiğin yüksekliği; çentiksizde menü çubuğununki
  (en fazla 40); menü çubuğu gizliyse `collapsed_h` (en fazla 30); yüzen adada
  `collapsed_h`.
- Hiçbir boyut ekrandan taşmaz: genişlik en fazla ekran − 16, yükseklik adanın
  altında 8 nokta kalacak kadar, sol kenar ekran içinde kalacak şekilde kırpılır. Ada çentiğin ortasına, çentik yoksa ekranın
  ortasına hizalanır.
- **Menü çubuğuna yer.** Kapalı ada (`idle`, `collapsed`, `music`), öndeki
  uygulamanın menülerinin ya da menü çubuğu simgelerinin üstüne binecekse
  `Placement.roomy` bir küçüğüne geçer: müzik önce başlığını bırakır
  (`collapsed`), sonra hepsi `slim`'e, çentikte çentiğin kendisine iner; canlı bir şey varsa çentikte
  `edge`'e: altında kenar çizgisi kalır. Pop-up'lar
  ve açık ada sürdükleri kadar örter; yüzen ada menü çubuğunun altında olduğu için
  hiç inmez. Yalnızca gövde sayılır: omuz, macOS'in bir menünün adının çevresinde
  bıraktığı paya değebilir (VS Code'un son menüsünde ölçüldü). Neyin dolu olduğunu `Screens.menuBarTaken` arka planda ölçer: simgeler
  `CGWindowListCopyWindowInfo`'daki menü çubuğu katmanındaki pencereler (izinsiz;
  macOS 26'da hepsi Denetim Merkezi'nin; macOS 27'de çubuğu `MenuBarAgent` tek
  pencere olarak çizer: orada onun Erişilebilirlik ağacındaki `AXMenuBar`'ın sol
  ucu okunur, hap ve "«" düğmesi de içindedir), menüler
  `NSWorkspace.menuBarOwningApplication` uygulamasının Erişilebilirlik ağacındaki
  menü çubuğu öğeleri (yalnızca `Trust.full` evetse). Yalnızca yer ve
  boyut okunur. Öndeki uygulama, Space ya da ekran değişince bakılır; macOS 27'de
  izinle, çubukta bir şey kayınca da (`Screens.menuBarWatch`, bir `AXObserver`). Geç gelen
  eski bir yanıt sayılmaz. Uçtan uca testte `menubar` komutu söyler.
- `IslandLayout` ayrıca şunları verir: `leftEar` ve `rightEar` (çentiğin iki
  yanındaki ya da hapın iki yarısındaki yer), `topInset` (açık adada çentiğin
  kapladığı yükseklik), `tabRooms` (sekmelerin durduğu yer: çentiğin iki yanı ya da
  üstte 34 noktalık tek sıra), `tabGround` (sekmelerin altında kalan bütün ada) ve
  `tabBody` (sekmenin çizdiği alan; çentikli ve çentiksiz ekranda aynı boyda).
- **Sekmeler** (`TabRow`): yarısı çentiğin solunda, yarısı sağında; yer yalnızca
  sayılarına bağlıdır, biri açılınca hiçbiri kaymaz.
- **Kenar çizgisi** (`IslandEdge`): sekme `p.edge(value, action)` ile ister, ada
  kendi alt kenarına çizer; eylem verilmişse alt 14 nokta sürüklenir. Çentiğin
  arkasında piksel olmadığı için kapalı ada bir şarkı ya da sayaç varken çentiğin 3
  nokta altına iner (`Placement.edgeH`).
- Ölçülen örnek, MacBook Air M2 (ekran 1470×956, çentik 179×32): kapalı hap
  `(594, 0, 283, 35)`, açık ada `(405, 0, 660, 258)`, içerik alanı 636×226.
  `PlacementTests.theMeasuredMacBookAirM2IsPlacedExactly` bunu sabitler.

## 6. Görünürlük ve imleç

`PresenceRules` (`ConduCore/Presence.swift`):

- `presence`: duraklatılmışsa, ekranın resmi çekiliyorsa ya da (tam ekran ve `hide_in_fullscreen`) ise
  `hidden`, değilse `normal`. Gizliyken açık ada kapanır ve pencere ekrandan
  kaldırılır; tek istisna tam ekranda ses tuşuna verilen yanıttır (bölüm 9).
- `restSize`: kapalı adanın boyutu. Canlı bir şey yoksa `idle` ayarına göre
  `slim` (line, hidden), `idle` (clock) ya da `collapsed` (pill). Canlı bir şey
  (müzik) varsa `music_line` → `slim`, `music_title` → `music`, yoksa `collapsed`.
  Çalışan sayaca başlık gerekmez: ada `collapsed` boyutunda kalır ve sekmenin `drawClosed`
  çizimini gösterir.
- **Hangisi görünür** (`IslandController.livePanel`): kullanıcının sırasındaki ilk canlı sekme;
  takvim en sonda, çünkü onu kimse başlatmadı. Takvim, sıradaki etkinliğe ya da
  hatırlatıcıya bir saat kala canlıdır (`CalendarPanel.lookAhead`: o saatte dakikada bir,
  öncesinde yalnızca o saatin başında bakar). `idle` ince çizgi ya da gizliyse gösterilmez.
- `idle = "auto"` (varsayılan) saattir; macOS 27'de izin yokken, ada kenardan sarkıyorsa
  ince çizgidir (`Idle.resolved`, `Screens.seesIcons`).
- `unseen`: `idle = "hidden"` iken hiçbir şey çizilmez, ama pencere ince çizginin
  yerinde durur; oraya gelen imleç adayı açar.

Tam ekran denetimi (`Screens.isFullscreen`): ekrandaki pencereler
`CGWindowListCopyWindowInfo` ile listelenir, kararı `PresenceRules.isFullscreen`
verir. macOS'in o ekrana serdiği tam ekran arka planı (Dock sürecinin, masaüstü
resminin bir üst katmanındaki penceresi) varsa tam ekrandır; bu işaret yoksa,
menü çubuğu penceresi olmayan ve bir pencerenin kapladığı ekran. Menü çubuğu tek
başına işaret değildir: çentikli ekranda penceresi tam ekranda da durur. Yalnızca
sınırlar, katman ve sahibin süreç numarası okunur; pencere adı okunmaz, bu yüzden
Ekran Kaydı izni gerekmez.

İmleç bir `NSTrackingArea` ile izlenir (`mouseEntered/Exited/Moved`); kapalıyken
imleç yoklanmaz. `HoverDwell` imlecin `hover_delay_ms` (varsayılan 250) kadar
durmasını bekler. İmlecin üzerinde olup olmadığına adanın ait olduğu
yere göre karar verilir (`IslandController.pointerMoved`), pencereye göre değil: kapanan ada
0,25 saniyede kapanmış görünür, penceresi 0,6 saniye açık boyda kalır. Ada, duran bir
imlecin altına büyürse (pop-up, geri gelen saat) macOS yine de "girdi" der, ama
bu sayılmaz: imleç altındaki pencerenin işindedir, dört noktadan çok kıpırdayınca
adaya gelmiş olur. İmleci izleyip başka ekrandan gelen ada ise onu bekleyenin altına gelmiştir. Ada kapandıktan sonra imleç hâlâ üzerindeyse, bir kez dışarı
çıkmadan yeniden açılmaz. İmleç çıkınca `collapse_delay_ms` (varsayılan 350) sonra
kapanır; bir metin alanı klavyedeyse, dosya sürükleniyorsa ya da sekme
`holdsOpen` diyorsa açık kalır. Ada açıkken başka yere yapılan tıklama onu
hemen kapatır: başka uygulamalardakini genel, Condu'nun kendi pencerelerindekini
(Ayarlar) yerel fare olayı izleyicisi duyar; ikisi de yalnızca ada açıkken kuruludur.

**Dosya sürükleme.** Ada penceresi dosya adreslerini kabul eder
(`registerForDraggedTypes([.fileURL])`). Üzerine dosya sürüklenince ada açılır
ve dosyaları alan sekme öne gelir: `accepts(urls)` önce öndeki sekmeye (ada
kapalıysa en son açık olana), sonra yalnızca Raf'a sorulur. Bugün Araçlar ve Raf
evet der. Ada bu sırada çoğu zaman kapalıdır, çünkü imleç dosyayı almak için
Finder'a gitmiştir; bu yüzden sekmenin "önde miyim" bilgisine bakılmaz. Bırakılınca
`dropped(urls)` çağrılır. Dışarı sürükleme, `p.hit(…, draggable: true)` ile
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
- `ShapeAnim` (aynı dosyada): x, y, genişlik, yükseklik, köşe yarıçapı ve omuz için altı yay.
- Kare zamanlayıcısı 60 Hz'dir ve yalnızca bir şey hareket ederken çalışır; her
  şey durunca iptal edilir. Durağan adada kare zamanlayıcısı çalışmaz; saat
  gösterilirken yalnızca dakika değişince, Mac uyanınca ve saati ayarlanınca
  yeniden çizilir (`timeJumped`).
- İçerik, ada boyutuna ulaştıkça belirir (opaklık ilerlemenin karesi).
- **Ada açılırken sekme her karede çizilmez** (`MovingContent`, `ConduCore/Motion.swift`):
  ilk karede bir resme çizilir (`Painter.picture`, `live: true`), sonraki kareler o
  resmi gösterir; isabet bölgeleri ve metin alanları resmi çizen `Painter`'dan
  gelir. Resim tuvale çizilmez: tuvalin üstünde kendi katmanında durur
  (`IslandController.picture`), opaklığı ve adanın o anki şekline kırpılması
  (maskesi bir `CAShapeLayer`) her karede ayarlanır, işi pencere sunucusu yapar.
  Tuval o karelerde yalnızca adanın şeklini doldurur. Resim yeniden yapılır: biri yeni bir çizim istediyse (`IslandCanvas.asked`;
  AppKit'in `needsDisplay`'i katmanlı bir görünümde bunu söylemez), çizim bir
  hareket karesi değilse, imleç başka bir şeyin üstüne geldiyse. Sekme kendisi
  hareket ediyorsa (`requestFrame`) resim kullanılmaz, her karede çizilir. Ada
  boyutuna varınca, kapanırken ve pop-up'larda her şey eskisi gibidir. Ölçümü
  [footprint.md](footprint.md) içinde.
- **Kareler çizilirken istenen çizim sıradaki kareye biner** (`IslandController.redraw`):
  kare zamanlayıcısı çalışıyorsa `host.redraw()` ayrı bir çizim başlatmaz, yalnızca
  "istendi" diye işaretler (`IslandCanvas.asked`); en geç 1/60 sn sonraki kare onu
  gösterir. Önce her tekerlek olayı sekmeyi bir kez daha çizdiriyordu, liste o
  çizimde ilerlemediği hâlde: kaydırırken saniyede 120 çizim.
- `Scroll`: tekerleğin istediği yere süzülen, sınırlarında duran kaydırma konumu.
- `Now`: her şeyin zamanı okuduğu yer. E2E testleri `Now.offset` ile saati ileri
  sarar; bu yüzden kodda `Date()` yerine `Now.date` kullanılır.

## 8. Çizim: `Painter`, isabet bölgeleri, metin alanları

`IslandCanvas.updateLayer` → `IslandController.draw`: adanın şekli (`IslandShape.path`)
tema rengiyle doldurulur, içerik o şekle kırpılır, sonra `drawContent` boyuta göre
açık adayı, pop-up'ı ya da kapalı adayı çizer.

**Tuval kendi belleğine çizer.** `IslandCanvas` AppKit'in `draw` yolunu kullanmaz:
pencerenin piksel boyutunda `IOSurface`'ler tutar, her çizimi bunlardan birine
yapar (8 bit BGRA, sRGB, önce temizlenir) ve onu katmanının `contents`'ine verir.
**Ekrana giden yüzeye çizilmez:** bir çizim, katmana en son verilen yüzeyi ve
pencere sunucusunun hâlâ elinde tuttuklarını (`isInUse`) almaz; boşta yoksa yenisi
yapılır, çizim hiç beklemez (tıklanabilir bölgeler çizerken bulunur). Dörtten
fazlası, boşalınca bırakılır. Pencere boyut değiştirince yüzeyler yeniden yapılır;
ada kapanınca küçük olanlar kalır. Neden: `draw` yolunda macOS, sık çizilen bir
görünüm için hızlandırılmış çiziminin tamponlarını tutar
([footprint.md](footprint.md)). Yüzey yapılamazsa (`plain`) AppKit'in kendi yoluna
dönülür.

`Painter` (`UI/Painter.swift`) Core Graphics ve Core Text üzerinde küçük bir araç
takımıdır. Koordinatlar nokta cinsindendir, başlangıç sol üsttedir; dikdörtgenler
ve onları bölen işlevler `ConduCore/Geometry.swift` içindedir (`Rect`).

- Şekiller: `fill`, `line`, `polyline`, `circle`, `ring`, `clip`.
- Metin: `text` (dikey ortalar, sığmayanı "…" ile keser), `measure`.
- Resim: `symbol` (SF Symbols; verilen adlardan bu macOS'te olan ilki; hiçbiri
  yoksa küçük bir nokta; rengiyle bir kez bir resme çizilir, sonra o resim
  gösterilir, en çok 400 tanesi tutulur), `image`.
- Denetimler: `button`, `iconButton`, `chip`, `toggle`, `slider`, `progress`,
  `card`, `quiet`, `scroll`, `field`.

Çizim üç yan ürün verir:

1. **`HitMap`:** `p.hit(rect, action)` ile kaydedilen tıklanabilir bölgeler.
   Tıklama en son çizilenden başlayarak eşleştirilir. Kayan listenin dışında
   kalan bölgeler kırpılır. E2E testleri aynı bölgelere adıyla basar; yani testin
   geçtiği yol gerçek tıklamanın yoludur.
2. **`FieldRequest` listesi:** `p.field(...)` ile istenen metin alanları.
   Görünüm çizimden sonra oraya gerçek `NSTextField` (tek satır) ya da
   `NSTextView` (çok satır) yerleştirir; klavye, seçim ve geri alma macOS'ten
   gelir. Pencere açmadan çizilen görselde alan metin olarak çizilir.
   ⌘C, ⌘V, ⌘X, ⌘A, ⌘Z ve ⌃⌘Boşluk, görünmeyen bir ana menüden bulunur
   (`ConduApp.textMenu`); AppKit onları alana menüsüz iletmez. Emoji penceresi
   başka bir sürecindir (`com.apple.CharacterPaletteIM`) ve klavyeyi alır: alan
   bırakılmaz (`IslandWindow.resignKey`), pencere ekrandayken ada açık kalır
   (`Screens.emojiWindow`), kapanınca klavye alana döner.
3. **Taşma kaydı:** `bounds` verildiyse, onun dışına taşan her metin ve alan
   `overflow` listesine yazılır; çizim testleri bu liste boş değilse düşer.

`Painter.picture` aynı kodu pencere olmadan bir bit eşleme çizer; çizim testleri,
E2E'nin `shot` komutu ve README'nin görselleri (`make pictures`) bunu kullanır.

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
- Ada açık, gizli ya da duraklatılmışken, ya da Mac kilitliyken gelen pop-up
  atılır; `canWait` olanı kuyruğa girer (en fazla 8) ve ada boşalınca gösterilir.
  Kilit, macOS'in giriş penceresinin (`com.apple.loginwindow`) öne gelmesinden
  anlaşılır (`Screens.locked`); kuyruk öndeki uygulama değişince de ilerler.
- Adayı gizleyen yalnızca tam ekran bir uygulamaysa (`onlyFullscreen`),
  `overFullscreen` olan pop-up yine gösterilir ve süresi bitince ada yeniden
  kalkar; o sırada ada açılmaz, bekleyenler beklemeyi sürdürür. Bunu yalnızca
  Condu'nun yanıtladığı ses tuşları taşır: macOS'in göstergesi o zaman çıkmaz.
- Bekleyebilen bir pop-up (hatırlatıcı) bekleyemeyen biri (ses) tarafından
  itilmez.
- Süre `popups.duration_ms` (varsayılan 1500); ileti türü bunun üç katı kalır.
- Tıklanan pop-up hemen kalkar; `action` taşıyorsa o yapılır (örneğin
  `tab:calendar` o sekmeyi, `settings:news` Ayarlar'ın o sayfasını açar). İmleç
  üzerinde durunca ada `tab:` ile gösterilen sekmeyle açılır; `settings:` olan
  tıklanmayı bekler ve imleç üzerindeyken süresi dolsa da kalkmaz.

Pop-up üç yerden gelir: sekmelerden (`host.show`: hatırlatıcı, yaklaşan etkinlik,
biten sayaç, "Copied", yeni bildirim, ekran görüntüsünün ve dönüştürmenin sonucu
gibi), Mac'in kendi değişikliklerinden (`SystemPopups`: ses, mikrofon, şarj aleti,
Caps Lock, Wi-Fi, Bluetooth) ve uygulamanın kendisinden (reddedilen kısayol,
güncelleme, yazılamayan `config.toml` gibi).

`word` türünde tek sözcüğe yer vardır ve yalnızca **başlık** çizilir: başlık
durumdur ("Muted", "On", "64%"), gövde neyin durumu olduğunu adlandırır
("Microphone", "Caps Lock") ve çizilmez. Görülmesi gereken, Condu'nun kendi
iletileri (`message` türü ve `canWait`) gösterilirken `IslandController.said`
bildirimi de yayımlanır; Bildirimler sekmesi bunları "Condu" başlığı altında
tutar. Ayarlar'a götüren (`settings:…`) bunun dışındadır: tıklanmazsa iz bırakmadan gider.

## 10. Ayarlar: `config.toml`

- **`TOML.swift`:** `config.toml`'un kullandığı alt küme için okuyucu: tablolar,
  tablo dizileri, dizeler, sayılar, mantıksal değerler, diziler. Tarih ve satır
  içi tablo yok. Hata satır numarasıyla bildirilir.
- **`Config.parse`:** her anahtar isteğe bağlıdır. Bilinmeyen anahtar, yanlış
  tür ve aralık dışı değer `ConfigProblem` olarak toplanır; o anahtar için
  varsayılan (ya da aralığa çekilmiş değer) kullanılır. Dosyanın tümünü
  kullanılmaz kılan bir sorun (söz dizimi hatası, UTF-8 olmayan metin)
  `wholeFile` ile işaretlenir. Sorunlar Ayarlar'ın "About Condu" sayfasında
  gösterilir.
- **`ConfigStore`:** dosyayı açılışta okur; veri klasörünü ve dosyayı
  `DispatchSource` ile izler (kimi düzenleyici yeni dosya yazıp eskisinin üstüne
  taşır, kimi olanın içine yazar). Değişiklik 0,2 sn bekletilip okunur; gerçekten bir şey
  değiştiyse `onChange` çağrılır. Okunup yazılamayan dosyayı (`shut`; dosya
  almayan klasör ya da Condu'nun yeri olmayan bir yere bağ) Ayarlar ve düğmesine
  basılan sekme söyler. Dosya bütünüyle kullanılamıyorsa (`stuck`)
  o an geçerli olan ayarlar kalır (açılışta varsayılanlar, pano geçmişi
  kapalı: yoksa daha uzun bir geçmiş kırpılırdı) ve dosyaya
  hiçbir şey yazılmaz; dosya düzelince her şey kendiliğinden sürer.
- **`ConfigEdit.set`:** metinde tek bir `anahtar = değer` satırını
  değiştirir ya da ekler. Yorumlar, sıra, satır sonu biçimi ve değerin
  ardındaki yorum (`# koyu olsun`) korunur. Eksik tablo dosyanın sonuna eklenir.
- **Güvenlik ağı:** `ConfigStore.set` önce dosyayı yeniden okur (bir
  düzenleyicinin az önce kaydettiği ezilmesin), sonra yeni metni ayrıştırır;
  sorun sayısı artıyorsa ya da dosya bütün olarak okunamaz hale gelecekse
  dosyaya yazmaz.
- **Sekme listesi:** `panels` sırayı ve hangi sekmelerin açık olduğunu tutar.
  Listede olmayan sekme kapalıdır: yeni bir sürümle gelen sekmeyi, kendi listesi
  olan kullanıcı Ayarlar'dan açar.

Tablolar: üst düzey (`theme`, `panels`), `[general]`,
`[island]`, `[popups]`, `[music]`, `[ai]`, `[calendar]`, `[clipboard]`,
`[notifications]`, `[taskmgr]`, `[widgets]`, `[wallpapers]`, `[search]`,
`[screenshots]`, `[update]`, `[themes.<ad>]`. Anahtarların hepsi, varsayılanları ve
aralıklarıyla `ConduCore/Config.swift` içindedir (`Config.read`).

## 11. Temalar

`Theme`: zemin türü (`glass`/`solid`), ton rengi, metin, alt metin, vurgu.
Yerleşik takımlar: wallpaper, petrol, glass, mono, black, graphite, light, ocean,
forest, sunset, rose, violet. Varsayılan `petrol`dür (limon vurgulu); 0.3.0'dan
önceki varsayılanın adı `auto` da onu verir. Açık takımın vurgusu koyu limondur,
çünkü parlağı beyazda okunmaz.

- `[themes.<ad>]` ile kullanıcı kendi takımını tanımlar.
- `island.opacity` (20–100) herhangi bir takımı o kadar opak yapar; 100 düz
  renktir.
- `general.system_accent` açıksa ve takımın kendi vurgusu yoksa Mac'in vurgu rengi
  kullanılır; renk değişince ada yeniden çizilir.
- Açık renkli takımda cam ve pencere görünümü `aqua`, koyuda `darkAqua` olur.
- `theme = "wallpaper"` renklerini masaüstünün resminden alır (bölüm 19). Resim
  okunamıyorsa (ya da henüz bakılmadıysa) takım varsayılan görünümdedir.

## 12. `FileGate`, `Kept`, `Log`

- **`FileGate`** uygulamanın yazdığı, taşıdığı ve sildiği her dosyanın geçtiği tek
  kapıdır. Kabul ve ret listesi ile gerekçesi [SECURITY.md](../SECURITY.md) ve
  [ADR 0004](adr/0004-sandbox-yerine-filegate.md) içindedir. Yollar bağlantılar
  izlenerek çözülür (henüz var olmayan son parçalar dahil).
- **`Kept<T>`** veri klasöründeki küçük bir JSON dosyasıdır: `load(fallback)`,
  `save`. Yazma atomiktir. Çözülemeyen ya da açılamayan dosya `.bad` uzantısıyla
  kenara alınır ve varsayılan döner; kullanıcının verisi sessizce silinmez. Bugünkü
  dosyalar: `state.json` (son açık sekme, son çalışan sürüm, haber verilen yeni sürüm, sekme seçiminin bekleyip beklemediği), `notes.json`, `todos.json`,
  `reminders.json`, `search.json`, `shelf.json`, `clipboard.json`, `timer.json`,
  `calendars.json` (takip edilen takvimler; bağlantı mühürlü), `apps.json`
  (Arama'nın uygulama satırı), `screentime.json` (uygulama adları, yolları ve
  milisaniyeler), `controls.json` (yalnızca `{"bluetooth": true}`) ve
  `notices-closed.json` (kapatılan bildirimlerin numarası ve zamanı).
  `Kept` dışında yazılanlar da `FileGate`'ten geçer: panodaki resimler
  (`clipboard/<parmak izi>.png`), `wallpapers/` klasöründekiler
  (`list-<bölüm>.json`, `kept.json`, `small/<resim>.jpg`,
  `<resim>_<genişlik>x<yükseklik>.jpg`) ve, yalnızca `--data-dir` verildiğinde,
  mühür anahtarı (`seal.key`, `writePrivate` ile `0600`).
- Kullanıcının klasörüne giden sonuç önce `workFolder()`'da yapılır, sonra
  `deliver` ile teslim edilir (bölüm 21).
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

On bir dosyanın satırları aynıdır: her metnin satırı hepsinde vardır, hiçbir
metnin kullanmadığı satır yoktur. Bunu iki yer denetler. `scripts/check-lang.py`
`tr` ve `trf`'ye doğrudan yazılan metinleri kaynaktan okur. Veri olarak durup
sonradan çevrilenleri (Ayarlar'ın satırları, sekme adları, izinler) çizim
testleri yakalar: `I18n.asked` sorulan her metni teste söyler, uygulamada boştur
(`Tests/ConduKitTests/Languages.swift`).

Tarihi `DateText` yazar: İngilizcede kendi sırasıyla ("Monday, 7 December"),
öbür dillerde o dilin kalıbını macOS'ten alarak ("7 Aralık Pazartesi", "lunes, 7
de diciembre", "12月7日 月曜日"). Sığmayan yerde elle kısaltılmaz, ayın kısa
yazıldığı kalıp kullanılır.

## 14. Ayarlar penceresi

`SettingsModel` (`ConduCore`) saf veridir: sayfalar, içlerindeki kutular ve
satırlar, her satırın bağlı olduğu tablo ve anahtar, denetim türü (anahtar, seçim,
renkler, kaydırıcı, metin, klasör, ekran, düğme, bilgi). Klasör yazılmaz, menüden macOS'in penceresiyle seçilir;
`FileGate.canDeliver`'ın geçirmediği klasör alınmaz ve ada bunu söyler. `SettingsController` (`ConduKit`) bunu pencereye dizer: solda sayfa listesi, sağda
kutular. Parçalar `SettingsParts.swift`'tedir.

- **Denetimler AppKit'indir,** yalnızca kendilerini çizerler (`DrawnButton`,
  `PillMenu`, `PillSliderCell`): klavye, VoiceOver ve macOS'in menüleri böylece
  çalışır. Elle çizilen bir düğmenin açık mı kapalı mı olduğunu macOS söylemez;
  `DrawnButton.hold` onu VoiceOver'a verir.
- **Renkler** (`SettingsLook`) Mac'in açık ya da koyu görünümüne kendiliğinden uyar;
  pencereye görünüm verilmez. Adanın renkleri bundan ayrıdır.
- **Her sekmenin kendi sayfası vardır** (`SettingsPage.tab`). Listede yoktur; "Tabs"
  seçilince en son bakılan sekmeninki açılır, ötekilere üstteki simge sırasından geçilir.
- **Önizleme** (`IslandPreview`) adanın kendi çizim koduyla çizilir (`Placement`,
  `IslandShape`, `Tabs`, `PopupDrawing.clock`, `IslandEdge`); yalnızca içindeki şarkı
  uydurmadır. Bir kaydırıcı sürüklenirken yalnızca o değişir, dosyaya bırakılınca
  yazılır.
- **Etkisi olmayan satır gösterilmez** (`SettingsModel.idle`): çentikte kapalı adanın
  boyutları, sarkan adada üste uzaklık. "Fine tuning" kutusu kapalı gelir; düğmesi
  yalnızca kendi satırlarını ilk hâline döndürür.

- "Uygula" düğmesi yoktur: her değişiklik `ConfigStore.set` ile hemen dosyaya
  yazılır; ada zaten dosyayı izlediği için kendiliğinden uyar.
- Her değişiklikten sonra açık sayfa yeniden dizilir (`fill`). Klavye, yeni
  dizilen aynı denetime verilir; bir alanda yazılıp bitmemiş metin ve imleç
  kalır (`takeKeyboard`). Bir kaydırıcı sürüklenirken ya da bir menü açıkken
  dizilmez, bırakılınca dizilir. Kapalı pencere yeniden açılınca dizilir.
- Sekme anahtarları `panels` listesini yeniden yazar; sekme, olağan sırasındaki
  yerine eklenir.
- Dosyada karşılığı olmayan satırlar (`action` tablosu) uygulamaya iletilir:
  veri klasörünü Finder'da göstermek, `config.toml`'u açmak.
- **İzin satırı.** macOS izni isteyen satırın `needs` alanı (`Need`,
  `ConduCore/Permission.swift`) vardır; `SettingsModel.line` iznin durumundan
  satırın altındaki yazıyı, işareti ve düğmeyi çıkarır (`NeedLine`). İzin şartsa
  eksikliği uyarıdır; yalnızca ad ekliyorsa (Konum, Bluetooth) bilgidir; ayar
  kapalıyken düğme yoktur. "Permissions" sayfası (`permission` tablosu) bütün
  `Need`'leri sıralar. Durumu ve düğmenin işini `PermissionDesk` (`ConduKit`)
  bilir: `unasked` ise macOS'e sordurur, değilse Sistem Ayarları'nın sayfasını
  açar. Pencere açıkken iki saniyede bir bakılır; değişen bir şey varsa sayfa
  yeniden dizilir ve `SystemPopups` da yeniden bakar.
- Bir kaydırıcının uçları, dosyanın kabul ettiği aralığın uçlarıdır; `config.toml`'daki
  her anahtarın bir satırı ya da satırı olmamasının yazılı bir nedeni vardır
  (`everySliderGoesAsFarAsTheFileDoes`, `everyKeyOfTheFileHasARowOrAReasonNotTo`).
- Bir seçimin değeri yalnızca dosyada adlandırılabiliyorsa (kullanıcının kendi
  teması, bağlı olmayan bir ekran) pencere onu dosyadaki adıyla gösterir.
- `[ai] show` ile `[notifications] mute` birer listedir; pencerede her yardımcı bir
  anahtar (`assistant` tablosu), sessize alınan her uygulama bir düğmedir (`muted`). Boş `show` "hepsi" demek olduğu
  için son yardımcı da kapatılınca `["none"]` yazılır. Sessize alınan uygulamaların
  satırları ayarlardan çıkar (`SettingsModel.pages(config)`): sesi açılanın satırı gider.
- Enlem ve boylam yazılan sayılardır (virgül de olur); boşaltılan alan `""` yazar,
  o da "verilmemiş" demektir.
- "Start when I log in" yalnızca dosyaya yazılır; gerisi bölüm 22'de, "Oturum
  açılışında başlatma" altındadır.

Listedeki sayfalar: General, Island, Tabs, Popups, Keys and help, Permissions, About
Condu. 0.4.0'a kadar on dört sayfaydı ve her sekmenin sayfası listede dururdu.

- **Tuş, basılarak değişir.** "Change" beklemeye geçer (`recording`): basılan tuşları
  pencerenin kendi izleyicisi alır, Condu'nun kayıtlı tuşları o sırada bırakılır
  (`AppServices.holdHotkeys`), yoksa basılan ⌥Space aramayı açardı. `Hotkeys.pressed`
  basılanı `config.toml`'daki yazıya çevirir ve olmayanı nedeniyle geri çevirir: yanında
  ⌃, ⌥ ya da ⌘ olmayan, yalnız ⌘'li, yazıya dökülemeyen. macOS'in vermediği bileşim
  bir an denenerek anlaşılır (`Hotkeys.free`). Yenisi olana kadar eskisi geçerlidir;
  pencere öne geçmekten çıkınca ya da sayfa değişince bekleme biter. macOS'in kendi
  aldığı tuşlar (⌘Space gibi) pencereye hiç gelmez, satır bunu söyler.
- **Bütün ayarlar geri** (`ConfigStore.reset`): önce `config.toml` boş bir ada kopyalanır
  (`config before.toml`, `config before 2.toml`…; hiçbiri üzerine yazılmaz), sonra yenisi
  yazılır. Kopya yazılamazsa hiçbir şey değişmez. `[clipboard]` korunur, çünkü daha az
  yer bir sonraki kopyada geçmişi kırpardı. Okunamayan bir dosyayı da bu düzeltir.

"What's new" satırları uygulamayla gelir (`ConduCore/News.swift`); internete
sorulmaz. Güncellemeden sonraki ilk açılışta `AppServices.start` bir kez pop-up
gösterir: `News.due`, `state.json`'daki sürümle `News.version`'ı karşılaştırır.
0.3.0'dan önceki sürümler numaralarını yazmadığı için orada kalan sekme adı ya da
`--replaces` daha önce kullanıldığını söyler.

**Condu'nun kendi sayfaları** (`Island/OwnPages.swift`) bir sekmenin yerinde durur, ama sekme
sırasında yerleri yoktur. İkisi de birer `Panel`dir; `IslandController.page` doluyken ada sekme
yerine onu çizer, tıklamayı ve tuşu ona verir (`front`), arkadaki sekme açılmış sayılmaz. Ada
kapanınca sayfa gider.

- **İlk açılış** (`FirstPage`): `state.json`'da sürüm ve sekme yoksa, `--replaces` da verilmediyse Condu
  burada ilk kez açılıyordur (`AppServices.start` → `greet`). Pop-up bir dakika kalır
  (`Popup.staysMs`). Sayfa `first`te bekler: sekme adı verilmeden her açılış onu getirir, arama tuşu
  getirmez. "OK" ya da üstteki bir simge bitirir; o zamana kadar `choosing` yazılı kalır. Her tık
  `panels`i hemen yazar; son sekme kapatılamaz.
- **Yeni sürüm** (`UpdatePage`): yalnızca "Condu … is out" pop-up'ından açılır. Her sürüm
  kendiliğinden bir kez söylenir (`told`), "Look now" her zaman söyler.

## 15. Menü çubuğu simgesi

`NSStatusItem`; menüsü her açılışta kurulur: Settings…, Pause the island / Show
the island again (duraklat ya da oynat simgesiyle), Restart Condu, Quit Condu. `general.show_menu_icon` kapalıysa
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
| `type`, `key`, `keyboard`, `scroll`, `drop` | alana yaz; adanın tuşu; uygulamaya gerçek bir tuş basışı gönder (kısayollar için); tekerlek; dosya bırak |
| `shot` | adanın görselini PNG olarak yaz (yol `FileGate`'ten geçer) |
| `popup`, `clock`, `fullscreen`, `menubar`, `lock`, `emoji`, `pause` | pop-up göster; saati ileri sar; tam ekran say; menü çubuğunda dolu yerleri (`told`: çubuk kaydı diye; `sees`: simgeler görülüyor mu) söyle; Mac'i kilitli say; emoji penceresini açık say; duraklat |
| `setting`, `settings`, `config` | bir ayarı pencerenin yaptığı gibi yaz; pencereyi aç/kapat (`page`), izin satırının düğmesine bas (`press`), klasör seçtir (`folder`), sayfadaki bir düğmeye bas (`button`), beklenen tuşa bas (`key`), izin satırlarını döndür (`needs`); geçerli değerler ve sorunlar |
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
söyler ve onlardan ne istendiğini geri verir (`AppServices.e2e`,
`App/E2EServices.swift`; anahtarların aldığı her alan oradadır):

| Anahtar | Ne söylenir | Ne döner |
|---|---|---|
| `usage` | önde hangi uygulama (`front`), neler çalışıyor (`running`), `idleMs`; `say`: `front`, `away`, `back` | `watched` |
| `processes` | uygulamalar (yol, işlemci ms'si, bellek MB'ı; 600 ölçüm üretilir), `endable`, `stubborn` | `quits`, `forced` |
| `notices` | `list` (uygulama, başlık, metin, isteğe bağlı `at`) ya da `problem` (`needsAccess`, `unreadable`); `say` | `reads`, `watched` |
| `music` | çalışan çalarlar (`running`), çaların yanıtı, `notAllowed`, `unasked`, kullanıcının yanıtı (`reply`); `say` ile çaların bildirimi | `sent`, `asked`, `requested`, `surprises`, `watched` |
| `controls` | ses, sessiz, mikrofon, Wi-Fi, ağlar, aygıtlar, çıkışlar, pil, `trusted`, `refusesDark`; `say`: `volume`, `mic`, `wifi`, `bluetooth`, `wireless`, `power`, `key up`, `key down`, `key mute`, `caps on` | `did`, `listening`, `keys`, `took`, gösterilen pop-up |
| `seal` | macOS anahtar için soracak mı (`locked`), kullanıcının yanıtı (`answer`) | `asked`, `locked` |
| `screen` (Faz 5) | `permissionNow` ve `answer` (`allowed`, `unasked`, `refused`; izin şimdi ne ve macOS'in sorusuna ne yanıt verir), `result` (`taken`, `cancelled`, `failed`) | `questions`, `captures` |
| `picker` (Faz 5) | macOS'in dosya penceresinin sıradaki seçimi: `files` (yollar), `folder` (boş dize: vazgeçti) | `asked` |
| `runner` (Faz 5) | hiçbir şey; yalnızca sorulur | `ran`: başlatılması istenen programlar; güncelleme dışında boş olmalıdır |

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

Sekmelerin kimliği, adı, simgeleri ve olağan sırası `ConduCore/PanelID.swift`
içindedir. `PanelFactory.makers` sekme kimliğinden sınıfa gider; kayıt
`PanelRegistry.registerAll()` içindedir. Unutulan bir kayıt teste takılır
(`everyTabIsRegistered`).
Kayıtlı sekmeler (15): `music`, `notes`, `todo`, `calendar`, `ai`, `search`,
`shelf`, `clipboard`, `wallpapers`, `screentime`, `taskmgr`, `notifications`,
`controls`, `tools` (Faz 5), `widgets`.
Ayarlarda kapatılan sekme durdurulur ve bırakılır (`syncPanels`): `stop()`
çağrılır, zamanlayıcıları ve izleyicileri kalmaz.

`Services` bağdaştırıcıların tutulduğu sözlüktür:
`get(anahtar) { gerçeği kur }`; testler önceden sahtesini koyar. Bugünkü
bağdaştırıcılar:

| Erişim | Protokol → gerçeği | macOS tarafı |
|---|---|---|
| `services.searchSources` | `SearchSources` → `MacSearchSources` | uygulama klasörleri, `NSMetadataQuery`, dosya simgeleri |
| `services.files` | `FileLook` → `searchSources`'ın kendisi | bir dosya var mı, klasör mü, simgesi ne |
| `services.pasteboard` | `Clipboard` → `MacPasteboard` | `NSPasteboard` (genel pano ya da `CONDU_PASTEBOARD`) |
| `services.sealer(gate)` | `Sealer` → `KeychainSeal` (testte `ScriptedSeal`) | CryptoKit AES-GCM; anahtar Anahtar Zinciri'nde ya da `seal.key` |
| `services.volumes` | `VolumeSource` → `MacVolumes` | bağlı birimlerin kaynak değerleri; `NSWorkspace.unmountAndEjectDevice` |
| `services.chime` | `Chime` | `NSSound` |
| `services.net` | `NetSource` → `URLNet` (testte `NoNet`, `FakeNet`) | çerezsiz, önbelleksiz `URLSession` |
| `services.work` | `Work` (testte `Work.inline`) | `DispatchQueue` |
| `services.desktop` | `Desktop` → `MacDesktop` (testte `MemoryDesktop`) | `NSWorkspace.desktopImageURL`, `setDesktopImageURL` |
| `services.lyrics` | `LyricsSource` | `net` ve `work` üzerinden LRCLIB; Müzik sekmesi çağırır |
| `services.music` | `MusicSource` → `MacMusic` (testte `ScriptedMusic`) | çalarların dağıtık bildirimleri; Apple Event (`NSAppleEventDescriptor`) |
| `services.audio` | `AudioSource` → `MacAudio` | Core Audio: ana ses düzeyi, sessiz, varsayılan çıkış ve giriş, dinleyiciler |
| `services.wifi` | `WifiSource` → `MacWifi` | CoreWLAN: güç, ağ adı, tarama; CoreLocation yalnızca adlar için izin sormak |
| `services.bluetooth` | `BluetoothSource` → `MacBluetooth` | IOBluetooth: eşleşmiş aygıtlar, bağla, ayır, bağlanma/ayrılma bildirimleri |
| `services.wireless` | `WirelessSource` → `MacWireless` | I/O Registry'nin giriş aygıtları (`IOHIDDevice`) ve Core Audio aygıtları: Bluetooth'la bağlı olanların gelişi ve gidişi, izinsiz ve adsız |
| `services.power` | `PowerSource` → `MacPower` | I/O Kit güç kaynakları |
| `services.appearance` | `AppearanceSource` → `MacAppearance` | `AppleInterfaceStyle` kullanıcı varsayılanını okur; System Events ile değiştirir |
| `services.keys` | `KeySource` → `MacKeys` | `CGEventTap`; `Trust.full` |
| `services.processes` | `ProcessSource` → `MacProcesses` (testte `ScriptedProcesses`) | Mach host istatistikleri, libproc, I/O Kit disk sayaçları, `getifaddrs`; `NSRunningApplication` |
| `services.usage` | `UsageSource` → `MacUsage` (testte `ScriptedUsage`) | `NSWorkspace` bildirimleri, öndeki uygulama, boşta süre, güç iddiaları |
| `services.notices` | `NoticeSource` → `MacNotices` (testte `ScriptedNotices`) | SQLite3 ile salt-okunur veritabanı; dosya sistemi izleyicisi |
| `services.runner` | `Runner` → `MacRunner` (testte `ScriptedRunner`) | `Process`; yalnızca `RunTool` listesindeki üç program (bölüm 21 ve 22) |
| `services.screen` | `ScreenSource` → `MacScreen` (testte `ScriptedScreen`) | `screencapture` (`runner` ile); `CGPreflightScreenCaptureAccess`, `CGRequestScreenCaptureAccess` |
| `services.picker` | `FilePicker` → `MacPicker` (testte `ScriptedPicker`) | `NSOpenPanel` |
| `services.converter(gate)` | `Converter` → `MacConverter` (testte `ScriptedConverter`; `--e2e`'de gerçeği) | ImageIO, AVFoundation, PDFKit, AppKit belge okuyucuları; LibreOffice `runner` ile |

Ses, Wi-Fi, Bluetooth, pil, açık/koyu ve tuşların testteki ikizi tek bir
nesnedir: `ScriptedControls` (`services.scriptControls()` yedisini birden
koyar).
Genel kısayollar (`System/Hotkeys.swift`) bir hizmet değil, tek bir paylaşılan
nesnedir ve `AppServices` tarafından yönetilir.

## 18. Sekmeler (Faz 2)

### Zaman modeli

Takvimdeki bütün zamanlar "1970'ten beri yerel saatin dakikaları"dır
(`WallClock`, `ConduCore/Calendar/Dates.swift`): duvardaki saatin gösterdiği
değer. 18:00'e kurulan hatırlatıcı, saat dilimi ne yaparsa yapsın 18:00'de kalır.
Tek ayrıcalık süre olarak verilen hatırlatıcıdır ("30 dakika sonra"): o bir
süredir, saat değil. Yanında anın kendisi de tutulur (`Reminder.instant`,
1970'ten beri saniye) ve zamanı ona göre gelir; yoksa saatlerin ileri ya da geri
alındığı gece bir saat erken ya da geç söylenirdi.
`Day` ve `Month` saf Gregoryen hesap yapar (gün numarası, hafta günü, altı
haftalık ay ızgarası). Gün ve ay adları `DateText` ile, uygulamanın konuştuğu
dile göre Foundation'dan alınır; 12/24 saat biçimi Mac'in bölge ayarından.

### Notlar

`NotesPanel` + `Notes` (`ConduCore/NotesTodos.swift`). Solda liste (başlık notun
ilk dolu satırıdır), sağda çok satırlı metin alanı. Tek not varken liste çizilmez. İlk dolu satır alanda büyük
görünür (`FieldStyle.titled`, `IslandCanvas.dress`); bu yalnızca harflerin boyudur, metne bir şey
eklenmez. Yazılan, son tuştan 0,5 sn
sonra kaydedilir (`Debounce`); sekme kapanırken ve uygulama çıkarken bekleyen
hemen yazılır. Boş not dosyaya girmez ve aynı anda yalnızca bir boş not olur.
Üzerinde yazılan not listenin başına geçer. En çok 100 not olur; bir notun
uzunluğunun sınırı yoktur, liste her notun yalnızca başını okur.

Yazılamayan (dolu disk) not, görev ya da hatırlatıcı bir kez pop-up ile söylenir;
sekme kapanırken ve uygulama çıkarken yeniden denenir (`Panel.keep`, `keepAgain`).

### Todo

`TodoPanel` + `Todos`. Solda bugün kalanların sayısı ve gecikenler (`Todos.standing`), sağda üstte yazma satırı, altında kayan liste. Silme düğmesi yalnızca imleç satırdayken çizilir, bölgesi hep durur. Satırdaki gün ya
da saat `ReminderWords` ile okunur ve görevin tarihi olur; yazarken anlaşılan
tarih satırın sağında etiket olarak görünür. Okunamayan ya da geçmiş bir zaman
sözcükleri olduğu gibi bırakır, tarihsiz. Yarım kalan satır (Takvim'de de) ada
kapanınca silinmez; eklenince boşalır, uygulama kapanınca gider. Sıra: açık görevler önce (tarihliler
zamanına göre, sonra en yeniler), bitenler sonda ve "N done" altında katlı.
Sınırlar: 300 görev, görev başına 300 karakter. Yalnızca görünen satırlar çizilir.

### Takvim ve hatırlatıcılar

`CalendarPanel` + `ReminderWords` + `ReminderList`.

- **Cümle okuma** (`Calendar/Words.swift`): kaynak projenin `calendar/words.rs`
  dosyasından kural kural taşındı; aynı cümle aynı anlama gelir (tek sapma:
  [ANALIZ.md](ANALIZ.md), bölüm 5). Yalnızca
  İngilizce sözcükleri tanır ("6pm", "tomorrow 9:30", "friday", "in 10 min",
  "tonight"…). Zaman yoksa ya da geçmişse nedenini söyler (`noTime`, `past`) ve
  sekme bunu satırın altında gösterir. Gün adı verilmemişse takvimde seçili gün
  geçerlidir.
- **Liste** (`Calendar/Reminders.swift`): zamana göre sıralı, en fazla 200.
  `takeDue` zamanı gelenleri bir kez verir ve "söylendi" diye işaretler;
  söylenenler takvimde bir hafta daha kalır, sonra düşer.
- **Bekleme:** sekme `start()` içinde yalnızca sıradaki hatırlatıcı için tek bir
  zamanlayıcı kurar; ne kadar uzakta olursa olsun başka yoklama yoktur. (Tek
  istisna: saatlerin geri alındığı gece iki kez görünen bir saat yazılmışsa, gelene
  dek her dakika başında bakılır.) Sistem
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
  `[search] hotkey` ("alt+space" varsayılan) `Hotkeys.parse` ile okunur; harf, kullanıcının
  klavye düzeninde o harfi taşıyan tuştur (`Hotkeys.key(with:in:)`); en az
  bir değiştirici tuş şarttır; boş değer kısayolu kaldırır. Arama sekmesi
  kapalıysa kısayol kaydedilmez. Kayıt özeldir (`kEventHotKeyExclusive`): macOS
  yoksa aynı bileşimi isteyen herkese haber verir, hiçbirini reddetmez. Böylece
  Condu açıkken bileşimi paylaşımlı isteyen uygulama onu duymaz; bileşimi başka bir
  uygulama özel olarak tutuyorsa macOS kaydı reddeder ve ada bunu bir kez, bekleyebilen bir pop-up ile söyler ("The
  Search key doesn't work"). Ayar değişince kayıt yenilenir; reddedilen
  bileşim her ayar değişikliğinde sessizce yeniden denenir (tuşu tutan bırakmış
  olabilir).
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
iki kez girmez); dosyaların kendisine dokunulmaz. Sekme açılırken dosyalara
arka planda bakılır (yanıt vermeyen bir ağ diski adayı bekletmez) ve artık
yerinde olmayanlar düşer; çıkarılmış bir diskteki kalır. Simgesi yalnızca
yerinde bulunan dosyanın sorulur. Üzerine dosya tutulurken (`Panel.filesHeld`) sekme yalnızca nereye bırakılacağını söyler. Tıklama dosyayı Finder'da gösterir. Dışarı sürükleme "Copy"
ya da "Move" kipindedir (kip de dosyada saklanır): Condu yalnızca dosya adresini
verir ve hangi işleme izin verdiğini söyler; kopyalamayı ya da taşımayı
bırakılan uygulama yapar. Taşıma gerçekleştiyse dosya raftan düşer, kopyada
kalır.

### Pano

`ClipboardPanel` + `ClipStore`, `ClipItem` + `Clipboard` (`MacPasteboard`) +
`Sealer` (`KeychainSeal`).

- **İzleme.** macOS pano değişince bildirim vermez; `start()` içinde 0,7 sn'lik
  bir zamanlayıcı `changeCount` sayacına bakar (tolerans 0,3 sn; ekranlar uyurken durur, dönüşte bir kez
  bakılır). Zamanlayıcı
  kurulurken sayaç not edilir: o anda panoda olan şey alınmaz. Sayaç
  değişmiş ama panoda alınacak bir şey yoksa o değişikliğe üç kez daha
  bakılır: kimi uygulamalar panoyu önce boşaltır, kopyalananı bir an sonra,
  sayacı yeniden değiştirmeden koyar (WhatsApp bir resimde yaklaşık 0,2 sn).
  `[clipboard] enabled = false` iken zamanlayıcı yoktur ve hiçbir şey alınmaz.
- **Kartlar.** Geçmiş yana kayar (`Painter.scroll(across:)`), yalnızca görünen kartlar çizilir.
  Küçük resimler kartı dolduracak boyda yapılır (`thumbSide`); en çok `mostThumbs` tanesi
  tutulur, görünenlerden uzak olanlar önce bırakılır.
- **Ne alınır.** Sırayla: dosya adresleri (yalnızca yolları), metin
  (`longestText`'ten uzunu kesilir; tek bir bağlantıysa tür "link"), PNG ya da TIFF
  resim (PNG'ye çevrilir, 24 MB'tan büyüğü alınmaz).
  TIFF'in baytları çevrilmeden önce iş klasöründeki bir dosyaya yazılıp elden
  bırakılır (`ClipboardPanel.pngFromTIFF`, `Bytes`), PNG o dosyadan yapılır ve
  iş klasörü silinir: baytlar çözülmüş resimle aynı anda bellekte durmaz
  ([footprint.md](footprint.md)).
- **İşaretli kopyalar.** `MacPasteboard` gizli ve geçici işaretlerini `concealed`
  ve `transient` olarak bildirir. Hangisinin ne zaman alındığı
  [PRIVACY.md](PRIVACY.md#the-clipboard-history), mühürlenen gizli metne ne
  olduğu [SECURITY.md](../SECURITY.md#secret-data) içindedir.
- **Depo** (`ClipStore`, `clipboard.json`): en yeni önce. Aynı şey yeniden
  kopyalanırsa ikinci kez eklenmez, başa taşınır (iğnesi korunur). İğnelenmemiş
  kayıtlar `max_items` ile, resimler toplam `max_images_mb` ile sınırlanır; en
  eski iğnesizler önce gider. Resimler `clipboard/<SHA-256'nın ilk 10 baytı>.png`
  olarak durur; listede kalmayan resmin dosyası silinir. Listenin hiç tanımadığı
  bir resim (Condu, listeyi yazamadan bitmiştir) bir sonraki başlangıçta silinir;
  okunamayan bir liste kenarda (`.bad`) duruyorsa silinmez, resimler onun
  olabilir.
- **Sekme.** Tür çipleri (All, Text, Links, Pictures, Files, Pinned), arama
  alanı, iğneleme, tek tek silme, iğnesizleri topluca temizleme. Satıra
  tıklamak onu panoya geri koyar, adayı kapatır ve "Copied" der.
- **Mühür** (`Sealer`, `System/Seal.swift`): gizli metni ve takvimlerin
  bağlantılarını mühürler. Anahtarın nerede durduğu, neyin onu koruduğu ve
  macOS'in ne zaman sorduğu [SECURITY.md](../SECURITY.md#secret-data) içindedir.
  Kodda: `seal` ve `open` macOS'e hiç sordurmaz; anahtara sorusuz ulaşılamıyorsa
  nil döner ve `asks` doğru olur. Yalnızca `unlock()` sordurur; yanıtı beklediği
  için arka planda çağrılır.

### Widget'lar

`WidgetsPanel` + `Countdown` (`ConduCore/ShelfClip.swift`) + `VolumeSource`
(`MacVolumes`) + `Chime`.

- **Sürücüler.** Sekme açılınca bağlı birimler arka planda okunur (ad, toplam ve
  boş alan, çıkarılabilir mi; erişilemeyen bir ağ sürücüsü yanıtı uzun süre
  tutabilir); birim takılıp çıkarılınca liste yenilenir
  (`NSWorkspace` bildirimleri, yalnızca sekme açıkken). Tıklama birimi Finder'da
  açar. Çıkarılabilir birimde çıkarma düğmesi vardır; macOS reddederse ada
  "… is in use" der. Doluluk %90'ı geçince turuncu çizilir.
- **Sayaç.** `Countdown`: `idle`, `running`, `paused`, `ended`; 1 dakikadan 24
  saate; hazır süreler 5, 15, 25, 45 dakika; artı ve eksi birer dakika. Zamanlar
  duvar saatinin milisaniyeleridir, bu yüzden Mac uyurken de ilerler ve
  yeniden başlatmadan sonra kaldığı yerden sürer (`timer.json`). Çalışırken
  saniyede bir zamanlayıcı vardır (ekranlar uyurken yalnızca bitişi için), çalışmıyorken hiçbiri. Sekme `isLive` der;
  kapalı ada kalan süreyi gösterir. Bitince "Glass" sistem sesi çalınır ve
  bekleyebilen bir pop-up gösterilir; tıklanınca sekme açılır.
- **Hava durumu.** Kutucuğu (`WeatherTile`) sekme kendisi kurar. Sekme üç
  kutucuk çizer: hava durumu (en geniş), sürücüler, sayaç. Dar
  sayaç kutucuğunda duraklat ve sıfırla düğmeleri sözcük yerine işaret
  gösterir; dar sürücü kutucuğu yalnızca "… free" der. Kutucuğun kendisi bölüm
  19'dadır.

## 19. Faz 3: internetten gelenler

Kullanıcı istemeden hiçbir şey sorulmaz; kime, ne zaman, ne gönderildiği
[PRIVACY.md](PRIVACY.md#what-goes-online) içindeki tablodadır. Karar ve elenen
seçenekler: [ADR 0006](adr/0006-ag-istekleri.md).

### Ağ: `Net` ve `NetRules`

Bütün istekler tek bağdaştırıcıdan geçer: `NetSource` protokolü
(`System/Net.swift`), gerçeği `URLNet`. İki çağrısı vardır:
`bytes(adres, most:)` (istenirse yanıtın ne kadarının geldiğini de söyler) ve
`json(adres)`; ikisi de eşzamanlıdır (çağıranı
bekletir) ve yanlış giden her şeyde `nil` döner. Kurallar saf koddur
(`ConduCore/NetRules.swift`) ve ağsız sınanır.

- **Kurallar** (yalnızca https, çerez ve oturum yok, Condu'nun kendi
  başlıkları, boyut sınırları, adresin günlüğe yazılmaması)
  [SECURITY.md](../SECURITY.md#one-way-out-net) içindedir. Oturum
  `URLSessionConfiguration.ephemeral`'dır; sürüm `Version.swift`'ten gelir.
- **Boyut sınırı:** çağıran en çok kaç bayt istediğini söyler (`most`).
- **Sabır:** istek başına 20 saniye. `Net` kendiliğinden yeniden denemez; ne
  zaman yeniden sorulacağına çağıran karar verir.
- **Ana iş parçacığı:** orada yapılan istek reddedilir (`nil`) ve hata ayıklama
  günlüğüne yazılır.
- **Test kipi:** `URLNet(stub:)` her adresi `NetRules.rewritten` ile
  `http://127.0.0.1:<port>/<gerçek sunucu>/<yol>?<sorgu>` yapar; sahte sunucu
  127.0.0.1'de değilse istek hiç yapılmaz. `NoNet` her şeye `nil` der.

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
  adayı Takvim sekmesinde açar, sekme kapalıysa bunu bir pop-up söyler) "Your
  calendars" listesini sekmenin içinde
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
  (`services.sealer`, bölüm 18). Mühürlenemeyen bağlantı takip edilmez ve sekme
  nedenini söyler; açılamayan kayıt takip edilmez ama dosyada ve listede (kilitle)
  kalır. Anahtar için macOS'in sorması gerekiyorsa (`CalendarFeeds.lock`) sekmede
  rozet ve "Unlock…" düğmeli bir kart görünür. En çok 8 takvim, altı renkten biri.
- **Okuma.** Açılışta bir kez ve sonra her 30 dakikada (`Feeds.every`; tek
  atımlık bir zamanlayıcı, her okumadan sonra yeniden kurulur); sekme açılınca da,
  son okuma 5 dakikadan eskiyse (`Feeds.stale`). Mac uyanınca, son okuma yarım
  saatten eskiyse 20 saniye sonra okunur (`CalendarFeeds.wake`): ağ hemen
  gelmez. Etkinlikler
  yalnızca bellekte durur: bugünden 62 gün geriye, 400 gün ileriye. Yanıt
  vermeyen takvim elindeki etkinlikleri korur (`FeedState.apply`). Hiç
  okunamamış olan (girişte ağ henüz yoktur) dakikada bir, en çok beş kez daha
  sorulur (`Feeds.unreadEvery`). Saat dilimi değişince hepsi yeniden okunur:
  etkinlikler okundukları dilimin saatiyle durur. Hiç takvim
  yokken ne istek ne zamanlayıcı vardır.
- **Etkinlik uyarıları.** Tüm gün sürmeyen bir etkinliği ada 10 dakika önce ve
  başlarken, istenirse 5 dakika önce de söyler (`canWait` olan ileti pop-up'ı;
  tıklanınca Takvim açılır). Bir bakışta etkinlik başına en çok bir uyarı verilir,
  başlangıca en yakını (`Feeds.due`); bekleyen uyarı aynı etkinliğin sonrakine yer
  bırakır. Başlayalı 5 dakika olmamış etkinlik de söylenir (Mac uyumuş olabilir).
  Bunun için saate aralıklarla bakılmaz: `check()` yalnızca sıradaki etkinlik
  uyarı için tek bir zamanlayıcı kurar, ne kadar uzakta olursa olsun. `[calendar]`
  anahtarları: `event_reminders` (10 dk, açık), `event_5_min` (kapalı),
  `event_start` (açık).
- **Ses.** `[calendar] sound` (açık) etkinlik uyarılarına ve hatırlatıcılara
  macOS'in "Ping" sesini ekler. Sesi sekme değil ada çalar, pop-up göründüğü anda
  (`Popup.sound`, `IslandController.ring`): beklemişse ses de beklemiştir. Art arda
  gelenlerde 45 saniyede bir kez çalar. Odak modunu tanımaz: macOS onu izin
  istemeden söylemez.
- **Sekme kapalıyken.** Okuma ve not `start()`/`stop()` içindedir; Takvim
  sekmesi Ayarlar'da kapatılırsa ikisi de durur.

### Takvim dosyası, tekrar kuralları, saat dilimleri

- **`ICS`** (`Calendar/ICS.swift`) iCalendar (RFC 5545) dosyasını okur: katlanmış
  satırlar açılır, iki zaman arasındaki etkinlikler çıkarılır. Zamanlar
  hatırlatıcılarla aynı birimdedir: 1970'ten beri yerel saatin dakikaları
  (`WallClock`). Sınırlar: dosya başına en çok 20 000 etkinlik, tekrar eden bir
  etkinlik en çok 1000 kez serilir, COUNT'lu tekrarları baştan saymak için
  dosya başına en çok 5 milyon güne bakılır (sonrakiler bir kez gösterilir),
  2048 bayttan uzun kural okunmaz, 1900–2200 dışındaki yıllar atılır, bir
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
  yazar ("W. Europe Standard Time"); bunlar koddaki bir tabloyla
  olağan adlara çevrilir. Farkların kendisi her zaman macOS'ten (Foundation)
  gelir.

Tekrar kurallarının nasıl sınandığı [TEST-PLANI.md](TEST-PLANI.md) içindedir.

### Hava durumu kutucuğu

`WeatherTile` (`Panels/WeatherTile.swift`, `SkyPicture` ile) + `Weather`
(`ConduCore/Weather.swift`).

- Yer (ya da Ayarlar'da konumu) yazılana kadar hiçbir şey sorulmaz. "Town or city" alanına yazılıp Return'e
  basılınca yer `[widgets] place` olarak dosyaya yazılır (Esc alanı bırakır).
- Open-Meteo'ya iki istek: önce yerin konumu (`geocoding-api…`, ad ile), sonra
  hava (`api…`, iki ondalığa yuvarlanmış konum ile). Konum bir kez bulunur ve
  bellekte tutulur; yer değişene ya da uygulama kapanana kadar yeniden
  sorulmaz. `[widgets]` altında `latitude` ve `longitude` verilmişse ad hiç
  sorulmaz ve gerekmez: ad boşsa karonun başlığı iki sayıdır. Karoya yeni bir
  yer yazılınca iki sayı silinir; yoksa eski yerin havası yeni adla görünürdü.
- Hava, sekme açılınca ve en çok 30 dakikada bir sorulur; başarısız olursa 20
  saniye sonra yeniden sorulabilir. Süre, Mac uyurken de ilerleyen saatle
  ölçülür. Yanıt gelmezse eski hava aynı gün içinde durur; başka bir güne
  geçilmişse silinir. Sekme kapalıyken zamanlayıcı yoktur.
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

- **Bölümler.** Dokuz ad. Calm, Anime, Ghibli, Nature, Space, City, Minimal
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
  bildirir. Küçük kartlar daha yeni bir işe yol verir: indirilmekte olan karttan
  sonra iş biter (`WallNews.unfinished`) ve bölüm hâlâ görünüyorsa sıranın sonuna
  yeniden girer.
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
  "Changing…" vardır. Tıklanan resim inerken ne kadarının geldiği kenar çizgisinde ve büyük
  resmin üzerinde yüzdeyle görünür (`WallNews.got`); hizmet boyutunu söylemezse ve
  günün resmi kendiliğinden inerken görünmez.
- **Kullanıcının kendi duvar kağıdı.** Neyin hatırlandığı (`wallpapers/kept.json`)
  ve dosyaya dokunulmadığı
  [SECURITY.md](../SECURITY.md#what-the-app-changes-outside-its-own-folder-today)
  içindedir. Dosya macOS'in koruduğu bir klasördeyse kartı çizilmez
  (`WallDesk.readsWithoutAsking`): macOS bunun için izin sorardı.
- **Her gün yeni resim.** Çiplerin sağındaki yuvarlak ok görünen bölümü seçer
  (`[wallpapers] daily = true`, `section`). Bölümün o günkü ilk resmi günde bir
  kez konur, ada kapalıyken de: Condu başlarken, saatte bir ve gün değişince
  bakılır, Space değişince de (`start()` içinde; ayar kapalıyken saatlik
  zamanlayıcı yoktur). Bir ekranda tam ekran bir uygulama varken
  (`Desktop.fullscreen`) konmaz: macOS resmi öndeki Space'e, yani o uygulamanın
  geçici Space'ine koyar ve uygulama tam ekrandan çıkınca resim onunla gider
  (21 Aralık 2026'da macOS'in duvar kağıdı kaydında görüldü). Hâlâ istenip
  istenmediğine ve tam ekrana, hizmete bir şey sorulmadan önce ve resim konmadan
  hemen önce bakılır (`notNow`). Gelmeyen resim en erken 20 saniye sonraki bir
  bakışta yeniden istenir. İş tam ekranı
  `WallpaperJobs.later` diye bildirir, kullanıcıya bir şey denmez; tam ekrandan
  çıkış bir Space değişimidir, resim o zaman konur. Aynı
  resim iki kez konmaz (`kept.json` içindeki `daily`), yani kendi resmine dönen
  kullanıcı o gün rahat bırakılır.
- **Sonradan bağlanan ekran.** macOS bir ekrana, son bağlı olduğunda gösterdiği
  resmi geri verir. Bu, Condu'nun günün resminden eski bir resmiyse
  (`WallDesk.behind`) yerine günün resmi konur; kullanıcının kendi resmine
  dokunulmaz. Ekranlar değişince (iki saniye durulduktan sonra, hizmete liste
  sormadan) ve yukarıdaki her bakışta yapılır; Condu kapalıyken bağlanan ekran da
  böyle yakalanır, öndeki Space'te kalmış eski bir resim de. Kullanıcı
  günün resminden sonra elle bir şey seçtiyse (`kept.json` içindeki `byHand`)
  ertesi resme kadar yapılmaz.
- **Dosyalar** (`wallpapers/`): `list-<bölüm>.json` (günün listesi), `small/`
  (kartlar), `<resim>_<genişlik>x<yükseklik>.jpg` (konan resimler), `kept.json`.
- **Temizlik** (`WallDesk.canGo`, `cardsToGo`): Condu'nun koyduğu resimlerden en
  yeni 12'si kalır, bağlı bir ekranın gösterdiği asla silinmez, macOS her ekranın ne
  gösterdiğini söyleyemiyorsa hiçbir şey silinmez; hiçbir bölümün listelemediği
  kartlar silinir.
- **Sekme açılmadan** hiçbir şey sorulmaz ("her gün" açık değilse).
- **Hareketli duvar kağıtları** (macOS 14 ve sonrası; sınırları SECURITY.md'nin aynı
  bölümünde). macOS hepsi için aynı yer tutucu dosyayı bildirir (`Desktop.standIn`,
  `DefaultDesktop.heic`'in gösterdiği yer; 20 Aralık 2026'da macOS 26.3.1'de Sonoma
  Ufuk seçiliyken görüldü). Bu dosya kullanıcının resmi sayılmaz: kartta çizilmez,
  "Wallpaper" renkleri ondan alınmaz. İkinci tıklama altı saniye beklenir
  (`WallpapersPanel.mayChange`).

### Masaüstünün resminden renk

`theme = "wallpaper"` iken `AppServices.syncWallpaperTheme` resim gösteren ilk
ekranın dosyasına bakar. Dosya ve yazılma zamanı son bakılanla aynıysa
bir şey yapmaz; değilse arka planda resmi 64×64'e küçültür
(`PictureTools.pixels`) ve `WallColours.theme` çalışır: renk tonları 24 kutuya
dağıtılır, doygunluk ve parlaklıkla ağırlıklı en dolu kutu (komşularıyla) kazanır;
o tondan koyu, yarı saydam bir zemin ve koyu yazının okunacağı kadar açık bir
vurgu üretilir. Gri bir resim nötr bir takım verir. Sonucu
`IslandController.setWallpaperTheme` uygular.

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
sekme açılınca, bir de açıkken parça değişince sözler istenir; söylenen satır ve
altındaki çizilir.

## 20. Faz 4: macOS ile konuşan sekmeler

Müzik, Hızlı Kontroller, Görev Yöneticisi, Ekran süresi, Bildirimler ve Mac'ten
gelen kısa pop-up'lar. Karar ve elenen seçenekler: [ADR 0007](adr/0007-izinler-ve-sistem-erisimi.md).

### İzin kuralları

Hangi iznin ne için gerektiği, macOS'in sorusunu neyin doğurduğu ve izin yokken
ne olduğu [SECURITY.md](../SECURITY.md#macos-permissions) içindeki tablodadır.
Koddaki karşılığı:

- Durum bir `Permission`'dır (`allowed`, `unasked`, `refused`, `unknown`) ve her
  seferinde macOS'e sordurmadan bakılır: çalarlar ve System Events için
  `Automation.look(_:asking: false)` (`System/Automation.swift`:
  `AEDeterminePermissionToAutomateTarget`), Bluetooth için
  `CBManager.authorization`. Neden hatırlanmadığı aynı bölümdedir.
- "İzin yok" yanıtı tahmin edilmez, okunur: çalarlarda `permission` ve
  Apple Event'te macOS'in -1743 hatası (`MusicAnswer.notAllowed`), Wi-Fi'de `namesAllowed`, tuşlarda
  `trusted`, bildirimlerde `NoticeProblem.needsAccess`.

### Birkaç dinleyicili kaynaklar: `Watchers`

Ses, Wi-Fi, Bluetooth ve pili hem Hızlı Kontroller sekmesi (açıkken) hem
`SystemPopups` (pop-up'ı açık olduğu sürece) dinler. Bu dört bağdaştırıcının
ve yalnızca `SystemPopups`'ın dinlediği `wireless`'ın `watch` çağrısı bir jeton döndürür, `unwatch` o jetonu alır; `Watchers<Event>`
dinleyicileri tutar. macOS, en az bir dinleyici varken dinlenir; sonuncusu
gidince dinleme kapanır (Core Audio dinleyicileri, CoreWLAN olay izleme,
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
2. **Apple Event** (uygulamanın içinde; süreç başlatılmaz). Bildirimin
   söylemediği şeyler (parçadaki tam yer, kapak, çaların sesi) bir AppleScript'in
   göndereceği olaylarla, arka planda sorulur (`MacMusic.ask`, `cover`); düğmeler
   de (çal/duraklat, önceki, sonraki, ileri sarma, ses) birer olaydır
   (`MacMusic.send`). macOS her çalar için bir kez Otomasyon sorusu sorar.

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
  düğmesini gösterir. macOS'in sorusu yalnızca bu düğmeden, Ayarlar'daki eşinden
  ya da çaların bir düğmesinden doğar (`request`, arka planda, çünkü yanıtı
  bekler); "evet"ten sonra basılan düğme yerine getirilir. İzin varken parça
  değişince çalara kendiliğinden sorulur.
- **Başlangıçta bir kez sorulur** (`start`): çalmakta olan parça için, o değişene
  kadar bildirim gelmez. Ana kuyruğun sonraki turunda, yalnızca çalışan ve izni
  olan çalara; soru çıkmaz.
- **Açılış çaları beklemez.** Sekme açılınca çalara ada yerleştikten sonra
  sorulur: gösterilecek bir parça varsa 0,4 saniye sonra, yoksa ana kuyruğun bir
  sonraki turunda. O arada ada kapanırsa sorulmaz.
- **Çalışmayan çalara hiçbir şey söylenmez:** her olaydan önce `running(player)`
  bakılır.
- **Yanıt arka planda beklenir.** Spotify her değeri yaklaşık bir karede verir; ana iş
  parçacığında beklense ada o kadar dururdu, yanıt vermeyen bir çalarda iki saniye. Sorular bu
  yüzden elle kurulan Apple Event'lerdir, bir kuyrukta sırayla gider; her biri en
  çok iki saniye bekler. Yanıt yoldayken gelen bildirim ya da basılan düğme daha
  yenidir (`news`): eskiyen yanıt atılır ve çalara yeniden sorulur, başka bir
  parça duyulduysa onun kendi sorusu vardır.
- **Düğmeler** kendi kuyruklarında gider, soruların yanıtını beklemez. Basılan hemen
  gösterilir; çalar almazsa eski hâline döner. İçlerine giren tek değişkenler ileri sarma
  saniyesi ve 0–100 arası sestir. `NSAppleScript` kullanılmaz: ilk betiğini ana iş
  parçacığında 40–80 ms'de hazırlıyordu.
- **İzin yoksa** (-1743) çalar `refused` kümesine girer: sekme bildirimlerin
  söylediğini göstermeye devam eder, altında nasıl izin verileceğini yazar ve
  Otomasyon sayfasını açan düğmeyi çizer. Çalara ulaşamayan bir düğmenin gösterdiği
  geri alınır (`send` başarısızsa `refresh` ile yeniden sorulur).
- **Yanıt vermeyen çaların parçası unutulmaz** (`MusicAnswer.noAnswer`: süre
  aşımı ya da -1743 dışında bir hata). Son bilinen gösterilir; bildirimi başka
  bir parça söylediyse çalara "sonraki"deki gibi yeniden sorulur. Parça yalnızca
  çalar "durdum" derse ya da kapanırsa gider (`nothing`, `notRunning`).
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
- **Kapak.** Music'ten resmin baytları olarak gelir. Spotify
  bir adres verir; adres `NetRules.allowed`'dan geçer ve yalnızca Spotify'ın
  kendi resim sunucularındaysa (`MusicLogic.artAllowed`: `i.scdn.co`,
  `*.scdn.co`, `*.spotifycdn.com`) `Net` ile, en çok 3 MB olarak getirilir.
  Yalnızca gösterilen parçanın kapağı istenir, çalar parçanın adını söyledikten
  hemen sonra (parça değişirken eskisinin kapağını verebilir). Gösterilen çalar
  değişince, kapağı yoksa, o çalara yeniden sorulur. Son gösterilen
  kapağın adresi yeniden gelirse resim yeniden getirilmez (`fetched`: bir albümün
  parçaları kapağı paylaşır). Kapalı ada ince
  çizgiyken (`music_line`) kapak görünmez ve istenmez; sekme açılınca ya da ayar
  değişince istenir (`leftOut`). Kapak yalnızca bellekte, en çok 524 piksele
  küçültülmüş olarak durur.
- **Sözler.** `[music] lyrics = true` iken, yalnızca sekme açıkken, gösterilen
  parça için `LyricsSource`'tan istenir; sekme yalnızca o parçanınkini tutar, öncekileri
  `LyricsSource` hatırlar. Söz gelmediyse sekme açılınca yeniden istenir (servis
  o an yanıt vermemiş olabilir). Söylenen satır ve bir sonraki çizilir; sözü
  olmayan parçada "No lyrics for this track".
- **Kapalı ada** (`isLive`, `drawClosed`): bir şey çalarken çentiğin solundaki
  kulakta kapak (kapak yoksa nota), sağındakinde üç çubuk; çentiksiz ekranda
  bunlar hapın iki yarısındadır. `[island] music_title` açıksa, çentikli ekranda
  da çentiksizde de, parçanın adı ve sanatçı da yazılır. Kapalı adanın boyutu `restSize`
  kuralıdır (bölüm 6): varsayılanda `collapsed`, `[island] music_title` ile
  geniş `music`, `music_line` ile ince çizgi. Kenar çizgisi parçadaki yeri gösterir;
  bunun için kapalıyken üç saniyede bir (uzun kayıtta daha seyrek) çizilir (çizgi o sürede bir iki nokta ilerler);
  çizgi yoksa ya da ada görünmüyorsa çizilmez.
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

`ControlsPanel` + `ControlsLogic` (`ConduCore/ControlsLogic.swift`) + aşağıdaki
bağdaştırıcılar (`System/Controls.swift`; `MacKeys` `Keys.swift`'te,
`MacWireless` `Wireless.swift`'te).

| Bağdaştırıcı | API | Okur | Değiştirir |
|---|---|---|---|
| `MacAudio` | Core Audio (`AudioObjectGetPropertyData` / `SetPropertyData`; dinleyiciler düz işlev biçimiyle, `AudioEar`) | kullanılan çıkışın ana ses düzeyi (`'vmvc'`) ve sessiz durumu, ses çıkışları ve adları, varsayılan girişin sessiz durumu | düzey, sessiz, varsayılan çıkış, mikrofonun sessiz durumu |
| `MacWifi` | CoreWLAN (`CWWiFiClient`, `CWInterface`); CoreLocation yalnızca izin durumu ve sorusu için | güç, bir ağa bağlı mı (`rssiValue`; Konum izni istemez), bağlı ağın adı, menzildeki ağlar (`scanForNetworks`; arka planda) | güç (`setPower`) |
| `MacBluetooth` | IOBluetooth | denetleyicinin gücü, eşleşmiş aygıtlar (ad, adres, bağlı mı), bağlanma/ayrılma bildirimleri | aygıt bağlantısı (`openConnection`, `closeConnection`; arka planda) |
| `MacWireless` | I/O Registry (`IOServiceAddMatchingNotification`), Core Audio (`kAudioDevicePropertyTransportType`) | Bluetooth'la bağlı klavye, fare, kulaklık ve hoparlörler: her biri için yalnızca iki bakışı karşılaştırmaya yarayan bir işaret; değişiklikten 0,8 sn sonra bakılır | (hiçbir şey) |
| `MacPower` | I/O Kit güç kaynakları (`IOPSCopyPowerSourcesInfo`) | yerleşik pilin yüzdesi, şarj oluyor mu, şarj aleti takılı mı | (hiçbir şey) |
| `MacAppearance` | `AppleInterfaceStyle` kullanıcı varsayılanı (okuma); System Events'e Apple Event (arka planda, 3 sn zaman aşımı) | koyu mu | açık/koyu |
| `MacKeys` | `Trust.full`, `CGEvent.tapCreate` | izin var mı; üst sıradaki medya tuşları ve Caps Lock | ses/sessiz tuşunu macOS'ten alır |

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
  katılma yoktur (parola gerekir); "Wi-Fi settings" macOS'in sayfasını
  açar. macOS anahtarı çevirtmezse sekme bunu söyler.
- **Bluetooth listesi:** eşleşmiş aygıtlar, bağlılar başta, "Connect" /
  "Disconnect" (arka planda; olmazsa sekme, o arada kapandıysa bir pop-up
  söyler). Bluetooth'un kendisi
  public API ile açılıp kapatılamaz: liste bunu söyler, "More Bluetooth
  settings" sayfayı açar. Aygıt pili gösterilmez (public API yok; `battery`
  alanı modelde durur ama `MacBluetooth` doldurmaz).
- **Karanlık mod:** hepsi arka planda. İzin yoksa `request` System Events'i
  (çalışmıyorsa) başlatır, macOS'e sordurur ve yanıtı bekler; olay ancak
  "evet"ten sonra gönderilir. O sırada
  ikinci tıklama bir şey yapmaz. macOS reddederse sekme bunu, nasıl izin
  verileceğiyle birlikte söyler ve kutucuk değişmez.
- **Yalnızca açıkken.** `opened()` dinlemeyi kurar ve okur, `closed()`
  dinlemeyi kaldırır ve listeleri boşaltır. Kapalıyken sekme hiçbir şeyi
  dinlemez.

### Mac'ten gelen pop-up'lar ve ses tuşları: `SystemPopups`

`App/SystemPopups.swift`; `AppServices.start` kurar, ayar değişince
`follow(config.popups)` çağrılır. Bir sekme değildir: Hızlı Kontroller sekmesi
kapalı olsa da çalışır.

- **Her kaynak yalnızca pop-up'ı açıkken dinlenir** (`want`): ses ve mikrofon
  (`volume` ya da `mic`), pil (`power`), Wi-Fi (`wifi`, varsayılan kapalı),
  Bluetooth (`bluetooth` ya da `bluetooth_gone`). Kullanıcı Bluetooth
  listesini bir kez kullanmışsa **ve** macOS'in izni varsa `services.bluetooth`
  dinlenir; yoksa `services.wireless`. İkisi birden dinlenmez;
  `ControlsPanel.usedBluetooth` bildirimi gelince yeniden bakılır.
- **Ne haberdir.** Ses: düzey ya da sessiz durumu gerçekten değiştiyse (başka
  bir çıkışa geçmek haber değildir; yeni çıkış kendi düzeyini söylerken geçen
  bir saniye de sayılmaz, `settlingMs`). Mikrofon: sessiz durumu değiştiyse. Pil:
  yalnızca şarj aleti takılıp çıkınca (`ControlsLogic.powerChanged`). Wi-Fi:
  bir ağa katılınca ya da ayrılınca (`ControlsLogic.wifiChange`); Konum izni
  yoksa pop-up'ta ağın adı yerine "Wi-Fi" yazar, iznin verilmesi haber
  değildir. Bluetooth: iki bakış arasında bağlanan
  ve (ayarı açıksa) ayrılan aygıtlar (`bluetoothChanges`); izin yoksa ad
  yerine "Bluetooth" yazar.
- **Biçim.** Ses `level` türündedir; mikrofon, Caps Lock ve şarj tek
  sözcüklüktür (`word`); Wi-Fi ve Bluetooth iki satırlıktır (`message`) ve
  tıklanınca Hızlı Kontroller'i açar. Hiçbiri `canWait` değildir: ada
  açıkken gelen atılır.
- **Ses tuşları ve Caps Lock** (`MacKeys`, `System/Keys.swift`). Dinleyicinin ne
  zaman kurulduğu, izne ne zaman bakıldığı, neyi gördüğü ve izin gidince neden
  hemen sökülmek zorunda olduğu [SECURITY.md](../SECURITY.md#the-event-tap)
  içindedir. Kodda: `follow` tuşlar isteniyorsa `services.keys.start` der; `taking` ses
  tuşlarının, `capsLock` Caps Lock'un dinleyicisini ister.
  İzin yoksa bir zamanlayıcı onu bekler (`SystemPopups.trustEvery`), çünkü macOS
  verildiğini kimseye haber vermez. Dinleyici varken izne `MacKeys.check` bakar;
  izin gitmişse portu geçersiz kılar (`CFMachPortInvalidate`) ve bunu `lost` ile
  `SystemPopups`'a söyler.
- **Tuşa yanıt.** Basış bir adımdır: 1/16, ⇧⌥ ile 1/64
  (`ControlsLogic.stepped`; düzey tam adımlara oturur). Sessizken "yukarı"
  sesi açar. Condu düzeyi kendisi değiştirdiyse tuş macOS'ten alınır (macOS'in
  kendi göstergesi çıkmaz); kendi düzeyi olmayan çıkışta, ada duraklatılmışken
  ya da ayar kapalıyken tuş macOS'e bırakılır.

### Görev Yöneticisi

`TaskPanel` + `TaskLogic`, `History`, `EndState` (`ConduCore/TaskLogic.swift`)
+ `ProcessSource` (`MacProcesses`, `System/Processes.swift`).

- **Ölçüm yalnızca sekme açıkken, ve ada yerine oturduktan sonra.** `opened()`
  ada hâlâ yoldaysa (`host.moving`) 0,1 saniyede bir yeniden bakar; ada durunca
  bir kez, 0,3 sn sonra bir kez daha, sonra saniyede bir ölçer (arka planda; bir
  ölçüm sürerken yenisi başlamaz). Ada açılırken ölçülünce ilk sayılar açılışın
  kendisini gösteriyordu ([footprint.md](footprint.md)). Ada zaten açıkken sekmeye
  geçilince beklenmez. `closed()` zamanlayıcıyı kaldırır ve tutulan her şeyi bırakır:
  satırlar, önceki örnek, simgeler, grafikler.
- **Çağrılar:** işlemci ve bellek için Mach host istatistikleri
  (`host_statistics`, `host_statistics64`); süreçler için libproc
  (`proc_listallpids`, `proc_pid_rusage`, `proc_pidpath`); disk baytları için
  I/O Kit'in blok depolama istatistikleri; ağ baytları için arayüzlerin
  sayaçları (`getifaddrs`). Başka kullanıcının programı yönetici yetkisi
  olmadan okunamaz ve listeye girmez.
- **Uygulamaların adı ve sonlandırılabilirliği** her ölçümde sorulmaz
  (`NSWorkspace.runningApplications`): sekme önceki ölçümünü kaynağa verir
  (`sample(after:)`), kaynak da çalışan `.app` klasörleri aynıysa ve son
  sorudan beri 5 saniye geçmediyse (`TaskLogic.asksNames`, `namesEveryNs`)
  yanıtı ondan alır. 5 saniye, açıldıktan biraz sonra Dock'a yerleşen bir
  uygulamanın × düğmesi içindir. Tutulan yanıt ölçümün içindedir, kaynakta
  değil: sekme kapanınca o da bırakılır. Neden ve ne kazandırdığı
  [footprint.md](footprint.md) içinde.
- **Mac'in bütünü** solda: işlemci yüzdesi büyük, altında son 60 okumanın grafiği
  (`History`; ilk okuma bütün geçmişi doldurur, grafik baştan yerini
  kaplar), sonra bellek yüzdesi, disk ve ağ (bayt/sn). **GPU yoktur:** macOS bunun için belgelenmiş bir çağrı
  vermez; belgelenmemiş kayıt anahtarlarından okumak yerine ondan vazgeçildi.
- **Satırlar** (`TaskLogic.group`): bir programın yolundaki en dıştaki `.app`
  klasörü o programın uygulamasıdır; bir tarayıcı ve yardımcıları tek satır
  olur. `.app` içinde olmayan program çıplak bir satırdır. En çok 60 satır.
- **İşlemci hesabı.** Satırda: iki örnek arasında sürecin harcadığı işlemci
  süresi (`ri_user_time` + `ri_system_time`) ÷ (geçen süre × çekirdek sayısı) ×
  100; uygulamanın süreçleri toplanır. Yani %100, Mac'in bütün çekirdekleridir
  (`TaskLogic.cpuPercent`). Önceki örnekte olmayan süreç ilk seferinde 0 sayılır;
  süreç kimliği (numara + başlangıç zamanı) yeniden kullanılan numaraları ayırır.
  Soldaki sayıda: bütün çekirdeklerin çalışan tikleri ÷ bütün tikler, aynı ölçekte.
- **Bellek hesabı.** Satırda: uygulamanın bütün süreçlerinin fiziksel ayak izinin
  (`ri_phys_footprint`) toplamı. Soldaki sayıda: (uygulamaların sayfaları + sabit
  sayfalar + sıkıştırılmış sayfalar − boşaltılabilir sayfalar) ÷ takılı bellek;
  macOS'in hazır tuttuğu dosya önbelleği sayılmaz.
- **Etkinlik İzleyicisi başka sayar;** farkın ne olduğu kılavuzun
  [Questions](GUIDE.md#questions) bölümünde, ölçüsü
  [footprint.md](footprint.md) içindedir.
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

  × yalnızca sonlandırılabilir satırda çizilir; hangilerinin olduğu ve nelerin
  yapılmadığı [SECURITY.md](../SECURITY.md#ending-an-app) içindedir. Bunlar her
  ölçümde tek geçişte bulunur (`SystemSample.endable`); "End" ve "Force end"e
  basıldığı anda bir kez daha bakılır (`canEnd`). Akış sürerken ada açık kalır
  (`holdsOpen`); adımlar her ölçümle ilerler.

### Ekran süresi

`ScreenTimePanel` + `ScreenLog`, `ScreenCounter` (`ConduCore/ScreenTime.swift`)
+ `UsageSource` (`MacUsage`, `System/Usage.swift`). Ne okunduğu, neyin sayılmadığı
ve ne kadar saklandığı [PRIVACY.md](PRIVACY.md#screen-time) içindedir.

- **Olaya dayalı.** macOS başka bir uygulama öne geldiğinde, Mac uyuyup
  uyandığında, ekran kapanıp açıldığında ve oturum el değiştirdiğinde haber
  verir (`NSWorkspace` bildirimleri). Bunların arasında, ekran açıkken, bir
  zamanlayıcıyla bakılır (`ScreenTime.every`); ekran kapalıyken zamanlayıcı
  yoktur.
- **Bir bakış** (`ScreenCounter.look`): son bakıştan bu yana geçen süre, o
  sırada önde olan uygulamaya yazılır. 40 saniyeden uzun aralık uyku sayılır
  ve kimseye yazılmaz. Birinin orada olup olmadığını `ScreenTime.present` söyler;
  ekranı açık tutan bir şey olduğu I/O Kit güç iddialarından okunur
  (`PreventUserIdleDisplaySleep`).
- **Arkada geçen süre:** çalışan uygulamalar her bakışta değil, arada bir sorulur
  (`ScreenTime.looks`); bilinen (daha önce önde olmuş) uygulamalar öndeki değilken
  "arkada" süresi alır.
- **Saklama** (`screentime.json`, `Kept<ScreenLog>`): gün sayısı aşılınca bugüne
  en uzak günler düşer (yanlış tarihle açılan bir Mac hepsini yitirmesin diye "en
  eski" değil "en uzak"). Diske en çok dakikada bir, ekran kapanınca ve Condu
  çıkarken yazılır.
- **Ne zaman sayar:** sekme açık konumdayken (`start()`/`stop()`), ada açık ya da
  kapalı.
- **Sekme:** bugün, seçilen gün ya da son 7 gün; yedi günün çubukları (tıklama
  günü seçer); en çok 30 uygulama, her biri "+… background" ile.

### Bildirimler

`NotificationsPanel` + `NoticeStore`, `Notices` (`ConduCore/Notices.swift`) +
`NoticeSource` (`MacNotices`, `System/NoticeSource.swift`). Dosyanın yeri, nasıl
açıldığı ve düzeni uymayınca ne olduğu
[SECURITY.md](../SECURITY.md#reading-notification-centre), ne okunup ne saklandığı
[PRIVACY.md](PRIVACY.md#notifications), neden varsayılanda kapalı olduğu
[ADR 0007](adr/0007-izinler-ve-sistem-erisimi.md) içindedir.

- **Açma:** sekmenin sorusundaki "Switch on" `[notifications] system` ayarını
  yazar; `follow` ayarı izler.
- **Okuma** (`MacNotices.read`, arka planda): `find` dosyanın iki yerinden var olan
  ilkini alır (eskisi `confstr(_CS_DARWIN_USER_DIR)` altındadır). Sorgu `record` ile
  `app`'i birleştirir. Her kaydın verisi bir özellik listesidir; `Notices.read`
  ondan başlığı, alt başlığı ve metni (`req` altında `titl`, `subt`, `body`) alır;
  sözcüğü olmayan kayıt atılır. Okuyucu önceki macOS sürümlerinden bilinen düzeni
  izler. Dosya okunamıyorsa `needsAccess`, sorgu uymuyorsa `unreadable` döner.
- **Yeniden okuma:** `-wal` dosyasının izleyicisi (`DispatchSource`) `Notices.settle`
  kadar bekletilir. Bir okuma sürerken gelen istek sıraya girer. İzin sonradan
  verilirse ilk başarılı okumada izleme yeniden kurulur.
- **Liste** (`NoticeStore`): uygulamaya göre gruplu, en yeni önce. × bir
  bildirimi bu listeden çıkarır ve merkez onu tuttuğu sürece geri getirmez,
  Condu yeniden başlasa da; "Clear all" 3 saniye içinde ikinci kez basılınca
  hepsini çıkarır. Merkezin kendisi değişmez. Merkezin artık tutmadığı
  bildirim listeden de düşer.
- **Kapatılanlar** (`NoticeStore.closed`): merkezin numarası → geldiği zaman.
  Merkezin numaraları SQLite satır numaralarıdır ve en büyüğü silinince yeni
  gelene yeniden verilebilir; yalnız numarayla, Condu kapalıyken o numarayı
  alan yeni bir bildirim gizli kalırdı. Numara aynı, zaman başkaysa yeni
  bildirimdir. Yalnız merkezinkiler `notices-closed.json`'a yazılır (Condu'nun
  kendi bildirimleri her açılışta -1'den yeniden numaralanır), o da yalnız
  değişince. Başarılı bir okumada merkezin artık tutmadığı numara unutulur;
  okunamayan ya da kapatılan bir merkez (`dropCentre`) kapatılanları
  unutturmaz.
- **Pop-up ve sayaç:** ilk okumada orada olanlar haber değildir (`primed`).
  Sonra gelenlerden, sessize alınmamış uygulamalarınkilerin en yenisi bir kez
  pop-up olur (`[popups] notifications`; bir patlamada birden çok pop-up
  çıkmaz). Zil, uygulamayı `[notifications] mute` listesine ekler ya da
  çıkarır. Kapalı ada okunmamışları sayar (en çok 9); sekme açılınca sıfırlanır.
  Sayılan bir sayı değil, listedeki görülmemişlerin numaralarıdır
  (`NoticeStore.unseen`): uygulamasında ya da merkezde okunan bildirim
  listeden düşünce sayıdan da düşer.
- **Condu'nun kendi bildirimleri:** `IslandController.said` ile gelen
  hatırlatıcı, yaklaşan etkinlik ve biten sayaç "Condu" başlığı altında aynı
  listede durur (eksi numaralarla), ayar kapalıyken de. Sessize alınamazlar.

### Testte

Her gerçek bağdaştırıcının aynı dosyada betikli bir ikizi vardır
(`ScriptedMusic`, `ScriptedControls`…): yalnızca testin söylediğini yanıtlar ve
kendisinden ne istendiğini hatırlar. `FakeHost` bunları her çizim testine,
`AppServices.adapters` da `--e2e` ile başlayan uygulamaya kendiliğinden koyar;
ayrıntısı [tests.md](../.claude/rules/tests.md) içindedir.

## 21. Faz 5: Araçlar

On beşinci sekme: ekran görüntüsü ve dosya dönüştürücü. Karar ve elenen
seçenekler: [ADR 0008](adr/0008-surec-baslatma-ve-sonuc-teslimi.md).

### `Run.swift`: süreç başlatan tek yer

Neyin, hangi koşulla ve hangi sınırlarla başlatıldığı
[SECURITY.md](../SECURITY.md#starting-a-program-runswift) içindedir. Kodda:

- Liste bir `enum`'dur (`RunTool`); çağıran bir durum adı verir, yol vermez.
  Program olması gerektiği gibi değilse `has` yanlış döner ve başlatılmaz.
- Nasıl bittiği `RunResult.End` ile söylenir: `exited`, `timedOut`, `stopped`.
- Ana iş parçacığında çağrı nil verir: bekler, ada donardı.
- `ScriptedRunner` hiçbir şey başlatmaz, yalnızca ne istendiğini not eder
  (`ran`). `RunTests` gerçek `MacRunner`'ı ama gerçek programlar yerine
  sistemin zararsız programlarıyla (`init(paths:)`) sınar.

### `FileGate`: sonuç teslimi

`workFolder()` geçici klasörün altında Condu'ya ait yeni, boş bir klasör verir
(`work-<12 karakter>`); isteyen iş bitince onu siler (`defer`). Yarıda kalan bir
işten artanı, bir günden eskiyse, Araçlar sekmesi başlarken `sweepWork()` siler.
`deliver(_:to:base:ext:create:)` sonucu kullanıcının klasörüne boş bir ada taşır
(en çok 1000 ad denenir). Neyi kabul edip neyi reddettiği ve neden hiçbir şeyi
ezemediği [SECURITY.md](../SECURITY.md#layer-1-filegate-the-only-way-to-write)
içindedir. `create` yalnızca ekran görüntüsü klasörü için klasörü yapar.

### Ekran görüntüsü

- **Görüntüyü macOS'in kendi aracı alır** (`ScreenSource` → `MacScreen`,
  `Capture.swift`): `-i` (alan ya da Boşluk ile pencere; Esc vazgeçmek), tam
  ekran için `-D<ekran numarası>`, ses kapalıysa `-x`, hep `-t png`. Çıktı:
  `ShotResult` (`taken`, `cancelled`, `failed`). Ada hangi ekrandaysa onun
  numarası `PanelHost.display` ile gelir (1 ana ekran).
- **Ekran Kaydı izni** bölüm 20'deki kurala uyar. `ScreenSource.permission`
  sormadan bakar, macOS'in sorusunu yalnızca `request()` doğurur; onu
  `ToolsPanel.take` (düğme ya da tuş) ile Ayarlar'ın izin düğmesi
  (`PermissionDesk`) çağırır. macOS sorunun sorulup sorulmadığını söylemez: izin
  yoksa durum `unasked`'tir, bu çalıştırmada `request()` çağrıldıysa `refused`.
  Kutucuk, izin zaten açık görünüyorsa Condu'nun listeden "−" ile çıkarılması
  gerektiğini de söyler (kayıt eski bir derlemeye aittir).
- **Akış:** düğme ya da tuş → izne bakılır → ada ekrandan kalkar
  (`host.hide(true)`: kapalı ada da resme girerdi; nasıl biterse bitsin
  `hide(false)` geri getirir, bu arada gelen pop-up'lar bekler) → 0,4 sn sonra araç çalışır → resim bir iş
  klasörüne alınır → `deliver` ile ekran görüntüsü klasörüne "Screenshot
  2026-12-18 at 03.45.12.png" adıyla (aynı saniyede ikincisi " 2") teslim
  edilir (`ToolsJobs.shoot`) → `copy = true` ise (en çok 24 MB) pano'ya da
  konur → pop-up ("Screenshot taken" + dosya adı ya da "No screenshot" +
  nedeni). Seçiciden vazgeçmek hiçbir şey söylemez.
- **Klasörü** `Tools.shotFolder` ayardan bulur; `--data-dir` ile başlatılan
  uygulamada varsayılan `<veri klasörü>/screenshots`'tır, böylece test kopyası
  kullanıcının Resimler klasörüne yazmaz. Klasör ilk resim teslim edilirken
  yapılır; yoksa "klasörü göster" düğmesi bir üstünü gösterir.
- **Kısayol** (`[screenshots] hotkey`) Arama'nınkiyle aynı hizmetten geçer
  (`AppServices.syncHotkeys`, bölüm 18) ve yalnızca Araçlar sekmesi açık
  konumdayken kaydedilir.
- **Sekme küçük resimler gösterir:** klasördeki en yeni üç PNG sekme açılınca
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
- **Bırakma yalnızca sekme öndeyken alınır.** Buna ada karar verir (bölüm 6);
  sekme yalnızca dosyanın türünü biliyorsa "evet" der (`accepts`,
  `Tools.kind(of:)`). Başka bir sekme öndeyken bırakılan dosya rafa gider.
- **Okunan biçimler ve nereye:** resimler (png, jpg/jpeg, heic/heif,
  tif/tiff, bmp, gif, webp) → PNG, JPG, HEIC, PDF (birkaç resim tek PDF, her
  biri bir sayfa; çok sayfalı bir TIFF'in bütün sayfaları, resme çevrilirken bir
  klasörde), TIFF, BMP (`ConvertPictures`, ImageIO; 200 milyon pikselden
  büyüğü hiç açılmaz, `PictureTools.mostPixels`). Ses (mp3, m4a, wav,
  flac, aac, aiff/aif, caf) → M4A, WAV, FLAC (AVFoundation; en çok iki kanal).
  Film (mp4, mov, m4v, 3gp) → MP4 (sistemin dışa aktarıcısı, en yüksek
  kalite), MP4 720p (kısa kenar en çok 720, `Tools.smallFilm`; saniyedeki bit
  sayısı `Tools.smallFilmRate` ile hesaplanır), M4A, WAV. Belge (docx, doc, rtf, odt, txt) → PDF
  (TextKit ile A4, 1 inç kenar boşluğu; 3000 sayfadan uzunu kesilmez, neden
  söylenerek geri çevrilir), Word, Metin, RTF,
  JPG, PNG (`ConvertDocuments`, AppKit'in belge okuyucuları). PDF → Metin, JPG,
  PNG (PDFKit ve Core Graphics). Tablo (xlsx, xls, xlsm, ods, csv) → PDF,
  Excel, CSV (her sayfa için bir dosya) ve sunum (pptx, ppt, pptm, ppsx, pps,
  odp) → PDF, PowerPoint, JPG, PNG ile PDF → Word: **yalnızca LibreOffice
  varsa** (`ConvertOffice`; sunumdan JPG/PNG önce PDF yapılıp sayfaları
  çizilir).
- **Bilinçli kayıplar:** HTML ve web arşivi hiç okunmaz (okuyucusu internetten
  bir şey yükleyebilir). Word dosyası AppKit'in okuyucusuyla okunur: metin,
  yazı tipi, renk, kalın/italik, paragraf, liste ve basit tablo kalır; içindeki
  resimler, başlık/altbilgi, dipnot, sütun ve sayfa düzeni kalmaz. PDF'te bir
  sayfadan uzun tablo satırının sığmayan sözlerini TextKit söylemeden bırakabilir
  (`.rtf`, `.doc` ve `.odt` ile görüldü, 26 Aralık 2026). Bir resmin
  kendi verisi (makine, yer, tarih) taşınmaz; yönü pikseline uygulanır. Hareketli
  bir GIF'ten ilk kare alınır. Bir film ya da ses dosyası, başka yerde adı geçen
  ortam getirilmeyecek biçimde açılır. HEIC yazamayan bir Mac'te HEIC
  "yazılamadı" der.
- **Sonuç nereye:** iş klasörü, teslim ve asıl dosyaya dokunulmaması
  [SECURITY.md](../SECURITY.md#the-converter) içindedir. Ad asıl dosyanın adından
  gelir. Bir dosyadan birkaç sonuç çıkıyorsa (PDF ya da belgenin sayfaları,
  tablonun her sayfası) asıl dosyanın adını taşıyan bir klasöre konur
  ("report/report 01.png", `Tools.partName`, `Tools.sheetFileName`). Klasör
  yazılamıyorsa iş, yapılmadan önce (uzun bir film boşuna işlenmesin diye)
  `needsFolder` ile durur ve sekme klasör seçtirir. Durdurulan ya da başarısız iş
  kullanıcının klasöründe hiçbir şey bırakmaz.
- **LibreOffice** (`ConvertOffice`): nasıl çalıştırıldığı aynı yerdedir. Kopyanın
  adı hep `source`'tur, çıkan dosya ona göre tanınır. `--headless`'in yanında
  `--norestore --nolockcheck` ve kendi ayar klasörü (`-env:UserInstallation=`)
  verilir; böylece kullanıcının açık LibreOffice'i ne etkilenir ne beklenir.
- **Nedenler** (`Tools.Why`, `ConvertRules.swift`): kullanıcının dilinde cümle;
  ayrıntı İngilizce olarak günlüğe gider ve **hiçbir dosya adı ya da yol
  içermez**.
- **Sekme kapalıyken** yalnızca dönüştürücünün durumu vardır; küçük resimler
  sekme açılınca okunur, kapanınca bırakılır. Çalışan iş ada kapalıyken de
  sürer ve bitince bir pop-up söyler ("Converted", "Not all converted", "Not
  converted"; kapalıyken `canWait`).

Testte `runner`, `screen` ve `picker` betiklidir; dönüştürücü `--e2e`'de
gerçektir, betikli bir `runner`'ın arkasında ([tests.md](../.claude/rules/tests.md)).

## 22. Faz 6: güncelleme

Karar ve açık kalanlar: [ADR 0009](adr/0009-kendini-guncelleme.md). Neye hangi
sırayla bakıldığı ve başarısızlığın ne bıraktığı:
[SECURITY.md](../SECURITY.md#updates).

| Dosya | İşi |
|---|---|
| `ConduCore/Update.swift` | saf: `UpdateFeed` (besleme dosyası; eksik ya da akla yatmayan bir alan varsa hiç okunmaz), imzanın üzerine atıldığı metin (`signed`), sürüm karşılaştırma (`Versions`) |
| `System/Updater.swift` | durumlar, denetimler, yer değiştirme; anahtarın açık yarısı (`Updater.key`) |
| `App/AppServices.swift`, "Updates" | ne zaman bakılacağı, Ayarlar satırının sözleri, adanın söylediği |

- **Besleme** bir JSON dosyasıdır: `version`, `url`, `size`, `sha256`,
  `signature`. İmza `dev.condu.mac`, sürüm, boyut ve özetin, her biri kendi
  satırında, SHA-256 ile ECDSA P-256 imzasıdır (DER, base64). Anahtar DER
  `SubjectPublicKeyInfo` biçimindedir, o da base64. İkisi de `openssl`'in
  verdiğidir ve CryptoKit olduğu gibi okur.
- **Ne getirdiği** (`news`, `newsSignature`; 0.4.0'dan beri): her satırı `dil<tab>başlık<tab>açıklama` olan tek
  bir metin, kendi imzasıyla. Ayrı imzalanır, çünkü 0.3.0 eski metnin imzasını bekler ve bilmediği
  alanları atlar. `scripts/update-news.py` onu `News.rows`un ilk üç satırından ve dil dosyalarından
  üretir; 12 dilde 5–6 KB tutar, beslemenin sınırı 16 KB'dir. Dil Mac'te seçilir
  (`UpdateFeed.brings`), sunucuya söylenmez.
- **Durumlar** (`Updater.State`): `unknown` → `looking` → `newest`, `out(feed)`
  ya da `failed(why)`; `out` → `installing(feed)` → yeniden başlatma ya da
  `failed`. `Why`: `noAnswer`, `notOurs`, `cantReplace`, `notPut`. Kurarken yeni bir bakış
  başlamaz. Değişiklik ana iş parçacığında `changed` ile söylenir.
- **Kim çağırır.** `syncUpdates` açılışta ve ayar değişince çalışır: `[general]
  updates` açıksa ve `canLook` tutuyorsa (anahtar var, adres https) bir dakika
  sonrası için tek, bir de günlük zamanlayıcı kurar. Ayarlar'daki düğme
  `settingsAction("update")`'e gelir: durum `out` ise `install`, değilse `look`.
  Kendiliğinden bakışın başarısızlığı söylenmez, düğmeyle istenenin söylenir.
- **Kurma** `work.inTurn` içinde `fetchAndPut`'tur; adımlar durağan işlevlerdir,
  her biri tek başına sınanır. Bitince `ConduApp.restart()` yeni uygulamayı
  `--replaces` ile başlatır ve eskisi kapanır.
- **İki test kapısı.** `CONDU_UPDATE_KEY` yalnızca `--e2e` ile okunur ve
  `Updater.key`'in yerine geçer. `ScriptedRunner.real` adı geçen programları
  gerçekten çalıştırır; `--e2e`'de yalnızca `ditto`'dur. `-DSHIP` ile derlenen
  uygulamada ikisine de yol yoktur.

### Oturum açılışında başlatma

`System/LoginItem.swift`: macOS 13+'da `SMAppService.mainApp`, 11–12'de `FileGate`
üzerinden yazılan kullanıcı LaunchAgent'ı.

Anahtar dosyada değişince, nereden değişmiş olursa olsun, `AppServices.syncLogin`
bunu `LoginItem.set` ile macOS'e bildirir; macOS reddederse dosyaya önceki değer
yazılır ve anahtar geri döner. Açılışta dosyadaki değer bildirilmez: kullanıcı
Condu'yu bu arada Sistem Ayarları'nda kapatmış olabilir. `--e2e` altında hiç
bildirilmez.

İkisi de açan kopyanın yerini tutar; o kopya silinir ya da taşınırsa macOS sessizce
hiçbir şey başlatmaz. Bu yüzden Condu, ayar açıkken her başlangıçta yerini yeniden
bildirir (`LoginItem.renew`), ama yalnızca macOS onu hâlâ başlatıyorsa.

## 23. Uyumluluk stratejisi

Hedef: macOS 12.0 ve sonrası; Apple Silicon'lu her Mac onu çalıştırabilir
([ADR 0011](adr/0011-macos-12.md)).

- **Derleyici zorlar.** Dağıtım hedefi 12.0 olduğu için daha yeni bir API
  `#available` olmadan derlenmez. Korumaların hepsini
  `git grep '#available' Sources` gösterir; `SMAppService` ve Sistem Ayarları sayfalarının yeni adresleri (13.0)
  bunlardandır.
  SVG okumak için sistemin 13.0'da gelen desteği yerine kendi okuyucumuz
  kullanılır, böylece logolar her sürümde aynı yoldan çizilir.
- **`check-compat.sh` doğrular:** ikili yalnızca arm64; `minos` 12.0; private
  framework bağlantısı yok; bağlanan her şey `/System/Library/Frameworks/` ya da
  `/usr/lib/` altında; `libswift_Concurrency` yok.
- **SF Symbols yedekli.** Simge adları liste olarak verilir; bu macOS'te olan
  ilki kullanılır.
- **Yerleşim sabit verilerle sınanır.** `PlacementTests` dört çentikli, altı
  çentiksiz ekran tanımıyla her boyutu denetler. Bunlardan yalnızca MacBook Air
  M2 gerçek ölçümdür; diğerleri mantığı sınar, gerçeği kanıtlamaz.

Faz 3, 4 ve 5'in özellikleri macOS 12'de de çalışacak API'lere dayanır. Orada
korunan bir şey eksikliğinde bir özelliği götürmez: hareketli duvar kağıtlarının
yer tutucu dosyası (14.0; öncesinde öyle duvar kağıdı yoktur). AVAsset'in iz sorularının `async/await` kullanan
yenileri kullanılmaz: eşzamanlı olanlar iş kuyruğunda çağrılır. Koda
değil macOS'e ya da makineye bağlı olan üç şey vardır: Bildirim Merkezi
veritabanının yeri ve düzeni (iki yer denenir, düzen uymazsa sekme söyler),
Sistem Ayarları'nın gizlilik sayfalarının adresleri ve bir Mac'in HEIC yazıp
yazamadığı (`ConvertPictures.canWrite`).

## 24. Derleme ve paketleme

`scripts/build-app.sh`:

1. `swift build -c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone
   -Xlinker -no_exported_symbols`. Son bayrak dışa açık ad listesini atar:
   program bir kitaplık değildir, ona kimse bağlanmaz; ikili beşte bir küçülür.
   İkilinin yeri araç zincirine göre değişir (`.build/arm64-apple-macosx/release`,
   XCBuild'de `.build/apple/Products/Release`, Swift Build'de
   `.build/out/Products/Release`); betik yolu `--show-bin-path` ile SwiftPM'e
   sorar. Derleme başarısızsa betik durur: önceki derlemeden kalan program
   paketlenmez.
2. `build/Condu.app` kurulur: ikili (`strip -x`), sürümü `Version.swift`'ten
   alınmış `Info.plist`, `lang/`, varsa `brands/` ve `AppIcon.icns`, `LICENSE` ve
   `THIRD-PARTY-NOTICES.md`.
3. İmza: kullanıcının anahtar zincirinde "Condu Local Signing" varsa onunla
   (`make signing` bir kez oluşturur), yoksa geçici (ad hoc); `CONDU_SIGN=-`
   geçici olanı ister. Hardened runtime, iki yetki: Apple Events ve Konum
   (`Resources/Condu.entitlements`). İmzanın
   izinlere ve anahtara etkisi [SECURITY.md](../SECURITY.md#signature-and-entitlements)
   içindedir.

`scripts/package.sh` (`make package`) dağıtılanı yapar:

1. Uygulamayı `build-app.sh` ile, `-DSHIP` bayrağıyla ve kendi klasörlerinde
   (`build/package`, `.build/ship`) derler; testlerin sürdüğü `build/Condu.app`
   değişmez. Boyut, uyumluluk ve yasak taraması bu uygulamaya bakar, sonra mühre.
2. `dist/Condu-<sürüm>.zip`: `ditto -c -k --norsrc --keepParent`. `--norsrc`
   olmadan macOS'in dosyalara koyduğu işaretler (`com.apple.provenance`) arşive
   `._` dosyaları olarak girer; `ditto` onları geri toplar ama `unzip` ile
   açanın uygulamasında mühür bozulur (denendi). Arşiv açılıp mühre bir daha
   bakılır.
3. `dist/Condu.dmg`: `hdiutil` ile sıkıştırılmış, salt-okunur, içinde
   uygulama ve `/Applications` bağlantısı. Penceresinin zemini ve simgelerin yeri
   `scripts/dmg/` içindeki iki hazır dosyadan gelir; onları `scripts/make-dmg-window.sh`
   bir kez Finder'a yazdırır, yalnız pencere değişince yeniden koşulur. Finder zemini diskin
   adıyla arar: eski bir "Condu" diski de açıkken zemin beyaz kalır, yerleşim bozulmaz.
4. Anahtar zincirinde "Developer ID Application" sertifikası varsa ikisi de onunla
   ve Apple'ın zaman damgasıyla imzalanır, `notarytool` ile Apple'a gönderilir ve
   onay belgesi işlenir (`stapler`). `.zip` belge taşıyamaz: önce Apple'a
   gönderilir, belge uygulamaya işlenir, sonra yeniden paketlenir. Sertifika
   yoksa bu adım atlanır ve betik bunu söyler.
5. Anahtar varsa ve paketin duracağı adres `CONDU_PACKAGE_URL` ile verildiyse
   `dist/update.json` (`scripts/sign-update.sh`). Ardından uygulamanın kendi kodu
   bu beslemeyi ve paketi alıp uydurma, eski bir uygulamanın üzerine kurar
   (`theFeedJustMadeIsOneThisConduTakes`); kurmazsa besleme silinir ve betik
   durur. `Updater.key` boşken ya da başka bir anahtarken de böyle olur.

`scripts/update-key.sh` (`make update-key`) anahtarı bir kez yapar; nerede
durduğu ve bedeli betiğin başındadır. `scripts/release.sh` (`make release`)
hepsini denetleyip paketleri GitHub'a taslak olarak yükler; bir şey yükleyen tek
betik odur ([sırası](../CONTRIBUTING.md#releases)). Belleği ve
işlemciyi `scripts/measure.sh` ölçer; sonuçları [footprint.md](footprint.md)
içindedir.
