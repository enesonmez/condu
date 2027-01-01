# The two moments when Condu itself has something to say, for 0.4.0: the first start, and a newer Condu. Both alike: a popup with
# one sentence, and a page in the open island that belongs to no tab, with the big words and a lime button. `FIRST` and `UPDATE` are the frames.
from kit import *; import screens as s, settings as st
def signs(ids,active=None):
    # As TabRow places them: half at each end, 34 points at the most.
    half=max(1,len(ids)//2); out=''
    for part,right in ((ids[:half],False),(ids[half:],True)):
        w=min(34,212/max(1,len(part))); x0=638-w*len(part) if right else 22
        for i,k in enumerate(part): out+=d(f'position: absolute; left: {x0+i*w:.1f}px; top: 4px; width: {w:.1f}px; display: flex; justify-content: center',ib(k,dict(TABS)[k],24,15,ON if k==active else S,A if k==active else 'transparent',f'width: {min(w-1,34):.1f}px; border-radius: 12px'))
    return out
ALL=[k for k,_ in TABS]
def page(body,ids=ALL,active=None):
    return d(f'position: relative; width: {IW}px; height: {IH}px; color: {T}',f'<svg width="{IW}" height="{IH}" viewBox="0 0 {IW} {IH}" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="{shape(IW,IH)}" fill="{BG}"></path></svg>',signs(ids,active),
      d(f'position: absolute; left: {(IW-NW)/2:.0f}px; top: 0; width: {NW}px; height: {NH}px; background: #000; border-radius: 0 0 9px 9px'),d(f'position: absolute; left: 30px; top: 42px; width: 600px; height: {IH-58}px',body))
def said(isl,says): return desk(FW,FH,d('position: absolute; left: 40px; top: 0',isl)+d('position: absolute; left: 0; right: 0; top: 276px; text-align: center',t(says,13.5,600)))
def popped(p,a,b): return desk(560,FH,d('position: absolute; left: 0; right: 0; top: 0; display: flex; justify-content: center',p)+d('position: absolute; left: 0; right: 0; top: 140px; text-align: center',t(a,14,600),t(b,13,400,T,'margin-top: 4px')))

# ---- The first start. Every tab is on, so that nobody misses one; PICK is what somebody keeps who switched four off.
PICK=[k for k in ALL if k not in ('ai','wall','task','time')]
def key(x): return d(f'height: 22px; padding: 0 8px; border-radius: 7px; background: {HA}; display: flex; align-items: center',t(x,12,700))
def choose(kept=ALL):
    def one(k,n):
        on=k in kept
        return f'<button type="button" role="switch" aria-checked="{str(on).lower()}" style="font: inherit; height: 30px; padding: 0 9px; border: 0; border-radius: 15px; background: {HA if on else "transparent"}; box-shadow: {"none" if on else "inset 0 0 0 1px rgba(255,255,255,0.10)"}; display: flex; align-items: center; gap: 5px; min-width: 0">{ic(k,15,A if on else S)}{t(n,11.5,600 if on else 500,T if on else S,EL+"flex: 1; text-align: left")}{ic("check",11,A,3) if on else ""}</button>'
    return page(col('height: 100%; gap: 11px',row('gap: 8px',col('flex: 1; gap: 2px',big('Hangi sekmeler dursun?',24),t('Kapatmak istediğinize tıklayın.',12.5,400,S)),t('Her yerden aramak için',12.5,500,S),key('⌥ Space')),
      d('display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px',*[one(k,n) for k,n in TABS],btn('Tamam','on',x='height: 30px; border-radius: 15px'))),kept)
def inside(isl): return isl.split(f'top: 42px; width: 600px; height: {IH-58}px">',1)[1][:-len('</div></div>')]
FIRST=[('ilk-burada','İlk açılış: tek mesaj',popped(s.pop('ai','Condu burada','Açmak için imleci buraya getirin'),'Bir dakika durur. Kaçıran bir şey kaybetmez:','imleç adaya ne zaman gelirse sekme seçimi o zaman açılır.'),560),
 ('ilk-sekmeler','İmleç gelince: sekme seçimi, hepsi açık',said(choose(),'Tamam denmeden imleç giderse ada yine bu sayfayla açılır.'),FW),
 ('ilk-secince','Dördü kapatılınca',said(choose(PICK),'Üstteki sıra da değişir. Kapatılanlar yarıda bırakılsa da unutulmaz.'),FW),
 ('ilk-bitti','Tamam’dan sonra',said(page(inside(s.MUS[3][2]),PICK,'music'),'Kapatılan sekmeler Ayarlar, Sekmeler’den geri gelir.'),FW)]

# ---- A newer Condu. What it brings is made up here: 0.5.0 isn't there yet.
BRINGS=[('Condu bugün ne yaptı','Bağlandığı her adres, tek sayfada.'),('Müzik uzun menülerin yanında kalır','Yer hangi yandaysa ada oraya uzanır.'),('Küçük düzeltmeler','Hepsi bütün değişikliklerde.')]
def newer(state='out'):
    main,says,c={'out':(btn('Yükle ve yeniden başlat','on'),'Ayarlarınız ve verileriniz kalır.',S),'busy':(btn('Yükleniyor…','soft',x=f'color: {S}'),'Condu birazdan yeniden açılır.',S),'bad':(btn('Yeniden dene','on'),'Yüklenemedi. Hiçbir şey değişmedi.',W)}[state]
    return page(row('height: 100%; gap: 24px; align-items: stretch',col('width: 220px; flex: none; justify-content: space-between; padding: 6px 0 4px; box-sizing: border-box',col('gap: 4px',big('Condu 0.5.0',32),t('Sizdeki 0.4.0',13.5,500,S)),col('gap: 8px; align-items: flex-start',t(says,12.5,500,c),main)),
      col(f'flex: 1; min-width: 0; border-radius: 20px; background: {RA}; padding: 14px 18px 8px; box-sizing: border-box; justify-content: space-between',*[col('gap: 1px',t(a,13.5,600),t(b,12.5,400,S)) for a,b in BRINGS],row('justify-content: flex-end; margin-right: -10px',btn('Bütün değişiklikler','bare','up',x='height: 24px')))))
def general():
    c=st.c; news=d('display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px 20px; padding: 12px 14px 13px',*[col('gap: 1px',st.tx(a,12.5,600),st.tx(b,11.5,400,'sub')) for a,b in BRINGS])
    return st.win('Genel','Genel',st.box('Güncellemeler',st.r('Condu 0.5.0 çıktı','Sizdeki 0.4.0.',st.push('Yükle ve yeniden başlat',True)),news,st.r('Her gün kendisi baksın','Yenisi yalnızca siz söyleyince yüklenir.',st.sw())),
      st.box('Condu',st.r('Dil','',st.pick('Mac ile aynı')),st.r('Oturum açınca başlat','',st.sw(False)),st.r('Menü çubuğu simgesini göster','Simge yokken Ayarlar’a ulaşmak için Condu’yu Uygulamalar’dan yeniden açın.',st.sw())),st.box('Birden çok ekranda',st.r('Ada nerede dursun','',st.pick('İmlecin olduğu ekran'))))
UPDATE=[('yeni-cikti','Yenisi çıkınca',popped(s.pop('drop','Condu 0.5.0 çıktı','Neler getirdiğini görmek için tıklayın'),'Her sürüm için bir kez söylenir.','Yalnızca “Her gün kendisi baksın” açıkken ya da siz baktırınca.'),560,FH),
 ('yeni-neler','Tıklayınca: neler getiriyor',said(newer(),'Üç satırı geçmez. Yüklemek istemeyen imleci çeker.'),FW,FH),('yeni-yukleniyor','Yüklenirken',said(newer('busy'),'Bitince “Condu 0.5.0 yüklendi” der.'),FW,FH),('yeni-olmadi','Yüklenemezse',said(newer('bad'),'Eski Condu çalışmaya devam eder.'),FW,FH),
 ('yeni-ayarlar','Ayarlar, Genel: aynı satırlar',st.shown(st.L,general),st.FS,st.FT)]
