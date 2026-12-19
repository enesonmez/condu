# Test planı

Bu belge Condu'nun nasıl sınandığını, bugün hangi testlerin olduğunu, hangilerinin
planlandığını ve neyin **sınanamadığını** anlatır. Sayılar Faz 5'i kapatan
commit itibarıyladır.

Faz 5 kapısındaki son koşu (18 Aralık 2026, MacBook Air M2 (Mac14,2),
macOS 26.3.1):

| Komut | Sonuç |
|---|---|
| `make test` | 89 takımda 577 test geçti (birim + çizim); 7'si istenmedikçe atlanır |
| `make shots` | 43 takımda 213 test (çizim testleri, görseller yazılarak); aynı 7'si atlanır. Araçlar sekmesinin görsellerine bakıldı: olağan ve en dar genişlik, İngilizce ve Türkçe |
| `make e2e` | 7 takımda 54 test geçti (Faz 4 kapısındaki 46, ondan sonraki düzeltmelerin 3'ü ve Faz 5'in 5 yenisi); 1'i istenmedikçe atlanır |
| `make gates` | boyut 3243 KB dosyalarda, 3320 KB diskte (sınır 10 240); yalnızca arm64, macOS 11.0 ve sonrası, 50 public kitaplık; yasaklı API taraması: bir şey bulunmadı (iki yeni kuralla: `FileGate.swift` dışında alt düzey dosya çağrıları; dönüştürücü dışında çerçeveye yazma yeri vermek) |
| `make pictures` | `docs/pictures/` içinde 24 dosya (yeni: `tools.png`) |

"İzin bekliyor" durumunda test yok. Bunun nedeni izinlerin verilmiş olması
değil: izin isteyen her yol betikli (sahte) bağdaştırıcıyla sürülür, gerçek
macOS'e hiç gidilmez. Dolayısıyla o yollar **gerçeğine karşı kanıtlanmış
değildir**; hangileri olduğu bölüm 9'da tek tek yazılıdır.

