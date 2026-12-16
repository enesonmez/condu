# Test planı

Bu belge Condu'nun nasıl sınandığını, bugün hangi testlerin olduğunu, hangilerinin
planlandığını ve neyin **sınanamadığını** anlatır. Sayılar commit `9c43d83`
itibarıyladır.

## 1. Düzeyler

| Düzey | Hedef | Komut | Ne sınar |
|---|---|---|---|
| Birim | `Tests/ConduCoreTests` | `make test` | Saf mantık: yerleşim, ayarlar, `FileGate`, takvim, cümle okuma, not ve görev kuralları |
| Çizim | `Tests/ConduKitTests` | `make test`, `make shots` | Sekmeler ve ada, pencere açmadan görsele çizilir; boş çıktı ve taşma hatadır; davranış sahte ev sahibiyle sınanır |
| Uçtan uca | `Tests/E2ETests` | `make e2e` | Paketlenmiş gerçek `Condu.app`, geçici veri klasörüyle başlatılır ve denetim soketiyle sürülür |
| Kapılar | `scripts/check-*.sh` | `make gates` | Boyut, uyumluluk, yasaklı API |
| Gerçek girdi | elle | (aşağıda) | Faz sonlarında gerçek fare ve klavyeyle kullanım |

Testler Swift Testing ile yazılır (`@Test`, `#expect`). Yalnızca Command Line
Tools kurulu bir Mac'te çalışırlar; `scripts/test.sh` gerekli çerçeve yollarını
kendisi ekler. Testler tek tek koşar (`--no-parallel`): çizim testleri AppKit
kullanır, uçtan uca testlerde de uygulamalar ekranda aynı yere konar.

`make all` sırasıyla `app`, `test`, `e2e`, `gates` çalıştırır.

## 2. Birim testleri

Bugün olanlar (`@Test` işlevi sayısıyla):

| Dosya | Sayı | Konu |
|---|---|---|
| `PlacementTests.swift` | 23 | Çentikli, çentiksiz ve harici ekranlar için sabit verilerle yerleşim; görünürlük kuralları; yay ve kaydırma |
| `ConfigTests.swift` | 27 | TOML alt kümesi, varsayılanlar, hata raporu, tek anahtar düzenleme |
| `FileGateTests.swift` | 17 | İzin verilen ve reddedilen yollar, `Kept` ve `.bad` dosyası, çeviri dosyaları, veri klasörünün yeri |
| `ShellLogicTests.swift` | 19 | Pop-up kuyruğu, başlatma seçenekleri, Ayarlar modeli |
| `CalendarTests.swift` | 28 | Gün ve ay hesabı, `WallClock`, hatırlatıcı cümleleri, hatırlatıcı listesi, not ve görev kuralları |

Commit edilmemiş, yazılmakta olan: `SearchClipTests.swift` (27; hesap, arama
sıralaması, raf, pano deposu, sayaç).

Kurallar:

- Yerleşim hiçbir zaman gerçek ekrandan sınanmaz; her Mac sınıfı için sabit
  `ScreenInfo` verilir.
- Saat testte kurulur (`Now.offset`); test gerçek saate bağlı olmaz.
- Kaynak projeden taşınan mantığın testleri de taşınır (hatırlatıcı cümleleri
  taşındı; ICS, RRULE ve hesap kendi fazlarında).

## 3. Çizim testleri

`Draw.panel(panel, "ad")` bir sekmeyi pencere açmadan görsele çizer ve şunları
denetler: çökme yok, görsel boş değil, hiçbir metin ya da şekil kutusundan
taşmıyor (`Painter.overflow`). Her sekme şu durumlarda çizilir:

