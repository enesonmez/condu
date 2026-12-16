# Condu: kod ajanları ve katkıda bulunanlar için notlar

Condu, Windows için yazılmış [PixelPerch](https://github.com/Rover1218/PixelPerch)
uygulamasının (MIT) Apple Silicon Mac'lere resmi olmayan uyarlamasıdır: ekranın
tepesinde duran, üzerine gelince açılan ve sekmeler sunan bir "ada". Yerel bir
macOS uygulamasıdır; Swift ve AppKit ile yazılır, üçüncü taraf bağımlılığı yoktur.

[README](README.md) uygulamanın ne yaptığını kullanıcıya anlatır (İngilizce). Bu
dosya nasıl çalıştığını ve nelere dikkat edileceğini anlatır. Doğru kalsın:
burada anlatılan bir şeyi değiştirirsen burayı da değiştir.

## Pazarlık dışı kurallar

Bunlar kullanıcının koyduğu kurallardır. Bir özelliği bunlardan birini çiğnemeden
yapamıyorsan özelliği yapma; durumu yaz.

1. **Boyut ≤ 10 MB.** `scripts/check-size.sh` 10240 KB sınırını denetler.
   Bugün uygulama yaklaşık 1,8 MB (Faz 1 sonunda 1,6 MB idi). Büyük kaynak dosyası, gömülü çerçeve, kütüphane
   ekleme.
2. **Yalnızca public API.** Private framework, `dlopen`, `NSClassFromString`,
   belgelenmemiş çağrı yok. Public karşılığı olmayan kutucuk Sistem Ayarları'nın
   ilgili sayfasını açar (`SystemSettings.open`).
3. **Sistem dosyalarına dokunulmaz.** Yönetici yetkisi, `sudo`, ayrıcalıklı
   yardımcı, sistem uzantısı yok. Başka uygulamaların ayarına yazılmaz
   (`defaults write`, `CFPreferencesSet…` yok).
4. **Her dosya yazması `FileGate` üzerinden.** `FileManager` ile ya da
   `Data.write` ile doğrudan yazma, taşıma, silme yok. Tek istisna
   `Sources/ConduCore/FileGate.swift` dosyasının kendisidir.
5. **Süreç başlatma yalnızca `Sources/ConduKit/System/Run.swift` üzerinden.**
   Bu dosya henüz yok; ilk gereken özellikle birlikte yazılacak. Başka hiçbir
   yerde `Process()`, `NSTask`, `posix_spawn`, `system()` kullanılmaz.
6. **Dock özelliği yok.** macOS Dock'u değiştirilmez, gizlenmez, taklit edilmez.
   Kaynaktaki dock, Jump List, tepsi simgeleri ve Win+1–9 kapsam dışıdır.
7. **Dağıtım hedefi macOS 11.0, yalnızca arm64.** Daha yeni her API
   `#available` ile korunur ve eski sürüm için bir yol bırakılır.
8. **`async/await` yok.** Dil modu Swift 5. Eşzamanlılık kütüphanesi macOS 11'de
   bulunmaz; `scripts/check-compat.sh` ikilinin ona bağlanmadığını denetler.
   Arka plan işi `DispatchQueue` ile yapılır.
9. **SwiftUI yok, üçüncü taraf bağımlılık yok.** `Package.swift` içinde
   `dependencies` bulunmaz.
10. **Varsayılanlar temkinli.** Otomatik başlatma ve güncelleme denetimi kapalı
    gelir. Güncelleme adresi verilene kadar güncelleme hiç çalışmaz.
11. **Commit'ler yereldir.** Uzak depoya hiçbir şey gönderilmez (`git push` yok).

2–5. kuralları `scripts/check-forbidden.sh` kaynakta ve derlenmiş ikilide arar.
Bir satır gerçekten gerekli ve zararsızsa sonuna `// allowed: <neden>` yazılır;
bunu keyfi kullanma.

## Komutlar

Yalnızca Command Line Tools yeter, Xcode gerekmez.

```sh
make build     # hata ayıklama derlemesi
make app       # build/Condu.app: sürüm derlemesi, arm64, geçici (ad hoc) imzalı
make test      # birim testleri + çizim testleri (ConduCoreTests, ConduKitTests)
make shots     # çizim testlerini koşar, görselleri build/shots altına yazar
make e2e       # uygulamayı derler, başlatır ve uçtan uca sürer (E2ETests)
make gates     # boyut + uyumluluk + yasaklı API taraması
make all       # app, test, e2e, gates
make clean
```

- Testler Swift Testing ile yazılır (`import Testing`, `@Test`, `#expect`).
  Command Line Tools'ta bu çerçevenin yolu elle verilmelidir; `scripts/test.sh`
  bunu yapar. `swift test` komutunu doğrudan çağırma, `make` hedeflerini kullan.
- Testler tek tek koşar (`--no-parallel`): çizim testleri AppKit kullanır, E2E
  testleri de aynı ekran köşesini paylaşır.
- `Makefile` içinde `make measure` ve `make package` hedefleri var, ama
  `scripts/measure.sh` ve `scripts/package.sh` henüz yazılmadı (Faz 6).
- `scripts/make-icon.swift` yalnızca simge değişince çalıştırılır.
- Swift Testing, `#expect(...)` içinde `mutating` çağrıya izin vermez; çağrıyı
  bir üst satırda yapıp sonucu sına. `scripts/hoist-mutating.py` bunu bir test
  dosyasında toplu yapan yardımcıdır.
- Ortam değişkenleri: `CONDU_LOG=1` hata ayıklama çıktısını stderr'e yazar;
  `CONDU_LANG=tr` dili zorlar; `CONDU_SHOTS=<klasör>` çizim testlerinin PNG
  yazacağı yer; `CONDU_APP=<yol>` E2E'nin süreceği paket; `CONDU_RESOURCES=<klasör>`
  kaynak klasörünü değiştirir.
- `.build/`, `build/`, `dist/` git'te yoktur.

## Yapı

| Hedef | Ne içerir |
|---|---|
| `ConduCore` | Saf mantık. AppKit yok; her kuralı ekransız sınanabilir. |
| `ConduKit` | AppKit arayüzü ve macOS'e açılan ince bağdaştırıcılar. |
| `Condu` | Yalnızca `main.swift`: `ConduApp.main()` çağrısı. |
| `ConduCoreTests` | Birim testleri. |
| `ConduKitTests` | Pencere açmadan çizim testleri (`Support.swift`: `FakeHost`, `Draw`). |
| `E2ETests` | Derlenmiş `.app`'i başlatıp denetim soketiyle süren testler (`Harness.swift`). |

`Sources/ConduCore/`:

| Dosya | İş |
|---|---|
| `Placement.swift` | Adanın ekrandaki yeri ve her durumdaki boyutu (`ScreenInfo` → `IslandLayout`) |
| `Presence.swift` | Gizli mi, kapalıyken hangi boyutta, imleç ne kadar beklemeli |
| `Motion.swift` | `Spring`, `Scroll`, `Now` (testlerin ileri sardığı saat) |
| `Geometry.swift` | `Rect` (sol üst köşeden, nokta cinsinden) |
| `Hit.swift` | `Action`, `HitRegion`, `HitMap` |
| `Popups.swift` | `Popup`, `PopupQueue`, `LaunchOptions` |
| `Config.swift`, `TOML.swift`, `ConfigEdit.swift` | Ayar tipleri ve okuma; TOML alt kümesi; tek anahtar düzenleme |
| `SettingsModel.swift` | Ayarlar penceresinin sayfaları ve satırları (saf veri) |
| `Theme.swift`, `PanelID.swift` | Renk takımları; sekmelerin adları, başlıkları, simgeleri |
| `FileGate.swift`, `Kept.swift` | Tek yazma kapısı; veri klasöründe atomik JSON dosyaları ve `Log` |
| `Calendar/` | `Dates` (gün, ay, `WallClock`), `Words` ("call mum 6pm" ayrıştırma), `Reminders` (hatırlatıcı listesi) |
| `NotesTodos.swift` | Notların ve görevlerin modeli, sıralaması, sınırları |
| `I18n.swift` | Diller, `tr`, `trf` |
| `Version.swift` | Sürüm (derleme betiği buradan okur) |

`Sources/ConduKit/`:

| Klasör | İş |
|---|---|
| `App/` | `ConduApp` (uygulama, menü çubuğu simgesi), `ConfigStore`, `AppServices`, `ControlServer` |
| `Island/` | `IslandController` (ada), `IslandCanvas` (pencere ve görünüm), `IslandParts` (sekme satırı, pop-up çizimi, saat) |
| `UI/` | `Painter`; `Helpers` (`DateText`, `Debounce`, `p.struck`, `p.tag`, `p.heading`) |
| `Panels/` | `Panel`, `PanelHost`, `Services`, `PanelFactory`, `PanelRegistry`; her sekme buraya (`NotesPanel`, `TodoPanel`, `CalendarPanel`) |
| `Settings/` | Ayarlar penceresi |
| `System/` | macOS bağdaştırıcıları: `Screens`, `LoginItem`; ileride `Run` ve diğerleri |

Her dosya ne işe yaradığını ve neden öyle olduğunu anlatan bir başlık yorumuyla
başlar. Önce onu oku. Ayrıntılı tasarım: [docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md).

## Nasıl çalışır (kısaca)

- **Tek UI iş parçacığı.** `ConduApp` ayarları, adayı, Ayarlar penceresini ve
  menü çubuğu simgesini tutar. Yavaş her iş arka kuyrukta yapılır, sonuç ana
  kuyruğa döner. `host.redraw()`, `host.show(_:)` ve `host.liveChanged()` her iş
  parçacığından çağrılabilir. Ana iş parçacığını bekletme.
- **Ada** etkinleşmeyen, kenarlıksız bir `NSPanel`'dir; menü çubuğunun üstünde ve
  tüm Space'lerde durur. Yeri ve boyutu `Placement` hesaplar; girdi ekrandan
  ölçülür (`Screens.info`), model adı hiçbir yerde geçmez.
- **Çizim** yalnızca bir şey değiştiğinde yapılır. Sekme çizerken neyin
  tıklanabildiğini de söyler; tıklama o listeyle eşleştirilir. Hareket sürerken
  60 Hz'lik bir zamanlayıcı çalışır, hareket bitince durur.
- **Kapalı sekme hiçbir şeye mal olmaz.** Sekmenin ihtiyacı `opened()` içinde
  başlar, `closed()` içinde durur.
- **Ayarlar** `config.toml` dosyasıdır; düzenlemeler anında etkili olur. Ayarlar
  penceresi metinde yalnızca tek anahtarı değiştirir, yorumlar ve sıra kalır.

## Sekme (panel) nasıl yazılır

1. `Sources/ConduKit/Panels/` altında `Panel` alt sınıfı yaz. Karmaşık sekme
   kendi alt klasörünü alabilir. Mantığı (ayrıştırma, sıralama, hesap) saf
   fonksiyonlar olarak `ConduCore`'a koy ve orada sına.
2. `PanelRegistry.registerAll()` içindeki sözlüğe bir satır ekle:
   `.notes: { NotesPanel(host: $0) }`. Kayıtlı olmayan sekme "Coming in a later
   version" yazan `ComingPanel` olur. Örnek olarak `NotesPanel.swift` (en
   yalını), `TodoPanel.swift` ve `CalendarPanel.swift` dosyalarına bak.
