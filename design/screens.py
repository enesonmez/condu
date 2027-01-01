# Every tab in every state worth a look, with made-up content, and the closed island. `ROWS` at the end is the list of them:
# a row for a tab, a frame for a state. The words are Turkish, as the user reads them in the app.
from kit import *
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','Resources','brands','')
def abs_(css,*k): return d('position: absolute; '+css,*k)
def cols(l,r,lw=196,gap=24): return row(f'gap: {gap}px; height: 100%; align-items: stretch',col(f'width: {lw}px; flex: none; min-width: 0',*l),col('flex: 1; min-width: 0',*r))
SP=d('flex: 1')
def art(w,h,x='',c=('#4F83A8','#C8C0FF','#2F6470','#1C4550')): return f'<svg width="{w}" height="{h}" viewBox="0 0 200 200" preserveAspectRatio="xMidYMid slice" aria-hidden="true" style="display: block; flex: none; {x}"><rect width="200" height="200" fill="{c[0]}"></rect><circle cx="86" cy="72" r="22" fill="{c[1]}"></circle><path d="M0 128Q60 92 120 122T200 112V200H0Z" fill="{c[2]}"></path><path d="M0 170Q70 130 130 160T200 150V200H0Z" fill="{c[3]}"></path></svg>'
def app(l,c,s=22): return d(f'width: {s}px; height: {s}px; border-radius: {s*.27:.0f}px; background: {c}; color: #10202A; font-size: {s*.5:.0f}px; font-weight: 700; display: flex; align-items: center; justify-content: center; flex: none',l)
AP={'Safari':('S','#7CC4FF'),'Tarayıcı':('T','#7CC4FF'),'Kod düzenleyici':('K','#FFD479'),'Mesajlar':('M','#8BE39B'),'Fotoğraflar':('F','#FFB3C7'),'Müzik':('M','#FF9C9C'),'Notlar':('N','#FFE38A'),'Takvim':('T','#FFFFFF'),'Posta':('P','#9CC7FF'),'Terminal':('T','#C7D0D4'),'Figma':('F','#D6B4FF')}
def ap(n,s=22): return app(*AP[n],s)

# ---- Müzik
def music(play=True,right=None,cover=True,times=True):
    under=''
    if cover:
        under=abs_(f'left: 12px; top: 32px; width: 262px; height: {IH-32}px; overflow: hidden; border-radius: 0 0 0 24px',art(284,220,'margin-left: -26px'),
          d('position: absolute; inset: 0; background: rgba(20,48,54,0.62)') if not play else '',
          d('position: absolute; inset: 0; background: linear-gradient(90deg, rgba(20,48,54,0) 62%, rgba(20,48,54,1) 95%)'))
    ctl=row('gap: 6px; margin-left: -9px',ib('prev','Önceki',36,18,T,solid=True),ib('pause' if play else 'play','Duraklat' if play else 'Çal',44,26,A,solid=True),ib('next','Sonraki',36,18,T,solid=True),*((SP,ic('vol',14,S),d('width: 92px; margin-left: 8px',bar(62,S,5))) if times else ()))
    r=right or [t('Kağıttan gemiler akşam sularında',15,600),t('Söyleyemediğimi taşıyın',13,400,S,'margin-top: 3px')]
    body=abs_('left: 262px; top: 0; right: 0; bottom: 0; display: flex; flex-direction: column',big('Paper Boats',30,x='margin-top: 2px'),t('The Lanterns',15,500,A,'margin-top: 2px'),d('height: 14px'),*r,SP,ctl,
       row('margin-top: 4px; justify-content: space-between',t('1:01' if play else '1:31',11.5,600,S),t('Müzik' if play else 'Duraklatıldı',11.5,500,S),t('−2:33' if play else '−2:03',11.5,600,S)) if times else '')
    return island('music',body,(28 if play else 42) if times else None,'#143036',under)
note=lambda s,b: [t(s,12.5,400,S,'text-wrap: pretty'),d('margin-top: 10px; display: flex',btn(b,'on'))]
def empty(tab,head,sub,*b,icon=None,e=None):
    return island(tab,col('height: 100%; align-items: center; justify-content: center; gap: 6px; padding-bottom: 6px; box-sizing: border-box',big(head,30),t(sub,13.5,400,S,'text-align: center; max-width: 400px; text-wrap: pretty'),row('gap: 8px; margin-top: 10px',*b) if b else ''),e)
MUS=[('calan','Çalıyor, sözlerle',music()),('duraklatildi','Duraklatıldı',music(False,[t('Low Tide',13,400,S)])),
 ('izin','İzin gerekiyor',music(True,note('Kapak, şarkıdaki yer ve düğmeler için macOS, Condu’nun Müzik’i denetlemesine izin verip vermediğinizi sorar.','İzin ver…'),cover=False,times=False).replace('left: 262px; top: 0','left: 0; top: 0')),
 ('bos','Hiçbir şey çalmıyor',empty('music','Çalan bir şey yok','Müzik ya da Spotify’da bir şey açın, burada belirsin.',btn('Müzik’i aç'),btn('Spotify’ı aç')))]

# ---- Ara
def srch(q,ph,*k): return island('search',col('height: 100%',row(f'height: 40px; gap: 10px; border-bottom: 1px solid {HA}; flex: none',ic('search',20,A if q else S),(big(q,24)+d(f'width: 2px; height: 24px; background: {A}; margin-left: -6px')) if q else t(ph,20,500,S)),*k))
def hit(icon,name,where,on=False): return row(f'height: 28px; gap: 10px; padding: 0 12px 0 8px; border-radius: 14px; flex: none; {"background: "+RA if on else ""}',icon,t(name,13.5,600 if on else 500),SP,t(where,11.5,400,S))
SEA=[('bos','Boşken: seçtiğiniz uygulamalar',srch('','Uygulama, dosya, ayar ya da bir hesap',row('justify-content: space-between; margin-top: 18px; padding: 0 2px',*[col('align-items: center; gap: 6px; width: 62px',ap(n,38),t(n,11,500,S,EL+'max-width: 66px')) for n in ('Safari','Notlar','Takvim','Posta','Terminal','Figma','Mesajlar')],col('align-items: center; gap: 6px; width: 62px',d(f'width: 38px; height: 38px; border-radius: 10px; border: 1.5px dashed {S}; box-sizing: border-box; display: flex; align-items: center; justify-content: center',ic('edit',15,S)),t('Düzenle',11,500,S))),d('height: 14px'),row('gap: 8px',t('Son açılanlar',12,500,S),btn('Konsol',z=12),btn('Bütçe 2026.xlsx',z=12),btn('Klavye ayarları',z=12)))),
 ('sonuclar','Yazarken',srch('no','',d('height: 8px'),hit(ap('Notlar',20),'Notlar','Return açar',True),hit(ic('gear',18,S),'Bildirimler','Ayarlar'),hit(ic('file',18,S),'Gezi notları.txt','Belgeler'),hit(ic('file',18,S),'notlar.pdf','Masaüstü'),hit(ic('web',18,S),'Web’de ara: no','Web'))),
 ('hesap','Bir hesap yazınca',srch('(1200+350)*18%','',SP,big('279',64,A),row('gap: 8px; margin-top: 6px',btn('Kopyala','on','clip'),btn('Web’de ara',icon='web'),SP,t('Return kopyalar',12,400,S)),SP)),
 ('yok','Bulunamayınca',srch('fatura mart','',SP,big('Bu Mac’te yok',26),t('Bu adla uygulama, dosya ya da ayar bulunamadı.',13.5,400,S,'margin-top: 4px'),row('margin-top: 12px',btn('Web’de ara','on','web')),SP))]

