# The window of Condu.dmg, for 0.4.0: what somebody sees who has just downloaded Condu. Finder draws the window, the two signs and
# their names; Condu brings the picture behind them and says how large the signs are and where they stand. So: no words in the
# picture (it is the same in every language), and under each name a plate on which black and white can both be read, because
# Finder picks the colour of the names (black on macOS 27.3.1, in light and dark). `DMG` are the frames: two grounds, each in the Mac's light and dark, and what it was before 0.4.0.
from kit import *
W_,H_,BAR=660,400,28
PL='#2F7F88'
def folder(z): return f'<svg width="{z}" height="{z}" viewBox="0 0 128 128" fill="none" role="img" aria-label="Uygulamalar klasörü" style="display: block"><path d="M14 34a8 8 0 0 1 8-8h26l10 10h48a8 8 0 0 1 8 8v8H14z" fill="#3FA9E8"></path><rect x="14" y="42" width="100" height="62" rx="8" fill="#6CC7F7"></rect><path d="M50 86l14-28 14 28M54 78h20M46 86h10M72 86h10" stroke="#2C86BF" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"></path></svg>'
ALIAS='<svg width="30" height="30" viewBox="0 0 30 30" aria-hidden="true" style="position: absolute; left: 2px; bottom: 4px"><rect x="2" y="2" width="26" height="26" rx="6" fill="#fff" stroke="#9AA5A8"></rect><path d="M9 21c0-7 4-10 10-10M14 7l6 4-4 6" fill="none" stroke="#1c1c1e" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"></path></svg>'
def sign(x,pic,name,dark,plate=True,alias=False,z=128):
    label=d(f'height: 24px; border-radius: 12px; padding: 0 14px; display: flex; align-items: center; {"background: "+PL if plate else ""}',t(name,13,500,'#FFFFFF' if dark else '#000000'))
    return d(f'position: absolute; left: {x-90}px; top: 116px; width: 180px; display: flex; flex-direction: column; align-items: center; gap: 10px',d(f'position: relative; width: {z}px; height: {z}px',pic,ALIAS if alias else ''),label)
ARROW=f'<svg width="150" height="60" viewBox="0 0 150 60" fill="none" aria-hidden="true" style="position: absolute; left: 255px; top: 152px"><path d="M10 30H132" stroke="rgba(255,255,255,0.20)" stroke-width="7" stroke-linecap="round"></path><path d="M10 30H132M110 8l24 22-24 22" stroke="{A}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"></path></svg>'
# The closed island with a song, hanging from the window's top as it does from the screen's.
ISL=d('position: absolute; left: 195px; top: 0; width: 270px; height: 34px',f'<svg width="270" height="34" viewBox="0 0 270 34" aria-hidden="true" style="position: absolute"><path d="{shape(270,34,14,10)}" fill="#050505"></path><path d="M10 20Q10 32 24 32H120" fill="none" stroke="{A}" stroke-width="3" stroke-linecap="round"></path></svg>',
  d(f'position: absolute; left: 26px; top: 11px; width: 10px; height: 10px; border-radius: 5px; background: {A}'),row('position: absolute; right: 24px; top: 8px; gap: 3px; height: 16px',*[d(f'width: 3px; height: {h}px; border-radius: 2px; background: {A}') for h in (9,15,11)]))
PET=f'background: linear-gradient(180deg, #0B2227 0%, #12434B 100%)'
def hills(): return f'<svg width="{W_}" height="{H_}" viewBox="0 0 660 400" preserveAspectRatio="none" aria-hidden="true" style="position: absolute; left: 0; top: 0"><path d="M0 250Q170 196 330 256T660 236V400H0Z" fill="#7A4E8C"></path><path d="M0 306Q180 246 360 312T660 290V400H0Z" fill="#4C3E86"></path><path d="M0 358Q150 312 340 360T660 342V400H0Z" fill="#1F5F86"></path></svg>'
def win(dark,ground,*k):
    bar,ink=('#2B2E2F','#E8EEEF') if dark else ('#F4F4F5','#3C3C3F')
    dots=row('position: absolute; left: 12px; top: 8px; gap: 8px',*[d(f'width: 12px; height: 12px; border-radius: 6px; background: {x}') for x in ('#FF5F57','#FEBC2E','#28C840')])
    return d(f'width: {W_}px; border-radius: 12px; overflow: hidden; box-shadow: 0 18px 50px rgba(0,0,0,0.45)',d(f'position: relative; height: {BAR}px; background: {bar}; display: flex; align-items: center; justify-content: center',dots,t('Condu',13,700,ink)),
      d(f'position: relative; height: {H_}px; overflow: hidden; {ground}',*k))
def dmg(dark,evening=False): return win(dark,'background: #25356B' if evening else PET,hills() if evening else '',ISL,sign(170,logo(128),'Condu',dark),ARROW,sign(490,folder(128),'Applications',dark,alias=True))
def today(): return win(False,'background: #FFFFFF',*[d(f'position: absolute; left: {x}px; top: 40px; width: 120px; display: flex; flex-direction: column; align-items: center; gap: 6px',d('position: relative; width: 48px; height: 48px',p),t(n,12,400,'#000')) for x,p,n in ((40,folder(48),'Applications'),(200,logo(48),'Condu'))])
FW_,FH_=820,560
def shown(w): return desk(FW_,FH_,d('position: absolute; left: 80px; top: 56px',w))
DMG=[('dmg-petrol-acik','A. Petrol, Mac açıkken',shown(dmg(False))),('dmg-petrol-koyu','A. Petrol, Mac koyuyken',shown(dmg(True))),('dmg-aksam-acik','B. Akşam, Mac açıkken',shown(dmg(False,True))),('dmg-aksam-koyu','B. Akşam, Mac koyuyken',shown(dmg(True,True))),('dmg-bugun','0.4.0’dan önceki hâli',shown(today()))]
