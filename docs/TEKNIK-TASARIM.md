# Teknik tasarım

Condu'nun **bugün kodda olan** tasarımından, kodu okuyunca görülmeyen ne varsa: nedenler, macOS'in
tuzakları ve dosyaların birlikte nasıl çalıştığı. Bir sekmenin ne yaptığı [kılavuzda](GUIDE.md), bir
dosyanın ne işe yaradığı o dosyanın başındaki yorumda, sayılar adı verilen sabitlerdedir.

Kararların nedeni [adr/](adr/), izinler ve koruma katmanları [SECURITY.md](../SECURITY.md), internete
ne gittiği ve neyin saklandığı [PRIVACY.md](PRIVACY.md), testler [TEST-PLANI.md](TEST-PLANI.md),
gerçeğine karşı neyin denenmediği [STATUS.md](STATUS.md) içindedir.

## 1. Genel bakış

Condu tek süreçli bir AppKit uygulamasıdır, Dock'ta görünmez (`LSUIElement`, `.accessory`).

| Hedef | İçerik | Bağımlı olduğu |
|---|---|---|
| `ConduCore` | Karar veren her şey; ekransız sınanır | yalnızca Foundation |
| `ConduKit` | Bu kararları AppKit'e taşıyan ince katman: pencere, `Painter`, sekmeler, Ayarlar, macOS ve internet bağdaştırıcıları, denetim sunucusu | `ConduCore`, AppKit |
| `Condu` | `main.swift`: `ConduApp.main()` | `ConduKit` |

## 2. İş parçacığı modeli

- Her şey ana iş parçacığında yaşar; yavaş iş `Work` ile arka plana gider ve ana kuyruğa döner
  (bölüm 19). Kendi kuyruğu olanlar: uygulama listesinin okunması, sürücü çıkarma, çalara sorulan
  sorular, küçük filmin kodlanması.
- `PanelHost.redraw()`, `show(_:)` ve `liveChanged()` her iş parçacığından çağrılabilir. `FileGate` ve
  `I18n` kilitlidir (`NSLock`).
- `Services` sözlüğü kilitli değildir: bağdaştırıcılar ana iş parçacığında alınır, sonra taşınır.
- `async/await` yoktur; `check-compat.sh` ikilinin ona bağlanmadığını denetler.

## 3. Başlangıç akışı

`ConduApp.main()`:

1. `LaunchOptions.parse`. Bilinmeyen argümanda çıkış kodu 2; macOS'in eklediği `-NS…`, `-psn…` ve
   `-Apple…` yok sayılır.
2. **Tek kopya:** aynı paket kimliğiyle başka bir kopya çalışıyorsa ona "Ayarlar'ı aç" dağıtık
   bildirimi gider ve yenisi çıkar (`--data-dir` ve `--e2e` dışında). "Restart Condu" yeni kopyayı eskisi
   çalışırken başlatır ve `--replaces` ile eskinin süreç numarasını verir; o kopya sayılmaz.
3. `FileGate.canHoldData`, `FileGate.open(dataDir:)`; `ConfigStore`; `I18nLoader`;
   `PanelRegistry.registerAll()`.
4. `IslandController` ve `SettingsController`. Ada bağdaştırıcılarını `AppServices.adapters(options)`'tan
   alır: olağan başlatmada boş bir `Services` (gerçekleri ilk istendiğinde kurulur), `--e2e` ile betikli
   olanlar.
5. `AppServices.start`: kısayollar, oturum açılışında başlatma, masaüstünden renk, `SystemPopups`,
   güncelleyici. Ayar değişince `AppServices.configChanged` hepsini yeniden uyarlar.
6. `--e2e` ile `ControlServer`, `--settings` ile Ayarlar.

## 4. Ada penceresi

`IslandWindow` bir `NSPanel`'dir (`Island/IslandCanvas.swift`): uygulamayı öne getirmez
(`.nonactivatingPanel`), menü çubuğunun üstündedir (`statusBar + 1`), klavyeyi yalnızca içindeki bir alan
isteyince alır (`becomesKeyOnlyIfNeeded`). İçinde cam için `NSVisualEffectView` (yalnızca takımın zemini
camsa) ve her şeyi çizen tek `IslandCanvas` vardır.

Pencere adanın o anki dikdörtgeni kadardır. Hareket sırasında eski ve yeninin birleşimine büyür, bitince
(`settle`) küçülür. İnce çizgide çizilenden biraz büyüktür (`catchZone`), yoksa imleçle yakalanmazdı.

## 5. Yerleşim

### Ekranı ölçmek

`Screens.info(_:)`: çentik, `auxiliaryTopLeftArea` ile `auxiliaryTopRightArea`'nın arasında kalan
yerdir, yüksekliği `safeAreaInsets.top`; menü çubuğu `frame.maxY − visibleFrame.maxY`. Hiçbir yerde model
adı yoktur: yeni bir Mac, ekranı ne bildiriyorsa ona göre yerleşir.

### Hangi ekran

`Placement.pickScreen`, `general.follow`'a göre. İmleç ancak birden çok ekran varken, `follow` seçiliyken ve
ada kapalıyken 0,6 saniyede bir yoklanır. Ekran düzeni, Space ya da öndeki uygulama değişince 0,35 sn
beklenip yeniden yerleşilir.

### Kimse bakmıyorken

`IslandController.away`: ekranlar uyuyor ya da başka bir oturum önde. `onView`: ada görünebilir (kimse
yokken, gizliyken ve duraklatılmışken değil). Değişince sekmelere `viewChanged()`, sekme olmayanlara
`awayChanged` gider. Kimse yokken ve Mac kilitlenince açık ada kapanır; o sırada gelen pop-up dönüşte
gösterilir. Uyanış bildirimi kaçarsa bir sonraki bakış (`lookAround`) ekranın açık olduğunu görür.

### Boyutlar

`Placement.size` her `SizeClass`'ın boyutunu verir. "Asılı" ada üst kenara yapışıktır ve iki yanında 12
noktalık "omuz" vardır; "yüzen" ada (`floating`) menü çubuğunun altındadır, omuzsuzdur.

| Boyut | Ne zaman |
|---|---|
| `slim` | ince çizgi; çentikte çentiğin kendisi |
| `edge` | çentikte yer yokken canlı bir şey: çentik ve altında kenar çizgisi |
| `idle` | saat |
| `collapsed` | boş hap, sayaç, başlıksız müzik |
| `music` | başlıklı müzik |
| `level`, `popup` | seviye ve ileti pop-up'ları |
| `expanded` | açık ada |

- **Menü çubuğuna yer.** Kapalı ada, öndeki uygulamanın menülerine ya da simgelere binecekse
  `Placement.roomy` onu bir küçüğüne geçirir: önce başlık gider, sonra `slim` (canlı bir şey varken çentikte
  `edge`). Pop-up'lar ve açık ada örter. Yalnızca gövde sayılır: omuz, macOS'in menü adının çevresinde
  bıraktığı paya değebilir.
- **Neyin dolu olduğu** (`Screens.menuBarTaken`, arka planda). Simgeler: macOS 26'ya kadar
  `CGWindowListCopyWindowInfo`'daki menü çubuğu katmanı, izinsiz. macOS 27'de çubuğu `MenuBarAgent` tek
  pencere olarak çizer, bu yüzden onun Erişilebilirlik ağacındaki `AXMenuBar`'ın sol ucu okunur. Menüler:
  `NSWorkspace.menuBarOwningApplication`'ın Erişilebilirlik ağacı. Öndeki uygulama, Space ya da ekran
  değişince bakılır; macOS 27'de çubukta bir şey kayınca da (`Screens.menuBarWatch`). Geç gelen eski yanıt
  sayılmaz.
- **`IslandLayout`:** `leftEar`/`rightEar` (çentiğin iki yanı ya da hapın iki yarısı), `topInset`,
  `tabRooms`, `tabGround`, `tabBody` (sekmenin alanı; çentikli ve çentiksiz ekranda aynı boyda).