# ---- Yapay zekâ
def brand(f,s=32):
    x=open(B+f+'.svg').read(); x=re.sub(r'<\?xml.*?\?>|<!--.*?-->|<title>.*?</title>|<!DOCTYPE.*?>','',x,flags=re.S)
    m=re.match(r'\s*<svg([^>]*)>(.*)</svg>\s*$',x,re.S); a,b=m.groups()
    vb=re.search(r'viewBox="([^"]+)"',a).group(1); fill=re.search(r'\bfill="([^"]+)"',a)
    b=re.sub(r'<([a-zA-Z]+)([^>]*?)/>',r'<\1\2></\1>',b); b=re.sub(r'\bid="([^"]+)"',rf'id="{f}-\1"',b); b=re.sub(r'url\(#([^)]+)\)',rf'url(#{f}-\1)',b)
    fl=fill.group(1) if fill else T
    return f'<svg width="{s}" height="{s}" viewBox="{vb}" fill="{T if fl in ("currentColor","#000","#000000","black") else fl}" color="{T}" aria-hidden="true" style="display: block">{b}</svg>'
AIN=[('chatgpt','ChatGPT'),('claude','Claude'),('gemini','Gemini'),('perplexity','Perplexity'),('copilot','Copilot'),('grok','Grok'),('deepseek','DeepSeek'),('metaai','Meta AI'),('mistral','Mistral'),('qwen','Qwen'),('kimi','Kimi'),('notebooklm','NotebookLM'),('poe','Poe'),('huggingface','HuggingChat')]
def aic(f,n,on=False): return f'<button type="button" style="font: inherit; border: 0; background: {RA if on else "transparent"}; color: {T}; border-radius: 20px; height: 90px; padding: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px">{brand(f)}<span style="font-size: 11.5px; font-weight: {600 if on else 500}; color: {T if on else S}">{n}</span></button>'
AI_=[('hepsi','Hizmetler, üzerinde durulan aydınlanır',island('ai',d('display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 8px 6px; padding-top: 2px',*[aic(f,n,i==1) for i,(f,n) in enumerate(AIN)])))]

# ---- Takvim
def month(sel=7,dots={7:2,9:1,15:1,24:1}):
    h=[row('height: 24px; justify-content: space-between',t('Aralık 2026',14,700),SP,ib('calplus','Takvimleriniz',24,15,T,RA,'margin-right: 6px'),row('gap: 2px',ib('left','Önceki ay',22,13),ib('right','Sonraki ay',22,13)))]
    h.append(d('display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); margin-bottom: 2px',*[t(x,10,600,S,'text-align: center') for x in 'Pzt Sal Çar Per Cum Cmt Paz'.split()]))
    ds=[(30,0)]+[(i,1) for i in range(1,32)]+[(1,0),(2,0),(3,0)]
    for w in range(5):
        cells=[]
        for (n,m) in ds[w*7:w*7+7]:
            on=m and n==sel; dt=dots.get(n,0) if m else 0
            cells.append(d(f'position: relative; height: 28px; border-radius: 14px; display: flex; align-items: center; justify-content: center; font-size: 12.5px; font-weight: {700 if on else 500}; background: {A if on else "transparent"}; color: {ON if on else (T if m else "rgba(169,202,209,0.78)")}',str(n),d(f'position: absolute; bottom: 3px; width: {3+4*(dt-1)}px; height: 3px; border-radius: 2px; background: {ON if on else A}') if dt else ''))
        h.append(d(f'display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); border-radius: 14px; background: {RA if w==1 else "transparent"}',*cells))
    return col('width: 214px; flex: none',*h)
def ev(tm,n,c,on=False,x='',hov=False): return row('gap: 9px; height: 30px; '+(f'background: {RA}; border-radius: 15px; margin: 0 -8px; padding: 0 4px 0 8px' if hov else ''),t(tm,9.5 if len(tm)>5 else 12,600,A if on else S,'width: 38px; flex: none; white-space: nowrap'),d(f'width: 4px; height: 18px; border-radius: 2px; background: {c}; flex: none'),t(n,13,600 if on else 500,T,EL),x)
def cal(l,mid): return row('gap: 22px; align-items: stretch; height: 100%',col('width: 184px; flex: none',*l),col('flex: 1; min-width: 0; padding-top: 2px',*mid),month())
CF=field('annemi ara 18:00','',ib('plus','Ekle',22,13,T,HA))
CAL=[('siradaki','Sıradaki etkinlik yaklaşırken',island('calendar',cal([big('18 dk sonra',30),t('Ürün planı',15,600,T,'margin-top: 6px'),t('10:00 – 11:00 · Meet',12.5,400,S,'margin-top: 2px'),row('margin-top: 12px',btn('Katıl','on','video')),SP,CF],[ev('Tüm gün','Kira günü',W),ev('10:00','Ürün planı','#7DA8FF',True),ev('12:00','Öğle yemeği','#7DA8FF'),ev('16:30','Diş hekimi',W),ev('18:00','Su iç',A,False,ic('repeat',12,S)+SP+ib('x','Hatırlatıcıyı sil',22,12),True)]),70)),
 ('bos','Boş bir gün, henüz takvim bağlı değilken',island('calendar',cal([big('Bugün boş',30),t('7 Aralık Pazartesi',13.5,500,S,'margin-top: 6px'),SP,CF],[SP,t('Google, Outlook ya da Todoist takviminiz de burada görünebilir.',12.5,400,S,'text-wrap: pretty'),row('margin-top: 10px',btn('Takvim bağla',icon='calplus')),SP]))),
 ('takvimler','Takvim bağlama',island('calendar',col('height: 100%',row('height: 28px; flex: none',big('Takvimleriniz',22),SP,btn('Bitti')),row('flex: 1; gap: 26px; align-items: stretch; margin-top: 8px',
  col('flex: 1; min-width: 0',row('gap: 6px',btn('Google','on'),btn('Outlook'),btn('Todoist')),d('height: 10px'),t('1. Google Takvim’in ayarlarını aşağıdaki düğmeyle açın.',12,400,T),t('2. Solda bir takvim seçin.',12,400,T,'margin-top: 4px'),t('3. “iCal biçimindeki gizli adres”i kopyalayın, sonra yapıştırın.',12,400,T,'margin-top: 4px'),SP,row('gap: 6px',btn('Google’ı aç'),btn('Bağlantıyı yapıştır','on','clip'))),
  col('width: 184px; flex: none',*[row('height: 26px; gap: 8px',d(f'width: 8px; height: 8px; border-radius: 4px; background: {c}; flex: none'),t(n,12.5,600),SP,t(k+' etkinlik',11,400,S),ib('x',n+' takvimini kaldır',20,11)) for n,k,c in (('İş','2','#7DA8FF'),('Aile','5',W),('Todoist','1',A))],SP,t('Yalnızca okunur: Condu takviminizi değiştirmez.',11,400,S,'text-wrap: pretty')))))),
 ('kilitli','Takvimler kilitli',island('calendar',cal([big('Kilitli',30),t('Bağlantıları açmak için macOS, Mac’inizin parolasını sorar. Her Zaman İzin Ver’i seçin.',12.5,400,S,'margin-top: 6px; text-wrap: pretty'),row('margin-top: 10px',btn('Kilidi aç…','on','lock'))],[ev('18:00','Annemi ara',A),SP,t('Kendi hatırlatıcılarınız görünür; bağlı takvimler kilit açılınca gelir.',12,400,S,'text-wrap: pretty')])))]

