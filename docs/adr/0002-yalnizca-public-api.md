# ADR 0002: Yalnızca public API; sistem dosyalarına dokunulmaz

Durum: kabul edildi (Faz 0)

## Bağlam

Kaynak proje Windows'ta bazı işleri belgelenmemiş yollarla yapıyor: kayıt
defterine yazıyor, gece ışığı için ikili bir ayar bloğunu değiştiriyor, klavye
kancası kuruyor, sistemin ses göstergesini bastırıyor. macOS'te aynı işlerin bir
kısmının (Bluetooth gücü, Night Shift, Odak, parlaklık düzeyi) public API'si yok;
yapan uygulamalar private framework kullanıyor.

Kullanıcının koşulu açık: Condu sistem dosyalarına müdahale etmeyecek. Private
API'ler ayrıca macOS sürümleri arasında habersiz değişir; uygulama yalnızca tek
bir makinede ve tek bir macOS sürümünde çalıştırılabildiği için böyle bir
kırılmayı fark etme şansımız da yok.

## Karar

- Yalnızca Apple'ın belgelediği public API'ler kullanılır. Private framework'e
  bağlanılmaz, belgelenmemiş seçici ya da simge çağrılmaz.
- Yönetici yetkisi, `sudo`, ayrıcalıklı yardımcı, `defaults write` ve başka
  uygulamaların ya da sistemin dosyalarına yazma yoktur.
- İzin verilen müdahaleler, kullanıcının kendi hesabındaki ayar anahtarlarıdır:
  ses düzeyi, parlaklık adımları, Wi-Fi, Bluetooth cihazları, karanlık mod, duvar
  kağıdı; ayrıca Erişilebilirlik izniyle ses tuşlarını yakalama ve Tam Disk
  Erişimi izniyle bildirimleri salt okunur okuma. (Duvar kağıdı Faz 3'te
  geldi, diğerleri Faz 4'te. Parlaklık adımları yapılmadı: kutucuk Sistem
  Ayarları'nı açar.)
- Public API'si olmayan bir ayar için Condu ayarı kendisi değiştirmez; ilgili
  Sistem Ayarları sayfasını açar.
- Kural iki betikle denetlenir: `scripts/check-forbidden.sh` kaynakta yasaklı
  çağrı arar, `scripts/check-compat.sh` ikilinin private framework'e
  bağlanmadığını doğrular. İkisi de faz kapısının parçasıdır.

## Sonuçlar

Olumlu:

- Uygulama sistemi bozamaz; kaldırmak için uygulamayı ve veri klasörünü silmek
  yeter.
- macOS güncellemelerinde kırılma riski düşük.
- Kullanıcıya ne yapıldığı tam olarak söylenebilir
  ([SECURITY.md](../../SECURITY.md)).

Olumsuz:

- Bazı düğmeler kaynak projedeki gibi tek tıkla çalışmaz: Bluetooth'u açıp
  kapatmak, Night Shift, Odak ve parlaklık düzeyi için Sistem Ayarları açılır.
- Parlaklık bir düzey olarak okunamaz ve ayarlanamaz; Condu'da ne kaydırıcısı
  ne adım düğmesi vardır, kutucuk Sistem Ayarları'nın Ekranlar sayfasını açar.
- Kaynak projenin bazı özellikleri hiç taşınmaz (liste:
  [SECURITY.md](../../SECURITY.md#left-out-because-there-is-no-public-way)).

## Değerlendirilen seçenekler

- **Private framework'ler** (parlaklık, Bluetooth, Night Shift, medya denetimi
  için bilinenler). Kaynak projeyle birebir özellik sağlardı; kullanıcının
  koşuluna aykırı ve kırılgan. Elendi.
- **Ayrıcalıklı yardımcı ya da yönetici parolası istemek.** Hiçbir özellik bunu
  haklı çıkarmıyor. Elendi.
- **`defaults write` ile gizli ayarları değiştirmek.** Başka uygulamaların ve
  sistemin ayar dosyalarına yazmak demek; yasak. Elendi.
- **Eksik özellikleri tümüyle çıkarmak.** Düğmeyi kaldırmak yerine ilgili ayar
  sayfasını açmak kullanıcıya yine bir tık kazandırıyor; bu tercih edildi.
