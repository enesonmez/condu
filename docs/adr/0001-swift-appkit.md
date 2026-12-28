# ADR 0001: Swift ve AppKit, dış bağımlılık yok

Durum: kabul edildi (Faz 0). En düşük macOS sürümünün yerine
[ADR 0011](0011-macos-12.md) geçti (28 Aralık 2026).

## Bağlam

Kaynak proje Rust ile ve doğrudan Win32 üzerine yazılmış; küçük
(indirilen dosya yaklaşık 3 MB) ve hafif olması temel özelliği. macOS
uyarlamasının da aynı çizgide kalması gerekiyor:

- Paket en fazla 10 MB olacak.
- macOS 11.0'dan itibaren, yalnızca Apple Silicon'da çalışacak.
- Yalnızca Command Line Tools kurulu bir Mac'te derlenebilecek (Xcode şart değil).
- Ada, menü çubuğunun üstünde duran, öne gelmeyen, çentiğin biçimini alan özel
  bir pencere; her karesi kendi çizimimiz.

## Karar

- Dil Swift; SwiftPM araç sürümü 5.9, dil kipi 5. `async/await` kullanılmaz
  (macOS 11'de çalışma zamanı desteği yok), arka plan işi kuyruklarla yapılır.
- Arayüz AppKit, Core Graphics ve Core Text ile, `Painter` üzerinden elle çizilir.
  SwiftUI kullanılmaz.
- Dış paket sıfır. Gerekenler (TOML alt kümesi, yay animasyonu, marka simgeleri
  için küçük bir SVG okuyucu) projede yazılır.
- Üç hedef: `ConduCore` (saf mantık, yalnızca Foundation), `ConduKit` (pencere,
  çizim, sistem), `Condu` (giriş noktası).

## Sonuçlar

Olumlu:

- Paket küçük kalır: sistem çerçeveleri pakete girmez (Faz 2 sonunda yaklaşık 2,1 MB).
- Mantık AppKit'ten ayrı olduğu için pencere açmadan sınanır; çizim de pencere
  açmadan görsele yapılıp taşma denetlenir.
- Dağıtım hedefi derleyici tarafından zorlanır: `#available` olmadan yeni API
  kullanılamaz.
- Tedarik zinciri riski ve lisans yükü yok.

Olumsuz:

- Düğme, anahtar, liste, kaydırma gibi her denetim elle çizilir ve elle sınanır.
  Erişilebilirlik (VoiceOver) kendiliğinden gelmez; bugün yapılmadı.
- TOML'un tamamı değil, yalnızca gereken alt kümesi okunur.
- `async/await` olmadığı için eşzamansız kod geri çağrılarla yazılır.
- Kaynaktaki Rust kodu doğrudan kullanılamaz; mantık kural kural yeniden yazılır
  ve testleri de taşınır.

## Değerlendirilen seçenekler

- **SwiftUI.** macOS 11'deki sürümü eksik ve sürümden sürüme davranışı değişiyor;
  çentik biçimli, kare kare canlanan özel bir pencere için yine AppKit'e inmek
  gerekiyor. Elendi.
- **Rust çekirdeği + ince bir Swift kabuğu.** Kaynak kodun bir kısmı yeniden
  kullanılabilirdi, ama kaynağın büyük bölümü Win32'ye bağlı; iki dil, iki derleme
  zinciri ve bir köprü katmanı paketi ve bakımı büyütürdü. Elendi.
- **Electron ya da Tauri.** 10 MB sınırını ve "hafif" hedefini tek başına aşıyor.
  Elendi.
- **Objective-C.** Mümkün, ama saf mantığın sınanabilirliği ve tür güvenliği
  Swift'te daha iyi. Elendi.
- **Dış paketler** (TOML ayrıştırıcı, animasyon kitaplığı). Her biri küçük bir iş
  için boyut ve risk getiriyor; gereken kısımlar birkaç yüz satır. Elendi.
