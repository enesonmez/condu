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

Faz 3 sonundaki sayılar faz kapısında `make gates` ile ölçüldü. Aynı koşuda
uyumluluk denetimi "yalnızca arm64, macOS 11.0 ve sonrası, 39 public kitaplık"
dedi (Faz 2 sonunda 38'di).

Parçaların dökümü kapı ölçümündeki derlemeden okundu (`build/Condu.app`,
33 dosya; 2 446 KB dosyalarda, 2 524 KB diskte):

| Parça | Boyut |
|---|---|
| Çalıştırılabilir dosya (`Contents/MacOS/Condu`) | 1 627 872 B |
| Dil dosyaları (`Resources/lang`, 11 dosya) | 426 923 B |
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

Faz 3 pakete yeni bir kaynak dosyası eklemedi; büyüyen yalnızca çalıştırılabilir
dosya ve altı yeni satırla Türkçe dil dosyasıdır (485 B). Gökyüzü resimleri
kodla çizilir, dosya değildir; ağ için dış kitaplık yoktur (`URLSession`
sistemin parçasıdır).

Dokuz sekme ve Faz 3'ün diğer parçaları çalıştırılabilir dosyaya toplam
yaklaşık 890 000 bayt ekledi; kalan altı sekme benzer ölçüde büyütürse paket
sınırın çok altında kalır. Bu bir tahmindir, ölçüm değil.

Depodaki `docs/pictures/` klasörü (README'nin görselleri, 16 dosya, diskte
1 148 KB) uygulama paketine girmez ve bu sınıra sayılmaz.

### Veri klasörü

Faz 3 ile uygulama veri klasörüne resim de yazar (`wallpapers/`). Bunun boyutu
ölçülmedi; yalnızca kurallar bellidir: Condu'nun masaüstüne koyduğu resimlerden
en yeni 12'si (ve bir ekranın gösterdiği) kalır, her biri en büyük ekranın
piksel boyutunda bir JPEG'dir; küçük kartlar (hizmetten geldiği gibi, her biri
en çok 4 MB) yalnızca bir bölüm onları listelediği sürece durur. Takip edilen takvimlerin
etkinlikleri diske yazılmaz.

Dökümdeki sayılar var olan derlemenin dosyalarından okundu. İndirilecek paketin
(`.zip`, `.dmg`) boyutu ölçülmedi; paketleme betiği Faz 6'da yazılacak.

## Bellek ve işlemci

**Ölçülmedi;** Faz 3 kapısında da ölçülmedi. `scripts/measure.sh` henüz
yazılmadı (Faz 6). Yazıldığında şunları
ölçecek ve bu sayfaya işleyecek:

- boşta (ada kapalı) bellek,
- ada açıkken bellek,
- boşta işlemci kullanımı ve uyanma sayısı,
- açılma animasyonu sırasında işlemci kullanımı.

O zamana kadar bellek ya da işlemci için hiçbir belgede ölçüm diye sayı verilmez.

Tek bir gözlem var, ölçüm sayılmaz: Faz 2 kapısında uygulama test kanalı
olmadan (gerçek kipte, kendi geçici veri klasörüyle) başlatıldı; 16 saniye sonra
`ps` yaklaşık 44 MB yerleşik bellek ve %0,0 işlemci gösterdi. Tek örnek, ada
kapalı, pano geçmişi kapalı. Faz 3'te yeni bir gözlem yapılmadı. Bellekte
yeni tutulanlar (ölçülmedi): takip edilen takvimlerin etkinlikleri (bugünden
62 gün geriye, 400 gün ileriye) ve, yalnızca Duvar Kağıtları sekmesi açıkken,
görünen bölümün kartları.

## Küçük kalmasını sağlayanlar

Bunlar ölçüm değil, tasarım kararlarıdır:

- Dış paket yok; yalnızca sistemde zaten bulunan çerçeveler (AppKit, Core
  Graphics, Core Text; Faz 3 ile `URLSession` ve ImageIO) kullanılır ve pakete
  girmez.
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
- Dosya araması yalnızca Arama sekmesi açıkken ve bir şey yazılınca sorulur;
  sekme kapanınca sorgu durur.
- `config.toml` yoklanmaz; klasör değişikliği bildirimi dinlenir.
- İmlecin adaya girip çıktığı bir izleme alanıyla öğrenilir. Tek istisna: birden
  çok ekran varken ve ada imleci izleyecek biçimde ayarlıyken, imlecin hangi
  ekranda olduğuna 0,6 saniyede bir bakılır.
- Uygulama günlük dosyası yazmaz.

Boşta sessizliğin bilinen bir istisnası vardır: **pano geçmişi açıkken
(varsayılan) uygulama 0,7 saniyede bir uyanır** ve panonun değişiklik sayacına
bakar (tolerans 0,3 sn), çünkü macOS pano değişince bildirim vermez. Bakış
ucuzdur ama sürekli bir uyanmadır; maliyeti ölçülmedi. Geçmiş ya da Pano
sekmesi kapatılırsa bu zamanlayıcı kalkar.
