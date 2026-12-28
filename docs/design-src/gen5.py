# r5 "Ablauf 21:45": slow shutdown flow, reminder variants, settings, rules. Run in canvas/project.
import math, json
exec(open('/private/tmp/claude-501/-Users-robindehde-PycharmProjects-curfew/7223fd71-026c-4160-8759-4e89aa16340e/scratchpad/gen3.py').read().split("# ---------- A ECLIPSE")[0])
FA='Host+Grotesk:wght@300;400;500&family=JetBrains+Mono:wght@400'
W,G1,G5,G2,G3='#EDEDED','#8A8A8A','#5A5A5A','#3A3A3A','#1C1C1C'
F="font-family:'Host Grotesk',system-ui,sans-serif"
def ring_icon(frac,size=16,col=W,track=G5,sw=1.4):
    c=size/2; r=c-1.5
    if frac>=1: arcp=f'<circle cx="{c}" cy="{c}" r="{r}" fill="none" stroke="{col}" stroke-width="{sw}"/>'
    else:
        a=frac*2*math.pi-math.pi/2; x=c+r*math.cos(a); y=c+r*math.sin(a); large=1 if frac>.5 else 0
        arcp=f'<path d="M{c} {c-r} A{r} {r} 0 {large} 1 {x:.2f} {y:.2f}" fill="none" stroke="{col}" stroke-width="{sw}" stroke-linecap="round"/>'
    return f'<svg width="{size}" height="{size}" viewBox="0 0 {size} {size}" aria-hidden="true"><circle cx="{c}" cy="{c}" r="{r}" fill="none" stroke="{track}" stroke-width="{sw}"/>{arcp}</svg>'
def menubar(clock,count=None,countcol='#C8C8C8',frac=.25):
    cnt=f'<span style="color:{countcol};font-variant-numeric:tabular-nums">{count}</span>' if count else ''
    return f'''<div style="position:absolute;left:0;right:0;top:0;height:32px;background:#0A0A0A;display:flex;justify-content:flex-end;align-items:center;gap:20px;padding:0 20px;font-size:13px;color:#C8C8C8;z-index:5">
<span style="display:flex;align-items:center;gap:8px;padding:3px 8px;border-radius:5px">{ring_icon(frac)}{cnt}</span><span>{clock}</span></div>'''
APP=f'''<div style="position:absolute;left:120px;top:90px;width:1000px;height:700px;border-radius:12px;background:#1A1A1A;box-shadow:0 20px 60px rgba(0,0,0,.5);overflow:hidden">
<div style="height:36px;background:#222;display:flex;align-items:center;gap:8px;padding:0 14px"><span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span><span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span><span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span></div>
<div style="padding:40px 56px;display:flex;flex-direction:column;gap:16px">'''+''.join(f'<span style="height:10px;width:{w}px;border-radius:5px;background:#2A2A2A"></span>' for w in (420,760,690,820,540,0,610,780,720,380,0,700,660,500))+'</div></div>'
def pill(main,sub=None,frac=.0,extra=''):
    s=f'<span style="display:block;font-size:12px;color:{G1};margin-top:2px">{sub}</span>' if sub else ''
    return f'''<div style="position:absolute;top:44px;right:16px;z-index:6;background:#000;border-radius:999px;box-shadow:0 0 0 1px #262626,0 20px 50px rgba(0,0,0,.6);padding:12px 22px 12px 14px;display:flex;align-items:center;gap:12px">
{ring_icon(frac,28,W,'#1F1F1F',2)}<div><span style="display:block;font-size:15px;font-variant-numeric:tabular-nums">{main}</span>{s}</div>{extra}</div>'''
def frame(inner,mb,dim=0):
    d=f'<div style="position:absolute;inset:0;background:rgba(0,0,0,{dim});z-index:4"></div>' if dim else ''
    return f'<div style="width:1440px;height:900px;position:relative;overflow:hidden;background:#141414;{F};color:{W}">{mb}{APP}{d}{inner}</div>'
