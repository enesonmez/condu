# What every drawing of Condu's look is made of: its colours, its icons, the small parts (a button, a bar, a field) and the
# island itself, as HTML with the look written on each element, which is what the design canvas reads.
import html,re,os
T='#F2FBFC';S='#A9CAD1';A='#D3F24B';ON='#1C2500';W='#FFA45E';R='#FF7D8A';BG='#0E262B';RA='rgba(255,255,255,0.08)';HA='rgba(255,255,255,0.12)'
RND="ui-rounded,'SF Pro Rounded',Nunito,sans-serif"
I={
'music':'M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM21 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z','search':'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16zM21 21l-4.3-4.3',
'ai':'M12 3l1.9 5.6a2 2 0 0 0 1.3 1.3L21 12l-5.8 2.1a2 2 0 0 0-1.3 1.3L12 21l-1.9-5.6a2 2 0 0 0-1.3-1.3L3 12l5.8-2.1a2 2 0 0 0 1.3-1.3z','calendar':'M8 2v4M16 2v4M3 10h18M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z',
'todo':'M22 11.1V12a10 10 0 1 1-5.9-9.1M22 4L12 14l-3-3','notes':'M12 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7M18.4 2.6a2 2 0 0 1 3 3L12 15l-4 1 1-4z',
'widgets':'M4 3h5a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM15 3h5a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1h-5a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM15 14h5a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1h-5a1 1 0 0 1-1-1v-5a1 1 0 0 1 1-1zM4 14h5a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1v-5a1 1 0 0 1 1-1z',
'wall':'M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 11a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM21 15l-3.1-3.1a2 2 0 0 0-2.8 0L6 21','tools':'M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.8-3.8a6 6 0 0 1-7.9 7.9l-6.9 6.9a2.1 2.1 0 0 1-3-3l6.9-6.9a6 6 0 0 1 7.9-7.9z',
'shelf':'M22 12h-6l-2 3h-4l-2-3H2M5.5 5.1L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.8 4H7.2a2 2 0 0 0-1.7 1.1z','task':'M22 12h-4l-3 9L9 3l-3 9H2','time':'M5 22h14M5 2h14M17 22v-4.2a2 2 0 0 0-.6-1.4L12 12l-4.4 4.4a2 2 0 0 0-.6 1.4V22M7 2v4.2a2 2 0 0 0 .6 1.4L12 12l4.4-4.4a2 2 0 0 0 .6-1.4V2',
'clip':'M9 2h6a1 1 0 0 1 1 1v2a1 1 0 0 1-1 1H9a1 1 0 0 1-1-1V3a1 1 0 0 1 1-1zM16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2','bell':'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a2 2 0 0 0 3.4 0','ctl':'M4 7h10M18 7h2M4 17h2M10 17h10M16 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM8 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z',
'plus':'M12 5v14M5 12h14','calplus':'M8 2v4M16 2v4M3 10h18M21 13V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h8M18 15v6M15 18h6','x':'M18 6L6 18M6 6l12 12','left':'M15 18l-6-6 6-6','right':'M9 18l6-6-6-6','up':'M7 17L17 7M8 7h9v9','check':'M20 6L9 17l-5-5','lock':'M6 11h12a1 1 0 0 1 1 1v8a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-8a1 1 0 0 1 1-1zM8 11V7a4 4 0 0 1 8 0v4',
'pin':'M12 17v5M9 10.8a2 2 0 0 1-1.1 1.8l-1.8.9A2 2 0 0 0 5 15.2V17h14v-1.8a2 2 0 0 0-1.1-1.7l-1.8-.9A2 2 0 0 1 15 10.800V6h1a2 2 0 0 0 0-4H8a2 2 0 0 0 0 4h1z','wifi':'M5 12.600a10 10 0 0 1 14 0M8.500 16.100a5 5 0 0 1 7 0M2 8.800a15 15 0 0 1 20 0M12 20h.01','bt':'M7 7l10 10-5 5V2l5 5L7 17','moon':'M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z','mic':'M12 2a3 3 0 0 1 3 3v7a3 3 0 0 1-6 0V5a3 3 0 0 1 3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v3',
'sun':'M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2v2M12 20v2M4.900 4.900l1.400 1.400M17.700 17.700l1.400 1.400M2 12h2M20 12h2M6.300 17.700l-1.400 1.400M19.100 4.900l-1.400 1.400','focus':'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7a5 5 0 1 0 5 5 4 4 0 0 1-5-5z','screen':'M4 3h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM8 21h8M12 17v4','batt':'M4 7h12a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2zM22 11v2M6 10v4M9 10v4M12 10v4',
'vol':'M11 5L6 9H2v6h4l5 4zM15.500 8.500a5 5 0 0 1 0 7M19 5a10 10 0 0 1 0 14','area':'M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3','timer':'M10 2h4M12 14l3-3M12 22a8 8 0 1 0 0-16 8 8 0 0 0 0 16z','drop':'M12 3v12M7 10l5 5 5-5M5 21h14','air':'M12 17l5 5H7zM5 17a9 9 0 1 1 14 0M8.500 14a5 5 0 1 1 7 0','daily':'M3 12a9 9 0 1 0 9-9 9.700 9.700 0 0 0-6.700 2.700L3 8M3 3v5h5M12 7v5l4 2','repeat':'M17 2l4 4-4 4M3 11v-1a4 4 0 0 1 4-4h14M7 22l-4-4 4-4M21 13v1a4 4 0 0 1-4 4H3',
'trash':'M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2','folder':'M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-8l-2-3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z','file':'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8zM14 2v6h6','web':'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM2 12h20M12 2a15 15 0 0 1 0 20 15 15 0 0 1 0-20z','caps':'M12 3l8 9h-4v4H8v-4H4zM8 20h8','video':'M15 10l6-4v12l-6-4zM4 6h9a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z','eject':'M12 5l8 9H4zM4 19h16','edit':'M12 20h9M16.500 3.500a2.100 2.100 0 0 1 3 3L7 19l-4 1 1-4z','gear':'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2',
}
def ic(n,s=16,c='currentColor',w=2): return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="flex: none; display: block"><path d="{I[n]}"></path></svg>'
SOL={'play':'M7 4l14 8-14 8z','pause':'M6 4h4v16H6zM14 4h4v16h-4z','prev':'M20 5v14l-9-7zM11 5v14l-9-7z','next':'M4 5l9 7-9 7zM13 5l9 7-9 7z'}
def so(n,s=18,c=T): return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="{c}" aria-hidden="true" style="flex: none; display: block"><path d="{SOL[n]}"></path></svg>'
def d(css,*k): return f'<div style="{css}">'+''.join(k)+'</div>'
def row(css,*k): return d('display: flex; align-items: center; '+css,*k)
def col(css,*k): return d('display: flex; flex-direction: column; '+css,*k)
def t(s,z=13,w=400,c=T,x=''): return f'<div style="font-size: {z}px; font-weight: {w}; color: {c}; line-height: 1.3; {x}">{s}</div>'
EL='white-space: nowrap; overflow: hidden; text-overflow: ellipsis; '
def big(s,z=32,c=T,x=''): return f'<div style="font-family: {RND}; font-size: {z}px; font-weight: 800; color: {c}; line-height: 1.08; letter-spacing: -0.01em; {x}">{s}</div>'
def btn(s,kind='soft',icon=None,x='',z=12.5):
    bg,fg={'soft':(RA,T),'on':(A,ON),'bare':('transparent',S),'red':(R,'#2B0603')}[kind]
    return f'<button type="button" style="font: inherit; font-size: {z}px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px; height: 28px; padding: 0 13px; border: 0; border-radius: 14px; background: {bg}; color: {fg}; white-space: nowrap; {x}">{ic(icon,14) if icon else ""}{s}</button>'
