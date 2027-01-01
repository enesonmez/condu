# Test planı

Bu belge Condu'nun nasıl sınandığını, hangi testlerin neyi sınadığını ve neyin
testle **sınanamadığını** anlatır. Bugünkü test sayısı ve uygulamanın boyutu
[STATUS.md](STATUS.md) içinde, her fazın kapısında ölçülen sayılar
[CHANGELOG](../CHANGELOG.md) içindedir. Bir testin nasıl yazıldığı, sahte
parçalar ve hiçbir testin yapamayacağı şeyler
[.claude/rules/tests.md](../.claude/rules/tests.md) içindedir (İngilizce).

## 1. Düzeyler

| Düzey | Hedef | Komut | Ne sınar |
|---|---|---|---|
| Birim | `Tests/ConduCoreTests` | `make test` | Saf mantık, ekran olmadan (dosyalar bölüm 2'de) |
| Çizim | `Tests/ConduKitTests` | `make test`, `make shots` | Sekmeler ve ada, pencere açmadan görsele çizilir; davranış sahte ev sahibiyle sınanır. Gerçek dönüştürücü ve gerçek `MacRunner` da buradadır (`ConvertTests`, `RunTests`) |
| Uçtan uca | `Tests/E2ETests` | `make e2e` | Paketlenmiş gerçek `Condu.app`, geçici veri klasörüyle başlatılır ve denetim soketiyle sürülür |
| Kapılar | `scripts/check-*` | `make gates` | Boyut, uyumluluk, yasaklı API, belgeler, dil dosyaları |
| Gerçek girdi | elle | (aşağıda) | Faz sonlarında gerçek fare ve klavyeyle kullanım |

## 2. Birim testleri

Bir testin neyi sınadığını adı söyler (`aPictureIsDrawnInItsColours`); burada
yinelenmez. Bugün olan dosyalar:

| Dosya | Konu |
|---|---|
| `PlacementTests.swift` | Çentikli, çentiksiz ve harici ekranlar için sabit verilerle yerleşim; menü çubuğuna yer açma; görünürlük kuralları; yay ve kaydırma |
| `TabRowTests.swift` | Sekmelerin çentiğin iki yanındaki ya da tek sıradaki yeri |
| `ConfigTests.swift` | TOML alt kümesi, varsayılanlar, hata raporu, tek anahtar düzenleme |
| `FileGateTests.swift` | İzin verilen ve reddedilen yollar, `Kept` ve `.bad` dosyası, çeviri dosyaları, veri klasörünün yeri; Faz 5 ile sonuç teslimi (`deliver`) |
| `FullDiskTests.swift` | Dolu bir diskte kaydetme: başarısız olduğunu söyler, eski dosya bayt bayt aynı kalır. Disk, testin kendi yaptığı 4 MB'lik bir disk görüntüsüdür; `hdiutil` yapamıyorsa "skipped" |
| `ShellLogicTests.swift` | Pop-up kuyruğu, başlatma seçenekleri, Ayarlar modeli |
| `CalendarTests.swift` | Gün ve ay hesabı, `WallClock`, hatırlatıcı cümleleri, hatırlatıcı listesi, yaz saati geçişini aşan hatırlatıcı (`ReminderClockChangeTests`), not ve görev kuralları |
| `SearchClipTests.swift` | Hesap, arama sıralaması ve son açılanlar, raf, pano deposu, sayaç |
| `FeedsTests.swift` | Tekrar kuralları (`RepeatRuleTests`), saat dilimi adları (`ZonesTests`), takvim dosyası okuma (`ICSTests`), takip edilen takvimlerin kuralları (`FeedsTests`) |
| `NetLogicTests.swift` | Ağ kuralları (`NetRulesTests`), hava durumu (`WeatherTests`), duvar kağıdı kaynakları (`WallSourcesTests`), masaüstü ve saklama kuralları (`WallDeskTests`), resimden renk (`WallColoursTests`), şarkı sözleri (`LyricsTests`) |
| `SystemTabsTests.swift` | Ekran süresi (`ScreenLogTests`), görev yöneticisi (`TaskLogicTests`), bildirimler (`NoticesTests`), müzik (`MusicLogicTests`), Hızlı Kontroller ve pop-up'lar (`ControlsLogicTests`) |
| `ToolsLogicTests.swift` | Faz 5: dosya türleri ve ayrımı (`ToolsKindTests`), sunulan biçimler (`ToolsOffersTests`), sekmenin sözleri (`ToolsWordsTests`), ekran görüntüsü adı ve klasörü (`ToolsScreenshotTests`), dönüştürücünün durumu (`ConvertWorkTests`) |
| `ConvertRulesTests.swift` | Faz 5: küçük filmin boyutu ve bit hızı, PDF sayfasının ve resmin boyutu, çok parçalı sonucun adları, tablo adı, her nedenin ayrı bir cümle olması |
| `UpdateTests.swift` | Faz 6: güncelleme beslemesinin dosyası (`UpdateFeedTests`), hangi sürümün daha yeni olduğu (`VersionTests`), yeniliklerin kime ve kaç kez söylendiği (`NewsTests`) |

Tekrar kuralları (RRULE) üç yoldan sınandı:

- RFC 5545'in kendi verdiği örneklerden 16'sı, standardın saydığı günlerle.
- Kaynak projenin testlerindeki durumlar.
- Uydurma 4000 kural, ikinci ve yavaş bir hesapla karşılaştırıldı: o hesap
  Mac'in kendi takvimine (Foundation) her günü tek tek sorar. Kaynak proje
  aynı karşılaştırmayı bir dış kitaplıkla yapar; Condu'da dış kitaplık yoktur.

Kaynak projeden taşınan mantığın testleri de taşındı: hatırlatıcı cümleleri ve
hesap Faz 2'de, takvim dosyası ve tekrar kuralları Faz 3'te.

## 3. Çizim testleri

Her sekme bütün durumlarıyla çizilir (örneğin Pano: kapalı, boş, dolu; sayaç:
duruyor, çalışıyor, duraklatılmış, bitmiş; kapalı adada çentikli ve çentiksiz).
Sekmelerin çoğu açık temada da çizilir. Davranış da bu düzeyde sınanır,
`FakeHost` ve betikli bağdaştırıcılarla.

Faz 6'dan beri çizilen her durum ve gösterilen her pop-up, testin kendisinde
bir satır gerekmeden, on bir dilin her birinde de çizilir (`Languages.fits`,
`Languages.swift`): en dar genişlikte, çünkü sığmayan orada sığmaz. İngilizcede
bütün görünen hiçbir metin öbür dilde "…" ile bitemez ve hiçbir sözcük ikiye
bölünemez. Ayarlar penceresinin her sayfası da her dilde açılır
(`everyPageFitsInEveryLanguage`). Aynı koşuda sorulan her metnin bütün
dillerde satırı olduğuna bakılır. Bu resimler yazılmaz; bir dile bakmak için
`CONDU_LANG=de make shots`. Görülmeyenler: hiçbir testin ekrana getirmediği
metinler, İngilizcesi de kesilen uzun değerli metinler ve çevirinin doğru olup
olmadığı.

Bugün olanlar:

| Dosya | Takımlar |
|---|---|
| `Support.swift` | Testlerin ortak parçaları: `FakeHost`, `Draw` |
| `ShellShots.swift` | sekme satırı, yerleşik bütün temalar, pop-up'lar |
| `Scene.swift` | README resimlerinin arka planı: testin kendi çizdiği manzara, üstünde cam ada ve çentik (yalnızca `CONDU_SHOTS` varken) |
| `Tour.swift` | README'nin başındaki hareketli resim: ada açılıyor, altı sekme, kapanıyor (yalnızca `make pictures` ile) |
| `LocalTabsTests.swift` | Notlar, Todo, Takvim |
| `QuietTests.swift` | Boşuna yapılmaması gerekenler: kimse bakmıyorken süren zamanlayıcılar, gereksiz çizimler, iki kez sorulan sorular |
| `MoreTabsTests.swift` | Arama, AI, SVG görselleri, Raf, Pano, Widget'lar, Türkçe |
| `NetTabsTests.swift` | Takip edilen takvimler, hava durumu, Duvar Kağıtları, resim araçları |
| `SystemTabsTests.swift` | Faz 4'ün sekmeleri ve Mac'ten gelen pop-up'lar |
| `SettingsTests.swift` | Ayarlar penceresi: izinler için ne dediği, her sayfanın her dilde sığması; `config.toml`'un izlenmesi (`ConfigStoreTests`) |
| `KeysTests.swift` | Ses tuşlarının geldiği kapı (`MacKeys`), gerçek olay dinleyicisi olmadan: izin gidince kapı da gider |
| `Languages.swift` | Her metin her dilde: satırı var mı, sığıyor mu |
| `SealTests.swift` | Mühür: gerçek `KeychainSeal`, testin kendi Anahtar Zinciri dosyasıyla |
| `RunTests.swift` | Faz 5: süreç başlatan tek kapı (`MacRunner`, sistemin zararsız programlarıyla; `ScriptedRunner`) |
| `UpdaterTests.swift` | Faz 6: güncellemenin denetimleri ve yer değiştirme, uydurma küçük uygulamalar ve gerçek `ditto` ile; betiklerin imzasını uygulamanın kabul etmesi (testin kendi Anahtar Zinciri dosyasıyla) |
| `OwnPagesTests.swift` | Condu'nun kendi sayfaları: ilk açılışta sekme seçimi, yeni sürümün getirdikleri; adanın onları ne zaman gösterdiği |
| `CaptureTests.swift` | Faz 5: ekran görüntüsü aracı (`MacScreen` betikli bir `Runner` ile) ve betikli ekran (`ScriptedScreen`) |
| `ConvertTests.swift` | Faz 5: gerçek dönüştürücü (`MacConverter`), testin kendi yaptığı dosyalarla; LibreOffice'i oynayan bir taklitle |
| `ToolsTabTests.swift` | Faz 5: Araçlar sekmesi: görseller, ekran görüntüsü davranışı, dönüştürücü davranışı |
| `LiveTests.swift` | Ağ bağdaştırıcısı (her zaman koşar); istenince gerçek hizmetler, gerçek masaüstü, gerçek ses düzeyi ve gerçek ekran görüntüsü aracı |

### Gerçek Mac'i okuyan testler (her `make test` koşusunda)

Bu testler betikli bağdaştırıcı yerine gerçeğini kullanır. Hepsi **yalnızca
okur**, yalnızca sayılara ve aralıklara bakar, okuduğunu yazdırmaz ve
saklamaz; hiçbiri izin istemez ve kullanıcının hiçbir ayarını değiştirmez.

| Test | Gerçekten çalışan | Baktığı |
|---|---|---|
| `theRealMacCanBeMeasured` | `MacProcesses.sample(after:)` üç kez: ilki, 0,25 sn sonra onun ardından, bir de adları eski sayılan bir ölçümün ardından | ilk ölçüm uygulamaları macOS'e sordu; aynı uygulamalar çalışıyorsa ikincisi sormadı ve aynı adları taşıdı; üçüncüsü yeniden sordu (adların kendisine bakılmaz). Saat ilerledi, işlemci sayaçları arttı, bellek 1 GB'tan büyük ve kullanılan ≤ toplam, 10'dan çok süreç ve testin kendisi aralarında, paylar 0–100 arası. Var olmayan bir uygulama ve Finder "sonlandırılamaz" çıkar; hiçbir şey sonlandırılmaz |
| `theRealMacSaysWhatIsInFrontWithoutBeingAskedInALoop` | `MacUsage`'ın çağrıları | yalnızca yanıt verdikleri; ne yanıt verdikleri (öndeki uygulamanın adı) bakılmaz |
| `theRealSwitchesCanBeReadWithoutTouchingThem` | `MacAudio` (düzey, sessiz, mikrofon, çıkışlar, dinleyici ekle/çıkar), `MacPower`, `MacWifi` (`on`, `joined`, `name`), `MacWireless` (bak, dinleyici ekle/çıkar), `MacAppearance().dark`, `MacKeys().trusted` | düzey 0–1 arası, en çok bir varsayılan çıkış, yüzde 0–100; Erişilebilirlik verilmemişse tuş dinlemesinin **başlamadığı**; Wi-Fi kapalıyken bağlı, adı varken bağlı değil denmediği. IOBluetooth'a hiç dokunulmaz |
| `theCentresDatabaseIsReadWithoutBeingChanged` | `MacNotices`, ama **testin kendi oluşturduğu** bir veritabanına karşı | beklenen düzendeki kayıtlar okunur, sözcüksüz kayıtlar atılır, dosya okunduktan sonra bayt bayt aynıdır; olmayan dosya "erişim gerek", başka bir veritabanı "okunamıyor" der. Kullanıcının gerçek Bildirim Merkezi'ne bakılmaz |
| `whereThePermissionsStandIsFoundOutWithoutAsking` | `MacMusic().permission`, `MacBluetooth().permission` | çalışmayan çaların izni "bilinmiyor"dur ve yanıt beklemeden gelir: soru çıkmamıştır |
| `listeningToTheBatteryAgainAndAgainLeavesNothingBehind` | `MacPower` dinleyicisi, 50 kez ekle ve çıkar | macOS'te port birikmediği |
| `listeningAgainAfterAnotherDeviceDoesNotPileUp` | `MacAudio` dinleyicisi | aygıt değişince dinleyici birikmediği; değişiklik için yalnızca testin sürecinin gördüğü bir ses aygıtı yapılır ve silinir |

`LiveTests` içinde her koşuda çalışan üç test (Faz 3'ten): `URLNet` https dışında hiçbir
şeyi sormaz ve ana iş parçacığında istek yapmaz (teste hiçbir istek ağa
çıkmaz); şarkı sözleri parça başına bir kez sorulur (sahte ağla); gerçek
masaüstü ne gösterdiğini söyler (yalnızca okur, değiştirmez; okunan yol
hiçbir yere yazılmaz).

## 4. Uçtan uca testler

`make e2e` önce `make app` ile paketi derler, sonra her test için uygulamayı
şöyle başlatır:

```
Condu.app/Contents/MacOS/Condu --data-dir <geçici klasör> --e2e <unix soketi>
```

İnternetin, masaüstünün ve macOS'in yerinde taklitler durur; neyin gerçek kaldığı
[SECURITY.md](../SECURITY.md#in-tests) içindedir. Testler kendi çizdikleri resimleri
gerçekten dönüştürür.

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
   sekmesi kapalıyken "Manage…" bunu söyler. Orada verilen bir boyut adaya,
   kapatılan bir yardımcı AI sekmesine hemen yansır. Bir tuş basılarak değişir; bütün
   ayarlar geri alınınca notlar kalır. Dosyadaki
   `start_at_login` alınır, macOS'e bir şey bildirilmez (bildirilecek
   olanı uygulama kendinde tutar, test ona bakar).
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
19. Ada, penceresiyle aynı boyda kendi yüzeyine çizilir; kapanınca büyük yüzey
    bırakılır.
20. Ada açılırken sekme her karede yeniden çizilmez, saklanan resmi gösterilir.
21. `--e2e`, `--data-dir` olmadan ya da olağan veri klasörüyle verilince uygulama
    başlamaz.
22. Menü çubuğundaki simgelerin görülemediği yerde ada ince çizgi olarak durur; saat
    seçilmişse durmaz.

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
7. Yazılamayan not söylenir ve klasör yeniden yazılabilir olunca kaydedilir.
8. Kapalı ada sıradakine geri sayar.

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
8. Pano geçmişi kapatılıp açılabilir; çalışırken kapatılınca da hiçbir şey alınmaz.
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
   değil, tam ekran bitince. Sonradan bağlanan ekrandaki eski Condu resminin
   yerine de konur. Resim yoldayken kapatılırsa konmaz.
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
5. Görev Yöneticisi ilk ölçümünü ada açılıp yerine oturduktan sonra yapar.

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
8. Öndeki uygulama tam ekrana geçince açık ada kapanır ve sekmesi Mac'i
   dinlemeyi bırakır; ses tuşu yalnızca düzeyi gösterir.
9. Spotify'ın kapağı bir albümün parçaları için bir kez istenir, kapalı ada ince
   çizgiyken hiç istenmez.
10. Dinleme başladığında zaten çalan parça, bildirim gelmeden kapalı adada görünür;
    macOS'e soru çıkarılmaz.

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
   "Show it" Finder'da gösterilecek dosyayı söyler. Üç sayfalık bir tarama üç
   sayfasını da korur.
4. Salt-okunur bir klasördeki dosya için klasör seçtirilir ve sonuç seçilen
   klasörde çıkar (asıl klasörde hiçbir şey olmaz); macOS'in penceresinden
   seçilen dosyalar da aynı yoldan alınır.
5. Ekran görüntüsü klasörü Ayarlar'daki menüden seçilir; yazılamayacak bir klasör
   alınmaz ve ada bunu söyler.
6. Bütün bunlar boyunca hiçbir program başlatılmaz (`{"runner": true}`
   boş döner).

Güncelleme (`UpdateE2E.swift`): kurulu uygulama derlenenin testin klasöründeki
bir kopyasıdır.

1. İmzalı güncelleme bulunur; bildirimine tıklayınca neler getirdiği görünür, oradaki düğme kurar ve Condu aynı veriyle
   yeniden başlar; bakarken paket istenmez.
2. Başkasının imzaladığı güncellemenin paketi istenmez bile; uygulama aynı kalır.
3. 0.2.0'ın bıraktığı veriyle açılınca yenilikler bir kez söylenir, tıklayınca Ayarlar'ın
   "About Condu" sayfası açılır; yeniden başlayınca ve ilk kurulumda söylenmez.
4. Yeni bir sürüm kendiliğinden bir kez söylenir, düğmeyle sorulunca her zaman.
5. Condu'yu yeni kuran, sekmelerini seçene kadar karşılanır; eski bir Condu'nun başlattığı
   kopya yeni kurulmuş sayılmaz.

Bütün uygulama (`FenceE2E.swift`, `EnduranceE2E.swift`, `QuietE2E.swift`: boşta ve ekranlar uyurken uyanma sınırı, `KeptFilesE2E.swift`):

1. Yazma çiti: uygulama `sandbox-exec` altında bütün sekmelerden ve Ayarlar
   sayfalarından geçer, yazar, kopyalar, dönüştürür, ekran görüntüsü alır ve
   yeniden başlar; çitin dışına tek bir yazma onu öldürürdü. İkinci test çitin
   gerçekten tuttuğunu gösterir. Çitin neye izin verdiği
   [SECURITY.md](../SECURITY.md) içinde, "Layer 3" altındadır. `sandbox-exec`
   yoksa ya da çalışmıyorsa ikisi de "skipped" olur.
2. Dayanıklılık, yaklaşık 90 tur: ada açılır, kapanır, sekmeler gezilir, yazılır,
   kopyalanır, pop-up çıkar. Sonunda uygulama yanıt verir, veri klasöründe
   beklenmeyen dosya ya da `.bad` yoktur ve bellek 4 MB'den çok büyümemiştir.
3. 0.1.0'ın yazdığı veri klasörüyle başlatma: her sekmede her şey yerindedir,
   mühürlü olanlar açılır, yeniden başlatmadan sonra da; hiçbir dosya `.bad`
   olmaz.

### Planlanan senaryolar

Yok: Faz 6'nın planladığı senaryoların hepsi yukarıdadır.

## 5. Kapılar

| Betik | Sınadığı |
|---|---|
| `scripts/check-size.sh` | Paket ≤ 10 240 KB; hem dosya boyutları toplamı hem diskte kapladığı yer |
| `scripts/check-compat.sh` | `minos 12.0`, yalnızca arm64, private framework bağlantısı yok; `Info.plist`teki her izin cümlesinin imzada yetkisi var |
| `scripts/check-forbidden.sh` | Kaynakta ve ikilide yasaklı çağrı yok; neye baktığı [SECURITY.md](../SECURITY.md) içinde |
| `scripts/check-docs.py` | Belgelerde kırık bağlantı yok, test sayısı ve boyut yalnızca kendi yerinde, `CLAUDE.md` kısa, `.claude/rules/` dosyaları var olan dosyalara bakıyor |
| `scripts/check-lang.py` | On bir dil dosyasının satırları aynı, koddaki her metnin satırı var, kullanılmayan satır yok, her `{}` bir kez geçiyor, Latin harfli olmayan dillerde İngilizce kalmış satır yok |

`scripts/package.sh` ilk üçünü dağıtılacak uygulamaya da uygular.
`scripts/measure.sh` (`make measure`) kapı değildir: bellek ve işlemciyi ölçer,
hiçbir sayıda düşmez; sonuçları [footprint.md](footprint.md) içindedir.

## 6. Canlı testler

Sahte bir sunucu, gerçek hizmetin bugün nasıl yanıt verdiğini bilemez; bunu
yalnızca gerçeğine sormak gösterir. Aşağıdaki testler kendiliğinden koşmaz,
olağan koşularda "atlandı" görünür. Son sütun, bir test yeniden koşulunca
güncellenir:

| Nasıl açılır | Test | En son elle koşulduğu gün |
|---|---|---|
| `CONDU_LIVE_NET=1 make test` | `LiveNet` takımı, 4 test: gerçek hizmetlere yalnızca "London" ve uydurma bir yer adı, tek bir tanınmış şarkı ve herkese açık bir tatil takvimi sorulur | 19 Aralık 2026, geçti |
| `CONDU_LIVE_NET=1 make e2e` | `theRealServicesAnswerTheRealApp`: gerçek uygulama gerçek hizmetlere sorar, yer yine "London" | 19 Aralık 2026, geçti |
| `CONDU_LIVE_DESKTOP=1 make test` | `aPictureGoesUpAndTheUsersOwnComesBack`: gerçek masaüstüne bir resim koyar ve kullanıcınınkini geri koyar | 17 Aralık 2026, geçti |
| `CONDU_LIVE_AUDIO=1 make test` | `theRealVolumeFollowsAndComesBack`: gerçek ses düzeyini bir tuş adımının çeyreği kadar (1/64) oynatır ve geri koyar; sessize ve kullanılan çıkışa dokunmaz | 19 Aralık 2026, geçti |
| `CONDU_LIVE_SCREEN=1 make test` | `theRealToolWritesAPicture`: gerçek `MacRunner` ile gerçek `screencapture`, ekranın sol üst köşesinde 8 × 8 nokta; resim silinir. İzne bakmaz ve istemez, test koşucusunun izniyle çalışır | 19 Aralık 2026, geçti |

Olağan koşularda bir test daha atlanır: `theFeedJustMadeIsOneThisConduTakes`. Onu
`scripts/package.sh`, imzalı bir besleme yazdığında yeni yaptığı paketle koşar.

## 7. İzin gerektiren testler

Uygulamanın kullanabildiği izinler [SECURITY.md](../SECURITY.md#macos-permissions)
içindedir. İzni test kendisi veremez ve vermeye çalışmaz; izni olmayan bir testin
nasıl raporlandığı [.claude/rules/tests.md](../.claude/rules/tests.md) içindedir.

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
  verisini okur (bildirimler, çalan parça, ağ adları); bunu hiçbir test yapamaz.

Gerçeğine karşı denemenin yolu bölüm 9'daki elle denetim listesidir. İzin
verilmiş bir Mac'te koşacak "izin bekliyor" raporlu canlı testler yazılmadı;
yazılırsa `CONDU_LIVE_…` biçiminde, istenince koşan testler olarak eklenir.

## 8. Testlerin gösteremediği

Gerçeğine karşı neyin denenip neyin denenmediği tek yerde,
[STATUS.md](STATUS.md) içindeki "Not proven yet" listesindedir. Burada
yalnızca testlerin kendi boşlukları durur:

- **macOS 12–15 ve başka Mac'ler.** Uyum dolaylı sağlanır: derleyici 12.0
  hedefiyle `#available` olmadan yeni API kullanımını reddeder,
  `check-compat.sh` ikilinin `minos` değerini ve bağlantılarını denetler,
  yerleşim sabit verilerle sınanır. Bu, uygulamanın orada doğru *davrandığını*
  göstermez.
- **Gerçek fare ve klavye.** Komutlar tıklamanın ve klavyenin geçtiği aynı koddan
  geçer, ama soket şunları gerçekten yapamaz: başka bir uygulamaya sürükleyip
  bırakmak (AppKit sürükleme oturumu), Finder'dan adaya dosya sürüklemek (`drop`
  komutu yolları doğrudan verir) ve genel kısayola basmak (test kopyası onu
  kaydetmez). Yalnızca bir çizim testi gerçekten bir kısayol kaydeder: kimsenin
  kullanmadığı ⌃⌥⇧⌘F12'yi, başka bir programa da verilmediğini görmek için.
  Tuşa basılmaz.
- **Gerçek dosya araması.** Soru kurulur ama `NSMetadataQuery` hiçbir testte
  başlatılmaz; bilerek, kullanıcının dosya adları okunmasın diye.
- Gerçek sürücü çıkarma ve gerçek ses çalma (sahte kaynak; ses yalnızca
  kaydedilir).
- Otomatik başlatma (`SMAppService`, eski sürümlerde LaunchAgent).
- macOS'in emoji penceresi: testte açıkmış gibi sayılır.
- macOS'in hiçbir izin sorusu testte çıkmaz; klasör izni soruları da.
- Şarkı sözleri derlenmiş uygulamada uçtan uca sürülmez: istenmeleri ve söylenen
  satırın gösterilmesi birim ve çizim düzeyinde, sahte ağla sınanır.
- Gerçek Bildirim Merkezi veritabanı: test kendi kurduğu, eski sürümlerden
  bilinen düzendeki bir veritabanını okur.
- LibreOffice: yalnızca Condu'nun tarafı, onu oynayan bir taklitle (bağımsız
  değişkenler, kopya, ayar klasörü, süre sınırı, durdurma, çıkanı alma, teslim).
- Dönüştürücü yalnızca testlerin kendi yaptığı küçük dosyalarla sınanır.

## 9. Elle denetim listeleri

İşaretli maddeler 19 Aralık 2026'dan beri tek bir Mac'te geçti: MacBook Air M2,
macOS 26.3.1, 28 Aralık 2026'dan beri 27.3.1. Nasıl denendikleri ve bu sırada bulunan hatalar
[CHANGELOG](../CHANGELOG.md) içindedir; burada yalnızca **denenmeyen** yanları
yazar. Başka bir Mac'te denenen maddeye o Mac ve macOS sürümü eklenir. macOS
27'de ikinci bir kişi (24 Aralık 2026'da bildirildi) bütün testleri (birim, çizim, uçtan uca)
koştu ve Condu'yu elle kullandı; sorun bildirmedi. Hangi maddeleri denediği
yazılmadığı için maddelere eklenmedi. İşaretsiz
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
      süresi dolan sayaç uyanınca bitmiş görünüyor ve söylüyor.
