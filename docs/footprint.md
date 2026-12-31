# Ayak izi

Condu'nun diskte, bellekte ve işlemcide ne kadar yer tuttuğu. Bu sayfada
yalnızca ölçülmüş sayılar durur; ölçülmeyen şey "ölçülmedi" diye yazılır.

Ölçüm makinesi: MacBook Air M2 (Mac14,2), macOS 26.3.1. Derleme: sürüm
(`release`), yalnızca arm64. Faz 5 sonuna kadarki ölçümler geçici imzalı
derlemelerindir.

## Disk

Sınır: **10 MB (10 240 KB)**. `scripts/check-size.sh` hem dosya boyutlarının
toplamını hem diskte kaplanan yeri ölçer; ikisinden biri sınırı aşarsa
`make gates` düşer.

| Derleme | Dosyalarda | Diskte | Sınırın yüzdesi (diskte) |
|---|---|---|---|
| Faz 1 sonu (commit `7a8e767`) | 1 558 KB | 1 592 KB | %16 |
| Faz 2 sürerken, Notlar + Todo + Takvim (commit `1ed880c`) | 1 762 KB | 1 840 KB | %18 |
| Faz 2 sonu, sekiz sekme (commit `19adae0`, kapı ölçümü) | 2 049 KB | 2 128 KB | %21 |
| Faz 3 sonu, dokuz sekme ve ağ (fazı kapatan commit, kapı ölçümü, 17 Aralık 2026) | 2 446 KB | 2 524 KB | %25 |
| Faz 4 sonu, on dört sekme ve Mac'ten gelen pop-up'lar (fazı kapatan commit, kapı ölçümü, 17 Aralık 2026) | 2 913 KB | 2 992 KB | %29 |
| Faz 5 sonu, on beş sekmenin hepsi: Araçlar (fazı kapatan commit, kapı ölçümü, 18 Aralık 2026) | 3 243 KB | 3 320 KB | %32 |
| Faz 6 kapısı: ayarların hepsi, on bir dil, güncelleme (kapı ölçümü, 23 Aralık 2026) | 2 896 KB | 2 980 KB | %29 |

Faz 5 kapısından beri paket küçüldü. Faz 6'dan önceki gözden geçirmenin
sonunda (commit `d30ef7a`, 23 Aralık 2026) 2 947 KB dosyalarda, 3 028 KB
diskteydi: dışa açılan simgeler artık bağlayıcıda atılıyor. Faz 6 kapısında
çalıştırılabilir dosya 2 175 376 B (Faz 5 kapısında 2 438 208 B), dil
dosyaları 334 880 B'tır (gözden geçirmenin sonunda 439 288 B; Condu'nun hiçbir
metninin kullanmadığı satırlar çıkarıldı, on dile Condu'nun kendi metinleri
eklendi). Pakette 35 dosya var; uyumluluk denetimi yine "50 public kitaplık"
dedi.

