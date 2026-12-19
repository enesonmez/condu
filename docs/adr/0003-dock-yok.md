# ADR 0003: Dock değiştirilmez ve gizlenmez

Durum: kabul edildi (Faz 0)

## Bağlam

Kaynak proje, Windows görev çubuğunun yerine geçen kendi dock'unu getiriyor ve
görev çubuğunu gizleyebiliyor. macOS'te Dock sistemin bir parçası:

- Dock'u gizlemenin ya da konumunu değiştirmenin public API'si yok; yapan
  araçlar `defaults write com.apple.dock …` ile Dock'un ayar dosyasına yazıyor ve
  Dock sürecini yeniden başlatıyor.
- Dock'un yerine geçen bir pencere, Mission Control, Stage Manager, tam ekran ve
  köşe hareketleriyle çakışır.
- Kullanıcı Condu'nun Dock'a dokunmasını açıkça istemiyor.

## Karar

Condu'da dock yoktur. Uygulama Dock'u değiştirmez, gizlemez, yeniden başlatmaz ve
ayarlarına yazmaz. Kaynak projenin dock'la ilgili sekme ve ayarları taşınmaz.
Condu'nun kendisi de Dock'ta simge göstermez; menü çubuğu simgesiyle yönetilir.

## Sonuçlar

Olumlu:

- [ADR 0002](0002-yalnizca-public-api.md) ile çelişen tek büyük özellik baştan
  kapsam dışı kalır.
- Sistem davranışıyla çakışma ve "Condu Dock'umu bozdu" türü hata olmaz.
- Paket ve bakım yükü küçülür.

Olumsuz:

- Kaynak projenin görünür özelliklerinden biri macOS'te yoktur; README bunu "Not
  coming" başlığında söyler.
- Uygulama başlatma ihtiyacı yalnızca Arama sekmesiyle (Faz 2) karşılanır.

## Değerlendirilen seçenekler

- **Dock'u `defaults write` ile gizleyip kendi dock'umuzu çizmek.** Sistem ayar
  dosyasına yazmak ve Dock'u yeniden başlatmak gerekir; yasak. Elendi.
- **Dock'a dokunmadan ekranın altına ikinci bir dock eklemek.** Müdahale değil,
  ama iki dock üst üste biner, sistem hareketleriyle çakışır ve kullanıcıya bir
  şey kazandırmaz. Elendi.
- **Dock'un kendiliğinden gizlenmesini Condu'dan açıp kapatmak.** Yine Dock'un
  ayarına yazmak demek. Elendi.
- **Adada, Dock'un yerine geçecek bir sekme** (19 Aralık 2026'da konuşuldu).
  macOS'in Dock'u ve ⌘Tab'ı aynı işi bir adım kısa yapar; okunmamış sayıları ve
  küçültülmüş pencereler public yoldan alınamaz; sekme satırı da dardır. Elendi.
  Yerine, kullanıcının isteğiyle, Arama sekmesinde kutu boşken görünen küçük bir
  satır yapıldı: kullanıcının kendi seçtiği en çok yedi uygulama. Dock'u okumaz,
  değiştirmez ve taklit etmez.
