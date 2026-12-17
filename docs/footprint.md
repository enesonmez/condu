# Ayak izi

Condu'nun diskte, bellekte ve işlemcide ne kadar yer tuttuğu. Bu sayfada
yalnızca ölçülmüş sayılar durur; ölçülmeyen şey "ölçülmedi" diye yazılır.

Ölçüm makinesi: MacBook Air M2 (Mac14,2), macOS 26.3.1. Derleme: sürüm
(`release`), yalnızca arm64, geçici imzalı.

## Disk

Sınır: **10 MB (10 240 KB)**. `scripts/check-size.sh` hem dosya boyutlarının
toplamını hem diskte kaplanan yeri ölçer; ikisinden biri sınırı aşarsa
`make gates` düşer.

| Derleme | Dosyalarda | Diskte | Sınırın yüzdesi (diskte) |
|---|---|---|---|
| Faz 1 sonu (commit `de29da5`) | 1 558 KB | 1 592 KB | %16 |
| Faz 2 sürerken, Notlar + Todo + Takvim (commit `9c43d83`) | 1 762 KB | 1 840 KB | %18 |
| Faz 2 sonu, sekiz sekme (commit `021e911`, kapı ölçümü) | 2 049 KB | 2 128 KB | %21 |
| Faz 3 sonu, dokuz sekme ve ağ (fazı kapatan commit, kapı ölçümü, 17 Aralık 2026) | 2 446 KB | 2 524 KB | %25 |
| Faz 4 sonu, on dört sekme ve Mac'ten gelen pop-up'lar (fazı kapatan commit, kapı ölçümü, 17 Aralık 2026) | 2 913 KB | 2 992 KB | %29 |

Faz 4 sonundaki sayılar faz kapısında `make gates` ile ölçüldü. Aynı koşuda
uyumluluk denetimi "yalnızca arm64, macOS 11.0 ve sonrası, 43 public kitaplık"
dedi (Faz 3 sonunda 39, Faz 2 sonunda 38'di). Bugünkü listede Faz 4'ün
kullandığı CoreLocation ile Swift'in Core Audio, CoreLocation ve I/O Kit
katmanları da var; dört yeni kitaplığın hangileri olduğu tek tek
karşılaştırılmadı. Hepsi macOS'in kendi parçasıdır; hiçbiri pakete girmez.

Parçaların dökümü kapı ölçümündeki derlemeden okundu (`build/Condu.app`,
33 dosya; 2 913 KB dosyalarda, 2 992 KB diskte):

| Parça | Boyut |
|---|---|
| Çalıştırılabilir dosya (`Contents/MacOS/Condu`) | 2 102 624 B |
| Dil dosyaları (`Resources/lang`, 11 dosya) | 429 774 B |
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

On dört sekme ve Faz 3–4'ün diğer parçaları çalıştırılabilir dosyaya Faz 1
sonundan beri toplam yaklaşık 1 365 000 bayt ekledi. Kalan tek sekme (Araçlar)
ve Faz 6'nın işleri benzer ölçüde büyütse bile paket sınırın çok altında
kalır. Bu bir tahmindir, ölçüm değil.

Depodaki `docs/pictures/` klasörü (README'nin görselleri, 23 dosya, diskte
1 632 KB) uygulama paketine girmez ve bu sınıra sayılmaz.

### Veri klasörü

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

Dökümdeki sayılar var olan derlemenin dosyalarından okundu. İndirilecek paketin
(`.zip`, `.dmg`) boyutu ölçülmedi; paketleme betiği Faz 6'da yazılacak.

## Bellek ve işlemci

Aşağıdaki çubuklar dışında **ölçülmedi;** Faz 4 kapısında da ölçülmedi. `scripts/measure.sh` henüz
yazılmadı (Faz 6). Yazıldığında şunları
ölçecek ve bu sayfaya işleyecek:

- boşta (ada kapalı) bellek,
- ada açıkken bellek,
- boşta işlemci kullanımı ve uyanma sayısı,
- açılma animasyonu sırasında işlemci kullanımı.

O zamana kadar bunun dışında bellek ya da işlemci için hiçbir belgede ölçüm diye sayı verilmez.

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

İki gözlem daha var; ikisi de ölçüm sayılmaz:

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

Bellekte yeni tutulanlar (ölçülmedi): takip edilen takvimlerin etkinlikleri
(bugünden 62 gün geriye, 400 gün ileriye); yalnızca Duvar Kağıtları sekmesi
açıkken görünen bölümün kartları; Faz 4 ile ekran süresi günlüğü (14 gün),
çalan parçanın kapağı ve son parçaların sözleri, bildirim listesi (açıksa, en
çok 200), ve yalnızca kendi sekmeleri açıkken Görev Yöneticisi'nin ölçümleri
ile uygulama simgeleri.

## Küçük kalmasını sağlayanlar

Bunlar ölçüm değil, tasarım kararlarıdır:

- Dış paket yok; yalnızca sistemde zaten bulunan çerçeveler (AppKit, Core
  Graphics, Core Text; Faz 3 ile `URLSession` ve ImageIO; Faz 4 ile Core
  Audio, CoreWLAN, IOBluetooth, I/O Kit, SQLite) kullanılır ve pakete girmez.
- SwiftUI yok, gömülü web görünümü yok.
- Arayüz kodla çizilir; pakette görsel olarak yalnızca uygulama simgesi ve küçük
  marka SVG'leri vardır (16 dosya, toplam 27 KB; kendi küçük okuyucumuzla
  çizilir). Diğer simgeler sistemin SF Symbols'ünden gelir.
