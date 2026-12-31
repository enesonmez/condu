# ADR 0007: İzinler isteğe bağlı, kendiliğinden sorulmaz; macOS'e yalnızca public yollarla ulaşılır

Durum: kabul edildi (Faz 4). Karardaki gerçek bağdaştırıcıların izin isteyen
kısımları yalnızca betikli ikizleriyle sınandı; gerçek macOS'e karşı henüz
çalıştırılmadı.

**Not (27 Aralık 2026):** çalara sorulan sorular artık `NSAppleScript` ile
ana iş parçacığında değil, elle kurulan Apple Event'lerle arka planda gider;
çaların düğmeleri ve karanlık mod betik olarak kaldı (31 Aralık 2026'dan beri onlar da
elle kurulan olaylardır; `NSAppleScript` artık kullanılmaz)
([TEKNIK-TASARIM.md](../TEKNIK-TASARIM.md#müzik)). Erişilebilirlik izni sonradan
verilince birkaç saniyede fark edilir. İzin isteyen yollar elle denendi
([TEST-PLANI.md](../TEST-PLANI.md), bölüm 9).

## Bağlam

Faz 3'ün sonuna kadar Condu macOS'ten hiçbir izin istemiyordu. Faz 4'ün altı
özelliği (Müzik, Hızlı Kontroller, Mac'ten gelen pop-up'lar, Görev Yöneticisi,
Ekran süresi, Bildirimler) uygulamanın kendi klasörünün dışına uzanır: başka
uygulamalara soru sorar, Mac'in anahtarlarını okur ve çevirir, çalışan
programları ölçer, bir uygulamayı sonlandırabilir, Bildirim Merkezi'ni okur,
ses tuşlarını macOS'ten alır. Bunların beşi bir macOS izninden geçer:
Otomasyon, Erişilebilirlik, Tam Disk Erişimi, Konum, Bluetooth.

Bu, daha önce verilmiş sözleri zorlar:

- **Yalnızca public API** ([ADR 0002](0002-yalnizca-public-api.md)). Kaynak
  projenin bu özelliklerinin bir kısmının macOS'te public bir karşılığı yok:
  sistem genelinde "şu an çalan", Bluetooth'un gücü, Night Shift, Odak,
  parlaklık, GPU kullanımı, bir Bluetooth aygıtının pili.
- **Sistem dosyalarına dokunulmaz, yönetici yok.** Bildirim Merkezi'nin
  veritabanı macOS'in kendi dosyasıdır ve düzeni belgelenmemiştir.
- **Süreç yalnızca `Run.swift` üzerinden başlatılır**; o dosya henüz yok.
  AppleScript'in alışılmış yolu `osascript` çalıştırmaktır.

  _Not (18 Aralık 2026, Faz 5):_ `Run.swift` Faz 5'te yazıldı
  ([ADR 0008](0008-surec-baslatma-ve-sonuc-teslimi.md)); bu ADR'nin yazıldığı
  Faz 4'te yoktu ve Faz 4 hiçbir süreç başlatmaz.
- **Gizlilik.** Okunacak şeylerin çoğu kullanıcıya aittir: bildirimler, çalan
  parça, ağ adları, hangi uygulamanın ne kadar kullanıldığı, basılan tuşlar.
- **Testler kullanıcının Mac'inde koşar.** Test, kullanıcının bildirimlerini
  okuyamaz, karanlık modunu ya da Wi-Fi'sini çeviremez, bir uygulamasını
  sonlandıramaz; izni de kendisi veremez.

Tam Disk Erişimi ve Erişilebilirlik ayrıca geniş izinlerdir: biri korunan
dosyaların çoğunu okutur, diğeri girdi olaylarını gösterir. Kullanıcıdan
bunları istemek, ne için istendiğini ve neyin yapılmadığını tam söyleyebilmeyi
gerektirir.

## Karar

- **Yalnızca public yollar.** Ses Core Audio ile; Wi-Fi CoreWLAN ile;
  Bluetooth aygıtları IOBluetooth ile; pil I/O Kit'in güç kaynaklarıyla; açık
  ve koyu, okurken `AppleInterfaceStyle` kullanıcı varsayılanıyla, değiştirirken
  System Events'e AppleScript ile; müzik, çalarların herkese gönderdiği
  dağıtık bildirimle ve AppleScript ile; ölçüm Mach host istatistikleri,
  libproc, I/O Kit'in disk sayaçları ve `getifaddrs` ile; sonlandırma
  `NSRunningApplication` ile; ekran süresi `NSWorkspace` bildirimleriyle;
  bildirimler SQLite3 ile salt-okunur; ses tuşları `CGEventTap` ile.
- **Public yolu olmayan şey yapılmaz.** Kutucuğu varsa Sistem Ayarları'nın
  sayfasını açar (Night Shift, Odak, Display, Battery, Bluetooth'un kendisi);
  yoksa özellik hiç yoktur (GPU kutucuğu, tarayıcıda çalan, aygıt pili,
  parlaklık adımları, bildirimi merkezden kapatma). Belgelenmemiş kayıt
  anahtarı, private framework ya da `defaults write` ile "bir yolu bulunmaz".
- **Her izin isteğe bağlıdır.** İzni olmayan özellik gösterebildiğini gösterir
  ve gerisi için nasıl izin verileceğini, Sistem Ayarları'nın sayfasını açan
  bir düğmeyle söyler. Hiçbir izin uygulamanın geri kalanını durdurmaz.
- **Condu kendiliğinden izin sorusu çıkarmaz.** macOS'in sorusunu doğuran
  çağrı ancak kullanıcı o sorunun ait olduğu şeyi yaptıktan sonra yapılır:
  Müzik sekmesinde "Allow…" ya da çaların bir düğmesine basmak (Otomasyon: o
  çalar), Dark mode kutucuğuna basmak
  (Otomasyon: System Events), Wi-Fi listesinde "Allow…" demek (Konum),
  Bluetooth listesini açmak (Bluetooth). Erişilebilirlik ve Tam Disk Erişimi
  hiç istenmez: birine yalnızca `AXIsProcessTrusted()` ile bakılır, diğeri için
  kullanıcı sekmede "Switch on" der; ikisinde de Condu'yu Sistem Ayarları'na
  kullanıcı kendisi ekler.
- **Bu yüzden Bildirimler varsayılanda kapalıdır.** `[notifications] system`
  varsayılanı `true` iken `false` yapıldı; ayar kapalıyken merkezin dosyasına
  hiç bakılmaz.
- **İznin verildiği saklanmaz, her seferinde macOS'e sorusuz bakılır**
  (`AEDeterminePermissionToAutomateTarget`, `CBManager.authorization`). İlk
  sürüm bunu `music.json` içinde hatırlıyor ve sekmenin açılmasını "evet"
  sayıyordu; ikisi de yanlıştı (17 Aralık 2026'da elle bulundu): ada son
  kullanılan sekmede açılır ve macOS izni yeniden derlemede unutur, böylece
  soru ortada neden yokken çıkıyordu. Saklanan tek işaret Bluetooth listesinin
  kullanıldığıdır (`controls.json`, `{"bluetooth": true}`).
- **AppleScript uygulamanın içinde çalışır** (`NSAppleScript`); süreç
  başlatılmaz, `osascript` kullanılmaz, `Run.swift` hâlâ yoktur (Faz 5 onu
  yazdı; AppleScript bu kararla yine uygulamanın içinde çalışır, `Run.swift`'e
  girmez). Üç muhatap
  vardır: Music, Spotify, System Events. Betik metinleri kodda sabittir;
  içlerine giren tek şeyler bir saniye değeri, 0–100 arası bir ses ve
  `true`/`false`'tur. `NSAppleScript` ana iş parçacığında çalışmak zorunda
  olduğu için her betik kısa bir zaman aşımıyla sarılıdır (çalarlar için 2,
  System Events için 3 saniye).
- **Çalışmayan çalara hiçbir şey söylenmez**, çünkü `tell` onu başlatırdı.
  Condu hiçbir zaman Music'i ya da Spotify'ı başlatmaz. (System Events
  macOS'in penceresiz kendi yardımcısıdır; seslenilince macOS onu kendisi
  başlatır.)
- **Bildirim Merkezi salt-okunur açılır** (`SQLITE_OPEN_READONLY`), tek bir
  sabit `SELECT` ile; hiçbir kayıt silinmez ya da işaretlenmez. Düzen
  beklenene uymuyorsa bağdaştırıcı "okunamıyor" der ve sekme bunu söyler;
  tahmin yürütülmez. Okunan hiçbir şey diske ya da günlüğe yazılmaz.
- **Olay dinleyicisi dar tutulur.** Yalnızca izin varken ve onu isteyen bir
  pop-up açıkken kurulur; maskesi iki olay türüdür (üst sıradaki medya tuşları
  ve değiştirici tuş değişimleri); olağan tuş basışları maskede yoktur. Ses ve
  sessiz dışındaki medya tuşları dokunulmadan geçer; değiştiricilerden
  yalnızca Caps Lock'a bakılır.
- **Uygulama sonlandırma dar tutulur.** Yalnızca kullanıcının kendi, Dock'ta
  yeri olan uygulaması; önce onay, sonra uygulamanın kendi "Çık"ı
  (`terminate()`), ancak 3 saniye sonra hâlâ oradaysa ve kullanıcı bir kez
  daha derse `forceTerminate()`. Sinyal, `kill` ve yönetici yoktur.
- **Hiçbir şey açılmadan dinlenmez.** Görev Yöneticisi ve Hızlı Kontroller
  Mac'i yalnızca sekmeleri açıkken okur; pop-up'ların her kaynağı yalnızca o
  pop-up açıkken dinlenir; Ekran süresi ve Müzik yalnızca sekmeleri açık
  konumdayken.
- **Her yol bir bağdaştırıcının arkasındadır ve her bağdaştırıcının betikli
  bir ikizi vardır.** Çizim testleri ikizi kendileri koyar; `--e2e` ile
  başlayan uygulamada hepsi ikizdir. Hiçbir test bir çalara sormaz, bir
  anahtarı çevirmez, bir tuşu almaz, bir uygulamayı sonlandırmaz ya da
  kullanıcının bildirimlerini okur. Gerçek Mac'e karşı yalnızca izin
  gerektirmeyen okumalar koşar; gerçek ses düzeyini oynatan tek test elle
  istenince koşar ve geri koyar.

## Sonuçlar

Olumlu:

- Kullanıcıya her izin için ne istendiği, ne zaman sorulacağı ve verilmezse
  ne olacağı tam söylenebilir (README "Permissions",
  [PRIVACY.md](../PRIVACY.md), [SECURITY.md](../../SECURITY.md)).
- Yeni kurulmuş bir Condu hiçbir izin sorusu çıkarmaz ve hiçbir izin
  olmadan çalışır.
- Süreç başlatılmadığı için 5 numaralı kural olduğu gibi durur:
  `check-forbidden.sh` kaynakta `Process()` bulmaz, `Run.swift` hâlâ yoktur.
  _(Not, 18 Aralık 2026: Faz 5'te `Run.swift` yazıldı ve artık iki programı
  başlatır; bu cümle Faz 4'ün sonu için doğrudur.)_
- Testler kullanıcının Mac'ine dokunmaz ve verisini okumaz; "izin yokken ne
  olur" da betikle sınanabilir.
- macOS güncellemelerinde kırılma yüzeyi dar: private bir şeye bağlılık yok.

Olumsuz:

- **Kanıt eksiği.** Betikli ikizler sekmeleri sınar, gerçek bağdaştırıcıları
  değil. AppleScript ile çalara sormak, karanlık modu çevirmek, olay
  dinleyicisi, gerçek Bildirim Merkezi dosyası, IOBluetooth, CoreWLAN taraması
  ve gerçek bir uygulamayı sonlandırmak hiç çalıştırılmadı. Bunu kapatmanın
  yolu elle denetim listesidir ([TEST-PLANI.md](../TEST-PLANI.md)).
- **Bildirimler kırılgandır.** Dosyanın yeri ve düzeni macOS'e aittir ve
  belgelenmemiştir; bir sürümde değişirse sekme yalnızca "okunamıyor" der.
  macOS 26'daki düzen görülmedi. Ayrıca yazma öncesi günlük kipindeki bir
  veritabanında SQLite'ın salt-okunur okuyucusu yandaki `-shm` dosyasını
  kullanabilir; gerçek merkezde bunun olup olmadığına bakılmadı.
- **Tam Disk Erişimi tek bir dosya için geniş bir izindir.** Sınırı koyan
  macOS değil Condu'nun kendi kodudur; kullanıcı bunu söze güvenerek verir.
- **Erişilebilirlik de öyle.** Dinleyicinin dar maskesi kodda yazılıdır; izin
  ise macOS açısından daha fazlasına olanak tanır.
- İzin sonradan verilince uygulama bunu her zaman hemen fark etmez:
  Erişilebilirlik'e başlangıçta, uyanışta, ayar değişince ve Ayarlar'daki
  düğmeden sonraki beş dakika boyunca bakılır.
- Kaynak projenin bazı özellikleri yoktur: tarayıcıda çalan, GPU, parlaklık,
  Night Shift ve Odak anahtarları, Bluetooth'un gücü, bir ağa katılma,
  bildirimi merkezden kapatma.
- AppleScript ana iş parçacığını en çok zaman aşımı kadar tutabilir.
- Çalarlar için bir tıklama daha gerekir: sekme açılınca önce yalnızca
  bildirimlerin söylediği görünür, kapak ve düğmeler "Allow…"dan sonra gelir.

## Değerlendirilen seçenekler

- **Private framework'ler** (sistem genelinde "şu an çalan", parlaklık, Night
  Shift, Bluetooth gücü için bilinenler). Kaynak projeyle birebir özellik
  verirdi; [ADR 0002](0002-yalnizca-public-api.md) ile yasak. Elendi.
- **GPU'yu belgelenmemiş kayıt anahtarlarından okumak.** macOS bunun için
  belgelenmiş bir çağrı vermez. Elendi, kutucuk çıkarıldı.
- **İzinleri ilk açılışta toplu istemek** (bir "hoş geldin" ekranı). Kullanıcı
  ne için verdiğini bilmeden beş soru görürdü; kullanılmayacak özellikler için
  de izin alınırdı. Elendi.
- **`osascript` çalıştırmak.** Ana iş parçacığını tutmazdı ve zaman aşımı
  dışarıdan kesilebilirdi; ama süreç başlatmak demek (`Run.swift` ve izin
  listesi; Faz 5'ten beri `Run.swift` vardır, listesinde `osascript` yoktur), ayrıca betik metnini bir komut satırına taşımak demek. Elendi.
- **Bildirimleri varsayılanda açık bırakmak** (ayarın önceki varsayılanı).
  İlk okuma macOS'in koruduğu bir dosyaya kullanıcı istemeden dokunmak olurdu.
  Elendi; sekme kullanıcı açana kadar kapalıdır.
- **Bildirim veritabanının düzenini sürüme göre tahmin etmek** (tablo ve alan
  adlarını denemek). Yanlış bir tahmin yanlış ya da eksik şey gösterirdi.
  Elendi; bilinen düzen uymuyorsa sekme söyler.
- **Erişilebilirlik iznini Condu'nun istemesi** (macOS'in penceresini
  açtırarak). Geniş bir izin için kullanıcı istemeden soru çıkarmak olurdu.
  Elendi; izne yalnızca bakılır. İzin yokken Core Audio'nun "düzey değişti"
  bildirimi kullanılır: tuş macOS'te kalır, düzey yine adada görünür.
- **Uygulamayı sinyalle sonlandırmak** (`kill`). Uygulamaya kaydetme fırsatı
  vermez ve süreç düzeyinde çalışır; `NSRunningApplication` uygulamanın kendi
  "Çık"ını çağırır. Elendi.
- **Testlerde gerçek bağdaştırıcıları koşturmak, izin yoksa "izin bekliyor"
  demek.** Planın ilk hali buydu. İzin verilmiş bir Mac'te bile testler
  kullanıcının Mac'ini değiştirir ya da verisini okurdu. Betikli ikizler
  seçildi; gerçeğine karşı deneme elle denetim listesine bırakıldı.
- **Ekran süresi için sık yoklama** (kaynaktaki gibi birkaç saniyede bir).
  macOS öne gelen uygulamayı kendisi bildirdiği için gereksiz. Elendi;
  yalnızca boş sandalyeyi ve arkada çalışanları görebilmek için 15 saniyelik
  seyrek bir bakış kaldı.