İstenmedikçe atlanan sekiz test şunlardır (ayrıntısı bölüm 6'da):

| Test | Nerede | Nasıl açılır | Faz 5 kapısında |
|---|---|---|---|
| Gerçek hizmetlere soran 4 test (`LiveNet`) | `make test` | `CONDU_LIVE_NET=1` | koşulmadı; en son Faz 3'te elle koşuldu ve geçti |
| Gerçek uygulamanın gerçek hizmetlere sorduğu 1 test (`theRealServicesAnswerTheRealApp`) | `make e2e` | `CONDU_LIVE_NET=1` | koşulmadı; en son Faz 3'te elle koşuldu ve geçti |
| Gerçek masaüstünü değiştirip geri koyan 1 test (`aPictureGoesUpAndTheUsersOwnComesBack`) | `make test` | `CONDU_LIVE_DESKTOP=1` | koşulmadı; en son Faz 3'teki düzeltmeden sonra koşuldu ve geçti |
| Gerçek ses düzeyini çeyrek adım oynatıp geri koyan 1 test (`theRealVolumeFollowsAndComesBack`, `LiveAudio`) | `make test` | `CONDU_LIVE_AUDIO=1` | koşulmadı; en son 17 Aralık 2026'da (Faz 4 kapısı) elle koşuldu ve geçti |
| Gerçek `screencapture`'ı ekranın köşesinde 8 × 8 noktalık bir kare için çalıştırıp resmi silen 1 test (`theRealToolWritesAPicture`, `LiveScreen`) | `make test` | `CONDU_LIVE_SCREEN=1` | o gün elle bir kez koşuldu, geçti: araç 16 × 16 pikselik bir PNG yazdı |

Önceki kapının (Faz 4, 17 Aralık 2026) sayıları: `make test` 63 takımda 395,
`make shots` 25 takımda 109, `make e2e` 6 takımda 46 test; boyut 2913 KB
dosyalarda, 2992 KB diskte, 43 public kitaplık. Kapıdan sonra düzeltmelerle
(Anahtar Zinciri, Müzik ve Bluetooth izinleri, parça değişimi, kapalı adadaki
çubuklar; 18 Aralık) 410 test, 124 çizim testi ve 49 uçtan uca teste,
2959 KB'a ve 45 public kitaplığa çıkıldı; Faz 5 bunların üstüne yazıldı
(577, 213, 54).

## 1. Düzeyler

| Düzey | Hedef | Komut | Ne sınar |
|---|---|---|---|
| Birim | `Tests/ConduCoreTests` | `make test` | Saf mantık: yerleşim, ayarlar, `FileGate`, takvim, cümle okuma, not ve görev kuralları, hesap, arama sıralaması, raf, pano deposu, sayaç; takvim dosyası okuma, tekrar kuralları, saat dilimleri, ağ kuralları, hava durumu, duvar kağıdı kuralları, resimden renk, şarkı sözleri; Faz 4 ile ekran süresi sayımı, görev yöneticisi hesapları ve uygulama sonlandırma adımları, bildirim listesi ve kayıt okuma, müzik mantığı ve AppleScript metinleri, Hızlı Kontroller kutucukları, ses adımları ve pop-up sözcükleri; Faz 5 ile dosya türleri, sunulan biçimler, adlandırma, ekran görüntüsü adları ve klasörü, dönüştürücünün durumu, film ve sayfa hesapları ve `FileGate.deliver` |
| Çizim | `Tests/ConduKitTests` | `make test`, `make shots` | Sekmeler ve ada, pencere açmadan görsele çizilir; boş çıktı ve taşma hatadır; davranış sahte ev sahibiyle sınanır. Faz 5 ile gerçek dönüştürücü de burada, testin kendi yaptığı uydurma dosyalarla ve sistemin zararsız programlarını bekleyen gerçek `MacRunner` ile sınanır (`ConvertTests`, `RunTests`) |
| Uçtan uca | `Tests/E2ETests` | `make e2e` | Paketlenmiş gerçek `Condu.app`, geçici veri klasörüyle başlatılır ve denetim soketiyle sürülür |
| Kapılar | `scripts/check-*.sh` | `make gates` | Boyut, uyumluluk, yasaklı API |
| Gerçek girdi | elle | (aşağıda) | Faz sonlarında gerçek fare ve klavyeyle kullanım |

Testler Swift Testing ile yazılır (`@Test`, `#expect`). Yalnızca Command Line
Tools kurulu bir Mac'te çalışırlar; `scripts/test.sh` gerekli çerçeve yollarını
kendisi ekler. Testler tek tek koşar (`--no-parallel`): çizim testleri AppKit
kullanır, uçtan uca testlerde de uygulamalar ekranda aynı yere konar.

`make all` sırasıyla `app`, `test`, `e2e`, `gates` çalıştırır. `make pictures`
önce `make shots` koşar, sonra `scripts/pictures.sh` ile README'nin gösterdiği
görselleri `docs/pictures/` altına kopyalar.

## 2. Birim testleri

Bugün olanlar (`@Test` işlevi sayısıyla):

| Dosya | Sayı | Konu |
|---|---|---|
| `PlacementTests.swift` | 23 | Çentikli, çentiksiz ve harici ekranlar için sabit verilerle yerleşim; görünürlük kuralları; yay ve kaydırma |
| `ConfigTests.swift` | 27 | TOML alt kümesi, varsayılanlar, hata raporu, tek anahtar düzenleme |
| `FileGateTests.swift` | 26 | İzin verilen ve reddedilen yollar, `Kept` ve `.bad` dosyası, çeviri dosyaları, veri klasörünün yeri; Faz 5 ile sonuç teslimi (`deliver`, 9) |
| `ShellLogicTests.swift` | 19 | Pop-up kuyruğu, başlatma seçenekleri, Ayarlar modeli |
| `CalendarTests.swift` | 28 | Gün ve ay hesabı, `WallClock`, hatırlatıcı cümleleri, hatırlatıcı listesi, not ve görev kuralları |
| `SearchClipTests.swift` | 28 | Hesap (7), arama sıralaması ve son açılanlar (10), raf (2), pano deposu (6), sayaç (3) |
| `FeedsTests.swift` | 42 | Tekrar kuralları (`RepeatRuleTests`), saat dilimi adları (`ZonesTests`), takvim dosyası okuma (`ICSTests`), takip edilen takvimlerin kuralları (`FeedsTests`) |
| `NetLogicTests.swift` | 62 | Ağ kuralları (`NetRulesTests`), hava durumu (`WeatherTests`), duvar kağıdı kaynakları (`WallSourcesTests`), masaüstü ve saklama kuralları (`WallDeskTests`), resimden renk (`WallColoursTests`), şarkı sözleri (`LyricsTests`) |
| `SystemTabsTests.swift` | 40 | Ekran süresi (`ScreenLogTests`, 9), görev yöneticisi (`TaskLogicTests`, 8), bildirimler (`NoticesTests`, 6), müzik (`MusicLogicTests`, 11), Hızlı Kontroller ve pop-up'lar (`ControlsLogicTests`, 6) |
| `ToolsLogicTests.swift` | 61 | Faz 5: dosya türleri ve ayrımı (`ToolsKindTests`, 7), sunulan biçimler (`ToolsOffersTests`, 12), sekmenin sözleri (`ToolsWordsTests`, 5), ekran görüntüsü adı ve klasörü (`ToolsScreenshotTests`, 12), küçük resmin yerleşmesi (`ToolsFittedTests`, 5), dönüştürücünün durumu (`ConvertWorkTests`, 20) |
| `ConvertRulesTests.swift` | 8 | Faz 5: küçük filmin boyutu ve bit hızı, PDF sayfasının ve resmin boyutu, çok parçalı sonucun adları, tablo adı, her nedenin ayrı bir cümle olması |

Toplam 364 (Faz 4 sonunda 286; Faz 5 78 ekledi: 61, 8 ve `FileGateTests`'te 9).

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
  en yeni önce gruplanır; kapatılan listeden çıkar ve dışarıda kalır; merkez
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

Bugün olanlar (toplam 213; 7'si istenmedikçe atlanır):

| Dosya | Sayı | Takımlar |
|---|---|---|
| `ShellShots.swift` | 4 | sekme satırı, yer tutucu, 11 tema, pop-up'lar |
| `LocalTabsTests.swift` | 20 | Notlar 6, Todo 6, Takvim 8 |
| `MoreTabsTests.swift` | 28 | Arama 7, AI 4, SVG görselleri 3, Raf 4, Pano 6, Widget'lar 3, Türkçe 1 |
| `NetTabsTests.swift` | 21 | Takip edilen takvimler, hava durumu, Duvar Kağıtları, resim araçları |
| `SystemTabsTests.swift` | 34 | Faz 4'ün sekmeleri ve Mac'ten gelen pop-up'lar (kapıdaki 27 ile ondan sonraki düzeltmelerin 7'si) |
| `SealTests.swift` | 8 | Mühür: gerçek `KeychainSeal`, testin kendi Anahtar Zinciri dosyasıyla |
| `RunTests.swift` | 10 | Faz 5: süreç başlatan tek kapı (`MacRunner`, sistemin zararsız programlarıyla; `ScriptedRunner`) |
| `CaptureTests.swift` | 15 | Faz 5: ekran görüntüsü aracı (`MacScreen` betikli bir `Runner` ile) ve betikli ekran (`ScriptedScreen`) |
| `ConvertTests.swift` | 34 | Faz 5: gerçek dönüştürücü (`MacConverter`), testin kendi yaptığı dosyalarla; LibreOffice'i oynayan bir taklitle |
| `ToolsTabTests.swift` | 29 | Faz 5: Araçlar sekmesi: görseller 10, ekran görüntüsü davranışı 12, dönüştürücü davranışı 7 |
| `LiveTests.swift` | 10 | Ağ bağdaştırıcısı 3 (her zaman koşar), gerçek hizmetler 4, gerçek masaüstü 1, gerçek ses düzeyi 1 ve gerçek ekran görüntüsü aracı 1 (istenince) |

Bu tablo Faz 4 kapısında 109 testi sayıyordu; `SealTests` oradan beri vardır
ve ondan sonra `SystemTabsTests` 7 test aldı, tablo şimdi güncel sayıyı verir.

### Faz 4: betikli bağdaştırıcılar

Faz 4'ün sekmeleri macOS'e bir bağdaştırıcının arkasından ulaşır ve her
bağdaştırıcının aynı dosyada duran **betikli** bir ikizi vardır: yalnızca
testin söylediğini yanıtlar, kendisinden ne istendiğini hatırlar, gerçek
Mac'e hiç dokunmaz.

| Betikli bağdaştırıcı | Yerine geçtiği | Test ona ne söyler, ondan ne okur |
|---|---|---|
| `ScriptedMusic` | `MacMusic` | hangi çalar çalışıyor, sorulunca ne yanıt veriyor (parça, "bir şey çalmıyor", "izin yok"), kapak; `say` ile çaların bildirimi. Okunan: `asked` (kime soruldu), `sent` (hangi düğme söylendi) |
| `ScriptedControls` (+ `ScriptedBluetooth`, `ScriptedPower`) | `MacAudio`, `MacWifi`, `MacBluetooth`, `MacPower`, `MacAppearance`, `MacKeys` | ses düzeyi, sessiz, çıkışlar, mikrofon, Wi-Fi açık mı ve adı, menzildeki ağlar, adlara izin var mı, eşleşmiş aygıtlar, pil, koyu mu, Erişilebilirlik verilmiş mi; "macOS izin vermedi" durumları (`refusesPower`, `refusesConnect`, `refusesDark`); `press` ile tuş. Okunan: `did` (Mac'ten sırayla ne istendi) |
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
  merkezin veritabanı değiştirilmeden okunur (aşağıda).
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
- **Mac'ten gelen pop-up'lar** (`SystemPopupsTests`): ses yalnızca değişince
  gösterilir; ses tuşları yalnızca izin **ve** ayar varken alınır; şarj
  aleti, Wi-Fi ve Bluetooth gelip gidince söyler.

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
| `theRealSwitchesCanBeReadWithoutTouchingThem` | `MacAudio` (düzey, sessiz, mikrofon, çıkışlar, dinleyici ekle/çıkar), `MacPower`, `MacWifi().on`, `MacAppearance().dark`, `MacKeys().trusted` | düzey 0–1 arası, en çok bir varsayılan çıkış, yüzde 0–100; Erişilebilirlik verilmemişse tuş dinlemesinin **başlamadığı**. Bluetooth'a hiç dokunulmaz |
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
- **macOS yerine betikli bağdaştırıcılar (Faz 4).** `--e2e` ile başlayan
  uygulamada `AppServices.adapters` Faz 4'ün bütün bağdaştırıcılarının yerine
  betikli olanı koyar: `ScriptedUsage`, `ScriptedProcesses`,
  `ScriptedNotices`, `ScriptedMusic` ve `scriptControls()` ile ses, Wi-Fi,
  Bluetooth, pil, açık/koyu ve tuşlar. Hiçbir uçtan uca test önde hangi
  uygulamanın olduğunu, nelerin çalıştığını ya da Bildirim Merkezi'nde ne
  olduğunu okumaz; hiçbir çalara sormaz; hiçbir anahtarı okumaz ya da
  çevirmez; hiçbir tuşu almaz; hiçbir uygulamayı sonlandırmaz. Test, `service`
  komutuyla (`{"usage": …}`, `{"processes": …}`, `{"notices": …}`,
  `{"music": …}`, `{"controls": …}`) bağdaştırıcıya ne yanıt vereceğini söyler
  ve ondan ne istendiğini geri okur (`asked`, `sent`, `did`, `quits`,
  `forced`, `reads`, `listening`).
- **Faz 5: ekran, dosya penceresi ve süreç başlatıcı betikli, dönüştürücü
  gerçek.** `--e2e` ile başlayan uygulamada `ScriptedRunner`, `ScriptedScreen` ve
  `ScriptedPicker` vardır; `MacConverter` ise gerçektir ama betikli bir
  `runner`'ın arkasındadır. Uçtan uca testler bu yüzden **kendi çizdikleri
  uydurma resimleri gerçekten dönüştürür**, ama hiçbir program başlamaz,
  gerçek ekranın hiçbir resmi alınmaz ve macOS'in hiçbir penceresi açılmaz.
  `service` komutu `{"screen": …}` (`permissionNow`, `answer`, `result`; geri:
  `questions`, `captures`), `{"picker": …}` (`files`, `folder`; geri: `asked`) ve
  `{"runner": true}` (geri: `ran`) ile bu üçüne ne yanıt vereceklerini söyler ve
  ne istendiğini okur. Ekran görüntüsü klasörü test uygulamasının veri
  klasörünün içindedir (`<veri klasörü>/screenshots`): kullanıcının Resimler
  klasörüne hiç yazılmaz.

### Bugünkü senaryolar

Kabuk (`ShellTests.swift`, 15):

1. Başlar ve ekranın üst ortasında durur.
2. İmleç üzerine gelince açılır, ayrılınca kapanır.
3. Kısa bir uğrama açmaz.
4. Her sekme açılır ve bir şey çizer.
5. Son açık sekme yeniden başlatmada hatırlanır.
6. `config.toml` düzenlenince değişiklik hemen uygulanır.
7. Bozuk ayar bildirilir, geri kalanı yine uygulanır.
8. Ayarlar tek anahtar yazar ve yorumları korur.
9. Ayarlar penceresi her sayfada açılır.
10. Pop-up görünür ve gider.
11. Tam ekran uygulamada gizlenir ve geri gelir.
12. Duraklatınca yeniden gösterilene kadar gizli kalır.
13. Ayardaki dili konuşur.
14. Veri klasöründe yalnızca kendi dosyaları olur.
15. Bilinmeyen bağımsız değişkenle ikinci başlatma bunu söyler ve çıkar.

Yerel sekmeler (`LocalTabsE2E.swift`, 6):

1. Not yazılır, kaydedilir ve yeniden başlatmadan sonra oradadır; ikinci not
   silinince dosyadan da gider.
2. Görevler eklenir (biri tarihli), işaretlenir, yeniden başlatmada kalır,
   bitenler temizlenir.
3. Hatırlatıcı, ada kapalıyken zamanı gelince söylenir; tıklanınca Takvim açılır.
4. Uygulama kapalıyken kaçırılan hatırlatıcı bir sonraki açılışta bir kez
   söylenir.
5. Ada açıkken zamanı gelen hatırlatıcı, ada kapanana kadar bekler.
6. Takvim aylar ve günler arasında gezer.

Yeni sekmeler (`MoreTabsE2E.swift`, 9):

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

Ağ (`NetE2E.swift`, 9; biri istenmedikçe atlanır):

1. Sahte sunucu verilmeden kimseye hiçbir şey sorulmaz ve sekmeler bunu
   söyler.
2. Bir takvim bağlantısıyla takip edilir ve bir etkinlik yaklaşınca ada
   söyler (saat ileri sarılarak).
3. Ayarlar'daki düğme takvim listesine götürür.
4. Takvim olmayan şey reddedilir ve bu Mac'ten hiçbir şey çıkmaz.
5. Hava durumu yalnızca bir yer yazıldıktan sonra sorulur.
6. Duvar kağıtları listelenir, ekrana göre kesilir ve (hatırlanan) masaüstüne
   konur.
7. Her gün yeni duvar kağıdı, ada kapalıyken konur.
8. Ada renklerini masaüstünün resminden alır.
9. (`CONDU_LIVE_NET=1` ile) gerçek hizmetler gerçek uygulamaya yanıt verir.

Sistem sekmeleri (`SystemTabsE2E.swift`, 3):

1. Ekran süresi öndeki uygulamayı sayar ve yalnızca adları ve süreleri
   saklar (saat ileri sarılarak; `screentime.json` içine bakılarak).
2. Görev Yöneticisi yalnızca açıkken ölçer ve bir uygulamayı ancak iki kez
   sorulduktan sonra sonlandırır (betikli süreçler; inatçı uygulamada "Force
   end").
3. Bildirimler açılana kadar kapalıdır; açılınca listelenir ve söylenir.

Müzik ve Hızlı Kontroller (`MusicControlsE2E.swift`, 5):

1. Çalan şey kapalı adada görünür; sekmeyi açmak soru çıkarmaz, "Allow…"
   çıkarır; düğmeler çalara söylenir ve hemen görünür; sekme kapalıyken
   hiçbir şey tıklamaz; eski `music.json` silinir ve yenisi yazılmaz.
   (Ayrıca: macOS'in unuttuğu Bluetooth izni açılışta sorulmaz, listesi
   açılınca sorulur ve liste yanıttan sonra kendiliğinden dolar.)
2. Otomasyon izni yokken Müzik sekmesi nasıl izin verileceğini söyler.
3. Hızlı Kontroller Mac'i açıkken okur ve basılanı çevirir (betikli Mac'in
   `did` listesinden okunur).
4. Mac'in kendi değişiklikleri pop-up olur ve ses tuşları yalnızca izin
   varken alınır.

Araçlar (`ToolsE2E.swift`, 5):

1. Düğmeyle ve tuşla (`{"hotkey": "screenshot"}`) alınan ekran görüntüsü
   testin kendi klasörüne girer, ada resme girmemek için kapanır, macOS'e hiçbir
   şey sorulmaz (izin zaten betikle verilmiş), sekme son iki resmi gösterir ve
   birine tıklamak onu açar.
2. İzin yokken: sekmeyi açmak macOS'e hiçbir şey sordurmaz; **Area**'ya basmak
   bir soru sordurur ve hiçbir resim alınmaz; sekme nasıl izin verileceğini
   söyler ve düğmesi doğru Sistem Ayarları sayfasını açar; ada kapalıyken
   tuşa basmak adayı Araçlar sekmesinde açar ki not görülsün (ve bir soru daha
   sordurur); ekran görüntüsü klasörü hiç oluşmaz.
3. Gerçek resimler asıl dosyanın yanına dönüştürülür; **asıl dosya bayt bayt
   aynı kalır ve hiçbir şey ezilmez** (aynısı ikinci kez dönüştürülünce "holiday
   2.jpg" olur, ilki aynı kalır); iki resim "holiday.pdf" adında tek PDF olur;
   "Show it" Finder'da gösterilecek dosyayı söyler.
4. Salt-okunur bir klasördeki dosya için klasör seçtirilir ve sonuç seçilen
   klasörde çıkar (asıl klasörde hiçbir şey olmaz); macOS'in penceresinden
   seçilen dosyalar da aynı yoldan alınır.
5. Bütün bunlar boyunca hiçbir program başlatılmaz (`{"runner": true}`
   boş döner).

Şarkı sözlerinin uçtan uca senaryosu **yoktur**: sözlerin istenmesi ve
söylenen satırın gösterilmesi birim ve çizim düzeyinde sınandı (sahte ağla),
derlenmiş uygulamada sahte sunucuyla sürülmedi.

### Planlanan senaryolar

| Faz | Senaryo |
|---|---|
| 6 | Güncelleme (sahte sunucu), yazma çiti (`sandbox-exec`), 60 saniyelik dayanıklılık |

## 5. Kapılar

| Betik | Sınadığı |
|---|---|
| `scripts/check-size.sh` | Paket ≤ 10 240 KB; hem dosya boyutları toplamı hem diskte kapladığı yer |
| `scripts/check-compat.sh` | `minos 11.0`, yalnızca arm64, private framework bağlantısı yok |
| `scripts/check-forbidden.sh` | Kaynakta yasaklı çağrı yok (yönetici yetkisi, `defaults write`, listede olmayan süreç başlatma, private API adları…); liste [SECURITY.md](../SECURITY.md) içinde |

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
yalnızca gerçeğine sormak gösterir. Bu yüzden sekiz test vardır (biri hizmete
değil gerçek ekran görüntüsü aracına sorar) ve hiçbiri kendiliğinden koşmaz:

```sh
CONDU_LIVE_NET=1 make test       # LiveNet takımı: 4 test
CONDU_LIVE_NET=1 make e2e        # theRealServicesAnswerTheRealApp: 1 test
CONDU_LIVE_DESKTOP=1 make test   # gerçek masaüstü: 1 test
CONDU_LIVE_AUDIO=1 make test     # LiveAudio: gerçek ses düzeyi, 1 test
CONDU_LIVE_SCREEN=1 make test    # LiveScreen: gerçek ekran görüntüsü aracı, 1 test
```

### Gerçek ekran görüntüsü aracı testi (Faz 5)

`CONDU_LIVE_SCREEN=1` ile koşan `theRealToolWritesAPicture`, gerçek `MacRunner`
üzerinden macOS'in `screencapture`'ını `-x -R0,0,8,8 -t png <dosya>` ile
başlatır: ekranın sol üst köşesindeki 8 × 8 noktalık bir kare, sessiz. Aracın
iyi bittiğini ve yazdığı dosyanın gerçek bir PNG olduğunu (boyutuna kadar)
denetler; resmin içine bakmaz (izin yoksa araç yalnızca masaüstü resmini
görür) ve sonra geçici klasörü siler. 18 Aralık 2026'da elle bir kez koşuldu ve
geçti: araç 16 × 16 pikselik bir PNG yazdı. **Bu, Condu'nun kendi Ekran Kaydı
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

Sessiz durumuna ve kullanılan çıkışa dokunmaz; izin gerektirmez. Faz 4
kapısında (17 Aralık 2026) elle bir kez koşuldu ve geçti: gerçek düzey
%31'den %33'e gitti ve geri geldi, Core Audio'nun dinleyicisi çalıştı.

Faz 4 kapısında aynı gün koşulan başka canlı test yoktur: `CONDU_LIVE_NET=1` ve
`CONDU_LIVE_DESKTOP=1` testleri en son Faz 3'te koşuldu (aşağıda) ve Faz 4 ile
Faz 5 kapılarında yeniden koşulmadı; `CONDU_LIVE_AUDIO=1` Faz 5 kapısında
yeniden koşulmadı.

Faz 3 kapısında (17 Aralık 2026) `CONDU_LIVE_NET=1` ile elle bir kez koşulanlar,
hepsi geçti:

- Open-Meteo: "London" için yanıt, uydurma bir ad için "böyle bir yer yok".
- Dokuz duvar kağıdı bölümünün her biri en az 8 resim ve birer kart verdi; üç
  hizmetin her birinden bir tam resim 2940×1912'ye kesildi.
- LRCLIB: tanınmış bir şarkının sözleri.
- Herkese açık bir Google tatil takvimi okundu.
- Uçtan uca: derlenmiş uygulama Open-Meteo'ya ve Bing'e kendisi sordu
  (`CONDU_NET=live`; masaüstü yine hatırlanan masaüstüydü).

**Kapıda koşulmayan:** `CONDU_LIVE_DESKTOP=1`. Bu test gerçek masaüstüne bir
resim koyar ve öncekini geri koyar. Kapı sırasında test Mac'inin masaüstünde
dinamik olabilecek bir sistem resmi vardı; public API'nin onu tam eski haline
getirip getirmediği bilinmediği için risk alınmadı.

**Kapıdan sonra, aynı gün.** Uygulama elle denenince bir hata çıktı: resim
masaüstüne konuyor, ama sekme "macOS didn't take the picture" diyordu. Ölçüm:
`setDesktopImageURL` hemen döner, `desktopImageURL` ise eski dosyayı yaklaşık
0,13 saniye daha bildirir (macOS 26.3.1; görünüşü değiştirmeyen özdeş bir
kopyayla ölçüldü). Sekme masaüstünü hemen geri okuyordu. Düzeltme:
`WallDesk.settled` masaüstü yeni resmi bildirene kadar 0,05 saniyede bir, en
çok 5 saniye bakar. Testlerin bunu yakalayamamasının nedeni hatırlanan
masaüstünün hiç gecikmemesiydi; artık gecikebiliyor (`MemoryDesktop.lag`) ve
birim, çizim ve uçtan uca testler gecikmeli masaüstüyle de koşuyor.

Düzeltmeden sonra `CONDU_LIVE_DESKTOP=1` bir kez koşuldu ve geçti: gerçek
masaüstü yeni resmi ikinci bakışta bildirdi, önceki resim geri geldi. O sırada
masaüstünde sıradan bir resim dosyası vardı. **Hâlâ denenmeyen:** "Seninki"
kartının dinamik ya da havadan çekim (aerial) bir sistem duvar kağıdını tam
eski haline getirip getirmediği.

## 7. İzin gerektiren testler

Faz 4 ile uygulama beş izni kullanabilir: Otomasyon (Music, Spotify, System
Events), Erişilebilirlik (ses tuşları, Caps Lock), Tam Disk Erişimi
(Bildirimler), Konum (Wi-Fi adları), Bluetooth. Faz 5 altıncısını ekledi: Ekran
Kaydı (ekran görüntüsü). Bu da öbürleri gibi hiçbir testte sorulmaz; ayrıca
macOS bir Mac'in Masaüstü, Belgeler ya da İndirilenler klasöründe bir
dönüştürme sonucunu asıl dosyanın yanına koyarken bir klasör sorusu
çıkarabilir; bu soru da görülmedi.

Kurallar değişmedi:

- İzni test kendisi veremez ve vermeye çalışmaz.
- İzin gerektiren bir test, izin yoksa **"izin bekliyor"** diye raporlanır. Bu
  "geçti" değildir ve faz raporunda ayrı sayılır.
- Geçici imzalı derlemede macOS izinleri her derlemede geçersiz sayar (anahtar
  açık görünse de); `make signing` ile yapılan sertifikayla imzalanınca kalırlar.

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
Faz 5 için de durum aynıdır: Ekran Kaydı yolunun hiçbir testi gerçek macOS'e
karşı koşmaz (`MacScreen.request`, macOS'in sorusu, izin verildikten sonra
Condu adına alınan resim). Tek istisna, izni olan bir koşucudan başlatılan
`CONDU_LIVE_SCREEN=1` testidir ve o bu yolu sınamaz (yukarıda).

## 8. Testlerin bulduğu hatalar

Faz 2 yazılırken testlerin yakaladığı ve düzeltilen hatalar; her biri için
test duruyor:

| Hata | Yakalayan test |
|---|---|
| Adında rakam olan SVG öznitelikleri (`x1`, `x2`) okunmuyordu; geçişler düz renk çıkıyordu | `SVGPictures.aPictureIsDrawnInItsColours` |
| İngilizce olmayan macOS'te uygulama yalnızca çevrilmiş adıyla bulunuyordu | `anAppIsFoundByItsNameInTheUsersLanguageAndByItsFile`, E2E `searchFindsAnAppOpensItAndRemembersIt` |
| Geçmiş kapalıyken Pano sekmesini açmak son kopyayı yine de alıyordu | `ClipboardTab.drawsOffEmptyAndFull`, E2E `clipboardHistoryCanBeSwitchedOffAndOn` |
| Pano sekmesinin çipleri uzun sözcüklü dillerde dar genişliğe sığmıyor, son ikisi hiç çizilmiyordu | `TabsInTurkish.everyBuiltTabFitsInTurkish` |

## 9. Dürüst sınırlar

- Condu yalnızca **MacBook Air M2 (Mac14,2), macOS 26.3.1** üzerinde
  çalıştırıldı.
- **macOS 11–15: kanıtlanmadı.** Bu makinede çalıştırılamazlar. Uyum iki dolaylı
  yolla sağlanır: derleyici 11.0 hedefiyle `#available` olmadan yeni API
  kullanımını reddeder, `check-compat.sh` ikilinin `minos` değerini ve
  bağlantılarını denetler. Bu, uygulamanın o sürümlerde doğru *davrandığını*
  kanıtlamaz.
- **Diğer Mac'ler ve harici ekranlar: kanıtlanmadı.** Yerleşim yalnızca mantık
  düzeyinde, sabit verilerle sınanır.
- **Gerçek fare ve klavye: henüz denenmedi.** Sekmeler denetim soketiyle
  sürüldü; komutlar tıklamanın ve klavyenin geçtiği aynı koddan geçer, ama şu
  üç şeyi soket gerçekten yapamaz ve elle denenmedi: raftan ya da pano
  listesinden başka bir uygulamaya sürükleyip bırakmak (AppKit sürükleme
  oturumu), Finder'dan adaya dosya sürüklemek (testte `drop` komutu yolları
  doğrudan verir) ve ⌥Space'e gerçekten basmak (test kopyası kısayolu
  kaydetmez; `RegisterEventHotKey` çağrısı hiçbir testte çalışmaz).
- **Anahtar Zinciri penceresinde "Deny" sınanmadı.** Anahtarın
  oluşturulması, yeniden okunması, başka bir programın anahtarının sorusuz
  geri çevrilmesi geçici bir Anahtar Zinciri dosyasıyla sınanır. Oturum Anahtar Zinciri'nde yalnızca elle görüldü: takvim bağlantısı
  mühürlendi; yeniden derlemeden sonra açılışta pencere çıkmadı, "Unlock…" ile
  bir kez sordu, "Always Allow" sonrasındaki açılışta ne soru ne kilit vardı.
  "Deny" yanıtı yalnızca betikli anahtarla denendi.
- **Gerçek dosya araması sınanmadı.** `NSMetadataQuery` hiçbir testte
  çalışmaz (sahte kaynak ya da kapalı ayar); bilerek, kullanıcının dosya
  adları okunmasın diye.
- Gerçek sürücü çıkarma ve gerçek ses çalma sınanmadı (sahte kaynak; ses
  yalnızca kaydedilir).
- Otomatik başlatma (`SMAppService`, eski sürümlerde LaunchAgent) yazıldı ama
  sınanmadı.
- Yazma çiti testi henüz yok. Yazıldığında `sandbox-exec` bulunamazsa
  "atlandı" sayılacak.
- **Gerçek masaüstü: sıradan bir resim dosyasıyla denendi, dinamik duvar
  kağıdıyla denenmedi.** `NSWorkspace.setDesktopImageURL` çağrısı uygulamada
  elle ve canlı testte bir kez çalıştı (yukarıda, bölüm 6). Bilinen sınırlar
  sınanmadı, yalnızca yazıldı: macOS yalnızca öndeki Space'in resmini
  değiştirir ve diğer Space'lerin ne gösterdiğini uygulamaya söylemez; dinamik
  ya da havadan çekim bir sistem duvar kağıdı public API ile tam eski haline
  dönmeyebilir.
- **Gerçek Outlook ve Todoist bağlantıları denenmedi.** Herkese açık bir Google
  takvimi canlı okundu; Outlook'un saat dilimi adları ve diğer tuhaflıklar
  uydurma dosyalarla sınanır.
- **Resim hizmetleri başkalarınındır.** Adresleri, sınırları ve yanıtları
  değişebilir; canlı testler yalnızca koşuldukları günü gösterir.
- "wallpaper" temasında macOS'in klasör izni sorusu hiçbir testte çıkmaz
  (hatırlanan masaüstü, testin kendi klasöründeki resim).
- Faz 3'ün sekmeleri de öncekiler gibi denetim soketiyle sürüldü, elle değil.
- **Faz 4: izin isteyen ve Mac'i değiştiren yollar gerçeğine karşı
  denenmedi.** Aşağıdakilerin hepsi yalnızca betikli bağdaştırıcılarla ve
  çizim testleriyle sürüldü:
  - Music'e AppleScript ile sormak (Otomasyon) ve gönderdiği bildirimlerin bu
    macOS'te hâlâ beklenen alanları taşıyıp taşımadığı. Spotify 17 Aralık
    2026'da elle denendi: kapak, akan süre ve düğmeler çalışıyor; ileri sarma
    denenmedi.
  - System Events üzerinden karanlık modu değiştirmek (Otomasyon).
  - Ses tuşları ve Caps Lock'un olay dinleyicisiyle alınması
    (Erişilebilirlik).
  - Gerçek Bildirim Merkezi veritabanını okumak (Tam Disk Erişimi). Dosyanın
    düzeni macOS'in kendisinindir ve belgelenmemiştir; macOS 26'daki düzeni
    **görülmedi**. Okuyucu önceki macOS sürümlerinden bilinen düzeni izler,
    uymazsa "okunamıyor" der. Test yalnızca kendi kurduğu, o düzendeki bir
    veritabanını okur.
  - IOBluetooth: aygıt listesi, bağlama, ayırma. CoreWLAN: ağ taraması ve
    Wi-Fi'yi açıp kapatma; Konum izniyle ağ adları.
  - Görev Yöneticisi'nden gerçek bir uygulamayı sonlandırmak.
  - macOS'in izin sorularının kendisi: hiçbiri test Mac'inde görülmedi.
- **Faz 4'te gerçek Mac'e karşı koşanlar** (yalnızca okuma, biri dışında):
  işlemci, bellek, disk, ağ ve süreçlerin ölçülmesi; önde hangi uygulamanın
  olduğunu ve ne kadardır dokunulmadığını söyleyen çağrılar; ses düzeyinin,
  çıkışların, mikrofonun, pilin, Wi-Fi'nin açık olup olmadığının ve
  açık/koyu ayarının okunması; ve tek değişiklik olarak gerçek ses düzeyinin
  çeyrek adım oynatılıp geri konması.
- Şarkı sözleri derlenmiş uygulamada uçtan uca sürülmedi (birim ve çizim
  düzeyinde sınandı; LRCLIB'in kendisi Faz 3'te canlı soruldu).
- Faz 4'ün sekmeleri de denetim soketiyle sürüldü, elle değil.
- **Faz 5: Ekran Kaydı akışı, gerçek seçici ve LibreOffice gerçeğine karşı
  denenmedi.** Aşağıdakilerin hepsi betikli bağdaştırıcılar, çizim testleri
  ve (dönüştürücü için) testin kendi yaptığı dosyalarla sürüldü:
  - Condu'nun kendisi için Ekran Kaydı: macOS'in sorusu, izni vermek, gereken
    yeniden başlatma ve Condu adına alınan resmin başka uygulamaların
    pencerelerini gösterip göstermediği. Canlı test aracı izni zaten olan test
    koşucusundan çalıştırdı; bu akışı sınamaz.
  - macOS'in gerçek seçicisinin (`screencapture -i`) Condu tarafından
    başlatılması; 0,4 saniyenin adanın resimde olmaması için yetip yetmediği;
    birden çok ekranla tam ekran (`-D`).
  - Ekran görüntüsü tuşunun kendisi (⌃⇧4; test kopyası tuşları kaydetmez),
    macOS'in dosya penceresi, Finder'dan Araçlar sekmesine dosya bırakma ve bir
    ekran görüntüsünü gerçek fareyle dışarı sürükleme.
  - **LibreOffice:** test Mac'inde kurulu değil, gerçek program hiç
    çalışmadı. Yalnızca Condu'nun tarafı sınandı (bağımsız değişkenler, kopya,
    ayar klasörü, süre sınırı, kullanıcının durdurması, çıkanı alma, teslim),
    LibreOffice'i oynayan bir taklitle.
  - **Gerçek dünyadaki dosyalar.** Dönüşümler testlerin kendi yaptığı
    dosyalarla sınandı: küçük resimler, bir saniyelik bir film, yarım
    saniyelik bir ses, kısa belgeler ve PDF'ler. Bir makinenin HEIC'i, uzun bir
    film, büyük bir PDF ya da Word'ün yaptığı bir `.doc` denenmedi. HEIC
    yazamayan bir Mac denenmedi.
  - Sonuç Masaüstü, Belgeler ya da İndirilenler'deki bir dosyanın yanına
    konulurken macOS'in bir kez soracağı klasör sorusu görülmedi.
  - Faz 5'in sekmesi de denetim soketiyle sürüldü, elle değil.
- **Faz 5'te gerçek Mac'e karşı koşan** tek şey, istenince, `screencapture`'ın
  ekranın köşesinde 8 × 8 noktalık bir kare için çalıştırılmasıdır (18 Aralık
  2026, geçti). Her `make test` koşusunda gerçek `MacRunner` yalnızca sistemin
  zararsız programlarını başlatır.
- Faz 5 kapısında olağan kipte, geçici veri klasörüyle 10 saniye çalıştırılan
  uygulama hiçbir program başlatmadı, ağ bağlantısı açmadı ve yaklaşık 54 MB
  bellek gösterdi (tek bakış; [footprint.md](footprint.md)).
- Bellek ve CPU ölçülmedi ([footprint.md](footprint.md)). Ekran süresinin 15
  saniyede bir bakışının ve Görev Yöneticisi'nin açıkken saniyede bir
  ölçümünün maliyeti de ölçülmedi.

## 10. Elle denetim listeleri

Aşağıdaki listeler henüz **hiç uygulanmadı**. Uygulayan kişi sonucu, makine ve
macOS sürümüyle birlikte bu dosyaya işler.

### macOS 11–15 (sanal makine ya da eski Mac, Apple Silicon)

Her sürüm için (11, 12, 13, 14, 15):

- [ ] `Condu.app` açılıyor, çökmüyor; menü çubuğu simgesi görünüyor.
- [ ] Ada ekranın üst ortasında; üzerine gelince açılıyor, ayrılınca kapanıyor.
- [ ] 15 sekme simgesinin hepsi çiziliyor (SF Symbols yedekleri çalışıyor, boş
      kutu yok).
- [ ] 11 temanın hepsi okunur; bulanıklık görünüyor.
- [ ] Not yazılıyor, yeniden başlatmada duruyor.
- [ ] Hatırlatıcı zamanı gelince söyleniyor.
- [ ] AI sekmesindeki 14 logo çiziliyor (macOS 11–12'de sistemin SVG desteği
      yok; kendi okuyucumuz çalışmalı).
- [ ] Arama: uygulamalar, dosyalar ve Sistem Ayarları sayfaları bulunuyor; bir
      ayar sayfası doğru yeri açıyor (12 ve öncesinde eski adresler, 13 ve
      sonrasında yeniler).
- [ ] ⌥Space Arama'yı açıyor ve klavye alana geçiyor.
- [ ] Pano geçmişi kopyalananı alıyor; sayaç kapalı adada sürüyor ve bitince
      ses çalıyor.
- [ ] Bir takvim bağlantısı yapıştırılıyor, etkinlikleri kendi gününde
      görünüyor; hava durumu bir yer yazılınca geliyor; Duvar Kağıtları
      sekmesinde kartlar çiziliyor ve bir resim masaüstüne konuyor.
- [ ] `config.toml` düzenlenince değişiklik uygulanıyor.
- [ ] Ayarlar penceresi açılıyor, bir ayar değişince dosyaya yazılıyor.
- [ ] Tam ekran bir uygulamada ada gizleniyor.
- [ ] Otomatik başlatma açılıp oturum yeniden açılınca uygulama başlıyor;
      kapatılınca başlamıyor (11–12'de LaunchAgent dosyası, 13+'ta Giriş Öğeleri).
- [ ] Veri klasöründe yalnızca beklenen dosyalar var.

### Çentiksiz Mac

- [ ] Ada menü çubuğunun hemen altında, ortada; menü çubuğu öğelerini örtmüyor.
- [ ] İnce, boşta ve açık durumların geçişleri düzgün.

### Harici ekran

- [ ] Yalnızca harici ekran bağlıyken ada o ekranda.
- [ ] İki ekranla: `follow` kipinde ada imlecin olduğu ekrana geçiyor;
      `primary` kipinde ana ekranda kalıyor.
- [ ] Ekran takılıp çıkarılınca ada kayboluyor ya da yanlış yerde kalmıyor.
- [ ] Farklı ölçekli (Retina ve Retina olmayan) ekranlarda çizim net.

### Faz sonu gerçek girdi turu

- [ ] Gerçek fareyle açma, sekme değiştirme (tıklama ve kaydırma), kapatma.
- [ ] Gerçek klavyeyle yazma; Türkçe karakterler ve emoji klavyesi.
- [ ] O fazda gelen her özelliğin bir kez gerçek kullanımı ve ekran görüntüsü.

Faz 2 kapısında bu tur denendi ama yapılamadı: ekranı süren araç, Dock'ta
görünmeyen ve Applications klasöründe olmayan Condu'yu hedef alamadı (uygulama
listesinde çıkmadı). Yapılabilen tek şey uygulamayı test kanalı olmadan,
gerçek kipte başlatıp çökmeden çalıştığını görmekti. Aşağıdakiler bekliyor:

