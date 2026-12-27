# ADR 0004: App Sandbox yerine FileGate ve iki denetim katmanı

Durum: kabul edildi (Faz 0); üçüncü katman henüz yazılmadı

**Not (27 Aralık 2026):** üçüncü katman Faz 6'da yazıldı: bütün
senaryolar değil, her sekmeden geçen bir test çitin içinde koşar. Yetki dosyasına
Wi-Fi adları için konum yetkisi de eklendi. Bugünkü hâli:
[SECURITY.md](../../SECURITY.md#layer-3-the-write-fence-test).

## Bağlam

"Sistem dosyalarına dokunmaz" sözünü vermenin olağan yolu App Sandbox'tır. Ama
planlanan özelliklerin birkaçı sandbox içinde çalışmaz:

- Tam Disk Erişimi izniyle bildirim kaydını okumak,
- Erişilebilirlik izniyle ses tuşlarını yakalamak,
- başka uygulamalara Apple Event göndermek (müzik denetimi),
- kullanıcının uygulamalarını listelemek ve onayla sonlandırmak,
- sürüklenen dosyaların yerini rafta tutmak.

Sandbox'sız bir uygulama ise kullanıcının yazabildiği her yere yazabilir. Sözün
tutulduğunu başka bir yolla gösterebilmek gerekiyor.

## Karar

Sandbox kullanılmaz; yerine üç katman konur.

1. **`FileGate` (çalışma anında).** Uygulamanın dosya yazan, taşıyan, silen ve
   klasör açan her işlemi bu tek türden geçer. İzin verilenler: veri klasörü
   (`~/Library/Application Support/Condu/`), uygulamanın geçici klasörü,
   kullanıcının o işlem için seçtiği klasör, otomatik başlatma için tek bir
   LaunchAgent dosyası ve yalnızca güncelleme sırasında uygulamanın kendi paketi.
   Sistem konumları ve başka uygulamaların Library klasörleri, başka bir kural
   izin verse bile reddedilir. Yol önce çözülür (`..` ve sembolik bağlar), sonra
   denetlenir.
2. **`scripts/check-forbidden.sh` (derleme anında).** Kaynakta `FileGate` dışında
   yazma çağrısı, yönetici yetkisi, `defaults write`, listede olmayan süreç
   başlatma ve private API adı arar. Faz kapısının parçasıdır.
3. **Yazma çiti (uçtan uca, Faz 6'da).** Uygulama `sandbox-exec` altında, veri
   klasörü dışına yazamayacak bir profille başlatılıp bütün E2E senaryoları
   koşturulur. `sandbox-exec` yoksa ya da çalışmazsa test "atlandı" sayılır,
   "geçti" sayılmaz.

Yetki dosyasında yalnızca Apple Events yetkisi vardır.

## Sonuçlar

Olumlu:

- Planlanan özelliklerin hepsi mümkün kalır.
- Yazma kuralları tek bir dosyada okunur ve birim testleriyle sınanır
  (`FileGateTests`).
- E2E'de veri klasöründe yalnızca beklenen dosyaların oluştuğu denetlenir.

Olumsuz:

- Koruma işletim sistemi tarafından zorlanmaz. `FileGate` bir sözleşmedir; onu
  atlayan bir kod satırını çalışma anında durduran bir şey yoktur. İkinci katman
  bilinen çağrı adlarını yakalar, bilinmeyen bir yolu yakalayamaz.
- Üçüncü katman yazılana kadar "dışarı yazmıyor" iddiası yalnızca ilk iki
  katmana ve E2E'deki klasör denetimine dayanır.
- `sandbox-exec` Apple tarafından kullanımdan kaldırılmış sayılır; ileride
  çalışmayabilir. O durumda üçüncü katman kanıt sağlamaz ve bu açıkça yazılır.
- Sandbox'sız uygulama Mac App Store'da dağıtılamaz.
- `FileGate` yalnızca dosya işlemlerini kapsar. Uygulamanın kendi klasörü
  dışında bıraktığı kalıcı izler dosya değildir ve kapıdan geçmez: bir şey
  mühürlenmesi gerektiğinde (gizli pano kopyaları saklanmak istenirse, Faz 2;
  bir takvim takip edilirse, Faz 3) oturum Anahtar Zinciri'ne eklenen tek
  kayıt, ve kullanıcı Duvar Kağıtları sekmesinde bir resim seçtiğinde
  `NSWorkspace` ile değiştirilen masaüstü resmi ayarı (Faz 3). Ağ istekleri de
  dosya işlemi değildir; onların kuralları [ADR 0006](0006-ag-istekleri.md)
  içindedir. Hepsi [SECURITY.md](../../SECURITY.md) içinde ayrıca yazılıdır.

## Değerlendirilen seçenekler

- **App Sandbox.** En güçlü güvence; bağlamdaki özelliklerin çoğunu imkânsız
  kılıyor. Elendi.
- **Sandbox + geçici istisna yetkileri.** İstisnalar sandbox'ın anlamını
  boşaltıyor, yine de Erişilebilirlik ve Tam Disk Erişimi özelliklerini açmıyor.
  Elendi.
- **Sandbox'lı ana uygulama + sandbox'sız yardımcı süreç.** İki ikili, süreçler
  arası iletişim ve daha büyük paket; korunması gereken yüzey yardımcıya taşınmış
  olur. Elendi.
- **Hiçbir denetim koymamak, yalnızca belgelemek.** Söz sınanamaz olurdu. Elendi.
