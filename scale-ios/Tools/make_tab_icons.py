import math, sys
G=28
SW=2.1
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {G} {G}" width="{G}" height="{G}">{body}</svg>'
def rr(x0,y0,x1,y1,r):
    return f'M{x0+r} {y0}H{x1-r}A{r} {r} 0 0 1 {x1} {y0+r}V{y1-r}A{r} {r} 0 0 1 {x1-r} {y1}H{x0+r}A{r} {r} 0 0 1 {x0} {y1-r}V{y0+r}A{r} {r} 0 0 1 {x0+r} {y0}Z'
def circ(cx,cy,r):
    return f'M{cx} {cy-r}A{r} {r} 0 1 1 {cx} {cy+r}A{r} {r} 0 1 1 {cx} {cy-r}Z'
def fin(cx,cy,tip,bulb,br,rot,swell=0.0):
    # fin pointing up from (cx,cy) frame; tip/bulb are offsets along axis; rotate by rot deg
    L=bulb-tip; th=math.acos(br/L)
    a=math.radians(rot); c,s=math.cos(a),math.sin(a)
    def P(x,y): return (cx+x*c-y*s, cy+x*s+y*c)
    T=P(0,tip); R=P(br*math.sin(th), bulb-br*math.cos(th)); Lp=P(-br*math.sin(th), bulb-br*math.cos(th))
    # rounded tip
    t1=P(-0.45,tip+0.7); t2=P(0.45,tip+0.7)
    return f'M{t1[0]:.3f} {t1[1]:.3f}Q{T[0]:.3f} {T[1]:.3f} {t2[0]:.3f} {t2[1]:.3f}L{R[0]:.3f} {R[1]:.3f}A{br} {br} 0 1 1 {Lp[0]:.3f} {Lp[1]:.3f}Z'

def scale(fill):
    body=rr(3.5,3.5,24.5,24.5,7)
    # window dome: center (14,13.2) r 6.2, flat bottom
    if fill:
        dome='M7.6 13.4A6.4 6.4 0 0 1 20.4 13.4Q20.4 14.6 19.2 14.6H8.8Q7.6 14.6 7.6 13.4Z'
        needle=f'M13.1 14.6V10.4A0.9 0.9 0 0 1 14.9 10.4V14.6Z'
        feet=''
        return svg(f'<path fill="#000" fill-rule="evenodd" d="{body} {dome} {needle}"/>')
    h=SW/2
    return svg(f'<path fill="none" stroke="#000" stroke-width="{SW}" d="{rr(3.5+h,3.5+h,24.5-h,24.5-h,7-h)}"/>'
               f'<path fill="none" stroke="#000" stroke-width="{SW}" stroke-linejoin="round" d="M8.4 13.6A5.6 5.6 0 0 1 19.6 13.6Z"/>'
               f'<path stroke="#000" stroke-width="{SW}" stroke-linecap="round" d="M14 13.2V10.6"/>')
def fast(fill):
    cy=15.2; R=9.6
    crown=rr(11.6,2.2,16.4,4.6,1.2)
    stem='M13.2 4.4H14.8V6H13.2Z'
    if fill:
        k=fin(14,cy,-6.4,1.9,2.9,40)
        return svg(f'<path fill="#000" d="{crown}"/><path fill="#000" d="{stem}"/><path fill="#000" fill-rule="evenodd" d="{circ(14,cy,R)} {k}"/>')
    k=fin(14,cy,-5.4,1.5,2.35,40)
    return svg(f'<path fill="#000" d="{crown}"/><path fill="#000" d="{stem}"/><circle cx="14" cy="{cy}" r="{R-SW/2}" fill="none" stroke="#000" stroke-width="{SW}"/>'
               f'<path fill="none" stroke="#000" stroke-width="{SW*0.95}" stroke-linejoin="round" d="{k}"/>')
def log(fill):
    page=rr(5,3,23,25,5)
    ys=(9.6,14,18.4)
    if fill:
        ko=''.join(circ(10.4,y,1.25)+' '+f'M13.5 {y-0.95}H18.6A0.95 0.95 0 0 1 18.6 {y+0.95}H13.5A0.95 0.95 0 0 1 13.5 {y-0.95}Z ' for y in ys)
        return svg(f'<path fill="#000" fill-rule="evenodd" d="{page} {ko}"/>')
    h=SW/2
    lines=''.join(f'<circle cx="10.6" cy="{y}" r="1.3" fill="#000"/><path stroke="#000" stroke-width="{SW}" stroke-linecap="round" d="M13.9 {y}H18.4"/>' for y in ys)
    return svg(f'<path fill="none" stroke="#000" stroke-width="{SW}" d="{rr(5+h,3+h,23-h,25-h,5-h)}"/>{lines}')
def plus():
    return svg('<path stroke="#D5422A" stroke-width="3.2" stroke-linecap="round" d="M14 6.5V21.5M6.5 14H21.5"/>')
for n,f in [('scale',scale),('fast',fast),('log',log)]:
    open(f'{n}.svg','w').write(f(False)); open(f'{n}.fill.svg','w').write(f(True))
open('plus.svg','w').write(plus())
def img(n,c,op,sz=28): return f'<img src="{n}.svg" style="width:{sz}px;height:{sz}px;filter:{c};opacity:{op}">'
white='invert(1)'; orange='invert(33%) sepia(80%) saturate(2600%) hue-rotate(352deg) brightness(92%)'
html='<html><body style="margin:0;background:#0d0d0d;font-family:-apple-system;color:#aaa">'
html+='<div style="display:flex;gap:26px;padding:20px;background:#eee">'
for n in ['scale','fast','log']:
    for v in ['','.fill']:
        html+=f'<div>{img(n+v,"none",1,28)}<br>{img(n+v,"none",1,96)}</div>'
html+='</div>'
for sel in range(3):
    html+='<div style="display:flex;align-items:center;gap:10px;margin:14px 20px"><div style="display:inline-flex;padding:5px;border-radius:40px;background:rgba(60,60,64,.85);box-shadow:inset 0 0.5px 0 rgba(255,255,255,.25)">'
    for i,n in enumerate(['scale','fast','log']):
        on=i==sel
        label=['Scale','Fast','Log'][i]
        html+=f'<div style="width:84px;height:54px;border-radius:30px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;background:{"rgba(255,255,255,.12)" if on else "none"}">{img(n+(".fill" if on else ""), orange if on else white, 1 if on else .85)}<span style="font-size:10px;font-weight:600;color:{"#e0583e" if on else "#ddd"}">{label}</span></div>'
    html+=f'</div><div style="width:64px;height:64px;border-radius:32px;background:rgba(60,60,64,.85);display:flex;align-items:center;justify-content:center">{img("plus","none",1)}</div></div>'
html+='</body></html>'
open('icons2.html','w').write(html)