- olağan genişlik (508) ve en dar genişlik (468),
- boş durum, birkaç öğe, çok öğe (kaydırma),
- uzun değerler (kesilmesi gereken başlıklar),
- uygun olan yerde açık tema (bugün yalnızca Notlar'da).

Davranış da bu düzeyde sınanır: `FakeHost` adanın yerine geçer (geçici veri
klasörü, gösterilen pop-up'ların listesi), `Draw.click` çizilen bölgeye basar,
`TestClock` saati istenen ana kurar ve ileri sarar.

Bugün olanlar: `ShellShots.swift` (4; sekme satırı, yer tutucu, 11 tema,
pop-up'lar) ve `LocalTabsTests.swift` (20; Notlar 6, Todo 6, Takvim 8).

`make shots` aynı testleri `CONDU_SHOTS` ile koşturur ve görselleri
`build/shots/` altına yazar. Görsellere gözle de bakılır: hizalama, okunurluk
ve tema renkleri testin göremeyeceği şeylerdir. Görseller uydurma içerikle
çizilir; gerçek kullanıcı verisi kullanılmaz.

## 4. Uçtan uca testler

`make e2e` önce `make app` ile paketi derler, sonra her test için uygulamayı
şöyle başlatır:

```
Condu.app/Contents/MacOS/Condu --data-dir <geçici klasör> --e2e <unix soketi>
```

- `--data-dir` sayesinde test kullanıcının gerçek veri klasörüne dokunmaz.
- `--e2e` verilmeden denetim soketi hiç açılmaz. Soket dosyası yalnızca
  kullanıcının kendisine açıktır (kip 0600) ve satır başına bir JSON iletisi
  taşır.
- Testteki `Condu` sınıfı uygulamayı sürer: `open("notes")`, `click("todo.fold")`,
  `type("cal.new", "tea in 10 minutes", commit: true)`, `send("close")`,
  `send("clock", ["advance": 600.0])`, `state()`, `panel("calendar")`, `shot()`,
  `restart()`.
- Bağlantı açma istekleri yakalanır; test tarayıcı açmaz.

### Bugünkü senaryolar

Kabuk (`ShellTests.swift`, 15):

1. Başlar ve ekranın üst ortasında durur.
2. İmleç üzerine gelince açılır, ayrılınca kapanır.
3. Kısa bir uğrama açmaz.
4. Her sekme açılır ve bir şey çizer.
5. Son açık sekme yeniden başlatmada hatırlanır.
6. `config.toml` düzenlenince değişiklik hemen uygulanır.
7. Bozuk ayar bildirilir, geri kalanı yine uygulanır.
8. Ayarlar tek anahtar yazar ve yorumları korur.
9. Ayarlar penceresi her sayfada açılır.
10. Pop-up görünür ve gider.
11. Tam ekran uygulamada gizlenir ve geri gelir.
12. Duraklatınca yeniden gösterilene kadar gizli kalır.
13. Ayardaki dili konuşur.
14. Veri klasöründe yalnızca kendi dosyaları olur.
15. Bilinmeyen bağımsız değişkenle ikinci başlatma bunu söyler ve çıkar.

Yerel sekmeler (`LocalTabsE2E.swift`, 6):

1. Not yazılır, kaydedilir ve yeniden başlatmadan sonra oradadır; ikinci not
   silinince dosyadan da gider.
2. Görevler eklenir (biri tarihli), işaretlenir, yeniden başlatmada kalır,
   bitenler temizlenir.
3. Hatırlatıcı, ada kapalıyken zamanı gelince söylenir; tıklanınca Takvim açılır.
4. Uygulama kapalıyken kaçırılan hatırlatıcı bir sonraki açılışta bir kez
   söylenir.
5. Ada açıkken zamanı gelen hatırlatıcı, ada kapanana kadar bekler.
6. Takvim aylar ve günler arasında gezer.

### Planlanan senaryolar

| Faz | Senaryo |
|---|---|
| 2 | Pano yakalama (test önceki panoyu geri koyar), raf, arama, AI kutucukları |
| 3 | Yerel sahte sunucuyla ICS, hava durumu, duvar kağıtları, şarkı sözleri |
| 4 | Sahte bağdaştırıcıyla Hızlı Kontroller; ses düzeyi (kısa süre değiştirilir, geri konur) |
| 5 | Dönüştürücüler: asıl dosya değişmez, hiçbir dosyanın üzerine yazılmaz |
| 6 | Güncelleme (sahte sunucu), yazma çiti (`sandbox-exec`), 60 saniyelik dayanıklılık |

## 5. Kapılar

| Betik | Sınadığı |
|---|---|
| `scripts/check-size.sh` | Paket ≤ 10 240 KB; hem dosya boyutları toplamı hem diskte kapladığı yer |
| `scripts/check-compat.sh` | `minos 11.0`, yalnızca arm64, private framework bağlantısı yok |
| `scripts/check-forbidden.sh` | Kaynakta yasaklı çağrı yok (yönetici yetkisi, `defaults write`, listede olmayan süreç başlatma, private API adları…); liste [SECURITY.md](../SECURITY.md) içinde |

Planlanan: `scripts/measure.sh` (boşta bellek ve CPU) ve `scripts/package.sh`.
`Makefile` içinde hedefleri var ama betikler henüz yazılmadı; Faz 6.

## 6. Canlı testlerin kuralları

Testler kullanıcının Mac'inde koşar, o yüzden:

- Hiçbir test kullanıcının veri klasörüne, belgelerine ya da ayarlarına yazmaz.
- Ses düzeyi ve duvar kağıdı testleri (Faz 3–4) gerçek ayarı kısa süre değiştirir
  ve test düşse bile geri koyar.
- Wi-Fi, Bluetooth ve karanlık mod testlerde **hiç** değiştirilmez; anahtarlama
  sahte bağdaştırıcıyla sınanır.
- Pano testi önceki panoyu geri koyar.
- Testler ağa çıkmaz; ağ gereken her şey yerel sahte sunucuyla sınanır.
- "End app" testi yalnızca testin kendi başlattığı bir süreci sonlandırır.

## 7. İzin gerektiren testler

Şu özelliklerin testleri (hepsi Faz 4–5) yalnızca kullanıcı izni verdiyse koşar:
ses tuşlarını yakalama (Erişilebilirlik), müzik denetimi (Otomasyon),
bildirimler (Tam Disk Erişimi), Wi-Fi adları (Konum), ekran görüntüsü (Ekran
Kaydı).

- İzni test kendisi veremez ve vermeye çalışmaz.
- İzin yoksa test **"izin bekliyor"** diye raporlanır. Bu "geçti" değildir ve faz
  raporunda ayrı sayılır.
- Uygulama geçici imzalıdır; her yeniden derlemede macOS izinleri sıfırlayabilir.

Bugün uygulama hiçbir izin istemiyor; bu sınıfta test yok.

## 8. Dürüst sınırlar

- Condu yalnızca **MacBook Air M2 (Mac14,2), macOS 26.3.1** üzerinde
  çalıştırıldı.
- **macOS 11–15: kanıtlanmadı.** Bu makinede çalıştırılamazlar. Uyum iki dolaylı
  yolla sağlanır: derleyici 11.0 hedefiyle `#available` olmadan yeni API
  kullanımını reddeder, `check-compat.sh` ikilinin `minos` değerini ve
  bağlantılarını denetler. Bu, uygulamanın o sürümlerde doğru *davrandığını*
  kanıtlamaz.
- **Diğer Mac'ler ve harici ekranlar: kanıtlanmadı.** Yerleşim yalnızca mantık
  düzeyinde, sabit verilerle sınanır.
- Otomatik başlatma (`SMAppService`, eski sürümlerde LaunchAgent) yazıldı ama
  sınanmadı.
- Yazma çiti testi henüz yok. Yazıldığında `sandbox-exec` bulunamazsa
  "atlandı" sayılacak.
- Bellek ve CPU ölçülmedi ([footprint.md](footprint.md)).

## 9. Elle denetim listeleri

Aşağıdaki listeler henüz **hiç uygulanmadı**. Uygulayan kişi sonucu, makine ve
macOS sürümüyle birlikte bu dosyaya işler.

### macOS 11–15 (sanal makine ya da eski Mac, Apple Silicon)

Her sürüm için (11, 12, 13, 14, 15):

- [ ] `Condu.app` açılıyor, çökmüyor; menü çubuğu simgesi görünüyor.
- [ ] Ada ekranın üst ortasında; üzerine gelince açılıyor, ayrılınca kapanıyor.
- [ ] 15 sekme simgesinin hepsi çiziliyor (SF Symbols yedekleri çalışıyor, boş
      kutu yok).
- [ ] 11 temanın hepsi okunur; bulanıklık görünüyor.
- [ ] Not yazılıyor, yeniden başlatmada duruyor.
- [ ] Hatırlatıcı zamanı gelince söyleniyor.
- [ ] `config.toml` düzenlenince değişiklik uygulanıyor.
- [ ] Ayarlar penceresi açılıyor, bir ayar değişince dosyaya yazılıyor.
- [ ] Tam ekran bir uygulamada ada gizleniyor.
- [ ] Otomatik başlatma açılıp oturum yeniden açılınca uygulama başlıyor;
      kapatılınca başlamıyor (11–12'de LaunchAgent dosyası, 13+'ta Giriş Öğeleri).
- [ ] Veri klasöründe yalnızca beklenen dosyalar var.

### Çentiksiz Mac

- [ ] Ada menü çubuğunun hemen altında, ortada; menü çubuğu öğelerini örtmüyor.
- [ ] İnce, boşta ve açık durumların geçişleri düzgün.

### Harici ekran

- [ ] Yalnızca harici ekran bağlıyken ada o ekranda.
- [ ] İki ekranla: `follow` kipinde ada imlecin olduğu ekrana geçiyor;
      `primary` kipinde ana ekranda kalıyor.
- [ ] Ekran takılıp çıkarılınca ada kayboluyor ya da yanlış yerde kalmıyor.
- [ ] Farklı ölçekli (Retina ve Retina olmayan) ekranlarda çizim net.

### Faz sonu gerçek girdi turu

- [ ] Gerçek fareyle açma, sekme değiştirme (tıklama ve kaydırma), kapatma.
- [ ] Gerçek klavyeyle yazma; Türkçe karakterler ve emoji klavyesi.
- [ ] O fazda gelen her özelliğin bir kez gerçek kullanımı ve ekran görüntüsü.