- [x] `GN-4` Uzun süre açık kalma: en az sekiz saat, arada ses aygıtı birkaç kez
      değişerek ve Mac bir kez uyuyarak. Ada takılmıyor; bellek ve işlemci
      baştakiyle aynı düzeyde (sayılar [footprint.md](footprint.md)'ye yazılır).
      **Denenmeyen:** Mac hiç uyumadan sekiz saat.
- [x] `GN-5` "Hareketi azalt", "Saydamlığı azalt" ve "Kontrastı artır" açıkken ada
      okunuyor ve bozulmuyor.
- [ ] `GN-6` VoiceOver açıkken sekmeler ve düğmeler okunuyor ve basılabiliyor.
      **Bugün geçmez:** ada erişilebilirlik bilgisi vermiyor; önce yazılmalı.
- [x] `GN-7` İnternetten inmiş gibi açma (karantina işaretli `.zip` ve `.dmg`): macOS
      ne diyor, kullanıcı nasıl açıyor. Paketleri `make package` yapar (`dist/`).
      **Denenmeyen:** `.zip`.
- [x] `GN-8` Yükseltme: önceki sürümün üzerine yenisi konunca notlar, görevler,
      hatırlatıcılar, pano, raf, ayarlar ve ekran süresi yerinde; takvimler
      "Unlock…" istemeden geliyor. (0.1.0'dan 0.2.0'a, macOS 27.3.1.)
      **Denenmeyen:** pano, raf ve ekran süresi tek tek karşılaştırılmadı.
- [ ] `GN-9` Kaldırma: PRIVACY'deki adımlardan sonra Giriş Öğeleri'nde, Anahtar
      Zinciri'nde ve `~/Library` altında Condu'dan bir şey kalmıyor.
- [x] `GN-10` Ayarlar'daki izin satırları: izin kapatılıp açılınca satır birkaç saniye
      içinde kendiliğinden değişiyor; düğmeler doğru sayfayı açıyor; İzinler
      sayfası Sistem Ayarları'ndakiyle örtüşüyor.
- [x] `GN-11` `config.toml` içinde `[general] start_at_login = true` yazıp
      kaydedince Condu, Sistem Ayarları → Giriş Öğeleri'nde görünüyor ve
      Ayarlar'daki anahtar açılıyor; `false` yazınca ikisi de geri dönüyor.
- [x] `GN-12` İki ekranla: Ayarlar, Genel, "Hangi ekran" "Aşağıda seçilen" yapılıp ikinci
      ekran seçilince ada oraya gidiyor ve orada kalıyor; ekran çıkarılınca ana
      ekrana geçiyor ve satır "Bağlı olmayan bir ekran" diyor, takılınca dönüyor.
      Aynısı ekran başka bir yuvaya takılınca ve Mac yeniden başlayınca da oluyor:
      ekran, macOS'in ona verdiği numarayla tutulur (`Screens.id`). Dönmezse ya da
      ada başka ekrana giderse numara değişmiştir; kalıcı ad
      `CGDisplayCreateUUIDFromDisplayID` ile alınır.
- [x] `GN-13` Ayarlar penceresinde soldaki listede seçili sayfanın adı okunuyor (açık ve
      koyu görünümde). Çizim testlerinin resimlerinde seçili satır siyah bir şerit
      olarak çıkıyor; bu, penceresiz çizimin kusuru.
- [x] `GN-14` Çentikli ekranda, Pencere öğeleri'ndeki zamanlayıcı bir saatten uzun
      kurulup başlatılınca kapalı adadaki kalan süre ("1:15:30") kesilmeden görünüyor.
- [x] `GN-15` "Oturum açınca başlat" açıkken Condu'nun o kopyası silinip başka bir
      klasördeki kopya bir kez açılınca, sonraki oturum açılışında bu kopya başlıyor
      ve Giriş Öğeleri'nde simgesi görünüyor.
- [x] `GN-16` Ada imleçle açılırken: sonunda yazılar yerinden ve kalınlığından
      oynamıyor, açılırken imlecin altındaki düğme yanıyor, Arama'da hemen
      yazılan harfler geliyor, Görev Yöneticisi açılır açılmaz doluyor.
- [x] `GN-17` Yerleşik Retina ekranda: ada açılıp kapanırken yanıp sönmüyor,
      Görev Yöneticisi'nin listesi kayarken titremiyor, kaydırma durunca liste
      yerinde kalıyor. (İlk denemede üçü de bozuktu; düzeltilince yeniden bakıldı.)

### macOS 12–15 (sanal makine ya da eski Mac, Apple Silicon)

Her sürüm için (12, 13, 14, 15):

- [ ] `OS-1` `Condu.app` açılıyor, çökmüyor; menü çubuğu simgesi görünüyor.
- [ ] `OS-2` Ada ekranın üst ortasında; üzerine gelince açılıyor, ayrılınca kapanıyor.
- [ ] `OS-3` 15 sekme simgesinin hepsi çiziliyor (SF Symbols yedekleri çalışıyor, boş
      kutu yok).
- [ ] `OS-4` Yerleşik 12 temanın hepsi okunur; bulanıklık görünüyor.
- [ ] `OS-5` Not yazılıyor, yeniden başlatmada duruyor.
- [ ] `OS-6` Hatırlatıcı zamanı gelince söyleniyor.
- [ ] `OS-7` AI sekmesindeki 14 logo çiziliyor (macOS 12'de sistemin SVG desteği
      yok; kendi okuyucumuz çalışmalı).
- [ ] `OS-8` Arama: uygulamalar, dosyalar ve Sistem Ayarları sayfaları bulunuyor; bir
      ayar sayfası doğru yeri açıyor (12 ve öncesinde eski adresler, 13 ve
      sonrasında yeniler).
- [ ] `OS-9` ⌥Space Arama'yı açıyor ve klavye alana geçiyor.
- [ ] `OS-10` Pano geçmişi kopyalananı alıyor; `YS-9` burada da geçiyor; sayaç kapalı adada sürüyor ve bitince
      ses çalıyor.
- [ ] `OS-11` Bir takvim bağlantısı yapıştırılıyor, etkinlikleri kendi gününde
      görünüyor; hava durumu bir yer yazılınca geliyor; Duvar Kağıtları
      sekmesinde kartlar çiziliyor ve bir resim masaüstüne konuyor.
- [ ] `OS-12` `config.toml` düzenlenince değişiklik uygulanıyor.
- [ ] `OS-13` Ayarlar penceresi açılıyor, bir ayar değişince dosyaya yazılıyor.
- [ ] `OS-14` Tam ekran bir uygulamada ada gizleniyor.
- [ ] `OS-15` Otomatik başlatma açılıp oturum yeniden açılınca uygulama başlıyor;
      kapatılınca başlamıyor (12'de LaunchAgent dosyası, 13+'ta Giriş Öğeleri).
- [ ] `OS-16` Veri klasöründe yalnızca beklenen dosyalar var.

### Çentiksiz Mac

Çentiksiz bir harici ekranda (1920×1080) denendi; çentiksiz bir Mac'in kendi
ekranında denenmedi.

- [x] `CZ-1` Ada menü çubuğunun hemen altında, ortada; menü çubuğu öğelerini örtmüyor.
- [x] `CZ-2` İnce, boşta ve açık durumların geçişleri düzgün.

### Dynamic Island'lı MacBook Pro

Çentik yerine Dynamic Island olan bir MacBook Pro'da Condu'yu kimse denemedi.
Kamerası ekranın kenarına değmiyor.

- [ ] `DI-1` Kapalı ada doğru yerde ve genişlikte; kamerayı ve macOS'in kendi adasını
      örtmüyor, onların altında kalmıyor.
- [ ] `DI-2` macOS'in kendi adası bir şey gösterirken Condu'nun adası açılıp kapanıyor;
      ikisi de okunuyor ve tıklanıyor.
- [ ] `DI-3` Uzun menülerde ve menü çubuğu simgeleri çoğalınca kapalı ada yer açıyor.

### Harici ekran

- [x] `HE-1` Yalnızca harici ekran bağlıyken ada o ekranda.
- [x] `HE-2` İki ekranla: `follow` kipinde ada imlecin olduğu ekrana geçiyor;
      `primary` kipinde ana ekranda kalıyor.
- [x] `HE-3` Ekran takılıp çıkarılınca ada kayboluyor ya da yanlış yerde kalmıyor.
- [x] `HE-4` Farklı ölçekli (Retina ve Retina olmayan) ekranlarda çizim net.

### Kod denetiminden sonra

Düzeltmelerin testte gerçeğine karşı denenemeyen yanları:

- [x] `KD-1` `follow` kipinde, Condu açıkken ikinci ekran takılınca ada imleci
      izliyor; iki ekran aynı boyuttaysa kapalı ada da geçiyor. **Denenmeyen:**
      ikinci yarısı (aynı boyutta iki ekran yok).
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
- [x] `KD-8` `config.toml` içinde bir tırnak silinip kaydediliyor: ayarlar olduğu
      gibi kalıyor, Ayarlar nedenini söylüyor, dosyaya dokunulmuyor;
      düzeltilince her şey sürüyor.
- [x] `KD-9` Büyük bir ekran görüntüsü kopyalanınca ada takılmıyor, resim listede
      sırasında duruyor.
- [x] `KD-10` Arama: "iş", "izin" ve tek sözcüklük bir dosya adı bulunuyor.

### Faz 6 öncesi gözden geçirmeden sonra

Düzeltmelerin testte gerçeğine karşı denenemeyen yanları:

- [x] `GD-1` Ada bir sekmede açıkken öndeki uygulama tam ekrana geçiyor: ada
      kapanıyor; ses tuşları yalnızca küçük ses düzeyini gösteriyor; tam
      ekrandan çıkınca ada kapalı olarak geri geliyor.
- [x] `GD-2` Finder'dan bir dosya adanın üstünden geçirilip başka bir pencereye
      götürülüyor: ada bir saniye içinde kapanıyor. Adanın üstündeyken Esc:
      açık kalıyor. Raf kapalı ve Müzik öndeyken: yeşil artı çıkmıyor.
- [x] `GD-3` Yapılacaklar'a ve Takvim'e yarım bir satır yazılıp başka bir
      uygulamaya tıklanıyor: ada yeniden açılınca yazı duruyor.
- [x] `GD-4` Mac bir gece uyuduktan sonra hava durumu taze; Wi-Fi kapalıyken
      "yanıt vermedi" diyor, dünün sayılarını göstermiyor.
- [x] `GD-5` Arama, altı ya da daha çok "son açılan" varken: ↓ ile hepsinden
      geçilirken seçili satır hep görünüyor.
- [x] `GD-6` Bir şarkı çalarken ve son sekme Müzik iken ada takılmadan
      açılıyor, kapak yarım saniye içinde geliyor; oynatıcı kapatılıp yeniden
      açıldıktan sonra da.
- [x] `GD-7` `config.toml`'da Arama'ya `ctrl+shift+4` veriliyor (reddedilir), sonra ekran
      görüntüsüne `ctrl+shift+5`: ⌃⇧4 yeniden başlatmadan Arama'yı açıyor.
      İki tuş `config.toml`'da tek kayıtta yer değiştiriyor: ikisi de çalışıyor.
- [ ] `GD-8` Ağ paylaşımındaki bir dosya rafa konuyor, ağ kesiliyor: ada hemen
      açılıyor, dosya düz simgeyle rafta duruyor.
- [x] `GD-9` Ayarlar, Sekmeler, Takvim, "Yönet…", sonra adaya dokunmadan Ayarlar'a
      tıklanıyor: ada kapanıyor.
- [x] `GD-10` Hızlı Kontroller'de ses sürgüsü, Bluetooth kulaklıkta da, akıcı
      izleniyor. Ada duraklatılmışken Ayarlar'dan Bluetooth izni veriliyor:
      macOS soruyor, sonra bağlanan kulaklığın adı pop-up'ta.
- [x] `GD-11` Bir hesap tablosuna `ln -s` ile bağlantı yapılıp Araçlar'a
      bırakılıyor, PDF seçiliyor: PDF bağlantının yanında, asıl dosya değişmemiş.

### 26 Aralık incelemesinden sonra

Testte imlecin yeri, klavye, ağ ve disk taklittir; burada gerçekleriyle:

- [x] `IN-1` İmleç ekranın üst ortasında, adanın hemen altındaki bir pencerenin
      üstünde kıpırdamadan dururken bir hatırlatıcı geliyor: pop-up görünüp
      gidiyor, ada açılmıyor. İmleç pop-up'ın üstünde kıpırdatılınca açılıyor.
- [x] `IN-7` Ada kapanır kapanmaz imleç, adanın az önce açıkken kapladığı boş yere
      götürülüyor: ada yeniden açılmıyor. Küçük adanın üstüne götürülünce açılıyor.
- [x] `IN-2` Çok sayfalı bir TIFF tarama PDF'e çevriliyor: bütün sayfalar orada.
- [x] `IN-3` Birkaç megabaytlık bir metin dosyası PDF'e saniyeler içinde
      çevriliyor ve son satırı PDF'te.
- [x] `IN-4` "Her gün yeni" açılıp resim daha inerken (hemen ardından) kapatılıyor:
      duvar kağıdı değişmiyor. Resim konduktan sonra kapatmak onu geri almaz; eski
      resme "Yours" döndürür.
- [ ] `IN-9` Günün ilk açılışında bir duvar kağıdına tıklanınca "Changing…" bütün
      kartların gelmesini beklemiyor.
- [x] `IN-5` Takip edilen bir takvim varken sistemin saat dilimi değiştiriliyor:
      etkinlikler birkaç saniye içinde yeni saatte.
- [x] `IN-6` Bir metin genişletici Yapılacaklar'a "süt al" ve Return'ü tek
      seferde yazıyor: görev bir kez ekleniyor, alan boşalıyor.
- [x] `IN-8` İki ekranla: imleç öbür ekranın üst ortasında beklerken oraya gelen
      ada kendiliğinden açılıyor.

### Menü çubuğuna yer açma

- [x] `MC-1` Menüsü uzun bir uygulama öndeyken (Chrome, Xcode) saatli kapalı ada
      çentiğe iniyor, menülerin hepsi görünüyor ve tıklanıyor; kısa menülü bir
      uygulamaya geçince saat geri geliyor. Erişilebilirlik izniyle.
- [x] `MC-2` Erişilebilirlik izni yokken uzun menüler örtülüyor, ama menü çubuğu
      simgeleri sağ kulağa kadar uzanınca ada yine çentiğe iniyor. (macOS 26.)
- [x] `MC-5` macOS 27, izinle: simgeler ya da mavi hap adaya uzanınca ada çentiğe
      iniyor, yer açılınca saat geri geliyor; uygulama değiştirmeden de.
- [x] `MC-3` Müzik çalarken (`music_title = true`) önce başlık gidiyor, kapak ve
      çubuklar kalıyor; yer yine yetmezse çentiğe iniyor.
- [x] `MC-4` Çentiksiz ekranda hap ince çizgiye iniyor.

### Faz sonu gerçek girdi turu

- [x] `GG-1` Gerçek fareyle açma, sekme değiştirme (tıklama ve kaydırma), kapatma.
- [x] `GG-2` Gerçek klavyeyle yazma; Türkçe karakterler ve emoji klavyesi.
- [x] `GG-3` O fazda gelen her özelliğin bir kez gerçek kullanımı ve ekran görüntüsü.

### Arama, raf, pano ve sayaç

- [x] `YS-1` Başka bir uygulamadayken ⌥Space: Arama açılıyor, yazılan alana gidiyor,
      aynı tuş kapatıyor.
- [x] `YS-2` Finder'dan adaya dosya sürükleme: ada Raf'ta açılıyor, dosya rafa
      giriyor.
- [x] `YS-3` Raftan Finder'a sürükleme, "Copy" kipinde (dosya kopyalanıyor, rafta
      kalıyor) ve "Move" kipinde (dosya taşınıyor, raftan düşüyor).
