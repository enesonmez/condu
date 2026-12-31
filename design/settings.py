# The Settings window for 0.4.0: seven pages in place of fourteen, in the Mac's light and dark. `PAGES7` are the pages,
# `EVERYTAB` what the page "Sekmeler" shows for each tab that has settings, `STATES` what a page looks like now and then.
from kit import *; import screens as s
L=dict(win='#F3F6F4',side='#E6EDEA',box='#FFFFFF',ink='#13201F',sub='#546966',line='rgba(12,34,34,0.10)',ctl='rgba(12,34,34,0.075)',on='#145C64',knob=A,off='rgba(12,34,34,0.20)',sel='#0E262B',self='#F2FBFC',seli=A,warn='#A8501A',warnbg='#FBEBDD')
D_=dict(win='#141B1C',side='#1A2425',box='#202B2C',ink='#F2FBFC',sub='#A9C2C6',line='rgba(255,255,255,0.09)',ctl='rgba(255,255,255,0.10)',on=A,knob=ON,off='rgba(255,255,255,0.24)',sel=A,self=ON,seli=ON,warn=W,warnbg='#3A2A1C')
c=dict(L)
WW,WH=800,640; CW=544
def tx(x,z=13,w=500,k='ink',st=''): return t(x,z,w,c[k],st)
def sw(on=True): return d(f'width: 36px; height: 21px; border-radius: 11px; background: {c["on"] if on else c["off"]}; position: relative; flex: none',d(f'position: absolute; top: 2.5px; {"right" if on else "left"}: 2.5px; width: 16px; height: 16px; border-radius: 8px; background: {c["knob"] if on else "#FFFFFF"}'))
def push(x,main=False,st=''): return f'<button type="button" style="font: inherit; font-size: 12.5px; font-weight: 600; height: 26px; padding: 0 13px; border: 0; border-radius: 13px; background: {c["sel"] if main else c["ctl"]}; color: {c["self"] if main else c["ink"]}; white-space: nowrap; flex: none; {st}">{x}</button>'
def pick(x): return row(f'height: 26px; padding: 0 8px 0 12px; gap: 6px; border-radius: 13px; background: {c["ctl"]}; flex: none',tx(x,12.5,500,st='white-space: nowrap'),d('transform: rotate(90deg)',ic('right',12,c['sub'])))
def slide(v,x): return row('gap: 12px; flex: none',d(f'position: relative; width: 170px; height: 16px',d(f'position: absolute; left: 0; right: 0; top: 6px; height: 4px; border-radius: 2px; background: {c["off"]}'),d(f'position: absolute; left: 0; width: {v}%; top: 6px; height: 4px; border-radius: 2px; background: {c["on"]}'),d(f'position: absolute; left: calc({v}% - 8px); top: 0; width: 16px; height: 16px; border-radius: 8px; background: {c["on"]}; box-shadow: 0 0 0 2px {c["box"]}')),tx(x,12.5,600,st='width: 52px; text-align: right; font-variant-numeric: tabular-nums; white-space: nowrap'))
def keyc(*k): return row('gap: 4px',*[d(f'min-width: 24px; height: 24px; padding: 0 7px; box-sizing: border-box; border-radius: 7px; background: {c["ctl"]}; display: flex; align-items: center; justify-content: center',tx(x,12.5,600,st='white-space: nowrap')) for x in k])
def keyset(*k): return row('gap: 8px; flex: none',keyc(*k),push('Değiştir'))
def text(x,w=150,ph=False): return row(f'width: {w}px; height: 26px; box-sizing: border-box; border-radius: 9px; border: 1px solid {c["off"]}; padding: 0 10px; flex: none',tx(x,12.5,400 if ph else 500,'sub' if ph else 'ink',EL))
def need(n,has=True): return row('gap: 5px; margin-top: 3px',ic('check' if has else 'lock',12,c['on'] if has and c['box']=='#FFFFFF' else c['seli'] if False else (A if has else c['warn'])),tx(f'{n} izni var' if has else f'macOS’ten izin gerekiyor: {n}',11.5,500,'sub' if has else 'warn'),'' if has else f'<span style="font-size: 11.5px; font-weight: 600; color: {c["ink"]}; text-decoration: underline">İzin ver…</span>')
def r(a,b='',right='',extra='',icon='',inset=0): return row(f'gap: 14px; padding: 9px 14px 9px {14+inset}px; min-height: 40px; box-sizing: border-box',icon,col('flex: 1; min-width: 0; gap: 1px',tx(a,13,500),tx(b,11.5,400,'sub','text-wrap: pretty') if b else '',extra),right)
def box(title,*rows,note=''):
    ln=d(f'height: 1px; background: {c["line"]}; margin: 0 14px')
    return col('gap: 6px; flex: none',tx(title,12,700,'sub','padding-left: 14px') if title else '',d(f'border-radius: 16px; background: {c["box"]}; overflow: hidden',ln.join(rows)),tx(note,11.5,400,'sub','padding: 0 14px') if note else '')