Faz 2 için bekleyenler (hiçbiri yapılmadı):

- [ ] Başka bir uygulamadayken ⌥Space: Arama açılıyor, yazılan alana gidiyor,
      aynı tuş kapatıyor. Başka bir uygulama bu bileşimi tutuyorsa ne oluyor.
- [ ] Finder'dan adaya dosya sürükleme: ada Raf'ta açılıyor, dosya rafa
      giriyor.
- [ ] Raftan Finder'a sürükleme, "Copy" kipinde (dosya kopyalanıyor, rafta
      kalıyor) ve "Move" kipinde (dosya taşınıyor, raftan düşüyor).
- [ ] Pano listesinden bir metni, bir bağlantıyı, bir resmi ve bir dosyayı
      başka bir uygulamaya sürükleme.
- [ ] Gerçek dosya araması: ev klasöründeki bir dosya adıyla bulunuyor,
      `~/Library` altındakiler çıkmıyor; ⌘Return Finder'da gösteriyor.
- [ ] Bir parola yöneticisinden kopyalama: varsayılan ayarda listeye girmiyor;
      `keep_private` açıkken noktalarla giriyor, Anahtar Zinciri'nde "Condu
      key for calendar links and private copies" oluşuyor, geri
      kopyalanabiliyor; uygulama yeniden derlendikten sonra tıklayınca macOS
      soruyor ve izin verilince okunuyor.
