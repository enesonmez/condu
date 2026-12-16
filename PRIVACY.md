# Gizlilik

Son değişiklik: 16 Aralık 2026. Condu 0.1.0 (yayımlanmamış geliştirme sürümü)
için geçerlidir.

**Kısaca:** Condu'da hesap, reklam ve izleme (telemetri) yoktur. Uygulamayı
yapanlara sizinle ilgili hiçbir şey ulaşmaz. Uygulamanın tuttuğu her şey
Mac'inizde, tek bir klasörde kalır. Bugünkü sürüm internete hiç bağlanmaz.

Bu sayfa iki bölümdür: bugün gerçekten olan ve sonraki fazlarda olacak. Bir
özellik eklendiğinde ilgili satır "planlanan"dan "bugün"e taşınır.

## Bugün

### Mac'inizde ne tutulur

| Ne | Nerede | Ne kadar süre |
|---|---|---|
| Ayarlarınız | `config.toml` | siz silene kadar |
| En son açık olan sekmenin adı | `state.json` | siz silene kadar |
| Yazdığınız notlar (en fazla 100) | `notes.json` | siz silene kadar |
| Yazdığınız görevler (en fazla 300) | `todos.json` | siz silene kadar |
| Yazdığınız hatırlatıcılar (en fazla 200) | `reminders.json` | zamanından bir hafta sonrasına kadar, ya da siz silene kadar |

Hepsi `~/Library/Application Support/Condu/` klasöründedir ve düz metin (JSON,
TOML) dosyalardır; şifrelenmezler. Başka hiçbir şey tutulmaz. Uygulama günlük
dosyası yazmaz.

Notlar, görevler ve takvim sekmeleri Faz 2'nin parçasıdır; faz henüz kapanmadı.

### Uygulama neye bakar

- Ekranlarınızın ölçülerine (çentik var mı, menü çubuğu ne kadar yüksek).
- Ekrandaki pencerelerin boyutuna: bir uygulama tam ekransa ada gizlenir.
  Pencerelerin adı ve içeriği okunmaz.
- İmlecin adanın üzerinde olup olmadığına; ada açıkken başka bir yere tıklanıp
  tıklanmadığına.
- Mac'inizin diline ve vurgu rengine.

Bunların hiçbiri kaydedilmez ve hiçbir yere gönderilmez.

### İnternete ne gider

Hiçbir şey. Kodda ağ çağrısı yoktur.

## Planlanan

Aşağıdakiler henüz yok. Her biri kendi sekmesiyle gelir; sekmeyi kapatırsanız o
veri de toplanmaz.

### Mac'inizde ne tutulacak

| Ne | Ne için | İlke |
|---|---|---|
| Kopyaladıklarınız | pano geçmişi | En fazla 200 öğe (ayarlanabilir), resimler için boyut sınırı. Parola yöneticilerinin "gizli" işaretlediği kopyalar varsayılan olarak hiç alınmaz; açarsanız şifreli tutulur. Geçmiş tek anahtarla kapatılabilir. |
| Bildirimleriniz (Tam Disk Erişimi verirseniz) | adada göstermek | Bildirim Merkezi yalnızca okunur, ona hiçbir şey yazılmaz. "Kapat" bildirimi yalnızca adadan kaldırır. |
| Hangi uygulamanın önde olduğu | ekran süresi | Yalnızca uygulama adı ve dakika; pencere başlığı, adres, içerik yok. En fazla 14 gün. |
| Yakındaki Wi-Fi ağlarının adları (Konum izni verirseniz) | ağ listesini göstermek | Kaydedilmez. |
| Music ya da Spotify'da çalan | Müzik sekmesi | Kaydedilmez. |
| Takip ettiğiniz takvimlerin gizli bağlantıları | etkinlikleri göstermek | Her zaman şifreli; bağlantı günlüklere yazılmaz ve ekranda gösterilmez. |
| Rafa koyduğunuz dosyalar | yeniden dışarı sürüklemek | Yalnızca dosyanın yolu tutulur, dosyanın kendisi değil. |
| Aramadan son açtıklarınız | yeniden önermek | Son 10 öğe. |
| Çektiğiniz ekran görüntüleri, seçtiğiniz duvar kağıtları | göstermek ve kullanmak | Siz silene kadar. |

Şifreleme CryptoKit AES-GCM ile yapılacak; anahtar oturum Anahtar Zinciri'nizde
duracak, yani başka bir hesap ya da başka bir Mac bu veriyi okuyamayacak.

### İnternete ne gidecek

| Hizmet | Ne zaman | Ne alır |
|---|---|---|
| [Open-Meteo](https://open-meteo.com) | Widget'lar sekmesinde, bir yer adı yazdıktan sonra | o yer adı |
| [Wallhaven](https://wallhaven.cc), [Picsum](https://picsum.photos), [Bing](https://www.bing.com) | Duvar kağıtları sekmesinde; "Daily" açıksa günde bir | baktığınız bölüm |
| [LRCLIB](https://lrclib.net) | müzik çalarken, "Synced lyrics" açıksa (varsayılan kapalı) | şarkının adı ve sanatçısı |
| Takviminizin hizmeti | Ayarlar'a bağlantısını yapıştırdıktan sonra, belirli aralıklarla | o takvim için, bağlantısıyla yapılan istek |
| Web araması | yalnızca "Search the web for …" seçtiğinizde, tarayıcınızda | yazdığınız sözcükler |
| Güncelleme adresi | yalnızca projenin bir yayın adresi olduğunda ve "Look for updates" açıkken (varsayılan kapalı) | en yeni sürüm için bir istek |

İsteklerde çerez tutulmayacak ve sistemin web önbelleği kullanılmayacak. Her web
sitesinde olduğu gibi bu hizmetler internet adresinizi görür ve kendi gizlilik
kuralları geçerlidir.

## Ne yapabilirsiniz

- Herhangi bir sekmeyi **Settings, Tabs** altında kapatın.
- macOS izinlerini Sistem Ayarları, Gizlilik ve Güvenlik altından istediğiniz
  zaman geri alın. Condu izinsiz de çalışır; yalnızca o özellik gri görünür.
- Veri klasörünü silin: `~/Library/Application Support/Condu/`. Uygulama bir
  sonraki açılışta boş ayarlarla başlar.
- Uygulamayı tamamen kaldırmak için "Start when I log in" açıksa kapatın,
  Condu'dan çıkın, `Condu.app`'i ve veri klasörünü silin.

## Sorular

Deponun kayıt (issue) bölümünü kullanın. Kayda özel hiçbir şey koymayın: herkes
okuyabilir. Güvenlik açıkları için [SECURITY.md](SECURITY.md).