# ---- Yapılacaklar
def task(n,w='',late=False,done=False,rep=False,hov=False): return row('height: 30px; gap: 10px; flex: none; '+(f'background: {RA}; border-radius: 15px; margin: 0 -8px; padding: 0 4px 0 8px' if hov else ''),d(f'width: 17px; height: 17px; border-radius: 9px; box-sizing: border-box; flex: none; display: flex; align-items: center; justify-content: center; {"background: "+A if done else "border: 2px solid "+(W if late else S)}',ic('check',11,ON,3) if done else ''),t(n,13.5,500,S if done else T,EL+('text-decoration: line-through' if done else '')),SP,ic('repeat',12,S) if rep else '',t(w,12,600,W if late else S),ib('x','Görevi sil',22,12) if hov else '')
def todo(l,r): return island('todo',cols(l,r,150,28))
TD=[('liste','Liste',todo([big('3',84,x='line-height: 0.95'),t('bugün bitecek',15,600),t('Toplam 6 görev',12.5,400,S,'margin-top: 3px'),SP,t('1 gecikmiş',12.5,600,W)],[field('Bir görev ekle, örneğin “kirayı öde cuma”','',ib('plus','Ekle',22,13,T,HA),'flex: none'),d('height: 6px'),task('Raporu gönder','dün',True),task('Sunumu yolla','18:00',hov=True),task('Su iç','2 saatte bir',rep=True),task('İzmir trenini ayırt','Per 09:00'),task('Kirayı öde','Cum 09:00')])),
 ('yazarken','Yazarken zamanı anlar',todo([big('4',84,x='line-height: 0.95'),t('bugün bitecek',15,600),SP,t('Return ekler',12.5,500,S)],[field('','her çarşamba çöpü çıkar 20:00',row('gap: 6px',chip('Çarşamba 20:00',ON,A,'repeat'),ib('plus','Ekle',22,13,ON,A)),'flex: none'),d('height: 6px'),task('Raporu gönder','dün',True),task('Sunumu yolla','18:00'),task('Su iç','2 saatte bir',rep=True),task('İzmir trenini ayırt','Per 09:00'),task('Kirayı öde','Cum 09:00')])),
 ('bitti','Hepsi bitti',todo([big('Hepsi<br>tamam',36),SP,t('Bugün 3 iş bitti',12.5,600,S)],[field('Bir görev ekle','',ib('plus','Ekle',22,13,T,HA),'flex: none'),d('height: 6px'),row('height: 26px; gap: 6px; padding-left: 3px',ic('left',12,S),t('3 bitti',12,600,S),SP,btn('Temizle',z=12,x='height: 24px')),task('Sunumu yolla',done=True),task('Raporu gönder',done=True),task('Bankayı ara',done=True)]))]

# ---- Notlar
def nt(n,s,on=False): return col(f'padding: 6px 12px; border-radius: 14px; flex: none; {"background: "+RA if on else ""}',t(n,13,600 if on else 500,T,EL),t(s,11.5,400,S,EL))
def noted(ask=False): return island('notes',cols([nt('Pazartesi toplantısı','bugün 09:12',True),nt('Kulübedeki Wi-Fi','2 Aralık'),nt('Bahçe için fikirler','28 Kasım'),nt('Alışveriş','21 Kasım'),SP],[row('height: 28px',big('Pazartesi toplantısı',22)),t('– sunumu ondan önce yolla<br>– bütçeyi sor<br>– öğlen Deniz’le yemek',14.5,400,T,'line-height: 1.65; margin-top: 6px'),SP,row('gap: 8px',t('Kendiliğinden kaydedildi',11.5,400,S) if not ask else '',SP,btn('Bu not silinsin mi?','on',x='height: 30px; border-radius: 15px') if ask else ib('trash','Notu sil',30,15),ib('plus','Yeni not',30,16,ON,A))],178,26))
NOT=[('acik','Bir not açık',noted()),
 ('sil','Çöpe basınca sorar, üç saniye sonra vazgeçer',noted(True)),
 ('bos','İlk not',island('notes',col('height: 100%',big('Yeni not',22,S),row('margin-top: 8px; gap: 2px',d(f'width: 2px; height: 20px; background: {A}'),t('Bir şey yazın, kendiliğinden kaydedilir.',14.5,400,S)),SP)))]

# ---- Pencere öğeleri
def sky(k,s=24):
    sun=f'<circle cx="{12 if k=="g" else 15.5}" cy="{12 if k=="g" else 8.5}" r="{7 if k=="g" else 4.5}" fill="#FFCB52"></circle>'; cl=f'<path d="M7 20a4.500 4.500 0 0 1 0-9 6 6 0 0 1 11.500 1.500A3.800 3.800 0 0 1 18 20z" fill="#E6F2F5"></path>'
    rain='<path d="M8 21l-1 3M12 21l-1 3M16 21l-1 3" stroke="#7DB8FF" stroke-width="1.6" stroke-linecap="round"></path>'
    return f'<svg width="{s}" height="{s}" viewBox="0 0 24 25" fill="none" aria-hidden="true" style="flex: none; display: block">{sun if k in "gp" else ""}{cl if k in "pby" else ""}{rain if k=="y" else ""}</svg>'
