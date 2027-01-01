# Ayak izi

Condu'nun diskte, bellekte ve işlemcide ne kadar yer tuttuğu: bugün geçerli sayılar ve
ölçümlerden öğrenilenler. Ölçülmeyen şey "ölçülmedi" diye yazılır. Yöntemler, denenip alınmayan
yollar ve eski sayılar [arşivdedir](archive/footprint-2026.md). Yeni bir ölçüm buraya yazılır;
yerine geçtiği satır oraya taşınır.

Ölçüm makinesi: MacBook Air M2 (Mac14,2), 29 Aralık 2026'dan beri macOS 27.3.1. Yüzdeler, tersi
yazmıyorsa, bir çekirdeğindir.

## Disk

Sınır **10 MB (10 240 KB)**: `scripts/check-size.sh` hem dosyaların toplamını hem diskte kaplanan
yeri ölçer. Bugünkü boyut [STATUS.md](STATUS.md) içindedir. Küçük kalmasının nedenleri: dış paket,
SwiftUI ve gömülü web görünümü yok; arayüz kodla çizilir (pakette görsel olarak yalnızca uygulama
simgesi ve 14 küçük marka SVG'si); yalnızca arm64; çeviriler düz metin.

## Bellek ve işlemci

| Durum | Bellek | İşlemci | Ne zaman |
|---|---|---|---|
| Kapalı, yeni başlamış | 14 MB | %0,1'den az, saniyede 1,5–2 uyanma | 31 Aralık 2026, 1 Ocak 2027 |
| Sekmeler açık, dokunulmuyor | 25–33 MB | çoğu %0,1'den az, Görev Yöneticisi yaklaşık %2 | 31 Aralık 2026 |
| On beş sekme dört tur gezilince | 26 MB, sonra artmıyor | ölçülmedi | 27 Aralık 2026 |
| Ayarlar'ın bütün sayfaları gezilince | 37 MB, kapanınca da | ölçülmedi | 1 Ocak 2027 |
| Günlük kullanım, 18,5 saat sonra | 55 MB, en yüksek 223 MB | %0,11 | 27 Aralık 2026 |
| Ekranlar uyurken | ölçülmedi | saniyede 0,2 uyanma | 31 Aralık 2026 |
| Kapalıyken bir şey çalıyor | ölçülmedi | pencere sunucusuna yaklaşık %2 ekliyor (kaba; 18 Aralık'ta %7'ye kadar) | 31 Aralık 2026 |

Uyanmaların kaynağı, her seferinde tek şey açıkken saniyede: hiçbiri 0,2, pano geçmişi 1,5 (macOS
pano değişince haber vermez, 0,7 saniyede bir bakılır), ekran süresi 0,35, pop-up'lar 0,45.

Kaydırmak (31 Aralık 2026, saniyede 60 kez, komut sayısı saniyede milyar): en pahalısı Duvar
kâğıtları 1,54 ve Hızlı denetimler 1,40, en ucuzu Notlar 0,69 ve Ara 0,73. Adayı fareyle bir kez açıp
kapatmak 0,36 milyar komuttur.

**Ölçülmedi:** enerji ve pil (`powermetrics` yönetici hakkı ister), gerçek uygulamada ada açıkken
imlecin gezmesi, macOS 12–15, dış ekranda işlemci.

## Öğrenilenler

**Nasıl ölçülür**

- `make measure` kapalı adayı ve Görev Yöneticisi'ni ölçer, yaklaşık altı dakika sürer. "Bellek",
  `footprint`'in yazdığıdır; yerleşik bellek paylaşılan kitaplıkları da sayar.
- **İşlemci süresine güvenilmez:** aynı iş, çekirdeğe ve yüke göre %17 ile %85 arasında okundu. İki
  derleme, yürütülen komut sayısıyla (`ri_instructions`), dönüşümlü ve en az ikişer koşuyla
  karşılaştırılır. Tek koşu bir kez tersini gösterdi.
- Test kanalında Mac'i okuyan her şey vekildir; `CONDU_LOOKS=mac` yalnızca bakanları gerçeğe çevirir.

**Çizim**

- Tuval pencerenin boyutunda kendi `IOSurface`'lerine çizer: AppKit'in yolunda Görev Yöneticisi açıkken
  bellek 52 MB'tı, böyle 26. Pencere sunucusunun hâlâ tuttuğu yüzeye çizmek titretir.
- Ada açılırken sekme bir kez resme çizilir, resmi pencere sunucusu oynatır: her karede yeniden
  çizmek açılışı bir buçuk katına, resmi kendimiz basmak karelerin bedelini dört katına çıkarıyordu.
- Resimler gösterildikleri boyda, simgeler rengiyle, yazı tipleri boyuyla bir kez hazırlanır: Ara'nın
  kaydırması 2,38'den 0,73'e indi. Saydam zemin karıştırılmaz, yazılır (kaydırmanın %38'i oydu).
- Bir kare çizilirken istenen çizim sıradakine biner; listeyi oynatmayan tekerlek çizim istemez
  (1 300 milyon komut/sn'den 10'a).
- Çubuklar saniyede 15 adımla oynar: daha akıcısı pencere sunucusuna iki katından çok yük bindiriyordu.

**Bellek**

- **Birikme yok:** her sekme ilk açılışta pay alır, sonra büyümez. Kapanınca geri vermemek seçildi,
  çünkü vermek her açılışı yavaşlatırdı.
- **Büyük bir resim kopyalanınca** bellek bir an sıçrar: 12 megapiksellik bir TIFF 126 MB'a çıkarır (172'ydi).
  Baytlar önce dosyaya yazılıp bırakılır; resim panoda durdukça macOS kendi kopyasını tutar.
- **Günün duvar kâğıdı** konurken 5120 × 2880'de bir saniyeden kısa süre 114–132 MB ekler, sonra geri verir.
- Ayarlar'da düz bir zemin katmanın rengidir, büyük olan önce resme çizilir: çizen bir görünüm boyu
  kadar bellek tutar (Ada sayfası 33 MB ekliyordu, şimdi 13).
- 223 MB'lık en yüksek değerin nedeni bulunamadı.

**Mac'e sorulanlar**

- Çalışan uygulamaların adı yalnızca gerekince sorulur: her ölçümde sormak `launchservicesd`'yi dört kat
  çalıştırıyordu. 312 süreci okumak ölçüm başına yaklaşık 7 ms'dir.
- Ana iş parçacığında sorulmayacak kadar yavaş olanlar: Bluetooth izni 35 ms, çalarların izni 10 ms,
  ilk AppleScript 40–78 ms (bu yüzden kullanılmaz), macOS'in bir HEIC duvar kâğıdı 104 ms.
- İlk ölçüm ada durduktan sonra yapılır, yoksa Condu kendi açılışını ölçer.
