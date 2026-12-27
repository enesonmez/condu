# Stil rehberi

Bu belge Condu'da kodun, arayüzün, metinlerin ve belgelerin nasıl yazıldığını
anlatır. Kurallar bugünkü koddan çıkarıldı; yeni yazılan şey eskisine
benzemelidir. Kesin kurallar (neye dokunulmaz, hangi API yasak)
[CLAUDE.md](../CLAUDE.md) içindedir; burası "nasıl görünür" kısmıdır.

## 1. Kod

### Dosyalar

- `Sources/` altındaki her dosya kısa bir açıklamayla başlar: dosya ne yapar ve
  **neden** böyle yapar. Nasıl yaptığını kod söyler.

  ```swift
  // The Notes tab: the notes at the left, the open one at the right, ready to
  // write in. Whatever is written is saved by itself, in notes.json.
  ```

- Saf mantık `ConduCore`'a (yalnızca Foundation), pencere, çizim ve sistem
  `ConduKit`'e girer. `ConduCore` içindeki bir dosya AppKit istiyorsa yeri
  yanlıştır. Saf dosyaların başlık yorumunda "(pure)" yazar.
- Bir sekmenin yeri `Sources/ConduKit/Panels/<Ad>Panel.swift` dosyasıdır.
  Mantığı büyürse `ConduCore`'da kendi dosyasına taşınır ve orada test edilir;
  arka plan işi ya da bir parçası büyürse aynı klasörde kendi dosyasını alır
  (`WallpaperJobs.swift`, `WeatherTile.swift`).
- Uzun dosyalar `// MARK: Başlık` ile bölünür.

### Yorumlar

- Yorumlar İngilizce, kısa ve düz cümlelerdir. Yazım Britanya İngilizcesidir:
  `colour`, `centre`, `licence`. Koddaki adlar da öyledir (`.centre`,
  `centred(w:h:)`).
- Yorum nedeni söyler, kodu yinelemez. İyi örnek:
  `// One blank note is enough.`
- Herkese açık üyelerin üstünde `///` ile tek cümle durur. Birim varsa yazılır:
  `/// Minutes of local time since 1970.`

### Adlar

- Türler ad, işlevler eylemdir; kısa ve gündelik sözcükler seçilir: `Kept`,
  `FileGate`, `takeDue`, `tidied`, `most`. Kısaltma yalnızca yerel değişkende
  (`p` çizer, `r` dikdörtgen).
- Sınırlar türün üstünde sabit olarak durur ve adı `most`'tur
  (`Notes.most`, `Todos.most`, `ReminderList.most`).
- Eylem kimlikleri `sekme.eylem` biçimindedir: `note.new`, `todo.toggle`,
  `cal.next`. Metin alanı kimlikleri de öyle: `todo.new`, `note.<id>`. E2E
  testleri bu adlarla tıklar ve yazar; ad değişirse test de değişir.

### Yapı

- Erken çıkış: `guard … else { return }`. İç içe `if` yerine.
- Kapanışlar `self`'i zayıf tutar: `{ [weak self] _ in self?.check() }`.
- `!` ile zorla açma, yalnızca değerin orada olduğu kesinse yapılır (hemen önce
  denetlenmiş bir değer, sistemin sabit renk uzayı gibi).
- `async/await` yok, SwiftUI yok, dış paket yok (dil kipi Swift 5, dağıtım
  hedefi macOS 11). Arka plan işi kuyrukta yapılır, sonuç ana iş parçacığına
  döner.
- macOS 12 ve sonrasına ait her API `#available` içinde durur ve eski sürüm için
  bir yedek yol yazılır. `scripts/check-compat.sh` bunu sınar.
- Dosya yazan her şey `FileGate` üzerinden geçer; saklanan veri `Kept<T>` ile
  okunur ve yazılır. Sekmelerde zaman `Now` ve
  `WallClock`'tan okunur, `Date()`'ten değil.
