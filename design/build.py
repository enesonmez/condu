# Writes the frames of the design canvas and a page with all of them, to look at in a browser, into build/design.
# Run with `make design`. How the canvas is brought up to date: .claude/rules/design.md.
import json,os,re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')); os.makedirs('build/design',exist_ok=True); os.chdir('build/design')
from kit import *; from kit import _n; import screens as s
P='project/'; os.makedirs(P,exist_ok=True)
for f in os.listdir(P): os.remove(P+f)
boards={};order=[];notes={};prev=[]
def add(name,title,inner,x,y,w,h,**k):
    # Every frame its own ids, however they are put on one page.
    inner=re.sub(r'(id="|url\(#)([el]\d+[a-z]?)(?=[")])',lambda m:m[1]+name+'-'+m[2],inner)
    f=name+'.dc.html'; logic=k.pop('logic',None)
    open(P+f,'w').write(doc(title,inner,w,h,logic)); boards[f]=dict(x=x,y=y,w=w,h=h,title=title,**k); order.append(f); prev.append((title,inner,w,h))
def head(id,text,x,y,mw): notes[id]=dict(x=x,y=y,text=text,kind='title1',maxW=mw)
# The live island: every tab's first state.
bodies=''
rest_div=lambda x: x.rsplit('</div>',1)[0]
keep=[]
for i,(rid,rt,st) in enumerate(s.ROWS):
    isl=st[0][2]
    a=isl.index('<div style="position: absolute; left: 22.0px'); 
    # Everything but the row of tabs and the notch: the shape and what lies under them, then the body and the edge.
    first=isl[:a]; rest=isl[isl.index('<div style="position: absolute; left: 30px; top: 42px'):]
    keep.append((first,rest))
    if rid=='takvim':
        # In the live island the calendar button leads to the calendars and "Bitti" back.
        rest=rest.replace('aria-label="Takvimleriniz"','aria-label="Takvimleriniz" onClick="{{ manage }}"',1)
        m=st[2][2]; b='<div style="position: absolute; left: 30px; top: 42px'
        mrest=m[m.index(b):]; k=mrest.rindex('<button',0,mrest.index('Bitti</button>')); mrest=mrest[:k]+'<button onClick="{{ day }}"'+mrest[k+7:]
        rest='<sc-if value="{{ calDay }}" hint-placeholder-val="{{ true }}">'+rest_div(rest)+'</sc-if><sc-if value="{{ calList }}" hint-placeholder-val="{{ false }}">'+rest_div(mrest)+'</sc-if></div>'
    bodies+=f'<sc-if value="{{{{ on{i} }}}}" hint-placeholder-val="{{{{ {"true" if i==0 else "false"} }}}}">{first}{rest}</sc-if>'
tips=''.join(f'<sc-if value="{{{{ tip{i} }}}}" hint-placeholder-val="{{{{ false }}}}">'+d(f'position: absolute; left: {(22+(i+.5)*212/7 if i<7 else 426+(i-7+.5)*212/8)-70:.0f}px; top: 33px; width: 140px; display: flex; justify-content: center; z-index: 3; pointer-events: none',d(f'height: 22px; border-radius: 11px; background: {T}; color: {ON}; font-size: 11.5px; font-weight: 700; padding: 0 10px; display: flex; align-items: center; white-space: nowrap',n))+'</sc-if>' for i,(k,n) in enumerate(TABS))
live=d(f'position: relative; width: {IW}px; height: {IH}px; color: {T}',bodies,d(f'position: absolute; left: 0; top: 0; width: {IW}px; height: 32px; z-index: 2',strip('music',True)),d(f'position: absolute; left: 240px; top: 0; width: 180px; height: 32px; background: #000; border-radius: 0 0 9px 9px; z-index: 2'),tips)
logic='''class Component extends DCLogic {
state = { tab: 0, over: -1, cals: false };
renderVals() {
const v = { out: () => this.setState({ over: -1 }), manage: () => this.setState({ cals: true }), day: () => this.setState({ cals: false }), calDay: !this.state.cals, calList: this.state.cals };
for (let i = 0; i < 15; i++) {
v['on' + i] = this.state.tab === i;
v['go' + i] = () => this.setState({ tab: i, over: -1, cals: false });
v['over' + i] = () => this.setState({ over: i });
v['tip' + i] = this.state.over === i && this.state.tab !== i;
v['bg' + i] = this.state.tab === i ? '%s' : (this.state.over === i ? '%s' : 'transparent');
v['fg' + i] = this.state.tab === i ? '%s' : (this.state.over === i ? '%s' : '%s');
}
return v;
}
}'''%(A,'rgba(255,255,255,0.14)',ON,T,S)
add('Main','Canlı ada: sekmelere tıklayın',desk(900,400,d('position: absolute; left: 120px; top: 0',live)),0,0,900,400,is_interactive=True,logic=logic)
x=980
for n,tt,inner,w,h in s.EX2: add(n,tt,inner,x,0,w,h); x+=w+80
head('h0','Ada',0,-260,2500)
# The colour, the icon, and the light theme's own accent.
def light(h):
    for x,y in ((A,'#55730A'),(ON,'#FFFFFF'),(BG,'#F0F4EF'),('#143036','#E6ECE6'),('rgba(20,48,54,','rgba(230,236,230,'),(T,'#13201F'),(S,'#48605E'),(W,'#A8501A'),(RA,'rgba(12,34,34,0.08)'),(HA,'rgba(12,34,34,0.14)'),('rgba(255,255,255,0.17)','rgba(12,34,34,0.18)'),('rgba(169,202,209,0.78)','rgba(72,96,94,0.85)')): h=h.replace(x,y)
    return h
