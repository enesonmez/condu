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

İkinci satırın dökümü (`build/Condu.app`, 33 dosya):

| Parça | Boyut |
|---|---|
| Çalıştırılabilir dosya (`Contents/MacOS/Condu`) | 915 904 B |
| Dil dosyaları (`Resources/lang`, 11 dosya) | 438 357 B |
| Uygulama simgesi (`AppIcon.icns`) | 412 238 B |
| Marka simgeleri ve lisans dosyası (`Resources/brands`) | 27 213 B |
| İmza, `Info.plist`, `PkgInfo` | 11 241 B |

Çalıştırılabilir dosya Faz 1 sonunda 738 048 B idi; üç sekme ve ortak
yardımcıları yaklaşık 178 000 bayt ekledi.

Bu sayılar var olan derlemenin dosyalarından okundu. İndirilecek paketin (`.zip`,
`.dmg`) boyutu ölçülmedi; paketleme betiği Faz 6'da yazılacak.

## Bellek ve işlemci

**Ölçülmedi.** `scripts/measure.sh` henüz yazılmadı (Faz 6). Yazıldığında şunları
ölçecek ve bu sayfaya işleyecek:

- boşta (ada kapalı) bellek,
- ada açıkken bellek,
- boşta işlemci kullanımı ve uyanma sayısı,
- açılma animasyonu sırasında işlemci kullanımı.

O zamana kadar bellek ya da işlemci için hiçbir belgede sayı verilmez.

## Küçük kalmasını sağlayanlar

Bunlar ölçüm değil, tasarım kararlarıdır:

- Dış paket yok; yalnızca sistemde zaten bulunan çerçeveler (AppKit, Core
  Graphics, Core Text) kullanılır ve pakete girmez.
- SwiftUI yok, gömülü web görünümü yok.
- Arayüz kodla çizilir; pakette görsel olarak yalnızca uygulama simgesi ve küçük
  marka SVG'leri vardır. Diğer simgeler sistemin SF Symbols'ünden gelir.
- Yalnızca arm64; evrensel ikili değil.
- Çeviriler düz metin dosyalarıdır.

## Boşta sessiz kalmasını sağlayanlar

Bunlar da tasarım kararlarıdır; etkileri ölçülmedi:

- Kare zamanlayıcısı (60 Hz) yalnızca bir animasyon sürerken çalışır; ada
  durunca durur.
- Kapalı sekme hiçbir iş yapmaz.
- Hatırlatıcılar yoklamayla değil, sıradaki hatırlatıcıya kurulan tek bir
  zamanlayıcıyla beklenir.
- `config.toml` yoklanmaz; klasör değişikliği bildirimi dinlenir.
- İmlecin adaya girip çıktığı bir izleme alanıyla öğrenilir. Tek istisna: birden
  çok ekran varken ve ada imleci izleyecek biçimde ayarlıyken, imlecin hangi
  ekranda olduğuna 0,6 saniyede bir bakılır.
- Uygulama günlük dosyası yazmaz.