def board(name,title,body,w=1440,h=900): page(name,title,FA,W,body,w=w,h=h)
TOTAL=30*60
board('R5-1-Erinnerung.dc.html','21:15 noch 30 Minuten',frame(pill('Nachtruhe in 30:00','Zeit, langsam abzuschließen',0.0),menubar('Mo 28. Dez. 21:15','30:00',frac=0)))
board('R5-2-Zehn.dc.html','21:35 noch 10 Minuten',frame(pill('Nachtruhe in 10:00',None,20/30),menubar('Mo 28. Dez. 21:35','10:00',frac=20/30)))
plus=f'<div style="display:flex;flex-direction:column;align-items:center;gap:3px;margin-left:6px"><button style="font:inherit;font-size:13px;padding:7px 14px;border-radius:999px;border:1px solid {G2};background:transparent;color:{W}">+5 Minuten</button><span style="font-size:11px;color:{G5}">einmal pro Abend</span></div>'
board('R5-3-Fuenf.dc.html','21:40 +5 Minuten',frame(pill('Nachtruhe in 5:00',None,25/30,plus),menubar('Mo 28. Dez. 21:40','5:00',W,25/30)))
board('R5-4-Dimmen.dc.html','21:44 letzte Minute',frame(pill('Nachtruhe in 0:42','Der Bildschirm wird dunkler',29.3/30),menubar('Mo 28. Dez. 21:44','0:42',W,29.3/30),.6))
board('R5-5-Sperre.dc.html','21:45 gesperrt',f'''<div style="width:1440px;height:900px;position:relative;overflow:hidden;background:#000;{F};color:{W}">
<svg width="420" height="420" viewBox="0 0 420 420" aria-hidden="true" style="position:absolute;left:50%;top:50%;margin:-260px 0 0 -210px"><circle cx="210" cy="210" r="200" fill="none" stroke="#1F1F1F" stroke-width="1.5"/></svg>
<div style="position:absolute;left:0;right:0;top:50%;margin-top:-100px;text-align:center;display:flex;flex-direction:column;gap:14px;align-items:center">
<p style="margin:0;font-size:64px;font-weight:300;letter-spacing:-.02em">Gute Nacht.</p>
<p style="margin:0;font-size:20px;color:{G1}">Gesperrt bis 06:00</p>
<p style="margin:0;font-size:15px;color:{G5}">Deine Agents arbeiten weiter.</p></div>
<p style="position:absolute;left:0;right:0;bottom:48px;margin:0;text-align:center;font-size:14px;color:{G1}">Zum vorzeitigen Entsperren einfach lostippen</p></div>''')
pct=137/400
board('R5-6-Tippen.dc.html','Abtippen',f'''<div style="width:1440px;height:900px;position:relative;overflow:hidden;background:#000;{F};color:{W}">
<svg width="420" height="420" viewBox="0 0 420 420" aria-hidden="true" style="position:absolute;left:50%;top:50%;margin:-260px 0 0 -210px"><circle cx="210" cy="210" r="200" fill="none" stroke="#1F1F1F" stroke-width="1.5"/><circle cx="210" cy="210" r="200" fill="none" stroke="{W}" stroke-width="1.5" stroke-dasharray="{pct*1256.6:.1f} 1256.6" transform="rotate(-90 210 210)" stroke-linecap="round"/></svg>
<div style="position:absolute;left:0;right:0;top:50%;margin-top:-118px;display:flex;justify-content:center;align-items:baseline;gap:48px">
<span style="width:260px;text-align:right;font-size:28px;font-weight:300;color:#3D3D3D">wiese</span>
<span style="font-size:104px;font-weight:300;letter-spacing:-.03em"><span>abend</span><span style="color:{G5}">licht</span></span>
<span style="width:260px;font-size:28px;font-weight:300;color:{G5}">ruhig</span></div>
<p style="position:absolute;left:0;right:0;top:50%;margin:40px 0 0;text-align:center;font-size:16px;color:{G1}">137 von 400 Wörtern</p>
<p style="position:absolute;left:0;right:0;bottom:48px;margin:0;text-align:center;font-size:14px;color:{G1}">Bei 400 Wörtern ist der Mac 30 Minuten frei. Esc bricht ab.</p></div>''')
board('R5-7-Frei.dc.html','30 Minuten frei',frame(pill('Wieder gesperrt in 29:58','30 Minuten frei, dann ist Schluss',0.001),menubar('Mo 28. Dez. 22:03','29:58',frac=0)))