- [ ] Çıkarılabilir bir sürücüyü çıkarma; kullanımdayken reddedilince adanın
      söylemesi.
- [ ] Sayaç bitince "Glass" sesinin çalması.

Faz 3 için bekleyenler (hiçbiri yapılmadı):

- [ ] Takvim: sekmedeki düğmeyle "Your calendars" açılıyor; "Open Google"
      tarayıcıda doğru sayfayı açıyor; ada kapanıp açılınca liste yerinde
      duruyor; kopyalanan gizli bağlantı "Paste link" ile alınıyor ve kaç
      etkinlik bulunduğu söyleniyor. Aynısı gerçek bir Outlook ve gerçek bir
      Todoist bağlantısıyla.
- [ ] Takvimin herkese açık sayfasının adresi yapıştırılınca "web sayfası"
      deniyor; aynı bağlantı ikinci kez yapıştırılınca "zaten takip ediliyor".
- [ ] Etkinlikler kendi gününde, takvimin renginde; tekrar eden bir etkinlik
      doğru günlerde; başka saat dilimindeki bir etkinlik doğru saatte.
- [ ] Bir etkinlikten on dakika önce ada söylüyor; ayar kapalıyken söylemiyor.
- [ ] Olağan veri klasöründe ilk takvimden sonra Anahtar Zinciri'nde "Condu
      key for calendar links and private copies" oluşuyor; `calendars.json`
      içinde bağlantı düz metin değil; uygulama yeniden başlatılınca takvimler
      geri geliyor. Yeniden derlenince açılışta hiçbir pencere çıkmıyor;
      Takvim'de "Unlock…" ile macOS soruyor, "Always Allow" sonrasında
      takvimler geliyor, "Deny" sonrasında kilitli kalıyor.