3. `draw(_ p: Painter, _ r: Rect)` içinde `Painter` ile çiz: `text`, `symbol`,
   `fill`, `card`, `button`, `iconButton`, `chip`, `toggle`, `slider`,
   `progress`, `empty`, `scroll`, `image`. Koordinatlar nokta cinsindendir,
   başlangıç sol üsttedir. Yalnızca sana verilen `r` içine çiz.
4. Tıklanabilir her şey bir isabet bölgesidir: `p.hit(rect, Action("delete",
   "note-42"))`. `hit` çağrısını o bölgenin içeriğini çizmeden önce yap (vurgu
   altta kalsın). `button`, `chip`, `toggle` gibi hazır denetimler bunu kendisi
   yapar. Tıklama `act(_ action:)` içine düşer; sürükleme gerekiyorsa
   `press(_:)` geçersiz kılınır (`Press.phase`, `Press.fraction`). `"tab"`,
   `"popup"`, `"scroll"` ve `"island.open"` kimlikleri adanındır, kullanma.
5. Metin alanı: `p.field("title", in: rect, text: value, placeholder: tr("…"))`.
   Canlıda görünüm oraya gerçek bir `NSTextField`/`NSTextView` koyar; görselde
   metin çizilir. Değişiklik `fieldChanged`, Enter `fieldCommitted` ile gelir.
   Klavyeyi vermek için `host.focus("title")`.