- Yalnızca arm64; evrensel ikili değil.
- Çeviriler düz metin dosyalarıdır.

## Boşta sessiz kalmasını sağlayanlar

Bunlar da tasarım kararlarıdır; etkileri ölçülmedi:

- Kare zamanlayıcısı (60 Hz) yalnızca bir animasyon sürerken çalışır; ada
  durunca durur.
- Kapalı sekme hiçbir iş yapmaz.
- Hatırlatıcılar yoklamayla değil, sıradaki hatırlatıcıya kurulan tek bir
  zamanlayıcıyla beklenir.
- Sayaç yalnızca çalışırken saniyede bir uyanır; durunca zamanlayıcısı kalmaz.
- Hiç takvim takip edilmiyorken ağ isteği de zamanlayıcı da yoktur. Takip
  edilirken takvimler 30 dakikada bir okunur; etkinlikten önceki not için saate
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
  Sekme açık ve bir şey çalıyorken süre için saniyede iki kez yeniden çizilir;
  başka zaman zamanlayıcı yoktur. Kapalı adadaki üç çubuğu macOS'in pencere
  sunucusu oynatır (ölçümü yukarıda).
- Mac'ten gelen pop-up'lar için yoklama yoktur: Core Audio, I/O Kit, CoreWLAN
  ve IOBluetooth değişikliği kendileri bildirir; her biri yalnızca pop-up'ı
  açıkken dinlenir.
- Bildirim Merkezi yoklanmaz: dosyası değişince (0,6 sn bekletilerek) ve sekme
  açılınca okunur; ayar kapalıyken hiç okunmaz.
- Dosya araması yalnızca Arama sekmesi açıkken ve bir şey yazılınca sorulur;
  sekme kapanınca sorgu durur.
- `config.toml` yoklanmaz; klasör değişikliği bildirimi dinlenir.
- İmlecin adaya girip çıktığı bir izleme alanıyla öğrenilir. Tek istisna: birden
  çok ekran varken ve ada imleci izleyecek biçimde ayarlıyken, imlecin hangi
  ekranda olduğuna 0,6 saniyede bir bakılır.
- Uygulama günlük dosyası yazmaz.

Boşta sessizliğin bilinen iki istisnası vardır:

- **Pano geçmişi açıkken (varsayılan) uygulama 0,7 saniyede bir uyanır** ve
  panonun değişiklik sayacına bakar (tolerans 0,3 sn), çünkü macOS pano
  değişince bildirim vermez. Bakış ucuzdur ama sürekli bir uyanmadır; maliyeti
  ölçülmedi. Geçmiş ya da Pano sekmesi kapatılırsa bu zamanlayıcı kalkar.
- **Ekran süresi sekmesi açık konumdayken (varsayılan) uygulama, ekran açık
  olduğu sürece 15 saniyede bir uyanır** (tolerans 3 sn) ve önde hangi
  uygulamanın olduğuna, ne kadardır dokunulmadığına ve ekranı açık tutan bir
  şey olup olmadığına bakar; her dördüncü bakışta çalışan uygulamaların
  adlarını da sorar. Ekran kapanınca zamanlayıcı kalkar. Günlük diske en çok
  dakikada bir yazılır. Maliyeti ölçülmedi. Sekme Ayarlar'da kapatılırsa
  zamanlayıcı da sayım da kalkar.

Erişilebilirlik izni verilmişse bir üçüncüsü eklenir: olay dinleyicisi her
medya tuşu ve her değiştirici tuş değişiminde uygulamayı uyandırır. Bu yol
gerçek tuşlarla hiç çalıştırılmadı; maliyeti ölçülmedi.
