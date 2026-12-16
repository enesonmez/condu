# Condu'ya katkı

Yardım etmek istediğiniz için teşekkürler. Hata bildirimi, fikir, çeviri ve kod
katkısı kabul edilir.

## Başlamadan önce

- **Hata mı buldunuz?** Depoda bir kayıt açın: ne yaptınız, ne oldu, Condu
  sürümü, macOS sürümü ve Mac modeli. Condu şimdiye kadar yalnızca tek bir
  makinede çalıştırıldı; başka modellerden ve eski macOS sürümlerinden gelen
  bildirimler özellikle değerlidir.
- **Büyük bir değişiklik mi düşünüyorsunuz?** Kodu yazmadan önce bir kayıt açıp
  fikri konuşun. Condu küçük ve hafif kalmak ister; her macOS güncellemesinde
  bozulacak özellikler alınmaz.
- **Güvenlik açığı mı buldunuz?** Kayıt açmayın; [SECURITY.md](SECURITY.md).
- Condu bir uyarlamadır. PixelPerch'in sorunlarını Condu'ya, Condu'nun sorunlarını
  PixelPerch'e bildirmeyin.

## Değiştirilemeyen kurallar

Bunları çiğneyen değişiklik alınmaz, ne kadar kullanışlı olursa olsun:

1. Derlenmiş uygulama en fazla 10 MB.
2. Yalnızca public macOS API'leri.
3. Yönetici yetkisi yok; sistem dosyalarına ve başka uygulamaların ayarlarına
   yazılmaz. Her dosya yazması `FileGate` üzerinden geçer.
4. Dock'a dokunan özellik yok.
5. Dağıtım hedefi macOS 11.0, yalnızca arm64; `async/await`, SwiftUI ve üçüncü
   taraf bağımlılık yok.

Gerekçeler: [docs/adr/](docs/adr).

## Kurulum

Apple Silicon bir Mac ve Apple'ın Command Line Tools paketi yeter
(`xcode-select --install`). Xcode gerekmez.

```sh
make app      # build/Condu.app
make test     # birim + çizim testleri
make shots    # görselleri build/shots altına çizer
make e2e      # uygulamayı başlatıp uçtan uca sürer
make gates    # boyut, uyumluluk, yasaklı API
make all      # hepsi
```

Testleri `swift test` ile doğrudan çalıştırmayın; Command Line Tools'ta Swift
Testing'in yolu elle verilmelidir, `make` bunu yapar. Kodun nasıl kurulduğu
[CLAUDE.md](CLAUDE.md) dosyasında, tasarımın ayrıntısı
[docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md) dosyasındadır.

## Bir değişiklik ne zaman bitmiştir

- [ ] Tek bir düzeltme ya da tek bir özellik içeriyor.
- [ ] Mantık saf fonksiyonlarda ve `ConduCore`'da; birim testi var.
- [ ] Arayüze dokunuyorsa çizim testi var: olağan ve dar genişlikte, uzun
      değerlerle; taşma yok. `make shots` görsellerine bakıldı.
- [ ] Davranışa dokunuyorsa uçtan uca senaryosu var.
- [ ] `make all` yeşil.
- [ ] macOS 11'den yeni her API `#available` ile korunuyor ve eski sürüm için
      bir davranış var.
- [ ] Kullanıcıya görünen her metin `tr("…")` içinde ve dil dosyalarına eklendi.
- [ ] Yeni ayar `Config.swift` ve `SettingsModel.swift` içinde.
- [ ] İnternete giden yeni bir şey varsa README'deki "What goes online" tablosuna
      ve [PRIVACY.md](PRIVACY.md) dosyasına satır eklendi.
- [ ] README yalnızca gerçekten çalışanı "çalışıyor" diye anlatıyor;
      `CHANGELOG.md` güncel.
- [ ] Testlerde, görsellerde ve günlüklerde kimsenin gerçek verisi yok.

## Üslup

Ayrıntı [docs/STIL-REHBERI.md](docs/STIL-REHBERI.md) dosyasında. Özet:

- Çevrendeki kodun üslubunu koru. Her dosya, ne işe yaradığını ve nedenini
  anlatan kısa bir başlık yorumuyla başlar. Yorumlar kısa, sade İngilizce'dir ve
  *neden*i söyler.
- Test adları davranışı anlatan cümlelerdir.
- Renkler temadan gelir; sabit renk yazma. Simgeler SF Symbols'tür ve eski macOS
  için yedek adla verilir.
- Commit iletileri İngilizce ve emir kipinde: `Add the notes tab`.
- README İngilizce; diğer dokümanlar Türkçe.

## Çeviriler

Condu'nun gösterdiği sözcükler `Resources/lang` altında, dil başına bir
dosyadadır. Her satır İngilizce metin, bir sekme (Tab) karakteri ve çeviridir.

- Bir çeviriyi düzeltmek için sekmeden sonraki metni değiştirin.
- Kodda İngilizce metin eklediğinizde ya da değiştirdiğinizde her dil dosyasına
  satır ekleyin. Çevirisini bilmediğiniz dilde satırı eklemeyin; metin o dilde
  İngilizce görünür.
- `{}` yer tutucularını koruyun; cümle içinde yerini değiştirebilir ya da
  `{0}`, `{1}` yazarak sırayı değiştirebilirsiniz.
- Ürün adları (Condu, macOS, Spotify…) çevrilmez.

Dosyalar PixelPerch'ten (MIT) alındı; içlerinde Windows'a özgü, Condu'da
kullanılmayan satırlar bulunabilir.