# 8 variants: four mini desktops 680x425 in a 2x2 grid, board 1440x1000
def mini(label,inner,rec=False):
    b=f'<span style="font-size:12px;font-weight:500;padding:4px 10px;border-radius:999px;background:{W};color:#000">Empfehlung</span>' if rec else ''
    return f'''<div style="display:flex;flex-direction:column;gap:12px"><div style="display:flex;align-items:center;gap:12px;font-size:18px">{label}{b}</div>
<div style="width:660px;height:400px;position:relative;overflow:hidden;background:#141414;border-radius:10px">
<div style="position:absolute;left:50px;top:50px;width:460px;height:300px;border-radius:8px;background:#1A1A1A"></div>{inner}</div></div>'''
def mb(count,col='#C8C8C8',frac=.25): 
    c=f'<span style="color:{col};font-variant-numeric:tabular-nums">{count}</span>' if count else ''
    return f'<div style="position:absolute;left:0;right:0;top:0;height:24px;background:#0A0A0A;display:flex;justify-content:flex-end;align-items:center;gap:14px;padding:0 14px;font-size:11px;color:#C8C8C8">{ring_icon(frac,13)}{c}<span>21:35</span></div>'
A=mini('A · Pille',mb('10:00',frac=2/3)+f'<div style="position:absolute;top:34px;right:10px;background:#000;border-radius:999px;box-shadow:0 0 0 1px #262626;padding:8px 16px 8px 10px;display:flex;align-items:center;gap:9px;font-size:13px">{ring_icon(2/3,20,W,"#1F1F1F",1.8)}Nachtruhe in 10:00</div><p style="position:absolute;left:24px;bottom:16px;margin:0;font-size:12px;color:{G1}">Klein oben rechts, über allen Fenstern. Nimmt nie den Fokus.</p>',True)
B=mini('B · Kante',mb('10:00',frac=2/3)+f'<div style="position:absolute;left:0;right:0;top:24px;height:3px;background:#262626"></div><div style="position:absolute;left:0;top:24px;height:3px;width:66.6%;background:{W}"></div><p style="position:absolute;left:24px;bottom:16px;margin:0;font-size:12px;color:{G1}">Eine Linie über die ganze Breite füllt sich bis 21:45.</p>')
C=mini('C · Ecke',mb(None,frac=2/3)+f'<div style="position:absolute;right:16px;bottom:44px;width:180px;background:#000;border-radius:16px;box-shadow:0 0 0 1px #262626;padding:16px 18px"><span style="display:block;font-size:44px;font-weight:300;line-height:1;font-variant-numeric:tabular-nums">10</span><span style="display:block;font-size:12px;color:{G1};margin-top:6px">Minuten bis Nachtruhe</span></div><p style="position:absolute;left:24px;bottom:16px;margin:0;font-size:12px;color:{G1}">Große Minuten unten rechts.</p>')
D=mini('D · Nur Menüleiste',mb('10:00',W,2/3)+f'<p style="position:absolute;left:24px;bottom:16px;margin:0;font-size:12px;color:{G1}">Nur die Zeit in der Menüleiste, ab 5 Minuten weiß.</p>')
board('R5-Pille-Varianten.dc.html','Erinnerung Varianten',f'''<div style="width:1440px;height:1100px;box-sizing:border-box;background:#000;{F};color:{W};padding:56px 40px">
<p style="margin:0 0 6px;font-size:32px;font-weight:300">Die Erinnerung ab 21:15</p><p style="margin:0 0 36px;font-size:15px;color:{G1}">Vier Varianten. Empfehlung A: sichtbar, ohne zu stören.</p>
<div style="display:grid;grid-template-columns:660px 660px;gap:40px 40px;justify-content:center">{A}{B}{C}{D}</div></div>''',h=1100)