- **Sekmelerin yeri** (`TabRow`) yalnızca sayılarına bağlıdır: biri açılınca hiçbiri kaymaz.
- **Kenar çizgisi** (`IslandEdge`): sekme `p.edge(value, action)` ile ister; eylem verilmişse alt 14 nokta
  sürüklenir. Çentiğin arkasında piksel olmadığı için kapalı ada bir şarkı ya da sayaç varken 3 nokta aşağı
  iner (`Placement.edgeH`).

## 6. Görünürlük ve imleç

`PresenceRules` (`ConduCore/Presence.swift`) gizlenmeyi ve kapalı adanın boyutunu (`restSize`) söyler.

- **Hangi sekme kapalı adada** (`IslandController.livePanel`): kullanıcının sırasındaki ilk canlı sekme;
  takvim en sonda, çünkü onu kimse başlatmadı. Takvim, sıradakine bir saat kala canlıdır
  (`CalendarPanel.lookAhead`: o saatte dakikada bir bakar).
- `idle = "auto"` saattir; macOS 27'de izin yokken, ada kenardan sarkıyorsa ince çizgi
  (`Screens.seesIcons`). `hidden` iken pencere ince çizginin yerinde durur: oraya gelen imleç adayı açar.

**Tam ekran** (`Screens.isFullscreen`). İşareti, macOS'in o ekrana serdiği tam ekran arka planıdır (Dock
sürecinin, masaüstü resminin bir üst katmanındaki penceresi); o yoksa menü çubuğu penceresi olmayan ve bir
pencerenin kapladığı ekran. Menü çubuğu tek başına işaret değildir: çentikli ekranda penceresi tam ekranda
da durur. Pencere adı okunmaz, bu yüzden Ekran Kaydı izni gerekmez.

**İmleç** bir `NSTrackingArea` ile izlenir, yoklanmaz. Üzerinde olup olmadığına pencereye değil adanın
yerine göre karar verilir (`pointerMoved`), çünkü kapanan adanın penceresi bir süre açık boyda kalır. Tuzaklar:

- Ada duran bir imlecin altına büyürse (pop-up) macOS "girdi" der; sayılmaz, imleç dört noktadan çok
  kıpırdayınca gelmiş olur. İmleci izleyip başka ekrandan gelen ada ise onu bekleyenin altına gelmiştir.
- Kapandıktan sonra imleç hâlâ üzerindeyse, bir kez dışarı çıkmadan yeniden açılmaz.
- Bir alan klavyedeyse, dosya sürükleniyorsa ya da sekme `holdsOpen` diyorsa açık kalır. Başka yere
  tıklama kapatır: başka uygulamalardakini genel, Condu'nun kendi pencerelerindekini yerel izleyici duyar.

**Dosya sürükleme.** Üzerine dosya gelince ada açılır ve dosyaları alan sekme öne gelir: `accepts(urls)` önce
öndeki (kapalıysa en son açık olan) sekmeye, sonra yalnızca Raf'a sorulur. Ada bu sırada çoğu zaman kapalıdır,
çünkü imleç dosyayı almak için Finder'a gitmiştir; bu yüzden sekmenin "önde miyim" bilgisine bakılmaz. Dışarı
sürükleme `p.hit(…, draggable: true)` ile çizilmiş bir bölgeden başlar.

**Klavye.** Sekme `keyboardField` veriyorsa, kendi tuşuyla ya da tıklamayla açılınca klavye o alana geçer
(bugün yalnızca Arama). Ada kendiliğinden öne gelmez.

## 7. Hareket

- `Spring` ve `ShapeAnim` (`ConduCore/Motion.swift`). Uzun adımlar 1/240 sn'lik parçalara bölünür: takılan bir
  kare yayı savurmaz.
- Kare zamanlayıcısı (60 Hz) yalnızca bir şey hareket ederken çalışır. Kapalı adanın saati dakika değişince, Mac
  uyanınca ve saati ayarlanınca yeniden çizilir (`timeJumped`).
- **Ada açılırken sekme bir kez resme çizilir** (`MovingContent`), resim tuvalin üstünde kendi katmanında
  durur; opaklığını ve adanın şekline kırpılmasını pencere sunucusu yapar ([footprint.md](footprint.md)).
  İsabet bölgeleri resmi çizen `Painter`'dan gelir. Resim, biri çizim istediyse (`IslandCanvas.asked`;
  AppKit'in `needsDisplay`'i katmanlı görünümde bunu söylemez) ya da imleç başka bir şeyin üstüne geldiyse
  yenilenir. Kendisi hareket eden sekme (`requestFrame`) her karede çizilir.
- **Kare çizilirken istenen çizim sıradaki kareye biner** (`IslandController.redraw`): yoksa her tekerlek olayı
  sekmeyi bir kez daha çizdirirdi.
- Zaman `Now.date`'ten okunur, `Date()`'ten değil: testler `Now.offset` ile saati ileri sarar.

## 8. Çizim: `Painter`, isabet bölgeleri, metin alanları

**Tuval kendi belleğine çizer.** `IslandCanvas` AppKit'in `draw` yolunu kullanmaz, çünkü macOS sık çizilen bir
görünüm için hızlandırılmış çiziminin tamponlarını tutar ([footprint.md](footprint.md)). Pencerenin piksel
boyutunda `IOSurface`'ler tutar ve çizdiğini katmanının `contents`'ine verir. **Ekrana giden yüzeye çizilmez:**
katmana en son verilen ve pencere sunucusunun hâlâ tuttuğu (`isInUse`) yüzey alınmaz, yoksa ada titrer; boşta
yoksa yenisi yapılır, çizim hiç beklemez. Yüzey yapılamazsa (`plain`) AppKit'in yoluna dönülür.

`Painter` (`UI/Painter.swift`) Core Graphics ve Core Text üzerindedir; başlangıç sol üsttedir, dikdörtgenleri
`Rect` böler. Çizim üç yan ürün verir:

1. **`HitMap`:** `p.hit(rect, action)`. Tıklama en son çizilenden başlayarak eşleşir, kayan listenin dışında kalan
   kırpılır. E2E testleri aynı bölgelere adıyla basar: testin yolu gerçek tıklamanın yoludur.
2. **`FieldRequest`:** `p.field(...)`. Çizimden sonra oraya gerçek bir `NSTextField` ya da `NSTextView` konur.
   ⌘C, ⌘V ve benzerleri görünmeyen bir ana menüden bulunur (`ConduApp.textMenu`), AppKit onları alana menüsüz
   iletmez. Emoji penceresi başka bir sürecindir ve klavyeyi alır: alan bırakılmaz (`IslandWindow.resignKey`),
   pencere ekrandayken ada açık kalır (`Screens.emojiWindow`).
3. **Taşma kaydı:** `bounds` dışına taşan metin `overflow`'a yazılır; çizim testleri bu liste boş değilse düşer.

`Painter.picture` aynı kodu penceresiz bir bit eşleme çizer: çizim testleri, `shot` komutu ve `make pictures`
bunu kullanır.

## 9. Pop-up kuyruğu

`PopupQueue` (`ConduCore/Popups.swift`) saf bir durum makinesidir. Türler: `level` (simge, çubuk), `word` (simge,
tek sözcük: yalnızca **başlık** çizilir, o da durumdur; gövde neyin durumu olduğunu adlandırır), `message` (iki
satır).

- Bir seferde bir pop-up. Aynı `key`'i taşıyan yenisi eskisinin yerine geçer. Bekleyebilen, bekleyemeyen
  tarafından itilmez.
- Ada açık, gizli, duraklatılmış ya da Mac kilitliyken gelen atılır; `canWait` olan kuyruğa girer. Kilit,
  `com.apple.loginwindow`'un öne gelmesinden anlaşılır (`Screens.locked`).
- Adayı gizleyen yalnızca tam ekransa, `overFullscreen` olan yine gösterilir. Bunu yalnızca Condu'nun yanıtladığı
  ses tuşları taşır: macOS'in göstergesi o zaman çıkmaz.
