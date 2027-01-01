# ADR 0009: Condu güncellemesini kendisi kurar; yalnızca tıklamayla ve yalnızca yapımcının anahtarıyla imzalanmışsa

Durum: kabul edildi (Faz 6). Akış uydurma bir anahtar, uydurma bir besleme ve
yerel bir sunucuyla sınandı; gerçek bir yayına karşı hiç çalıştırılmadı.
Programdaki anahtar ve ayardaki adres bugün boştur: ikisi de dolmadan hiçbir
şey çalışmaz.

**Not (27 Aralık 2026):** Apple geliştirici hesabı ve Apple onayı için
yazılanları [ADR 0010](0010-dagitim.md) değiştirdi: dağıtılan sürüm Developer ID
ile imzalanacak ve onaylanacak. Sertifika henüz yoktur.

**Not (1 Ocak 2027):** anahtar ve adres 0.1.0'dan beri doludur; gerçek güncellemelerin nasıl
geçtiği [STATUS.md](../STATUS.md) içindedir.

## Bağlam

Condu App Store'da değildir ve Apple geliştirici hesabı yoktur. Yeni bir sürümü
kullanıcıya macOS ulaştırmaz. İki yol vardı: Condu yeni sürümün çıktığını
yalnızca söyler ve indirmeyi, taşımayı kullanıcıya bırakır; ya da kullanıcının
tıklamasıyla kendisi kurar.

Kendisinin kurması, verilmiş üç sözü zorlar:

- **Yazma yalnızca Condu'nun yerlerine** ([ADR 0004](0004-sandbox-yerine-filegate.md)):
  uygulamanın kendi paketi veri klasörünün dışındadır.
- **Program listesi kapalıdır** ([ADR 0008](0008-surec-baslatma-ve-sonuc-teslimi.md)):
  yeni bir program yeni bir durum ve yeni bir karardır.
- **İnternetten gelen hiçbir şey çalıştırılmaz.** Güncelleme tam olarak budur;
  bu yüzden neyin alınacağını söyleyen, ağ değil bir imza olmalıdır.

## Karar

Kullanıcı 23 Aralık 2026'da "kendini kursun" dedi.

- **Bakmak ve kurmak ayrıdır.** Bakmak küçük besleme dosyasını ister ve yalnızca
  söyler; varsayılan olarak kapalıdır. Paket ancak "Install and restart"a
  basılınca istenir.
- **Sırayla beş denetim** (`Updater`), her biri ayrı bir şeyi durdurur:

  | Denetim | Durdurduğu |
  |---|---|
  | Besleme, yapımcının anahtarıyla imzalı (ECDSA P-256) | besleme adresini ya da yolu ele geçirenin kendi paketini tanıtması |
  | Sürüm, çalışandan yeni | imzası gerçek ama eski (açığı bilinen) bir pakete geri döndürme |
  | Paketin boyutu ve SHA-256'sı imzalı beslemedeki gibi | paketin barındığı yerde ya da yolda değiştirilmesi, yarım inen paket |
  | Açılan uygulamanın mührü bütün, kimliği `dev.condu.mac`, sürümü beslemedeki | bozuk paketleme, yanlış uygulamanın ya da yanlış sürümün imzalanması |
  | Uygulamanın yanına kopyalandıktan sonra aynı bakış | kopyalarken bozulma; ilk bakıştan sonra iş klasöründe değiştirme |

- **Anahtarın açık yarısı programın içindedir** (`Updater.key`). `config.toml`'da
  olsaydı o dosyayı değiştirebilen her program kendi anahtarını koyardı;
  beslemede olsaydı imzayı imzalayanın kendisi doğrulardı. Bedeli: anahtar
  yalnızca yeni bir sürümle değişir.
- **Besleme adresi imzalanmaz, ayarda durur.** İmza kimliği, sürümü, boyutu ve
  özeti kapsar; paket bunlara özetiyle bağlı olduğundan nereden geldiği önemli
  değildir.
- **Paketi `ditto` açar** (`RunTool.ditto`, listenin üçüncü programı). macOS'in
  kendi aracıdır; bağlantıları ve dosya kiplerini mührün beklediği gibi geri
  koyar. Yalnızca imzası ve özeti tutmuş bir arşivle, Condu'nun iş klasöründe
  çalışır.