- [x] `YS-4` Pano listesinden bir metni, bir bağlantıyı, bir resmi ve bir dosyayı
      başka bir uygulamaya sürükleme.
- [x] `YS-5` Gerçek dosya araması: ev klasöründeki bir dosya adıyla bulunuyor,
      `~/Library` altındakiler çıkmıyor; ⌘Return Finder'da gösteriyor.
      **Denenmeyen:** `~/Library` altındaki bir ad.
- [x] `YS-6` Bir parola yöneticisinden kopyalama: varsayılan ayarda listeye
      girmiyor; `keep_private` açıkken noktalarla giriyor, Anahtar Zinciri'nde
      "Condu key for calendar links and private copies" oluşuyor, geri
      kopyalanabiliyor; uygulama yeniden derlendikten sonra tıklayınca macOS soruyor
      ve izin verilince okunuyor. **Denenmeyen:** anahtarın bu adla oluşması (bu
      Mac'teki, eski adıyla duruyor).
- [ ] `YS-7` Çıkarılabilir bir sürücüyü çıkarma; kullanımdayken reddedilince adanın
      söylemesi.
- [x] `YS-8` Sayaç bitince "Glass" sesinin çalması.
- [x] `YS-9` Bir ekran görüntüsünü ve Pano listesinden bir resmi Önizleme'ye (Dosya
      > Panodan Yeni), Mail'e ve tarayıcıda bir alana yapıştırma (panoda yalnızca
      PNG var, TIFF'i macOS yapıyor).
