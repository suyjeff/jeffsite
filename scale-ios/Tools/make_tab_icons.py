import math
SW=1.75
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">{body}</svg>'
def rr(x0,y0,x1,y1,r):
    return f'M{x0+r} {y0}H{x1-r}A{r} {r} 0 0 1 {x1} {y0+r}V{y1-r}A{r} {r} 0 0 1 {x1-r} {y1}H{x0+r}A{r} {r} 0 0 1 {x0} {y1-r}V{y0+r}A{r} {r} 0 0 1 {x0+r} {y0}Z'
def knob(cx,tip,bulb,r,rot=0,oy=None):
    L=bulb-tip; th=math.acos(r/L)
    pts=[(cx,tip),(cx+r*math.sin(th),bulb-r*math.cos(th)),(cx-r*math.sin(th),bulb-r*math.cos(th))]
    if rot:
        a=math.radians(rot); c,s_=math.cos(a),math.sin(a)
        pts=[(cx+(x-cx)*c-(y-oy)*s_, oy+(x-cx)*s_+(y-oy)*c) for x,y in pts]
    (tx,ty),(rx,ry),(lx,ly)=pts
    return f'M{tx:.3f} {ty:.3f}L{rx:.3f} {ry:.3f}A{r} {r} 0 1 1 {lx:.3f} {ly:.3f}Z'
def scale(fill):
    if fill:
        sq=rr(3,3,21,21,5.5); dome='M6.9 11.6A5.1 5.1 0 0 1 17.1 11.6Z'
        needle='M11.3 11.6V7.6A0.7 0.7 0 0 1 12.7 7.6V11.6Z'
        return svg(f'<path fill="#000" fill-rule="evenodd" d="{sq} {dome} {needle}"/>')
    h=SW/2
    return svg(f'<path fill="none" stroke="#000" stroke-width="{SW}" d="{rr(3+h,3+h,21-h,21-h,5.5-h)}"/>'
               f'<path fill="none" stroke="#000" stroke-width="{SW}" stroke-linejoin="round" d="M7.4 11.6A4.6 4.6 0 0 1 16.6 11.6Z"/>'
               f'<path stroke="#000" stroke-width="{SW}" stroke-linecap="round" d="M12 11.2V8.6"/>')
def fast(fill):
    # A wind-up timer: round body, a winding nub on top, the knob turned to a setting.
    cy=13.2; R=8.55; rot=38
    nub=rr(10.2,1.6,13.8,3.3,0.85)
    if fill:
        circ=f'M12 {cy-R}A{R} {R} 0 1 1 12 {cy+R}A{R} {R} 0 1 1 12 {cy-R}Z'
        k=knob(12,cy-6.0,cy+1.7,2.75,rot,cy)
        return svg(f'<path fill="#000" d="{nub}"/><path fill="#000" fill-rule="evenodd" d="{circ} {k}"/>')
    k=knob(12,cy-5.3,cy+1.5,2.35)
    return svg(f'<path fill="#000" d="{nub}"/><circle cx="12" cy="{cy}" r="{R-SW/2}" fill="none" stroke="#000" stroke-width="{SW}"/>'
               f'<path fill="none" stroke="#000" stroke-width="{SW}" stroke-linejoin="round" transform="rotate({rot} 12 {cy})" d="{k}"/>')
def log(fill):
    if fill:
        lines=''.join(f'M8.7 {y-0.8}H15.3A0.8 0.8 0 0 1 15.3 {y+0.8}H8.7A0.8 0.8 0 0 1 8.7 {y-0.8}Z' for y in (8,12,16))
        return svg(f'<path fill="#000" fill-rule="evenodd" d="{rr(4.5,2.5,19.5,21.5,3.6)} {lines}"/>')
    h=SW/2
    return svg(f'<path fill="none" stroke="#000" stroke-width="{SW}" d="{rr(4.5+h,2.5+h,19.5-h,21.5-h,3.6-h)}"/>'
               + ''.join(f'<path stroke="#000" stroke-width="{SW}" stroke-linecap="round" d="M9 {y}H15"/>' for y in (8.25,12,15.75)))
for n,f in [('scale',scale),('fast',fast),('log',log)]:
    open(f'{n}.svg','w').write(f(False)); open(f'{n}.fill.svg','w').write(f(True))
html='<html><body style="margin:0;background:#e9e9ec;font-family:-apple-system"><div style="display:flex;gap:30px;padding:24px;align-items:center">'
for n in ['scale','fast','log']:
    for v in ['','.fill']:
        html+=f'<div style="text-align:center"><img src="{n}{v}.svg" style="width:26px;height:26px"><br><img src="{n}{v}.svg" style="width:110px;height:110px;margin-top:10px"></div>'
html+='</div>'
for sel in range(3):
    html+='<div style="margin:10px 24px;display:inline-flex;gap:0;padding:6px;border-radius:40px;background:rgba(255,255,255,.85);box-shadow:0 6px 20px rgba(0,0,0,.12)">'
    for i,n in enumerate(['scale','fast','log']):
        on=i==sel
        html+=f'<div style="width:96px;height:50px;border-radius:30px;display:flex;align-items:center;justify-content:center;background:{"rgba(0,0,0,.07)" if on else "none"}"><img src="{n}{".fill" if on else ""}.svg" style="width:26px;height:26px;opacity:{1 if on else .7}"></div>'
    html+='</div>'
html+='</body></html>'
open('icons.html','w').write(html)
