# ADR 0005: Ayarlar elle düzenlenebilir bir TOML dosyasında

Durum: kabul edildi (Faz 0)

**Not (27 Aralık 2026):** otomatik başlatma Faz 6'dan beri dosya elle
değiştirilince de uygulanır
([TEKNIK-TASARIM.md](../TEKNIK-TASARIM.md#oturum-açılışında-başlatma)).

## Bağlam

Kaynak proje ayarlarını, kullanıcının bir metin düzenleyicide açıp
değiştirebildiği yorumlu bir `config.toml` dosyasında tutuyor; değişiklik
uygulamayı yeniden başlatmadan geçerli oluyor. Bu, projenin kimliğinin parçası.

macOS'te alışılmış yol `UserDefaults`'tır: ayarlar
`~/Library/Preferences/` altında bir plist dosyasına gider. O dosya elle
düzenlemeye uygun değildir, yorum taşıyamaz ve uygulamanın veri klasörünün
dışındadır.

## Karar

- Ayarlar `~/Library/Application Support/Condu/config.toml` dosyasında durur.
  `UserDefaults` kullanılmaz.
- TOML'un yalnızca gereken alt kümesi okunur (tablolar, tablo dizileri, metin,
  sayı, mantıksal değer, diziler); ayrıştırıcı projede yazılıdır (`TOML`).
- Dosya canlı izlenir (`ConfigStore`): klasör değişikliği bildirimi, 0,2 saniye
  bekleme, sonra yeniden okuma.
- Bilinmeyen anahtar ve yanlış değer kullanıcıya bildirilir; o anahtar için
  varsayılan kullanılır, dosyanın geri kalanı yine uygulanır.
- Ayarlar penceresi dosyayı baştan yazmaz; yalnızca değişen anahtarın satırını
  değiştirir (`ConfigEdit`). Kullanıcının yorumları, sırası ve boşlukları kalır.
  Dosyadaki sorun sayısını artıracak bir düzenleme reddedilir.

## Sonuçlar

Olumlu:

- Ayarlar okunur, yorumlanır, yedeklenir, başka bir Mac'e kopyalanır.
- Uygulamanın tuttuğu her şey tek klasördedir; kaldırmak için o klasörü silmek
  yeter.
- Ayar mantığı saf koddur ve birim testleriyle sınanır (`ConfigTests`).
- Kaynak projenin kullanıcısı için tanıdık.

Olumsuz:

- Bir ayrıştırıcı ve bir satır düzenleyici yazıp sürdürmek gerekir.
- TOML'un tamamı desteklenmez (örneğin tarih türleri, satır içi tablolar, çok
  satırlı metinler); desteklenmeyen bir yazım hata olarak bildirilir.
- Yapılandırma profilleriyle (MDM) merkezi yönetim yoktur.
- Kullanıcı dosyayı bozabilir; bu yüzden hata raporu ve "geri kalanı yine
  uygula" davranışı zorunludur.
- Elle yapılan bir değişiklik yalnızca dosyadan okunan değeri değiştirir; bir
  sistem işlemi gerektiren ayarlar (otomatik başlatma gibi) bugün yalnızca
  Ayarlar penceresinden değiştirildiğinde uygulanır.

## Değerlendirilen seçenekler

- **`UserDefaults`.** Hazır ve alışılmış; elle düzenlenemez, yorum taşımaz, veri
  klasörünün dışına yazar. Elendi.
- **JSON.** Ayrıştırıcısı Foundation'da hazır; yorum taşımaz ve elle yazması
  zahmetlidir. Uygulamanın kendi yazdığı veriler (`Kept`) için kullanılır,
  ayarlar için değil.
- **YAML.** Okunaklı ama ayrıştırması büyük ve girinti hatalarına açık. Elendi.
- **Dış bir TOML paketi.** Tam TOML desteği verirdi; sıfır bağımlılık kararına
  ([ADR 0001](0001-swift-appkit.md)) aykırı ve yorumları koruyarak tek satır
  düzenlemeyi yine sağlamıyor. Elendi.
