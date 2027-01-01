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

Her senaryonun ne yaptığını adı söyler (`grep '@Test' Tests/E2ETests/*.swift`). Dosyalar:

| Dosya | Konu |
|---|---|
| `ShellTests.swift` | Açılma, kapanma, gizlenme, menü çubuğuna yer açma, `config.toml`, Ayarlar penceresi, pop-up'lar, dil, veri klasörü, başlatma seçenekleri |
| `LocalTabsE2E.swift` | Notlar, görevler, hatırlatıcılar, takvimde gezmek |
| `MoreTabsE2E.swift` | Arama ve kısayolu, AI, Raf, Pano ve mühür, sayaç, klavye |
| `NetE2E.swift` | Takip edilen takvimler, hava durumu, duvar kağıtları: neyin sorulduğu ve neyin sorulmadığı; istenince gerçek hizmetler |
| `SystemTabsE2E.swift` | Ekran süresi, Görev Yöneticisi, Bildirimler |
| `MusicControlsE2E.swift` | Müzik, Hızlı Kontroller, Mac'ten gelen pop-up'lar, izinlerin ne zaman sorulduğu |
| `ToolsE2E.swift` | Ekran görüntüsü ve dönüştürme; asıl dosya bayt bayt aynı kalır, hiçbir şey ezilmez |
| `UpdateE2E.swift` | Güncelleme (kurulu uygulama, testin klasöründeki bir kopyadır), yenilikler, ilk açılış |
| `FenceE2E.swift` | Yazma çiti: uygulama `sandbox-exec` altında her yeri gezer, çitin dışına tek bir yazma onu öldürürdü ([SECURITY.md](../SECURITY.md#layer-3-the-write-fence-test)); `sandbox-exec` çalışmıyorsa "skipped" |
| `KeptFilesE2E.swift` | 0.1.0'ın yazdığı veri klasörüyle başlamak |
| `EnduranceE2E.swift` | Yaklaşık 90 tur kullanım: bellek en çok 4 MB büyür, beklenmeyen dosya kalmaz |
| `QuietE2E.swift` | Boşta ve ekranlar uyurken uyanma sınırı |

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

Burada yalnızca **açık kalanlar** durur. Denenip geçenler, numaralarıyla,
[arşivdedir](archive/elle-denenenler.md): 19 Aralık 2026'dan beri tek bir Mac'te, MacBook Air M2, önce
macOS 26.3.1, 28 Aralık 2026'dan beri 27.3.1. İkinci bir kişi macOS 27'de (24 Aralık 2026'da bildirildi)
bütün testleri koştu ve Condu'yu elle kullandı; sorun bildirmedi.

Bir madde geçince arşive taşınır; denenmeyen bir yanı kaldıysa aşağıdaki tabloya yazılır. Başka bir
Mac'te denenene o Mac ve macOS sürümü eklenir. Maddenin numarası (`MZ-3`) kalıcıdır: kimsenin
numarası başkasına verilmez.

**Her sürümden önce bir kez:** gerçek fareyle açma, sekme değiştirme ve kapatma; gerçek klavyeyle yazma,
Türkçe karakterler ve emoji; o sürümde gelen her özelliğin gerçek kullanımı.

### Genel

- [ ] `GN-6` VoiceOver açıkken sekmeler ve düğmeler okunuyor ve basılabiliyor.
      **Bugün geçmez:** ada erişilebilirlik bilgisi vermiyor; önce yazılmalı.
- [ ] `GN-9` Kaldırma: PRIVACY'deki adımlardan sonra Giriş Öğeleri'nde, Anahtar
      Zinciri'nde ve `~/Library` altında Condu'dan bir şey kalmıyor.
- [ ] `YA-15` Gerçek bir güncellemede (0.4.0'dan sonraki) "Condu … çıktı" bildirimi neler getirdiğini gösteren sayfayı
      açıyor, "Yükle ve yeniden başlat" oradan yüklüyor; Ayarlar, Genel aynı satırları gösteriyor.
- [ ] `YA-5` Klavyeyle (Sistem Ayarları, Klavye, "Klavye ile gezinme" açıkken; kapalıyken macOS Tab'ı
      yalnızca yazı alanlarına ve listelere götürür): Tab denetimler arasında geziyor, boşluk anahtarı çeviriyor, ok tuşları
      kaydırıcıyı ve sayfa listesini değiştiriyor. VoiceOver adı ve açık/kapalı olduğunu söylüyor.
      (1 Ocak 2027: klavyeyle dolaşıldı. VoiceOver, 0.6.0'da bütün Condu ile birlikte denenecek.)
- [ ] `GD-8` Ağ paylaşımındaki bir dosya rafa konuyor, ağ kesiliyor: ada hemen
      açılıyor, dosya düz simgeyle rafta duruyor.
- [ ] `IN-9` Günün ilk açılışında bir duvar kağıdına tıklanınca "Changing…" bütün
      kartların gelmesini beklemiyor.
- [ ] `YS-7` Çıkarılabilir bir sürücüyü çıkarma; kullanımdayken reddedilince adanın
      söylemesi.
- [ ] `HK-7` Pilsiz bir Mac'te pil kutucuğu "Power / No battery" diyor.
- [ ] `DN-5` Masaüstü, Belgeler ya da İndirilenler'deki bir dosyanın yanına sonuç
      konurken macOS bir klasör sorusu sorarsa ne diyor; "Hayır"da sekme
      "Choose a folder…" sunuyor ve seçilen klasör çalışıyor. Salt-okunur bir
      klasör ve çıkarılabilir bir sürücü için de. **Denenmeyen:** çıkarılabilir
      sürücü; macOS 26.3.1 klasör sorusunu, Tam Disk Erişimi olmadan da, hiç
      sormuyor.
- [ ] `DN-7` HEIC yazamayan bir Mac'te HEIC çipi basılınca sekme bir neden söylüyor
      ("This file can't be made into that format") ve hiçbir şey bırakmıyor.

### Güncelleme ve paket

- [ ] `GU-1` Apple sertifikası olmadan yapılmış, tarayıcıyla indirilen `.dmg`:
      Applications'a sürükleniyor, ilk açılışta macOS durduruyor, "Open Anyway" ile
      açılıyor. `.zip` ile de.
- [ ] `GU-4` `make update-key` gerçek oturum Anahtar Zinciri'nde; `make package`
      sonra anahtarı sormadan okuyor.
- [ ] `GU-5` Apple onaylı `.dmg` ve `.zip`, tarayıcıyla indirilince "Yine de Aç"
      istemeden açılıyor; Condu'yu hiç görmemiş bir Mac'te de. (27 Aralık 2026:
      `.dmg` yapıldığı Mac'te böyle açıldı. `.zip` ve başka bir Mac kaldı.)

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

### Başka Mac'ler

Çentiksiz bir harici ekranda (1920×1080) denendi, çentiksiz bir Mac'in kendi ekranında denenmedi. Çentik
yerine Dynamic Island olan bir MacBook Pro'da (kamerası ekranın kenarına değmez) Condu'yu kimse denemedi:

- [ ] `DI-1` Kapalı ada doğru yerde ve genişlikte; kamerayı ve macOS'in kendi adasını
      örtmüyor, onların altında kalmıyor.
- [ ] `DI-2` macOS'in kendi adası bir şey gösterirken Condu'nun adası açılıp kapanıyor;
      ikisi de okunuyor ve tıklanıyor.
- [ ] `DI-3` Uzun menülerde ve menü çubuğu simgeleri çoğalınca kapalı ada yer açıyor.

### Geçenlerin denenmeyen yanları

| Madde | Denenmeyen |
|---|---|
| `GN-4` uzun süre açık | Mac hiç uyumadan sekiz saat |
| `GN-7` internetten inmiş gibi açma | `.zip` |
| `GN-8` yükseltme | pano, raf ve ekran süresinin tek tek karşılaştırılması |
| `GU-3` güncellemeden sonra izinler | Erişilebilirlik ve Anahtar Zinciri dışındakiler |
| `KD-1` ikinci ekran takılınca | aynı boyutta iki ekran |
| `YS-5` dosya araması | `~/Library` altındaki bir ad |
| `YS-6` parola yöneticisinden kopya | anahtarın bugünkü adıyla oluşması |
| `AG-1` takvim bağlantısı | Todoist |
| `AG-9` Space'ler | 12'den eski bir Condu resmini hâlâ gösteren bir Space |
| `AG-14` sonradan bağlanan ekran | kullanıcının kendi resmini gösteren bir ekran |
| `MZ-3` çaları yönetme | Apple Music üyeliği |
| `MZ-7` şarkı sözleri | ayar kapalıyken istek çıkmaması (testlerde sınanır) |
| `HK-3` Wi-Fi listesi | Konum sorusuna "hayır" (testlerde sınanır) |
| `TS-3` öteki medya tuşları | klavye ışığı |
| `BL-6` diske bildirim yazılmaması | `CONDU_LOG=1` çıktısı |
| `EG-7` ekran görüntüsü dosyası | aynı saniyede ikinci resim |
| `EG-9` ekran görüntüsü tuşu | bileşimi başka bir uygulamanın tutması |
| `DN-9` LibreOffice | internetten resim isteyen bir dosya |
| `YG-25` zamanı gelince bildirim | bağlı bir takvimde etkinlikten on dakika önceki |
| `YG-28` düğme adları | disk çıkarma düğmesi ve bildirimin zili |
