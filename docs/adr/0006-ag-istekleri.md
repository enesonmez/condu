# ADR 0006: Ağ istekleri tek bağdaştırıcıdan, yalnızca kullanıcı isteyince

Durum: kabul edildi (Faz 3)

**Not (27 Aralık 2026):** sorulan sunucuların listesi artık
[PRIVACY.md](../../PRIVACY.md#what-goes-online) ile README'nin tablosundadır;
SECURITY.md oraya bağlanır.

## Bağlam

Faz 2'nin sonuna kadar uygulamada ağ kodu yoktu; belgeler bunu söz olarak
veriyordu. Faz 3'ün dört özelliği internetten bir şey ister: bağlantıyla takip
edilen takvimler, hava durumu, duvar kağıtları ve şarkı sözleri. Bu, uygulamanın
dışarıyla konuştuğu ilk yerdir ve iki sözü zorlar:

- **Gizlilik.** Hesap yok, izleme yok, kullanıcı hakkında hiçbir şey gitmez.
  Bir takvimin gizli bağlantısı ise o takvimin anahtarıdır; sızarsa takvim
  okunur.
- **Sistem ve dosyalar.** İnternetten gelen şey güvenilmezdir: beklenenden
  büyük olabilir, resim diye başka bir şey gelebilir, bir ad dosya yolu gibi
  yazılmış olabilir.

Kaynak proje aynı hizmetleri kullanır ve aynı ilkeyi koyar: istenmeden hiçbir
şey internete gitmez. Condu'da buna üç kısıt eklenir: dış bağımlılık yok
([ADR 0001](0001-swift-appkit.md)), `async/await` yok (macOS 11'de eşzamanlılık
kitaplığı yok), ve testler kullanıcının Mac'inde koşar.

## Karar

- **Tek çıkış.** Bütün istekler `NetSource` protokolünün arkasındaki tek
  bağdaştırıcıdan geçer (`Sources/ConduKit/System/Net.swift`, gerçeği `URLNet`)
  ve `host.services.net` ile alınır. Hiçbir sekme `URLSession`'ı kendisi
  kullanmaz. Kurallar saf koddur (`Sources/ConduCore/NetRules.swift`) ve ağsız
  sınanır.
- **Kullanıcı istemeden hiçbir şey sorulmaz.** İstek yalnızca şunlardan biri
  olunca çıkar: bir takvim bağlantısı yapıştırıldı; hava durumu için bir yer
  yazıldı; Duvar Kağıtları sekmesi açıldı ya da "her gün yeni duvar kağıdı"
  açıldı; şarkı sözleri açıldı (varsayılan kapalı; soran sekme Faz 4'te). Yeni
  kurulmuş ve hiçbirini yapmamış bir Condu hiç bağlantı kurmaz.
- **Hiçbir şey taşımayan oturum.** `URLSessionConfiguration.ephemeral`; çerez
  deposu, disk önbelleği ve kimlik bilgisi deposu kapalı. Kullanıcı adı ve
  parola hiçbir zaman gönderilmez; sunucunun kimlik sorusu iptal edilir.
- **Yalnızca https.** Başka şema, sunucu adı olmayan ya da içinde kullanıcı adı
  taşıyan adres sorulmaz. Yönlendirme yalnızca https'e izlenir. `webcal://`
  takvim bağlantısı https üzerinden sorulur.
- **Tek kimlik:** `User-Agent: Condu/<sürüm>`. `Accept-Language: en` ve
  `Accept: */*` de Condu tarafından yazılır; böylece `URLSession`'ın her isteğe
  kendiliğinden koyacağı tercih edilen diller listesi gitmez.
- **Boyut sınırı.** Çağıran en çok kaç bayt beklediğini söyler; fazlası
  okunmadan (sunucu uzunluğu bildiriyorsa) ya da sınırı aştığı anda reddedilir.
  Takvim dosyası 10 MB, tam resim 40 MB, küçük kart 4 MB, JSON 8 MB.
- **Sabır 20 saniye;** bağdaştırıcı kendiliğinden yeniden denemez.
- **Ana iş parçacığında istek yok.** Çağrılar eşzamanlıdır ve `Work` ile arka
  kuyrukta yapılır; ana iş parçacığında yapılan istek reddedilir.
- **Adres günlüğe yazılmaz.** Takvim bağlantısı diske yalnızca mühürlü yazılır
  ([SECURITY.md](../../SECURITY.md), "Secret data").
- **Gelen şey denetlenir.** Resim JPEG ya da PNG gibi başlamalıdır; tam resim
  geldiği gibi yazılmaz, kesilip JPEG olarak yeniden yazılır. Resim adları
  dosya adı ya da adres olmadan önce düz adlarla sınırlanır
  (`WallSources.safeID`). Takvim dosyasında etkinlik ve tekrar sayısı
  sınırlıdır. Her şey `FileGate` üzerinden, yalnızca veri klasörüne yazılır.
- **Testlerde gerçek internet yok.** Çizim testleri `NoNet` ya da `FakeNet`
  alır. `--e2e` ile başlayan uygulama isteklerini yalnızca `CONDU_NET` ile
  verilen, 127.0.0.1'deki sahte sunucuya gönderir
  (`/<gerçek sunucu>/<yol>?<sorgu>`); verilmemişse her istek yanıtsız kalır.
  Gerçek hizmetlere soran testler ayrıdır ve yalnızca elle,
  `CONDU_LIVE_NET=1` ile koşar.
- **Sunucu listesi belgelidir.** Sorulan her sunucu README'nin "What goes
  online" tablosunda, [PRIVACY.md](../../PRIVACY.md) ve
  [SECURITY.md](../../SECURITY.md) içinde yazılıdır; yeni bir sunucu bu üç yere
  satır eklemeden gelmez.

## Sonuçlar

Olumlu:

- "Ne zaman, kime, ne gidiyor" sorusunun yanıtı tek dosyadan ve birkaç saf
  işlevden okunur; kurallar birim testleriyle sınanır (`NetRulesTests`).
- Çerez, önbellek ve oturum olmadığı için hizmetler istekleri birbirine
  bağlayacak bir şey almaz (internet adresi dışında).
- Testler neyin sorulmadığını da söyleyebilir: sahte ağ ve sahte sunucu her
  isteği hatırlar.
- Dış kitaplık olmadan, paket boyutuna yalnızca kendi kodumuz eklenir.

Olumsuz:

- Koruma bir sözleşmedir. Bir sekmenin `URLSession`'ı doğrudan kullanmasını
  çalışma anında durduran bir şey yoktur; `check-forbidden.sh` kaynakta
  `Net.swift` dışında `URLSession`, `URLRequest(`, `NWConnection` ve
  benzerlerini arar ve bulursa kapı kapanır, ama bu bir metin taramasıdır.
- Hizmetler kullanıcının internet adresini görür; bu, isteği yapmanın
  kaçınılmaz sonucudur.
- Önbellek olmadığı için aynı şey yeniden indirilebilir. Bunu çağıranlar kendi
  kurallarıyla azaltır: günün listesi ve kartlar veri klasöründe durur, hava
  durumu en çok 30 dakikada bir sorulur.
- Eşzamanlı çağrı bir arka iş parçacığını yanıt gelene kadar bekletir. İstek
  sayısı az olduğu için kabul edildi.
- Hizmetler başkalarınındır: adresleri, sınırları ve yanıtları değişebilir.
  Sahte sunucuyla geçen bir test, gerçek hizmetin bugün aynı yanıtı verdiğini
  kanıtlamaz; bunun için elle koşulan canlı testler vardır ve yalnızca
  koşuldukları günü gösterirler.
- İnternetten gelen resimler uygulamanın içinde, macOS'in kendi ImageIO'su ile
  çözülür.
- Yalnızca https kuralı, http ile sunulan bir takvim bağlantısını dışarıda
  bırakır.

## Değerlendirilen seçenekler

- **Dış bir HTTP kitaplığı.** Yeniden deneme, önbellek ve daha rahat bir arayüz
  verirdi; sıfır bağımlılık kararına aykırı, paketi büyütür ve gereken her şey
  `URLSession`'da var. Elendi.
- **`URLSession.shared`.** En kısa yol; sistemin ortak çerez deposunu ve disk
  önbelleğini kullanır. "Çerez yok, önbellek yok" sözü verilemezdi. Elendi.
- **Her sekmenin kendi oturumu.** Kurallar dört yere dağılır, biri unutulur ve
  testte tek bir yerden sahtesiyle değiştirilemez. Elendi.
- **`async/await` ile `URLSession`.** macOS 11'de eşzamanlılık kitaplığı
  yoktur ve pakete gömülmesi gerekir. Elendi; iş `DispatchQueue` üzerindeki
  `Work` ile yapılır.
- **Süreç başlatarak indirmek (`curl`).** Süreç başlatma yalnızca
  `Run.swift`'ten geçebilir ve o dosya henüz yok; ayrıca çerez, yönlendirme ve
  boyut kurallarını dışarıdaki bir araca bırakmak demek. Elendi.

  _Not (18 Aralık 2026, Faz 5):_ `Run.swift` artık vardır
  ([ADR 0008](0008-surec-baslatma-ve-sonuc-teslimi.md)), ama listesinde yalnızca
  `screencapture` ve LibreOffice'in `soffice`'si bulunur; `curl` yoktur ve bu
  seçeneğin elenme nedeninin ikinci yarısı (kuralların dışarıdaki bir araca
  bırakılması) olduğu gibi durur.
- **Testlerde gerçek hizmetlere sormak.** Testleri ağa, hizmetin o günkü
  durumuna ve kullanıcının bağlantısına bağlar; her koşuda kullanıcının
  Mac'inden dışarı istek çıkarır. Elendi; yalnızca elle açılan ayrı testler
  olarak kaldı.
- **Açılışta veri getirmek** (hava durumu ve duvar kağıtları hazır olsun diye).
  Kullanıcı istemeden istek çıkarır. Elendi; tek istisna, kullanıcının kendi
  açtığı "her gün yeni duvar kağıdı" ve takip ettiği takvimlerdir.