- [ ] Hava durumu: "Town or city" alanına yazıp Return; Esc alanı bırakıyor;
      sıcaklığa tıklamak °C/°F değiştiriyor; olmayan bir yer adı ve ağ
      kapalıyken ayrı ayrı söyleniyor.
- [ ] Duvar Kağıtları: dokuz bölümün her birinde kartlar geliyor ve
      kaydırılıyor; bir karta tıklayınca resim **gerçek masaüstüne** konuyor,
      kartta halka ve onay işareti çıkıyor; birkaç ekran varsa hepsinde.
- [ ] "Yours" kullanıcının kendi duvar kağıdını geri koyuyor: düz bir resim
      dosyasıyla; dinamik bir sistem duvar kağıdıyla (tam eski haline dönüyor
      mu?); hareketli bir duvar kağıdıyla. Kullanıcının dosyası yerinde ve
      değişmemiş.
- [ ] Başka bir Space'te duvar kağıdı değiştirildiğinde ne oluyor; Condu'nun
      koyduğu 12'den eski bir resmi hâlâ gösteren bir Space resmini yitiriyor
      mu.
- [ ] Kullanıcının duvar kağıdı Masaüstü, Belgeler ya da İndirilenler
      klasöründeyken sekme izin sorusu çıkarmıyor (kart çizilmiyor).