- [x] `YS-10` ⌥Space'i kullanan başka bir uygulama (Gemini) açıkken: tuş yalnızca
      Arama'yı açıyor ve yazılan alana gidiyor; Condu kapanınca tuş yeniden öbür
      uygulamayı açıyor.
- [x] `YS-11` Yerel bir uygulamadan (TIFF olarak) kopyalanan resim Pano sekmesinde
      küçük resmiyle görünüyor, oradan geri kopyalanıp yapıştırılabiliyor.

### Takvim, hava durumu, duvar kağıdı

- [x] `AG-1` Takvim: sekmedeki düğmeyle "Your calendars" açılıyor; "Open Google"
      tarayıcıda doğru sayfayı açıyor; ada kapanıp açılınca liste yerinde duruyor;
      kopyalanan gizli bağlantı "Paste link" ile alınıyor ve kaç etkinlik bulunduğu
      söyleniyor. Aynısı gerçek bir Outlook bağlantısıyla. **Denenmeyen:** Todoist.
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
- [x] `AG-8` "Yours" kullanıcının kendi duvar kağıdını, düz bir resim dosyasıysa geri
      koyuyor; hareketli bir duvar kağıdını koyamıyor ve bunu önceden söylüyor.
      Kullanıcının dosyası yerinde ve değişmemiş.