Faz 5 sonundaki sayılar faz kapısında `make gates` ile ölçüldü; uyumluluk
denetimi "yalnızca arm64, macOS 11.0 ve sonrası, 50 public kitaplık" dedi (Faz 4
sonunda 43'tü; Faz 4'ün sonrasındaki düzeltmelerle 45'e çıkmıştı). Beş yeni
kitaplık Swift'in AVFoundation ve PDFKit katmanlarıdır; hepsi macOS'in kendi
parçasıdır ve pakete girmez. Hangi beşinin hangisi olduğu tek tek
karşılaştırılmadı.

Faz 4 sonundaki sayılar faz kapısında `make gates` ile ölçüldü. Aynı koşuda
uyumluluk denetimi "yalnızca arm64, macOS 11.0 ve sonrası, 43 public kitaplık"
dedi (Faz 3 sonunda 39, Faz 2 sonunda 38'di). Bugünkü listede Faz 4'ün
kullandığı CoreLocation ile Swift'in Core Audio, CoreLocation ve I/O Kit
katmanları da var; dört yeni kitaplığın hangileri olduğu tek tek
karşılaştırılmadı. Hepsi macOS'in kendi parçasıdır; hiçbiri pakete girmez.

Parçaların dökümü Faz 5 kapı ölçümündeki derlemeden okundu (`build/Condu.app`,
33 dosya; 3 243 KB dosyalarda, 3 320 KB diskte; Faz 4'te de 33 dosya ve
çalıştırılabilir dosya 2 102 624 B, dil dosyaları 429 774 B idi):

| Parça | Boyut |
|---|---|
| Çalıştırılabilir dosya (`Contents/MacOS/Condu`) | 2 438 208 B |
| Dil dosyaları (`Resources/lang`, 11 dosya) | 432 512 B |
| Uygulama simgesi (`AppIcon.icns`) | 412 238 B |
| Marka simgeleri ve lisans dosyası (`Resources/brands`, 17 dosya) | 27 213 B |
| İmza, `Info.plist`, `PkgInfo` | 11 241 B |

Çalıştırılabilir dosyanın büyümesi:

| Aşama | Boyut | Artış |
|---|---|---|
| Faz 1 sonu (ada kabuğu) | 738 048 B | |
| + Notlar, Todo, Takvim | 915 904 B | yaklaşık 178 000 B |
| + Arama, AI, Raf, Pano, Widget'lar, SVG okuyucu, kısayol, mühür | 1 221 120 B | yaklaşık 305 000 B |
| + Faz 3: ağ, takvim dosyası ve tekrar kuralları, saat dilimi tablosu, hava durumu, Duvar Kağıtları, resimden renk, şarkı sözleri | 1 627 872 B | yaklaşık 407 000 B |
| + Faz 4: Müzik, Hızlı Kontroller ve altı bağdaştırıcısı, Mac'ten gelen pop-up'lar, Görev Yöneticisi, Ekran süresi, Bildirimler | 2 102 624 B | yaklaşık 475 000 B |
| + Faz 4'ün sonrasındaki düzeltmeler (ölçüm: Faz 5 başlarken) | 2 148 224 B | yaklaşık 46 000 B |
| + Faz 5: Araçlar, `Run.swift`, ekran görüntüsü, dönüştürücü (resim, ses, film, belge, LibreOffice), `FileGate` teslimi | 2 438 208 B | yaklaşık 290 000 B |

Faz 3 pakete yeni bir kaynak dosyası eklemedi; büyüyen yalnızca çalıştırılabilir
dosya ve altı yeni satırla Türkçe dil dosyasıdır (485 B). Gökyüzü resimleri
kodla çizilir, dosya değildir; ağ için dış kitaplık yoktur (`URLSession`
sistemin parçasıdır).

Faz 4 de pakete yeni bir kaynak dosyası eklemedi: büyüyen çalıştırılabilir
dosya ve 32 yeni satırla Türkçe dil dosyasıdır (dil dosyaları toplamı
2 851 B arttı). Sekmelerdeki grafikler, çubuklar ve kutucuklar kodla çizilir;
uygulama simgeleri macOS'ten istenir, pakette durmaz. Ses, Wi-Fi, Bluetooth,
süreç ölçümü, AppleScript ve SQLite için dış kitaplık yoktur; hepsi sistemin
parçasıdır.

Faz 5 de pakete yeni bir kaynak dosyası eklemedi (Araçlar'ın arayüzü kodla
çizilir): büyüyen çalıştırılabilir dosya ve 15 yeni satırla Türkçe dil
dosyasıdır (dil dosyaları toplamı 2 738 B arttı). Dönüşüm için dış kitaplık
yoktur; ImageIO, AVFoundation, PDFKit ve AppKit sistemin parçasıdır, LibreOffice
pakete girmez (kullanıcı kendisi kurarsa ona dokunulur).

On beş sekme ve Faz 3–5'in diğer parçaları çalıştırılabilir dosyaya Faz 1
sonundan beri toplam yaklaşık 1 700 000 bayt ekledi (738 048 B'tan
2 438 208 B'a).

Depodaki `docs/pictures/` klasörü (README'nin görselleri, 45 dosya, diskte
12 940 KB, 31 Aralık 2026) uygulama paketine girmez ve bu sınıra sayılmaz.

### Veri klasörü

Faz 5 veri klasörüne **kalıcı** bir şey eklemedi. Ekran görüntüleri ve
dönüştürülmüş dosyalar kullanıcının kendi klasörlerine yazılır (Resimler,
asıl dosyanın yanı) ve Condu onları bir daha tutmaz ya da saymaz. Bir iş sürerken
geçici klasörün altında Condu'ya ait bir iş klasörü bulunur ve iş bitince
silinir; boyutu ölçülmedi, işin dosyasına bağlıdır. Bir çıkış ortada
bırakırsa bir günden eski iş klasörleri Araçlar sekmesi başlarken silinir.
Tek yeni ayar anahtarı `[screenshots] folder`, `copy` ve `sound`dur
(`config.toml` içinde).

Faz 4 veri klasörüne iki küçük dosya ekledi; boyutları ölçülmedi, yalnızca
kuralları bellidir: `screentime.json` (en çok 14 gün; gün ve uygulama başına
iki sayı ve uygulama başına bir yol) ve `controls.json` (bir
işaret). Bildirimler, çalan parça, kapaklar ve sözler diske yazılmaz.

Faz 3 ile uygulama veri klasörüne resim de yazar (`wallpapers/`). Bunun boyutu
ölçülmedi; yalnızca kurallar bellidir: Condu'nun masaüstüne koyduğu resimlerden
en yeni 12'si (ve bir ekranın gösterdiği) kalır, her biri en büyük ekranın
piksel boyutunda bir JPEG'dir; küçük kartlar (hizmetten geldiği gibi, her biri
en çok 4 MB) yalnızca bir bölüm onları listelediği sürece durur. Takip edilen takvimlerin
etkinlikleri diske yazılmaz.

Dökümdeki sayılar var olan derlemenin dosyalarından okundu.

### İndirilecek paket (23 Aralık 2026)

`make package` ile, imza anahtarı olmadan (akış dosyası yazılmadı), yerel
sertifikayla imzalı derlemeden: uygulama 2 830 KB dosyalarda, 2 912 KB diskte
(testlerin denetim kanalı bu derlemede yoktur); `Condu-0.1.0.zip`
1 541 366 B, `Condu-0.1.0.dmg` 1 618 271 B.

## Bellek ve işlemci

### Kapalı, açık, yeniden kapalı (23 Aralık 2026)

`scripts/measure.sh` (`make measure`) ile, `d30ef7a` commit'inin yerel
sertifikayla imzalı sürüm derlemesinde, art arda üç koşuda ölçüldü. Sayılar üç
koşunun en düşüğü ve en yükseğidir. Makine o sırada kullanımdaydı ve başka
derlemeler ve testler de çalışıyordu.

| Durum | Bellek | En yüksek bellek | Yerleşik | İşlemci (60 sn'de) | Bir çekirdeğin yüzdesi | Uyanma (saniyede) | İş parçacığı |
|---|---|---|---|---|---|---|---|
| Kapalı, yeni başlamış (gerçek uygulama) | 14,4–16,9 MB | 14,5–17,0 MB | 74,0–74,9 MB | 0,017–0,040 sn | %0,03–0,07 | 1,4–1,6 | 6–7 |
| Betikli: kapalı, yeni başlamış | 13,9–14,0 MB | 14,1–16,4 MB | 66,6–73,9 MB | 0,009–0,016 sn | %0,02–0,03 | 1,4–1,5 | 3–5 |
| Betikli: Görev Yöneticisi açık | 29,6–30,0 MB | 50,8–51,1 MB | 87,9–93,4 MB | 0,200–0,228 sn | %0,33–0,38 | 2,0–2,2 | 5 |
| Betikli: kapanalı bir dakika olmuş | 30,0–30,2 MB | 50,8–51,1 MB | 83,0–91,1 MB | 0,012–0,024 sn | %0,02–0,04 | 1,4–1,5 | 5–6 |

- **Nasıl okundu.** Her satır 60 saniyelik bir aralıktır. İşlemci süresi ve
  uyanma, çekirdeğin bu süreç için tuttuğu sayaçların (`proc_pid_rusage`)
  aralığın başı ile sonu arasındaki farkıdır. Bellek ve iş parçacığı aralığın
  sonunda okundu. "Bellek" fiziksel ayak izidir: `footprint` komutunun yazdığı
  sayı. En yüksek bellek süreç başladığından beridir. Yerleşik bellek `ps`'ten
  gelir ve başka uygulamalarla paylaşılan sistem kitaplıklarını da sayar. MB
  burada 1024 × 1024 bayttır.
- **Aralıklar.** Yeni başlamış uygulama önce 20 saniye bekletildi. Sekme
  açıldıktan 5 saniye, kapandıktan 60 saniye sonra ölçüm başladı.
- **Gerçek uygulama** boş bir veri klasörüyle ve varsayılan ayarlarla çalıştı;
  yalnızca iki kısayolu kapalıydı ve kendi panosuna bakıyordu. Ekran süresinin
  15 saniyelik bakışı ve panonun 0,7 saniyelik bakışı bu sayıların içindedir.
  Erişilebilirlik izni yoktu: izin verilmişse eklenen saniyelik bakış bu
  sayılarda yoktur.
- **"Betikli" satırlar alt sınırdır.** Bir sekme dışarıdan yalnızca test
  kanalıyla açılabilir ve o zaman Mac'i okuyan her parçanın yerinde bir vekil
  durur. Ada, çizim ve zamanlayıcılar gerçektir; Görev Yöneticisi'nin
  süreçleri okuması ile Ekran süresinin bakışı gerçek değildir, açılma
  animasyonu hiç yoktur. Listede altı uydurma uygulama vardı.
- **Bellek sekme kapanınca geri gelmiyor:** ilk açılış yaklaşık 16 MB ekliyor.
  Bu sızıntı değil, bir kerelik bir bedel gibi görünüyor. Aynı gün elle, bir
  kez bakıldı (`footprint`, betikli): başlangıçta 16 MB, Todo bir kez açılıp
  kapanınca 31 MB, ardından Görev Yöneticisi bir kez açılıp kapanınca 32 MB, on
  kez açılıp kapanınca yine 32 MB. Eklenenin yaklaşık 10 MB'ı grafik belleğidir
  (`IOSurface`, `IOAccelerator`), 4 MB'ı uygulamanın kendi ayırdığı bellektir.

Hâlâ ölçülmeyenler:

- Gerçek uygulamada (hiçbir vekil olmadan) ada açıkken bellek ve işlemci:
  **ölçülmedi.** Olağan kipte bir sekmeyi betikten açmanın yolu yoktur; imleç
  ya da kısayol gerekir. Süreçlerin gerçekten okunduğu ve animasyonun oynadığı
  ölçüm aşağıdadır (25 Aralık 2026).
- İmleç açık adanın üstünde gezerken işlemci kullanımı: **ölçülmedi.** Test
  kanalının adası imleci dinlemez. (Her harekette değil, yalnızca imlecin
  üstünde durduğu bölge değişince yeniden çizilir.)
- Öbür sekmeler, pencere sunucusunun payı (çubuklar dışında), enerji ve pil:
  **ölçülmedi.** `powermetrics` yönetici hakkı ister.

### Görev Yöneticisi, süreçler gerçekten okunurken (25 Aralık 2026)

Bir kullanıcı macOS 14'te Görev Yöneticisi'nde Condu'nun kendi satırında 126 MB
ve %2,4 gördüğünü bildirdi. Ölçüm için `6d905e2` commit'inin geçici bir
kopyasında tek satır değiştirildi: test kipinde süreç kaynağı vekil değil,
gerçeğidir (`MacProcesses`); öbür kaynaklar yine vekildir. Sekme test kanalıyla
açıldı; animasyonlu açılış kanalın `hover` komutuyladır. Sayılar çekirdeğin
süreç sayaçlarıdır (`proc_pid_rusage`). Makinede o sırada 583 süreç vardı;
listede 216 satır, bunların 48'i uygulamaydı. İşlemci bir çekirdeğin yüzdesidir.

| Durum | Bellek | İşlemci |
|---|---|---|
| Kapalı, yeni başlamış | 13,2–13,9 MB | %0,0–0,1 |
| Görev Yöneticisi açık, 30–40 sn (beş koşu) | 51–54 MB | %2,57–2,69 |
| Aynısı, adlar yalnızca gerektiğinde sorulurken (iki koşu) | 48–53 MB | %2,49–2,59 |
| Animasyonlu açılışın ilk saniyesi (iki koşu) | 61–62 MB'a kadar | 0,29–0,31 sn |
| Kapandıktan 4 sn sonra | 26 MB | %0,1 |
| On dört öbür sekme birer kez açıldıktan sonra, kapalı | 42 MB | |
| Ardından Görev Yöneticisi açık | 63–64 MB | |

- **Öbür sekmeler** ilk açılışta yaklaşık 1 MB ekler (26 MB'tan 41 MB'a, on dört
  sekme); Görev Yöneticisi açıkken 20 MB kadar daha ekler ve kapanınca geri
  verir. Bu 20 MB grafik belleğidir (`footprint`: `IOAccelerator` 7 MB'tan
  21 MB'a, `IOSurface` 5 MB'tan 10 MB'a). Simgeler çizilmeyince 3 MB azaldı,
  grafikler çizilmeyince değişmedi; liste kaydırılınca büyümedi (en çok 61 MB).
  Neden yalnızca bu sekmede olduğu bulunamadı.
- **Adların sorulması.** Her ölçümde sorulurken `launchservicesd` 40 saniyede
  0,19 sn işlemci süresi harcadı (iki koşu), yalnızca gerektiğinde sorulurken
  0,04–0,05 sn; sekme kapalıyken 30 saniyede 0,01 sn. Condu'nun kendi süresi
  ölçüm gürültüsünün içinde kaldı. Ayrı küçük bir programda, saniyede bir:
  312 süreci okumak ölçüm başına 6,9–7,6 ms, 48 uygulamayı sormak 0,9 ms
  işlemci süresi tuttu.
- **Bir ilk ölçüm yanıltıcıydı:** adlar hiç sorulmayınca işlemci tek koşuda
  %1,31 göründü; iki kez yinelenince %2,42 ve %2,45 çıktı (sorulurken %2,58 ve
  %2,64). Tek koşuya güvenilmez.
- **126 MB görülmedi.** Ölçülen tek büyük sıçrama panodandır: ekran boyutunda
  (2940 × 1912) bir resim yalnızca TIFF olarak kopyalanınca bellek 17 MB'tan
  85 MB'a çıktı ve bir dakika kadar sonra 42 MB'taydı; aynı resim PNG olarak 14 MB'tan
  17 MB'a çıkardı. macOS 14'te hiçbir şey ölçülmedi.

### Açılışın bedeli ve saklanan resim (25 Aralık 2026, akşam)

Aynı bildirime ikinci bakış; yöntem yukarıdaki bölümle aynıdır (süreç kaynağı
gerçek, öbürleri vekil; animasyonlu açılış `hover` komutuyla). Her sayı en az
iki koşudan gelir; makine sakindi (yük ortalaması 2–3).

**Bildirilen %2,4 açılışın kendisidir.** `5219be2` derlemesinde, animasyonlu bir
açılıştan sonra Condu'nun kendi satırı üç denemede sırayla %4,9–5,8, %1,5–1,9,
sonra %0,24–0,33 gösterdi (Mac'in payı, 8 çekirdek). Bildirilen görüntüde dört
grafik de dümdüz ve yalnızca sonda bir basamak var: ikinci okumada alınmış.

**Açılışın işlemci süresi.** İmleç geldikten sonraki 1,3 saniyede, bir koşuda
beş açılışın ortalaması, dörder koşu:

| Sekme | Önce (`5219be2`) | Sekme bir kez resme çizilince |
|---|---|---|
| Notlar | 0,246–0,262 sn | 0,165–0,174 sn |
| Görev Yöneticisi (ilk iki ölçümü de bu aralıktadır) | 0,307–0,327 sn | 0,200–0,202 sn |

- Bir açılışın yaklaşık 34 karesi resmi gösterir. Görev Yöneticisi bir açılışta
  üç resim yapar: ilk iki ölçümü o sırada gelir ve yeniden çizim ister.
- **Tavan:** sekme o karelerde hiç çizilmeyince açılış 1,6 saniyelik aralıkta
  0,053–0,060 sn tuttu (aynı aralıkta önce 0,267–0,275 sn). Aradaki fark resmin
  her karede gösterilmesidir.
- **Denenip alınmayanlar** (hepsi geçici kopyada): resmi pencerenin renk
  uzayında yapmak (Notlar 0,199–0,207 sn, Görev Yöneticisi 0,239–0,255 sn: daha
  kötü), aygıt renkleriyle yapmak (0,170–0,176 ve 0,196–0,201 sn: aynı),
  yumuşatmadan göstermek (aynı), görünümün kendi bağlamından bir `CGLayer`
  (0,223–0,236 ve 0,280 sn: daha kötü).
- **Resim canlı çizimle aynı görünüyor mu:** küçük bir deneme penceresinde aynı
  yazılar bir kez doğrudan, bir kez resimden çizildi ve pencere geri okundu:
  295 680 örneğin 1 465'i 2'den çok, en çok 9 (255 üzerinden) ayrıydı. Yazı
  yumuşatması resimde kapatılınca fark 255'e çıktı; kapatılmadı. Gerçek adada
  gözle bakılmadı.
- Durağan hâl ve bellek bu değişiklikle aynı kaldı (sekme açıkken 52–57 MB, en
  yüksek 65–66 MB, iki derlemede de).

**Sık çizilen sekmenin grafik belleği.** Yukarıdaki bölümde nedeni bulunamayan
20 MB Görev Yöneticisi'ne özgü değildir: Arama'ya yazarken de bellek 43 MB'tan
59–63 MB'a çıktı, yazma bitince 46 MB'a indi. macOS'in hızlandırılmış çiziminin
tamponlarıdır. Geçici kopyada çizim kendi bitmap'imize yapılıp katmana verilince
(`layer.contents`) Görev Yöneticisi açıkken bellek 52–54 MB'tan 25–26 MB'a, en
yüksek 62–65 MB'tan 33–34 MB'a indi; ama açılış 0,34–0,36 sn (önce 0,27),
kapanış 0,19–0,25 sn (önce 0,055) tuttu. Alınmadı.

Bu tamponlar yalnızca Retina ekranda vardır. Aynı derleme, Görev Yöneticisi
12 sn açıkken: yerleşik ekranda (2×, 560 × 292 puan) 49 MB (`IOAccelerator`
20 MB, `IOSurface` 5 MB), dış ekranda (ASUS 1920 × 1080, 1×, 560 × 260 puan)
22 MB (`IOAccelerator` 16 KB, `IOSurface` yok); `MALLOC_SMALL` ikisinde 13–14 MB.
Kullanıcı kendi Condu'sunda aynı farkı gördü: yerleşik ekranda 70–80 MB, dış
ekranda 50–60 MB.

**Çürüyen şüpheler.** Simgeler: Arama'da 107 farklı uygulama simgesi
gösterildikten sonra kalan artış 3,5 MB. Süreç okuma: ayrı küçük bir programda
bakış başına 4,7–4,8 ms (525 sürecin 331'i okunabiliyordu); her sürecin yolu
hatırlanınca 2,4 ms. Yapılmadı.

### Tuval kendi yüzeylerine çizince (26 Aralık 2026, gece yarısı)

Yukarıdaki iki bulgunun (sık çizilen sekmenin grafik belleği, yalnızca Retina
ekranda) üzerine tuval AppKit'in `draw` yolundan alındı: pencerenin piksel
boyutunda `IOSurface`'lere çizer ve katmanına verir. Yöntem aynıdır (süreç
kaynağı gerçek, öbürleri vekil). `1ef2281` ile bu değişiklik art arda, dörder
koşu, yerleşik Retina ekranda, makine sakinken (yük ortalaması 1,8–4,1). Bir
koşu: Görev Yöneticisi 12 sn açık, üç kaydırma, Notlar, Arama'ya sekiz yazış,
beş animasyonlu açılış ve kapanış.

| | `1ef2281` | Kendi yüzeyleri |
|---|---|---|
| Yeni başlamış | 13 MB | 13 MB |
| Görev Yöneticisi açık | 52 MB | 26 MB |
| Notlar açık (kaydırmalardan sonra) | 33 MB | 30–31 MB |
| Sonunda kapalı | 31–32 MB | 26–27 MB |
| Koşunun en yükseği | 78–79 MB | 48–49 MB |
| Durağan işlemci (bir çekirdeğin yüzdesi) | %2,71–2,93 | %2,22–2,41 |
| Bir açılış (Görev Yöneticisi, 1,3 sn) | 0,202–0,209 sn | 0,163–0,168 sn |
| Bir kapanış (1,5 sn) | 0,128–0,141 sn | 0,113–0,122 sn |
| Kayan liste (1,4 sn) | 0,341–0,350 sn | 0,283–0,291 sn |
| Arama'ya sekiz yazış | 0,22–0,24 sn | 0,24–0,25 sn |

- **İlk hâli titriyordu.** İki yüzey körlemesine sırayla kullanılıyordu;
  kullanıcı açar açmaz yanıp sönme ve kaydırırken titreme gördü. Sayılınca:
  386 çizimin 317'si pencere sunucusunun hâlâ elinde tuttuğu yüzeye yapılmıştı
  (açılışın 38 karesinin 34'ü). Şimdi bir çizim ne katmana en son verilen
  yüzeyi ne de sunucunun tuttuğunu alır: 772 çizimin 0'ı; hareket sırasında en
  çok 4 yüzey gerekti. O ilk hâlin sayıları (yedi ve altı koşu) daha düşüktü,
  çünkü yalnızca iki yüzey vardı: Görev Yöneticisi açık 23 MB, Notlar 24–26 MB,
  en yüksek 42–43 MB; işlemcide fark yoktu.
- **Titremeyi ekrandan okuyarak gösteremedim:** küçük bir deneme penceresi iki
  yolla saniyede 60 kez çizilip başka bir iş parçacığından 640–710 kez geri
  okundu; körlemesine yolda 388'e varan çizim kullanımdaki yüzeye gittiği hâlde
  yarım çizilmiş tek kare okunmadı. Kanıt sayımdır ve kullanıcının gözüdür.
- **Yola nasıl gelindi** (hepsi geçici kopyada, olağan yolla eşli):
  her çizimde yeni bir bitmap ve `CGImage` belleği indirdi ama açılışı
  0,35–0,43 sn'ye, kapanışı 0,21–0,23 sn'ye çıkardı; iki yüzey belleği aynı
  indirdi, durağan işlemciyi ve kaydırmayı düşürdü, ama açılış 0,201 sn'den
  0,268 sn'ye çıktı (dört çift).
- **Açılışın bedeli saklanan resimdi.** Bir açılışın kareleri resimsiz
  0,066–0,084 sn, resimle 0,330–0,367 sn tuttu: 1120 × 584 piksellik resmin her
  karede opaklıkla yüzeye basılması. Resmin piksel düzenini yüzeyinkiyle
  eşlemek, yumuşatmayı kapatmak, kırpmayı dikdörtgen yapmak bunu değiştirmedi.
  Resim tuvalin üstünde kendi katmanına alındı; opaklığını ve adanın şekline
  kırpılmasını pencere sunucusu yapar. Üstteki tablo bu hâlidir.
- **Bellek başka bir sürece taşınmadı** (iki yüzeyli hâlde ölçüldü): pencere
  sunucusunun belleği (`top`) ada açılınca iki yolda da 472 MB'tan 482 MB'a
  çıktı (dört çift), işlemci süresi 15 saniyede 4,6–5,9 sn ile ayırt edilemedi.
  Sistem genelindeki grafik belleği (`ioreg`, `IOAccelerator`) Condu hiç
  çalışmazken de 279–500 MB arasında oynadı: ölçülemedi.
- **Ekrandaki görüntü:** küçük bir deneme penceresinde aynı yazılar doğrudan,
  bir `CGImage` ve bir `IOSurface` katman içeriği olarak çizilip pencere geri
  okundu: yüzey doğrudan çizimden Retina ekranda en çok 10 (295 680 örneğin
  718'i 2'den çok), 1080p ekranda en çok 12 (73 920'nin 3 699'u) ayrıydı; üstü
  üstteydi.
- **Dayanıklılık testi** (91 tur, başı ile sonu arası; sınır 4 MB), makine
  yüklüyken, iki yüzeyli hâlde: `1ef2281` 0,2 ve 3,7 MB, değişiklik 4,7, −1,7
  ve −2,1 MB.
- **Ölçülmeyenler:** dış ekranda işlemci (orada bu tamponlar zaten yoktu;
  ölçüm sırasında ekran bağlı değildi), macOS 11–15.

### Pano, günlük duvar kağıdı, ekran görüntüsü (25–26 Aralık 2026)

Gerçek uygulamada görülen ve yukarıda nedeni bulunamayan yüksek değerlerin
(16 saatte 129 MB, başlar başlamaz 94 MB) peşinden yapılan ölçümler. Hiçbiri
için kod değişmedi; sayılar neyin kaçınılmaz, neyin azaltılabilir olduğunu
göstermek içindir. Pano ölçümleri `1ef2281` derlemesinde, kendi adlı panosunda
ve uydurma resimlerle yapıldı; başlangıç 15–17 MB'tır.

**Yerel bir uygulama resmi TIFF olarak kopyalar.** `NSImage` olağan yolla
panoya yazılınca (`writeObjects`) panoda yalnızca TIFF vardır ve PNG istenince
hiçbir şey dönmez; PNG yazılınca macOS TIFF'i de sunar ve Condu PNG'yi alır.

| Kopyalanan | Panodaki veri | En yüksek | 30 sn sonra | İşlemci |
|---|---|---|---|---|
| 800 × 600, TIFF | 1,9 MB | 23 MB | 17 MB | 0,04 sn |
| 1920 × 1080, TIFF | 8,1 MB | 42 MB | 26 MB | 0,07 sn |
| 2940 × 1912 (Retina ekran), TIFF | 22,0 MB | 86–91 MB | 43–48 MB | 0,13–0,24 sn |
| 4032 × 3024 (12 MP fotoğraf), TIFF | 47,6 MB | 175–178 MB | 82–85 MB | 0,39–0,73 sn |
| 5120 × 2880, TIFF | 57,6 MB | 196 MB | 85 MB | 0,51 sn |
| 2940 × 1912, PNG | 3,2 MB | 21 MB | 21 MB | 0,05 sn |
| 4032 × 3024, PNG | 16,6 MB | 50 MB | 34 MB | 0,06 sn |

- **Baytlar, resim panoda durdukça süreçte kalır.** 12 MP fotoğraftan sonra
  bellek 45 saniye 84 MB'ta kaldı, sonra 64–66 MB'a indi ve izlenen 120 saniye
  boyunca orada durdu (`heap`: 46,5 MB'lık tek blok; `footprint`: `MALLOC_LARGE`
  63 MB). 20. saniyede panoya birkaç sözcük kopyalanınca 35. saniyede 64 MB'a,
  45. saniyede 18 MB'a indi. Bir fotoğraftan 12 saniye sonra bir ikincisi
  kopyalanınca 90 MB'tan 108 MB'a çıktı: bir dakika içindeki kopyalar üst üste
  biner.
- **Bu AppKit'in önbelleğidir.** Küçük bir programda aynı TIFF dört yolla
  okundu ve okuyan hiçbir şey tutmadı: `data(forType:)`, `NSPasteboardItem`,
  `propertyList` ile okuyunca süreç 5 MB'tan 54 MB'a çıktı ve bir dakika sonra
  da oradaydı; `NSImage` olarak okuyunca 104 MB, bir dakika sonra 57 MB;
  yalnızca türler okununca 8 MB. Pano değişince 8 MB'a indi.
- **İşe yaramayanlar** (uygulamada, 12 MP): otomatik bırakma havuzu ve
  `CGImageDestinationAddImageFromSource` ile en yüksek 176–178 MB, kalan
  84–86 MB (aynı); `kCGImageSourceShouldCache` kapalıyken de aynı.
- **Sıçramanın 96 MB'ı okumanın kendisidir** (TIFF'in iki katı; küçük programda
  okuduktan hemen sonra 101 MB), gerisi saklanacak dosyanın yapılması:

| Saklanan (12 MP; Retina ekran) | Eklediği bellek | İşlemci | Diskte |
|---|---|---|---|
| Bellekte PNG (bugünkü) | 66 MB; 28 MB | 0,32 sn; 0,08 sn | 16,2 MB; 3,1 MB |
| PNG doğrudan dosyaya | 48 MB; 23 MB | 0,32 sn; 0,08 sn | 16,2 MB; 3,1 MB |
| TIFF'in kendi baytları | 0; 0 | 0,01 sn; 0,00 sn | 46,5 MB; 21,4 MB |
| LZW'li TIFF | 69 MB; 29 MB | 0,38 sn; 0,11 sn | 19,9 MB; 4,1 MB |
| Baytların zlib ile sıkıştırılması | 15 MB; 5 MB | 1,00 sn; 0,24 sn | 13,1 MB; 2,8 MB |
| Baytların LZFSE ile sıkıştırılması | 18 MB; 8 MB | 3,15 sn; 0,69 sn | 14,2 MB; 3,6 MB |

`[clipboard] max_images_mb = 0` iken resmin baytları hiç okunmaz.

**Günlük duvar kağıdı, yeni günün ilk açılışında.** Kullanıcının Condu'su
26 Aralık'ta 00:15:40'ta başladı, 00:15:41'de `wallpapers/` içine 2,3 MB'lık
yeni resim yazıldı ve iki saniye sonraki ilk okumada en yüksek bellek 94 MB'tı
(o an 31 MB). 16 saat çalışan kopyanın 129 MB'lık en yükseği de aynı işe
uyuyor: dosya 25 Aralık 00:00:02'de yazılmış. İndirilen resmi ekran boyutuna
(2560 × 1664) kesmenin (`PictureTools.cut`) bedeli, küçük bir programda:

| Kaynak resim | Bugünkü yol | Küçültülmüş çözme (`Thumbnail`) | Önbelleksiz çözme |
|---|---|---|---|
| 2560 × 1664 (JPEG 1,5 MB) | +31 MB, 0,08 sn | +49 MB | +32 MB |
| 3840 × 2160 (JPEG 2,9 MB) | +65 MB, 0,19 sn | +84 MB | +63 MB |
| 5120 × 2880 (JPEG 5,2 MB) | +114 MB, 0,22 sn | +132 MB | +114 MB |

Günde bir kez, bir saniyeden kısa sürer ve geri verilir; daha ucuz bir yol
bulunamadı.

**Ekran görüntüsü panoya kopyalanınca** (`[screenshots] copy = true`) panodaki
verinin sahibi Condu'dur. Kendi koyduğu veriyi süreç tutar; küçük bir
programda:

| Panoya konan | Yazdıktan 3 sn sonra | Geri okuduktan sonra | Bir dakika sonra |
|---|---|---|---|
| 3 MB | 5 → 11 MB | 12 MB | 11 MB |
| 8 MB | 5 → 21 MB | 22 MB | 22 MB |
| 16 MB | 5 → 37 MB | 38 MB | 22 MB |

Kullanıcının o geceki son alan görüntüsü 0,1 MB'tı; tam ekran bir Retina
görüntüsünde bu 10–16 MB eder ve pano değişince geri verilir.

### Panodaki TIFF önce dosyaya (26 Aralık 2026)

Yukarıdaki pano ölçümünün üzerine. Sıçramanın bileşimi (12 MP, 47,6 MB TIFF):
macOS'in önbelleğindeki kopya, Condu'nun elindeki kopya, çözülmüş resim
(48,8 MB) ve bellekteki PNG (16,2 MB). Condu'nun kopyası, PNG yapılmadan önce
bir dosyaya yazılıp bırakılabilir. Küçük bir programda, en yüksek bellek
(okuma dahil), ikişer koşu:

| Yol | 12 MP | Retina ekran | 5120 × 2880 |
|---|---|---|---|
| Bugünkü: bayttan çöz, bellekte PNG | 165 MB | 76–77 MB | 186 MB |
| PNG doğrudan dosyaya | 147 MB | 71–72 MB | 176 MB |
| Baytlar önce dosyaya, PNG bellekte (alınan) | 118 MB | 55 MB | 130 MB |
| Baytlar önce dosyaya, PNG dosyadan dosyaya | 100 MB | 50 MB | 120 MB |

- Baytlar ancak kendi otomatik bırakma havuzları boşalınca gider: aynı havuzun
  içinde bırakılınca okumadan sonraki 98 MB yerinde kaldı ve en yüksek 147 MB
  oldu. `malloc_zone_pressure_relief` hiçbir şey değiştirmedi.
- Son yol alınmadı: bir çerçevenin dosyaya kendisinin yazması
  (`CGImageDestinationCreateWithURL`) dönüştürücünün dışında yasaktır
  (`make gates`), ve kalan fark PNG'nin kendisi kadardır.
- İşlemci süresi yollar arasında ayırt edilemedi; saklanan PNG aynıdır.

Uygulamada, `74cc0a3` ile bu değişiklik art arda, ikişer koşu, yerel bir
uygulamanın kopyaladığı gibi (yalnızca TIFF):

| Kopyalanan | Önce | Sonra | 20 sn sonra (ikisinde) |
|---|---|---|---|
| 1920 × 1080 | 40–41 MB | 32 MB | 24–29 MB |
| 2940 × 1912 | 84 MB | 63 MB | 36–42 MB |
| 4032 × 3024 | 171–172 MB | 126 MB | 64–79 MB |
| 5120 × 2880 | 194 MB | 137–138 MB | 81 MB |

Başlangıç 13–14 MB'tır. Kalan: okumanın kendisi (bir an için verinin iki
katı) ve resim panoda durdukça macOS'in tuttuğu tek kopya. Eski derlemenin bir
koşusunda (12 MP) 20 saniye sonra bellek hâlâ 171 MB'tı ve hiçbir şey
saklanmamıştı; yinelenmedi, nedeni aranmadı.

### Kaydırırken çizim (26 Aralık 2026)

Kullanıcı, Görev Yöneticisi'nin listesini her kaydırışında Condu'nun kendi
satırının %7–8'e sıçradığını gördü ve bunu süreçlerin okunmasına bağladı.
Ölçüm: geçici kopyada (süreç kaynağı gerçek) sekme açıkken 6 saniye boyunca
saniyede 60 kaydırma olayı gönderildi, bir trackpad gibi.

- **Süre çizime gidiyor, okumaya değil.** Kaydırma sırasında alınan çağrı
  örneğinde beklemeyen sürenin %84'ü ana iş parçacığı (çizim), %8'i süreçlerin
  okunması, %9'u öbür iş parçacıklarıydı. Çizimin içinde: dört kutucuk %26,
  liste satırları %26, sekme satırı %14; simgelerin tümü %19, yazıların tümü
  %19, listenin her çizimde yeniden sıralanması %4 (son üçü öbürleriyle
  örtüşür).
- **Saniyede 120'ye varan çizim.** Her tekerlek olayı kendi çizimini istiyordu;
  kayan listenin kare zamanlayıcısı da saniyede 60 kare çiziyordu, ve olayın
  istediği çizimde liste ilerlememişti bile.
- **İşlemci süresi bu ölçümde güvenilmezdi:** aynı iş, çalıştığı çekirdeğe ve
  makinenin yüküne göre bir çekirdeğin %17'si ile %85'i arasında okundu. Bu
  yüzden karşılaştırma yürütülen komut sayısıyla yapıldı (`proc_pid_rusage`,
  `ri_instructions`).

| 6 sn kaydırma | Önce (dört koşu) | Sonra (üç koşu) |
|---|---|---|
| Çizim | 354–720 | 361 |
| Yürütülen komut | 11,8–23,5 milyar | 9,8–10,1 milyar |
| Çizim başına | 32,7–34,6 milyon | 27,1–27,9 milyon |

"Sonra": kareler çizilirken istenen çizim sıradaki kareye biner; simgeler
rengiyle bir kez çizilip resim olarak saklanır; liste ölçüm başına bir kez
sıralanır. Ayrı ayrı (geçici kopyada, üçer koşu): yalnızca binen çizim 361
çizim ve 12,0–12,4 milyar komut; simge resimleri çizim başına %9, sıralama %3,
ikisi birlikte %16–18 azalttı. Kaydırırken değişmeyen parçaları (kutucuklar,
sekme satırı) hiç çizmemek denenmedi.

### Kaydırırken zemin (29 Aralık 2026)

macOS 27.3.1, 0.2.0'ın dalı, geçici kopyada gerçek süreçler, "Wallpaper" renkleri;
saniyede 60 kaydırma, 6 saniyelik koşular, komut sayısı `ri_instructions`'tan. Zemin
artık karıştırılmadan yazılır (`IslandController.draw`).

| Kaydırma | Önce (iki koşu) | Sonra (iki koşu) |
|---|---|---|
| Yürütülen komut, saniyede | 3,43 ve 3,46 milyar | 2,05 ve 2,09 milyar |
| Bir çekirdeğin yüzdesi | %29 | %23–24 |

- Önceki çizimin %38'i adanın şeklini doldurmaktı. Opak renklerde ("Automatic",
  "Black") aynı kaydırma zaten 2,1 milyardı.
- Dokunulmayan sekme bir çekirdeğin %3'üdür; 0.1.0'ın kodu aynı değerleri verir.
- Kalanın içinde: yazılar %27, bunun üçte birinden azı her yazı için yeniden kurulan
  yazı tipi; değişmediği hâlde her karede çizilen dört kutucuk %25. İkisi de denenmedi.
- Kullanıcının kendi kaydırmasında, düzeltmeden sonra: saniyede 1,9–2,2 milyar komut, bir
  çekirdeğin %43–51'i (Mac'in yaklaşık %6'sı); dokunulmazken %4, ada kapalıyken %0,1.

### Yeni görünümde her sekme (31 Aralık 2026)

macOS 27.3.1, 0.3.0'ın dalı. Her sekme test kanalıyla açıldı, 5 saniye dokunulmadı, 4 saniye
boyunca saniyede 60 kez kaydırıldı, kapatılıp yeniden açıldı. Test kipi uygulamaların ve
süreçlerin yerine uydurma bir liste koyduğundan `CONDU_LOOKS=mac` eklendi: Mac'e yalnızca bakan
kaynaklar gerçeğidir; Mac'i değiştirenler, müzik ve internet yine vekildir. `make measure` de
artık böyle ölçer. Üç Condu yan yana, tek koşu; komut sayısı `ri_instructions`'tan, saniyede
milyar. Son sütun, sekme yeniden açılırken ana iş parçacığının en uzun bekleyişidir (ms).

| Kaydırma | 0.2.0 | Önce | Sonra | Yeniden açılış |
|---|---|---|---|---|
| Ara | 2,85 | 2,38 | 0,73 | 25 → 20 |
| Duvar kâğıtları | 3,41 | 3,35 | 1,54 | 13 → 21 |
| Ekran süresi | 2,39 | 2,47 | 1,25 | 25 → 12 |
| Görev Yöneticisi | 1,94 | 1,99 | 1,23 | 13 → 11 |
| Dosya rafı | 0,94 | 1,29 | 0,81 | 15 → 11 |
| Takvim | 2,17 | 1,70 | 1,19 | 18 → 19 |
| Pencere öğeleri | 2,57 | 1,55 | 1,22 | 18 → 17 |
| Yapılacaklar | 0,90 | 1,15 | 0,91 | 9 → 13 |
| Bildirimler | 0,95 | 1,19 | 0,95 | 15 → 15 |
| Hızlı denetimler | 2,44 | 1,73 | 1,40 | 88 → 13 |
| Müzik | 0,88 | 1,06 | 0,87 | 15 → 11 |
| Araçlar | 2,10 | 1,30 | 1,08 | 16 → 13 |
| Pano | 1,30 | 1,39 | 1,20 | 16 → 16 |
| Notlar | 1,49 | 0,78 | 0,69 | 12 → 10 |
| Yapay zekâ | 1,19 | 1,41 | 1,32 | 17 → 18 |

- **Resimler** (uygulama simgesi, kapak, duvar kâğıdı) her çizimde yeniden açılıp ölçekleniyordu:
  Ara'nın çiziminin %61'i. Artık gösterildikleri boyda bir kez hazırlanır (`ReadyImage`).
- **Yazı tipleri** her yazı için yeniden kuruluyordu (Yapılacaklar'da %11); saklanır. Duvar
  kâğıtlarının bölüm adları da her çizimde ölçülüyordu.
- **Hızlı denetimler** açılırken macOS'e Wi-Fi'ı ve Bluetooth iznini soruyor, ada yanıtı
  bekliyordu. İkisi de arka planda sorulur; yanıt gelene kadar önceki durum görünür.
- Dokunulmazken: ada kapalı ve çoğu sekmede bir çekirdeğin %0,1'inden azı; Görev Yöneticisi
  %2,2 (süreçleri saniyede bir okumak), değişmedi. Bellek 25–33 MB, değişmedi.
- Fareyle açılıp kapanma 0,40'tan (0.2.0) 0,36 milyar komuta indi. Çubukların pencere
  sunucusuna eklediği bu kez bir çekirdeğin yaklaşık %2'siydi (sunucunun kendisi %43–46
  iken, dört tur; kaba): dokunulmadı.
- AppleScript'in ilk yüklenişi bu ölçümde yoktu: müzik vekildi. Aynı gün ayrı bir programda,
  betikler çalıştırılmadan yalnızca derletilerek ölçüldü (üçer koşu): ilk betik 40–78 ms, sonrakiler
  1 ms'nin altında. Ana iş parçacığı bunun için artık hiç durmaz: düğmeler ve karanlık mod arka
  planda birer Apple Event'tir. Orada kalan izin bakışı yaklaşık 10 ms'dir (yeni başlamış bir
  programda ilki 69 ms).

### Kimse bakmazken ve boşuna yapılan iş (31 Aralık 2026)

macOS 27.3.1, 0.3.0'ın dalı. Kaynağın tamamı pil, bellek ve hız için okundu; her aday düşen bir testle
ya da ölçümle gösterildi, gösterilemeyene dokunulmadı. Önce: `21902b2`; ikisi dönüşümlü, ikişer koşu,
`CONDU_LOOKS=mac`, yaklaşık 900 süreç.

| Durum | Önce | Sonra |
|---|---|---|
| Görev Yöneticisi, dokunulmuyor (milyon komut/sn, dört koşu) | 122–129 | 68–73 |
| AI, kaydıracak bir şey yokken tekerlek (milyon komut/sn) | 1 307 ve 1 311 | 11,5 ve 9,1 |
| Araçlar, aynısı | 1 070 ve 1 072 | 9,2 ve 9,4 |
| Fareyle bir açılıp kapanma (milyon komut, 22 tekrarın ortancası) | 363 | 355 |

Ada kapalı, olağan kip, her seferinde tek şey açık (20 sn, tek koşu): hiçbiri 0,2 uyanma/sn; pano
geçmişi 1,5; ekran süresi 0,35; pop-up'ların hepsi 0,45; ilk kurulum hâli 1,55 uyanma/sn ve bir çekirdeğin
%0,04'ü. Ekranlar uyurken (test kanalıyla söylenerek, 5 sn'lik pencereler) 1,8'den 0,2'ye, sayaç çalışırken 2,0'dan 0,2'ye iner.

- **Ekranlar uyuyunca ya da başka bir kullanıcının oturumu öne gelince** (`IslandController.away`) pano, müziğin
  kenar çizgisi, sayaç, tuş izni ve imlecin ekranı için kurulu zamanlayıcılar durur; açık ada kapanır, kilitlenince
  de. Önceden imleç üstündeyken açık kalan Görev Yöneticisi ölçmeye devam ediyordu. Pano dönüşte bir kez okunur.
- **Tekerlek** listeyi oynatmıyorsa çizim istemez: listenin sonunda parmakların savurması sekmeyi yeniden çiziyordu.
  31 Aralık'ın yukarıdaki kaydırma tablosunda listesi kısa sekmelerin sayıları bu boş çizimdi.
- **Görev Yöneticisi** her sürecin uygulamasını yolunu parçalayarak ve iki kez buluyordu (900 yol 2,0 ms); tek geçiş
  0,2 ms. Toplama artık arka plandadır.
- **Başka bir sekme öndeyken** çalışan sayaç, ekran süresi ve dönüştürme onu yeniden çizmez.
- **Bir kez yapılanlar:** kullanıcının kendi duvar kâğıdının küçük resmi (macOS'in bir HEIC'i 104 ms), sığmayacak
  kadar büyük bir resmin panodan okunuşu (33 MB PNG, bakış başına 57–60 ms, dört kez), Bluetooth izni (35 ms,
  her ayar değişiminde), sözü olmayan şarkının sorulması, Hızlı denetimler'in dinleyicileri.
- **Takvim** bir sonraki etkinliği ararken hepsinin anını hesaplıyordu (20 000 etkinlik, hata ayıklama derlemesi: 60 ms).
- **Ölçülüp bırakılanlar:** uygulama değişince pencere listesi (0,4 ms), `powerd`'ye sorulan soru (0,04 ms), çalarların
  izin bakışı (10 ms), Duvar kâğıtları'nın açılırken okuduğu kartlar (açılış başına 0,6 milyar komut).
  Gösterilemedi: menü çubuğunda sürekli kıpırdayan bir simgenin macOS 27'de kaç bakışa yol açtığı.

### İlk ölçüm ada açıldıktan sonra (26 Aralık 2026)

Kullanıcı, ada Görev Yöneticisi'nde açılınca Condu'nun kendi satırında sırayla
%5–6, %1–2, %0,4–0,5 gördü. İlk iki okuma açılışın kendisiydi: ilk bakış sekme
açılır açılmaz, ikincisi 0,3 sn sonra, yani hareketin ortasında atılıyordu
(betikli ölçümde o 0,35 saniyede 0,035–0,054 sn, sonraki saniyede 0,097–0,116 sn
işlemci süresi). İlk bakış artık ada boyutuna varınca atılır. `c52b2be` ile bu
değişiklik, sekizer animasyonlu açılış, makine sakinken (yük ortalaması 2,3):

| Okuma | `c52b2be` | İlk bakış ada durunca |
|---|---|---|
| İlk | %1,62–3,23 (0,8 sn'de) | %0,54–0,92 (1,3–1,5 sn'de) |
| İkinci | %0,53–1,04 | %0,22–0,48 |
| Sonrakiler | %0,17–0,39 | %0,19–0,45 |

Yüzdeler Mac'in payıdır (8 çekirdek). Okumalar satırı saniyede dört kez soran
bir betikle alındı; durağan değerlerde o sormanın payı da vardır. Gerçek
uygulamadaki açılış (imleç adanın içindeyken) ölçülmedi; kullanıcının gördüğü
sayılar betiklilerin yaklaşık iki katıydı.

### Bugünkü derleme (27 Aralık 2026)

`make measure`, kaynağı `8ff9276` olan sürüm derlemesinde, tek koşu; Mac prizde
ve sakindi (yük ortalaması 1,9–2,0). Yöntem 23 Aralık bölümündekiyle aynıdır.

| Durum | Bellek | En yüksek bellek | Yerleşik | İşlemci (60 sn'de) | Bir çekirdeğin yüzdesi | Uyanma (saniyede) | İş parçacığı |
|---|---|---|---|---|---|---|---|
| Kapalı, yeni başlamış (gerçek uygulama) | 15,4 MB | 15,5 MB | 77,0 MB | 0,056 sn | %0,09 | 1,9 | 6 |
| Betikli: kapalı, yeni başlamış | 15,6 MB | 15,6 MB | 76,8 MB | 0,043 sn | %0,07 | 2,1 | 4 |
| Betikli: Görev Yöneticisi açık | 26,1 MB | 26,2 MB | 93,2 MB | 0,735 sn | %1,22 | 2,6 | 3 |
| Betikli: kapanalı bir dakika olmuş | 18,4 MB | 26,2 MB | 77,5 MB | 0,041 sn | %0,07 | 2,1 | 4 |

- **Bellek 23 Aralık'a göre azaldı:** sekme açıkken 30 MB'tan 26 MB'a, en
  yüksek 51 MB'tan 26 MB'a, kapandıktan sonra 30 MB'tan 18 MB'a.
- **İşlemci süresi her satırda yaklaşık iki ile dört katı.** Nedeni aranmadı.
  Süre, işin çalıştığı çekirdeğe ve hızına göre değişir ("Kaydırırken çizim"
  bölümü) ve bu tek koşudur; derlemenin pahalılaştığı da pahalılaşmadığı da
  buradan söylenemez.
- **Kullanıcının kendi Condu'su,** aynı derleme, aynı sırada: başlayalı 18,5
  saat olmuştu, 55 MB (`footprint`), en yüksek 223 MB, toplam 101 saniye işlemci
  süresi. Ölçüm sürerken 346 saniyede 0,37 saniye harcadı (%0,11). 223 MB'ın
  nedeni bilinmiyor; kopyalanan büyük bir resim bu boyda bir sıçrama yapabilir
  ("Panodaki TIFF önce dosyaya" bölümü).

### Geçmiş: aynı senaryo yedi derlemede (25 Aralık 2026, gece)

"Bellek arttı mı" sorusu üzerine geçmişten beş commit (her günün sonuncusu),
`5219be2` ve yukarıdaki değişiklik aynı yöntemle derlendi (süreç kaynağı gerçek,
öbürleri vekil) ve aynı senaryodan iki kez, ikincisinde ters sırayla geçirildi.
Senaryo: başlat, 6 sn bekle; Görev Yöneticisi'ni aç, 6 sn sonra 20 saniyelik
işlemci payı ve bellek; kapat; altı animasyonlu açılış (her biri 1,3 sn açık,
1,7 sn kapalı); 5 sn sonra bellek ve o ana kadarki en yüksek değer. Her hücrede
iki koşunun sayıları var.

| Derleme | Yeni başlamış | Sekme açık | Durağan işlemci | Bir açılış | Sonunda kapalı | En yüksek |
|---|---|---|---|---|---|---|
| 17 Aralık, `6589da0` | 14 MB | 46 MB | %2,90 | 0,242–0,293 sn | 28 MB | 69–77 MB |
| 18 Aralık, `370c0fe` | 14–15 MB | 53 MB | %2,21–3,06 | 0,235–0,247 sn | 29 MB | 73–74 MB |
| 20 Aralık, `8ef5d96` | 15–17 MB | 49–54 MB | %1,88–2,06 | 0,231–0,255 sn | 28–29 MB | 70 MB |
| 23 Aralık, `7615567` | 15 MB | 54–55 MB | %1,56–1,88 | 0,222–0,245 sn | 28–30 MB | 69–71 MB |
| 24 Aralık, `428628e` | 15 MB | 49–55 MB | %1,70–1,76 | 0,225–0,236 sn | 28–29 MB | 67–69 MB |
| 25 Aralık, `5219be2` | 15 MB | 54–56 MB | %1,60–1,89 | 0,227–0,241 sn | 27 MB | 68 MB |
| Sekme bir kez resme çizilince | 15 MB | 54 MB | %1,54–1,60 | 0,118–0,124 sn | 28 MB | 68–69 MB |

- 17 Aralık derlemesinin ilk koşusunda sekme açılmadı (26 MB, %0,10); o iki
  hücrede yalnızca ikinci koşu var.
- **Bellek bu sekiz günde büyümedi**, saklanan resimle de: yeni başlamış, sekme
  açık, sonunda kapalı ve en yüksek değer aynı aralıkta.
- Bu senaryoda açılış 0,23 sn'den 0,12 sn'ye indi; yukarıdaki bölümde (açılışlar
  arası 2,2 sn, makine daha yeni sakinleşmişti) 0,31–0,33 sn'den 0,20 sn'ye.
- Ayrı denemeler, `5219be2` ile değişiklik karşılaştırılarak: 30 açılıp
  kapanıştan sonra Görev Yöneticisi açıkken 62–63 MB ve 62–64 MB, kapalıyken
  ikisinde de 45 MB, 5 sn sonra 28 ve 29 MB; en yüksek 74 ve 76 MB (Notlar'da
  65 ve 69 MB). Açılıştan sonraki ilk 4 saniyede en yüksek 62,0–63,5 MB ve
  60,6–62,7 MB. Değişiklikle her açılış 4,7 MB'lık bir bloğu geri verir;
  bunlardan en çok 14'ü `malloc`'un elinde bekler (`heap` sayar, 64 MB), ama
  sayfaları geri verilmiştir (`footprint`: `MALLOC_LARGE` 0 B) ve ayak izine
  girmez.
- **Gerçek uygulamada en yüksek değer bunlardan büyüktür ve nedeni
  bulunamadı:** kullanıcının Condu'su `6d905e2` ile 16 saatte 129 MB, `5219be2`
  ile 6 dakikada 80 MB, bu değişiklikle 16 dakikada 104 MB gördü (kapalıyken
  51, 36 ve 44 MB). Üç oturumda yapılanlar aynı değildi.

### Kapalı adadaki üç çubuk (18 Aralık 2026)

Bir şey çalarken ve çalmazken işlemci süresi `ps` ile, dönüşümlü turlarda
okundu; çalar betikliydi, ada kapalıydı. Sayılar bir çekirdeğin yüzdesidir,
duraklatılmış hâle göre farkların ortancasıdır. Makine o sırada kullanımdaydı;
pencere sunucusunun turları arasında büyük dalgalanma var, bu yüzden kaba
okunmalıdır. İkinci ölçümde yedi ayar aynı uygulamada, 13 turda, her tur
3,5 saniye ve her turda başka sırayla denendi.

| Hareket | Condu | Pencere sunucusuna eklenen |
|---|---|---|
| Adımlı, saniyede 10 (ilk sürüm) | %0 | %3,7 (önceki iki ölçümde yaklaşık %2 ve %3) |
| Adımlı, saniyede 15 | %0 | %4,0 (aşağıdaki karşılaştırmaya göre gürültü) |
| Adımlı, saniyede 20 | %0 | %7,1 |
| Adımlı, saniyede 30 | %0 | %6,0 |
| Akıcı, saniyede 20 kare | %0 | %10,8 |
| Akıcı, 30 kare | %0 | %16,3 (önceki ölçümde 24–30 kareyle yaklaşık %8) |
| Akıcı, 60 kare | %0 | %18,5 |

Saniyede 10 adım elle denendiğinde tutuk bulundu. Tutukluğun büyük kısmı adım
başına sıçramaydı (en çok 5 nokta). Kullanılan ayar saniyede 15 adım ve daha
yavaş bir turdur (2,4 yerine 3,6 sn): bir adım en çok 3 noktadır. Bu ayar ilk
sürümle aynı uygulamada, 16 turda dönüşümlü karşılaştırıldı:

| Hareket | Condu | Pencere sunucusuna eklenen |
|---|---|---|
| Adımlı, saniyede 10, tur 2,4 sn (ilk sürüm) | %0 | %4,7 |
| **Adımlı, saniyede 15, tur 3,6 sn (kullanılan)** | %0 | **%7,4** |

Bir çekirdeğin %7,4'ü, sekiz çekirdekli M2'nin tamamının yaklaşık %1'idir; yalnızca
bir şey çalarken ve ada kapalıyken harcanır. Enerji ve pil etkisi ölçülmedi.
Elle bakan kullanıcı 15 adımı seçti.

Birkaç gözlem daha var; hiçbiri ölçüm sayılmaz:

- Faz 2 kapısında uygulama test kanalı olmadan (gerçek kipte, kendi geçici
  veri klasörüyle) başlatıldı; 16 saniye sonra `ps` yaklaşık 44 MB yerleşik
  bellek ve %0,0 işlemci gösterdi. Tek örnek, ada kapalı, pano geçmişi kapalı.
  Faz 3'te yeni bir gözlem yapılmadı.
- Faz 4 kapısında derlenmiş uygulama yine olağan kipte, geçici bir veri
  klasörüyle başlatıldı: 12 saniye çökmeden çalıştı, hiçbir ağ bağlantısı
  açmadı ve bir kez bakıldığında yaklaşık 50 MB bellek gösterdi. Tek bakış;
  hangi sekmenin açık olduğu, işlemci payı ve uyanma sayısı kaydedilmedi. İki
  gözlem aynı koşullarda yapılmadığı için aradaki fark Faz 3 ve 4'ün maliyeti
  diye okunamaz.
- Faz 5 kapısında derlenmiş uygulama yine olağan kipte, geçici bir veri
  klasörüyle 10 saniye çalıştırıldı: çocuk süreç yoktu (hiçbir program
  başlatmamıştı), ağ bağlantısı açmadı, yaklaşık 54 MB bellek ve %0 işlemci
  gösterdi. Yine tek bakış; hangi sekmenin açık olduğu ve uyanma sayısı
  kaydedilmedi, bu yüzden Faz 4 gözlemiyle (12 saniye, yaklaşık 50 MB)
  karşılaştırılıp aradaki fark Faz 5'in maliyeti diye okunamaz.

- 19 Aralık 2026'da kullanıcının olağan kullanımındaki Condu, 9 saat 45 dakika
  açık kaldıktan sonra bir kez okundu (`footprint` ve `ps`): 35 MB bellek
  (yerleşik 94 MB), o ana kadar toplam 39 saniye işlemci süresi (bir çekirdeğin
  yaklaşık %0,1'i), çocuk süreç ve açık ağ bağlantısı yok.
- 22–23 Aralık 2026'da aynı kopya 13 saat açık kaldı; Mac bunun yaklaşık 8,4
  saatinde uyudu, ses çıkışı akşam altı kez değiştirildi. Bellek (`footprint`)
  bundan önce 36, sonra 44–45, sabah 43–47 MB; boştayken 20 saniyede akşam 0,02, sabah
  0,01–0,03 saniye işlemci süresi, 13 saatte toplam 103 saniye. Bellek bir ara
  107 MB'a çıkıp indi; ne zaman ve neden olduğu bilinmiyor. `leaks` 1 280 bayt
  buldu; çocuk süreç ve açık ağ bağlantısı yok.

Bellekte yeni tutulanlar (ölçülmedi): Faz 5 ile yalnızca dönüştürücünün durumu
(seçilen dosyaların yolları, ilerleme) ve Araçlar sekmesi açıkken son iki
ekran görüntüsünün küçük resimleri (sekme kapanınca bırakılır); önceki fazlardan: takip edilen takvimlerin etkinlikleri
(bugünden 62 gün geriye, 400 gün ileriye); yalnızca Duvar Kağıtları sekmesi
açıkken görünen bölümün kartları; Faz 4 ile ekran süresi günlüğü (14 gün),
çalan parçanın kapağı ve son parçaların sözleri, bildirim listesi (açıksa, en
çok 200), ve yalnızca kendi sekmeleri açıkken Görev Yöneticisi'nin ölçümleri
ile uygulama simgeleri.

### Sekmeler dolaşılınca bellek neden büyüyor (27 Aralık 2026)

Kullanıcı, 15 MB ile açılan Condu'nun sekmeler dolaşıldıkça 60–70 MB'a çıktığını
gördü. Kaynağı `29fb8b5` olan derleme; bellek `proc_pid_rusage` ve `footprint` ile
okundu. Betikli kopyada (bağdaştırıcılar vekil, geçici veri klasörü) on beş
sekmenin hepsi dört tur açılıp kapatıldı, tek koşu:

| An | Bellek |
|---|---|
| Yeni başlamış | 14,9 MB |
| 1. turdan sonra | 26,0 MB |
| 2., 3. ve 4. turdan sonra | 26,3, 26,1 ve 26,1 MB |
| Koşunun en yükseği | 28,1 MB |

- **Birikme yok:** artış ilk turdadır. En çok ilk açılan sekme ekledi (Notlar,
  3,6 MB), sonra Hızlı Kontroller (1,9 MB) ve Todo (1,3 MB); öbürleri 0,1–1,1 MB.
- **Ayarlar penceresi** tek başına en büyük parçadır: yeni başlamış ayrı bir
  kopyada açılınca bellek 15,0 MB'tan 29,6 MB'a çıktı, başka bir sayfadan sonra
  30,4 MB'ta kaldı. Pencere kapandıktan sonrası ölçülmedi.
- **Kullanıcının kendi Condu'su,** başlayalı dört dakika olmuş, sekmeler
  dolaşılmış ve Ayarlar açılmış: 50 MB, en yüksek 66,7 MB; `leaks` 0 bayt buldu.
  34 MB'ı uygulamanın ayırdığı küçük bloklardır.
- **Renk çevirme tabloları:** o kopyada 352 KB'lık bloklar önce 18, biraz sonra
  27 taneydi (yaklaşık 9 MB). İzlenen üçünden ikisini `ColorSyncTransform`
  tutuyordu, yani macOS'in renk çevirmesi. Neyin tetiklediği ve bir üst sınırı olup
  olmadığı bulunamadı; duvar kağıdı kartları değildir (193'ünün hiçbirinde renk
  profili yok). Bir kısmı Ayarlar'ın payının içinde olabilir: bu sayılar toplanmaz.
- **Kod değişmedi.** Sekmelerin payını boşaltmak her açılışı yavaşlatırdı; Ayarlar
  penceresini kapanınca bırakmak denenmedi, kullanıcı böyle kalmasını seçti.

### Yeni Ayarlar penceresi (1 Ocak 2027)

Kullanıcı, Ayarlar açılınca belleğin arttığını gördü. Test kopyası (`--e2e`), her sayfa bir kez
gezilerek; `footprint`, çentiksiz sayılan boş veriyle:

| An | 0.3.0'ın penceresi | Yenisi, ilk hâli | Yenisi, düzeltilince |
|---|---|---|---|
| Başlangıç | 14 MB | 14 MB | 14 MB |
| Pencere açılınca | 31 MB | 28 MB | 25 MB |
| Bütün sayfalardan sonra | 37 MB | 53 MB | 37 MB |
| 13 turdan sonra | 41 MB | 51 MB | 37 MB |
| 150 değişiklikten sonra | 41 MB | 49 MB | 37 MB |
| Kapanınca | 41 MB | 45 MB | 37 MB |

- **Ada sayfası** tek başına 33 MB ekliyordu, 14'ü ekran kartınındı: önizlemeyi AppKit onunla
  çiziyordu. Şimdi `Painter` tek bir resim yapıyor, sayfa 13 MB ekliyor.
- **Kutuların zeminleri** her biri kendi boyunda bir resim tutuyordu. Şimdi rengi katman
  veriyor (`GroundView.updateLayer`).
- **Birikme yok:** art arda turlar ve pencerenin 20 kez açılıp kapanması 1–2 MB oynatıyor.
- **Kapanınca sayfayı bırakmak** denendi, hiçbir şey kazandırmadı; geri alındı. Kalan pay
  AppKit'in, yazı tiplerinin ve simgelerin önbelleğidir, uygulama kapanana kadar durur.

### Etkinlik İzleyicisi'nin yanında (20 Aralık 2026)

Aynı beş saniyede, 8 çekirdekte: bir uygulama Etkinlik İzleyicisi'nin ölçeğiyle
%3,7, Condu'nun Görev Yöneticisi'nde %0,46 idi; en büyük süreci 470 MB, 20
sürecinin toplamı 2,6 GB. Onun ölçeğine geçmek o gün konuşuldu; kullanıcı uygulama
toplamını ve Mac'in payını seçti.

## Küçük kalmasını sağlayanlar

Bunlar ölçüm değil, tasarım kararlarıdır:

- Dış paket yok; yalnızca sistemde zaten bulunan çerçeveler (AppKit, Core
  Graphics, Core Text; Faz 3 ile `URLSession` ve ImageIO; Faz 4 ile Core
  Audio, CoreWLAN, IOBluetooth, I/O Kit, SQLite; Faz 5 ile AVFoundation ve
  PDFKit) kullanılır ve pakete girmez.
- SwiftUI yok, gömülü web görünümü yok.
- Arayüz kodla çizilir; pakette görsel olarak yalnızca uygulama simgesi ve küçük
  marka SVG'leri vardır (14 dosya, toplam yaklaşık 25 KB; kendi küçük
  okuyucumuzla çizilir). Diğer simgeler sistemin SF Symbols'ünden gelir.
- Yalnızca arm64; evrensel ikili değil.
- Çeviriler düz metin dosyalarıdır.

## Boşta sessiz kalmasını sağlayanlar

Bunlar da tasarım kararlarıdır; etkileri tek tek ölçülmedi:

- Kare zamanlayıcısı (60 Hz) yalnızca bir animasyon sürerken çalışır; ada
  durunca durur.
- Kapalı sekme hiçbir iş yapmaz.
- Hatırlatıcılar yoklamayla değil, sıradaki hatırlatıcıya kurulan tek bir
  zamanlayıcıyla beklenir.
- Ekranlar uyurken ve başka bir oturum öndeyken yalnızca zamanı gelecek şeyler beklenir (`host.away`); ada
  gizli ya da duraklatılmışken müziğin çizgisi de ilerlemez (`host.onView`).
- Sayaç yalnızca çalışırken saniyede bir uyanır, kimse bakmıyorken yalnızca bitince; durunca zamanlayıcısı kalmaz.
- Hiç takvim takip edilmiyorken ağ isteği de zamanlayıcı da yoktur. Takip
  edilirken takvimler 30 dakikada bir okunur (hiç okunamamış bir takvim varsa bir
  dakika arayla en çok beş kez yeniden denenir); etkinlikten önceki not için saate
  aralıklarla bakılmaz, sıradaki etkinliğe tek bir zamanlayıcı kurulur.
- Hava durumu yalnızca Widget'lar sekmesi açılınca, en çok 30 dakikada bir
  sorulur; sekme kapalıyken zamanlayıcısı yoktur.
- Duvar Kağıtları sekmesi açılmadan hiçbir şey getirilmez. "Her gün yeni duvar
  kağıdı" açıksa saatte bir bakılır; kapalıysa bu zamanlayıcı yoktur.
- Masaüstünün resmine renk için yalnızca `theme = "wallpaper"` iken ve yalnızca
  belirli anlarda bakılır (başlangıç, Condu resmi değiştirince, Space
  değişince, uyanınca); yoklama yoktur.
- Genel kısayol yoklanmaz; macOS bileşime basıldığında haber verir.
- Görev Yöneticisi Mac'i yalnızca sekmesi açıkken ölçer (saniyede bir);
  kapanınca zamanlayıcısı ve tuttuğu her şey gider.
- Hızlı Kontroller Mac'i yalnızca sekmesi açıkken okur ve dinler; Wi-Fi ağları
  yalnızca listesi açıkken, 8 saniyede bir aranır.
- Müzik için yoklama yoktur: çalarların kendi gönderdiği bildirim beklenir.
  Sekme açık ve bir şey çalıyorken süre için saniyede iki kez yeniden çizilir.
  Parça değişirken çalar yenisini henüz söylemediyse yarım saniyede bir, en çok
  dört kez yeniden sorulur; başka zaman zamanlayıcı yoktur. Kapalı adadaki üç çubuğu macOS'in pencere
  sunucusu oynatır (ölçümü yukarıda).
- Mac'ten gelen pop-up'lar için yoklama yoktur: Core Audio, I/O Kit (pil ve
  giriş aygıtları), CoreWLAN ve IOBluetooth değişikliği kendileri bildirir; her biri yalnızca pop-up'ı
  açıkken dinlenir.
- Bildirim Merkezi yoklanmaz: dosyası değişince (0,6 sn bekletilerek) ve sekme
  açılınca okunur; ayar kapalıyken hiç okunmaz.
- Araçlar sekmesi kapalıyken hiçbir zamanlayıcı ve okuma yoktur: ekran
  görüntüsü klasörüne yalnızca sekme açılınca ve bir resim alınınca bakılır,
  küçük resimler sekme kapanınca bırakılır, LibreOffice'in varlığına (`soffice`'nin
  olup olmadığına) yalnızca sekme açılırken ve dosya gelirken bakılır, her
  çizimde değil. Ekran görüntüsü kısayolu yoklanmaz (macOS bildirir) ve yalnızca
  Araçlar sekmesi açıkken kaydedilir. Bir dönüştürme ya da ekran görüntüsü bitince
  başlattığı program da, iş klasörü de kalmaz; başlangıçta ve boştayken hiçbir
  program başlatılmaz.
- Dosya araması yalnızca Arama sekmesi açıkken ve bir şey yazılınca sorulur;
  sekme kapanınca sorgu durur.
- `config.toml` yoklanmaz; klasör değişikliği bildirimi dinlenir.
- İmlecin adaya girip çıktığı bir izleme alanıyla öğrenilir. Tek istisna: birden
  çok ekran varken ve ada imleci izleyecek biçimde ayarlıyken, imlecin hangi
  ekranda olduğuna 0,6 saniyede bir bakılır.
- Uygulama günlük dosyası yazmaz.

Boşta sessizliğin bilinen üç istisnası vardır:

- **Uygulama her dakika başında bir uyanır** (tolerans 0,5 sn): kapalı ada saati
  gösteriyorsa yeniden çizilir, bekleyen pop-up'lara da bakılır. Maliyeti tek
  başına ölçülmedi, boştaki toplamın içindedir (yukarıda).
- **Pano geçmişi açıkken (varsayılan) uygulama 0,7 saniyede bir uyanır** ve
  panonun değişiklik sayacına bakar (tolerans 0,3 sn), çünkü macOS pano
  değişince bildirim vermez. Bakış ucuzdur ama sürekli bir uyanmadır; maliyeti
  saniyede 1,3 uyanmadır, boştakinin onda dokuzu (yukarıda). Geçmiş ya da Pano sekmesi kapatılırsa bu zamanlayıcı kalkar,
  ekranlar uyurken durur.
- **Ekran süresi sekmesi açık konumdayken (varsayılan) uygulama, ekran açık
  olduğu sürece 15 saniyede bir uyanır** (tolerans 3 sn) ve önde hangi
  uygulamanın olduğuna, ne kadardır dokunulmadığına ve ekranı açık tutan bir
  şey olup olmadığına bakar; her dördüncü bakışta çalışan uygulamaların
  adlarını da sorar. Ekran kapanınca zamanlayıcı kalkar. Günlük diske en çok
  dakikada bir yazılır. Maliyeti tek başına ölçülmedi, boştaki toplamın
  içindedir (yukarıda). Sekme Ayarlar'da kapatılırsa
  zamanlayıcı da sayım da kalkar.

Erişilebilirlik izni verilmişse bir dördüncüsü eklenir: olay dinleyicisi her
medya tuşu ve her değiştirici tuş değişiminde uygulamayı uyandırır; ayrıca iznin
durduğuna saniyede bir, izin yokken ise verildi mi diye üç saniyede bir bakılır (bakışı 20 Aralık 2026'da 0,013 ms ölçüldü).
Olayların maliyeti ölçülmedi.