- [ ] "Her gün yeni duvar kağıdı" açıkken ertesi gün ada kapalıyken yeni resim
      geliyor; kullanıcı kendi resmini geri koyduysa o gün yeniden konmuyor.
- [ ] `theme = "wallpaper"`: ada rengini masaüstünün resminden alıyor; resim
      korunan bir klasördeyken macOS'in sorusu çıkıyor, "hayır" denince başka
      hiçbir şey bozulmuyor; resim Sistem Ayarları'ndan değiştirilince renk bir
      sonraki Space değişiminde ya da uyanışta güncelleniyor.
- [ ] Ağ kapalıyken üç özelliğin her biri ne olduğunu söylüyor, ada takılmıyor.

Faz 4 için bekleyenler (hiçbiri yapılmadı). Her izin için iki durum
denenmeli: izin **verilmeden** (özellik ne diyor, nasıl izin verileceğini
söylüyor mu, başka hiçbir şey bozuluyor mu) ve izin **verildikten** sonra.

Müzik (Otomasyon: Music, Spotify):

- [ ] Sekme hiç açılmamışken Music'te bir parça başlatılıyor: kapalı ada
      kapağın yerinde nota ve üç çubuk gösteriyor; çubuklar parça
      çaldığı sürece hareket ediyor, duraklatınca gidiyor; **macOS hiçbir soru
      sormuyor**.