def day(n,k,v): return col('align-items: center; gap: 4px; flex: 1',t(n,11.5,600,S),sky(k,24),t(v,11.5,600))
WEA=[row('gap: 14px',big('19°',68,x='line-height: 0.95'),sky('p',56)),row('margin-top: 4px; gap: 4px',t('İstanbul',15,600),ib('edit','Şehri değiştir',22,12,T,RA)),t('Parçalı bulutlu, hissedilen 17°',12.5,400,S),t('Bugün 12° / 19°',12.5,400,S),SP,row('',day('Sal','y','12–17'),day('Çar','b','9–15'),day('Per','g','10–18'))]
def drv(n,f,v,c=A): return col('gap: 5px',row('',t(n,13,600,T,EL),SP,ib('eject',n+' çıkar',20,12) if n!='Macintosh HD' else ''),bar(v,c),t(f+' boş',11.5,400,S))
DR=[drv('Macintosh HD','212 GB',58),d('height: 10px'),drv('Yedek','96 GB',93,W),d('height: 10px'),drv('CAMERA','51 GB',20)]
def wid(a,b,c,e=None): return island('widgets',row('gap: 30px; align-items: stretch; height: 100%',col('width: 196px; flex: none',*a),col('width: 152px; flex: none',*b),col('flex: 1; min-width: 0',*c)),e)
TM=[big('5:00',60,x='line-height: 0.95'),SP,row('gap: 6px',btn('5','on',x='flex: 1; padding: 0'),btn('15',x='flex: 1; padding: 0'),btn('25',x='flex: 1; padding: 0'),btn('45',x='flex: 1; padding: 0')),row('gap: 6px; margin-top: 8px',ib('x','Bir dakika az',28,14,T,RA).replace('<path d="'+I['x'],'<path d="M5 12h14'),btn('Başlat','on',x='flex: 1'),ib('plus','Bir dakika çok',28,14,T,RA))]
WID=[('durgun','Hava, sürücüler, zamanlayıcı',wid(WEA,DR,TM)),
 ('sayac','Zamanlayıcı çalışırken',wid(WEA,DR,[big('15:30',60,A,'line-height: 0.95'),t('25 dakikadan kalan',13,500,S,'margin-top: 6px'),SP,row('gap: 6px',btn('Duraklat',x='flex: 1'),btn('Sıfırla',x='flex: 1'))],38)),
 ('doldu','Süre dolunca',wid(WEA,DR,[big('Süre<br>doldu',36,W),t('25 dakika bitti',13.5,500,T,'margin-top: 6px'),SP,row('gap: 6px',btn('5 dk daha',x='flex: 1'),btn('Tamam','on',x='flex: 1'))],100).replace(f'stroke="{A}" stroke-width="8"',f'stroke="{W}" stroke-width="8"')),
 ('sehir','Şehir seçilmemişken',wid([big('Neredesiniz?',26),t('Hava durumunu görmek için şehrinizi yazın.',12.5,400,S,'margin-top: 6px; text-wrap: pretty'),d('height: 12px'),field('','İstan')],DR,TM))]

# ---- Duvar kâğıtları
PAL=[('#5B4FB0','#E7C6FF','#3E3A86','#2A2A66'),('#B65CB8','#FFC6E4','#7C3E93','#4C2A6B'),('#C4615E','#FFE0B0','#8C3E52','#5A2A42'),('#5E9A4C','#D6FFC6','#4A6A34','#2F4A26'),('#4F83A8','#C8C0FF','#2F6470','#1C4550'),('#A8508C','#FFC0CB','#6E3570','#47264F'),('#D98B4A','#FFF0C0','#A85A3C','#6E3A34')]
CAT=row('gap: 18px; height: 26px; flex: none; justify-content: space-between',*[t(n,13,700 if n=='Doğa' else 500,A if n=='Doğa' else S) for n in 'Sakin Anime Ghibli Doğa Uzay Şehir Minimal Bugün Fotoğraflar'.split()],ib('daily','Her gün yeni bir duvar kâğıdı',26,14,T,RA))
def wallp(sel,label,e=None,btns=''):
    small=[]
    for i in range(6): small.append(d(f'position: relative; height: 72px; border-radius: 14px; overflow: hidden; {"box-shadow: 0 0 0 2.5px "+A if i==sel else ""}',art('100%',72,c=PAL[i])))
    return island('wall',col('height: 100%; gap: 10px',CAT,row('gap: 14px; flex: 1; align-items: stretch',d('position: relative; width: 256px; height: 154px; flex: none; border-radius: 20px; overflow: hidden',art(256,154,c=PAL[sel]),d('position: absolute; left: 0; right: 0; bottom: 0; height: 44px; background: rgba(6,20,26,0.72); display: flex; align-items: center; gap: 8px; padding: 0 8px 0 14px; box-sizing: border-box',t(label,12.5,600),SP,btns)),d('flex: 1; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; align-content: start',*small))),e)
WAL=[('secim','Üzerine gelinen büyük, tek tık koyar',wallp(4,'Göl kıyısı',None,btn('Koy','on'))),
 ('iniyor','İndirilirken',wallp(1,'Değiştiriliyor…',44,t('%44',12.5,700,A,'padding-right: 8px'))),
 ('cevrimdisi','İnternet yokken',island('wall',col('height: 100%; gap: 10px',CAT,col('flex: 1; align-items: center; justify-content: center; gap: 6px',big('Resim hizmeti yanıt vermedi',28),row('gap: 8px; margin-top: 10px',btn('Yeniden dene','on'))))))]

# ---- Araçlar
def shot(c): return d(f'width: 82px; height: 56px; border-radius: 12px; background: {c}; box-sizing: border-box; padding: 8px; display: flex; flex-direction: column; gap: 5px; flex: none',d('height: 6px; width: 60%; border-radius: 3px; background: rgba(6,20,26,0.55)'),d('height: 6px; width: 85%; border-radius: 3px; background: rgba(6,20,26,0.35)'),d('height: 6px; width: 45%; border-radius: 3px; background: rgba(6,20,26,0.35)'))
SS=[row('',big('Ekran görüntüsü',22),SP,t('⌃⇧4',12,600,S,'margin-right: 4px'),ib('folder','Klasörü aç',24,14)),row('gap: 8px; margin-top: 12px',btn('Alan','soft','area','flex: 1; height: 40px; border-radius: 20px',13.5),btn('Ekran','soft','screen','flex: 1; height: 40px; border-radius: 20px',13.5)),SP,t('Son çekilenler',12,500,S),row('gap: 8px; margin-top: 8px',shot('#CFE3E8'),shot('#FFD9A8'),shot('#BFD0FF'))]
def tool(r,e=None): return island('tools',row('gap: 30px; align-items: stretch; height: 100%',col('width: 262px; flex: none',*SS),col('flex: 1; min-width: 0',*r)),e)
def fmt(*n): return row('gap: 7px; flex-wrap: wrap',*[btn(x) for x in n])
TOO=[('bos','Dosya beklerken',tool([big('Dönüştür',22),col(f'flex: 1; margin-top: 12px; border: 2px dashed rgba(169,202,209,0.55); border-radius: 22px; align-items: center; justify-content: center; gap: 6px',ic('drop',26,S),t('Resim, video veya belgeleri buraya bırakın',12.5,500,S,'text-align: center'),d('height: 4px'),btn('Dosya seçin'))])),
 ('geldi','Dosya bırakılınca',tool([row('',big('2 resim',30),SP,ib('x','Vazgeç',26,14)),t('Neye dönüşsün? (PDF hepsini tek dosyada toplar)',12.5,400,S,'margin-top: 2px'),d('height: 12px'),fmt('JPG','PNG','HEIC','PDF','TIFF','BMP'),SP])),
 ('calisiyor','Dönüştürürken',tool([big('%42',64,A,'line-height: 0.95'),t('2 resim',13.5,600,T,'margin-top: 8px'),t('JPG biçimine',12.5,400,S,'margin-top: 2px'),SP,row('',btn('Vazgeç'))],42)),
 ('hazir','Bitince',tool([row('',big('2 dosya kaydedildi',26),SP,ib('x','Kapat',26,14)),t('Asıllarının yanında, asılları duruyor.',12.5,400,S,'margin-top: 4px'),SP,row('gap: 7px; flex-wrap: wrap',btn('Göster','on','folder'),btn('Başka dosyalar'),btn('AirDrop',icon='air'),btn('Rafa koy',icon='shelf'))]))]