def ib(icon,label,s=26,z=14,c=S,bg='transparent',x='',solid=False):
    return f'<button type="button" aria-label="{label}" style="width: {s}px; height: {s}px; padding: 0; border: 0; border-radius: {s/2}px; background: {bg}; color: {c}; display: flex; align-items: center; justify-content: center; flex: none; {x}">{so(icon,z,c) if solid else ic(icon,z)}</button>'
def field(ph,val='',right='',x='',icon=None):
    v=t(val,13.5,500,T,EL)+d(f'width: 1.5px; height: 16px; background: {A}; margin-left: -6px; flex: none') if val else t(ph,13.5,400,S,EL)
    return row(f'height: 32px; border-radius: 16px; background: {RA}; padding: 0 6px 0 14px; gap: 8px; box-sizing: border-box; {x}',ic(icon,14,S) if icon else '',v,d('flex: 1'),right)
def chip(s,c=S,bg=RA,icon=None): return row(f'height: 20px; border-radius: 10px; background: {bg}; padding: 0 9px; gap: 4px; flex: none',ic(icon,11,c) if icon else '',t(s,11,600,c,'white-space: nowrap'))
def bar(v,c=A,h=4,x=''): return d(f'height: {h}px; border-radius: {h/2}px; background: {HA}; overflow: hidden; {x}',d(f'width: {v}%; height: 100%; border-radius: {h/2}px; background: {c}'))
TABS=[('music','Müzik'),('search','Ara'),('ai','Yapay zekâ'),('calendar','Takvim'),('todo','Yapılacaklar'),('notes','Notlar'),('widgets','Pencere öğeleri'),('wall','Duvar kâğıtları'),('tools','Araçlar'),('shelf','Dosya rafı'),('task','Görev Yöneticisi'),('time','Ekran süresi'),('clip','Pano'),('bell','Bildirimler'),('ctl','Hızlı Denetimler')]
IW,IH,NW,NH=660,258,180,32
def strip(active,live=False,hover=None,badge=(),w=IW,notch=True):
    out=''
    def cell(i,x,cw):
        k,n=TABS[i]; on=k==active
        ev=f' onClick="{{{{ go{i} }}}}" onMouseEnter="{{{{ over{i} }}}}" onMouseLeave="{{{{ out }}}}"' if live else ''
        st=f'background: {{{{ bg{i} }}}}; color: {{{{ fg{i} }}}}' if live else (f'background: {A}; color: {ON}' if on else f'background: {RA if k==hover else "transparent"}; color: {T if k==hover else S}')
        dot=d(f'position: absolute; right: {max(1,cw/2-11):.0f}px; top: 5px; width: 7px; height: 7px; border-radius: 4px; background: {W}; pointer-events: none') if k in badge else ''
        return d(f'position: absolute; left: {x:.1f}px; top: 0; width: {cw:.1f}px; height: 32px; display: flex; align-items: center; justify-content: center',
          f'<button type="button" aria-label="{n}"{ev} style="width: {min(cw-1,34):.1f}px; height: 24px; padding: 0; border: 0; border-radius: 12px; {st}; display: flex; align-items: center; justify-content: center">{ic(k,15)}</button>',dot)
    if notch:
        e=(w-NW)/2; a=e-12-10-6
        for i in range(7): out+=cell(i,22+i*a/7,a/7)
        for i in range(8): out+=cell(7+i,e+NW+6+i*a/8,a/8)
    else:
        c=(w-44)/15
        for i in range(15): out+=cell(i,22+i*c,c)
    return out