SIDE=[('gear','Genel'),('screen','Ada'),('widgets','Sekmeler'),('bell','Açılır pencereler'),('caps','Tuşlar ve yardım'),('lock','İzinler'),('daily','Condu hakkında')]
def win(on,title,*body,pinned='',shift=0,right='',banner=False):
    side=col(f'width: 200px; background: {c["side"]}; padding: 54px 12px 12px; box-sizing: border-box; gap: 4px; flex: none',*[row(f'height: 34px; border-radius: 17px; padding: 0 12px; gap: 10px; background: {c["sel"] if n==on else "transparent"}',ic(i,16,c['seli'] if n==on else c['sub']),tx(n,13,600 if n==on else 500,'self' if n==on else 'ink',EL)) for i,n in SIDE])
    dots=row('position: absolute; left: 18px; top: 18px; gap: 8px',*[d(f'width: 12px; height: 12px; border-radius: 6px; background: {k}') for k in ('#FF5F57','#FEBC2E','#28C840')])
    head=row('flex: none; margin-bottom: 14px',big(title,28,c['ink'])+d('flex: 1')+right) if title else ''
    warn=row(f'gap: 12px; flex: none; margin-bottom: 14px; border-radius: 16px; background: {c["warnbg"]}; padding: 11px 14px',ic('file',18,c['warn']),col('flex: 1; gap: 1px',tx('config.toml bu haliyle okunamıyor.',13,600),tx('Ayarlarınız olduğu gibi kalır; dosya düzeltilene kadar hiçbiri değiştirilemez.',11.5,400,'sub')),push('Dosyayı aç')) if banner else ''
    page=d(f'flex: 1; min-height: 0; overflow: hidden; border-radius: 16px 16px 0 0',col(f'gap: 16px; margin-top: {-shift}px{"; opacity: 0.45" if banner else ""}',*body))
    return row(f'position: relative; width: {WW}px; height: {WH}px; border-radius: 14px; overflow: hidden; background: {c["win"]}; align-items: stretch; box-shadow: 0 18px 50px rgba(0,0,0,0.4)',side,col('flex: 1; min-width: 0; padding: 24px 28px 0; box-sizing: border-box',head,warn,pinned,page),dots)

# ---- Genel
def genel(**k): return win('Genel','Genel',box('Condu',r('Dil','',pick('Mac ile aynı')),r('Oturum açınca başlat','',sw(False)),r('Menü çubuğu simgesini göster','Simge yokken Ayarlar’a ulaşmak için Condu’yu Uygulamalar’dan yeniden açın.',sw())),
  box('Birden çok ekranda',r('Ada nerede dursun','',pick('İmlecin olduğu ekran'))),
  box('Güncellemeler',r('Condu 0.4.0','En yenisi bu.',push('Şimdi bak')),r('Her gün kendisi baksın','Yenisi yalnızca siz söyleyince yüklenir.',sw(False))),**k)