- [x] `AG-9` Bir Space'te duvar kağıdı değişince öteki Space'inki değişmiyor.
      **Denenmeyen:** Condu'nun koyduğu, 12'den eski bir resmi hâlâ gösteren bir
      Space.
- [x] `AG-10` Kullanıcının duvar kağıdı Masaüstü, Belgeler ya da İndirilenler
      klasöründeyken sekme izin sorusu çıkarmıyor (kart çizilmiyor).
- [x] `AG-11` "Her gün yeni duvar kağıdı" açıkken ertesi gün ada kapalıyken yeni resim
      geliyor; kullanıcı kendi resmini geri koyduysa o gün yeniden konmuyor.
- [x] `AG-12` `theme = "wallpaper"`: ada rengini masaüstünün resminden alıyor; resim
      korunan bir klasördeyken macOS'in sorusu çıkıyor, "hayır" denince başka
      hiçbir şey bozulmuyor; resim Sistem Ayarları'ndan değiştirilince renk bir
      sonraki Space değişiminde ya da uyanışta güncelleniyor.
- [x] `AG-13` Ağ kapalıyken üç özelliğin her biri ne olduğunu söylüyor, ada takılmıyor.
- [x] `AG-14` "Her gün yeni duvar kağıdı" açıkken ikinci ekran çıkarılıyor, günün
      resmi değişiyor, ekran yeniden bağlanıyor: birkaç saniye içinde
      günün resmi onda da görünüyor. **Denenmeyen:** kullanıcının kendi resmini
      gösteren bir ekranın olduğu gibi kalması.

