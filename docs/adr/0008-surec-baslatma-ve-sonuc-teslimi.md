# ADR 0008: Program yalnızca `Run.swift` üzerinden başlatılır, sonuç yalnızca `deliver` ile teslim edilir

Durum: kabul edildi (Faz 5). Karardaki Ekran Kaydı akışı, macOS'in gerçek
seçicisi ve LibreOffice yalnızca betikli ikizleriyle ve bir taklitle sınandı;
gerçeğine karşı çalıştırılmadı. Gerçek `screencapture` yalnızca bir kez, izni
olan bir test koşucusundan, ekranın köşesinde 8 × 8 noktalık bir kare için
çalıştırıldı.

**Not (19 Aralık 2026):** Ekran Kaydı akışı ve macOS'in gerçek seçicisiyle alan
seçme sonradan elle denendi ve çalışıyor; resimde başka uygulamalar görünüyor.
Aşağıdaki "Kanıt eksiği" maddesi karar günündeki durumu anlatır.

**Not (27 Aralık 2026):** listeye üçüncü bir program eklendi: güncelleme
paketini açan `ditto` ([ADR 0009](0009-kendini-guncelleme.md)). LibreOffice de
elle denendi.

## Bağlam

Faz 4'ün sonuna kadar Condu hiçbir program başlatmadı ve kullanıcının
klasörlerine hiçbir şey yazmadı: yazdığı her şey kendi veri klasöründeydi. Faz
5'in iki özelliği ikisini de zorlar:

- **Ekran görüntüsü** ekranın içeriğini ister. macOS bunun için kendi aracını
  verir (`/usr/sbin/screencapture`, kendi seçici arayüzüyle); tek soru, Condu'nun
  bunu kendisi mi yapacağı, o aracı mı çalıştıracağıdır. Araç başka
  uygulamaların pencerelerini yalnızca onu başlatan uygulamanın **Ekran Kaydı**
  izni varsa gösterir.
- **Dosya dönüştürme** kullanıcının dosyasından yeni bir dosya yapar ve onu
  kullanıcının klasörüne koyar. [ADR 0004](0004-sandbox-yerine-filegate.md)'ün
  `FileGate`'i bugüne kadar yalnızca Condu'nun kendi klasörlerine yazılmasına izin
  verdi ve "kullanıcının o işlem için seçtiği klasör" kapısı hiç kullanılmadı.
  Resim, ses, film, belge ve PDF için macOS'in kendi çerçeveleri yeter (ImageIO,
  AVFoundation, PDFKit, AppKit'in belge okuyucuları); tablo ve sunumu okuyan bir
  macOS çerçevesi yoktur.

Bu, daha önce verilmiş sözleri zorlar:

- **5 numaralı kural: süreç yalnızca `Run.swift` üzerinden başlatılır.** Bu
  dosya o güne kadar yoktu; ilk ihtiyaç şimdi geldi.
- **4 numaralı kural: her dosya yazma `FileGate`'ten geçer.** Bir çerçeveye
  "şuraya yaz" demek, yazmayı çerçevenin kendisine bırakmaktır ve kapıyı atlar.
- **Hiçbir dosya ezilmez, asıl dosya değişmez.** Bunu bir kod satırının
  doğruluğuna değil, sistemin tek adımına dayandırmak gerekir; kontrol ile
  taşıma arasında başka bir program aynı adı yapabilir.
- **Yalnızca public API, üçüncü taraf kod yok, 10 MB.** MP3 kodlayıcı ya da
  bir Office okuyucusu taşınamaz.
- **Gizlilik ve izin kuralı** ([ADR 0007](0007-izinler-ve-sistem-erisimi.md)):
  macOS'in sorusunu Condu kendiliğinden çıkarmaz; izin verildiği hatırlanmaz.
- **Testler kullanıcının Mac'inde koşar.** Test, kullanıcının ekranının
  resmini alamaz, program başlatamaz ya da Resimler klasörüne yazamaz.

## Karar

- **Program başlatan tek dosya `Sources/ConduKit/System/Run.swift`'tir ve
  başlatabildikleri bir `enum`'dur** (`RunTool`): `/usr/sbin/screencapture` ve
  `/Applications/LibreOffice.app/Contents/MacOS/soffice`. Çağıran bir durum adı
  verir, yol vermez; yeni bir program yeni bir durumdur ve ancak bu dosyada
  eklenir. `scripts/check-forbidden.sh` `Process()`, `NSTask`, `posix_spawn` ve
  `system(` için başka her dosyaya bakar.