6. Kayan liste: `p.scroll(in:contentHeight:&scroll) { offset in … }`.
7. macOS'e açılan her şey bir bağdaştırıcıdır ve `host.services` üzerinden
   alınır: `host.services.get("audio") { CoreAudioAdapter() }`. Bağdaştırıcı bir
   protokolün arkasında durur; testler `services.slots["audio"]` içine sahtesini
   koyar. Sekme `NSWorkspace`, `NSPasteboard` gibi şeyleri doğrudan çağırmaz.
8. Saklanan veri `Kept<T>("notes.json", gate: host.gate)` ile okunur ve yazılır.
   Yazarken her tuşta değil, `Debounce` ile kısa bir aradan sonra kaydet;
   `closed()` ve `stop()` içinde bekleyeni hemen yaz (`flush`). Bağlantı açmak
   için `host.open(url)` (E2E bunu yakalar). Zaman için `Now.date`,
   `Now.uptimeMs` ve `WallClock` kullan, `Date()` değil: testler saati ileri
   sarar. Tarih ve saat metinleri `DateText` ile yazılır
   (`Sources/ConduKit/UI/Helpers.swift`).
9. Kapalı adada bir şey gösterecekse (müzik gibi) `isLive` ve `drawClosed`;
   sayaç gösterecekse `badge`; alan klavyedeyken ada açık kalsın diye `holdsOpen`.
   Ada kapalıyken de sürmesi gereken iş (hatırlatıcı, ekran süresi) `start()` ve
   `stop()` içindedir.