def shape(w,h,r=28,s=12): return f'M0 0Q{s} 0 {s} {s}V{h-r}Q{s} {h} {s+r} {h}H{w-s-r}Q{w-s} {h} {w-s} {h-r}V{s}Q{w-s} 0 {w} 0Z'
def rim(w,h,r=28,s=12): return f'M{s} {h-r}Q{s} {h} {s+r} {h}H{w-s-r}Q{w-s} {h} {w-s} {h-r}'
_n=[0]
def edge(v,w,h,r=28,c=A,t_=4):
    # A line on the inside of the lower edge, filled from the left.
    _n[0]+=1; k=f'e{_n[0]}'
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" fill="none" aria-hidden="true" style="position: absolute; left: 0; top: 0; pointer-events: none"><defs><clipPath id="{k}a"><path d="{shape(w,h,r)}"></path></clipPath><clipPath id="{k}b"><rect x="0" y="0" width="{12+(w-24)*v/100:.1f}" height="{h}"></rect></clipPath></defs><g clip-path="url(#{k}a)"><path d="{rim(w,h,r)}" stroke="rgba(255,255,255,0.17)" stroke-width="{2*t_}"></path><g clip-path="url(#{k}b)"><path d="{rim(w,h,r)}" stroke="{c}" stroke-width="{2*t_}" stroke-linecap="round"></path></g></g></svg>'
def tipc(s,key='',z=11.5): return d(f'height: 22px; border-radius: 11px; background: {T}; color: {ON}; font-size: {z}px; font-weight: 700; padding: 0 10px; gap: 7px; display: flex; align-items: center; white-space: nowrap',s,f'<span style="opacity: 0.6">{key}</span>' if key else '')
def island(tab,body,edgev=None,bg=BG,under='',live=False,hover=None,badge=(),notch=True,h=IH,edgec=A,key=''):
    p=f'<svg width="{IW}" height="{h}" viewBox="0 0 {IW} {h}" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="{shape(IW,h)}" fill="{bg}"></path></svg>'
    n=d(f'position: absolute; left: {(IW-NW)/2:.0f}px; top: 0; width: {NW}px; height: {NH}px; background: #000; border-radius: 0 0 9px 9px') if notch else ''
    tip=''
    if hover:
        i=[k for k,_ in TABS].index(hover); a=(IW-NW)/2-28
        x=22+(i+.5)*a/7 if i<7 else (IW-NW)/2+NW+6+(i-7+.5)*a/8
        tip=d(f'position: absolute; left: {x-70:.0f}px; top: 33px; width: 140px; display: flex; justify-content: center; z-index: 3',tipc(TABS[i][1],key))
    return d(f'position: relative; width: {IW}px; height: {h}px; color: {T}',p,under,strip(tab,live,hover,badge,notch=notch),n,tip,
      d(f'position: absolute; left: 30px; top: 42px; width: 600px; height: {h-58}px',body),edge(edgev,IW,h,c=edgec) if edgev is not None else '')
def desk(w,h,inner,seed=0):
    sky,f1,f2,f3=[('#25356B','#7A4E8C','#4C3E86','#1F5F86'),][0]
    return d(f"position: relative; width: {w}px; height: {h}px; overflow: hidden; background: {sky}; font-family: -apple-system,'SF Pro Text',Inter,sans-serif; -webkit-font-smoothing: antialiased",
     f'<svg width="{w}" height="{h}" viewBox="0 0 740 316" preserveAspectRatio="none" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="M0 150Q180 90 370 160T740 130V316H0Z" fill="{f1}"></path><path d="M0 220Q200 150 400 226T740 200V316H0Z" fill="{f2}"></path><path d="M0 286Q170 230 380 282T740 262V316H0Z" fill="{f3}"></path></svg>',inner)
FW,FH=740,316
def frame(isl): return desk(FW,FH,d('position: absolute; left: 40px; top: 0',isl))
HEAD='<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&amp;family=Nunito:wght@700;800&amp;display=swap" rel="stylesheet">\n<style>body{margin:0}button{cursor:pointer}</style>'
def doc(title,inner,w,h,logic=None):
    logic=logic or 'class Component extends DCLogic {\nrenderVals() { return {}; }\n}'
    return f'''<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
{HEAD}
</helmet>
{inner}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
{logic}
</script>
</body>
</html>
'''
def logo(z):
    _n[0]+=1; k=f'l{_n[0]}'
    rim_='M13 33.6Q13 56 35.4 56H64.6Q87 56 87 33.6'
    return f'<svg width="{z}" height="{z}" viewBox="0 0 100 100" fill="none" role="img" aria-label="Condu simgesi" style="display: block; flex: none"><defs><clipPath id="{k}"><rect width="100" height="100" rx="22.5"></rect></clipPath><linearGradient id="{k}g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0A2B33"></stop><stop offset="0.6" stop-color="#145C64"></stop><stop offset="1" stop-color="#187078"></stop></linearGradient></defs><g clip-path="url(#{k})"><rect width="100" height="100" fill="url(#{k}g)"></rect><path d="M8 0Q13 0 13 5V33.6Q13 56 35.4 56H64.6Q87 56 87 33.6V5Q87 0 92 0Z" fill="#050505"></path><path d="{rim_}" stroke="#4D8F96" stroke-width="5.2" stroke-linecap="round"></path><path d="{rim_}" stroke="{A}" stroke-width="5.2" stroke-linecap="round" stroke-dasharray="65 400"></path><circle cx="32.3" cy="25.8" r="6.7" fill="{A}"></circle><rect x="54.4" y="15.7" width="4.9" height="20.2" rx="2.45" fill="{A}"></rect><rect x="63.7" y="8.4" width="4.9" height="34.7" rx="2.45" fill="{A}"></rect><rect x="73" y="13.5" width="4.9" height="24.6" rx="2.45" fill="{A}"></rect></g></svg>'