- [ ] Sekmeyi açmak soru çıkarmıyor; "Allow…"a basınca macOS Otomasyon
      sorusunu soruyor (yalnızca o çalar için). "Hayır": sekme başlığı ve sanatçıyı gösteriyor,
      nasıl izin verileceğini söylüyor, "Open System Settings…" doğru sayfayı
      açıyor; düğmeler ekranda hiçbir şeyi değiştirmiyor.
- [ ] "Evet"ten sonra: kapak, parçadaki yer ve ses geliyor; çal/duraklat,
      önceki, sonraki, ilerleme çizgisini sürükleme ve çaların sesi çalışıyor;
      süre geri geri gitmiyor.
- [ ] Aynısı Spotify ile; kapak Spotify'ın sunucusundan geliyor. (Kapak, süre
      ve düğmeler denendi, 17 Aralık 2026; kalan: ilerleme çizgisini sürükleme
      ve çaların sesi.)
- [ ] İkisi birden çalarken `[music] player` ayarı hangisinin gösterildiğini
      belirliyor.
- [ ] Çalar kapalıyken sekme onu **başlatmıyor**; çalar kapatılınca kapalı ada
      saate dönüyor.
- [ ] `[music] lyrics = true`: söylenen satır ve altındaki görünüyor; sözü
      olmayan parçada "No lyrics for this track"; ayar kapalıyken LRCLIB'e
      istek çıkmıyor.
- [ ] `[island] music_title` ve `music_line` kapalı adanın boyutunu
      değiştiriyor; çentiksiz ekranda başlık hapın içinde.
- [ ] Tarayıcıda çalan bir şey sekmede görünmüyor (beklenen).

Hızlı Kontroller:

- [ ] Ses çizgisi, sessiz düğmesi ve yüzde gerçek sesi izliyor; çıkış
      listesinden bir çıkışa tıklamak kullanılan çıkışı değiştiriyor; kendi
      düzeyi olmayan bir çıkışta "Not adjustable on this output".
- [ ] Mikrofon kutucuğu mikrofonu sessize alıyor ve geri açıyor.
- [ ] Wi-Fi (Konum): izin yokken liste "macOS adları söylemiyor" diyor,
      "Allow…" macOS'in Konum sorusunu çıkarıyor; izinden sonra menzildeki
      ağlar geliyor, bağlı olan başta; 8 saniyede bir yenileniyor; üstteki
      anahtar Wi-Fi'yi gerçekten kapatıp açıyor; "More Wi-Fi settings" doğru
      sayfayı açıyor.
- [ ] Bluetooth: kutucuğa basana kadar (yeniden derlemeden sonraki ilk açılışta
      da) macOS Bluetooth sorusu çıkmıyor;
      basınca (soruyorsa) soruyor; eşleşmiş aygıtlar listeleniyor; "Connect"
      ve "Disconnect" çalışıyor, kapalı ya da uzaktaki aygıtta sekme söylüyor;
      Bluetooth kapalıyken liste bunu söylüyor.
- [ ] Karanlık mod (Otomasyon: System Events): ilk basışta macOS soruyor;
      "hayır"da sekme söylüyor ve kutucuk değişmiyor; "evet"te Mac gerçekten
      koyu/açık oluyor ve kutucuk izliyor.
- [ ] Night Shift, Focus, Display ve Battery kutucukları doğru Sistem Ayarları
      sayfasını açıyor (macOS 12 ve öncesinde de).
- [ ] Pilsiz bir Mac'te pil kutucuğu "Power / No battery" diyor.

Mac'ten gelen pop-up'lar ve ses tuşları (Erişilebilirlik):

- [ ] İzin **yokken** ses tuşuna basınca macOS'in kendi göstergesi çıkıyor ve
      ada da düzeyi gösteriyor; Condu hiçbir soru çıkarmıyor.