# 9 settings
M="font-family:'JetBrains Mono',ui-monospace,monospace"
term=f'''<div style="{M};font-size:14px;line-height:22px;white-space:pre;background:#000;border:1px solid #262626;border-radius:14px;padding:24px 28px;color:{W}"><span style="color:{G5}">14:30</span> <span style="color:{G1}">$</span> curfew status
Nachtruhe   21:45–06:00   heute in 7:15
Erinnerung  ab 21:15      +5 Min. einmal

<span style="color:{G5}">14:31</span> <span style="color:{G1}">$</span> curfew set nachtruhe 21:45-06:00
Gilt ab heute.

<span style="color:{G5}">14:32</span> <span style="color:{G1}">$</span> curfew set nachtruhe 22:30-06:00
Lockern wirkt erst in 24 Stunden
(ab 29.12., 14:32).

<span style="color:{G5}">21:20</span> <span style="color:{G1}">$</span> curfew extend
Nur in den letzten 5 Minuten möglich.</div>'''
chat=f'''<div style="display:flex;flex-direction:column;gap:16px;font-size:16px;line-height:1.45">
<div style="align-self:flex-end;max-width:420px;background:#262626;border-radius:20px 20px 6px 20px;padding:14px 18px">Mach die Nachtruhe heute ab 21:15</div>
<div style="align-self:flex-start;max-width:440px;border:1px solid #262626;border-radius:20px 20px 20px 6px;padding:14px 18px">Erledigt: heute ab 21:15. Früher geht immer, später erst nach 24 Stunden.</div></div>'''
board('R5-Einstellen.dc.html','Einstellen',f'''<div style="width:1440px;height:900px;box-sizing:border-box;background:#000;{F};color:{W};padding:72px 80px">
<p style="margin:0 0 6px;font-size:32px;font-weight:300">Einstellen: im Terminal oder per Agent</p><p style="margin:0 0 40px;font-size:15px;color:{G1}">Es gibt kein Einstellungsfenster. Die Menüleiste zeigt nur, was gilt.</p>
<div style="display:grid;grid-template-columns:640px 520px;gap:80px;align-items:start"><div>{term}</div><div><p style="margin:0 0 20px;font-size:14px;color:{G1}">Oder einem Agent sagen</p>{chat}</div></div></div>''')

rules=[("Früher und strenger","gilt sofort."),("Später und lockerer","gilt erst nach 24 Stunden."),("Ab 30 Minuten vorher","ist der Abend fest. Einzige Ausnahme: einmal +5 Minuten."),("Entsperren","400 Wörter tippen, dann 30 Minuten frei."),("Agents","arbeiten weiter, nur du wirst rausgeworfen."),("Um 06:00","ist alles wieder frei.")]
rows=''.join(f'<div style="display:grid;grid-template-columns:360px minmax(0,1fr);gap:40px;padding:22px 0;border-bottom:1px solid #1F1F1F;align-items:baseline"><span style="font-size:24px;font-weight:300">{a}</span><span style="font-size:20px;color:{G1}">{b}</span></div>' for a,b in rules)
board('R5-Regeln.dc.html','Regeln',f'''<div style="width:1440px;height:900px;box-sizing:border-box;background:#000;{F};color:{W};padding:80px 120px">
<p style="margin:0 0 40px;font-size:40px;font-weight:300;letter-spacing:-.02em">Die Regeln</p>{rows}</div>''')

# index merge
d=json.load(open('canvas.json'))
flow=[('R5-1-Erinnerung','1 · 21:15 · noch 30 Minuten'),('R5-2-Zehn','2 · 21:35 · noch 10 Minuten'),('R5-3-Fuenf','3 · 21:40 · +5 Minuten'),('R5-4-Dimmen','4 · 21:44 · letzte Minute'),('R5-5-Sperre','5 · 21:45 · gesperrt'),('R5-6-Tippen','6 · Abtippen'),('R5-7-Frei','7 · 30 Minuten frei')]
for i,(n,t) in enumerate(flow): d['boards'][n+'.dc.html']={'x':i*1520,'y':0,'w':1440,'h':900,'title':t,'page':'r5'}
for i,(n,t,h) in enumerate([('R5-Pille-Varianten','Erinnerung · vier Varianten (A Empfehlung)',1100),('R5-Einstellen','Einstellen: Terminal oder Agent',900),('R5-Regeln','Die Regeln',900)]):
    d['boards'][n+'.dc.html']={'x':i*1520,'y':1320,'w':1440,'h':h,'title':t,'page':'r5'}
names=[n+'.dc.html' for n,_ in flow]+['R5-Pille-Varianten.dc.html','R5-Einstellen.dc.html','R5-Regeln.dc.html']
d['order']=[o for o in d['order'] if o not in names]+names
d['pages']=[p for p in d['pages'] if p['id']!='r5']; d['pages'].insert(0,{'id':'r5','name':'Ablauf 21:45'})
d['launch']={'view':'canvas','page':'r5'}
d['notes']['r5t1']={'x':0,'y':-300,'text':'Ein Abend mit curfew: langsam runterfahren bis 21:45','kind':'title1','maxW':10000,'page':'r5'}
d['notes']['r5t2']={'x':0,'y':1020,'text':'Erinnerung, Einstellen, Regeln','kind':'title1','maxW':6000,'page':'r5'}
json.dump(d,open('canvas.json','w'),indent=2,ensure_ascii=False)
print('ok')