# ---- Ada: a live island over the page, which stays while the page scrolls
def seg(on,*names): return row(f'height: 26px; border-radius: 13px; background: rgba(10,28,34,0.55); padding: 2px; box-sizing: border-box',*[d(f'height: 22px; border-radius: 11px; padding: 0 11px; display: flex; align-items: center; background: {A if n==on else "transparent"}',t(n,11.5,700,ON if n==on else T)) for n in names])
def live(closed=False):
    isl=d('position: absolute; left: 0; right: 0; top: 0; display: flex; justify-content: center; transform: scale(1.25); transform-origin: top center',s.KAP[0][0]) if closed else d(f'position: absolute; left: {(CW-IW*.6)/2:.0f}px; top: 0; transform: scale(0.6); transform-origin: top left',s.MUS[0][2])
    return d('flex: none; margin-bottom: 16px; border-radius: 18px; overflow: hidden; position: relative',desk(CW,186,isl+d('position: absolute; right: 10px; bottom: 9px',seg('Kapalı' if closed else 'Açık','Açık','Kapalı'))))
TH=[('Duvar Kâğıdı','linear-gradient(135deg,#25356B,#7A4E8C,#1F5F86)','#C8C0FF'),('Petrol',BG,A),('Cam','#5C6B78','#7CE7FF'),('Tek renk','#1C1C1E','#E5E5EA'),('Siyah','#000000','#7CE7FF'),('Grafit','#2B2B2E','#7CE7FF'),('Açık','#F2F2F7','#55730A'),('Okyanus','#0B253B','#66CCFF'),('Orman','#0F291C','#83E3A2'),('Gün batımı','#351814','#FFA56E'),('Gül','#341328','#FF98C8'),('Mor','#22183A','#BEA6FF')]
def themes(on='Petrol'):
    def one(n,g,a): return col('align-items: center; gap: 5px',d(f'width: 34px; height: 34px; border-radius: 17px; box-sizing: border-box; background: {g}; display: flex; align-items: center; justify-content: center; box-shadow: 0 0 0 1px {c["line"]}{f", 0 0 0 3px {c["box"]}, 0 0 0 5px {c["on"]}" if n==on else ""}',d(f'width: 12px; height: 12px; border-radius: 6px; background: {a}')),tx(n,10.5,700 if n==on else 500,'ink' if n==on else 'sub','white-space: nowrap'))
    return d('padding: 14px 8px 11px; display: grid; grid-template-columns: repeat(6, minmax(0, 1fr)); row-gap: 11px',*[one(*x) for x in TH])
COL=lambda: box('Renkler',themes(),r('Mac’in vurgu rengini kullan','',sw(False)),r('Opaklık','',slide(100,'%100')))
CLO=lambda: box('Kapalıyken',r('Bir şey olmuyorken','Otomatik: saat ya da ince çizgi.',pick('Otomatik')),r('Şekil','',pick('Otomatik')),r('Tam ekran uygulamalarda gizle','',sw()))
OPN=lambda: box('İmleç üzerine gelince',r('Açılmadan önce bekle','',slide(5,'0,25 sn')),r('Kapanmadan önce bekle','',slide(7,'0,35 sn')))
def fine(open_=False):
    h=lambda x: r(x[0],'',slide(*x[1:]))
    top=r('İnce ayar','Boyutlar ve köşeler.',row('gap: 10px',push('Bunları ilk hâline döndür') if open_ else '',d(f'transform: rotate({90 if open_ else 0}deg)',ic('right',14,c['sub']))))
    return box('',top,*([h(x) for x in (('Genişlik',52,'660'),('Yükseklik',15,'260'),('Köşeler',47,'28'),('Köşeler, kapalıyken',28,'17'))] if open_ else []),note='Kapalı adanın ve ince çizginin boyutları burada yok, çünkü onları bu Mac’in çentiği belirliyor.' if open_ else '')
def ada(**k): return win('Ada','Ada',COL(),CLO(),OPN(),fine(),pinned=live(),**k)

# ---- Sekmeler: the island's own row of signs, and below it the settings of the one picked
OFF=('time','shelf')
def tabrow(on):
    return row(f'flex: none; height: 44px; border-radius: 22px; background: {BG}; padding: 0 9px; box-sizing: border-box; justify-content: space-between; margin-bottom: 18px',*[d('position: relative',ib(k,n,33,17,ON if k==on else T,A if k==on else 'transparent',f'opacity: {0.35 if k in OFF and k!=on else 1}')) for k,n in TABS])
