# ADR 0010: Condu GitHub Releases'tan, Developer ID imzası ve Apple onayıyla dağıtılır; Mac App Store'da değil

Durum: kabul edildi (23 Aralık 2026, ilk sürüm hazırlanırken). Betikler
yazıldı; sertifika henüz yoktur, bu yüzden gerçek bir onay hiç alınmadı.

**Not (1 Ocak 2027):** sertifika alındı; yayınlanan sürümler Developer ID ile imzalı ve Apple
onaylıdır.

## Bağlam

İlk sürüm için bir yol seçmek gerekiyordu. Bugüne kadarki paketler ya geçici ya
da yapanın kendi sertifikasıyla imzalıydı ([ADR 0009](0009-kendini-guncelleme.md)):
macOS indirilen kopyayı durdurur, kullanıcı Sistem Ayarları'nda "Yine de Aç"a
basar.

## Karar

Kullanıcı 23 Aralık 2026'da Apple Developer üyeliğiyle çıkmaya karar verdi.

- **Yer:** GitHub Releases. Paketler, besleme ve sürüm notu aynı yerdedir; ayrı
  sunucu yoktur. Beslemenin adresi GitHub'ın "latest" adresi olur: ön sürüm
  işaretli bir sürüm orada görünmez.
- **İmza:** "Developer ID Application" sertifikası, ardından Apple'ın onayı
  (notarisation); onay belgesi uygulamaya ve `.dmg`'ye işlenir
  (`scripts/package.sh`).
- **Yayınlayan insandır.** `make release` GitHub'da yalnızca taslak bırakır.
  Güncelleme anahtarı, sertifika ve Apple parolası yapanın Mac'inde kalır;
  GitHub'daki testler imzalamaz.
- **Güncelleme denetimleri değişmez** ([ADR 0009](0009-kendini-guncelleme.md)):
  neyin kurulacağını yine kendi anahtarımız söyler.

## Sonuçlar

Olumlu:

- İndirilen kopya "Yine de Aç" istemeden açılır.
- macOS izinleri ve Anahtar Zinciri uygulamayı Apple ekibinden tanır: sürümden
  sürüme izinlerin kalması ve kilidin yeniden sorulmaması beklenir.

Olumsuz:

- Yılda 99 dolar. Üyelik biterse dağıtılmış uygulamalar çalışır, sertifika
  bitince yeni sürüm imzalanamaz.
- Bireysel üyelikte yapanın yasal adı imzada herkese görünür.
- Onay Xcode ister; uygulamayı derlemek için yine Command Line Tools yeter.
- Sertifikası değişen uygulama macOS için başka bir uygulamadır: bugünkü yerel
  derlemelerden geçerken izinler bir kez daha verilir. Bu yüzden karar ilk
  sürümden önce alındı.

**Kanıt eksiği.** Görülmeyen: gerçek bir sertifika, Apple'ın yanıtı, onaylı
kopyanın başka bir Mac'te açılışı, onaylı iki sürüm arasında izinlerin ve
Anahtar Zinciri'nin durumu.

## Değerlendirilen seçenekler

- **Mac App Store.** Sandbox zorunludur, uygulama kendini güncelleyemez (App
  Review Guidelines 2.4.5). Bildirimler, ses tuşları ve uygulama sonlandırma
  sandbox'ta çalışmaz ([ADR 0004](0004-sandbox-yerine-filegate.md)). Elendi.
- **Onaysız dağıtmak.** Ücretsizdir. Bedeli her kullanıcının ilk açılışta
  uyarıyla karşılaşması ve imza sonradan değişirse izinlerin sıfırlanmasıydı.
- **Homebrew.** Ana liste Gatekeeper'dan geçmeyi ve bilinirliği (kendi projesini
  önerenden 225 yıldız) ister. Kendi listemiz sonradan eklenebilir; ikisi de
  GitHub'daki paketi gösterir, bu kararın yerini almaz.
