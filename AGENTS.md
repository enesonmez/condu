# Ajanlar

Bu depoda çalışan bir kod ajanının bilmesi gereken her şey
[CLAUDE.md](CLAUDE.md) dosyasındadır: komutlar, yapı, sekme ve ayar ekleme,
testler, faz kapısı, tuzaklar. Bir şeyi değiştirmeden önce onu oku.

Kısaca, pazarlık dışı kurallar:

- Derlenmiş uygulama en fazla 10 MB (`make gates`).
- Yalnızca public macOS API'leri; private framework ve `defaults write` yok.
- Yönetici yetkisi, `sudo`, ayrıcalıklı yardımcı yok.
- Her dosya yazması `FileGate` üzerinden; süreç başlatma yalnızca
  `Sources/ConduKit/System/Run.swift` üzerinden.
- Dock özelliği yapılmaz.
- Hedef macOS 11.0, yalnızca arm64; yeni API'ler `#available` ile korunur.
- `async/await`, SwiftUI ve üçüncü taraf bağımlılık yok.
- Her özellik birim, çizim ve uçtan uca testle gelir: `make test`, `make e2e`.
- Commit'ler yereldir, İngilizce ve emir kipindedir; push yapılmaz.
- README İngilizce, diğer dokümanlar Türkçe. Yalnızca gerçekten çalışan şey
  "çalışıyor" diye yazılır.