# ---- Dosya rafı
FC={'PDF':'#FF9C94','JPG':'#8FC7FF','XLSX':'#93E0A5','KEY':'#FFD07A','ZIP':'#C9D3D7','MOV':'#D6B4FF','TXT':'#E6F2F5'}
def fl(n,e,on=False): return col(f'align-items: center; gap: 6px; padding: 8px 4px; border-radius: 16px; {"background: "+RA if on else ""}',d(f'width: 42px; height: 50px; border-radius: 9px 16px 9px 9px; background: {FC[e]}; color: #10202A; font-size: 10.5px; font-weight: 800; display: flex; align-items: flex-end; justify-content: center; padding-bottom: 7px; box-sizing: border-box',e),t(n,11.5,500,T,EL+'max-width: 88px'))
FS=[('Bütçe 2026','XLSX'),('tatil','JPG'),('Sözleşme','PDF'),('Sunum','KEY'),('arşiv','ZIP'),('klip','MOV'),('liman','JPG'),('notlar','TXT')]
def seg(a,b): return row(f'height: 28px; border-radius: 14px; background: {RA}; width: 150px',btn(a,'on',x='flex: 1; padding: 0'),btn(b,'bare',x='flex: 1; padding: 0'))
SHE=[('dolu','Dosyalar beklerken',island('shelf',cols([big('8',64,x='line-height: 0.95'),t('Dosya rafı',14,600,T,'margin-top: 4px'),SP,seg('Kopyala','Taşı'),row('gap: 6px; margin-top: 8px',btn('AirDrop',icon='air'),btn('Temizle',icon='trash'))],[d('display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 2px 8px',*[fl(n,e) for n,e in FS])],156,28))),
 ('uzerinde','Bir dosyanın üzerindeyken',island('shelf',cols([big('8',64,x='line-height: 0.95'),t('tatil.jpg',13,600,T,'margin-top: 4px'),t('~/Desktop',11,400,S,'margin-top: 2px'),SP,seg('Kopyala','Taşı'),row('gap: 6px; margin-top: 8px',btn('AirDrop',icon='air'),btn('Temizle',icon='trash'))],[d('display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 2px 8px',*[fl(n,e,i==1) for i,(n,e) in enumerate(FS)])],156,28))),
 ('birakin','Dosya sürüklenirken',empty('shelf','Buraya bırakın','Yeniden dışarı sürükleyene kadar burada beklerler.',e=100)),
 ('bos','Raf boş',empty('shelf','Raf boş','Dosyaları adaya sürükleyin. Yeniden dışarı sürükleyene kadar burada beklerler.'))]

# ---- Görev Yöneticisi
def spark(c=A,w=196,h=44): return f'<svg width="{w}" height="{h}" viewBox="0 0 196 44" preserveAspectRatio="none" fill="none" aria-hidden="true" style="display: block"><path d="M0 34L16 30 32 33 48 22 64 26 80 14 96 20 112 24 128 12 144 18 160 8 178 16 196 11V44H0Z" fill="{c}" fill-opacity="0.18"></path><path d="M0 34L16 30 32 33 48 22 64 26 80 14 96 20 112 24 128 12 144 18 160 8 178 16 196 11" stroke="{c}" stroke-width="2" stroke-linejoin="round"></path></svg>'
def met(n,v,p=None): return row('gap: 8px; height: 20px',t(n,12,500,S,'width: 48px'),d('flex: 1',bar(p)) if p is not None else SP,t(v,12,700))
def pr(n,v,m,p,hot=False,x=None): return row(f'height: 30px; gap: 10px; flex: none',ap(n,20),t(n,13,500,T,EL+'width: 124px; flex: none'),x or (d('flex: 1',bar(p,W if hot else A,4))+t(v,12.5,700,W if hot else T,'width: 40px; text-align: right')+t(m,12,400,S,'width: 52px; text-align: right; white-space: nowrap')+ib('x',n+' sonlandır',20,12)))
TL=[big('%37',46),t('işlemci',13,500,S,'margin-top: 1px'),d('height: 4px'),spark(),SP,met('Bellek','%63',63),met('Disk','3,2 MB/s'),met('Ağ','800 KB/s')]
def tsk(conf=False): return island('task',cols(TL,[row('gap: 14px; height: 28px; flex: none',ic('search',14,S),t('Uygulama bul',13,400,S),SP,t('İşlemci',12.5,700,A),t('Bellek',12.5,500,S)),d('height: 4px'),pr('Kod düzenleyici','%65','980 MB',65,True),pr('Tarayıcı','%41','3,6 GB',41,x=(SP+btn('İptal',z=12,x='height: 24px')+btn('Sonlandır','red',z=12,x='height: 24px')) if conf else None),pr('Mesajlar','%6','410 MB',6),pr('Müzik','%2','240 MB',2),pr('Fotoğraflar','%0','350 MB',1)],196,28))
TSK=[('liste','Açıkken',tsk()),('sonlandir','Sonlandırmadan önce sorar',tsk(True))]

# ---- Ekran süresi
def bars(v,on): return row('align-items: flex-end; gap: 8px; height: 104px',*[col('align-items: center; gap: 5px; flex: 1',d(f'width: 100%; height: {h}px; border-radius: 8px; background: {A if on in (i,"all") else "rgba(255,255,255,0.2)"}'),t(n,11,600,T if on in (i,'all') else S)) for i,(n,h) in enumerate(zip('Sal Çar Per Cum Cmt Paz Pzt'.split(),v))])
def use(n,tm,p,bg=''): return row('height: 32px; gap: 10px; flex: none',ap(n,22),col('flex: 1; gap: 5px; min-width: 0',row('',t(n,13,500,T,EL),SP,t(bg,11.5,400,S,'white-space: nowrap'),t(tm,12.5,700,T,'margin-left: 10px; white-space: nowrap')),bar(p)))
def scr(a,b,on,rows,todayOn): return island('time',cols([big(a,32,x='white-space: nowrap'),t(b,12.5,500,S,'margin-top: 4px'),SP,bars((46,66,30,82,56,78,62),on)],[row('gap: 6px; height: 28px; flex: none',btn('Bugün','on' if todayOn else 'soft'),btn('7 gün','soft' if todayOn else 'on'),SP,ib('trash','Kayıtları sil',26,14)),d('height: 2px'),*rows],214,28))
TIM=[('bugun','Bugün',scr('5 sa 21 dk','Düne göre 38 dk az',6,[use('Tarayıcı','2 sa 4 dk',100,'+1 sa arka planda'),use('Kod düzenleyici','1 sa 36 dk',77),use('Mesajlar','41 dk',33,'+3 sa arka planda'),use('Müzik','18 dk',15),use('Fotoğraflar','7 dk',6)],True)),
 ('hafta','7 gün',scr('31 sa 49 dk','Günde 4 sa 32 dk','all',[use('Tarayıcı','12 sa 17 dk',100),use('Kod düzenleyici','9 sa 31 dk',77),use('Mesajlar','4 sa 3 dk',33),use('Müzik','1 sa 47 dk',15),use('Fotoğraflar','41 dk',6)],False))]