- **Nereye götürdüğü** (`action`): `tab:…` bir sekmeye, `settings:…` Ayarlar'ın bir sayfasına, `first` ve `update`
  Condu'nun kendi sayfalarına. İmleç üzerinde durunca yalnızca `tab:` olan açılır; ötekiler tıklanmayı bekler.
- `canWait` olan `message` gösterilirken `IslandController.said` yayımlanır, Bildirimler sekmesi onu listesinde
  tutar. Ayarlar'a ve Condu'nun kendi sayfalarına götürenler tutulmaz.

## 10. Ayarlar: `config.toml`

Anahtarlar, varsayılanları ve aralıkları `Config.read` içindedir.

- **`Config.parse`:** bilinmeyen anahtar, yanlış tür ve aralık dışı değer `ConfigProblem` olur, o anahtar için
  varsayılan kullanılır. Dosyanın tümünü kullanılmaz kılan sorun `wholeFile`'dır.
- **`ConfigStore`** klasörü ve dosyayı izler: kimi düzenleyici yeni dosya yazıp eskisinin üstüne taşır, kimi
  olanın içine yazar. Dosya bütünüyle kullanılamıyorsa (`stuck`) geçerli ayarlar kalır ve dosyaya hiçbir şey
  yazılmaz. Açılışta böyleyse pano geçmişi kapalı sayılır: varsayılanla daha uzun bir geçmiş kırpılırdı.
  `shut`: okunan ama yazılamayan dosya.
- **`ConfigEdit.set`** tek bir satırı değiştirir; yorumlar ve sıra kalır. `ConfigStore.set` önce dosyayı yeniden
  okur (düzenleyicinin az önce kaydettiği ezilmesin), sorun sayısı artacaksa yazmaz.
- `panels` sırayı ve açık olanları tutar. Listede olmayan kapalıdır: yeni sürümle gelen sekmeyi, kendi listesi
  olan kullanıcı Ayarlar'dan açar.

## 11. Temalar

Yerleşik takımlar `Theme.builtins`'tedir; varsayılan `petrol`. 0.3.0'dan önceki varsayılanın adı `auto` da onu
verir. `island.opacity` herhangi bir takımı cam zeminli yapar, 100 düz renktir. `wallpaper` renklerini masaüstünün
resminden alır (bölüm 19); resim okunamıyorsa `glass` gibi görünür.

## 12. `FileGate`, `Kept`, `Log`