- **Yeni uygulama önce eskisinin yanına kopyalanır** (`Condu.app.new`), orada bir
  kez daha bakılır, sonra yer değiştirilir. İş klasörü başka bir diskte
  olabilir; aynı klasör içindeki taşıma yalnızca ad değiştirmedir, uzun süren
  kopya sırasında çalışan uygulamaya dokunulmaz. `FileGate` kendi paketine
  yazma iznini yalnızca bu adım boyunca verir (`grantOwnBundle`).
- **Dağıtılan uygulamada test kipi yoktur** (`-DSHIP`): testler kendi
  anahtarlarını `CONDU_UPDATE_KEY` ile verir ve bu, yalnızca test kipinde
  okunur.

## Sonuçlar

Olumlu:

- Kullanıcı bir tıklamayla yeni sürüme geçer; yönetici parolası, yardımcı araç
  ve kurulum programı yoktur.
- Besleme adresini ele geçiren, anahtar olmadan hiçbir şey kurduramaz.
- Bir denetim tutmazsa kurulu uygulamaya hiç dokunulmamıştır.

Olumsuz ve açık kalan:

- **Anahtar her şeydir.** Gizli yarısını ele geçiren, her Condu'ya istediğini
  kurdurabilir; onu yitiren, kurulu hiçbir Condu'yu bir daha güncelleyemez.
  Nerede durduğu ve kimin okuyabildiği `scripts/update-key.sh`'ın başındadır.
- **Kullanıcının kendi hakkıyla çalışan bir program** son bakışla yer değiştirme
  arasında `Condu.app.new`'u değiştirebilir. Böyle bir program Condu'yu
  güncelleme olmadan da değiştirebilirdi; bu yol ona yeni bir hak vermez.
- **Eski bir beslemeyi tutmak:** adresi ele geçiren yeni bir sürümü gizleyebilir
  ya da çalışandan yeni ama en yeni olmayan imzalı bir sürümü sunabilir.
  Beslemenin süresi yoktur.
- **Apple onayı (notarisation) yoktur.** İlk kurulumda Gatekeeper sorar; bu
  karar onu değiştirmez.
- **macOS izinleri** yeni derlemenin nasıl imzalandığına bağlıdır: aynı
  sertifikayla kalır; geçici imzada her güncelleme macOS için yeni bir
  uygulamadır (`.claude/rules/macos-and-internet.md`, "Signature"). Paketi yapan
  Mac'te sertifika olmalıdır.

**Kanıt eksiği.** Görülen (macOS 26.3.1): gerçek `ditto` ve gerçek mühürle,
testin klasöründeki bir uygulama yenisiyle değişti ve yeniden başladı; başka
anahtar, başka paket, bozuk mühür, başka kimlik ve başka sürüm reddedildi.
`URLSession` ile yerel bir sunucudan alınan paket kurulduğunda uygulamada
karantina işareti yoktu, eskisinde varken bile. Görülmeyen: gerçek bir yayın;
`/Applications` içindeki, indirilmiş bir kopyanın kendini değiştirmesi (macOS
13'ten beri uygulamaların değiştirilmesini ayrıca koruyan bir izin vardır,
"App Management"; Condu'yu durdurup durdurmadığı bilinmiyor); macOS 11–15; bir
güncellemeden sonra izinlerin durumu.

## Değerlendirilen seçenekler

- **Yalnızca söylemek.** Yazma kapısını ve program listesini genişletmezdi.
  Bedeli, her sürümde indirmenin, taşımanın ve Gatekeeper sorusunun kullanıcıya
  kalmasıydı. Kullanıcı ötekini seçti.
- **Hazır bir güncelleyici** (Sparkle). Üçüncü taraf bağımlılık yasaktır.
- **Arşivi kendimiz açmak.** macOS'te zip açan public bir Foundation çağrısı
  bilmiyoruz; dışarıdan gelen veriyi okuyan yeni bir ayrıştırıcı, sistemin aracından
  daha büyük bir risktir. Elendi.
- **Güvenmek için yalnızca uygulamanın kod imzasına bakmak.** Developer ID
  olmadan imza, uygulamayı kimin yaptığını söylemez. Elendi; kod imzası yalnızca
  bütünlük için, kim olduğu için ise kendi anahtarımız kullanılır.