- Hata yutulmaz ama kullanıcıya teknik metin de gösterilmez: `Log` ile yazılır
  (yalnızca `CONDU_LOG` açıkken stderr'e), kullanıcı düz bir cümle görür.
- Satır uzunluğu hedefi 130 sütundur. Yeni kod aşmamalı, dokunulan eski satır
  düzeltilmeli.

### Testler

- Swift Testing kullanılır (`@Suite`, `@Test`, `#expect`, `#require`).
- Test adı, sınanan davranışı anlatan bir cümledir:
  `aBlankNoteIsNeverKeptAndOnlyOneExists`,
  `aReminderIsSaidWhenItsTimeComesWhileTheIslandIsClosed`.
- Test gerçek kullanıcı verisine, gerçek veri klasörüne ya da ağa dokunmaz.
  Uydurma veri gerçekçi ama zararsızdır ("Paint for the fence", "pay rent
  friday").
- Üç test düzeyi ve testlerin yapamayacakları: [TEST-PLANI.md](TEST-PLANI.md).

## 2. Arayüz

Her şey `Painter` ile çizilir; hazır AppKit denetimi yalnızca metin alanlarında
ve Ayarlar penceresinde kullanılır.

### Ölçüler

| Öğe | Değer |
|---|---|
| Açık adanın sekme gövdesi | olağan 508 pt, en dar 468 pt genişlik; ikisi de sınanır |
| Kart (`p.card`) | köşe yarıçapı 12; yazma satırı kartında 10 |
| Düğme (`p.button`) | yarıçap yüksekliğin yarısı, en çok 10 |
| Tıklanabilir bölge (`p.hit`) | üzerine gelince yarıçapı 8 olan vurgu |
| Simge düğmesi | 22–24 pt kare, simge 8,5–12 pt |
| Çip (`p.chip`) | yükseklik 24 |
| Anahtar (`p.toggle`) | 36 × 20 |
| Liste satırı | 26–38 pt (takvim 26, görev 30, not 38) |
| Kaydırma çubuğu payı | satırlar sağdan 5 pt içeride biter |

### Yazı

| Kullanım | Boyut | Kalınlık |
|---|---|---|
| Gövde metni (varsayılan) | 13 | regular |
| Liste satırı | 12–12,5 | regular; seçili ya da başlıksa medium |
| İkincil satır, etiket | 10,5–11,5 | regular ya da medium, `p.subtext` |
| Liste başlığı (`p.heading`) | 10, büyük harf | semibold, `p.subtext` |
| En küçük (gün adları, "All day") | 9,5 | medium |

- Sistem yazı tipi kullanılır. Sayılar (saat, tarih, sayaç) `digits: true` ile
  eş genişlikli rakamlarla yazılır ki değişirken zıplamasın.
- Sığmayan metin kesilir (`…`); kutusundan taşan çizim testte hatadır
  (`Painter.overflow`). Çeviriler İngilizceden uzun olabilir, o yüzden genişlik
  sabit yazılmaz, `p.measure` ile ölçülür.

### Renk

- Renk temadan gelir: `p.text`, `p.subtext`, `p.accent`,
  `p.onAccent` (vurgu üstündeki yazı), `p.veil(alpha)` (yarı saydam örtü).
- Üç sabit anlam rengi vardır: `Painter.red` (gecikmiş, hata),
  `Painter.green` (tamam), `Painter.orange` (uyarı). Başka sabit renk
  yalnızca temanın veremediği yerde yazılır: bir ölçümün ya da havanın kendi
  rengi, bir resmin üstündeki yazı ve örtü, kısa bir bildirimin koyu zemini.
- Vurgu rengi az kullanılır: bugünün günü, etkin düğme, sıradaki hatırlatıcının
  saati. Her şey vurguluysa hiçbir şey vurgulu değildir.
- Her sekme 11 temanın hepsinde okunur olmalıdır; `make shots` görsellerine
  bakılır.

### Simgeler

- SF Symbols kullanılır. Yeni macOS sürümünde gelen bir simge için yedek adlar
  liste olarak verilir, ilk bulunan çizilir: `["bell.fill", "bell"]`.
- Marka simgeleri `Resources/brands/` içindedir (kaynakları ve lisansları
  oradaki `LICENSE.txt` dosyasında). Yeni marka simgesi eklenirken
  lisansı oraya ve `THIRD-PARTY-NOTICES.md` dosyasına da eklenir.
  Bu SVG'ler kendi küçük okuyucumuzla çizilir (`SVGIcon`): yalnızca yol, daire,
  dikdörtgen, düz renk ve geçiş okunur. Daha fazlasını kullanan bir dosya
  eklenmeden önce yalınlaştırılır; `p.brand(ad, in:)` çizemezse `false` döner
  ve sekme yerine bir SF Symbol çizer.
- Dosya ve uygulama simgeleri sistemden alınır; pakete simge eklenmez.

### Davranış

- Boş durum her zaman çizilir (`p.empty`): bir simge, bir başlık, ne yapılacağını
  söyleyen bir cümle.
- Yıkıcı işlem (silme, uygulama sonlandırma) onaysız tek tıkla çalışmaz; küçük
  ve geri alınması kolay olanlar (tek bir görevi silmek) hariç.
- Bir sekme kapalıyken hiçbir şey yapmaz. Arka planda çalışması gereken iş
  (hatırlatıcı beklemek gibi) yoklamayla değil, tek bir zamanlayıcı ya da sistem
  bildirimiyle yapılır.
- Kullanıcının yazdığı şey kaybolmaz: yazarken kendiliğinden kaydedilir, sekme
  kapanırken bekleyen hemen yazılır.

## 3. Arayüz metinleri

- Kaynak dil İngilizcedir; koddaki metin `tr("…")` ya da `trf("… {} …", x)` içine
  yazılır ve çevirinin anahtarı olur.
- Cümleler kısa, düz ve gündeliktir. Kullanıcıya ne yapacağını söyler, ne
  olduğunu açıklamaz: "Write a task above and press Return.", "That time is
  over.", "Add a time, such as “6pm”, “tomorrow 9:30” or “in 10 min”."
- Teknik sözcük, hata kodu ve ünlem yok. "Failed", "invalid", "error" yerine ne
  eksik olduğu söylenir.
- Düğme ve başlıklarda yalnızca ilk sözcük büyük harfle başlar ("Clear",
  "Nothing to do").
- Henüz olmayan bir özellik için söz verilmez; yapılmamış sekme yalnızca "Coming
  in a later version" der.

## 4. Commit'ler

İletinin biçimi [CONTRIBUTING.md](../CONTRIBUTING.md#commit-messages), neyin
commit'e girmeyeceği ve push kuralı [CLAUDE.md](../CLAUDE.md) içindedir.

## 5. Belgeler

- **Her bilginin tek bir yeri vardır.** Hangi bilginin hangi belgede durduğu ve
  belgelerin dili [CLAUDE.md](../CLAUDE.md#every-fact-has-one-home) içindeki
  tablodadır. Başka belge ona link verir, yinelemez; öbür dilde de yinelemez.
- Yeni bir belge dışarıdan gelen için ise İngilizcedir; `docs/` altındaki bir iç
  tasarım notuysa Türkçedir. Hiçbir belge iki dilde tutulmaz. Dosya adları, kod
  adları, komutlar ve ayar anahtarları olduğu gibi kalır. İngilizce bir sayfa
  Türkçe bir belgeye link verirken "(in Turkish)" yazar.
- Belge yalnızca kodda olanı "çalışıyor" diye anlatır. Planlanan her şey
  "Planlanan" ya da "Coming next" başlığı altında durur. Sınanmamış şey için
  "kanıtlanmadı" yazılır.
- Belgelerde kişi adı, e-posta, kullanıcı adı ya da kişisel klasör yolu olmaz;
  README'nin başındaki proje sahipleri ve lisansların telif satırları hariç.
  Sınama makinesi yalnızca "MacBook Air M2 (Mac14,2), macOS 26.3.1" diye anılır.
- Sayılar ölçülmüşse yazılır; ölçülmemişse "ölçülmedi" denir. Test sayısı ve
  uygulamanın boyutu yalnızca README'de (bugünkü), `CHANGELOG.md`'de ve
  `docs/footprint.md`'de (tarihli) durur; `make gates` buna bakar.
- README'nin görselleri elle alınmaz: çizim testlerinin uydurma içerikle çizdiği
  görsellerden `make pictures` ile kopyalanır (`scripts/pictures.sh` hangisinin
  hangi ada gittiğini söyler). Görsellerde gerçek kişi, dosya ya da ağ adı
  olmaz.
- Düz Türkçe: kısa cümleler, etken çatı, pazarlama dili yok.
- Bir karar değişirse ilgili ADR (`docs/adr/`) silinmez; yenisi yazılır ve
  eskisinin durumu "yerini … aldı" diye güncellenir.
