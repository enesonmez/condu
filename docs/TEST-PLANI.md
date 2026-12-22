# Test planı

Bu belge Condu'nun nasıl sınandığını, hangi testlerin neyi sınadığını ve neyin
testle **sınanamadığını** anlatır. Bugünkü test sayısı ve uygulamanın boyutu
[README](../README.md#status) içinde, her fazın kapısında ölçülen sayılar
[CHANGELOG](../CHANGELOG.md) içindedir.

"İzin bekliyor" durumunda test yok. Bunun nedeni izinlerin verilmiş olması
değil: izin isteyen her yol betikli (sahte) bağdaştırıcıyla sürülür, gerçek
macOS'e hiç gidilmez (bölüm 7). Dolayısıyla o yollar testle **gerçeğine karşı
kanıtlanmış değildir**.

## 1. Düzeyler

| Düzey | Hedef | Komut | Ne sınar |
|---|---|---|---|
| Birim | `Tests/ConduCoreTests` | `make test` | Saf mantık: yerleşim, ayarlar, `FileGate`, takvim, cümle okuma, not ve görev kuralları, hesap, arama sıralaması, raf, pano deposu, sayaç; takvim dosyası okuma, tekrar kuralları, saat dilimleri, ağ kuralları, hava durumu, duvar kağıdı kuralları, resimden renk, şarkı sözleri; Faz 4 ile ekran süresi sayımı, görev yöneticisi hesapları ve uygulama sonlandırma adımları, bildirim listesi ve kayıt okuma, müzik mantığı ve AppleScript metinleri, Hızlı Kontroller kutucukları, ses adımları ve pop-up sözcükleri; Faz 5 ile dosya türleri, sunulan biçimler, adlandırma, ekran görüntüsü adları ve klasörü, dönüştürücünün durumu, film ve sayfa hesapları ve `FileGate.deliver` |
| Çizim | `Tests/ConduKitTests` | `make test`, `make shots` | Sekmeler ve ada, pencere açmadan görsele çizilir; boş çıktı ve taşma hatadır; davranış sahte ev sahibiyle sınanır. Faz 5 ile gerçek dönüştürücü de burada, testin kendi yaptığı uydurma dosyalarla ve sistemin zararsız programlarını bekleyen gerçek `MacRunner` ile sınanır (`ConvertTests`, `RunTests`) |
| Uçtan uca | `Tests/E2ETests` | `make e2e` | Paketlenmiş gerçek `Condu.app`, geçici veri klasörüyle başlatılır ve denetim soketiyle sürülür |
| Kapılar | `scripts/check-*` | `make gates` | Boyut, uyumluluk, yasaklı API, belgeler |
| Gerçek girdi | elle | (aşağıda) | Faz sonlarında gerçek fare ve klavyeyle kullanım |

Testler Swift Testing ile yazılır (`@Test`, `#expect`). Yalnızca Command Line
Tools kurulu bir Mac'te çalışırlar; `scripts/test.sh` gerekli çerçeve yollarını
kendisi ekler. Testler tek tek koşar (`--no-parallel`): çizim testleri AppKit
kullanır, uçtan uca testlerde de uygulamalar ekranda aynı yere konar.

`make all` sırasıyla `app`, `test`, `e2e`, `gates` çalıştırır. `make pictures`
önce `make shots` koşar, sonra `scripts/pictures.sh` ile README'nin gösterdiği
görselleri `docs/pictures/` altına kopyalar.

## 2. Birim testleri

Bugün olanlar:

| Dosya | Konu |
|---|---|
| `PlacementTests.swift` | Çentikli, çentiksiz ve harici ekranlar için sabit verilerle yerleşim; menü çubuğuna yer açma; görünürlük kuralları; yay ve kaydırma |
| `ConfigTests.swift` | TOML alt kümesi, varsayılanlar, hata raporu, tek anahtar düzenleme |
| `FileGateTests.swift` | İzin verilen ve reddedilen yollar, `Kept` ve `.bad` dosyası, çeviri dosyaları, veri klasörünün yeri; Faz 5 ile sonuç teslimi (`deliver`) |
| `ShellLogicTests.swift` | Pop-up kuyruğu, başlatma seçenekleri, Ayarlar modeli |
| `CalendarTests.swift` | Gün ve ay hesabı, `WallClock`, hatırlatıcı cümleleri, hatırlatıcı listesi, not ve görev kuralları |
| `SearchClipTests.swift` | Hesap, arama sıralaması ve son açılanlar, raf, pano deposu, sayaç |
| `FeedsTests.swift` | Tekrar kuralları (`RepeatRuleTests`), saat dilimi adları (`ZonesTests`), takvim dosyası okuma (`ICSTests`), takip edilen takvimlerin kuralları (`FeedsTests`) |
| `NetLogicTests.swift` | Ağ kuralları (`NetRulesTests`), hava durumu (`WeatherTests`), duvar kağıdı kaynakları (`WallSourcesTests`), masaüstü ve saklama kuralları (`WallDeskTests`), resimden renk (`WallColoursTests`), şarkı sözleri (`LyricsTests`) |
| `SystemTabsTests.swift` | Ekran süresi (`ScreenLogTests`), görev yöneticisi (`TaskLogicTests`), bildirimler (`NoticesTests`), müzik (`MusicLogicTests`), Hızlı Kontroller ve pop-up'lar (`ControlsLogicTests`) |
| `ToolsLogicTests.swift` | Faz 5: dosya türleri ve ayrımı (`ToolsKindTests`), sunulan biçimler (`ToolsOffersTests`), sekmenin sözleri (`ToolsWordsTests`), ekran görüntüsü adı ve klasörü (`ToolsScreenshotTests`), küçük resmin yerleşmesi (`ToolsFittedTests`), dönüştürücünün durumu (`ConvertWorkTests`) |
| `ConvertRulesTests.swift` | Faz 5: küçük filmin boyutu ve bit hızı, PDF sayfasının ve resmin boyutu, çok parçalı sonucun adları, tablo adı, her nedenin ayrı bir cümle olması |

Faz 5'in birim testlerinin sınadıkları:

- **Dosya türleri** (`ToolsKindTests`): uzantı küçük harfe çevrilir; `.png`
  gibi bir ad gizli dosyadır, uzantı değildir; her uzantı bir türe düşer ve hiçbiri
  iki kez geçmez; birkaç dosya verilince **ilk dönüştürülebilir dosyanın türü**
  birlikte dönüştürülür, hiçbiri dönüştürülemezse hiçbir şey.
- **Sunulan biçimler** (`ToolsOffersTests`): her tür için sıra; bir dosyanın
  zaten olduğu biçim sunulmaz (`jpeg`, `tif`, `heif` doğru eşlenir) ama
  yalnızca bazılarında olan biçim sunulur; MP4'ün küçüğü her zaman anlamlıdır;
  **MP3 listede durur ve "kullanılamaz" diye işaretlidir**; tablo ve sunum
  LibreOffice yokken hiçbir şey sunmaz, PDF'in Word'e çevrilmesi de onu ister.
- **Ekran görüntüsü adı ve klasörü** (`ToolsScreenshotTests`): ad macOS'in
  yaptığı gibidir ("Screenshot 2026-12-18 at 03.45.12"), tek haneli sayılar
  sıfırla doldurulur, saat dilimi günü kaydırır; en yeni önce, yalnızca PNG
  (büyük küçük harfe bakılmaksızın), en çok istenen kadar; olağan veri
  klasöründe `~/Pictures/Screenshots`, **test kopyasında asla kullanıcının
  Resimler klasörü değil**; `~` ev klasörüdür, tam yol kendisidir, hiçbir yerden
  başlamayan yol olağan yerdir.
- **Dönüştürücünün durumu** (`ConvertWorkTests`): boştan hazıra, çalışırken
  yeni dosya alınmaz; işler 1'den numaralanır, MP3 başlatılamaz, ilerleme
  0–1'e kısılır ve başka işin ilerlemesi yok sayılır; biten iş ne yapıldığını
  gösterir, kısmen biten ayrıca söylenir, başarısız iş nedeniyle hazıra
  döner, yazılamayan klasör bir sonraki denemeye kadar hatırlanır;
  **durdurulan iş hiçbir şey söylemez**; eski bir işin sonu hiçbir şeyi
  değiştirmez.
- **Film ve sayfa hesapları** (`ConvertRulesTests`): küçük filmde kısa kenar
  720 ve şekil korunur; küçük bir film büyütülmez; kenarlar çifttir; bit hızı
  azalır ama boyutun genelde gerektirdiğini aşmaz; bir sayfa 200 nokta/inç
  çizilir ama dev afişler sınırda kalır; çok parçalı sonucun adları sıralanır
  ("report 01", "report 02").
- **Sonuç teslimi** (`FileGateTests`): sonuç henüz alınmamış bir ad alır;
  **orada olan hiçbir şey, ne olursa olsun, ezilmez**; bir klasör sonuç bütün
  olarak teslim edilir; **sistem yerleri ve Kitaplık, klasörü kim seçmiş
  olursa olsun reddedilir**; yalnızca Condu'nun kendi yaptığı teslim edilir
  (kullanıcının dosyası değil); eksik klasör yalnızca istenince yapılır ve bir
  dosya klasör yerine geçmez; bir ad klasörünün dışına çıkamaz ya da gizli
  olamaz; yazılamayan klasör bunu söyler ve sonucu korur; kimsenin dönüp
  almadığı eski iş klasörleri silinir.

Faz 4'ün birim testlerinin sınadıkları, takım takım:

- **Ekran süresi:** süreler güne ve haftaya göre toplanır; arkada geçen süre
  ayrı tutulur; en eski günler ve onların uygulamaları unutulur; bir süre
  yanlış tarihle çalışan Mac hiçbir şey yitirmez; son bakıştan beri geçen süre
  o sırada önde olan uygulamaya yazılır; uyku ve boş sandalye sayılmaz; arkada
  çalışanlar yalnızca arada bir sorulur.
- **Görev yöneticisi:** pay işlemci sayısına bölünür; bir uygulamanın
  yardımcıları onunla sayılır; başka bir sürece verilmiş aynı süreç numarası
  aynı süreç değildir; sıralama, ada göre bulma, kısa yazım; grafik ilk
  okumadan itibaren kutusunu doldurur; **bir uygulamadan önce çıkması istenir
  ve yalnızca ikinci bir "evet"ten sonra zorlanır** (`EndState`).
- **Bildirimler:** bir bildirim yalnızca bir kez yenidir; uygulamaya göre,
  en yeni önce gruplanır; kapatılan listeden çıkar ve dışarıda kalır, Condu
  kapatılanları dosyadan okuyarak başladığında da; aynı numarayla gelen yeni bildirim gösterilir;
  merkez okunamayınca kapatılanlar unutulmaz; görülmemişler yalnızca
  listede durdukça sayılır; merkez
  yeniden okununca Condu'nun kendi bildirimleri kalır; yalnızca ilk bakıştan
  sonra gelenler ve sessize alınmamış uygulamalarınkiler pop-up olur;
  merkezin bir kaydı başlığı, alt başlığı ve metniyle okunur.
- **Müzik:** çalarken konum ilerler, duraklatılınca durur; geç gelen bir
  bildirim saati geri oynatmaz; kullanıcının seçtiği çalar, yoksa çalan
  gösterilir; çaların bildirimi ve kendi yanıtı okunur (Mac'in sayı biçimi
  ne olursa olsun); düğme etkisini hemen gösterir; **çalara söylenen metin
  onu kimliğiyle anar ve uzun beklemez**; kapak yalnızca Spotify'ın kendi
  resim sunucularından alınır.
- **Hızlı Kontroller:** kutucuklar Mac'in söylediğini söyler; ses tuşuna on
  altı basış sessizden tam sese gider; ağlar birer kez, bağlı olan önce
  listelenir; pop-up'lar tek sözcükle söyler; yalnızca şarj aletinin takılıp
  çıkması ve aygıtların gelip gitmesi haberdir.

Tekrar kuralları (RRULE) üç yoldan sınandı:

- RFC 5545'in kendi verdiği örneklerden 16'sı, standardın saydığı günlerle.
- Kaynak projenin testlerindeki durumlar.
- Uydurma 4000 kural, ikinci ve yavaş bir hesapla karşılaştırıldı: o hesap
  Mac'in kendi takvimine (Foundation) her günü tek tek sorar. Kaynak proje
  aynı karşılaştırmayı bir dış kitaplıkla yapar; Condu'da dış kitaplık yoktur.

Kurallar:

- Yerleşim hiçbir zaman gerçek ekrandan sınanmaz; her Mac sınıfı için sabit
  `ScreenInfo` verilir.
- Saat testte kurulur (`Now.offset`); test gerçek saate bağlı olmaz.
- Kaynak projeden taşınan mantığın testleri de taşınır (hatırlatıcı cümleleri
  ve hesap Faz 2'de, takvim dosyası ve tekrar kuralları Faz 3'te taşındı).
- Ağ gerektiren mantık ağsız sınanır: adresi kuran ve yanıtı okuyan işlevler
  saftır, teste yanıtı test verir (`json: { … }`).

## 3. Çizim testleri

`Draw.panel(panel, "ad")` bir sekmeyi pencere açmadan görsele çizer ve şunları
denetler: çökme yok, görsel boş değil, hiçbir metin ya da şekil kutusundan
taşmıyor (`Painter.overflow`). Her sekme şu durumlarda çizilir:

- olağan genişlik (508) ve en dar genişlik (468),
- boş durum, birkaç öğe, çok öğe (kaydırma),
- uzun değerler (kesilmesi gereken başlıklar),
- uygun olan yerde açık tema (Notlar'da ve Faz 3'ün takvim listesi, hava
  durumu ve Duvar Kağıtları çizimlerinde),
- sekmenin her durumu (örneğin Pano: kapalı, boş, dolu; sayaç: duruyor,
  çalışıyor, duraklatılmış, bitmiş; kapalı adada çentikli ve çentiksiz).

Davranış da bu düzeyde sınanır: `FakeHost` adanın yerine geçer (geçici veri
klasörü, gösterilen pop-up'ların listesi), `Draw.click` çizilen bölgeye basar,
`TestClock` saati istenen ana kurar ve ileri sarar. macOS'e açılan her şeyin
yerine sahtesi konur (`services.slots`): `FakeSources` (uydurma uygulamalar ve
dosya yolları), `FakeBoard` (testin kendi panosu), `FakeVolumes` (uydurma
sürücüler; çıkarma başarısız da olabilir). Mühürleme geçici klasördeki anahtar
dosyasıyla çalışır; kullanıcının Anahtar Zinciri'ne dokunulmaz. Kilitli
anahtar `host.fakeSeal(locked:)` ile, uçtan uca `CONDU_SEAL=locked` ve `seal`
servis komutuyla sınanır; gerçek `KeychainSeal` ise `SealTests.swift` içinde
testin kendi oluşturup sildiği bir Anahtar Zinciri dosyasıyla.

Faz 3'ten beri `FakeHost` her teste üç şeyi kendiliğinden verir, böylece hiçbir
test yanlışlıkla internete ya da gerçek masaüstüne ulaşamaz:

- `NoNet`: her isteğe "yanıt yok" der.
- `MemoryDesktop`: masaüstü yalnızca hatırlanır; neyin konduğu `sets`
  listesinden okunur, `refuses` ile "macOS kabul etmedi" durumu kurulur.
- `Work.inline`: yavaş iş, istendiği yerde ve hemen yapılır; test beklemez.

Yanıt gereken test `services.slots["net"]` içine `FakeNet` koyar
(`NetTabsTests.swift`): adrese göre yanıt verir ve sorulan her adresi
hatırlar; bu yüzden test neyin **sorulmadığını** da söyleyebilir.

Bugün olanlar:

| Dosya | Takımlar |
|---|---|
| `ShellShots.swift` | sekme satırı, yer tutucu, 11 tema, pop-up'lar |
| `Scene.swift` | README resimlerinin arka planı: testin kendi çizdiği manzara ve üstünde cam ada (yalnızca `CONDU_SHOTS` varken) |
| `LocalTabsTests.swift` | Notlar, Todo, Takvim |
| `MoreTabsTests.swift` | Arama, AI, SVG görselleri, Raf, Pano, Widget'lar, Türkçe |
| `NetTabsTests.swift` | Takip edilen takvimler, hava durumu, Duvar Kağıtları, resim araçları |
| `SystemTabsTests.swift` | Faz 4'ün sekmeleri ve Mac'ten gelen pop-up'lar |
| `SealTests.swift` | Mühür: gerçek `KeychainSeal`, testin kendi Anahtar Zinciri dosyasıyla |
| `RunTests.swift` | Faz 5: süreç başlatan tek kapı (`MacRunner`, sistemin zararsız programlarıyla; `ScriptedRunner`) |
| `CaptureTests.swift` | Faz 5: ekran görüntüsü aracı (`MacScreen` betikli bir `Runner` ile) ve betikli ekran (`ScriptedScreen`) |
| `ConvertTests.swift` | Faz 5: gerçek dönüştürücü (`MacConverter`), testin kendi yaptığı dosyalarla; LibreOffice'i oynayan bir taklitle |
| `ToolsTabTests.swift` | Faz 5: Araçlar sekmesi: görseller, ekran görüntüsü davranışı, dönüştürücü davranışı |
| `LiveTests.swift` | Ağ bağdaştırıcısı (her zaman koşar); istenince gerçek hizmetler, gerçek masaüstü, gerçek ses düzeyi ve gerçek ekran görüntüsü aracı |

### Faz 4: betikli bağdaştırıcılar

Faz 4'ün sekmeleri macOS'e bir bağdaştırıcının arkasından ulaşır ve her
bağdaştırıcının aynı dosyada duran **betikli** bir ikizi vardır: yalnızca
testin söylediğini yanıtlar, kendisinden ne istendiğini hatırlar, gerçek
Mac'e hiç dokunmaz.

| Betikli bağdaştırıcı | Yerine geçtiği | Test ona ne söyler, ondan ne okur |
|---|---|---|
| `ScriptedMusic` | `MacMusic` | hangi çalar çalışıyor, sorulunca ne yanıt veriyor (parça, "bir şey çalmıyor", yanıt yok, "izin yok"), kapak; `say` ile çaların bildirimi. Okunan: `asked` (kime soruldu), `sent` (hangi düğme söylendi) |
| `ScriptedControls` (+ `ScriptedBluetooth`, `ScriptedWireless`, `ScriptedPower`) | `MacAudio`, `MacWifi`, `MacBluetooth`, `MacWireless`, `MacPower`, `MacAppearance`, `MacKeys` | ses düzeyi, sessiz, çıkışlar, mikrofon, Wi-Fi açık mı ve adı, menzildeki ağlar, adlara izin var mı, eşleşmiş aygıtlar, pil, koyu mu, Erişilebilirlik verilmiş mi; "macOS izin vermedi" durumları (`refusesPower`, `refusesConnect`, `refusesDark`); `press` ile tuş. Okunan: `did` (Mac'ten sırayla ne istendi) |
| `ScriptedProcesses` | `MacProcesses` | sırayla verilecek ölçümler, hangi uygulama sonlandırılabilir, hangisi inatçı. Okunan: `quits`, `forced` |
| `ScriptedUsage` | `MacUsage` | önde hangi uygulama var, neler çalışıyor, kaç ms'dir dokunulmadı, ekranı açık tutan bir şey var mı; `say` ile "öne geldi / gitti / döndü" |
| `ScriptedNotices` | `MacNotices` | merkezin "içeriği" ya da sorun (`needsAccess`, `unreadable`); `say` ile "dosya değişti". Okunan: `reads` (kaç kez okundu) |

`FakeHost` bunların hepsini kendiliğinden koyar; ne yanıt vereceklerini söylemek
isteyen test `host.fakeMusic()`, `host.fakeUsage()`, `host.fakeProcesses()`,
`host.fakeNotices()` ya da `host.services.scriptControls()` ile kendisininkini
alır. Böylece bunu unutan bir test de gerçek Mac'e ulaşmaz; aşağıda sayılan
birkaç test gerçek Mac'i bilerek, `Mac…` sınıflarını adıyla kurarak okur.

`SystemTabsTests` içinde davranış olarak sınananlar:

- **Ekran süresi:** bugün, bir gün ve hafta çizilir; öndeki uygulama ada
  kapalıyken sayılır ve dosyada yalnızca adlar ve süreler durur; çöp kutusu
  her şeyi ancak ikinci tıklamada unutur.
- **Görev Yöneticisi:** grafikler ve liste, belleğe ya da işlemciye göre;
  uygulamadan çıkması istenir ve yalnızca ikinci "evet"ten sonra zorlanır;
  kullanıcının kendi uygulaması olmayan şey buradan asla sonlandırılmaz.
- **Bildirimler:** kullanıcı açana kadar merkez hiç okunmaz; başlangıçta
  orada olan haber değildir ve dosya her yazışta yeniden okunmaz; yeni
  bildirim ada kapalıyken pop-up olur, uygulaması sessize alınmışsa olmaz;
  başka yerde okunan sayıdan düşer; kapatılan yeniden başlatmadan sonra da
  kapalı kalır ve dosyaya yalnızca numarası ve zamanı yazılır, Condu'nun
  kendisininki yazılmaz; merkezin veritabanı değiştirilmeden okunur (aşağıda).
- **Müzik:** "Allow…"a ya da çaların bir düğmesine basılmadan macOS soru
  çıkarmaz (`surprises` 0 kalır), izin unutulunca da; parça
  kapağı, ilerleme çizgisi ve düğmeleriyle çizilir; sözler açıkken söylenen
  satır görünür, kapalıyken hiç istenmez; Otomasyon izni yokken sekme nasıl
  izin verileceğini söyler; Spotify'ın kapağı kendi resim sunucusundan gelir
  ve seçilen çalar gösterilir; kapalı ada çalanı gösterir.
- **Hızlı Kontroller:** kutucuklar ve ses yalnızca sekme açıkken okunur; bir
  kısmı olmayan Mac (pilsiz, mikrofonsuz, Wi-Fi'siz) yine çizilir; Wi-Fi
  listesi menzildeki ağları gösterir ve Wi-Fi'yi açıp kapatır; Bluetooth
  ancak listesi açıldıktan sonra sorulur ve aygıtlar oradan bağlanır.
- **Erişilebilirlik izni** hangi yoldan verilirse verilsin birkaç saniyede
  görülür; tuşlar istenmiyorsa bakılmaz (`SystemPopupsTests`).
- **Tuş dinleyicisi** (`TheKeysGate`, gerçek dinleyici yerine ikizi): izin
  gidince olay gelmese de bir saniye içinde kalkar ve bir daha açılmaz.
- **Mac'ten gelen pop-up'lar** (`SystemPopupsTests`): ses yalnızca değişince
  gösterilir; ses tuşları yalnızca izin **ve** ayar varken alınır; şarj
  aleti, Wi-Fi ve Bluetooth gelip gidince söyler, izin yokken adsız; macOS
  çağrıyı beklettiği sırada verilen Bluetooth izni pop-up'lara da ulaşır.

- **Ayarlar penceresi** (`SettingsWindowTests`): gösterilmeden kurulup çizilir;
  izin satırları ve İzinler sayfası doğru durumu söyler; Türkçede her sayfanın
  her sözcüğü vardır ve pencereye sığar.

Faz 4'ün çizimleri de olağan ve en dar genişlikte, açık temada ve Türkçe
çizilir.

### Faz 5: betikli bağdaştırıcılar ve gerçek dönüştürücü

Faz 5'in dört bağdaştırıcısının da betikli ikizi vardır ve `FakeHost` hepsini
kendiliğinden koyar: hiçbir program başlamaz, ekran okunmaz, macOS'in
penceresi açılmaz, hiçbir dosya dönüştürülmez.

| Betikli bağdaştırıcı | Yerine geçtiği | Test ona ne söyler, ondan ne okur |
|---|---|---|
| `ScriptedRunner` | `MacRunner` | hangi programlar "var" (`tools`) ve bir çalıştırmaya ne yanıt verileceği (`answer`; yoksa her çalıştırma tutar ve hiçbir şey yazdırmaz); okunan: `ran` (ne istendi, hangi bağımsız değişkenlerle, hangi klasörde) |
| `ScriptedScreen` | `MacScreen` | izin şimdi ne (`permissionNow`), macOS'in sorusuna ne yanıt verir (`answer`), resim nasıl sonuçlanır (`result`); ilk resmin yazılmadan önce çalışan bir kancası. Okunan: `questions` (macOS kaç kez sorulurdu), `captures` |
| `ScriptedPicker` | `MacPicker` | macOS'in dosya penceresinin sıradaki seçimi (`files`, `folder`); okunan: `asked` |
| `ScriptedConverter` | `MacConverter` | hiçbir şey yapmaz, ne istendiğini hatırlar |

`ConvertTests` gerçek `MacConverter`'ı adıyla kurar ve testin kendi geçici
klasöründe yaptığı **uydurma** dosyalarda çalıştırır; LibreOffice yerine
`ScriptedRunner`, bir sonuç dosyası yazan bir taklit olarak verilir.
`RunTests` gerçek `MacRunner`'ı sistemin zararsız programlarıyla sınar
(`MacRunner(paths:)`); `screencapture` ya da `soffice` bu testlerde hiç
başlamaz. Faz 5'in sınadıkları:

- **Süreç başlatan tek kapı** (`RunTests`): liste sabit yerlerdeki iki
  programdır; bağımsız değişkenler olduğu gibi gider (kabuk yok); program
  verilen klasörde çalışır ve nasıl bittiği söylenir; kendi küçük ortamını
  alır; çok bekleyen sonlandırılır, kullanıcının durdurması da; çok konuşan
  program ne bekler ne belleği doldurur (64 KB); **ana iş parçacığında hiçbir
  şey başlatılmaz**; yalnızca gerçek, başka kimsenin değiştiremeyeceği bir
  program başlatılır; betikli ikiz hiçbir şey başlatmaz ve ne istendiğini
  hatırlar.
- **Ekran görüntüsü aracı** (`CaptureTests`): araca tam olarak ne söylendiği
  (bağımsız değişkenler); resim yalnızca dosya gerçekten oradaysa sayılır ve
  boş dosya resim değildir; seçiciden Esc ile çıkmak "vazgeçildi"dir, hata
  değil; dosyası olmayan tam ekran başarısızdır; **izne bakmak macOS'in
  sorulduğu anlamına gelmez**; betikli ekran gerçek bir, birkaç renkli resim
  yazar, ne istendiğini sırayla hatırlar, `request()` izni macOS'in yanıtına
  taşır ve sayar.
- **Dönüştürücü** (`ConvertTests`): her resim biçimi doğru boyutta ve doğru
  yönde çıkar; kamerasıyla döndürülmüş resim dik çıkar; hareketli resimden
  ilk kare gelir; saydam resim JPEG'de beyaz olur; birkaç resim her biri
  kendi şeklinde sayfa olan tek PDF olur; **hiçbir şey ezilmez**; okunamayan
  dosya söylenir ve sıradaki yine dönüştürülür. PDF'in sayfaları sırayla bir
  klasör dolusu resim olur; döndürülmüş ve kırpılmış sayfa göründüğü gibi
  çizilir; PDF'in metni düz metin olur; **parolalı PDF söylenir ve hiçbir şey
  yapılmaz**; belge okunabilir metinli PDF olur, sözlerini Word'de, RTF'te ve
  metinde korur; eski Word ve OpenDocument da okunur. Ses M4A, WAV ve FLAC
  olarak aynı uzunlukta çıkar; **macOS MP3 yazamaz ve denenmez**; film MP4,
  küçüğü ve sesi olur, küçük film büyütülmez ve sessiz film bunu söyler.
  Başlamadan durdurulunca hiçbir şey yapılmaz; yarıda durdurulunca bitenler
  kalır ve başka hiçbir şey; **yazılamayan klasör başka bir klasör ister;**
  seçilen klasör sonucu alır, sistem yeri reddedilir; **ana iş parçacığında
  hiçbir şey dönüştürülmez**. LibreOffice taklidiyle: tablo her sayfa için bir
  dosya olur, tek dosya tek dosyadır, sunumdan resim çıkar, PDF Word için okunur;
  LibreOffice'te ters giden söylenir ve arkada bir şey bırakmaz; LibreOffice
  yoksa bunu söyler ve hiçbir şey başlatmaz.
- **Araçlar sekmesi** (`ToolsTabTests`): görseller (olağan ve dar genişlikte,
  uzun adlarla; boş, son iki ekran görüntüsüyle, hazır, MP3'ün soluk
  gösterilmesi, LibreOffice'siz tablo, %42'de çalışırken, bitmiş, hatalı,
  klasör isterken, izinsiz, Türkçe). Davranış (ekran görüntüsü): **sekmeyi
  açmak macOS'e hiçbir şey sordurmaz**; izin yokken tıklama bir kez sorar,
  hiçbir resim almaz ve nasıl izin verileceğini söyler; macOS'in "evet"i
  resmi hemen aldırır; tuş izinsizken sekmeyi açar ki not görülsün; ekran
  görüntüsü testin kendi klasörüne girer, panoya kopyalanır ve hiçbir şey
  ezilmez; kopya ve ses kapalıyken ikisi de olmaz; ayardaki klasör kullanılır;
  klasör düğmesi henüz klasör yokken üstünü gösterir; vazgeçilen seçim hiçbir
  şey bırakmaz ve söylemez; başarısız olan bunu söyler; yazılamayan klasör
  söylenir; aynı anda tek ekran görüntüsü. Davranış (dönüştürücü): dosyalar
  **yalnızca sekme önde iken** ve yalnızca dönüştürülebiliyorsa alınır;
  bırakılan dosya dönüştürülür ve gösterilir; macOS'in penceresinden seçilen
  de; İptal durdurma bayrağını kurar ve durdurulan iş hiçbir şey söylemez;
  uygulama kapanınca çalışan iş durur; sekme kapalıyken biten iş sonra
  söylenir; yazılamayan klasör kullanıcıya başka klasör seçtirir.

### Gerçek Mac'i okuyan testler (her `make test` koşusunda)

Dört test betikli bağdaştırıcı yerine gerçeğini kullanır. Hepsi **yalnızca
okur**, yalnızca sayılara ve aralıklara bakar, okuduğunu yazdırmaz ve
saklamaz; hiçbiri izin istemez ve hiçbir şeyi değiştirmez.

| Test | Gerçekten çalışan | Baktığı |
|---|---|---|
| `theRealMacCanBeMeasured` | `MacProcesses.sample()` iki kez, 0,25 sn arayla | saat ilerledi, işlemci sayaçları arttı, bellek 1 GB'tan büyük ve kullanılan ≤ toplam, 10'dan çok süreç ve testin kendisi aralarında, paylar 0–100 arası. Var olmayan bir uygulama ve Finder "sonlandırılamaz" çıkar; hiçbir şey sonlandırılmaz |
| `theRealMacSaysWhatIsInFrontWithoutBeingAskedInALoop` | `MacUsage`'ın çağrıları | yalnızca yanıt verdikleri; ne yanıt verdikleri (öndeki uygulamanın adı) bakılmaz |
| `theRealSwitchesCanBeReadWithoutTouchingThem` | `MacAudio` (düzey, sessiz, mikrofon, çıkışlar, dinleyici ekle/çıkar), `MacPower`, `MacWifi` (`on`, `joined`, `name`), `MacWireless` (bak, dinleyici ekle/çıkar), `MacAppearance().dark`, `MacKeys().trusted` | düzey 0–1 arası, en çok bir varsayılan çıkış, yüzde 0–100; Erişilebilirlik verilmemişse tuş dinlemesinin **başlamadığı**; Wi-Fi kapalıyken bağlı, adı varken bağlı değil denmediği. IOBluetooth'a hiç dokunulmaz |
| `theCentresDatabaseIsReadWithoutBeingChanged` | `MacNotices`, ama **testin kendi oluşturduğu** bir veritabanına karşı | beklenen düzendeki kayıtlar okunur, sözcüksüz kayıtlar atılır, dosya okunduktan sonra bayt bayt aynıdır; olmayan dosya "erişim gerek", başka bir veritabanı "okunamıyor" der. Kullanıcının gerçek Bildirim Merkezi'ne bakılmaz |

`NetTabsTests` içinde davranış olarak sınananlar:

- **Takip edilen takvimler:** "Your calendars" listesi her durumda çizilir;
  yapıştırılan bağlantı önce denetlenir, sonra takip edilir ve dosyada
  mühürlü durur; takvim olmayan şey açıkça söylenir ve hiçbir şey saklanmaz;
  en çok sekiz takvim; etkinlikten on dakika önce not gelir ve yalnızca bir
  kez; kapatılınca gelmez; yanıt vermeyi kesen takvim etkinliklerini korur.
- **Hava durumu:** yer yazılana kadar hiçbir şey sorulmaz; kimsenin bilmediği
  bir yer ile yanıt vermeyen hizmet ayrı söylenir; her gökyüzü durumu ve uzun
  adlar kutucuğa sığar; gökyüzü resimleri gündüz ve gece, koyu ve açık temada
  çizilir.
- **Duvar Kağıtları:** sekme açılmadan hiçbir şey sorulmaz; açılınca günün
  resimleri ve kartları gelir; tıklama resmi ekrana göre kesip masaüstüne
  koyar; ters giden şey söylenir ve hiçbir şey değişmez; "her gün yeni resim"
  günde bir kez koyar; eski resimler temizlenir ama masaüstündeki asla.
- **Resim araçları:** resim ortasından, tam istenen boyuta kesilir; resmin ana
  rengi adanın temasına dönüşür.

Faz 3'ün çizimleri kendi testlerinin içinde Türkçe ve açık temayla da çizilir
(takvim listesi, hava durumu, Duvar Kağıtları; olağan ve dar genişlik).

`LiveTests` içinde her koşuda çalışan üç test (Faz 3'ten): `URLNet` https dışında hiçbir
şeyi sormaz ve ana iş parçacığında istek yapmaz (teste hiçbir istek ağa
çıkmaz); şarkı sözleri parça başına bir kez sorulur (sahte ağla); gerçek
masaüstü ne gösterdiğini söyler (yalnızca okur, değiştirmez; okunan yol
hiçbir yere yazılmaz).

`MoreTabsTests` içinde davranış olarak sınananlar:

- **Arama:** oklar gezdirir, Return açar; ⌘Return dosyayı Finder'da gösterir;
  ayar sayfaları, web satırı ve hesap yanıtı; dosya araması kapalıyken ya da
  hesap yazılmışken dosya sorulmaz; artık olmayan şey son açılanlardan düşer;
  kısayol metinleri okunur ve gösterilir ("alt+space" → "⌥Space").
- **Türkçe:** Faz 2'nin sekiz sekmesi Türkçe metinle olağan ve dar genişlikte
  çizilir (taşma testi düşürür); bir ayar sayfası Türkçe adıyla bulunur
  ("ekran" → Ekranlar). Bu test, Pano sekmesindeki çiplerin dar genişlikte
  kesildiğini buldu.
- **AI:** yalnızca istenenler ve kullanıcının kendi ekledikleri; en çok 21 ve
  hiç yokken boş durum; koddaki her yardımcının logosu var.
- **SVG:** yollar SVG'nin yazdığı gibi okunur; bir görsel kendi renkleriyle
  çizilir; uygulamayla gelen her marka görseli okunur.
- **Raf:** aynı dosya iki kez girmez, çıkarılabilir; dışarı sürükleme kopyalar
  ya da taşır; yok olan dosya raftan düşer.
- **Pano:** başlangıçta panoda olan alınmaz, aynı şey iki kez alınmaz; parola
  yöneticisinin kopyası saklanmaz; istenirse mühürlenerek saklanır (dosyada düz
  metin yok); geri kopyalama, iğneleme, silme; üst sınır ve resimlerin
  kapatılması.
- **Widget'lar:** sürücüler ve sayacın her durumu; çalışan sayaç yeniden
  başlatmadan sonra sürer; sürücü açılır ve çıkarılır.

`make shots` aynı testleri `CONDU_SHOTS` ile koşturur ve görselleri
`build/shots/` altına yazar; README'dekiler buradan seçilir (`make pictures`). Görsellere gözle de bakılır: hizalama, okunurluk
ve tema renkleri testin göremeyeceği şeylerdir. Görseller uydurma içerikle
çizilir; gerçek kullanıcı verisi kullanılmaz.

## 4. Uçtan uca testler

`make e2e` önce `make app` ile paketi derler, sonra her test için uygulamayı
şöyle başlatır:

```
Condu.app/Contents/MacOS/Condu --data-dir <geçici klasör> --e2e <unix soketi>
```

- `--data-dir` sayesinde test kullanıcının gerçek veri klasörüne dokunmaz.
- `--e2e` verilmeden denetim soketi hiç açılmaz. Soket dosyası yalnızca
  kullanıcının kendisine açıktır (kip 0600) ve satır başına bir JSON iletisi
  taşır.
- Testteki `Condu` sınıfı uygulamayı sürer: `open("notes")`, `click("todo.fold")`,
  `type("cal.new", "tea in 10 minutes", commit: true)`, `send("close")`,
  `send("clock", ["advance": 600.0])`, `state()`, `panel("calendar")`, `shot()`,
  `restart()`.
- Bağlantı açma istekleri yakalanır; test tarayıcı açmaz. Finder'da gösterme
  ve ses çalma da yalnızca kaydedilir (`opened()`).
- Uygulama testin kendi adlandırılmış panosunu izler (`CONDU_PASTEBOARD`);
  kullanıcının panosu okunmaz ve değişmez.
- `--e2e` ile başlayan uygulama genel kısayolları kaydetmez; kısayolun yaptığı iş
  `send("service", ["hotkey": "search"])` (Faz 5 ile `"screenshot"`) ile çağrılır.
- Mühür anahtarı test klasöründeki `seal.key` dosyasıdır; kullanıcının Anahtar
  Zinciri'ne dokunulmaz.
- Yeni sekmelerin senaryoları dosya aramasını kapatır (`[search] files =
  false`): kullanıcının hiçbir dosya adı okunmaz. Arama senaryosu bu Mac'teki
  uygulamaların adlarını okur (Hesap Makinesi'ni bulmak için); başka bir şey
  okumaz.
- **İnternet yerine sahte sunucu.** `--e2e` ile başlayan uygulama gerçek
  internete kendiliğinden hiç ulaşmaz. `CONDU_NET=http://127.0.0.1:<port>`
  verildiyse her isteği oraya, `/<gerçek sunucu adı>/<yol>?<sorgu>` biçiminde
  gönderir; verilmediyse her istek "yanıt yok" olur (`NoNet`). Sunucu
  `Tests/E2ETests/StubServer.swift` içindedir: bu Mac'te, yalnızca 127.0.0.1'i
  dinleyen küçük bir web sunucusu. Test ne derse onu yanıtlar ve ne
  sorulduğunu hatırlar; böylece test neyin **sorulmadığını** da söyler.
  Yönlendirme yalnızca aynı porta izlenir. `CONDU_NET`, `--e2e` olmadan hiç
  okunmaz.
- **Masaüstü yalnızca hatırlanır.** `--e2e` ile başlayan uygulamanın masaüstü
  her zaman `MemoryDesktop`'tır: "ekran şunu gösteriyor" bilgisi bellekte
  tutulur, gerçek duvar kağıdına dokunulmaz. Test, `service` komutuyla
  (`{"desktop": …}`) neyin gösterildiğini ve neyin konduğunu okur, masaüstünün
  resmini değiştirmiş gibi yapar ya da "macOS kabul etmedi" durumunu kurar.
- **macOS yerine betikli bağdaştırıcılar.** `--e2e` ile başlayan uygulamada
  `AppServices.adapters` macOS'e açılan her bağdaştırıcının yerine betikli olanı
  koyar (bölüm 3'teki tablolar). Test, `service` komutuyla onlara ne yanıt
  vereceklerini söyler ve ne istendiğini geri okur; komutun anahtarları
  [TEKNIK-TASARIM.md](TEKNIK-TASARIM.md), bölüm 16'dadır.
- **Yalnızca dönüştürücü gerçektir,** betikli bir `runner`'ın arkasında: testler
  kendi çizdikleri uydurma resimleri gerçekten dönüştürür, ama hiçbir program
  başlamaz. Ekran görüntüsü klasörü test uygulamasının veri klasörünün içindedir;
  kullanıcının Resimler klasörüne hiç yazılmaz.

### Bugünkü senaryolar

Kabuk (`ShellTests.swift`):

1. Başlar ve ekranın üst ortasında durur.
2. İmleç üzerine gelince açılır, ayrılınca kapanır.
3. Kısa bir uğrama açmaz.
4. Her sekme açılır ve bir şey çizer.
5. Son açık sekme yeniden başlatmada hatırlanır.
6. `config.toml` düzenlenince değişiklik hemen uygulanır.
7. Bozuk ayar bildirilir, geri kalanı yine uygulanır; eksik bir tırnak hiçbir
   şeyi değiştirmez ve dosyanın üzerine yazılmaz.
8. Ayarlar tek anahtar yazar ve yorumları korur.
9. Ayarlar penceresi her sayfada açılır; eksik izni söyler, düğmesi sayfasını
   açar ya da macOS'e sordurur, verilen izin kendiliğinden görünür. Takvim
   sekmesi kapalıyken "Manage…" bunu söyler.
10. Pop-up görünür ve gider.
11. Tam ekran uygulamada gizlenir ve geri gelir; bu sırada ya da Mac kilitliyken
    gelen hatırlatıcı bekler. Tam ekranda yalnızca ses tuşunun düzeyi görünür.
12. Duraklatınca yeniden gösterilene kadar gizli kalır.
13. Ayardaki dili konuşur.
14. Veri klasöründe yalnızca kendi dosyaları olur.
15. Bilinmeyen bağımsız değişkenle ikinci başlatma bunu söyler ve çıkar.
16. Lisans metinleri paketin içindedir.
17. Bir liste kayarken kapanan ada artık çizilmez.
18. Kapalı ada, altına uzanan bir menüye yer açıp çentiğe iner; yer kalınca saate
    döner.

Yerel sekmeler (`LocalTabsE2E.swift`):

1. Not yazılır, kaydedilir ve yeniden başlatmadan sonra oradadır; ikinci not
   silinince dosyadan da gider.
2. Görevler eklenir (biri tarihli), işaretlenir, yeniden başlatmada kalır,
   bitenler temizlenir.
3. Hatırlatıcı, ada kapalıyken zamanı gelince söylenir; tıklanınca Takvim açılır.
4. Uygulama kapalıyken kaçırılan hatırlatıcı bir sonraki açılışta bir kez
   söylenir.
5. Ada açıkken zamanı gelen hatırlatıcı, ada kapanana kadar bekler.
6. Takvim aylar ve günler arasında gezer.

Yeni sekmeler (`MoreTabsE2E.swift`):

1. Arama bir uygulamayı bulur (dosyasının adıyla da), açar ve hatırlar;
   yeniden başlatmadan sonra yazmadan önerir.
2. Arama bir hesabı yanıtlar ve bir Sistem Ayarları sayfasını bulur.
3. Arama kısayolu Arama'yı klavye alanındayken açar; aynı kısayol kapatır.
4. Bir yardımcı açılır (yalnızca adres kaydedilir); liste ayarları izler
   (`[ai] show`, `[[ai.apps]]`).
5. Kapalı adanın üzerine bırakılan dosyalar adayı Raf sekmesinde açar, rafta
   bekler ve yeniden başlatmada kalır.
6. Kopyalanan şey saklanır ve geri kopyalanabilir.
7. Gizli kopyalar, saklanmaları istendiğinde mühürlenir.
8. Pano geçmişi kapatılıp açılabilir.
9. Sayaç kapalı adada sürer ve bitince söyler (saat ileri sarılarak).
10. Seçilen uygulamalar Arama'da bir satırda durur ve tek tıklamayla açılır.
11. ⌘A ve ⌘Z adanın alanlarında çalışır (gerçek tuş basışlarıyla).
12. Bir alan için emoji seçilirken ada açık kalır, sonra klavye alana döner;
    klavyeyi başka bir pencere alınca kapanır.

Ağ (`NetE2E.swift`; sonuncusu istenmedikçe atlanır):

1. Sahte sunucu verilmeden kimseye hiçbir şey sorulmaz ve sekmeler bunu
   söyler.
2. Bir takvim bağlantısıyla takip edilir; bir etkinlik yaklaşınca ve başlayınca
   ada sesle söyler (saat ileri sarılarak); sekme bir süre sonra açılınca takvim
   yeniden okunur.
3. Kilitli bir takvim düğmeye basılana kadar bekler, açılışta hiçbir şey
   sormaz.
4. Ayarlar'daki düğme takvim listesine götürür.
5. Takvim olmayan şey reddedilir ve bu Mac'ten hiçbir şey çıkmaz.
6. Hava durumu yalnızca bir yer yazıldıktan sonra sorulur.
7. Duvar kağıtları listelenir, ekrana göre kesilir ve (hatırlanan) masaüstüne
   konur; hareketli bir duvar kağıdını değiştirmek iki tıklama ister ve "Yours"
   Sistem Ayarları'nı açar.
8. Her gün yeni duvar kağıdı, ada kapalıyken konur; bir uygulama tam ekrandayken
   değil, tam ekran bitince.
9. Ada renklerini masaüstünün resminden alır.
10. (`CONDU_LIVE_NET=1` ile) gerçek hizmetler gerçek uygulamaya yanıt verir.

Sistem sekmeleri (`SystemTabsE2E.swift`):

1. Ekran süresi öndeki uygulamayı sayar ve yalnızca adları ve süreleri
   saklar (saat ileri sarılarak; `screentime.json` içine bakılarak).
2. Görev Yöneticisi yalnızca açıkken ölçer ve bir uygulamayı ancak iki kez
   sorulduktan sonra sonlandırır (betikli süreçler; inatçı uygulamada "Force
   end").
3. Bildirimler açılana kadar kapalıdır; açılınca listelenir ve söylenir.
4. Başka yerde okunan bildirim kapalı adanın sayısından düşer; sekmede
   kapatılan, merkez onu tutarken uygulama yeniden başlayınca da kapalı kalır
   (ayar arada kapatılır, betikli merkez ilk okumadan önce doldurulsun diye).

Müzik ve Hızlı Kontroller (`MusicControlsE2E.swift`):

1. Çalan şey kapalı adada görünür; sekmeyi açmak soru çıkarmaz, "Allow…"
   çıkarır; düğmeler çalara söylenir ve hemen görünür; sekme kapalıyken
   hiçbir şey tıklamaz; eski `music.json` silinir ve yenisi yazılmaz.
2. Kapalı adadaki üç çubuk, parça çaldığı sürece hareket eder.
3. Otomasyon izni yokken Müzik sekmesi nasıl izin verileceğini söyler; yanıt
   vermeyen çaların şarkısı yitmez.
4. Hızlı Kontroller Mac'i açıkken okur ve basılanı çevirir (betikli Mac'in
   `did` listesinden okunur).
5. macOS'in unuttuğu Bluetooth izni açılışta sorulmaz, listesi açılınca sorulur
   ve liste yanıttan sonra kendiliğinden dolar.
6. Wi-Fi ve Bluetooth, izin verilene kadar pop-up'ta adsız, sonra adıyla
   söylenir.
7. Mac'in kendi değişiklikleri pop-up olur ve ses tuşları yalnızca izin
   varken alınır.

Araçlar (`ToolsE2E.swift`):

1. Düğmeyle ve tuşla (`{"hotkey": "screenshot"}`) alınan ekran görüntüsü
   testin kendi klasörüne girer, ada resim boyunca ekrandan kalkıp geri gelir, macOS'e hiçbir
   şey sorulmaz (izin zaten betikle verilmiş), sekme son iki resmi gösterir ve
   birine tıklamak onu açar.
2. İzin yokken: sekmeyi açmak macOS'e hiçbir şey sordurmaz; **Area**'ya basmak
   bir soru sordurur ve hiçbir resim alınmaz; sekme nasıl izin verileceğini
   söyler ve düğmesi doğru Sistem Ayarları sayfasını açar; ada kapalıyken
   tuşa basmak adayı Araçlar sekmesinde açar ki not görülsün (ve bir soru daha
   sordurur); ekran görüntüsü klasörü hiç oluşmaz.
3. Araçlar sekmesi en son açıkken kapalı adaya bırakılan resim Araçlar'a gider,
   Notlar sekmesi en son açıkken Raf'a gider. Gerçek resimler asıl dosyanın yanına dönüştürülür; **asıl dosya bayt bayt
   aynı kalır ve hiçbir şey ezilmez** (aynısı ikinci kez dönüştürülünce "holiday
   2.jpg" olur, ilki aynı kalır); iki resim "holiday.pdf" adında tek PDF olur;
   "Show it" Finder'da gösterilecek dosyayı söyler.
4. Salt-okunur bir klasördeki dosya için klasör seçtirilir ve sonuç seçilen
   klasörde çıkar (asıl klasörde hiçbir şey olmaz); macOS'in penceresinden
   seçilen dosyalar da aynı yoldan alınır.
5. Ekran görüntüsü klasörü Ayarlar'daki menüden seçilir; yazılamayacak bir klasör
   alınmaz ve ada bunu söyler.
6. Bütün bunlar boyunca hiçbir program başlatılmaz (`{"runner": true}`
   boş döner).

Şarkı sözlerinin uçtan uca senaryosu **yoktur**: sözlerin istenmesi ve
söylenen satırın gösterilmesi birim ve çizim düzeyinde sınandı (sahte ağla),
derlenmiş uygulamada sahte sunucuyla sürülmedi.

### Planlanan senaryolar

| Faz | Senaryo |
|---|---|
| 6 | Güncelleme (sahte sunucu), yazma çiti (`sandbox-exec`), 60 saniyelik dayanıklılık |
| 6 | Her sekme, çevirileri tamamlanan on dilin her birinde iki genişlikte çizilir (bugün yalnızca Türkçe) |
| 6 | Önceki sürümün veri klasörüyle başlatma: hiçbir veri yitmez, hiçbir dosya `.bad` olmaz |
| 6 | Dolu bir diskte kaydetme: var olan dosya bozulmaz |
| 6 | Yaz saati geçişini aşan hatırlatıcı (takvim etkinlikleri için bu sınanıyor, hatırlatıcılar için değil) |

## 5. Kapılar

| Betik | Sınadığı |
|---|---|
| `scripts/check-size.sh` | Paket ≤ 10 240 KB; hem dosya boyutları toplamı hem diskte kapladığı yer |
| `scripts/check-compat.sh` | `minos 11.0`, yalnızca arm64, private framework bağlantısı yok; `Info.plist`teki her izin cümlesinin imzada yetkisi var |
| `scripts/check-forbidden.sh` | Kaynakta ve ikilide yasaklı çağrı yok; neye baktığı [SECURITY.md](../SECURITY.md) içinde |
| `scripts/check-docs.py` | Belgelerde kırık bağlantı yok, test sayısı ve boyut yalnızca kendi yerinde, `CLAUDE.md` kısa, `.claude/rules/` dosyaları var olan dosyalara bakıyor |

Planlanan: `scripts/measure.sh` (boşta bellek ve CPU) ve `scripts/package.sh`.
`Makefile` içinde hedefleri var ama betikler henüz yazılmadı; Faz 6.

## 6. Canlı testlerin kuralları

Testler kullanıcının Mac'inde koşar, o yüzden:

- Hiçbir test kullanıcının veri klasörüne, belgelerine, Resimler klasörüne ya da
  ayarlarına yazmaz. Dönüştürme testleri yalnızca kendi geçici klasörlerindeki
  uydurma dosyalarla çalışır; ekran görüntüsü testleri testin kendi klasörüne
  yazar.
- **Hiçbir test gerçek bir program başlatmaz,** bir tane dışında:
  `theRealToolWritesAPicture` (`CONDU_LIVE_SCREEN=1`) gerçek `screencapture`'ı
  gerçek `MacRunner` ile, ekranın sol üst köşesindeki 8 × 8 noktalık bir kare
  için başlatır ve resmi siler. `RunTests` gerçek `MacRunner`'ı yalnızca
  sistemin zararsız programlarıyla sınar (`MacRunner(paths:)`); LibreOffice
  hiçbir testte başlatılmaz, onu oynayan bir taklit vardır.
- Gerçek ses düzeyini değiştiren tek test (`theRealVolumeFollowsAndComesBack`)
  yalnızca `CONDU_LIVE_AUDIO=1` ile koşar: düzeyi bir tuş adımının çeyreği
  kadar (1/64) oynatır ve eski yerine koyar; sessiz durumuna ve kullanılan
  çıkışa dokunmaz. Diğer bütün testlerde ses betikli bağdaştırıcıdadır.
- Gerçek masaüstünü değiştiren tek test (`aPictureGoesUpAndTheUsersOwnComesBack`)
  yalnızca `CONDU_LIVE_DESKTOP=1` ile koşar: bir resim koyar ve kullanıcının
  kendi resmini geri koyar. Diğer bütün testlerde masaüstü yalnızca hatırlanır.
- Ekran görüntüsü testleri macOS'e Ekran Kaydı sorusunu hiç sordurmaz:
  `CGRequestScreenCaptureAccess` hiçbir testte çalışmaz (betikli ekran
  sorulduğunu yalnızca sayar). Canlı test izne bakmaz ve istemez; aracı
  çalıştıran test koşucusunun izni neyse onunla çalışır.
- Wi-Fi, Bluetooth ve karanlık mod testlerde **hiç** değiştirilmez; anahtarlama
  betikli bağdaştırıcıyla sınanır. Aynı biçimde hiçbir testte bir çalara
  (Music, Spotify) soru sorulmaz ya da komut verilmez, hiçbir tuş macOS'ten
  alınmaz (olay dinleyicisi kurulmaz) ve kullanıcının Bildirim Merkezi
  okunmaz.
- Hiçbir test izin sorusu çıkarmaz: Konum, Bluetooth, Otomasyon sorularını
  tetikleyen çağrılar (`requestWhenInUseAuthorization`, IOBluetooth,
  `NSAppleScript`) hiçbir testte çalışmaz; Erişilebilirlik yalnızca
  `AXIsProcessTrusted()` ile okunur.
- Pano testleri kullanıcının panosuna hiç dokunmaz: kendi adlandırılmış
  panolarını kullanırlar.
- Testler kullanıcının Anahtar Zinciri'ne yazmaz ve ondan okumaz.
- Testler kullanıcının dosya adlarını aramaz (dosya araması kapalı ya da sahte
  kaynakla).
- Testler kendiliğinden ağa çıkmaz; ağ gereken her şey sahte ağla (`FakeNet`)
  ya da yerel sahte sunucuyla (`StubServer`) sınanır. Gerçek hizmetlere soran
  beş test yalnızca `CONDU_LIVE_NET=1` ile koşar ve yalnızca uydurma bir
  kullanıcı için gönderilecek şeyleri gönderir: "London" ve uydurma bir yer
  adı, tek bir tanınmış şarkı, herkese açık bir tatil takvimi.
- Hiçbir test gerçek bir uygulamayı sonlandırmaz. Sonlandırma akışı betikli
  süreçlerle sınanır; gerçek `MacProcesses` ile yalnızca var olmayan bir
  uygulamanın ve Finder'ın "sonlandırılamaz" çıktığı denetlenir. (Plan, testin
  kendi başlattığı bir süreci sonlandırmayı öngörüyordu; Faz 4'te uygulama
  süreç başlatmadığı ve test de başlatmadığı için bu yapılmadı. Faz 5 iki
  program başlatır ama onları da hiçbir test gerçekten sonlandırmaz.)

### Gerçek hizmetlere soran testler

Sahte bir sunucu, gerçek hizmetin bugün nasıl yanıt verdiğini bilemez; bunu
yalnızca gerçeğine sormak gösterir. Aşağıdaki testler kendiliğinden koşmaz,
olağan koşularda "atlandı" görünür. Son sütun, bir test yeniden koşulunca
güncellenir:

| Nasıl açılır | Test | En son elle koşulduğu gün |
|---|---|---|
| `CONDU_LIVE_NET=1 make test` | `LiveNet` takımı, 4 test: gerçek hizmetler | 19 Aralık 2026, geçti |
| `CONDU_LIVE_NET=1 make e2e` | `theRealServicesAnswerTheRealApp`: gerçek uygulama gerçek hizmetlere sorar | 19 Aralık 2026, geçti |
| `CONDU_LIVE_DESKTOP=1 make test` | `aPictureGoesUpAndTheUsersOwnComesBack`: gerçek masaüstü | 17 Aralık 2026, geçti |
| `CONDU_LIVE_AUDIO=1 make test` | `theRealVolumeFollowsAndComesBack`: gerçek ses düzeyi | 19 Aralık 2026, geçti |
| `CONDU_LIVE_SCREEN=1 make test` | `theRealToolWritesAPicture`: gerçek ekran görüntüsü aracı | 19 Aralık 2026, geçti |

17 Aralık'ta gerçek hizmetlerde görülenler: Open-Meteo "London" için yanıt, uydurma bir
ad için "böyle bir yer yok" verdi; dokuz duvar kağıdı bölümünün her biri en az 8
resim ve birer kart, üç hizmetin her biri 2940×1912'ye kesilen bir tam resim
verdi; LRCLIB tanınmış bir şarkının sözlerini, herkese açık bir Google takvimi
tatilleri verdi; derlenmiş uygulama Open-Meteo'ya ve Bing'e kendisi sordu
(`CONDU_NET=live`). Masaüstü testinde ekranda sıradan bir resim dosyası vardı.

### Gerçek ekran görüntüsü aracı testi (Faz 5)

`CONDU_LIVE_SCREEN=1` ile koşan `theRealToolWritesAPicture`, gerçek `MacRunner`
üzerinden macOS'in `screencapture`'ını `-x -R0,0,8,8 -t png <dosya>` ile
başlatır: ekranın sol üst köşesindeki 8 × 8 noktalık bir kare, sessiz. Aracın
iyi bittiğini ve yazdığı dosyanın gerçek bir PNG olduğunu (boyutuna kadar)
denetler; resmin içine bakmaz (izin yoksa araç yalnızca masaüstü resmini
görür) ve sonra geçici klasörü siler. **Bu, Condu'nun kendi Ekran Kaydı
akışının sınanması değildir:** araç test koşucusundan başlatıldı ve izni
koşucunun kendisi taşıyordu.

### Gerçek ses düzeyi testi (Faz 4)

`CONDU_LIVE_AUDIO=1` ile koşan `theRealVolumeFollowsAndComesBack`, gerçek
`MacAudio` üzerinden bir ses tuşunun Condu aracılığıyla yapacağını yapar:

1. Kullanılan çıkışın düzeyini okur (çıkışın kendi düzeyi yoksa test durur).
2. Core Audio'ya bir dinleyici ekler.
3. Düzeyi ince adımla (1/64; düzey 0,9'un altındaysa yukarı, değilse aşağı)
   oynatır, 0,3 sn bekler ve Mac'in yeni düzeyi söylediğini denetler.
4. Düzeyi eski değerine geri koyar ve yerine döndüğünü denetler.

Sessiz durumuna ve kullanılan çıkışa dokunmaz; izin gerektirmez.

## 7. İzin gerektiren testler

Uygulamanın kullanabildiği izinler [SECURITY.md](../SECURITY.md#macos-permissions)
içindedir. Testler için kurallar:

- İzni test kendisi veremez ve vermeye çalışmaz.
- İzin gerektiren bir test, izin yoksa **"izin bekliyor"** diye raporlanır. Bu
  "geçti" değildir ve faz raporunda ayrı sayılır.

**Bugün bu sınıfta test yok,** ve bunun ne anlama geldiği açık yazılmalı:
izin isteyen yolların hiçbiri gerçek macOS'e karşı koşan bir testle
sınanmıyor. Hepsi betikli bağdaştırıcıyla sürülüyor; "izin yok" durumu da
betikle kuruluyor (`notAllowed`, `needsAccess`, `names = false`,
`isTrusted = false`, `refusesDark`). Böylece hem "izin varken" hem "izin
yokken" sekmenin ne yaptığı sınanıyor, ama gerçek bağdaştırıcının
(`MacMusic.ask`, `MacAppearance.setDark`, `MacKeys.start`, `MacNotices`'in
gerçek dosyası, `MacBluetooth`, `MacWifi.networks`) kendisi sınanmıyor.

Neden böyle bırakıldı:

- İzinleri yalnızca kullanıcı verebilir; Tam Disk Erişimi ve Erişilebilirlik
  için macOS soru bile sormaz.
- Bu yolların bir kısmı kullanıcının Mac'ini değiştirir (karanlık mod, Wi-Fi,
  bir aygıtın bağlantısı, bir uygulamayı sonlandırmak) ya da kullanıcının
  verisini okur (bildirimler, çalan parça, ağ adları); bölüm 6'daki kurallar
  bunu testlerde yasaklar.

Gerçeğine karşı denemenin yolu bölüm 10'daki elle denetim listesidir. İzin
verilmiş bir Mac'te koşacak "izin bekliyor" raporlu canlı testler yazılmadı;
yazılırsa `CONDU_LIVE_…` biçiminde, istenince koşan testler olarak eklenir.

## 8. Testlerin bulduğu hatalar

Faz 2 yazılırken testlerin yakaladığı ve düzeltilen hatalar; her biri için
test duruyor:

| Hata | Yakalayan test |
|---|---|
| Adında rakam olan SVG öznitelikleri (`x1`, `x2`) okunmuyordu; geçişler düz renk çıkıyordu | `SVGPictures.aPictureIsDrawnInItsColours` |
| İngilizce olmayan macOS'te uygulama yalnızca çevrilmiş adıyla bulunuyordu | `anAppIsFoundByItsNameInTheUsersLanguageAndByItsFile`, E2E `searchFindsAnAppOpensItAndRemembersIt` |
| "Şarkının adını kapalı adada göster" adayı genişletiyor, adı çizmiyordu (elle denerken bulundu) | `MusicTab.theClosedIslandShowsWhatPlays` |
| **Condu açıkken Erişilebilirlik izni kapatılınca Mac dondu**, yeniden başlatmak gerekti: tuş dinleyicisi izinden uzun yaşıyordu (elle denerken bulundu) | `TheKeysGate`, `SystemPopupsTests.withoutThePermissionNoKeyIsHeldAnyLonger`; gerçek dinleyici `TS-9` ile elle denendi |
| Yeni açılmış bir Mac'te saati geriye alan testler takılıyordu (Mac'in açık kaldığı süre sıfırın altına düşüyordu) | `TestClock.set` (`Now.ranBefore`) |
| Bluetooth izni sonradan yeniden verilince pop-up'lar bunu öğrenmiyordu | `SystemPopupsTests.aPermissionGivenAgainWhileMacOSHeldTheCallReachesThePopups` |
| Konum izni verilmişken Condu yeniden açılınca "izin yok" diyordu: her bakışta yeni bir `CLLocationManager` açılıyor, macOS yanıtlamadan okunuyordu (elle denerken bulundu) | yalnızca arayüzü: `ControlsTab`, `controls/wifi-names-unknown`; `MacWifi`'nin kendisi `HK-3` ile |
| "Disconnect"e basınca iş bitmeden "Working on it…" kalkıyordu (elle denerken bulundu) | `ControlsTab.bluetoothIsAskedOnlyOnceItsListWasOpenedAndDevicesConnectFromThere` |
| **Ada tam ekran uygulamalarda gizlenmiyordu**: menü çubuğunun penceresi tam ekranda da duruyor, testler ise tam ekranı yalnızca varsayıyordu (elle denerken bulundu) | `PresenceTests.anAppInFullScreenIsToldFromOneThatFillsTheDesktop` (bu Mac'te ölçülen pencerelerle) |
| Kapalı ada ekran görüntüsüne giriyordu: yalnızca açık ada kapatılıyor, testler de yalnızca buna bakıyordu (elle denerken bulundu) | `ToolsTab…theIslandIsOutOfThePictureAndComesBackHoweverItEnds`, `whileAPictureOfTheScreenIsTakenItStaysAwayAndAReminderWaits` |
| "Yours" hareketli bir duvar kağıdı yerine macOS'in varsayılanını koyuyordu: macOS hepsi için aynı dosyayı bildiriyor (elle denerken bulundu) | `aWallpaperThatMovesIsNotMistakenForThePictureMacOSNamesForIt`, `aScreenWithAnOrdinaryPictureGetsItBackThoughTheOtherHadOneThatMoves` |
| Bildirimler sekmesi, görünmez harflerle doldurulmuş e-posta önizlemeleri varken ağır çekimde açılıyordu (elle denerken bulundu) | `aRecordOfTheCentreIsReadWithItsTitleSubtitleAndBody` (hızı değil, doldurmanın ayıklandığını sınar) |
| **Günün duvar kağıdı masaüstüne gelmiyordu:** gece yarısı tam ekran bir video açıktı, macOS resmi onun geçici Space'ine koydu (elle denerken bulundu) | `WallpapersTab.thePictureOfTheDayWaitsWhileAnAppHasAScreenToItself`, E2E `aNewWallpaperEveryDayGoesUpWithTheIslandClosed` |
| ⌘C, ⌘V, ⌘X, ⌘A, ⌘Z ve emoji kısayolu hiçbir yazı alanında çalışmıyordu: uygulamanın menüsü yoktu, testler yazıyı alana doğrudan koyuyordu (elle denerken bulundu) | E2E `theShortcutsForTextWorkInTheIslandsFields` |
| Emoji seçmeye giderken ada kapanıyordu (elle denerken bulundu) | E2E `theIslandStaysOpenWhileAnEmojiIsPickedForAField` |
| **Arama tek sözcükle hiç dosya bulmuyordu**: Spotlight tek parçalı bir "ve" sorusunda istisna atıyor, gerçek soru hiçbir testte kurulmuyordu (kod denetiminde, gerçeğine sorunca bulundu) | `SearchTab.theQuestionToSpotlightIsOneItTakes` |
| Hemen biten bir programın son sözü ara sıra yitiyordu; iki test arada bir bu yüzden kalıyordu | `TheOnlyDoorForPrograms.whatAQuickProgramSaysLastIsNotLost` |
| Geçmiş kapalıyken Pano sekmesini açmak son kopyayı yine de alıyordu | `ClipboardTab.drawsOffEmptyAndFull`, E2E `clipboardHistoryCanBeSwitchedOffAndOn` |
| Pano sekmesinin çipleri uzun sözcüklü dillerde dar genişliğe sığmıyor, son ikisi hiç çizilmiyordu | `TabsInTurkish.everyBuiltTabFitsInTurkish` |

## 9. Testlerin gösteremediği

Gerçeğine karşı neyin denenip neyin denenmediği tek yerde, README'nin
[Status](../README.md#status) bölümündeki "Not proven yet" listesindedir. Burada
yalnızca testlerin kendi boşlukları durur:

- **macOS 11–15 ve başka Mac'ler.** Uyum dolaylı sağlanır: derleyici 11.0
  hedefiyle `#available` olmadan yeni API kullanımını reddeder,
  `check-compat.sh` ikilinin `minos` değerini ve bağlantılarını denetler,
  yerleşim sabit verilerle sınanır. Bu, uygulamanın orada doğru *davrandığını*
  göstermez.
- **Gerçek fare ve klavye.** Komutlar tıklamanın ve klavyenin geçtiği aynı koddan
  geçer, ama soket şunları gerçekten yapamaz: başka bir uygulamaya sürükleyip
  bırakmak (AppKit sürükleme oturumu), Finder'dan adaya dosya sürüklemek (`drop`
  komutu yolları doğrudan verir) ve genel kısayola basmak (test kopyası onu
  kaydetmez; `RegisterEventHotKey` hiçbir testte çalışmaz).
- **Gerçek dosya araması.** Soru kurulur ama `NSMetadataQuery` hiçbir testte
  başlatılmaz; bilerek, kullanıcının dosya adları okunmasın diye.
- Gerçek sürücü çıkarma ve gerçek ses çalma (sahte kaynak; ses yalnızca
  kaydedilir).
- Otomatik başlatma (`SMAppService`, eski sürümlerde LaunchAgent).
- macOS'in emoji penceresi: testte açıkmış gibi sayılır.
- macOS'in hiçbir izin sorusu testte çıkmaz; klasör izni soruları da.
- Şarkı sözleri derlenmiş uygulamada uçtan uca sürülmez (birim ve çizim
  düzeyinde sınanır).
- Gerçek Bildirim Merkezi veritabanı: test kendi kurduğu, eski sürümlerden
  bilinen düzendeki bir veritabanını okur.
- LibreOffice: yalnızca Condu'nun tarafı, onu oynayan bir taklitle (bağımsız
  değişkenler, kopya, ayar klasörü, süre sınırı, durdurma, çıkanı alma, teslim).
- Dönüştürücü yalnızca testlerin kendi yaptığı küçük dosyalarla sınanır.
- Yazma çiti testi henüz yok (Faz 6).

## 10. Elle denetim listeleri

Uygulayan kişi maddeyi burada işaretler ve sonucu, makine ve macOS sürümüyle
birlikte yazar; README'deki "Not proven yet" listesinden de düşer. İşaretsiz
madde yapılmamıştır. Maddenin numarası (`MZ-3`) kalıcıdır: silinen madde
numarasını başkasına bırakmaz, yeni madde sona eklenir.

### Genel: açılış, süreklilik, erişilebilirlik

- [x] `GN-1` Otomatik başlatma: Ayarlar'da açılınca Condu, Sistem Ayarları → Giriş
      Öğeleri'nde görünüyor; oturum kapatılıp açılınca başlıyor; kapatılınca
      listeden çıkıyor ve başlamıyor.
- [x] `GN-2` Arama'daki uygulama satırı: "Add" ile uygulamalar seçiliyor; satırda doğru
      simgeler, çalışanların altında nokta; tıklamak açıyor ve macOS "değiştirmesi
      engellendi" demiyor; "Edit" ile çıkarılan satırdan gidiyor.
- [x] `GN-3` Mac uyurken zamanı gelen hatırlatıcı uyanınca bir kez söyleniyor; uykuda
      süresi dolan sayaç uyanınca bitmiş görünüyor ve söylüyor. (20 Aralık 2026,
      macOS 26.3.1.)
- [ ] `GN-4` Uzun süre açık kalma: en az sekiz saat, arada ses aygıtı birkaç kez
      değişerek ve Mac bir kez uyuyarak. Ada takılmıyor; bellek ve işlemci
      baştakiyle aynı düzeyde (sayılar [footprint.md](footprint.md)'ye yazılır).
      (19 Aralık 2026: 9 saat 45 dakika açık kaldı, araya bir uyku girdi, bellek
      ve işlemci düşük; ses aygıtı değiştirilerek denenmedi.)
- [x] `GN-5` "Hareketi azalt", "Saydamlığı azalt" ve "Kontrastı artır" açıkken ada
      okunuyor ve bozulmuyor.
- [ ] `GN-6` VoiceOver açıkken sekmeler ve düğmeler okunuyor ve basılabiliyor.
      **Bugün geçmez:** ada erişilebilirlik bilgisi vermiyor; önce yazılmalı.
- [ ] `GN-7` İnternetten inmiş gibi açma (karantina işaretli `.zip` ve `.dmg`): macOS
      ne diyor, kullanıcı nasıl açıyor. Paketleme yazılınca (Faz 6).
- [ ] `GN-8` Yükseltme: önceki sürümün üzerine yenisi konunca notlar, görevler,
      hatırlatıcılar, pano, raf, ayarlar ve ekran süresi yerinde; takvimler
      "Unlock…" ile geliyor. İkinci sürüm çıkınca.
- [ ] `GN-9` Kaldırma: PRIVACY'deki adımlardan sonra Giriş Öğeleri'nde, Anahtar
      Zinciri'nde ve `~/Library` altında Condu'dan bir şey kalmıyor.
- [x] `GN-10` Ayarlar'daki izin satırları: izin kapatılıp açılınca satır birkaç saniye
      içinde kendiliğinden değişiyor; düğmeler doğru sayfayı açıyor; İzinler
      sayfası Sistem Ayarları'ndakiyle örtüşüyor. (20 Aralık 2026, macOS 26.3.1.)

### macOS 11–15 (sanal makine ya da eski Mac, Apple Silicon)

Her sürüm için (11, 12, 13, 14, 15):

- [ ] `OS-1` `Condu.app` açılıyor, çökmüyor; menü çubuğu simgesi görünüyor.
- [ ] `OS-2` Ada ekranın üst ortasında; üzerine gelince açılıyor, ayrılınca kapanıyor.
- [ ] `OS-3` 15 sekme simgesinin hepsi çiziliyor (SF Symbols yedekleri çalışıyor, boş
      kutu yok).
- [ ] `OS-4` 11 temanın hepsi okunur; bulanıklık görünüyor.
- [ ] `OS-5` Not yazılıyor, yeniden başlatmada duruyor.
- [ ] `OS-6` Hatırlatıcı zamanı gelince söyleniyor.
- [ ] `OS-7` AI sekmesindeki 14 logo çiziliyor (macOS 11–12'de sistemin SVG desteği
      yok; kendi okuyucumuz çalışmalı).
- [ ] `OS-8` Arama: uygulamalar, dosyalar ve Sistem Ayarları sayfaları bulunuyor; bir
      ayar sayfası doğru yeri açıyor (12 ve öncesinde eski adresler, 13 ve
      sonrasında yeniler).
- [ ] `OS-9` ⌥Space Arama'yı açıyor ve klavye alana geçiyor.
- [ ] `OS-10` Pano geçmişi kopyalananı alıyor; sayaç kapalı adada sürüyor ve bitince
      ses çalıyor.
- [ ] `OS-11` Bir takvim bağlantısı yapıştırılıyor, etkinlikleri kendi gününde
      görünüyor; hava durumu bir yer yazılınca geliyor; Duvar Kağıtları
      sekmesinde kartlar çiziliyor ve bir resim masaüstüne konuyor.
- [ ] `OS-12` `config.toml` düzenlenince değişiklik uygulanıyor.
- [ ] `OS-13` Ayarlar penceresi açılıyor, bir ayar değişince dosyaya yazılıyor.
- [ ] `OS-14` Tam ekran bir uygulamada ada gizleniyor.
- [ ] `OS-15` Otomatik başlatma açılıp oturum yeniden açılınca uygulama başlıyor;
      kapatılınca başlamıyor (11–12'de LaunchAgent dosyası, 13+'ta Giriş Öğeleri).
- [ ] `OS-16` Veri klasöründe yalnızca beklenen dosyalar var.

### Çentiksiz Mac

- [ ] `CZ-1` Ada menü çubuğunun hemen altında, ortada; menü çubuğu öğelerini örtmüyor.
- [ ] `CZ-2` İnce, boşta ve açık durumların geçişleri düzgün.

### Harici ekran

- [x] `HE-1` Yalnızca harici ekran bağlıyken ada o ekranda.
- [x] `HE-2` İki ekranla: `follow` kipinde ada imlecin olduğu ekrana geçiyor;
      `primary` kipinde ana ekranda kalıyor.
- [x] `HE-3` Ekran takılıp çıkarılınca ada kayboluyor ya da yanlış yerde kalmıyor.
- [x] `HE-4` Farklı ölçekli (Retina ve Retina olmayan) ekranlarda çizim net.

Dördü de 20 Aralık 2026: MacBook Air M2, macOS 26.3.1, HDMI ile 1920 × 1080
(ölçeksiz) bir ekran; `HE-1` kapak kapatılarak.

### Kod denetiminden sonra (20 Aralık 2026)

Düzeltmelerin testte gerçeğine karşı denenemeyen yanları:

- [ ] `KD-1` `follow` kipinde, Condu açıkken ikinci ekran takılınca ada imleci
      izliyor; iki ekran aynı boyuttaysa kapalı ada da geçiyor. (20 Aralık 2026:
      ilk yarısı geçti, ekran çıkarılıp yeniden takılarak da; aynı boyutta iki
      ekran yok, ikinci yarısı denenmedi.)
- [x] `KD-2` Tam ekran bir uygulamadayken zamanı gelen hatırlatıcı, tam ekrandan
      çıkınca görünüyor. Mac kilitliyken geleni, kilit açılınca (en geç bir
      dakika içinde) görünüyor.
- [x] `KD-3` Mac uyuyup uyanınca kapalı ada hemen doğru saati gösteriyor.
- [x] `KD-4` Menüden "Restart Condu", birkaç kez: her seferinde Condu geri geliyor,
      ⌥Space çalışıyor.
- [x] `KD-5` Karanlık mod kutucuğu, izin sıfırlandıktan sonra (`tccutil reset
      AppleEvents dev.condu.mac`, Music ve Spotify iznini de geri alır): macOS
      sorarken ada ve ses tuşları çalışmayı sürdürüyor; "evet" ve "hayır" ayrı
      ayrı.
- [x] `KD-6` Music ve Spotify ikisi de açık: biri çalıp duraklatılınca, öteki
      sürdürülünce kapalı adada ve sekmede doğru kapak.
- [x] `KD-7` Ayarlar, Araçlar: kısayol alanına yazıp Tab'a basmak ya da klasör
      alanına tıklamak; yazmaya orada devam edilebiliyor.
- [x] `KD-8` `config.toml` içinde bir tırnak silinip kaydediliyor: ayarlar olduğu
      gibi kalıyor, Ayarlar nedenini söylüyor, dosyaya dokunulmuyor;
      düzeltilince her şey sürüyor.
- [x] `KD-9` Büyük bir ekran görüntüsü kopyalanınca ada takılmıyor, resim listede
      sırasında duruyor.
- [x] `KD-10` Arama: "iş", "izin" ve tek sözcüklük bir dosya adı bulunuyor.

İşaretliler 20 Aralık 2026, MacBook Air M2, macOS 26.3.1. Aynı turda Ayarlar'da dil
değiştirilince sayfa adları ve başlık da hemen değişti. `KD-2`'nin tam ekran yarısı
ilk denemede geçmedi (ada tam ekranda gizlenmiyordu, bölüm 8), düzeltmeden sonra
geçti; kilit yarısı da aynı gün geçti.

Denetim, daha önce işaretlenmiş bazı maddelerin kodunu da değiştirdi. `MZ-3`–`MZ-7`
(`KD-6` ile), `HK-5` (`KD-5` ile), `HE-2` ve `HE-3` (`KD-1` ile) aynı gün yeni
derlemeyle yinelendi ve geçti. Harici ekranda tam ekran bir uygulama varken ada
yalnızca orada gizlendi.

### Menü çubuğuna yer açma (21 Aralık 2026)

- [x] `MC-1` Menüsü uzun bir uygulama öndeyken (Chrome, Xcode) saatli kapalı ada
      çentiğe iniyor, menülerin hepsi görünüyor ve tıklanıyor; kısa menülü bir
      uygulamaya geçince saat geri geliyor. Erişilebilirlik izniyle.
- [x] `MC-2` Erişilebilirlik izni yokken uzun menüler örtülüyor, ama menü çubuğu
      simgeleri sağ kulağa kadar uzanınca ada yine çentiğe iniyor.
- [x] `MC-3` Müzik çalarken (`music_title = true`) önce başlık gidiyor, kapak ve
      çubuklar kalıyor; yer yine yetmezse çentiğe iniyor.
- [ ] `MC-4` Çentiksiz ekranda hap ince çizgiye iniyor.

`MC-1` 21 Aralık 2026, MacBook Air M2, macOS 26.3.1, Chrome ve VS Code ile geçti.
İlk denemede VS Code'da yer varken de iniyordu: son menünün çerçevesi adının
çevresindeki payla adanın omzuna değiyordu; artık yalnızca gövde sayılıyor.
`MC-3` 22 Aralık 2026, aynı Mac'te, Spotify çalarken geçti. `MC-2` aynı gün geçti;
izin Condu kapalıyken geri alındı, simgeler sağ kulağa geçici, geniş bir deneme
simgesiyle uzatıldı.

### Faz sonu gerçek girdi turu

- [x] `GG-1` Gerçek fareyle açma, sekme değiştirme (tıklama ve kaydırma), kapatma.
- [x] `GG-2` Gerçek klavyeyle yazma; Türkçe karakterler ve emoji klavyesi.
- [ ] `GG-3` O fazda gelen her özelliğin bir kez gerçek kullanımı ve ekran görüntüsü.

Faz 2 kapısında bu tur denendi ama yapılamadı: ekranı süren araç, Dock'ta
görünmeyen ve Applications klasöründe olmayan Condu'yu hedef alamadı (uygulama
listesinde çıkmadı). Yapılabilen tek şey uygulamayı test kanalı olmadan,
gerçek kipte başlatıp çökmeden çalıştığını görmekti. Aşağıdakiler bekliyor:

Faz 2 için bekleyenler:

- [x] `YS-1` Başka bir uygulamadayken ⌥Space: Arama açılıyor, yazılan alana gidiyor,
      aynı tuş kapatıyor. Başka bir uygulama bu bileşimi tutuyorsa ne oluyor.
- [x] `YS-2` Finder'dan adaya dosya sürükleme: ada Raf'ta açılıyor, dosya rafa
      giriyor.
- [x] `YS-3` Raftan Finder'a sürükleme, "Copy" kipinde (dosya kopyalanıyor, rafta
      kalıyor) ve "Move" kipinde (dosya taşınıyor, raftan düşüyor).
- [x] `YS-4` Pano listesinden bir metni, bir bağlantıyı, bir resmi ve bir dosyayı
      başka bir uygulamaya sürükleme.
- [x] `YS-5` Gerçek dosya araması: ev klasöründeki bir dosya adıyla bulunuyor,
      `~/Library` altındakiler çıkmıyor; ⌘Return Finder'da gösteriyor.
- [x] `YS-6` Bir parola yöneticisinden kopyalama: varsayılan ayarda listeye girmiyor;
      `keep_private` açıkken noktalarla giriyor, Anahtar Zinciri'nde "Condu
      key for calendar links and private copies" oluşuyor, geri
      kopyalanabiliyor; uygulama yeniden derlendikten sonra tıklayınca macOS
      soruyor ve izin verilince okunuyor.
- [ ] `YS-7` Çıkarılabilir bir sürücüyü çıkarma; kullanımdayken reddedilince adanın
      söylemesi.
- [x] `YS-8` Sayaç bitince "Glass" sesinin çalması. (20 Aralık 2026.)

`YS-1`–`YS-5`, `GN-1`, `GN-2`, `GN-5`, `GG-1` ve `GG-2` 20 Aralık 2026, MacBook
Air M2, macOS 26.3.1. `YS-6`'nın ilk yarısı da (parola yöneticisinden kopyalanan
listeye girmiyor) görüldü; kalanı 22 Aralık 2026'da Parolalar uygulamasındaki
uydurma bir kayıtla geçti, parola Condu'nun dosyalarında düz metin olarak yok.
Anahtar bu Mac'te 17 Aralık'tan beri eski adıyla ("Condu clipboard key") durduğu
için yeni adla oluştuğu görülmedi. `YS-7` için USB bellek yoktu.
Denenmeyenler: ⌥Space'i başka bir uygulamanın tutması (`YS-1`) ve `~/Library`
altındaki bir adı aramak (`YS-5`).

Faz 3 için bekleyenler:

- [x] `AG-1` Takvim: sekmedeki düğmeyle "Your calendars" açılıyor; "Open Google"
      tarayıcıda doğru sayfayı açıyor; ada kapanıp açılınca liste yerinde
      duruyor; kopyalanan gizli bağlantı "Paste link" ile alınıyor ve kaç
      etkinlik bulunduğu söyleniyor. Aynısı gerçek bir Outlook ve gerçek bir
      Todoist bağlantısıyla.
- [x] `AG-2` Takvimin herkese açık sayfasının adresi yapıştırılınca "web sayfası"
      deniyor; aynı bağlantı ikinci kez yapıştırılınca "zaten takip ediliyor".
- [x] `AG-3` Etkinlikler kendi gününde, takvimin renginde; tekrar eden bir etkinlik
      doğru günlerde; başka saat dilimindeki bir etkinlik doğru saatte.
- [x] `AG-4` Bir etkinlikten on ve (açıksa) beş dakika önce ve başlarken ada sesle
      söylüyor, sonuncusunda "Started: …" diye; hatırlatıcı da sesli; ayarları
      kapalıyken söylemiyor ya da sessiz söylüyor.
- [x] `AG-5` Olağan veri klasöründe ilk takvimden sonra Anahtar Zinciri'nde "Condu
      key for calendar links and private copies" oluşuyor; `calendars.json`
      içinde bağlantı düz metin değil; uygulama yeniden başlatılınca takvimler
      geri geliyor. Yeniden derlenince açılışta hiçbir pencere çıkmıyor;
      Takvim'de "Unlock…" ile macOS soruyor, "Always Allow" sonrasında
      takvimler geliyor, "Deny" sonrasında kilitli kalıyor.
- [x] `AG-6` Hava durumu: "Town or city" alanına yazıp Return; Esc alanı bırakıyor;
      sıcaklığa tıklamak °C/°F değiştiriyor; olmayan bir yer adı ve ağ
      kapalıyken ayrı ayrı söyleniyor.
- [x] `AG-7` Duvar Kağıtları: dokuz bölümün her birinde kartlar geliyor ve
      kaydırılıyor; bir karta tıklayınca resim **gerçek masaüstüne** konuyor,
      kartta halka ve onay işareti çıkıyor; birkaç ekran varsa hepsinde.
- [x] `AG-8` "Yours" kullanıcının kendi duvar kağıdını geri koyuyor: düz bir resim
      dosyasıyla; dinamik bir sistem duvar kağıdıyla (tam eski haline dönüyor
      mu?); hareketli bir duvar kağıdıyla. Kullanıcının dosyası yerinde ve
      değişmemiş.
- [x] `AG-9` Başka bir Space'te duvar kağıdı değiştirildiğinde ne oluyor; Condu'nun
      koyduğu 12'den eski bir resmi hâlâ gösteren bir Space resmini yitiriyor
      mu.
- [x] `AG-10` Kullanıcının duvar kağıdı Masaüstü, Belgeler ya da İndirilenler
      klasöründeyken sekme izin sorusu çıkarmıyor (kart çizilmiyor).
- [x] `AG-11` "Her gün yeni duvar kağıdı" açıkken ertesi gün ada kapalıyken yeni resim
      geliyor; kullanıcı kendi resmini geri koyduysa o gün yeniden konmuyor.
      (21 Aralık 2026'da geçmedi: 00:00'da tam ekran bir video vardı, resim onun
      Space'ine gitti. Düzeltildi, bölüm 8. 22 Aralık 2026'da geçti: Mac uyandıktan
      sonra günün resmi kendiliğinden geldi; kendi resmi geri konup Condu yeniden
      başlatılınca, ki açılışta günün resmine hemen bakar, o resim yerinde kaldı.)
- [x] `AG-12` `theme = "wallpaper"`: ada rengini masaüstünün resminden alıyor; resim
      korunan bir klasördeyken macOS'in sorusu çıkıyor, "hayır" denince başka
      hiçbir şey bozulmuyor; resim Sistem Ayarları'ndan değiştirilince renk bir
      sonraki Space değişiminde ya da uyanışta güncelleniyor.
- [x] `AG-13` Ağ kapalıyken üç özelliğin her biri ne olduğunu söylüyor, ada takılmıyor.

`AG-7`–`AG-10` ve `AG-12` 20 Aralık 2026, MacBook Air M2, macOS 26.3.1, iki
ekranla. `AG-8`: düz bir resim tek tıklamayla geri geliyor; hareketli duvar
kağıtları geri konamıyor (Sonoma Ufuk yerine Tahoe geldi, düzeltildi: bölüm 8).
`AG-9`: öteki Space değişmiyor; 12'den eski bir resmin durumu denenmedi.

`AG-1`–`AG-4`, `AG-6` ve `AG-13` 20 Aralık 2026, MacBook Air M2, macOS 26.3.1;
Google ve Outlook ile. Todoist denenmedi.
`AG-5`'in bağlantı şifreli, açılışta pencere yok ve takvimler geri geliyor yanları
görüldü. Kalanı 22 Aralık 2026'da, aynı sertifikayla ama başka bir parmak iziyle
(`CDHash`) imzalanmış bir derlemeyle geçti: "Deny" sonrasında takvimler kilitli
kaldı, gizli bir kopyaya tıklayıp "Always Allow" deyince onlar da sorusuz geldi.
macOS'e soruyu sorduran sertifika değil, bu parmak izidir.

Faz 4 için bekleyenler. Her izin için iki durum
denenmeli: izin **verilmeden** (özellik ne diyor, nasıl izin verileceğini
söylüyor mu, başka hiçbir şey bozuluyor mu) ve izin **verildikten** sonra.

Müzik (Otomasyon: Music, Spotify):

- [x] `MZ-1` Sekme hiç açılmamışken Music'te bir parça başlatılıyor: kapalı ada
      kapağın yerinde nota ve üç çubuk gösteriyor; çubuklar parça
      çaldığı sürece hareket ediyor, duraklatınca gidiyor; **macOS hiçbir soru
      sormuyor**.
- [x] `MZ-2` Sekmeyi açmak soru çıkarmıyor; "Allow…"a basınca macOS Otomasyon
      sorusunu soruyor (yalnızca o çalar için). "Hayır": sekme başlığı ve sanatçıyı gösteriyor,
      nasıl izin verileceğini söylüyor, "Open System Settings…" doğru sayfayı
      açıyor; düğmeler ekranda hiçbir şeyi değiştirmiyor.
- [x] `MZ-3` "Evet"ten sonra: kapak, parçadaki yer ve ses geliyor; çal/duraklat,
      önceki, sonraki, ilerleme çizgisini sürükleme ve çaların sesi çalışıyor;
      süre geri geri gitmiyor. (20 Aralık 2026, Apple Music üyeliği
      olmadan, kapağı olan indirilmiş parçalardan bir listeyle. Tek parçalık
      listede sıradaki ve önceki bir şey yapmaz.)
- [x] `MZ-4` Aynısı Spotify ile; kapak Spotify'ın sunucusundan geliyor. (17 ve
      20 Aralık 2026.)
- [x] `MZ-5` İkisi birden çalarken `[music] player` ayarı hangisinin gösterildiğini
      belirliyor.
- [x] `MZ-6` Çalar kapalıyken sekme onu **başlatmıyor**; çalar kapatılınca kapalı ada
      saate dönüyor.
- [x] `MZ-7` `[music] lyrics = true`: söylenen satır ve altındaki görünüyor; sözü
      olmayan parçada "No lyrics for this track"; ayar kapalıyken LRCLIB'e
      istek çıkmıyor.
- [x] `MZ-8` `[island] music_title` ve `music_line` kapalı adanın boyutunu
      değiştiriyor; `music_title` ile çentikte solda şarkının, sağda sanatçının
      adı, çentiksiz ekranda ikisi hapın içinde yan yana.
- [x] `MZ-9` Tarayıcıda çalan bir şey sekmede görünmüyor (beklenen).

İşaretli olanlar 20 Aralık 2026: MacBook Air M2, macOS 26.3.1. `MZ-7`'nin
"istek çıkmıyor" kısmı yalnızca testlerde denendi.

Hızlı Kontroller:

- [x] `HK-1` Ses çizgisi, sessiz düğmesi ve yüzde gerçek sesi izliyor; çıkış
      listesinden bir çıkışa tıklamak kullanılan çıkışı değiştiriyor; kendi
      düzeyi olmayan bir çıkışta "Not adjustable on this output". (20 Aralık
      2026, MacBook Air M2, macOS 26.3.1, HDMI ekran. Çıkış değişti, ama
      ekrandan ses gelmedi: macOS'in ses hizmeti HDMI aygıtını başlatamadı
      (`coreaudiod`: "failed to start"), Condu'yla ilgisi görünmüyor.)
- [x] `HK-2` Mikrofon kutucuğu mikrofonu sessize alıyor ve geri açıyor. (20 Aralık
      2026, MacBook Air M2, macOS 26.3.1.)
- [x] `HK-3` Wi-Fi (Konum): izin yokken liste "macOS adları söylemiyor" diyor,
      "Allow…" macOS'in Konum sorusunu çıkarıyor; izinden sonra menzildeki
      ağlar geliyor, bağlı olan başta; 8 saniyede bir yenileniyor; üstteki
      anahtar Wi-Fi'yi gerçekten kapatıp açıyor; "More Wi-Fi settings" doğru
      sayfayı açıyor. Soruya "hayır" denmişse düğme Sistem Ayarları'nın Konum
      sayfasını açıyor. (20 Aralık 2026, macOS 26.3.1; "hayır"
      yalnızca testlerde denendi.)
- [x] `HK-4` Bluetooth: kutucuğa basana kadar (yeniden derlemeden sonraki ilk açılışta
      da) macOS Bluetooth sorusu çıkmıyor;
      basınca (soruyorsa) soruyor; eşleşmiş aygıtlar listeleniyor; "Connect"
      ve "Disconnect" çalışıyor, kapalı ya da uzaktaki aygıtta sekme söylüyor;
      Bluetooth kapalıyken liste bunu söylüyor. (20 Aralık 2026, macOS 26.3.1.)
- [x] `HK-5` Karanlık mod (Otomasyon: System Events): ilk basışta macOS soruyor;
      "hayır"da sekme söylüyor ve kutucuk değişmiyor; "evet"te Mac gerçekten
      koyu/açık oluyor ve kutucuk izliyor. (20 Aralık 2026, macOS 26.3.1.)
- [x] `HK-6` Night Shift, Focus, Display ve Battery kutucukları doğru Sistem Ayarları
      sayfasını açıyor. (20 Aralık 2026, macOS 26.3.1. macOS 12 ve öncesi
      `OS-8` ile birlikte denenecek.)
- [ ] `HK-7` Pilsiz bir Mac'te pil kutucuğu "Power / No battery" diyor.

Mac'ten gelen pop-up'lar ve ses tuşları (Erişilebilirlik):

- [x] `TS-1` İzin **yokken** ses tuşuna basınca macOS'in kendi göstergesi çıkıyor ve
      ada da düzeyi gösteriyor; Condu hiçbir soru çıkarmıyor. (19 Aralık 2026)
- [x] `TS-2` Condu, Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik'e
      eklendikten sonra (sayfa Ayarlar'daki düğmeyle açıldıysa birkaç saniye içinde, değilse yeniden başlatınca): ses tuşlarına Condu yanıt veriyor,
      macOS'in göstergesi **çıkmıyor**; bir basış 1/16, ⇧⌥ ile 1/64; sessizken
      "yukarı" sesi açıyor; sessiz tuşu çalışıyor. (19 Aralık 2026; sayfa
      düğmeyle açıldı, yeniden başlatılmadı.)
- [x] `TS-3` Parlaklık, klavye ışığı ve çal/duraklat tuşları eskisi gibi çalışıyor
      (Condu onları almıyor). (19 Aralık 2026: parlaklık ve çal/duraklat.)
- [x] `TS-4` Caps Lock açılıp kapanınca tek sözcüklük pop-up; yazı yazarken hiçbir
      gecikme ya da kayıp tuş yok. (19 Aralık 2026)
- [x] `TS-5` `[popups] take_volume_keys = false`: tuşlar yine macOS'in; `volume =
      false` ve `caps_lock = false`: Condu hiçbir tuşu dinlemiyor.
      (20 Aralık 2026, MacBook Air M2, macOS 26.3.1.)
- [x] `TS-6` Kendi düzeyi olmayan bir çıkışta (bazı ekran hoparlörleri) tuşlar
      macOS'e bırakılıyor. (20 Aralık 2026, HDMI ekran, macOS 26.3.1.)
- [x] `TS-7` Şarj aleti takılıp çıkarılınca, mikrofon sessize alınınca pop-up;
      `[popups] wifi = true` iken ağa katılınca ve ayrılınca; bir Bluetooth
      aygıtı bağlanınca ve (`bluetooth_gone = true` iken) ayrılınca. Son ikisi
      izin yokken "Wi-Fi" ve "Bluetooth" diye, izin varken adıyla. (20 Aralık
      2026, MacBook Air M2, macOS 26.3.1.)
- [x] `TS-8` Uygulama yeniden derlendikten sonra Erişilebilirlik izni duruyor mu.
      (20 Aralık 2026, aynı sertifikayla imzalı derleme: duruyor.)
- [x] `TS-9` Condu açıkken Erişilebilirlik kapatılınca fare ve klavye çalışmayı
      sürdürüyor, en geç iki saniyede; ses tuşları macOS'e dönüyor; izin geri
      verilince yine adada. **Önce Terminal'de `(sleep 60; killall Condu) &`**:
      giriş kilitlenirse bir dakikada kendiliğinden açılır. (20 Aralık 2026,
      macOS 26.3.1: düzeltmeden önce Mac dondu, sonra sorun çıkmadı.)
- [x] `TS-10` Tam ekran bir videoda ses tuşları adada düzeyi gösteriyor, ada sonra
      kayboluyor ve imleçle açılmıyor; Caps Lock ve bildirim orada görünmüyor.
      (20 Aralık 2026, macOS 26.3.1.)
- [x] `TS-11` Ada duraklatılmışken ses tuşları macOS'in göstergesini çıkarıyor;
      yeniden gösterilince düzey yine adada. (20 Aralık 2026, macOS 26.3.1.)

Görev Yöneticisi:

- [x] `GY-1` Dört grafik ve liste Etkinlik İzleyici ile aşağı yukarı örtüşüyor; bir
      tarayıcı ve yardımcıları tek satır.
- [x] `GY-2` Sekme kapalıyken ölçüm yok (Etkinlik İzleyici'de Condu'nun işlemci payı
      düşüyor).
- [x] `GY-3` Kaydedilmemiş belgesi olan bir uygulamada × → "End": uygulama kaydetmeyi
      soruyor, zorlanmıyor; 3 saniye sonra "Force end" çıkıyor ve ancak
      basılınca zorluyor; "Cancel" her adımda vazgeçiyor.
- [x] `GY-4` Finder, Dock, Condu ve çıplak programlarda × yok.

Dördü de 20 Aralık 2026, MacBook Air M2, macOS 26.3.1. `GY-1`'de sayılar bire bir
aynı değildir ve bu hata değildir: ikisi farklı sayar
([TEKNIK-TASARIM.md](TEKNIK-TASARIM.md#görev-yöneticisi)).

Ekran süresi:

- [x] `ES-1` Uygulamalar arasında geçince süreler doğru uygulamaya yazılıyor; ekran
      kapanınca, Mac uyuyunca ve 2 dakika dokunulmayınca sayım duruyor; video
      oynarken sürüyor.
- [x] `ES-2` `screentime.json` içinde yalnızca uygulama adları, uygulama yolları ve
      milisaniyeler var; pencere başlığı yok. (19 Aralık 2026: üç günlük gerçek
      dosyanın yapısına bakıldı.)
- [x] `ES-3` 7 günlük çubuklar ve bir güne tıklama; çöp kutusu ikinci tıklamada her
      şeyi unutuyor; sekme Ayarlar'da kapatılınca sayım duruyor. (20 Aralık 2026,
      `ES-1` ile birlikte, macOS 26.3.1; silme ayrı bir veri klasöründe.)

Bildirimler (Tam Disk Erişimi):

- [x] `BL-1` Yeni kurulumda sekme "Show your Mac's notifications here?" diyor ve
      **hiçbir şey okunmuyor**, macOS hiçbir şey sormuyor.
- [x] `BL-2` "Switch on"dan sonra, izin yokken: sekme Tam Disk Erişimi gerektiğini
      söylüyor, düğme doğru sayfayı açıyor; Condu'nun kendi hatırlatıcıları
      yine listeleniyor.
- [x] `BL-3` İzin verildikten sonra **bu macOS'te** (26) liste geliyor mu, yoksa
      "This macOS keeps its notifications in a way Condu can't read" mı
      diyor. Sonuç, macOS sürümüyle birlikte buraya yazılmalı.
- [x] `BL-4` Geliyorsa: uygulamaya göre gruplu, en yeni önce, doğru simgelerle; yeni
      bir bildirim ada kapalıyken bir kez pop-up oluyor ve sayaç artıyor;
      sessize alınan uygulamanınki olmuyor.
- [x] `BL-5` × ve "Clear all" yalnızca Condu'nun listesini kısaltıyor; macOS'in
      Bildirim Merkezi **değişmiyor**.
- [x] `BL-6` Veri klasöründe bildirimlere dair hiçbir dosya yok; `CONDU_LOG=1`
      çıktısında bildirim metni yok.
- [ ] `BL-7` Okuma sırasında merkezin klasöründe (`db`, `db-wal`, `db-shm`) Condu
      kaynaklı bir değişiklik oluyor mu (salt-okunur açılış yine de `-shm`
      dosyasını kullanabilir; gözlenmedi).

İşaretliler 20 Aralık 2026, MacBook Air M2, macOS 26.3.1: liste geliyor, izin
verilince eski bildirimler adada belirmiyor. `BL-6`'da klasöre bakıldı;
`CONDU_LOG` çıktısı izlenmedi, bildirim kodunda loglama satırı olmadığı görüldü.

21 Aralık 2026'da elle bulunan iki hata düzeltildi ve aynı gün elle denendi
(MacBook Air M2, macOS 26.3.1):

- [x] `BL-8` Condu'da × ile kapatılan (merkezde duran) bir bildirim, Condu'dan
      çıkıp yeniden açınca geri gelmiyor. Veri klasöründe yalnızca
      `notices-closed.json` var, içinde yalnızca sayılar.
- [x] `BL-9` Ada kapalıyken gelen bir bildirim uygulamasında okununca kapalı
      adadaki sayı düşüyor (Condu açılmadan).

`BL-6` karar günündeki durumu anlatır; o gün veri klasöründe bildirimlere dair
dosya yoktu.

Faz 5 için bekleyenler (işaretliler 19 Aralık 2026'da yapıldı). Ekran Kaydı için üç durum denenmeli:
izin **hiç sorulmamışken**, **reddedilmişken** ve **verilmişken**. Her birinde
sekme ne diyor ve başka bir şey bozuluyor mu? Geçici imzalı derlemelerde izin
her derlemede yeniden verilir; `make signing` sertifikasıyla kalır (elle
görüldü).

Ekran görüntüsü (Ekran Kaydı):

- [x] `EG-1` İzin **hiç sorulmamışken** Araçlar sekmesini açmak macOS'in hiçbir
      sorusunu çıkarmıyor (ada son kullanılan sekmede açılır; sekme Araçlar
      olsa bile).
- [x] `EG-2` **Area** ya da **Screen**'e basınca macOS'in Ekran Kaydı sorusu çıkıyor;
      "Hayır"da sekme nasıl izin verileceğini söylüyor, "Open System Settings…" Gizlilik ve Güvenlik →
      Ekran Kaydı sayfasını açıyor, hiçbir resim alınmıyor.
- [x] `EG-3` Ekran görüntüsü tuşuna (⌃⇧4) basılınca aynı soru; ada kapalıyken de
      adanın Araçlar sekmesinde açılıp notu göstermesi.
- [x] `EG-4` İzin verilip Condu yeniden başlatıldıktan sonra: **Area** macOS'in kendi
      seçicisini açıyor, sürükleyerek alan seçiliyor, dosya klasöre düşüyor;
      **başka uygulamaların pencereleri resimde görünüyor** (yalnızca masaüstü
      resmi ve Condu değil).
- [x] `EG-5` Seçicide Boşluk ile pencere; Esc ile vazgeçince hiçbir şey söylenmiyor ve
      hiçbir dosya yok; ada resme girmeden kapanıyor (0,4 saniye).
- [x] `EG-6` **Screen** adanın bulunduğu ekranı alıyor; birden çok ekranla doğru
      ekran, ve imleci izleyen ayarla ada başka ekrana geçince o ekran. (20 Aralık
      2026, macOS 26.3.1: ilk denemede kapalı ada resme girdi, düzeltmeden sonra
      girmedi; **Area** ile de.)
- [x] `EG-7` Resim `~/Pictures/Screenshots` içine "Screenshot 2026-… at …png" adıyla
      giriyor; aynı saniyede ikinci resim " 2" alıyor; panoya da kopyalanıyor
      (`copy = true`) ve Pano sekmesinde görünüyor; `copy = false` ve `sound =
      false` ile ikisi de olmuyor; `folder` ayarı başka bir klasörü
      kullanıyor.
- [x] `EG-8` Sekmedeki son iki küçük resim doğru; tıklamak Önizleme'de açıyor;
      sürüklemek başka bir uygulamaya bırakıyor.
- [x] `EG-9` Başka bir uygulamadayken ⌃⇧4: seçici açılıyor; başka bir uygulama bu
      bileşimi tutuyorsa ada bunu bir kez söylüyor. Araçlar sekmesi Ayarlar'da
      kapatılınca tuş kayıtlı değil.
- [x] `EG-10` Ekran Kaydı izni sonradan geri alınınca bir sonraki basışta sekme yine
      izni söylüyor; Condu hiçbir şey hatırlamadan yeniden bakıyor.

`EG-4` dışındakiler 20 Aralık 2026, MacBook Air M2, macOS 26.3.1; izin `tccutil
reset ScreenCapture dev.condu.mac` ile sıfırlanarak. Klasör, Ayarlar'daki menüden
macOS'in penceresiyle seçildi; sistem klasörü alınmadı. Denenmeyenler: aynı
saniyede ikinci resim (`EG-7`) ve bileşimi başka bir uygulamanın tutması (`EG-9`).

Dönüştürücü:

- [x] `DN-1` Finder'dan Araçlar sekmesi önde iken adaya bir resim bırakmak "Make
      it…" biçimlerini gösteriyor; başka bir sekme önde iken aynı bırakma Dosya
      rafına gidiyor.
- [x] `DN-2` **Choose files** macOS'in dosya penceresini açıyor; seçilenler
      alınıyor.
- [x] `DN-3` Her tür için bir gerçek dosya: bir kameranın HEIC'i (PNG, JPG, PDF,
      TIFF, BMP); birkaç JPG tek PDF; uzun bir film (MP4, MP4 720p, M4A; iptal
      edilebilir ve iptalde yarım dosya kalmıyor); bir MP3 ve bir FLAC (M4A, WAV;
      FLAC'ta **MP3 soluk ve basılamıyor**, MP3'te MP3 çipi hiç yok); Word'den gelen bir `.docx` ve bir eski `.doc`
      (PDF, Metin, RTF); çok sayfalı büyük bir PDF (Metin, JPG sayfaları
      klasörü, parolalı bir PDF'te söylenen neden).
- [x] `DN-4` Sonuç asıl dosyanın yanında, adı boş: ikinci dönüştürmede "… 2";
      asıl dosya bayt bayt aynı; **Show it** Finder'da seçili gösteriyor.
- [ ] `DN-5` Masaüstü, Belgeler ya da İndirilenler'deki bir dosyanın yanına sonuç
      konurken macOS bir klasör sorusu sorarsa ne diyor; "Hayır"da sekme
      "Choose a folder…" sunuyor ve seçilen klasör çalışıyor. Salt-okunur bir
      klasör ve çıkarılabilir bir sürücü için de.
- [x] `DN-6` Sistem klasörleri ve Kitaplık seçilince reddediliyor.
- [ ] `DN-7` HEIC yazamayan bir Mac'te HEIC çipi basılınca sekme bir neden söylüyor
      ("This file can't be made into that format") ve hiçbir şey bırakmıyor.
- [x] `DN-8` LibreOffice **kurulu değilken** bir `.xlsx` ya da `.pptx`: kutucuk "Needs
      LibreOffice (free)" diyor ve çip libreoffice.org'un indirme sayfasını
      **tarayıcıda** açıyor; Condu internete kendisi bir şey sormuyor.
- [x] `DN-9` LibreOffice `/Applications` içinde **kuruluyken** (sekme açılırken ya da
      dosya gelirken bakılır; kurulumdan sonra yeniden başlatma gerekmez): bir
      `.xlsx` PDF ve CSV (her sayfa için bir dosya, bir klasörde), bir `.pptx`
      PDF ve JPG sayfaları, bir PDF Word; iş sırasında kullanıcının açık
      LibreOffice'i etkilenmiyor ve kendi ayarlarına dokunulmuyor; 120 saniyeyi
      aşan iş "LibreOffice took too long" diyor; iptal LibreOffice'i bitiriyor.
- [x] `DN-10` Çalışan bir iş sırasında ada kapatılıp açılıyor: iş sürüyor, bitince
      pop-up söylüyor; uygulama kapatılırken iş duruyor ve kullanıcının
      klasöründe yarım dosya kalmıyor. Geçici iş klasörü macOS'in geçici
      klasöründe kalıyor; `DN-11` onu bir gün sonra siliyor.
- [x] `DN-11` Çıkış bir işi ortada bıraktıktan sonraki ilk Araçlar sekmesi açılışında
      bir günden eski iş klasörü siliniyor (daha yenisi silinmiyor).
- [x] `DN-12` Araçlar sekmesi kapalıyken Etkinlik İzleyici'de Condu'nun çocuk süreci
      yok; açıkken de bir şey çalıştırmadıkça yok.

Hepsi 21 Aralık 2026, MacBook Air M2, macOS 26.3.1; dosyalar İndirilenler'deki
bir klasördeydi ve 13 asıl dosya bayt bayt aynı kaldı. İlk denemede `DN-1`
geçmedi: ada imleç Finder'a gidince kapanıyordu ve Araçlar dosyayı yalnızca
açıkken alıyordu; düzeltmeden sonra geçti. Rapor PDF'inin metninde "i" yerine
"#" çıktı; PDFKit'in kendisi de öyle okuyor, test için yapılan dosyada o harfin
karşılığı yazılı değil (Condu'nun yaptığı bir PDF'in metni doğru). `DN-11`:
kapatılan işin klasörünün tarihi iki gün geriye alındı, yanına boş ve yeni bir
klasör kondu; açılışta yalnızca eskisi gitti. `DN-12`: Condu'nun çocuk süreçleri
iki dakika boyunca her saniye `pgrep -P` ile sayıldı. Açık kalanlar: `DN-5`
(çıkarılabilir sürücü denenmedi; salt-okunur klasör geçti), `DN-7` (bu Mac HEIC
yazabiliyor).

`DN-9` 22 Aralık 2026, LibreOffice 26.8.4 (arm64) ile, internetten indirilip
hiç açılmadan: ilk çalıştıran Condu oldu. Üç asıl dosya bayt bayt aynı kaldı.
Hesabı ağır bir tabloda iptal iki saniye içinde, süre sınırı 120. saniyede
LibreOffice'i bitirdi, iş klasörü ikisinde de silindi ve kullanıcının açık
LibreOffice'i çalışmayı sürdürdü. Dar bir sütundaki uzun yazıyı LibreOffice PDF'te
kırpıyor; CSV'de yazı tam. Bir dosyanın internetten resim istemesi denenmedi.

`DN-5`'in klasör sorusu macOS 26.3.1'de çıkmıyor. Önce Condu'nun Tam Disk
Erişimi'nin onu örttüğü sanıldı; 22 Aralık 2026'da o izin kapatılıp İndirilenler
yanıtı `tccutil reset SystemPolicyDownloadsFolder dev.condu.mac` ile
sıfırlandıktan sonra, İndirilenler'de yeni açılmış bir klasörde de soru gelmedi
ve macOS'in günlüğünde Condu için bir klasör denetimi yoktu. Bu yüzden "Hayır"
yolu burada denenemez; yazılamayan klasörde ne olduğu salt-okunur klasörle görüldü.