def tab(k,*boxes,on=True,**kw):
    n=dict(TABS)[k]
    return win('Sekmeler','',*boxes,pinned=tabrow(k)+row('flex: none; gap: 10px; margin-bottom: 14px',big(n,28,c['ink']),d('flex: 1'),tx('Adada göster',12.5,500,'sub'),sw(on)),**kw)
def muzik(**k): return tab('music',box('Çalan şarkı',r('Çalar','',pick('Hangisi çalıyorsa')),r('Eşitlenmiş şarkı sözleri','LRCLIB’e şarkının ve sanatçının adıyla sorar.',sw(False))),
  box('Ada kapalıyken',r('Şarkının adını göster','',sw(False)),r('Müzik çalarken ince çizgi olarak kal','',sw(False))),**k)
def takvim(): return tab('calendar',box('Haber ver',r('Etkinlikten on dakika önce','',sw()),r('Etkinlikten beş dakika önce','',sw(False)),r('Etkinlik başlayınca','',sw()),r('Bunlarda ve anımsatıcılarda ses çal','',sw())),
  box('Takvimler',r('Takvimleriniz','Google Takvim, Outlook ya da Todoist, gizli bağlantılarıyla.',push('Yönet…')),r('Haftanın ilk günü','',pick('Bölge ayarına göre'))))
def pano(): return tab('clip',box('Geçmiş',r('Kopyaladıklarımı sakla','',sw()),r('En çok sakla','',slide(10,'200')),r('Resimler için yer','0 ise hiç resim saklanmaz.',slide(10,'200 MB'))),
  box('Gizli olanlar',r('Parola yöneticilerinden kopyalananları da sakla','Hesabınız için şifrelenir. Kapalıyken hiç alınmazlar.',sw(False))))
def ara(): return tab('search',box('Ara',r('Tuş','Her uygulamada açar.',keyset('⌥','Space')),r('Dosyaları da bul','',sw()),r('Uygulamalarım için bir satır göster','Sizin seçtikleriniz, kutu boşken.',sw())))
def araclar(): return tab('tools',box('Ekran görüntüsü',r('Tuş','',keyset('⌃','⇧','4'),need('Ekran Kaydı',False)),r('Klasör','',pick('Resimler/Screenshots')),r('Her birini kopyala','',sw()),r('Deklanşör sesini çal','',sw())))
def ogeler(): return tab('widgets',box('Hava durumu',r('Yer','Open-Meteo’ya yalnızca bu gider.',text('İstanbul',170)),r('Enlem ve boylam','İkisi de yazılırsa ad yerine bunlar gider.',row('gap: 8px',text('enlem',81,True),text('boylam',81,True))),r('Sıcaklık','',pick('Bölge ayarına göre'))))
def duvar(): return tab('wall',box('Duvar kâğıdı',r('Her gün yeni bir duvar kâğıdı','Sizinki hareketliyse Condu onu geri getiremez.',sw(False))))
def yz(): return tab('ai',box('Sekmede görünen asistanlar',d('display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); padding: 6px 0',*[row('gap: 11px; height: 42px; padding: 0 14px',d(f'width: 26px; height: 26px; border-radius: 8px; background: {BG}; display: flex; align-items: center; justify-content: center; flex: none',s.brand(f,16)),tx(n,13,500,st='flex: 1; '+EL),sw(f not in ('poe','grok'))) for f,n in s.AIN])))
def bildirim(): return tab('bell',box('Mac’in bildirimleri',r('Mac’in bildirimlerini göster','Bildirim Merkezi’ndekileri okur.',sw(),need('Tam Disk Erişimi')),r('Yenisi gelince adada göster','',sw())),
  box('Sessize alınan uygulamalar',r('Mesajlar','',push('Sesini aç'),icon=s.ap('Mesajlar',24)),r('Tarayıcı','',push('Sesini aç'),icon=s.ap('Tarayıcı',24)),note='Bildirimler sekmesinde bir uygulamanın yanındaki zil onu sessize alır.'))
def yok(): return tab('time',box('',r('Bu sekmenin başka ayarı yok.','Kapalıyken adada görünmez ve ekran süresini saymaz.')),on=False)