# ---- Pano
def clipc(inner,foot,on=False): return col(f'width: 140px; height: 144px; border-radius: 20px; background: {"rgba(255,255,255,0.15)" if on else RA}; flex: none; overflow: hidden; box-sizing: border-box',d('flex: 1; padding: 12px 13px 0; overflow: hidden',inner),row('height: 32px; padding: 0 6px 0 13px; gap: 2px; flex: none',foot))
def ft(s,on=False): return t(s,11.5,500,S)+SP+(ib('bell','Hatırlat',21,13,T)+ib('notes','Nota ekle',21,13,T)+ib('pin','Sabitle',21,13,T)+ib('x','Sil',21,13,T) if on else '')
CC=[clipc(t('Salı 14:00’te bütçe toplantısı, 3. kat',14,600,T,'line-height: 1.35'),ft('şimdi',True),True),clipc(t('42 Rue de la Paix, 75002 Paris',14,600,T,'line-height: 1.35'),ft('14 dk')),clipc(art(140,100,'margin: -12px 0 0 -13px',PAL[2]),ft('Resim · 28 dk')),clipc(ic('web',18,A)+t('developer.apple.com',13.5,600,T,'margin-top: 8px; overflow-wrap: anywhere'),ft('1 sa')),clipc(t('git switch main',13,600),ft('2 sa'))]
def clp(q,cards,all_='Tümü',ask=False): return island('clip',col('height: 100%; gap: 14px',row('gap: 6px; height: 28px; flex: none',*[btn(n,'on' if n==all_ else 'soft') for n in ('Tümü','Metin','Bağlantı','Resim','Dosya')],ib('pin','Sabitlenenler',28,14,T,RA),SP,*([t('Sabitler kalır',12,500,S,'margin-right: 4px; white-space: nowrap'),btn('Temizlensin mi?','on')] if ask else [field('Ara',q,'','width: 150px; height: 28px',None),ib('trash','Temizle',26,14)])),row('gap: 10px; overflow: hidden; margin-right: -18px; align-items: flex-start',*cards)))
CLI=[('gecmis','Geçmiş, üzerinde durulan kart',clp('',CC)),('arama','Arama',clp('paris',[clipc(t('42 Rue de la <span style="color: '+A+'">Paris</span>, 75002',14,600,T,'line-height: 1.35'),ft('14 dk')),clipc(t('Uçak: <span style="color: '+A+'">Paris</span> 07:40, kapı B12',14,600,T,'line-height: 1.35'),ft('dün'))])),
 ('sil','Çöpe basınca sorar, üç saniye sonra vazgeçer',clp('',CC,ask=True)),
 ('bos','Boşken',empty('clip','Pano boş','Bir şey kopyalayın, burada kalsın. Parola yöneticilerinden gelenler kaydedilmez.'))]

# ---- Bildirimler
def nf(a,n,s,w,on=False): return row(f'gap: 11px; padding: 7px 10px; border-radius: 18px; flex: none; {"background: "+RA if on else ""}',ap(a,30),col('flex: 1; min-width: 0; gap: 1px',row('',t(n,13.5,600,T,EL),SP,t(w,11.5,500,S)),t(s,12.5,400,S,EL)),ib('bell','Bu uygulamayı sustur',24,13)+ib('x','Kapat',22,12) if on else '')
NTF=[('yeni','Yeni bildirimler',island('bell',cols([big('4',84,x='line-height: 0.95'),t('Bildirimler',15,600),SP,row('',btn('Tümünü temizle',icon='check'))],[nf('Takvim','Ürün planı','18 dakika sonra','şimdi'),nf('Mesajlar','Deniz','Birde yemek? Nehir kenarında yeni bir yer buldum.','2 dk',True),nf('Mesajlar','Tasarım ekibi','Yeni simgeler klasörde','15 dk'),nf('Posta','Fatura 0042','Aralık faturanız hazır','1 sa')],160,24))),
 ('izin','İzin gerekiyor',empty('bell','Bildirimlerinizi göremiyorum','Tam Disk Erişimi ister. Condu’ya Sistem Ayarları, Gizlilik ve Güvenlik’te izin verin; yalnızca okur.',btn('Sistem Ayarları’nı aç…','on'))),
 ('sessiz','Hepsi okundu',empty('bell','Ortalık sakin','Yeni bildirim yok.'))]

# ---- Hızlı Denetimler
def tg(i,n,s,on=False,out=False):
    badge=f'<span style="position: absolute; right: -3px; top: -3px; width: 19px; height: 19px; border-radius: 10px; background: #2A5563; color: {T}; display: flex; align-items: center; justify-content: center">{ic("up",11,T,2.4)}</span>' if out else ''
    return f'<button type="button" style="font: inherit; background: transparent; border: 0; padding: 0; color: {T}; display: flex; flex-direction: column; align-items: center; gap: 6px; width: 76px"><span style="position: relative; width: 50px; height: 50px; border-radius: 25px; background: {A if on else RA}; color: {ON if on else T}; display: flex; align-items: center; justify-content: center">{ic(i,21)}{badge}</span><span style="font-size: 12px; font-weight: 600; line-height: 1.2; white-space: nowrap; max-width: 78px; overflow: hidden; text-overflow: ellipsis">{n}</span><span style="font-size: 11px; color: {S}; line-height: 1.1; margin-top: -4px; min-height: 12px">{s}</span></button>'
def out(n,on=False): return row(f'height: 28px; padding: 0 12px; border-radius: 14px; {"background: "+RA if on else ""}',t(n,13,600 if on else 500,T,EL),SP,ic('check',14,A) if on else '')
def vol(v): return d(f'position: relative; height: 40px; border-radius: 20px; background: {RA}; overflow: hidden; flex: none',d(f'position: absolute; left: 0; top: 0; bottom: 0; width: {v}%; background: {A}'),d('position: absolute; left: 14px; top: 11px',ic('vol',18,ON)),d(f'position: absolute; right: 14px; top: 11px; font-size: 13.5px; font-weight: 700; color: {T}',f'%{v}'))
CTL=[('ana','Hepsi bir arada',island('ctl',row('gap: 30px; height: 100%; align-items: stretch',d('display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px 10px; width: 344px; align-content: space-between; flex: none',tg('wifi','Wi-Fi','Harbour',True),tg('bt','Bluetooth','Açık',True),tg('moon','Koyu mod','Kapalı'),tg('mic','Mikrofon','Açık',True),tg('sun','Night Shift','',out=True),tg('focus','Odak','',out=True),tg('screen','Ekran','',out=True),tg('batt','Pil','%64',out=True)),col('flex: 1; min-width: 0',vol(44),d('height: 12px'),t('Ses çıkışı',12,500,S,'margin-bottom: 4px'),out('MacBook Air Hoparlörleri',True),out('Kulaklık'),out('Studio Display'))))),
 ('wifi','Wi-Fi listesi',island('ctl',cols([row('margin-left: -7px',ib('left','Geri',28,16,T),big('Wi-Fi',26),SP,f'<button type="button" aria-label="Wi-Fi açık" style="width: 42px; height: 24px; border: 0; border-radius: 12px; background: {A}; padding: 2px; display: flex; justify-content: flex-end; flex: none"><span style="width: 20px; height: 20px; border-radius: 10px; background: {ON}"></span></button>'),SP,row('',btn('Wi-Fi ayarları'))],[hit(ic('wifi',18,A),'Harbour','Bağlı, güvenli',True),hit(ic('wifi',18,S),'Kafe, üst kat','Açık ağ'),hit(ic('wifi',18,S),'Harbour Ofis','Güvenli'),hit(ic('wifi',18,S),'Kütüphane','Güvenli'),hit(ic('wifi',18,S),'İskele 4','Güvenli')],168,26)))]