### Müzik (Otomasyon: Music, Spotify)

- [x] `MZ-1` Sekme hiç açılmamışken Music'te bir parça başlatılıyor: kapalı ada
      kapağın yerinde nota ve üç çubuk gösteriyor; çubuklar parça
      çaldığı sürece hareket ediyor, duraklatınca gidiyor; **macOS hiçbir soru
      sormuyor**.
- [x] `MZ-2` Sekmeyi açmak soru çıkarmıyor; "Allow…"a basınca macOS Otomasyon
      sorusunu soruyor (yalnızca o çalar için). "Hayır": sekme başlığı ve sanatçıyı gösteriyor,
      nasıl izin verileceğini söylüyor, "Open System Settings…" doğru sayfayı
      açıyor; düğmeler ekranda hiçbir şeyi değiştirmiyor.
- [x] `MZ-3` "Evet"ten sonra: kapak, parçadaki yer ve ses geliyor; çal/duraklat,
      önceki, sonraki, ilerleme çizgisini sürükleme ve çaların sesi çalışıyor; süre
      geri geri gitmiyor. (Tek parçalık listede sıradaki ve önceki bir şey yapmaz.)
      **Denenmeyen:** Apple Music üyeliğiyle.
- [x] `MZ-4` Aynısı Spotify ile; kapak Spotify'ın sunucusundan geliyor.
- [x] `MZ-5` İkisi birden çalarken `[music] player` ayarı hangisinin gösterildiğini
      belirliyor.
- [x] `MZ-6` Çalar kapalıyken sekme onu **başlatmıyor**; çalar kapatılınca kapalı ada
      saate dönüyor.
- [x] `MZ-7` `[music] lyrics = true`: söylenen satır ve altındaki görünüyor; sözü
      olmayan parçada "No lyrics for this track". **Denenmeyen** (yalnızca
      testlerde): ayar kapalıyken LRCLIB'e istek çıkmaması.
- [x] `MZ-8` `[island] music_title` ve `music_line` kapalı adanın boyutunu
      değiştiriyor; `music_title` ile çentikte solda şarkının, sağda sanatçının
      adı, çentiksiz ekranda ikisi hapın içinde yan yana.
- [x] `MZ-9` Tarayıcıda çalan bir şey sekmede görünmüyor (beklenen).
- [x] `MZ-10` Müzik sekmesi açıkken sonraki parçaya geçilince ada takılmıyor; kapak,
      yer ve ses geliyor. Üç kez hızlıca geçip hemen duraklatınca doğru parça ve
      durum görünüyor. Spotify ve Music ile.

### Hızlı Kontroller

- [x] `HK-1` Ses çizgisi, sessiz düğmesi ve yüzde gerçek sesi izliyor; çıkış
      listesinden bir çıkışa tıklamak kullanılan çıkışı değiştiriyor; kendi düzeyi
      olmayan bir çıkışta "Not adjustable on this output". HDMI ekrandan ses
      duyulmadı: macOS o aygıtı başlatamadı.
- [x] `HK-2` Mikrofon kutucuğu mikrofonu sessize alıyor ve geri açıyor.
- [x] `HK-3` Wi-Fi (Konum): izin yokken liste "macOS adları söylemiyor" diyor,
      "Allow…" macOS'in Konum sorusunu çıkarıyor; izinden sonra menzildeki ağlar
      geliyor, bağlı olan başta; 8 saniyede bir yenileniyor; üstteki anahtar
      Wi-Fi'yi gerçekten kapatıp açıyor; "Wi-Fi settings" doğru sayfayı açıyor.
      Soruya "hayır" denmişse düğme Sistem Ayarları'nın Konum sayfasını açıyor.
      **Denenmeyen** (yalnızca testlerde): "hayır".
- [x] `HK-4` Bluetooth: kutucuğa basana kadar (yeniden derlemeden sonraki ilk açılışta
      da) macOS Bluetooth sorusu çıkmıyor;
      basınca (soruyorsa) soruyor; eşleşmiş aygıtlar listeleniyor; "Connect"
      ve "Disconnect" çalışıyor, kapalı ya da uzaktaki aygıtta sekme söylüyor;
      Bluetooth kapalıyken liste bunu söylüyor.
- [x] `HK-5` Karanlık mod (Otomasyon: System Events): ilk basışta macOS soruyor;
      "hayır"da sekme söylüyor ve kutucuk değişmiyor; "evet"te Mac gerçekten
      koyu/açık oluyor ve kutucuk izliyor.
- [x] `HK-6` Night Shift, Focus, Display ve Battery kutucukları doğru Sistem Ayarları
      sayfasını açıyor. (macOS 12 ve öncesi `OS-8` ile.)
- [ ] `HK-7` Pilsiz bir Mac'te pil kutucuğu "Power / No battery" diyor.

### Mac'ten gelen pop-up'lar ve ses tuşları (Erişilebilirlik)

- [x] `TS-1` İzin **yokken** ses tuşuna basınca macOS'in kendi göstergesi çıkıyor ve
      ada da düzeyi gösteriyor; Condu hiçbir soru çıkarmıyor.