- **`FileGate`**: neyi neden kabul ettiği [SECURITY.md](../SECURITY.md#layer-1-filegate-the-only-way-to-write) ve
  [ADR 0004](adr/0004-sandbox-yerine-filegate.md) içindedir. Yollar bağlar izlenerek çözülür, henüz var olmayan son
  parçalar dahil.
- **`Kept<T>`** veri klasöründeki küçük bir JSON dosyasıdır, atomik yazılır. Çözülemeyen dosya `.bad` diye kenara
  alınır, kullanıcının verisi sessizce silinmez. Hangi dosyada neyin durduğu
  [PRIVACY.md](PRIVACY.md#what-is-kept-on-your-mac) içindedir.
- **`Log.debug`** yalnızca `CONDU_LOG` ile stderr'e yazar. İçine kullanıcıya ait içerik ve istenen adres konmaz:
  takvim günlükte o çalıştırmada verilmiş bir numarayla anılır.

## 13. Çeviri

`I18n`: anahtar İngilizce metindir. `system`, Mac'in tercih listesinden eşlenir (`Lang.matching`: `zh-Hans-CN` →
`zh-CN`, `pt-PT` → `pt-BR`). Geliştirmede depodaki `Resources` kullanılır (`AppResources.folder`).

Her metnin satırı olduğunu iki yer denetler: `check-lang.py` `tr`/`trf`'ye doğrudan yazılanları kaynaktan okur;
veri olarak durup sonradan çevrilenleri (Ayarlar'ın satırları, sekme adları) çizim testleri `I18n.asked` ile
yakalar. Tarihi `DateText` o dilin kalıbıyla yazar; sığmayınca elle kısaltılmaz, kısa kalıp kullanılır.

## 14. Ayarlar penceresi

`SettingsModel` (`ConduCore`) saf veridir: sayfalar, kutular, satırlar ve her satırın tablosu ile anahtarı.
`SettingsController` onu pencereye dizer, parçalar `SettingsParts.swift`'tedir.

- **Denetimler AppKit'indir, yalnızca kendilerini çizerler:** klavye ve VoiceOver böyle çalışır. Elle çizilen bir
  düğmenin açık mı kapalı mı olduğunu macOS söylemez, `DrawnButton.hold` söyler.
- **Her sekmenin kendi sayfası vardır** (`SettingsPage.tab`) ama listede yoktur; "Tabs" en son bakılanı açar.
- **Önizleme** (`IslandPreview`) adanın kendi çizim koduyla çizilir. Kaydırıcı sürüklenirken yalnızca o değişir,
  dosyaya bırakılınca yazılır.
- **Her değişiklik hemen dosyaya gider,** ada zaten onu izler. Ardından sayfa yeniden dizilir (`fill`): klavye aynı
  denetime, yarım kalan metin yerine döner (`takeKeyboard`); sürüklerken ya da menü açıkken dizilmez.
- **Etkisi olmayan satır gösterilmez** (`SettingsModel.idle`). Dosyada karşılığı olmayan satır (`action`)
  `AppServices.settingsAction`'a gider.
- **İzin satırı:** satırın `needs`'i (`Need`) varsa `SettingsModel.line` altındaki yazıyı ve düğmeyi çıkarır. İzin
  şartsa eksikliği uyarıdır, yalnızca ad ekliyorsa bilgidir. Durumu `PermissionDesk` bilir; pencere açıkken iki
  saniyede bir bakılır, çünkü macOS haber vermez.
- Boş `[ai] show` "hepsi" demektir, bu yüzden son yardımcı da kapatılınca `["none"]` yazılır.
- **Tuş, basılarak değişir:** beklerken Condu'nun kayıtlı tuşları bırakılır (`AppServices.holdHotkeys`), yoksa
  basılan ⌥Space aramayı açardı. macOS'in vermediği bileşim bir an denenerek anlaşılır (`Hotkeys.free`); macOS'in
  kendi aldığı tuşlar (⌘Space) pencereye hiç gelmez, satır bunu söyler.
- **Bütün ayarlar geri** (`ConfigStore.reset`): önce eskisi boş bir ada kopyalanır, kopya yazılamazsa hiçbir şey
  değişmez. `[clipboard]` korunur, çünkü daha az yer geçmişi kırpardı.

**Yenilikler** (`ConduCore/News.swift`) uygulamayla gelir. `News.due`, `state.json`'daki sürümle karşılaştırır;
0.3.0'dan önceki sürümler numaralarını yazmadığı için orada kalan sekme adı ya da `--replaces` daha önce
kullanıldığını söyler.

**Condu'nun kendi sayfaları** (`Island/OwnPages.swift`) sekme sırasında yeri olmayan birer `Panel`dir.
`IslandController.page` doluyken ada sekme yerine onu çizer (`front`), arkadaki sekme açılmış sayılmaz.

- **İlk açılış** (`FirstPage`): `state.json`'da sürüm ve sekme yoksa. `first`te bekler: sekme adı verilmeden her
  açılış onu getirir, arama tuşu getirmez. Bitene kadar `choosing` yazılı kalır.
- **Yeni sürüm** (`UpdatePage`): "Condu … is out" pop-up'ından açılır. Her sürüm kendiliğinden bir kez söylenir
  (`told`), "Look now" her zaman söyler.

## 15. Menü çubuğu simgesi

`NSStatusItem`; menüsü her açılışta kurulur (`ConduApp.menuNeedsUpdate`). Simge kapalıysa Ayarlar'a uygulamayı
yeniden açarak ulaşılır (`applicationShouldHandleReopen` ve tek kopya bildirimi).

## 16. Denetim sunucusu (yalnızca `--e2e`)

`ControlServer` bir Unix alan soketidir: her satır bir JSON komutu, her yanıt bir satır JSON. Ne zaman açıldığı ve
kimin ulaşabildiği [SECURITY.md](../SECURITY.md#the-end-to-end-control-socket) içindedir.

| Komut | Ne yapar |
|---|---|
| `ping`, `state` | sürüm; adanın durumu |
| `hover`, `open`, `close`, `finish` | imleci içeri/dışarı say; sekme aç; kapat; animasyonu bitir |
| `click`, `press` | adı verilen isabet bölgesine bas (press: sürükleyerek) |
| `type`, `key`, `keyboard`, `scroll`, `drop` | alana yaz; adanın tuşu; uygulamaya gerçek bir tuş basışı; tekerlek; dosya bırak |
| `shot` | adanın görselini PNG olarak yaz (yol `FileGate`'ten geçer) |
| `popup`, `clock`, `fullscreen`, `displays`, `menubar`, `lock`, `emoji`, `pause` | pop-up göster; saati ileri sar; tam ekran say; ekranlar uyudu ya da uyandı de; menü çubuğunda dolu yerleri söyle (`told`, `sees`); Mac'i kilitli say; emoji penceresini açık say; duraklat |
| `setting`, `settings`, `config` | bir ayarı pencerenin yaptığı gibi yaz; pencere (`page`, `press`, `folder`, `button`, `key`, `needs`); geçerli değerler ve sorunlar |
| `panel`, `opened`, `service`, `quit` | sekmenin özeti (`debugState`); açılmak istenen bağlantılar; uygulama hizmetleri; çık |

Komutlar yeni bir yol açmaz: tıklama gerçek tıklamanın gittiği `pressed`'e gider. Bu kipte `host.open`,
`host.reveal` ve ses yalnızca not edilir (`opened`), genel kısayol kaydedilmez (`{"hotkey": "search"}` onun
işini yapar), pano testin kendisinindir (`CONDU_PASTEBOARD`).

`service` betikli bağdaştırıcılara ne yanıt vereceklerini söyler ve onlardan ne istendiğini geri verir. Anahtarlar
(`usage`, `processes`, `notices`, `music`, `controls`, `seal`, `desktop`, `screen`, `picker`, `runner`,
`settingsAction`) ve alanları `App/E2EServices.swift`'tedir.

## 17. Sekme yaşam döngüsü

`Panel` (`Panels/Panel.swift`) taban sınıftır; `PanelHost` sekmenin adadan isteyebildikleridir.

| Çağrı | Ne zaman |
|---|---|
| `start()` / `stop()` | sekme açık konuma getirildiğinde / kapatıldığında ya da uygulama çıkarken. Ada kapalıyken de sürecek işler burada |
| `opened()` / `closed()` | sekme adada görünür olduğunda / görünmez olduğunda. Maliyetli iş yalnızca bu arada |
| `draw(p, r)` | her çizimde |
| `press` → `act` | çizilen bir bölgeye basıldığında |
| `fieldChanged` / `fieldCommitted` | metin alanı değişince / Enter'da |
| `key`, `scrolled` | tuş, tekerlek |
| `accepts` / `dropped`, `dragItems` / `dragOperations` / `dragEnded` | dosya bırakma ve dışarı sürükleme |
| `isLive` / `drawClosed`, `badge`, `holdsOpen` | kapalı adada gösterim, sayaç, açık tutma |
| `keyboardField` | sekme tuşla ya da tıklamayla açılınca klavyeyi alacak alan |
| `viewChanged()`, `configChanged()` | görünürlük, ayarlar değişince |
| `debugState()` | E2E için özet: sayılar ve adlar, içerik değil |

Kimlikler ve olağan sıra `PanelID.swift`'te, sınıflar `PanelRegistry.registerAll()` içindedir
(`everyTabIsRegistered`).

`Services` bağdaştırıcıların sözlüğüdür: `get(anahtar) { gerçeği kur }`; testler önceden sahtesini koyar.

| Erişim | Protokol → gerçeği | macOS tarafı |
|---|---|---|
| `searchSources`, `files` | `SearchSources`, `FileLook` → `MacSearchSources` | uygulama klasörleri, `NSMetadataQuery`, dosya simgeleri |
| `pasteboard` | `Clipboard` → `MacPasteboard` | `NSPasteboard` |
| `sealer(gate)` | `Sealer` → `KeychainSeal` | CryptoKit AES-GCM, Anahtar Zinciri |
| `volumes` | `VolumeSource` → `MacVolumes` | bağlı birimler, `unmountAndEjectDevice` |
| `chime` | `Chime` | `NSSound` |
| `net` | `NetSource` → `URLNet` | çerezsiz, önbelleksiz `URLSession` |
| `work` | `Work` | `DispatchQueue` |
| `desktop` | `Desktop` → `MacDesktop` | `NSWorkspace.desktopImageURL`, `setDesktopImageURL` |
| `lyrics` | `LyricsSource` | `net` ve `work` üzerinden LRCLIB |
| `music` | `MusicSource` → `MacMusic` | çalarların dağıtık bildirimleri; Apple Event |
| `audio` | `AudioSource` → `MacAudio` | Core Audio: ana ses düzeyi (`'vmvc'`), sessiz, çıkışlar, mikrofonun sessizi |
| `wifi` | `WifiSource` → `MacWifi` | CoreWLAN; CoreLocation yalnızca adlar için izin |
| `bluetooth` | `BluetoothSource` → `MacBluetooth` | IOBluetooth: eşleşmiş aygıtlar, bağla, ayır |
| `wireless` | `WirelessSource` → `MacWireless` | I/O Registry ve Core Audio: Bluetooth aygıtlarının gelişi ve gidişi, izinsiz ve adsız |
| `power` | `PowerSource` → `MacPower` | I/O Kit güç kaynakları |
| `appearance` | `AppearanceSource` → `MacAppearance` | `AppleInterfaceStyle`'ı okur; System Events ile değiştirir |
| `keys` | `KeySource` → `MacKeys` | `CGEventTap`; `Trust.full` |
| `processes` | `ProcessSource` → `MacProcesses` | Mach, libproc, I/O Kit disk sayaçları, `getifaddrs` |
| `usage` | `UsageSource` → `MacUsage` | `NSWorkspace` bildirimleri, boşta süre, güç iddiaları |
| `notices` | `NoticeSource` → `MacNotices` | SQLite3, salt-okunur; dosya sistemi izleyicisi |
| `runner` | `Runner` → `MacRunner` | `Process`, yalnızca `RunTool` listesi |
| `screen` | `ScreenSource` → `MacScreen` | `screencapture` (`runner` ile), Ekran Kaydı izni |
| `picker` | `FilePicker` → `MacPicker` | `NSOpenPanel` |
| `converter(gate)` | `Converter` → `MacConverter` | ImageIO, AVFoundation, PDFKit, AppKit; LibreOffice `runner` ile |

Her birinin betikli ikizi [tests.md](../.claude/rules/tests.md) içindedir. Genel kısayollar
(`System/Hotkeys.swift`) bir hizmet değil, `AppServices`'in yönettiği tek bir paylaşılan nesnedir.

## 18. Sekmeler (Faz 2)

### Zaman modeli

Takvimdeki zamanlar "1970'ten beri yerel saatin dakikaları"dır (`WallClock`): 18:00'e kurulan hatırlatıcı, saat
dilimi ne yaparsa yapsın 18:00'de kalır. Tek ayrıcalık süre olarak verilendir ("30 dakika sonra"): onda anın
kendisi tutulur (`Reminder.instant`), yoksa saatlerin değiştiği gece bir saat kayardı.

### Notlar

Yazılan, son tuştan 0,5 sn sonra kaydedilir (`Debounce`); sekme kapanırken ve uygulama çıkarken bekleyen hemen
yazılır. Büyük görünen ilk satır yalnızca harflerin boyudur (`FieldStyle.titled`), metne bir şey eklenmez. Yazılamayan
(dolu disk) not, görev ya da hatırlatıcı bir kez söylenir ve sonra yeniden denenir (`Panel.keep`, `keepAgain`).

### Todo

Satırdaki gün ya da saat `ReminderWords` ile okunur; okunamayan ya da geçmiş bir zaman sözcükleri olduğu gibi
bırakır. Yarım kalan satır (Takvim'de de) ada kapanınca silinmez.

### Takvim ve hatırlatıcılar

- **Cümle okuma** (`Calendar/Words.swift`) kaynak projeden kural kural taşındı. Tek sapma: "in 24 hours" yarın bu
  saattir, kaynakta o günün 9:00'u. Yalnızca İngilizce sözcükleri tanır.
- **Bekleme:** yalnızca sıradaki hatırlatıcıya tek bir zamanlayıcı kurulur. Tek istisna, saatlerin geri alındığı gece
  iki kez görünen bir saattir: gelene dek dakika başında bakılır. Saat, dilim ya da uyku değişince yeniden kurulur.
  Kapalı adadaki geri sayımın zamanlayıcısı ayrıdır (`lookAhead`, bölüm 6).
- **Söyleme:** `canWait` olan bir ileti. `takeDue` her birini bir kez verir; uygulama kapalıyken kaçırılan, sonraki
  açılışta "Was due …" diye söylenir.

### Arama

- **Kaynaklar.** Uygulamalar sekme açılınca arka planda okunur ve 120 sn tutulur. Sistem Ayarları sayfaları sabit bir
  listedir (`SettingsPages.all`), her birinin macOS 13 sonrası ve öncesi için birer adresi vardır. Dosyalar Mac'in
  dizininden sorulur (`NSMetadataQuery`); `~/Library` altı ve uygulama içleri atılır. Yeni soru eskisini iptal eder.
- **Sıralama** (`SearchRank.score`, küçük olan iyi): tam ad, adın başı, sözcük başları, baş harfler, içinde geçme. Hem
  kullanıcının dilindeki adla hem dosyanın adıyla aranır.
- **Hesap** (`Calc`): tek başına bir sayı ya da tarih hesap değildir; `x` yalnızca iki sayı arasında çarpıdır.
- **Uygulama satırı** (`apps.json`): çalışan uygulamanın yoluna bakılırken iki yanda da bağlar izlenir, çünkü macOS
  Safari'nin yolunu `/Applications` dışında verir. Yerinde olmayan gösterilmez ama unutulmaz.
- **Genel kısayol** (`System/Hotkeys.swift`): Carbon `RegisterEventHotKey`, izin gerektirmez. Harf, kullanıcının klavye
  düzeninde o harfi taşıyan tuştur. Kayıt özeldir (`kEventHotKeyExclusive`): macOS yoksa aynı bileşimi isteyen herkese
  haber verir ve hiçbirini reddetmez. Reddedilen bileşim ada tarafından bir kez söylenir, her ayar değişikliğinde
  sessizce yeniden denenir.
- `debugState` dosya ve klasör adlarını vermez.

### AI

Logolar `Resources/brands/*.svg`'dir ve `SVGIcon` ile çizilir: `NSImage` SVG'yi ancak macOS 13'ten itibaren okur, bu
yüzden küçük bir okuyucu yazıldı. Yalnızca bu dosyaların kullandığı kadarını okur
([tabs.md](../.claude/rules/tabs.md#drawing)).

### Dosya rafı

Yalnızca **yollar** tutulur. Dosyalara sekme açılırken arka planda bakılır (yanıt vermeyen bir ağ diski adayı
bekletmez); yerinde olmayan düşer, çıkarılmış bir diskteki kalır. Dışarı sürüklerken Condu yalnızca adresi ve izin
verdiği işlemi verir, kopyalamayı ya da taşımayı bırakılan uygulama yapar.

### Pano

- **İzleme:** macOS pano değişince haber vermez, 0,7 saniyede bir `changeCount`'a bakılır. Başlarken panoda olan
  alınmaz. Sayaç değişmiş ama alınacak bir şey yoksa üç kez daha bakılır: kimi uygulamalar panoyu önce boşaltır,
  kopyalananı bir an sonra, sayacı değiştirmeden koyar (WhatsApp bir resimde yaklaşık 0,2 sn).
- **TIFF'in baytları** çevrilmeden önce dosyaya yazılıp bırakılır (`pngFromTIFF`), çözülmüş resimle aynı anda bellekte
  durmasın diye ([footprint.md](footprint.md)).
- **Depo** (`ClipStore`): aynı şey ikinci kez eklenmez, başa taşınır. Listenin tanımadığı resim (Condu listeyi yazamadan
  bitmiştir) sonraki başlangıçta silinir; okunamayan bir liste `.bad` olarak duruyorsa silinmez, resimler onun olabilir.
- **İşaretli kopyalar:** hangisinin alındığı [PRIVACY.md](PRIVACY.md#the-clipboard-history), mühür ve anahtar
  [SECURITY.md](../SECURITY.md#secret-data) içindedir. `Sealer.seal` ve `open` macOS'e hiç sordurmaz; sorusuz
  ulaşılamıyorsa nil döner ve `asks` doğru olur. Yalnızca `unlock()` sordurur.

### Widget'lar

Sürücüler arka planda okunur (erişilemeyen bir ağ sürücüsü yanıtı uzun süre tutabilir). Sayacın zamanları duvar saatinin
milisaniyeleridir: Mac uyurken de ilerler, yeniden başlatmadan sonra sürer. Ekranlar uyurken yalnızca bitişini bekler.

## 19. Faz 3: internetten gelenler

Kime, ne zaman, ne gönderildiği [PRIVACY.md](PRIVACY.md#what-goes-online), karar ve elenen seçenekler
[ADR 0006](adr/0006-ag-istekleri.md) içindedir.

### Ağ: `Net` ve `NetRules`

Bütün istekler `NetSource`'tan geçer, gerçeği `URLNet`. `bytes(adres, most:)` ve `json(adres)` eşzamanlıdır ve yanlış
giden her şeyde `nil` döner. Kurallar saf koddur (`NetRules`), ne oldukları
[SECURITY.md](../SECURITY.md#one-way-out-net) içindedir. `Net` kendiliğinden yeniden denemez, ana iş parçacığında
yapılan isteği reddeder. Testte `URLNet(stub:)` her adresi 127.0.0.1'deki sahte sunucuya çevirir.

### Yavaş iş: `Work`

| Çağrı | Ne yapar |
|---|---|
| `work.run { … }` | arka planda, eşzamanlı |
| `work.inTurn { … }` | arka planda ama tek tek: masaüstünü değiştiren ve dosya silen işler |
| `work.main { … }` | sonucu ana kuyruğa döndürür |
| `work.pause(saniye)` | yavaş işin ortasında bekler, ana iş parçacığında asla |

`Work.onMain { … }` yavaş işin ortasında AppKit'in ana iş parçacığında istediği birkaç şeyi yapar. Testte `Work.inline`
ilk üçünü hemen yapar, `pause` beklemez.

Kalıp: bağdaştırıcıları ana iş parçacığında al, işi `work.run` içinde yap, `work.main` ile dön ve sonucun hâlâ istenip
istenmediğine bak (kullanıcı bu arada başka bir yer yazmış olabilir).

### Takip edilen takvimler

`CalendarFeeds` (`Panels/`) + `Feeds`, `ICS`, `RepeatRule`, `Zones` (`ConduCore/Calendar/`).

- **Liste** sekmenin içinde açılır ve ada kapanıp açılınca yerinde kalır: kullanıcı bağlantıyı almak için arada
  tarayıcıya gider. Bağlantı önce arka planda denetlenir (`FeedCheck`), takvim olmayan hiçbir şey saklanmaz.
- **Saklama:** bağlantı mühürlüdür. Açılamayan kayıt takip edilmez ama dosyada ve listede kilitle kalır. macOS'in sorması
  gerekiyorsa (`CalendarFeeds.lock`) "Unlock…" görünür.
- **Okuma:** `Feeds.every`, sekme açılınca `Feeds.stale`, uyanınca `CalendarFeeds.wake` (ağ hemen gelmez), hiç
  okunamamışsa `Feeds.unreadEvery`. Yanıt vermeyen takvim elindeki etkinlikleri korur. Saat dilimi değişince hepsi
  yeniden okunur: etkinlikler okundukları dilimin saatiyle durur.
- **Uyarılar** (`Feeds.due`): bir bakışta etkinlik başına en çok bir uyarı, başlangıca en yakını. Başlayalı 5 dakika
  olmamış etkinlik de söylenir (Mac uyumuş olabilir). Sıradaki uyarıya tek bir zamanlayıcı kurulur.
- **Ses** pop-up göründüğü anda ada tarafından çalınır (`IslandController.ring`), art arda gelenlerde 45 saniyede bir
  kez. Odak modunu tanımaz: macOS onu izin istemeden söylemez.

### Takvim dosyası, tekrar kuralları, saat dilimleri

- **`ICS`** RFC 5545 okur; taşınmış (RECURRENCE-ID), çıkarılmış (EXDATE) ve iptal edilmiş olanlar uygulanır. Sınırlar
  kodda ve [SECURITY.md](../SECURITY.md#what-comes-back-is-not-trusted) içindedir.
- **`RepeatRule`** dilimsiz "duvar saati" ile hesaplar. Günlükten sık tekrar eden ya da izlenemeyen kural etkinliği bir
  kez gösterir. Nasıl sınandığı [TEST-PLANI.md](TEST-PLANI.md#2-birim-testleri) içindedir.
- **`Zones`:** Outlook, Windows'un dilim adlarını yazar ("W. Europe Standard Time"); koddaki tablo onları olağan adlara
  çevirir. Farkların kendisi Foundation'dan gelir.

### Hava durumu kutucuğu

Önce yerin konumu, sonra hava sorulur; konum bellekte tutulur. `latitude` ve `longitude` verilmişse ad hiç sorulmaz;
karoya yeni bir yer yazılınca ikisi silinir, yoksa eski yerin havası yeni adla görünürdü. Süre, Mac uyurken de ilerleyen
saatle ölçülür. Yanıt gelmezse eski hava aynı gün içinde durur.

### Duvar Kağıtları

`WallpapersPanel` + `WallpaperJobs` + `WallSources`, `WallDesk`, `WallChanges` (`ConduCore/Wallpapers.swift`) +
`Desktop`, `PictureTools`.

- **Resmin adı** hangi hizmette olduğunu söyler (`OHR.…` Bing, `wh-…` Wallhaven, `ps-…` Picsum) ve dosya adının parçası
  olur; yalnızca düz adlar alınır (`WallSources.safeID`).
- **İşler** `work.inTurn` ile tek tek yapılır. Küçük kartlar daha yeni bir işe yol verir ve sıranın sonuna yeniden girer
  (`WallNews.unfinished`).
- **Koymak.** Tam resim `PictureTools.cut` ile ekrana göre kesilir ve konur. macOS eski resmi yaklaşık 0,13 sn daha
  bildirir, bu yüzden değişiklik ancak `WallDesk.settled` yenisini görünce sayılır. Peş peşe tıklamalardan sonuncusu
  geçerlidir (`WallChanges`).
- **Her gün yeni resim.** Başlarken, saatte bir, gün, Space ya da ekran değişince bakılır. Ekranda tam ekran bir uygulama
  varken konmaz: macOS resmi o uygulamanın geçici Space'ine koyar ve resim onunla gider. İstenip istenmediğine hizmete
  sorulmadan önce ve konmadan hemen önce bakılır (`notNow`). Aynı resim iki kez konmaz: kendi resmine dönen kullanıcı o
  gün rahat bırakılır.
- **Sonradan bağlanan ekran.** macOS bir ekrana son gösterdiği resmi geri verir. O, Condu'nun eski bir resmiyse
  (`WallDesk.behind`) günün resmi konur; kullanıcının kendi resmine ve elle seçtiğinden sonra (`byHand`) dokunulmaz.
- **Kullanıcının kendi duvar kağıdı** macOS'in koruduğu bir klasördeyse kartı çizilmez (`readsWithoutAsking`): macOS
  izin sorardı. Hareketli olanların hepsi için macOS aynı yer tutucu dosyayı bildirir (`Desktop.standIn`); o dosya
  kullanıcının resmi sayılmaz, geri konamaz, bu yüzden değiştirmek ikinci bir tıklama ister (`mayChange`).
- **Temizlik** (`WallDesk.canGo`): bağlı bir ekranın gösterdiği silinmez; macOS ne gösterdiğini söyleyemiyorsa hiçbir şey
  silinmez.

### Masaüstünün resminden renk

`AppServices.syncWallpaperTheme` resmi 64×64'e küçültür, `WallColours.theme` en dolu renk tonundan koyu bir zemin ve açık
bir vurgu üretir. macOS resim değişince haber vermez: başlarken, Condu değiştirince, Space değişince ve uyanınca bakılır.

### Şarkı sözleri

`LyricsSource` arka planda sorar ve son 30 parçanın yanıtını tutar, "sözü yok" yanıtını da; servis yanıt vermediyse parça
sekme açılınca yeniden sorulur.

## 20. Faz 4: macOS ile konuşan sekmeler

Karar ve elenen seçenekler: [ADR 0007](adr/0007-izinler-ve-sistem-erisimi.md).

### İzin kuralları

Hangi iznin ne için gerektiği ve macOS'in sorusunu neyin doğurduğu [SECURITY.md](../SECURITY.md#macos-permissions)
içindedir. Kodda durum bir `Permission`'dır (`allowed`, `unasked`, `refused`, `unknown`) ve her seferinde macOS'e
sordurmadan bakılır: `Automation.look(_:asking: false)`, `CBManager.authorization`, `CGPreflightScreenCaptureAccess`.
"İzin yok" tahmin edilmez, okunur (Apple Event'te -1743).

### Birkaç dinleyicili kaynaklar: `Watchers`

Ses, Wi-Fi, Bluetooth ve pili hem Hızlı Kontroller hem `SystemPopups` dinler. Bunların ve `wireless`'ın `watch`'ı bir
jeton döndürür, `unwatch` onu alır; macOS en az bir dinleyici varken dinlenir. Tek dinleyicisi olanlar (`music`, `usage`,
`notices`) jetonsuzdur.

### Müzik

İki public yol vardır:

1. **Çaların herkese gönderdiği dağıtık bildirim** (`com.apple.Music.playerInfo`,
   `com.spotify.client.PlaybackStateChanged`): ad, sanatçı, albüm, durum, süre. İzin gerekmez; `start()` içinde, ada
   kapalıyken de dinlenir.
2. **Apple Event** (`MacMusic.ask`, `cover`, `send`): parçadaki tam yer, kapak, çaların sesi ve düğmeler. macOS her çalar
   için bir kez sorar.

- **Bildirimler bekletilmez** (`.deliverImmediately`): macOS onları, bir kez öne gelip çekilmiş bir uygulamadan (Ayarlar
  açıldıysa Condu'dan) yeniden öne gelene kadar saklar.
- **Çalara ancak izin varken ve çalışırken sorulur.** Kimse yanıtlamamışsa çalar `waiting`'e girer ve "Allow…" görünür;
  macOS'e `request` sordurur. Başlangıçta bir kez sorulur: çalmakta olan parça için, o değişene kadar bildirim gelmez.
  Sekme açılınca ada yerleştikten sonra sorulur, açılış çaları beklemez.
- **Yanıt arka planda beklenir,** her biri en çok iki saniye. Yoldayken gelen bildirim ya da basılan düğme daha yenidir
  (`news`), eskiyen yanıt atılır. Düğmeler kendi kuyruklarında gider. `NSAppleScript` kullanılmaz: ilk betiğini ana iş
  parçacığında hazırlar ([footprint.md](footprint.md)).
- **Parça değişirken** çalar hâlâ eskisini söyleyebilir: yarım saniyede bir, en çok dört kez yeniden sorulur
  (`expectChange`). Kapak, çalar yeni parçanın adını söyledikten sonra istenir, yoksa eskisininki gelir.
- **Yanıt vermeyen çaların parçası unutulmaz** (`MusicAnswer.noAnswer`); yalnızca `nothing` ya da `notRunning` siler.
- **Düğme etkisini hemen gösterir** (`MusicLogic.after`), çalar almazsa geri alınır. Geç gelen bir bildirim süreyi en çok
  1,5 sn geri çekecekse çekmez (`steady`).
- **Kapak:** Music baytları verir; Spotify'ın verdiği adresin hangisinin getirildiği
  [SECURITY.md](../SECURITY.md#the-one-address-that-comes-from-another-program) içindedir. Bir albümün parçaları kapağı
  paylaşır (`fetched`); ada ince çizgiyken istenmez (`leftOut`).
- **Kapalı ada:** kenar çizgisi üç saniyede bir çizilir, uzun kayıtta daha seyrek; görünmüyorsa çizilmez.
- **Çubuklar** (`Island/RhythmBars.swift`): ada durunca üç `CALayer`'a verilir, yinelenen animasyonu pencere sunucusu
  oynatır; Condu'da zamanlayıcı yoktur. Adımlıdır, çünkü akıcı hâli pencere sunucusunu iki kattan çok yoruyordu.

### Hızlı Kontroller

Kutucuklar (`ControlsLogic.tiles`) üç türdür: `toggle` çevirir, `list` sekmenin içinde liste açar, `settings` public bir
anahtarı olmadığı için Sistem Ayarları'nı açar. Mac yalnızca sekme açıkken okunur ve dinlenir.

- **Wi-Fi:** ağlar liste açıkken aranır (`listEvery`). macOS adları yalnızca Konum izniyle verir; bir ağa bağlı olup
  olmadığı (`rssiValue`) izin istemez.
- **Bluetooth:** gücü public API ile çevrilemez. IOBluetooth'a liste açılana kadar dokunulmaz.
- **Karanlık mod:** izin yoksa `request` System Events'i başlatır, macOS'e sordurur ve yanıtı bekler; olay ancak
  "evet"ten sonra gider.

### Mac'ten gelen pop-up'lar ve ses tuşları: `SystemPopups`

Bir sekme değildir, Hızlı Kontroller kapalı olsa da çalışır. Her kaynak yalnızca pop-up'ı açıkken dinlenir (`want`).

- **Bluetooth:** kullanıcı listeyi bir kez kullanmışsa **ve** izin varsa `bluetooth`, yoksa `wireless` dinlenir; ikisi
  birden değil.
- **Ne haberdir:** yalnızca gerçek değişiklik. Başka bir çıkışa geçmek düzey haberi değildir; yeni çıkış kendi düzeyini
  söylerken geçen bir saniye sayılmaz (`settlingMs`). İznin verilmesi haber değildir.
- **Tuşlar** (`MacKeys`): dinleyicinin ne zaman kurulduğu ve izin gidince neden hemen sökülmek zorunda olduğu
  [SECURITY.md](../SECURITY.md#the-event-tap) içindedir. İzin, zamanlayıcıyla beklenir (`trustEvery`), çünkü macOS
  verildiğini haber vermez. Condu düzeyi kendisi değiştirdiyse tuş macOS'ten alınır; kendi düzeyi olmayan çıkışta, ada
  duraklatılmışken ya da ayar kapalıyken bırakılır.

### Görev Yöneticisi

- **Ölçüm yalnızca sekme açıkken ve ada yerine oturduktan sonra** (`host.moving`): yoksa ilk sayılar açılışın kendisini
  gösterir ([footprint.md](footprint.md)). `closed()` tutulan her şeyi bırakır.
- **Uygulama adları** her ölçümde sorulmaz: `.app` klasörleri aynıysa ve 5 saniye geçmediyse önceki ölçümden alınır
  (`TaskLogic.asksNames`). 5 saniye, açıldıktan biraz sonra Dock'a yerleşen bir uygulamanın × düğmesi içindir.
- **Satır** (`TaskLogic.group`): yoldaki en dıştaki `.app`; bir tarayıcı ve yardımcıları tek satırdır. Başka kullanıcının
  programı yönetici yetkisi olmadan okunamaz.
- **İşlemci** Mac'in bütün çekirdeklerinin yüzdesidir (`cpuPercent`). Süreç kimliği numara ve başlangıç zamanıdır,
  yeniden kullanılan numaraları ayırır. **Bellek** satırda fiziksel ayak izidir; soldaki sayıda macOS'in hazır tuttuğu
  dosya önbelleği sayılmaz. Etkinlik İzleyicisi'nden farkı [kılavuzdadır](GUIDE.md#questions).
- **GPU yoktur:** macOS belgelenmiş bir çağrı vermez.
- **Sonlandırma** bir durum makinesidir (`EndState`): `idle` → `confirm` → `closing` (`terminate()`) → 3 sn sonra hâlâ
  çalışıyorsa `offerForce` → "Force end" (`forceTerminate()`). Kuralları [SECURITY.md](../SECURITY.md#ending-an-app)
  içindedir. Basıldığı anda bir kez daha bakılır (`canEnd`); akış sürerken ada açık kalır.

### Ekran süresi

Ne okunduğu ve ne kadar saklandığı [PRIVACY.md](PRIVACY.md#screen-time) içindedir. macOS öne geçen uygulamayı, uykuyu ve
ekranı haber verir; arada `ScreenTime.every` ile bakılır, boş sandalye ve arkada çalışanlar sayılabilsin diye. 40
saniyeden uzun aralık uyku sayılır. Gün sayısı aşılınca "en eski" değil bugüne "en uzak" gün düşer: yanlış tarihle açılan
bir Mac hepsini yitirmesin.

### Bildirimler

Dosyanın nasıl açıldığı [SECURITY.md](../SECURITY.md#reading-notification-centre), ne okunup saklandığı
[PRIVACY.md](PRIVACY.md#notifications) içindedir.

- **Okuma** (`MacNotices.read`): `record` ile `app` birleştirilir, her kaydın verisi bir özellik listesidir (`req`
  altında `titl`, `subt`, `body`). `-wal` dosyası izlenir ve `Notices.settle` kadar beklenir.
- **Kapatılanlar** (`NoticeStore.closed`) merkezin numarası ve geldiği zamanla tutulur: numaralar SQLite satır
  numaralarıdır, en büyüğü silinince yeni gelene verilebilir. Yalnız numarayla, yeni bir bildirim gizli kalırdı.
  Okunamayan ya da kapatılan bir merkez kapatılanları unutturmaz.
- **Haber:** ilk okumada orada olanlar değildir (`primed`); sonra gelenlerin en yenisi bir kez söylenir. Kapalı ada bir
  sayı değil, görülmemişlerin numaralarını tutar (`unseen`): başka yerde okunan, sayıdan da düşer.
- **Condu'nun kendi bildirimleri** aynı listededir, eksi numaralarla.

## 21. Faz 5: Araçlar

Karar ve elenen seçenekler: [ADR 0008](adr/0008-surec-baslatma-ve-sonuc-teslimi.md).

### `Run.swift`: süreç başlatan tek yer

Neyin, hangi sınırlarla başlatıldığı [SECURITY.md](../SECURITY.md#starting-a-program-runswift) içindedir. Liste bir
`enum`'dur (`RunTool`): çağıran bir ad verir, yol vermez. Ana iş parçacığında nil döner.

### `FileGate`: sonuç teslimi

`workFolder()` yeni, boş bir klasör verir; isteyen iş bitince siler (`defer`). Yarıda kalandan artanı Araçlar sekmesi
başlarken `sweepWork()` siler. `deliver` sonucu kullanıcının klasörüne boş bir ada taşır; neyi reddettiği
[SECURITY.md](../SECURITY.md#layer-1-filegate-the-only-way-to-write) içindedir.

### Ekran görüntüsü

- **macOS'in kendi aracı alır** (`MacScreen`): `-i` alan ya da pencere, `-D<numara>` tam ekran, `-x` sessiz.
- **İzin:** macOS sorunun sorulup sorulmadığını söylemez. İzin yoksa durum `unasked`'tir, bu çalıştırmada `request()`
  çağrıldıysa `refused`. Zaten açık görünüyorsa kayıt eski bir derlemeye aittir; kutucuk listeden "−" ile çıkarmayı söyler.
- **Akış** (`ToolsJobs.shoot`): ada ekrandan kalkar (`host.hide(true)`, yoksa resme girerdi; nasıl biterse bitsin geri
  gelir) → 0,4 sn sonra araç çalışır → iş klasörü → `deliver` → pano → pop-up.
- `--data-dir` ile klasör `<veri klasörü>/screenshots`'tır: test kopyası kullanıcının Resimler'ine yazmaz.

### Dönüştürücü

Neyin neye dönüştüğü ve neyin kaybolduğu [kılavuzda](GUIDE.md#the-tabs), sonucun teslimi ve asıl dosyaya dokunulmaması
[SECURITY.md](../SECURITY.md#the-converter) içindedir.

- **Durum saf koddadır** (`ConvertWork`): `empty` → `ready` → `running` → `done`. Aynı türden olanlar birlikte dönüşür
  (`Tools.together`). Her işin numarası vardır, eski bir işin sonucu yok sayılır. İş ada kapalıyken de sürer.
- **Kim yapar:** `ConvertPictures` (ImageIO; 200 milyon pikselden büyüğü açılmaz), AVFoundation (ses, film),
  `ConvertDocuments` (AppKit'in okuyucuları; PDF'e TextKit, A4; 3000 sayfadan uzunu kesilmez, geri çevrilir), PDFKit,
  `ConvertOffice` (LibreOffice; sunumun sayfaları önce PDF yapılır).
- **LibreOffice** kendi ayar klasörüyle çalışır (`-env:UserInstallation=`), böylece kullanıcının açık olanı ne etkilenir
  ne beklenir. Kopyanın adı hep `source`'tur, çıkan ona göre tanınır.
- **Klasör yazılamıyorsa** iş yapılmadan önce durur (`needsFolder`), uzun bir film boşuna işlenmesin diye.
- **Görülen:** bir sayfadan uzun tablo satırının sığmayan sözlerini TextKit söylemeden bırakabilir (26 Aralık 2026).
- **Nedenler** (`Tools.Why`) kullanıcının dilindedir; günlüğe hiçbir dosya adı ya da yol girmez.

## 22. Faz 6: güncelleme

Karar: [ADR 0009](adr/0009-kendini-guncelleme.md). Neye hangi sırayla bakıldığı ve başarısızlığın ne bıraktığı:
[SECURITY.md](../SECURITY.md#updates). `ConduCore/Update.swift` saf kısımdır, `System/Updater.swift` denetler ve yer
değiştirir, `AppServices` ne zaman bakılacağını bilir.

- **Besleme** bir JSON dosyasıdır: `version`, `url`, `size`, `sha256`, `signature`. İmza `dev.condu.mac`, sürüm, boyut ve
  özetin, her biri kendi satırında, ECDSA P-256 imzasıdır (DER, base64): `openssl` yazar, CryptoKit okur.
- **Ne getirdiği** (`news`, `newsSignature`; 0.4.0'dan beri): her satırı `dil<tab>başlık<tab>açıklama`. Ayrı
  imzalanır, çünkü 0.3.0 eski metnin imzasını bekler ve bilmediği alanları atlar. `scripts/update-news.py` üretir;
  beslemenin sınırı 16 KB'dir. Dil Mac'te seçilir, sunucuya söylenmez.
- **Durumlar** (`Updater.State`): `unknown` → `looking` → `newest`, `out` ya da `failed`; `out` → `installing`.
- **Kim çağırır:** `syncUpdates` (ayar açıksa başlangıçtan bir dakika sonra, sonra günde bir), Ayarlar'daki düğme
  (`settingsAction("update")`) ve adadaki sayfa (`UpdatePage`). Kendiliğinden bakışın başarısızlığı söylenmez.
- **Kurma** (`fetchAndPut`) `work.inTurn` içindedir; bitince `ConduApp.restart()`.
- **İki test kapısı:** `CONDU_UPDATE_KEY` ve `ScriptedRunner.real`, yalnızca `--e2e` ile; `-DSHIP` ile derlenende ikisine
  de yol yoktur.

### Oturum açılışında başlatma

`System/LoginItem.swift`: macOS 13+'da `SMAppService.mainApp`, 12'de `FileGate` üzerinden yazılan LaunchAgent.

Anahtar dosyada değişince `AppServices.syncLogin` macOS'e bildirir; reddederse dosyaya önceki değer yazılır. Açılışta
dosyadaki değer bildirilmez: kullanıcı Condu'yu bu arada Sistem Ayarları'nda kapatmış olabilir. İkisi de açan kopyanın
yerini tutar; o kopya taşınırsa macOS sessizce hiçbir şey başlatmaz. Bu yüzden Condu her başlangıçta yerini yeniden bildirir
(`LoginItem.renew`), ama yalnızca macOS onu hâlâ başlatıyorsa.

## 23. Uyumluluk stratejisi

Hedef macOS 12.0 ve sonrası, arm64 ([ADR 0011](adr/0011-macos-12.md)).

- Dağıtım hedefi 12.0 olduğu için daha yeni bir API `#available` olmadan derlenmez (`git grep '#available' Sources`).
  `check-compat.sh` ikiliyi denetler. SF Symbols adları yedekli verilir.
- **Yerleşim sabit verilerle sınanır** (`PlacementTests`). Bunlardan yalnızca MacBook Air M2 gerçek ölçümdür, diğerleri
  mantığı sınar.
- Koda değil macOS'e ya da makineye bağlı olanlar: Bildirim Merkezi veritabanının yeri ve düzeni, Sistem Ayarları
  sayfalarının adresleri, bir Mac'in HEIC yazıp yazamadığı (`ConvertPictures.canWrite`).

## 24. Derleme ve paketleme

`scripts/build-app.sh` `build/Condu.app`'i kurar. `-no_exported_symbols` dışa açık ad listesini atar, ikili beşte bir
küçülür. İkilinin yeri araç zincirine göre değişir, betik onu SwiftPM'e sorar. Derleme başarısızsa durur: önceki
derlemeden kalan paketlenmez. İmza "Condu Local Signing" varsa onunla, yoksa geçicidir; izinlere etkisi
[SECURITY.md](../SECURITY.md#signature-and-entitlements) içindedir.

`scripts/package.sh` (`make package`) dağıtılanı `-DSHIP` ile ve kendi klasörlerinde derler, testlerin sürdüğü
`build/Condu.app` değişmez:

1. **`.zip`:** `ditto --norsrc`. Yoksa `com.apple.provenance` işaretleri arşive `._` dosyaları olarak girer ve `unzip` ile
   açanın uygulamasında mühür bozulur (denendi).
2. **`.dmg`:** penceresinin zemini ve simgelerin yeri `scripts/dmg/` içindeki hazır dosyalardan gelir; onları
   `scripts/make-dmg-window.sh` bir kez Finder'a yazdırır. Finder zemini diskin adıyla arar: başka bir "Condu" diski de
   açıkken zemin beyaz kalır.
3. **Apple onayı** ("Developer ID Application" varsa). `.zip` belge taşıyamaz: önce gönderilir, belge uygulamaya işlenir,
   sonra yeniden paketlenir.
4. **`dist/update.json`** (anahtar ve `CONDU_PACKAGE_URL` varsa). Ardından uygulamanın kendi kodu bu beslemeyi alıp
   uydurma, eski bir uygulamanın üzerine kurar (`theFeedJustMadeIsOneThisConduTakes`); kurmazsa besleme silinir.

`scripts/release.sh` (`make release`) paketleri GitHub'a taslak olarak yükler; bir şey yükleyen tek betik odur
([sırası](../CONTRIBUTING.md#releases)).