ROWS=[('muzik','1. Müzik',MUS),('ara','2. Ara',SEA),('yz','3. Yapay zekâ',AI_),('takvim','4. Takvim',CAL),('yapilacaklar','5. Yapılacaklar',TD),('notlar','6. Notlar',NOT),('ogeler','7. Pencere öğeleri',WID),('duvar','8. Duvar kâğıtları',WAL),('araclar','9. Araçlar',TOO),('raf','10. Dosya rafı',SHE),('gorev','11. Görev Yöneticisi',TSK),('sure','12. Ekran süresi',TIM),('pano','13. Pano',CLI),('bildirim','14. Bildirimler',NTF),('denetim','15. Hızlı Denetimler',CTL)]

# ---- Kapalı ada
def closed(l,r,v=None,ear=70,lab='',c=A,notch=True,w=None):
    w=w or NW+2*ear+24; h=35 if v is not None else 32
    s=f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="{shape(w,h,15)}" fill="{BG}"></path></svg>'
    nn=d(f'position: absolute; left: {(w-NW)/2}px; top: 0; width: {NW}px; height: 32px; border-radius: 0 0 9px 9px; background: #000') if notch else ''
    e=(w-24-(NW if notch else 0))/2
    return d(f'position: relative; width: {w}px; height: {h}px; color: {T}; flex: none',s,nn,row(f'position: absolute; left: 12px; top: 0; width: {e}px; height: 32px; justify-content: center; gap: 7px; padding: 0 8px; box-sizing: border-box',l),row(f'position: absolute; right: 12px; top: 0; width: {e}px; height: 32px; justify-content: center; gap: 7px; padding: 0 8px; box-sizing: border-box',r),edge(v,w,h,15,c,3) if v is not None else '')
BARS=row('gap: 3px; height: 14px; align-items: flex-end',*[d(f'width: 3px; height: {h}px; border-radius: 2px; background: {A}') for h in (9,14,11)])
CV=art(22,22,'border-radius: 6px')
def lab(s): return d(f'font-size: 14px; font-weight: 600; color: {T}; margin-top: 10px; text-align: center',s)
def board(items,cols_,w,h): 
    return desk(w,h,d(f'position: absolute; inset: 0; display: grid; grid-template-columns: repeat({cols_}, minmax(0, 1fr)); justify-items: center; row-gap: 34px; align-content: start',*[col('align-items: center',a,lab(b)) for a,b in items]))
