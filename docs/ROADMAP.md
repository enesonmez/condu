# Yol haritası

Condu yedi fazda yazılıyor. Bir faz, aşağıdaki kapıdan geçmeden bitmiş sayılmaz
ve bir sonraki faza geçilmez. Bu sayfa her faz sonunda güncellenir; durum
bilgisi commit `9c43d83` itibarıyladır.

## Faz kapısı

Her faz şu koşulların hepsini sağlayınca kapanır:

1. `make test` yeşil (birim ve çizim testleri).
2. `make e2e` yeşil (gerçek uygulama, geçici veri klasörüyle). İzin gerektirdiği
   için koşamayan test "izin bekliyor" diye yazılır, geçti sayılmaz.
3. `make gates` temiz: paket ≤ 10 MB (10 240 KB), `minos 11.0` ve yalnızca arm64,
   private framework bağlantısı yok, yasaklı API taraması boş.
4. `README.md` o faz itibarıyla çalışanı anlatıyor; diğer belgeler güncel.
5. Yerel commit atıldı. Hiçbir yere push edilmez.

## Durum özeti

| Faz | Ad | Durum |
|---|---|---|
| 0 | Temel | bitti |
| 1 | Ada kabuğu | bitti |
| 2 | Yerel sekmeler | sürüyor (8 sekmeden 3'ü commit edildi) |
| 3 | Ağ | başlamadı |
| 4 | Sistem sekmeleri | başlamadı |
| 5 | Araçlar | başlamadı |
| 6 | Tamamlama | başlamadı |

## Faz 0: Temel (bitti)

Proje iskeleti (`Package.swift`, `Makefile`, betikler), `ConduCore` temelleri:
`config.toml` okuma ve tek anahtar düzenleme, `Kept` (atomik JSON), `FileGate`
(tek yazma kapısı), çeviri (`I18n`, 11 dil dosyası), temalar, üç kapı betiği
(`check-size.sh`, `check-compat.sh`, `check-forbidden.sh`).

Eksik kalan: plan belge setinin ilk sürümünü bu faza koyuyordu; belgeler Faz 2
sırasında yazıldı.

## Faz 1: Ada kabuğu (bitti)

Yerleşim (çentikli, çentiksiz ve harici ekran; ölçüler çalışma anında ekrandan
okunur), ada penceresi, yay animasyonu, görünürlük kuralları (tam ekran, kilit,
duraklatma), `Painter` ve isabet bölgeleri, 15 sekmeli sekme satırı, metin
alanları, 11 tema, pop-up kuyruğu, menü çubuğu simgesi, Ayarlar penceresi
iskeleti, `--e2e` denetim soketi ve E2E altyapısı (15 senaryo).

Bu fazdan sonraya kalanlar: duvar kağıdından renk alan tema (kod var, bağlanmadı;
Faz 3), Condu'ya özgü metinlerin çevirileri (Faz 6), otomatik başlatmanın
sınanması (Faz 6).

## Faz 2: Yerel sekmeler (sürüyor)

Yalnızca bu Mac'e ihtiyaç duyan, ağa çıkmayan sekmeler.

| Sekme | Durum |
|---|---|
| Notlar | commit edildi; birim, çizim ve E2E testleri var |
| Todo | commit edildi; birim, çizim ve E2E testleri var |
| Takvim + hatırlatıcılar | commit edildi; birim, çizim ve E2E testleri var |
| AI | yazılıyor (commit edilmedi) |
| Arama (⌥Space) | yazılıyor (commit edilmedi) |
| Dosya rafı | yazılıyor (commit edilmedi) |
| Pano | yazılıyor (commit edilmedi) |
| Widget'lar (sürücüler, sayaç) | yazılıyor (commit edilmedi) |

"Yazılıyor" satırları çalışma kopyasındaki dosyalara bakılarak yazıldı; bu
sekmelerin testlerinin geçtiği doğrulanmadı ve belgelerde "çalışıyor" diye
anlatılmıyorlar.

Kapı için ek koşullar: not, görev ve hatırlatıcı yeniden başlatmada kalır;
hatırlatıcı pop-up'ı saat ileri sarılarak sınanır; pano testi önceki panoyu geri
koyar; raf yalnızca dosyaların yerini tutar, dosyaya dokunmaz.

## Faz 3: Ağ

- Bağlantıyla takip edilen takvimler (ICS, yinelenen etkinlikler dahil); Takvim
  sekmesindeki yer hazır.
- Duvar kağıtları sekmesi ve duvar kağıdından renk alan tema.
- Hava durumu.
- Şarkı sözleri (Müzik sekmesiyle birlikte Faz 4'te görünür).

Kurallar: çerezsiz ve önbelleksiz `URLSession`; her bağlantı
[PRIVACY.md](../PRIVACY.md) içindeki tabloya yazılır; testler yalnızca yerel
sahte sunucuya bağlanır.

## Faz 4: Sistem sekmeleri

- Müzik (çalan parça, denetimler).
- Hızlı Kontroller: ses, parlaklık adımları, Wi-Fi, Bluetooth cihazları, karanlık
  mod. Public API'si olmayan ayarlar (Bluetooth gücü, Night Shift, Odak,
  parlaklık düzeyi) için ilgili Sistem Ayarları sayfası açılır.
- Ses ve parlaklık pop-up'ları, ses tuşlarını yakalama (Erişilebilirlik izniyle).
- Görev yöneticisi: yalnızca kullanıcının kendi uygulamaları, onaylı ve önce
  kibarca kapatmayı deneyen "End app".
- Ekran süresi.
- Bildirimler (salt okunur, Tam Disk Erişimi izniyle).

Kurallar: Wi-Fi, Bluetooth ve karanlık mod testlerde gerçekten değiştirilmez,
sahte bağdaştırıcıyla sınanır. Ses ve duvar kağıdı testleri gerçek ayarı kısa
süre değiştirip geri koyar. İzin gerektiren testler izin verilmediyse "izin
bekliyor" diye raporlanır.

## Faz 5: Araçlar

- Ekran görüntüsü (Ekran Kaydı izniyle).
- Dönüştürücüler (görsel, belge). Asıl dosya değişmez ve hiçbir dosyanın üzerine
  yazılmaz; `FileGate` yalnızca kullanıcının seçtiği klasöre izin verir.

## Faz 6: Tamamlama

- Bütün ayar sayfaları ve Condu'ya özgü metinlerin 11 dile çevirisi; koddaki her
  anahtarın dil dosyalarında olduğunu sınayan test.
- Otomatik başlatmanın sınanması (varsayılan kapalı).
- Güncelleme denetimi (varsayılan kapalı; adres ayarlanana kadar akış kapalı).
- Paketleme (`scripts/package.sh`: `.zip`, `.dmg`).
- Ayak izi ölçümü (`scripts/measure.sh` → [footprint.md](footprint.md)).
- Yazma çiti: uygulama `sandbox-exec` altında, veri klasörü dışına yazamayacak
  biçimde uçtan uca koşturulur. Araç yoksa test "atlandı" sayılır, "geçti" değil.
- 60 saniyelik dayanıklılık senaryosu, belge görselleri, son belge turu.

## Kapsam dışı

Aşağıdakiler yapılmayacak; nedenleri [ANALIZ.md](ANALIZ.md) ve
[adr/](adr/) içinde:

- Dock'u değiştirmek ya da gizlemek ([ADR 0003](adr/0003-dock-yok.md)).
- Private framework, yönetici yetkisi, ayrıcalıklı yardımcı, `defaults write`
  ([ADR 0002](adr/0002-yalnizca-public-api.md)).
- Intel Mac desteği (yalnızca arm64).

## 1.0'dan sonrası için fikirler

Hiçbiri planlanmış değil; yalnızca not.

- Hatırlatıcı cümlelerini İngilizce dışındaki dillerde de okumak.
- macOS 11–15 üzerinde sanal makineyle gerçek çalıştırma ve sonuçların
  [TEST-PLANI.md](TEST-PLANI.md) içindeki denetim listesine işlenmesi.
- Çentiksiz Mac ve harici ekranda gerçek ölçüm.
- Developer ID imzası ve noterleştirme (bugün geçici imza kullanılıyor).