# ---- Açılır pencereler
def acilir(**k): return win('Açılır pencereler','Açılır pencereler',
  box('Ses ve klavye',r('Ses düzeyi','',sw()),r('Mac’in kendi ses göstergesi yerine bunu göster','Ses tuşlarına o zaman Condu yanıt verir.',sw(),need('Erişilebilirlik')),r('Mikrofon','',sw()),r('Caps Lock','',sw(),need('Erişilebilirlik'))),
  box('Bağlantılar ve şarj',r('Bluetooth aygıtı bağlanınca','',sw(),need('Bluetooth')),r('Bluetooth aygıtı ayrılınca','',sw(False)),r('Wi-Fi ağına bağlanınca ya da ağdan ayrılınca','',sw(False)),r('Şarj aleti takılınca ya da çıkarılınca','',sw())),
  box('Hepsi için',r('Ekranda kalma süresi','İki satırlı olanlar üç katı kalır.',slide(12,'1,5 sn'))),**k)

# ---- Tuşlar ve yardım
def line(k,x,w): return row('gap: 12px; padding: 5px 14px; min-height: 30px; box-sizing: border-box',row('width: 128px; flex: none; gap: 4px',keyc(*k)),tx(x,12.5,500,st='flex: 1'),tx(w,11.5,500,'sub'))
def tuslar(wait=False,**k): return win('Tuşlar ve yardım','Tuşlar ve yardım',
  box('Her uygulamada',r('Ara','Bir daha basınca kapanır.',row('gap: 8px; flex: none',row(f'height: 28px; border-radius: 9px; padding: 0 12px; box-shadow: 0 0 0 2px {c["on"]}',tx('Yeni tuşlara basın',12.5,600)),push('Vazgeç')) if wait else keyset('⌥','Space')),r('Ekran görüntüsü','',keyset('⌃','⇧','4')),r('Ses tuşları','⇧⌥ ile birlikte çeyrek adım.',tx('Condu yanıt verir',12.5,500,'sub'))),
  box('Ada açıkken',col('padding: 6px 0',line(('Esc',),'Adayı kapatır',''),line(('↑','↓'),'Sonuçlarda gezer','Ara'),line(('↩',),'Sonucu açar, hesabın yanıtını kopyalar','Ara'),line(('⌘','↩'),'Dosyayı Finder’da gösterir','Ara'),line(('↩',),'Yazdığınızı ekler','Yapılacaklar, Takvim'),line(('←','→','↑','↓'),'Günler ve haftalar arasında gezer','Takvim'))),
  box('Yardım',r('Kılavuz','Her sekme ve her ayar. GitHub’da, İngilizce.',push('Aç'))),**k)

# ---- İzinler
def izinler(**k):
    ok=lambda: row('gap: 5px; flex: none',ic('check',13,c['on']),tx('İzin var',12.5,500,'sub'))
    return win('İzinler','İzinler',tx('Condu bunların hiçbiri olmadan da çalışır; yalnızca izni gereken özellik eksik kalır.',12.5,400,'sub','padding: 0 14px'),
    box('',r('Erişilebilirlik','Ses tuşları, Caps Lock ve menü çubuğunu açıkta bırakmak için. Condu onu başka hiçbir şey için kullanmaz, gördüğünü saklamaz ve göndermez.',ok()),r('Tam Disk Erişimi','Diğer uygulamaların bildirimleri için. Condu bunları yalnızca okur.',ok()),
     r('Ekran Kaydı','Diğer uygulamaların da göründüğü ekran görüntüleri için.',push('Sistem Ayarları’nı aç…')),r('Konum','Wi-Fi ağlarının adları için. Condu nerede olduğunuzu hiç sormaz.',push('İzin ver…')),r('Bluetooth','Aygıtlarınızın adları ve onları bağlamak için.',ok())),
    box('Otomasyon',r('Müzik','Kapak resmi, şarkıdaki yer ve düğmeler için.',ok()),r('Spotify','Kapak resmi, şarkıdaki yer ve düğmeler için.',tx('Spotify kapalıyken bilinemez',12.5,500,'sub','white-space: nowrap')),r('System Events','Koyu modu değiştirmek için.',push('İzin ver…'))),**k)