10. `debugState()` E2E'nin bakacağı özeti verir: sayılar ve adlar, asla içerik.
11. Çizim testi ve E2E senaryosu ekle (aşağıda), README'yi güncelle.

Yeni bir sekme türü eklenecekse (`PanelID`'de olmayan): `PanelID`'ye durum, başlık
ve simgeler; kendi `panels` listesi olan kullanıcılara bir kez eklensin diye
`Config.laterPanels` ve `PanelID.listVersion`.

## Ayar nasıl eklenir

1. `Config.swift`: ilgili yapıya alan ve varsayılan; `Config.parse` içinde
   okuma (aralığıyla birlikte). Bilinmeyen anahtar ve yanlış değer raporlanır,
   varsayılan kullanılır.
2. `SettingsModel.swift`: `pages()` içinde satır (`SettingRow`), `values()`
   içinde değeri. Satırın kimliği `tablo.anahtar` biçimindedir.
3. `ShellLogicTests` içindeki `everyRowHasItsOwnIdAndAValue` ve
   `everyEditIsAcceptedByTheConfig` yeni satırı kendiliğinden kapsar; yeşil
   kalmalı.
4. Kullanıcıya görünen etiket `tr` ile gösterildiği için dil dosyalarına satır
   ekle (aşağıda).

Dosyadaki bir anahtarı koddan değiştirmek için `host.setConfig(table:key:value:)`
ya da `ConfigStore.set`; değer TOML olarak verilir (`ConfigEdit.literal`).

## Çeviri (i18n)

- Anahtar İngilizce metnin kendisidir: `tr("Quit Condu")`,
  `trf("{} items", count)`. Her zaman dize sabitiyle çağır; değişken geçirme.
- Dosyalar `Resources/lang/<kod>.txt`: satır başına `İngilizce metin<TAB>çeviri`.
  `#` ile başlayan satır yorumdur. Çevirisi olmayan metin İngilizce görünür.
- Çeviri `{}` yerini cümle içinde taşıyabilir ya da `{0}`, `{1}` ile sırayı
  değiştirebilir.
- Yeni İngilizce metin eklediğinde 11 dil dosyasının hepsine satır ekle.
- macOS'ten, uygulamalardan, dosyalardan gelen metinler ve ürün adı çevrilmez.
- Dosyalar kaynak projeden alındı; Condu'ya özgü yeni metinlerin çoğunun çevirisi
  henüz yok. Anahtar tutarlılığı testi (koddaki her `tr` anahtarı dosyalarda var
  mı) Faz 6'da eklenecek.

## Test beklentileri

Her özellik üç düzeyde sınanır; biri eksikse özellik bitmiş sayılmaz.

- **Birim** (`Tests/ConduCoreTests`): mantık saf fonksiyonlarda, testi orada.
  Test adı davranışı anlatan bir cümledir (`aReminderIsNotPushedAsideByTheVolume`).
- **Çizim** (`Tests/ConduKitTests`): `Draw.panel(panel, "ad")` sekmeyi pencere
  açmadan çizer; boş çıktı ve taşma (`Painter.overflow`) testi düşürür. Her sekme
  olağan genişlikte (`Draw.usual`, 508) ve en darda (`Draw.narrow`, 468), uzun
  değerlerle ve uydurma içerikle çizilir. `make shots` görselleri yazar; onlara
  gözle de bak. `FakeHost` adanın yerine geçer (`keep`/`kept` ile veri klasörüne
  dosya koyar ve okur), `TestClock` saati istenen ana kurar ve ileri sarar,
  `Draw.click` çizilen bölgeye basar.
- **Uçtan uca** (`Tests/E2ETests`): `Condu()` gerçek uygulamayı kendi geçici veri
  klasörüyle başlatır; `app.open("notes")`, `app.click("…")`, `app.type(…)`,
  `app.panel("notes")`, `app.shot()` ile sürülür. Komutlar tıklamanın ve
  klavyenin geçtiği aynı koddan geçer.

Canlı test kuralları: ses seviyesi ve duvar kağıdı kısa süre değiştirilip geri
konur; Wi-Fi, Bluetooth ve karanlık mod testlerde asla değiştirilmez (sahte
bağdaştırıcıyla sınanır). İzin gerektiren test yalnızca kullanıcı izni verdiyse
koşar; yoksa "izin bekliyor" diye raporlanır, geçti sayılmaz. Testlere, görsellere
ve günlüklere kimsenin gerçek verisi (pano, pencere başlığı, ağ adı, dosya adı)
girmez. Ayrıntı: [docs/TEST-PLANI.md](docs/TEST-PLANI.md).

## Faz kapısı

Bir faz ancak şunların hepsi sağlanınca kapanır:

- [ ] `make test` yeşil (birim + çizim)
- [ ] `make e2e` yeşil; atlanan ve "izin bekliyor" olanlar tek tek yazıldı
- [ ] `make gates` temiz: boyut ≤ 10 MB, `minos 11.0`, yalnızca arm64, yasaklı API yok
- [ ] `make shots` görsellerine bakıldı (olağan ve dar genişlik)
- [ ] README.md o ana kadar gerçekten çalışanı anlatıyor; sonraki fazlar "Coming next" altında
- [ ] `CHANGELOG.md`, `docs/ROADMAP.md` ve değişen dokümanlar güncel
- [ ] Yerel commit atıldı; push yok

## Commit kuralları

- Yalnızca yerel commit. Hiçbir zaman push etme.
- İleti İngilizce ve emir kipinde: `Add the notes tab`, `Fix the island's place
  on a hidden menu bar`. İlk satır kısa; gerekirse boş satırdan sonra neden.
- Faz kapanışı tek commit olabilir: `Phase 2: local tabs`.
- Commit'e `build/`, `.build/`, kişisel veri ya da anahtar girmez.

## Doküman dili

- `README.md` İngilizce. Diğer bütün dokümanlar Türkçe; dosya adları olduğu gibi
  kalır.
- Kod adları, komutlar, ayar anahtarları ve kod içi yorumlar İngilizce.
- Kullanıcıya görünen metnin kaynağı İngilizce'dir ve `tr` ile çevrilir.
- Dokümanlara kişi adı, e-posta, kullanıcı adı ya da ev klasörü yolu yazılmaz.
  Test makinesi yalnızca "MacBook Air M2 (Mac14,2), macOS 26.3.1" diye anılır.
- Yalnızca kodda bugün var olan şey "çalışıyor" diye yazılır; gerisi "planlanan".

## Dikkat edilecekler

- `Painter.text` metni dikdörtgeninde dikey ortalar. Metne yalnızca gereken
  satır yüksekliğini ver, ya da `top: true` kullan.
- Asılı adanın içeriği `expanded_w` değerinden dardır: omuzlar iki yandan 12'şer
  nokta alır, sekme gövdesi ayrıca 14'er nokta içeridedir.
- Çentikli ekranda açık adanın üstündeki `topInset` kadar yer çentiğin altındadır;
  oraya hiçbir şey çizilmez. `layout.content` bunu zaten dışarıda bırakır.
- Ada açıkken, gizliyken ya da duraklatılmışken gelen pop-up atılır. Mutlaka
  görülmesi gereken `canWait: true` der, sonra gösterilir.
- Metin alanları çizim sırasında değil, çizimden sonra yerleştirilir
  (`IslandCanvas.setFields`). Çizim içinde görünüm ekleme ya da kaldırma.
- `ConfigStore` dosyayı değil klasörü izler: düzenleyiciler yeni dosya yazıp
  eskisinin üstüne taşır. Değişiklik 0,2 sn bekletilerek okunur.
- `ConfigStore.set`, dosyadaki sorun sayısını artıracak bir değeri yazmaz.
- Geçici imzalı uygulama her yeniden derlemede macOS izinlerini yitirebilir;
  izinli testlerden önce izni yeniden vermek gerekebilir.
- E2E çalışırken ada ekranın tepesinde açılıp kapanır; kullanıcının kendi
  Condu'suna ve verisine dokunulmaz (`--data-dir` ile ayrı klasör).
- Kaynak proje yalnızca okunur başvurudur; derlenmez, çalıştırılmaz. Başka çentik
  uygulamalarından kod ya da düzen alınmaz.

## Durum

Sürüm 0.1.0, yayımlanmadı. Faz 0 (Temel) ve Faz 1 (Ada kabuğu) bitti; Faz 2
(Yerel sekmeler) sürüyor. 15 sekmenin hepsi sekme satırında var. Notlar, Todo ve
Takvim (hatırlatıcılarla) yazıldı ve commit edildi (`9c43d83`). AI, Arama, Raf,
Pano ve Widget'lar çalışma kopyasında yazılıyor, henüz commit edilmedi; bu
belgedeki tablolar onları içermez. Sonraki fazların 7 sekmesi `ComingPanel`.
Fazlar ve kapıları: [docs/ROADMAP.md](docs/ROADMAP.md).

Kanıtlanmayanlar: uygulama yalnızca MacBook Air M2 (Mac14,2), macOS 26.3.1
üzerinde çalıştırıldı. macOS 11–15, çentiksiz Mac'ler ve harici ekranlar yalnızca
derleme zamanı denetimi, `check-compat.sh` ve sabit verili yerleşim testleriyle
kapsanıyor.