- **Başlatma biçimi sabittir:** tam yol, bağımsız değişkenler dizi olarak,
  kabuk yok (bir dosya adındaki hiçbir şey komut olamaz), yalnızca kendi küçük
  ortamı (`PATH`, `HOME`, `TMPDIR`, `USER`, `LOGNAME`, `LANG`), girdi yok,
  zaman sınırı (seçici 300 sn, tam ekran 20 sn, LibreOffice 120 sn), süre
  dolunca ya da kullanıcı durdurunca önce sonlanması istenir, 2 saniye sonra
  zorla bitirilir. Ana iş parçacığında reddedilir (bekler; ada donardı).
  Çıktı 64 KB ile sınırlıdır ve yalnızca günlük içindir; bağımsız değişkenler
  (kullanıcının dosya adları) günlüğe yazılmaz.
- **Başlatmadan önce programın kendisine bakılır:** tam o yerde gerçek bir
  dosya olmalı (başka yere çıkan bir bağ olmamalı), çalıştırılabilir olmalı,
  grup ya da diğerleri tarafından yazılabilir olmamalı ve sahibi root ya da
  kullanıcı olmalı. Aksi hâlde başlatılmaz.
- **Condu ekranı okumaz.** Görüntüyü `screencapture` alır; Condu bir dosya
  alır. Ekranın pikselini veren hiçbir çağrı kodda yoktur. Araca ne söylendiği
  testle sabitlenmiştir (`-i` alan, `-D<n>` tam ekran, `-x` sessiz, `-t png`).