def pop(icon,a,b,v=None,c=A):
    w,h=404,92
    return d(f'position: relative; width: {w}px; height: {h}px; color: {T}',f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="{shape(w,h,26)}" fill="{BG}"></path></svg>',d(f'position: absolute; left: {(w-NW)/2}px; top: 0; width: {NW}px; height: 32px; border-radius: 0 0 9px 9px; background: #000'),row('position: absolute; left: 28px; top: 38px; right: 24px; gap: 12px',d(f'width: 36px; height: 36px; border-radius: 18px; background: {c}; display: flex; align-items: center; justify-content: center; flex: none',ic(icon,18,ON)),col('flex: 1; min-width: 0',t(a,14.5,700,T,EL),t(b,12.5,400,S,EL)),btn('Katıl','on') if icon=='video' else ''),edge(v,w,h,26,c) if v is not None else '')
KAP=[(closed(t('7 Pzt',12,500,S),t('16:43',12.5,700)),'Boşta: gün ve saat'),(closed(t('7 Pzt',12,500,S),t('16:43',12.5,700)+d(f'width: 16px; height: 16px; border-radius: 8px; background: {W}; color: #2B1600; font-size: 10.5px; font-weight: 800; display: flex; align-items: center; justify-content: center','4')),'Okunmamış bildirim'),
 (closed(CV,BARS,28,44),'Şarkı çalıyor'),(closed(CV+t('Paper Boats',12,600,T,EL),t('The Lanterns',12,500,S,EL)+BARS,28,128),'Şarkı, adıyla'),
 (closed(ic('timer',17,A),t('15:30',12.5,700),38),'Zamanlayıcı'),(closed(ic('calendar',15,A),t('18 dk',12.5,700),70,38),'Etkinliğe bir saatten az kala'),
 (closed('','',28,0),'Menülere yer açarken: yalnızca çizgi'),(closed(CV+t('Paper Boats',12,600,T,EL),BARS,28,notch=False,w=268),'Çentiksiz ekranda')]
POP=[(closed(ic('vol',17,T),d('width: 64px',bar(62,A,5)),None,92),'Ses tuşu'),(closed(ic('caps',17,T),t('Caps Lock açık',12,600,T,'white-space: nowrap'),None,110),'Caps Lock'),
 (pop('calendar','Ürün planı','10 dk sonra · 14:20',83),'Etkinlik yaklaşıyor'),(pop('bell','Su iç','2 saatte bir · sıradaki 18:00'),'Yinelenen hatırlatıcı'),(pop('timer','Süre doldu','25 dakika bitti',100,W),'Zamanlayıcı bitti'),(pop('repeat','Dönüştürüldü','2 resim, asıllarının yanında'),'İş bitti')]
EX=[('kapali','Kapalı ada, sekiz hali',board(KAP,2,1000,400),1000,400),('acilir','Kendiliğinden açılanlar',board(POP,2,1000,440),1000,440)]
hov=island('music',col('height: 100%; align-items: center; justify-content: center; gap: 4px',big('Hepsi tek tıkla',30),t('Simgeler yer değiştirmez. Üzerinde durunca adı çıkar.',13.5,400,S),t('Turuncu nokta: orada yeni bir şey var.',13.5,400,S)),hover='clip',badge=('bell','calendar'))
nn=island('calendar',CAL[0][2].split(f'top: 42px; width: 600px; height: {IH-58}px">',1)[1].rsplit('<svg',1)[0].rsplit('</div>',1)[0],70,notch=False)
CUR='<svg width="17" height="22" viewBox="0 0 17 22" aria-hidden="true" style="position: absolute; left: 62%; top: 60%; z-index: 5; pointer-events: none"><path d="M1 1V17L5.200 13.300 8 20 11 18.700 8.200 12.200H14Z" fill="#fff" stroke="#000" stroke-width="1.300" stroke-linejoin="round"></path></svg>'
def named(isl,label,says,side='mid'):
    # The button called `label`, with the pointer on it and its name below.
    i=isl.index(f'aria-label="{label}"'); a=isl.rindex('<button',0,i); b=isl.index('</button>',i)+9
    lit=isl[a:b].replace('background: transparent','background: '+HA).replace('background: '+RA,'background: rgba(255,255,255,0.18)').replace(f'color: {S}',f'color: {T}')
    at={'mid':'left: 50%; transform: translateX(-50%)','right':'right: -4px','left':'left: -4px'}[side]
    return isl[:a]+d('position: relative; flex: none',lit,CUR,d(f'position: absolute; top: calc(100% + 12px); {at}; z-index: 4',tipc(says)))+isl[b:]
def crop(isl,x,y,w=440,h=112): return d(f'position: relative; width: {w}px; height: {h}px; border-radius: 20px; overflow: hidden; background: {BG}',d(f'position: absolute; left: {-x}px; top: {-y}px',isl))
NAMES=[(named(WAL[0][2],'Her gün yeni bir duvar kâğıdı','Her gün yeni resim','right'),220,33,'Duvar kâğıtları'),(named(NTF[0][2],'Bu uygulamayı sustur','Bu uygulamayı sustur'),220,60,'Bildirimler'),
 (named(CAL[0][2],'Takvimleriniz','Takvim bağla'),220,33,'Takvim'),(named(CLI[0][2],'Sabitlenenler','Sabitlenenler'),130,33,'Pano, iğne'),
 (named(CLI[0][2],'Temizle','Geçmişi temizle','right'),220,33,'Pano, çöp'),(named(WID[0][2],'Yedek çıkar','Diski çıkar'),190,60,'Pencere öğeleri'),
 (named(TOO[0][2],'Klasörü aç','Ekran görüntüleri klasörü'),20,33,'Araçlar')]
ADL=desk(1000,620,d('position: absolute; left: 0; right: 0; top: 34px; display: grid; grid-template-columns: repeat(2, 440px); justify-content: center; column-gap: 40px; row-gap: 26px',*[col('align-items: center',crop(a,x,y,h=104),lab(n)) for a,x,y,n in NAMES],
 col('align-items: center; justify-content: center; height: 104px; text-align: center; gap: 4px',big('Yarım saniye durunca',22),t('Hemen değil: fare geçerken bir şey yanıp sönmez.<br>×, +, oklar ve oynat düğmesinin adı çıkmaz.',13,500,T))))
EX.append(('adlar','Yalnızca simge olan yedi düğmenin adı',ADL,1000,620))
arah=island('music',col('height: 100%; align-items: center; justify-content: center; gap: 4px',big('Ara ve kısayolu',30),t('Kısayolu olan tek sekme Ara. Ayarlarda değişince burada da değişir.',13.5,400,S)),hover='search',key='⌥Space')
EX2=[('sekmeler','Sekme sırası',frame(hov),FW,FH),('ara-adi','Ara: adı ve kısayolu',frame(arah),FW,FH),('centiksiz','Çentiksiz ekranda',frame(nn),FW,FH)]
# After an update: a popup, once, and the page in Settings it leads to, as both were in 0.3.0; today's Settings are in settings.py.
PAGES=[('ctl','Genel'),('wall','Görünüş'),('widgets','Sekmeler'),('bell','Açılır pencereler'),('music','Müzik'),('ai','Yapay zekâ'),('calendar','Takvim'),('clip','Pano'),('search','Ara'),('tools','Araçlar'),('sun','Pencere öğeleri'),('bell','Bildirimler'),('focus','İzinler'),('plus','Yenilikler'),('file','Veriler ve hakkında')]
NEWS=[('Her sekmede yeni görünüm','En önemli bilgi solda büyük durur. Renkleri Görünüş sayfasından seçebilirsiniz.'),
 ('Bütün sekmeler en üstte, tek sırada','Hepsi tek tık. İmleç birinin üzerinde durunca adını söyler.'),
 ('Adanın alt kenarı ne kadar kaldığını gösterir','Şarkının, zamanlayıcının ya da etkinlikten önceki son bir saatin.'),
 ('Sıradaki etkinliğe geri sayım','Etkinlikten önceki son bir saatte kapalı ada dakikaları gösterir.'),
 ('Condu silmeden önce bir kez daha sorar','Bir notu silerken ve pano geçmişinin tamamını temizlerken.'),
 ('Pile daha nazik','Ekran uyurken Condu neredeyse hiç çalışmaz.')]
def settings(on,title,rows,foot):
    ink,sub,line,blue='#1D1D1F','#6E6E73','#E3E3E6','#0A6CFF'
    side=col('width: 190px; background: #EFEFF1; padding: 40px 10px 10px; box-sizing: border-box; gap: 2px; flex: none',*[row(f'height: 28px; border-radius: 7px; padding: 0 10px; gap: 9px; background: {blue if n==on else "transparent"}',ic(i,15,'#fff' if n==on else blue),t(n,13,500 if n==on else 400,'#fff' if n==on else ink,EL)) for i,n in PAGES])
    def r(a,b,right=''): return row(f'gap: 12px; padding: 9px 0; border-bottom: 1px solid {line}',col('flex: 1; min-width: 0; gap: 1px',t(a,13,500,ink),t(b,11.5,400,sub)),right)
    push=f'<button type="button" style="font: inherit; font-size: 12.5px; height: 24px; padding: 0 12px; border: 0; border-radius: 6px; background: #E9E9EB; color: {ink}">Aç</button>'
    dots=row('position: absolute; left: 14px; top: 13px; gap: 8px',*[d(f'width: 12px; height: 12px; border-radius: 6px; background: {c}') for c in ('#FF5F57','#FEBC2E','#28C840')])
    return row('position: relative; width: 720px; height: 520px; border-radius: 12px; overflow: hidden; background: #fff; align-items: stretch; box-shadow: 0 18px 50px rgba(0,0,0,0.4)',side,col('flex: 1; padding: 30px 24px 0',t(title,20,650,ink,'margin-bottom: 8px'),*[r(a,b) for a,b in rows],r(*foot,push)),dots)
EX3=[('yeni-bildirim','Güncellemeden sonra, bir kez',desk(560,260,d('position: absolute; left: 0; right: 0; top: 0; display: flex; justify-content: center',pop('ai','Condu 0.3.0 yüklendi','Yenilikleri görmek için tıklayın'))+d('position: absolute; left: 0; right: 0; top: 128px; text-align: center',t('Tıklanmazsa gider, bir daha çıkmaz.',14,600),t('İlk kez kuran görmez.',13,400,T,'margin-top: 4px'))),560,260),
 ('yenilikler','Ayarlar: Yenilikler (0.3.0)',desk(840,620,d('position: absolute; left: 60px; top: 50px',settings('Yenilikler','Condu 0.3.0 sürümündeki yenilikler',NEWS,('Bütün değişiklikler','GitHub’da, İngilizce.')))),840,620)]