# ---- Condu hakkında
NEW4=[('Ayarlar baştan düzenlendi','On dört sayfa yerine yedi. Hiçbir ayarınız değişmedi.'),('Ada gözünüzün önünde değişir','Rengi ya da boyutu seçerken önizleme de uyar.'),
 ('Tuşlar tek sayfada','Yazarak değil, basarak değiştirilir.'),('Varsayılana dönülebilir','Notlarınıza ve verilerinize dokunmadan.')]
def hakkinda(ask=False,**k):
    news=d('display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px 20px; padding: 12px 14px 13px',*[col('gap: 1px',tx(a,12.5,600),tx(b,11.5,400,'sub','text-wrap: pretty')) for a,b in NEW4])
    back=col(f'padding: 12px 14px; gap: 10px; background: {c["warnbg"]}',col('gap: 2px',tx('Bütün ayarlar ilk hâline dönsün mü?',13,700),tx('Notlarınız, görevleriniz, pano geçmişiniz, takvimleriniz ve izinleriniz kalır. Bugünkü ayarlarınız da config.toml’un yanında saklanır.',11.5,400,'sub')),row('gap: 8px; justify-content: flex-end',push('Vazgeç'),push('İlk hâline döndür',True))) if ask else r('Varsayılan ayarlara dön','Notlarınıza ve öteki verilerinize dokunmaz.',push('Döndür…'))
    return win('Condu hakkında','',box('0.4.0 ile gelenler',news,r('Bütün değişiklikler','GitHub’da, İngilizce.',push('Aç'))),
     box('Veriler ve ayarlar',r('Verileriniz','Ayarlar, notlar, geçmiş: hepsi tek bir klasörde.',push('Finder’da göster')),r('config.toml','Bütün ayarlar, metin olarak.',push('Aç')),back),
     pinned=row('gap: 16px; flex: none; margin-bottom: 18px',logo(64),col('gap: 3px',big('Condu',28,c['ink']),tx('Sürüm 0.4.0, en yenisi',13,500,'sub'))),**k)

FS,FT=880,720
def shown(mode,f,*a,**k):
    c.clear(); c.update(mode); return desk(FS,FT,d('position: absolute; left: 40px; top: 40px',f(*a,**k)))
P7=[('genel','Genel',genel),('ada','Ada',ada),('sekmeler','Sekmeler',muzik),('acilir','Açılır pencereler',acilir),('tuslar','Tuşlar ve yardım',tuslar),('izinler','İzinler',izinler),('hakkinda','Condu hakkında',hakkinda)]
PAGES7=[[(f'ayar-{n}-{m}',f'{tt}, {mt}',shown(p,f)) for n,tt,f in P7] for m,mt,p in (('acik','açık',L),('koyu','koyu',D_))]
EVERYTAB=[(f'ayar-sekme-{n}','Sekmeler: '+tt,shown(L,f)) for n,tt,f in (('takvim','Takvim',takvim),('pano','Pano',pano),('ara','Ara',ara),('araclar','Araçlar',araclar),('ogeler','Pencere öğeleri',ogeler),('duvar','Duvar kâğıtları',duvar),('yz','Yapay zekâ',yz),('bildirim','Bildirimler',bildirim),('yok','başka ayarı olmayan, kapalı bir sekme',yok))]
STATES=[('ayar-ada-kapali','Ada: kapalı hâli, sayfa kaydırılmış',shown(L,lambda: win('Ada','Ada',COL(),CLO(),OPN(),fine(),pinned=live(True),shift=242))),
 ('ayar-ada-ince','Ada: ince ayar açık',shown(D_,lambda: win('Ada','Ada',COL(),CLO(),OPN(),fine(True),pinned=live(),shift=520))),
 ('ayar-tus-bekliyor','Tuş değiştirilirken',shown(L,tuslar,True)),('ayar-varsayilan','Varsayılana dönmeden önce sorar',shown(L,hakkinda,True)),
 ('ayar-bozuk','config.toml okunamıyorken',shown(L,genel,banner=True))]