- **Ekran Kaydı izni ADR 0007'nin kuralına uyar.** Durumuna her resimden önce
  sormadan bakılır (`CGPreflightScreenCaptureAccess`); macOS'in sorusunu
  (`CGRequestScreenCaptureAccess`) yalnızca kullanıcının **Area**/**Screen**
  düğmesine ya da ekran görüntüsü tuşuna basması doğurur, sekmeyi açmak
  doğurmaz; hiçbir şey hatırlanmaz. İzin yoksa resim alınmaz (araç yalnızca
  masaüstü resmini ve Condu'nun pencerelerini gösterirdi) ve sekme nasıl izin
  verileceğini söyler. Ada, resme girmemesi için kapanır ve araç 0,4 saniye
  sonra başlar.
- **Her sonuç önce Condu'ya ait bir iş klasöründe yapılır** (`FileGate.
  workFolder()`: geçici klasörün altında yeni, boş bir klasör); sonucu isteyen
  iş bitince onu siler, bir çıkış ortada bıraktıysa bir günden eski olanları
  `sweepWork()` Araçlar sekmesi başlarken siler.
- **Kullanıcının klasörüne yalnızca `FileGate.deliver(_:to:base:ext:create:)`
  ile girilir.** Sonuç "report.pdf", "report 2.pdf"… adlarından ilk boş olana
  taşınır. Adın boş olduğuna bakmak ve taşımak sistemin tek adımıdır
  (`renamex_np` ile `RENAME_EXCL`; başka diske `COPYFILE_EXCL` ile kopya, klasör
  için `mkdir`'in "var" hatası), böylece araya başka bir programın yaptığı
  dosya hiçbir zaman ezilmez. Ad `/`, `:`, `\` ve denetim karakteri taşıyamaz,
  noktayla başlayamaz ve 200 karakterde kesilir. Yalnızca Condu'nun veri ya da
  geçici klasöründeki şey teslim edilir (kullanıcının bir dosyası değil). Sistem
  yerleri ve `~/Library`, klasörü kim seçmiş olursa olsun reddedilir
  (`canDeliver`). `deliver`'ı çağırmak yetkidir: klasör, kullanıcının dönüştürmek
  için verdiği dosyanın klasörü, "Choose a folder…" ile seçtiği klasör ya da
  ayardaki ekran görüntüsü klasörüdür.
- **Çerçeveye yazma yeri vermek yalnızca `Convert.swift`'tedir ve hep bir iş
  klasörüne** (`AVAssetWriter`, `AVAssetExportSession`, `AVAudioFile`,
  `CGImageDestinationCreateWithURL`, `.outputURL =` ve benzerleri); alt düzey
  dosya çağrıları (`renamex_np`, `copyfile(`, `rename(`, `unlink(`, `mkdir(`)
  yalnızca `FileGate.swift`'te. `check-forbidden.sh`'ın iki yeni kuralı bunlara
  bakar.
- **Sonuç her zaman asıl dosyanın yanına gider** (ya da klasör yazılamıyorsa
  kullanıcının macOS'in penceresinden seçtiği klasöre). Bunun yazılıp
  yazılamayacağına iş başlamadan bakılır, uzun bir film boşuna işlenmesin diye.
  Bir dosyadan birkaç sonuç çıkıyorsa asıl dosyanın adını taşıyan bir klasöre
  konur. Asıl dosya yalnızca okunur.
- **Tablo ve sunum yalnızca LibreOffice kuruluysa** dönüştürülür ve Condu onu
  kurmaz, getirmez, paketlemez: yoksa sekme bunu söyler ve indirme sayfasını
  **kullanıcının tarayıcısında** açan bir çip sunar. LibreOffice kullanıcının
  dosyasıyla değil, onun iş klasöründeki bir **kopyasıyla** çalışır, iş
  klasöründe kendi ayar klasörü vardır (kullanıcının LibreOffice'i ne
  etkilenir ne beklenir) ve Condu yalnızca beklediği sonuç dosyasını alır.
- **MP3 yazılamaz:** macOS'te kodlayıcı yoktur ve Condu üçüncü taraf kod taşımaz.
  Seçenek listede soluk durur ve basılamaz.
- **Güvenilmeyen dosyaya karşı:** HTML ve web arşivi hiç okunmaz (okuyucuları
  internetten bir şey yükleyebilir); film ve ses dosyaları başka yerde adı
  geçen ortamı getirmeyecek biçimde açılır; dönüştürme internete hiçbir şey
  sormaz.
- **Her yol bir bağdaştırıcının arkasındadır, her birinin betikli ikizi
  vardır:** `runner`, `screen`, `picker`, `converter`. `FakeHost` hepsini
  kendiliğinden koyar; `--e2e` ile başlayan uygulamada runner, ekran ve dosya
  seçicisi betiklidir, **dönüştürücü gerçektir** (betikli bir runner'ın
  arkasında): uçtan uca testler kendi yaptıkları uydurma resimleri gerçekten
  dönüştürür ve `service` komutu `runner` hiçbir program istenmediğini söyler.
  Test uygulamasının ekran görüntüsü klasörü kendi veri klasörünün içindedir.
  Gerçek bir program başlatan tek test `CONDU_LIVE_SCREEN=1` ile elle istenince
  koşar.

## Sonuçlar

Olumlu:

- Condu'nun başlatabileceği programlar kodda iki satırdır ve bir denetim
  betiği ona bakar; "ne başlatıyor?" sorusu bir dosyada cevaplanır
  ([SECURITY.md](../../SECURITY.md)).
- Başlangıçta ve boştayken hiçbir program başlatılmaz; ancak kullanıcının bir
  tıklaması ya da tuşu bir program başlatır.
- Condu ekranı okumadığı için "ekranı okumaz" sözü verilebilir; izin yine de
  gerekir, çünkü macOS aracın görebileceğini onu başlatana bağlar.
- Hiçbir dosya ezilmez, bu bir kod satırının dikkatine değil sistemin tek
  adımına dayanır; yarış koşulu kapalıdır. Başarısız ya da durdurulan iş
  kullanıcının klasöründe hiçbir şey bırakmaz.
- Yeni bir dönüşüm ya da yeni bir program için kapılar aynı kalır: iş
  klasörü, `deliver`, `Run.swift`'e bir durum.
- Testler kullanıcının Mac'ine dokunmaz: hiçbir program başlamaz, ekranın
  resmi alınmaz, Resimler klasörüne yazılmaz.

Olumsuz:

- **Kanıt eksiği.** Condu'nun kendisi için gerçek Ekran Kaydı akışı (macOS'in
  sorusu, izni vermek, gereken yeniden başlatma, Condu adına alınan resmin başka
  pencereleri gösterip göstermediği), macOS'in gerçek seçicisinin Condu
  tarafından başlatılması, 0,4 saniyenin yetip yetmediği, birden çok ekranla tam
  ekran, ekran görüntüsü tuşu, LibreOffice (test Mac'inde kurulu değil), gerçek
  dünyadaki dosyalar (bir kameranın HEIC'i, uzun film, büyük PDF, Word'ün
  `.doc`'u) ve macOS'in Masaüstü/Belgeler/İndirilenler sorusu hiç denenmedi
  ([TEST-PLANI.md](../TEST-PLANI.md)).
- **`FileGate` artık veri klasörü dışına yazar.** Üçüncü katman (yazma çiti,
  Faz 6) bu yüzden yalnızca veri klasörünü değil, testin kendi yaptığı klasörleri de
  ([ADR 0004](0004-sandbox-yerine-filegate.md)) serbest bırakmak zorundadır.
  Koruma yine kapının kendisine, iki betik kuralına ve testlere dayanır; işletim
  sistemi zorlamaz.
- **LibreOffice başkasının programıdır.** Condu ona verdiği dosyanın bir
  kopyasıdır ve süre sınırıyla sarılıdır, ama içinde ne yaptığına karışamaz.
  Onsuz tablo ve sunum dönüştürülmez.
- **Ekran Kaydı verilince yeniden başlatma gerekir** ve macOS'in bu izni
  yeniden derlemede unutabilmesi nedeniyle bir kullanıcının bunu birden çok kez
  yapması gerekebilir.
- **Word dosyası eksik kalır:** AppKit'in okuyucusu metin, yazı tipi, renk, liste
  ve basit tabloyu alır; içindeki resimleri, başlık/altbilgiyi, dipnotu ve sayfa
  düzenini almaz. MP3 hiç yazılmaz.
- Asıl dosyanın klasörü korunan bir yerdeyse (Masaüstü, Belgeler, İndirilenler)
  macOS bir kez klasör sorusu çıkarabilir; bu görülmedi.
- Çalıştırılabilir dosya yaklaşık 290 000 bayt büyüdü
  ([footprint.md](../footprint.md)); paket sınırın çok altındadır (3 243 KB).

## Değerlendirilen seçenekler

- **Ekranı Condu'nun kendisinin okuması** (ScreenCaptureKit ya da
  `CGWindowListCreateImage`). Kendi seçici arayüzünü, ekran numaralandırmasını
  ve piksel okumayı Condu'ya yazdırırdı; ScreenCaptureKit macOS 12.3 ile
  geldiği için hedefimiz 11.0'da bir yol da bırakmazdı; ve "Condu ekranı
  okumaz" sözü verilemezdi. İzin her durumda gerekirdi; kazanılan bir şey yok.
  Elendi; macOS'in kendi aracı kullanılır.
- **Sonuçları doğrudan hedef klasörde, yerinde yazmak** (çerçeveye hedef
  adı vermek). Kapıyı atlar, yarıda kalan iş kullanıcının klasöründe yarım dosya
  bırakır ve aynı adı başka bir program yaparsa ezer. Elendi; iş klasörü ve
  `deliver`.
- **Önce adın boş olduğuna bakıp sonra yazmak** (`fileExists` + taşı). Araya
  başka bir programın yaptığı aynı adlı dosyayı ezerdi. Elendi; `RENAME_EXCL` ve
  `COPYFILE_EXCL`.
- **Her seferinde bir kaydetme penceresi** (`NSSavePanel`). Her dönüşüm bir
  pencereye ve ek bir tıklamaya bağlanırdı; bir klasördeki on dosyayı çevirmek on
  pencere olurdu. Elendi; sonuç asıl dosyanın yanına gider, klasör
  yazılamıyorsa bir kez klasör seçtirilir.
- **Sabit bir çıktı klasörü** (Condu'nun kendi klasöründe ya da Resimler'de
  "Condu" diye). Sonuç asıl dosyadan koparılırdı ve kullanıcı onu aramak zorunda
  kalırdı; veri klasörü de kullanıcının dosyalarının yeri olmaktan çıkardı.
  Elendi.
- **Asıl dosyanın üzerine yazmak ya da onu değiştirmek.** Kullanıcının verdiği
  söze aykırı ("asıl dosya değişmez, hiçbir şey ezilmez"). Elendi.
- **`/bin/sh -c` ya da bir kabuk betiği ile program başlatmak.** Bir dosya adı
  komut olabilirdi. Elendi; tam yol ve dizi olarak bağımsız değişkenler.
- **Programı `PATH`'te aramak.** Aranan yere başka bir şey konabilir. Elendi;
  sabit yer ve başlatmadan önce sahibine ve izinlerine bakmak.
- **Başlatılacak programın adını çağıranın vermesi.** Liste kodda tek yerde
  okunamaz olurdu. Elendi; `RunTool` bir `enum`'dur.
- **LibreOffice'i pakete koymak ya da Condu'nun indirmesi.** Yüzlerce MB; 10
  MB sınırını ve "internete kendiliğinden sormaz" sözünü bozardı. Elendi.
- **Tablo ve sunum için kendi okuyucumuzu yazmak.** Büyük bir iş; kalitesi
  LibreOffice'in çok altında kalırdı. Elendi.
- **MP3 kodlayıcısı taşımak.** Üçüncü taraf kod ve boyut. Elendi; seçenek soluk.
- **Office'i gizli bir süreçte sürmek** (kaynak projenin Windows'taki yolu).
  Kullanıcının kendi Office'ine bağımlı olurdu. Elendi.
- **İzni sekme açılınca istemek ya da izin verildiğini saklamak.** [ADR
  0007](0007-izinler-ve-sistem-erisimi.md)'nin bulduğu hata: ada son kullanılan
  sekmede açılır ve macOS izni yeniden derlemede unutur. Elendi.
- **Dönüştürücüyü uçtan uca testlerde de betikli bırakmak.** Dosyaların gerçekten
  doğru çıkıp çıkmadığını yalnızca gerçek dönüştürücü gösterir ve uydurma
  dosyalar kullanıcının verisine dokunmaz. Elendi; yalnızca runner betikli.