def logo(z):
    _n[0]+=1; k=f'l{_n[0]}'
    rim_='M13 33.6Q13 56 35.4 56H64.6Q87 56 87 33.6'
    return f'<svg width="{z}" height="{z}" viewBox="0 0 100 100" fill="none" role="img" aria-label="Condu simgesi" style="display: block; flex: none"><defs><clipPath id="{k}"><rect width="100" height="100" rx="22.5"></rect></clipPath><linearGradient id="{k}g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0A2B33"></stop><stop offset="0.6" stop-color="#145C64"></stop><stop offset="1" stop-color="#187078"></stop></linearGradient></defs><g clip-path="url(#{k})"><rect width="100" height="100" fill="url(#{k}g)"></rect><path d="M8 0Q13 0 13 5V33.6Q13 56 35.4 56H64.6Q87 56 87 33.6V5Q87 0 92 0Z" fill="#050505"></path><path d="{rim_}" stroke="#4D8F96" stroke-width="5.2" stroke-linecap="round"></path><path d="{rim_}" stroke="{A}" stroke-width="5.2" stroke-linecap="round" stroke-dasharray="65 400"></path><circle cx="32.3" cy="25.8" r="6.7" fill="{A}"></circle><rect x="54.4" y="15.7" width="4.9" height="20.2" rx="2.45" fill="{A}"></rect><rect x="63.7" y="8.4" width="4.9" height="34.7" rx="2.45" fill="{A}"></rect><rect x="73" y="13.5" width="4.9" height="24.6" rx="2.45" fill="{A}"></rect></g></svg>'
def sw(c,n,h,fg): return col(f'width: 150px; height: 84px; border-radius: 20px; background: {c}; padding: 14px 16px; box-sizing: border-box; justify-content: flex-end',t(n,13.5,700,fg),t(h,12,500,fg))
brandb=d(f"width: 1000px; height: 400px; background: #F0F4EF; box-sizing: border-box; padding: 50px; display: flex; gap: 60px; align-items: center; font-family: -apple-system,'SF Pro Text',Inter,sans-serif",logo(300),
  col('gap: 34px; flex: 1',row('gap: 26px; align-items: flex-end',*[logo(z) for z in (128,64,32,16)]),row('gap: 12px; flex-wrap: wrap',sw(A,'Limon','#D3F24B',ON),sw(BG,'Petrol','#0E262B',T),sw(W,'Uyarı','#FFA45E','#2B1200'))))
add('logo','Logo B ve renkler',brandb,3560,0,1000,400)
for i,(n,tt,isl) in enumerate((('acik-muzik','Açık temada koyu limon: Müzik',s.MUS[0][2]),('acik-takvim','Açık temada koyu limon: Takvim',s.CAL[0][2]))): add(n,tt,frame(light(isl)),4640+i*820,0,FW,FH)
head('h_renk','Renk ve logo',3560,-260,2640)
y=400+380
head('hk','Kapalıyken, ve düğme adları',0,y-260,3160); x=0
for n,tt,inner,w,h in s.EX: add(n,tt,inner,x,y,w,h); x+=w+80
head('h_yeni','Güncellemeden sonra',x+80,y-260,1480); x+=80
for n,tt,inner,w,h in s.EX3: add(n,tt,inner,x,y,w,h); x+=w+80
y0=y+440+400
for k,(rid,rt,st) in enumerate(s.ROWS):
    c,r=(0,k) if k<8 else (1,k-8); ox=c*3560; oy=y0+r*700
    head('h_'+rid,rt,ox,oy-260,max(1,len(st))*820-80)
    for j,(n,tt,isl) in enumerate(st): add(f'{rid}-{n}',tt,frame(isl),ox+j*820,oy,FW,FH)
json.dump({'v':3,'createdOnFiles':{'v':1,'at':'2026-12-30T17:59:31Z'},'title':'Condu yeni tasarım','launch':{'view':'canvas'},'pages':[],'boards':boards,'order':order,'notes':notes,'designSystems':[]},open(P+'canvas.json','w'),ensure_ascii=False,indent=1)
# A plain page of all of them, to look at here.
h=HEAD+'<body style="margin:0;background:#1b1b1b;display:flex;flex-wrap:wrap;gap:14px;padding:14px;width:1530px">'
for i,(tt,inner,w,hh) in enumerate(prev):
    if i==0: inner=re.sub(r'<sc-if value="\{\{ (on(?!0 )\d+|tip\d+) \}\}".*?</sc-if>','',inner,flags=re.S)
    h+=f'<div id="b{i}" style="width:{w}px;height:{hh}px;outline:1px solid #555">{inner}</div>'
open('preview.html','w').write('<!doctype html><meta charset="utf-8">'+h)
print(len(order),'boards',sum(os.path.getsize(P+f) for f in os.listdir(P))//1024,'KB')