- [x] `TS-2` Condu, Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik'e
      eklendikten sonra (sayfa Ayarlar'daki düğmeyle açıldıysa birkaç saniye içinde, değilse yeniden başlatınca): ses tuşlarına Condu yanıt veriyor,
      macOS'in göstergesi **çıkmıyor**; bir basış 1/16, ⇧⌥ ile 1/64; sessizken
      "yukarı" sesi açıyor; sessiz tuşu çalışıyor.
- [x] `TS-3` Parlaklık, klavye ışığı ve çal/duraklat tuşları eskisi gibi çalışıyor
      (Condu onları almıyor). **Denenmeyen:** klavye ışığı.
- [x] `TS-4` Caps Lock açılıp kapanınca tek sözcüklük pop-up; yazı yazarken hiçbir
      gecikme ya da kayıp tuş yok.
- [x] `TS-5` `[popups] take_volume_keys = false`: tuşlar yine macOS'in; `volume =
      false` ve `caps_lock = false`: Condu hiçbir tuşu dinlemiyor.
- [x] `TS-6` Kendi düzeyi olmayan bir çıkışta (bazı ekran hoparlörleri) tuşlar
      macOS'e bırakılıyor.
- [x] `TS-7` Şarj aleti takılıp çıkarılınca, mikrofon sessize alınınca pop-up;
      `[popups] wifi = true` iken ağa katılınca ve ayrılınca; bir Bluetooth
      aygıtı bağlanınca ve (`bluetooth_gone = true` iken) ayrılınca. Son ikisi
      izin yokken "Wi-Fi" ve "Bluetooth" diye, izin varken adıyla.
- [x] `TS-8` Aynı sertifikayla imzalı yeni bir derlemeden sonra Erişilebilirlik izni
      duruyor.
- [x] `TS-9` Condu açıkken Erişilebilirlik kapatılınca fare ve klavye çalışmayı
      sürdürüyor, en geç iki saniyede; ses tuşları macOS'e dönüyor; izin geri
      verilince yine adada. **Önce Terminal'de `(sleep 60; killall Condu) &`**:
      giriş kilitlenirse bir dakikada kendiliğinden açılır.
- [x] `TS-10` Tam ekran bir videoda ses tuşları adada düzeyi gösteriyor, ada sonra
      kayboluyor ve imleçle açılmıyor; Caps Lock ve bildirim orada görünmüyor.
- [x] `TS-11` Ada duraklatılmışken ses tuşları macOS'in göstergesini çıkarıyor;
      yeniden gösterilince düzey yine adada.

### Görev Yöneticisi

- [x] `GY-1` Dört grafik ve liste Etkinlik İzleyici ile aşağı yukarı örtüşüyor; bir
      tarayıcı ve yardımcıları tek satır.
- [x] `GY-2` Sekme kapalıyken ölçüm yok (Etkinlik İzleyici'de Condu'nun işlemci payı
      düşüyor).
- [x] `GY-3` Kaydedilmemiş belgesi olan bir uygulamada × → "End": uygulama kaydetmeyi
      soruyor, zorlanmıyor; 3 saniye sonra "Force end" çıkıyor ve ancak
      basılınca zorluyor; "Cancel" her adımda vazgeçiyor.
- [x] `GY-4` Finder, Dock, Condu ve çıplak programlarda × yok.
- [x] `GY-5` Sekme açıkken açılan bir uygulama adıyla listeye giriyor, × düğmesi en
      geç 5 saniyede geliyor; kapanan uygulama listeden düşüyor.
- [x] `GY-6` Ada Görev Yöneticisi'nde açılınca liste yarım saniye kadar geç doluyor ve
      Condu'nun kendi satırı yüksek bir sayıyla başlamıyor.
- [x] `GY-7` Liste kaydırılırken akıcı, Condu'nun kendi satırındaki sıçrama küçük;
      sekme satırındaki simgeler ve × düğmeleri eskisi gibi, üzerine gelince renk değiştiriyor.

`GY-1`'de sayılar bire bir aynı değildir ve bu hata değildir: ikisi farklı sayar
([TEKNIK-TASARIM.md](TEKNIK-TASARIM.md#görev-yöneticisi)).

### Ekran süresi

- [x] `ES-1` Uygulamalar arasında geçince süreler doğru uygulamaya yazılıyor; ekran
      kapanınca, Mac uyuyunca ve 2 dakika dokunulmayınca sayım duruyor; video
      oynarken sürüyor.
- [x] `ES-2` `screentime.json` içinde yalnızca uygulama adları, uygulama yolları ve
      milisaniyeler var; pencere başlığı yok.
- [x] `ES-3` 7 günlük çubuklar ve bir güne tıklama; çöp kutusu ikinci tıklamada her
      şeyi unutuyor; sekme Ayarlar'da kapatılınca sayım duruyor.

### Bildirimler (Tam Disk Erişimi)

- [x] `BL-1` Yeni kurulumda sekme "Show your Mac's notifications here?" diyor ve
      **hiçbir şey okunmuyor**, macOS hiçbir şey sormuyor.
- [x] `BL-2` "Switch on"dan sonra, izin yokken: sekme Tam Disk Erişimi gerektiğini
      söylüyor, düğme doğru sayfayı açıyor; Condu'nun kendi hatırlatıcıları
      yine listeleniyor.
- [x] `BL-3` İzin verildikten sonra liste geliyor. Okunamayan bir macOS'te sekme
      "This macOS keeps its notifications in a way Condu can't read" demeli; her
      yeni macOS sürümünde yeniden bakılır.
- [x] `BL-4` Uygulamaya göre gruplu, en yeni önce, doğru simgelerle; yeni bir
      bildirim ada kapalıyken bir kez pop-up oluyor ve sayaç artıyor; sessize alınan
      uygulamanınki olmuyor.
- [x] `BL-5` × ve "Clear all" yalnızca Condu'nun listesini kısaltıyor; macOS'in
      Bildirim Merkezi **değişmiyor**.
- [x] `BL-6` Veri klasöründe hiçbir bildirimin metni yok (`BL-8`'in sayıları dışında).
      **Denenmeyen:** `CONDU_LOG=1` çıktısı.
- [x] `BL-7` Condu bildirimleri okurken merkezin klasöründeki `db` ve `db-wal`
      değişmiyor (Finder'daki saat ve boyutla). `db-shm` yenilenebilir: SQLite
      onu okurken de kullanır.
- [x] `BL-8` Condu'da × ile kapatılan (merkezde duran) bir bildirim, Condu'dan
      çıkıp yeniden açınca geri gelmiyor. Veri klasöründe yalnızca
      `notices-closed.json` var, içinde yalnızca sayılar.
- [x] `BL-9` Ada kapalıyken gelen bir bildirim uygulamasında okununca kapalı
      adadaki sayı düşüyor (Condu açılmadan).

### Ekran görüntüsü (Ekran Kaydı)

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
      ekran, ve imleci izleyen ayarla ada başka ekrana geçince o ekran. Kapalı ada
      resme girmiyor.
- [x] `EG-7` Resim `~/Pictures/Screenshots` içine "Screenshot 2026-… at …png" adıyla
      giriyor; aynı saniyede ikinci resim " 2" alıyor; panoya da kopyalanıyor
      (`copy = true`) ve Pano sekmesinde görünüyor; `copy = false` ve `sound =
      false` ile ikisi de olmuyor; `folder` ayarı başka bir klasörü
      kullanıyor. **Denenmeyen:** aynı saniyede ikinci resim.
- [x] `EG-8` Sekmedeki son üç küçük resim doğru; tıklamak Önizleme'de açıyor;
      sürüklemek başka bir uygulamaya bırakıyor.
- [x] `EG-9` Başka bir uygulamadayken ⌃⇧4: seçici açılıyor; Araçlar sekmesi
      Ayarlar'da kapatılınca tuş kayıtlı değil. **Denenmeyen:** bileşimi başka bir
      uygulamanın tutması (ada bunu bir kez söylemeli).
- [x] `EG-10` Ekran Kaydı izni sonradan geri alınınca bir sonraki basışta sekme yine
      izni söylüyor; Condu hiçbir şey hatırlamadan yeniden bakıyor.

### Dönüştürücü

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
      klasör ve çıkarılabilir bir sürücü için de. **Denenmeyen:** çıkarılabilir
      sürücü; macOS 26.3.1 klasör sorusunu, Tam Disk Erişimi olmadan da, hiç
      sormuyor.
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
      **Denenmeyen:** internetten resim isteyen bir dosya.
- [x] `DN-10` Çalışan bir iş sırasında ada kapatılıp açılıyor: iş sürüyor, bitince
      pop-up söylüyor; uygulama kapatılırken iş duruyor ve kullanıcının
      klasöründe yarım dosya kalmıyor. Geçici iş klasörü macOS'in geçici
      klasöründe kalıyor; `DN-11` onu bir gün sonra siliyor.
- [x] `DN-11` Çıkış bir işi ortada bıraktıktan sonraki ilk Araçlar sekmesi açılışında
      bir günden eski iş klasörü siliniyor (daha yenisi silinmiyor).
- [x] `DN-12` Araçlar sekmesi kapalıyken Etkinlik İzleyici'de Condu'nun çocuk süreci
      yok; açıkken de bir şey çalıştırmadıkça yok.

### Yeni görünüm (0.3.0)

- [x] `YG-1` Açık adada 15 sekmenin hepsi çentiğin iki yanında, tek tıkla açılıyor;
      üzerinde durunca adı çıkıyor, hiçbiri yer değiştirmiyor.
- [x] `YG-2` Müzik çalarken kapalı adanın kenar çizgisi çentiğin hemen altında kesintisiz
      görünüyor ve ilerliyor; zamanlayıcıda da.
- [x] `YG-3` Müzik sekmesinde gerçek kapak net, sağa doğru yumuşak bitiyor; kenar çizgisi
      sürüklenince şarkı bırakılan yere gidiyor, imleç adanın altına taşsa da.
- [x] `YG-4` Bir şey çalmıyorken "Open Music" oynatıcıyı açıyor.
- [x] `YG-5` Çentiksiz bir ekranda sekmeler üstte tek sıra, çizgi hapın altında.
- [x] `YG-7` Takvim: "tea in 20 minutes" yazınca solda kalan dakika ve kenarda çizgi; dakika
      kendiliğinden ilerliyor. Hatırlatıcının üzerine gelince × çıkıyor.
- [x] `YG-8` Takvim: bağlı gerçek takvimlerin günü ortadaki sütunda okunuyor; başka bir güne
      gidip "Today" ile dönülüyor.
- [x] `YG-9` Yapılacaklar: sayı görev bitince ve saati geçince değişiyor; × üzerine gelince.
- [x] `YG-10` İmleç: metin kutusundan düğmeye geçince, Return'e basınca ve sekme değişince ok oluyor;
      başka bir uygulama öndeyken de.
- [x] `YG-11` Pencere öğeleri: zamanlayıcı bitince yazı ve kenar turuncu; "5 more min" yeniden başlatıyor.
- [x] `YG-12` Hızlı Denetimler: ses çubuğu sürüklenince gerçek ses değişiyor, hoparlör simgesi susturuyor.
- [x] `YG-13` Bildirimler: gerçek bildirimler iki satırda okunuyor; zil ve × üzerine gelince.
- [x] `YG-14` Hava: şehrin yanındaki kalem düğme gibi görünüyor, şehrin adına basmak da açıyor.
- [x] `YG-15` Pano: kartlar iki parmakla ve fare tekerleğiyle yana kayıyor; kart dışarı sürükleniyor.
- [x] `YG-16` Dosya rafı: Finder'dan dosya tutulurken "Drop here" ve kenar çizgisi, bırakınca dosyalar.
- [x] `YG-17` Araçlar: dönüştürürken yüzde ve kenar ilerliyor; son üç ekran görüntüsü.
- [x] `YG-18` Ara: yazılan büyük ve tam görünüyor; oklar "Opened lately" düğmelerinde ve hesapta da geziyor.
- [x] `YG-19` Notlar: ilk satır yazarken büyük, Return'den sonrası küçük; Türkçe harf, emoji, yapıştırma
      ve geri alma (⌘Z) düzgün, başka bir nota ya da sekmeye geçtikten sonra da; notun altındaki boşluğa tıklayınca da yazılıyor.
- [x] `YG-20` Yapay zekâ: üzerine gelinen aydınlanıyor, tıklayınca site açılıyor.
- [x] `YG-21` Görev Yöneticisi: sayılar saniyede bir yenileniyor; CPU/Memory sırası ve çubuklar; bir
      uygulama soru sorularak kapanıyor.
- [x] `YG-22` Ekran süresi: dünle karşılaştırma; bir güne, sonra "7 days"e tıklama.
- [x] `YG-23` Duvar kâğıtları: üzerine gelinen büyük görünüyor, tek tıkla değişiyor, "Yours" geri getiriyor.
- [x] `YG-24` Kapalı ada: "tea in 20 minutes" yazıp adayı kapatınca kalan dakika ve kenar çizgisi; dakika
      kendiliğinden azalıyor; müzik ya da zamanlayıcı başlayınca o görünüyor, bitince geri geliyor.
- [x] `YG-25` Zamanlayıcı bitince ve hatırlatıcının zamanı gelince açılan bildirim: yuvarlak simge; süre
      dolunca turuncu kenar. **Denenmeyen:** bağlı bir takvimde on dakika kala "In 10 min · 14:20" ve çizgi.
- [x] `YG-26` Müzik çalarken uzun menülü bir uygulama öne gelince çentiğin altında yalnızca çizgi kalıyor
      (Erişilebilirlik izni olan kopyada).
- [x] `YG-27` Silme sorusu: Notlar'da ve Pano'da çöpe bir kez basınca soruyor, üç saniye beklenince
      vazgeçiyor, ikinci basışta siliyor; sabitlenenler kalıyor. Not yazılırken de çöpe basılabiliyor.
- [x] `YG-28` Düğme adları: yedi simgenin üzerinde yarım saniye durunca adı çıkıyor, geçerken çıkmıyor,
      basınca gidiyor; Ara sekmesinin adının yanında kısayolu. **Denenmeyen:** disk çıkarma düğmesi
      ve bildirimin zili.
- [x] `YG-29` Hız: Ara, Duvar kâğıtları ve Görev Yöneticisi akıcı kayıyor, yazılar kutularıyla duruyor, simgeler ve resimler net;
      Hızlı denetimler takılmadan açılıyor, Wi-Fi'ın adı ve bağlı Bluetooth aygıtı yerinde.
- [x] `YG-30` İlk basış: Condu yeni açılmışken müzikte çal/duraklat, sonraki, önceki, ileri sarma ve
      ses hemen işliyor ve çalar uyuyor; Karanlık mod çeviriyor ve geri çeviriyor.
- [x] `YG-31` Duvar kâğıdı inerken adanın alt kenarı soldan doluyor, büyük resimde yüzde artıyor; resim
      konunca ikisi de gidiyor. Daha önce inmiş bir resimde ve "Yours"ta çizgi çıkmıyor.
- [x] `YG-32` Kimse bakmıyorken: Görev Yöneticisi açık ve imleç üstündeyken Mac kilitlenip ekran uyutuluyor;
      dönüşte ada kapalı, hemen açılıyor, pano yeni kopyayı alıyor, çalışan sayaç doğru süreyi gösteriyor
      ve ekran kapalıyken biterse sesi geliyor; müzik çalarken çizgi yerinde.
- [x] `YG-33` Günlük kullanım: notlarda emoji seçici açılınca ada kapanmıyor; Bluetooth aygıtı bağlanınca Hızlı
      denetimler'de görünüyor; liste sonunda ve kısa listede tekerlek takılmıyor.
- [x] `YG-34` README ve kılavuz GitHub'da: tur oynuyor, resimler yeni görünümde, açık ve koyu sayfada okunuyor.
- [x] `YG-36` Güncellemeden sonra ada bir kez "Condu … yüklendi" diyor; tıklayınca Ayarlar'da "Condu hakkında" açılıyor, yenilikler orada,
      "Bütün değişiklikler" GitHub'ı açıyor; yeniden başlayınca bir daha çıkmıyor, boş veriyle hiç çıkmıyor.
- [x] `YG-37` İmleç "Condu … yüklendi" bildiriminin üzerinde dururken ada açılmıyor, bildirim gitmiyor; tıklayınca
      "Condu hakkında" açılıyor. Bir hatırlatıcının bildirimi üzerinde durunca Takvim açılıyor.
- [x] `YG-35` Çalar için izin yokken ve hiçbir şey çalmıyorken Müzik sekmesi yeni görünümde soruyor; "Allow…"
      macOS'in sorusunu getiriyor, izin verilince çalan görünüyor.
- [x] `YG-6` Tema seçmemiş birinde petrol ve limon; "Light"ta vurgu okunuyor.

### Yeni Ayarlar (0.4.0)

- [x] `YA-1` Pencere Mac'in Açık ve Koyu görünümünde okunuyor; açıkken görünüm değişince o da
      değişiyor; trafik ışıkları çalışıyor, pencere üstünden tutulup taşınıyor.
- [x] `YA-2` Ada: "Açık" ve "Kapalı" önizlemeyi değiştiriyor; bir kaydırıcı sürüklenirken önizleme
      aynı anda uyuyor, gerçek ada bırakınca değişiyor; bir renge basınca ikisi de o renkte.
- [x] `YA-3` İnce ayar açılıp kapanıyor; bir boyut değişince "Bunları ilk hâline döndür" çıkıyor ve
      boyutları geri getiriyor, renge ve opaklığa dokunmuyor.
- [x] `YA-4` Sekmeler: her simge o sekmenin ayarlarını açıyor; "Adada göster" kapanınca sekme adadan
      gidiyor ve simgesi soluklaşıyor; başka sayfaya gidip dönünce aynı sekme açık.
- [x] `YA-6` Tuşlar ve yardım: "Değiştir"e basıp yeni tuşlara basınca arama o tuşla açılıyor, eskisiyle
      açılmıyor. Beklerken eski tuşa basmak aramayı açmıyor; ⌘K, tek başına K ve ekran görüntüsünün
      tuşu nedeniyle geri çevriliyor; Esc vazgeçiyor, ⌫ tuşu kaldırıyor.
- [x] `YA-7` Menü çubuğu simgesinin menüsünde "Tuşlar ve yardım" o sayfayı açıyor; "Kılavuz" GitHub'ı açıyor.
- [x] `YA-8` Condu hakkında: "Döndür…" önce soruyor, vazgeçince hiçbir şey değişmiyor; onaylayınca renk ve
      boyutlar ilk hâlinde, notlar ve pano geçmişi yerinde, `config before.toml` veri klasöründe.
- [x] `YA-10` Soldaki listede bir sayfaya tıklayınca simgesi limon (koyuda koyu) kalıyor. Erişilebilirlik izni
      yokken "Otomatik"in önizlemesi saat değil, çentiğin kendisi; izin verilip dönülünce saat.
- [x] `YA-9` İzinler: durum ve düğme sağda; bir izin verilince satır birkaç saniyede değişiyor. "Seçilen
      ekran" yalnızca "Aşağıda seçilen" iken görünüyor.
- [x] `YA-11` `Condu.dmg` açılınca (başka bir "Condu" diski açık değilken): solda Condu, limon ok,
      sağda Applications, petrol zemin; adlar Mac açıkken de koyuyken de okunuyor.
- [x] `YA-12` Boş bir veri klasörüyle açılınca "Condu burada" çıkıyor; imleç oraya gelince ada "Hangi sekmeler
      dursun?" ile açılıyor, on beşi de açık. Tıklanan sekme üstteki sıradan da kalkıyor, geri gelince yerine dönüyor.
- [x] `YA-13` "Tamam" demeden imleç çekilince ada kapanıyor; geri gelince aynı sayfa, kapatılanlar kapalı. Condu yeniden
      başlatılınca da. ⌥Space arada aramayı açıyor. "Tamam"dan sonra sayfa bir daha gelmiyor.
- [x] `YA-14` Bildirime hiç gidilmezse bir dakikada gidiyor; ada sonradan açılınca sayfa orada.
- [ ] `YA-15` Gerçek bir güncellemede (0.4.0'dan sonraki) "Condu … çıktı" bildirimi neler getirdiğini gösteren sayfayı
      açıyor, "Yükle ve yeniden başlat" oradan yüklüyor; Ayarlar, Genel aynı satırları gösteriyor.
- [ ] `YA-5` Klavyeyle (Sistem Ayarları, Klavye, "Klavye ile gezinme" açıkken; kapalıyken macOS Tab'ı
      yalnızca yazı alanlarına ve listelere götürür): Tab denetimler arasında geziyor, boşluk anahtarı çeviriyor, ok tuşları
      kaydırıcıyı ve sayfa listesini değiştiriyor. VoiceOver adı ve açık/kapalı olduğunu söylüyor.
      (1 Ocak 2027: klavyeyle dolaşıldı. VoiceOver, 0.6.0'da bütün Condu ile birlikte denenecek.)

### Güncelleme ve paket (ilk yayınla)

- [ ] `GU-1` Apple sertifikası olmadan yapılmış, tarayıcıyla indirilen `.dmg`:
      Applications'a sürükleniyor, ilk açılışta macOS durduruyor, "Open Anyway" ile
      açılıyor. `.zip` ile de.
- [x] `GU-2` İndirilen Apple onaylı kopya `/Applications` içindeyken gerçek adresten kendini
      güncelliyor; macOS "App Management" için bir şey sorarsa ya da engellerse ne
      olduğu yazılıyor. (0.1.0'dan 0.2.0'a, macOS 27.3.1: hiçbir şey sormadı.)
- [x] `GU-3` Güncellemeden sonra Gatekeeper sormuyor ve aynı sertifikayla
      imzalanmış sürümde izinler duruyor. (macOS 27.3.1; Erişilebilirlik ve Anahtar
      Zinciri.) **Denenmeyen:** öteki izinler.
- [ ] `GU-4` `make update-key` gerçek oturum Anahtar Zinciri'nde; `make package`
      sonra anahtarı sormadan okuyor.
- [ ] `GU-5` Apple onaylı `.dmg` ve `.zip`, tarayıcıyla indirilince "Yine de Aç"
      istemeden açılıyor; Condu'yu hiç görmemiş bir Mac'te de. (27 Aralık 2026:
      `.dmg` yapıldığı Mac'te böyle açıldı. `.zip` ve başka bir Mac kaldı.)