- [ ] Condu, Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik'e
      eklendikten sonra (sayfa Ayarlar'daki düğmeyle açıldıysa birkaç saniye içinde, değilse yeniden başlatınca): ses tuşlarına Condu yanıt veriyor,
      macOS'in göstergesi **çıkmıyor**; bir basış 1/16, ⇧⌥ ile 1/64; sessizken
      "yukarı" sesi açıyor; sessiz tuşu çalışıyor.
- [ ] Parlaklık, klavye ışığı ve çal/duraklat tuşları eskisi gibi çalışıyor
      (Condu onları almıyor).
- [ ] Caps Lock açılıp kapanınca tek sözcüklük pop-up; yazı yazarken hiçbir
      gecikme ya da kayıp tuş yok.
- [ ] `[popups] take_volume_keys = false`: tuşlar yine macOS'in; `volume =
      false` ve `caps_lock = false`: Condu hiçbir tuşu dinlemiyor.
- [ ] Kendi düzeyi olmayan bir çıkışta (bazı ekran hoparlörleri) tuşlar
      macOS'e bırakılıyor.
- [ ] Şarj aleti takılıp çıkarılınca, mikrofon sessize alınınca pop-up;
      `[popups] wifi = true` iken ağa katılınca ve ayrılınca; Bluetooth
      listesi kullanıldıktan sonra bir aygıt bağlanınca.
- [ ] Uygulama yeniden derlendikten sonra Erişilebilirlik izni duruyor mu.

Görev Yöneticisi:

- [ ] Dört grafik ve liste Etkinlik İzleyici ile aşağı yukarı örtüşüyor; bir
      tarayıcı ve yardımcıları tek satır.
- [ ] Sekme kapalıyken ölçüm yok (Etkinlik İzleyici'de Condu'nun işlemci payı
      düşüyor).
- [ ] Kaydedilmemiş belgesi olan bir uygulamada × → "End": uygulama kaydetmeyi
      soruyor, zorlanmıyor; 3 saniye sonra "Force end" çıkıyor ve ancak
      basılınca zorluyor; "Cancel" her adımda vazgeçiyor.
- [ ] Finder, Dock, Condu ve çıplak programlarda × yok.

Ekran süresi:

- [ ] Uygulamalar arasında geçince süreler doğru uygulamaya yazılıyor; ekran
      kapanınca, Mac uyuyunca ve 2 dakika dokunulmayınca sayım duruyor; video
      oynarken sürüyor.
- [ ] `screentime.json` içinde yalnızca uygulama adları, uygulama yolları ve
      milisaniyeler var; pencere başlığı yok.
- [ ] 7 günlük çubuklar ve bir güne tıklama; çöp kutusu ikinci tıklamada her
      şeyi unutuyor; sekme Ayarlar'da kapatılınca sayım duruyor.

Bildirimler (Tam Disk Erişimi):

- [ ] Yeni kurulumda sekme "Show your Mac's notifications here?" diyor ve
      **hiçbir şey okunmuyor**, macOS hiçbir şey sormuyor.
- [ ] "Switch on"dan sonra, izin yokken: sekme Tam Disk Erişimi gerektiğini
      söylüyor, düğme doğru sayfayı açıyor; Condu'nun kendi hatırlatıcıları
      yine listeleniyor.
- [ ] İzin verildikten sonra **bu macOS'te** (26) liste geliyor mu, yoksa
      "This macOS keeps its notifications in a way Condu can't read" mı
      diyor. Sonuç, macOS sürümüyle birlikte buraya yazılmalı.
- [ ] Geliyorsa: uygulamaya göre gruplu, en yeni önce, doğru simgelerle; yeni
      bir bildirim ada kapalıyken bir kez pop-up oluyor ve sayaç artıyor;
      sessize alınan uygulamanınki olmuyor.
- [ ] × ve "Clear all" yalnızca Condu'nun listesini kısaltıyor; macOS'in
      Bildirim Merkezi **değişmiyor**.
- [ ] Veri klasöründe bildirimlere dair hiçbir dosya yok; `CONDU_LOG=1`
      çıktısında bildirim metni yok.
- [ ] Okuma sırasında merkezin klasöründe (`db`, `db-wal`, `db-shm`) Condu
      kaynaklı bir değişiklik oluyor mu (salt-okunur açılış yine de `-shm`
      dosyasını kullanabilir; gözlenmedi).

Faz 5 için bekleyenler (hiçbiri yapılmadı). Ekran Kaydı için üç durum denenmeli:
izin **hiç sorulmamışken**, **reddedilmişken** ve **verilmişken**. Her birinde
sekme ne diyor ve başka bir şey bozuluyor mu? Condu'yu her yeniden
derlemeden sonra izin yeniden verilmesi gerekebilir.

Ekran görüntüsü (Ekran Kaydı):

- [ ] İzin **hiç sorulmamışken** Araçlar sekmesini açmak macOS'in hiçbir
      sorusunu çıkarmıyor (ada son kullanılan sekmede açılır; sekme Araçlar
      olsa bile).
- [ ] **Area** ya da **Screen**'e basınca macOS'in Ekran Kaydı sorusu çıkıyor;
      "Hayır"da sekme "Allow Condu to record the screen in System Settings, then
      restart Condu." diyor, "Open System Settings…" Gizlilik ve Güvenlik →
      Ekran Kaydı sayfasını açıyor, hiçbir resim alınmıyor.
- [ ] Ekran görüntüsü tuşuna (⌃⇧4) basılınca aynı soru; ada kapalıyken de
      adanın Araçlar sekmesinde açılıp notu göstermesi.
- [ ] İzin verilip Condu yeniden başlatıldıktan sonra: **Area** macOS'in kendi
      seçicisini açıyor (sürükleyerek alan; Boşluk ile pencere; Esc ile vazgeçince
      hiçbir şey söylenmiyor ve hiçbir dosya yok); 0,4 saniye ada resme
      girmeden kapanıyor; **başka uygulamaların pencereleri resimde görünüyor**
      (yalnızca masaüstü resmi ve Condu değil).
- [ ] **Screen** adanın bulunduğu ekranı alıyor; birden çok ekranla doğru
      ekran, ve imleci izleyen ayarla ada başka ekrana geçince o ekran.
- [ ] Resim `~/Pictures/Screenshots` içine "Screenshot 2026-… at …png" adıyla
      giriyor; aynı saniyede ikinci resim " 2" alıyor; panoya da kopyalanıyor
      (`copy = true`) ve Pano sekmesinde görünüyor; `copy = false` ve `sound =
      false` ile ikisi de olmuyor; `folder` ayarı başka bir klasörü
      kullanıyor.
- [ ] Sekmedeki son iki küçük resim doğru; tıklamak Önizleme'de açıyor;
      sürüklemek başka bir uygulamaya bırakıyor.
- [ ] Başka bir uygulamadayken ⌃⇧4: seçici açılıyor; başka bir uygulama bu
      bileşimi tutuyorsa ada bunu bir kez söylüyor. Araçlar sekmesi Ayarlar'da
      kapatılınca tuş kayıtlı değil.
- [ ] Ekran Kaydı izni sonradan geri alınınca bir sonraki basışta sekme yine
      izni söylüyor; Condu hiçbir şey hatırlamadan yeniden bakıyor.

Dönüştürücü:

- [ ] Finder'dan Araçlar sekmesi önde iken adaya bir resim bırakmak "Make
      it…" biçimlerini gösteriyor; başka bir sekme önde iken aynı bırakma Dosya
      rafına gidiyor.
- [ ] **Choose files** macOS'in dosya penceresini açıyor; seçilenler
      alınıyor.
- [ ] Her tür için bir gerçek dosya: bir kameranın HEIC'i (PNG, JPG, PDF);
      birkaç JPG tek PDF; uzun bir film (MP4, MP4 720p, M4A; iptal edilebilir
      ve iptalde yarım dosya kalmıyor); bir MP3 ve bir FLAC (M4A, WAV; **MP3
      soluk ve basılamıyor**); Word'den gelen bir `.docx` ve bir eski `.doc`
      (PDF, Metin, RTF); çok sayfalı büyük bir PDF (Metin, JPG sayfaları
      klasörü, parolalı bir PDF'te söylenen neden).
- [ ] Sonuç asıl dosyanın yanında, adı boş: ikinci dönüştürmede "… 2";
      asıl dosya bayt bayt aynı; **Show it** Finder'da seçili gösteriyor.
- [ ] Masaüstü, Belgeler ya da İndirilenler'deki bir dosyanın yanına sonuç
      konurken macOS bir klasör sorusu sorarsa ne diyor; "Hayır"da sekme
      "Choose a folder…" sunuyor ve seçilen klasör çalışıyor. Salt-okunur bir
      klasör ve çıkarılabilir bir sürücü için de.
- [ ] Sistem klasörleri ve Kitaplık seçilince reddediliyor.
- [ ] HEIC yazamayan bir Mac'te HEIC çipi basılınca sekme bir neden söylüyor
      ("This file can't be made into that format") ve hiçbir şey bırakmıyor.
- [ ] LibreOffice **kurulu değilken** bir `.xlsx` ya da `.pptx`: kutucuk "Needs
      LibreOffice (free)" diyor ve çip libreoffice.org'un indirme sayfasını
      **tarayıcıda** açıyor; Condu internete kendisi bir şey sormuyor.
- [ ] LibreOffice `/Applications` içinde **kuruluyken** (sekme açılırken ya da
      dosya gelirken bakılır; kurulumdan sonra yeniden başlatma gerekmez): bir
      `.xlsx` PDF ve CSV (her sayfa için bir dosya, bir klasörde), bir `.pptx`
      PDF ve JPG sayfaları, bir PDF Word; iş sırasında kullanıcının açık
      LibreOffice'i etkilenmiyor ve kendi ayarlarına dokunulmuyor; 120 saniyeyi
      aşan iş "LibreOffice took too long" diyor; iptal LibreOffice'i bitiriyor.
- [ ] Çalışan bir iş sırasında ada kapatılıp açılıyor: iş sürüyor, bitince
      pop-up söylüyor; uygulama kapatılırken iş duruyor ve geçici iş klasörü
      kalmıyor.
- [ ] Çıkış bir işi ortada bıraktıktan sonraki ilk Araçlar sekmesi açılışında
      bir günden eski iş klasörü siliniyor (daha yenisi silinmiyor).
- [ ] Araçlar sekmesi kapalıyken Etkinlik İzleyici'de Condu'nun çocuk süreci
      yok; açıkken de bir şey çalıştırmadıkça yok.
