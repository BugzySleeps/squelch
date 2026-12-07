"""Draws the Squelch logo and app icon: a flat, hand-cut DAP with the name bulging across its screen.
Needs fontTools (pip install fonttools); fetches the Titan One font (SIL OFL) into ~/.cache/squelch on first run.
  python tools/make_logo.py   ->  docs/logo.svg, packaging/squelch.svg"""
import math, random, sys
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import RecordingPen

def lerp(a,b,t): return (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)
def bilin(Q,u,v):   # Q = TL,TR,BR,BL
    return lerp(lerp(Q[0],Q[1],u), lerp(Q[3],Q[2],u), v)

def noise(seed):
    r=random.Random(seed); waves=[(r.uniform(.004,.02), r.uniform(0,6.3), r.uniform(0,6.3)) for _ in range(4)]
    return lambda x,y,amp: sum(amp/len(waves)*math.sin(f*x+p)*math.cos(f*y+q) for f,p,q in waves)

def smooth_closed(pts):
    n=len(pts); d=f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
    for i in range(n):
        p0,p1,p2,p3=pts[i-1],pts[i],pts[(i+1)%n],pts[(i+2)%n]
        c1=(p1[0]+(p2[0]-p0[0])/6,p1[1]+(p2[1]-p0[1])/6); c2=(p2[0]-(p3[0]-p1[0])/6,p2[1]-(p3[1]-p1[1])/6)
        d+=f" C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]:.1f},{p2[1]:.1f}"
    return d+"Z"

def rrect(x0,y0,x1,y1,r,step=6):
    """rounded rect as a dense polyline in local units"""
    pts=[]; corners=[(x1-r,y0+r,-90),(x1-r,y1-r,0),(x0+r,y1-r,90),(x0+r,y0+r,180)]
    for cx,cy,a0 in corners:
        for k in range(10): a=math.radians(a0+9*k); pts.append((cx+r*math.cos(a),cy+r*math.sin(a)))
        nxt=corners[(corners.index((cx,cy,a0))+1)%4]
        a=math.radians(a0+90); p=(cx+r*math.cos(a),cy+r*math.sin(a))
        a2=math.radians(nxt[2]); q=(nxt[0]+r*math.cos(a2),nxt[1]+r*math.sin(a2))
        n=max(1,int(math.dist(p,q)/(step*8)))
        pts+= [lerp(p,q,t/n) for t in range(n)]
    return pts

def build(pal, font, out, seed=4, word="SQUELCH", Q=None, view=(60,60,880,660), bg=True, LW=600, scrx1=470):
    W,H=1000,760
    N=noise(seed)
    LH=330
    Q=Q or [(150,300),(760,150),(860,450),(200,640)]   # where its face lands: lying at a tilt
    def M(u,v,amp=7):                  # local -> canvas, with a hand-cut wobble
        x,y=bilin(Q,u/LW,v/LH); return (x+N(x,y,amp), y+N(y+99,x,amp))
    def shape(pts,amp=7,dx=0,dy=0): return smooth_closed([(lambda p:(p[0]+dx,p[1]+dy))(M(x,y,amp)) for x,y in pts])
    g=[]
    body=rrect(0,0,LW,LH,48)
    g.append(f'<path d="{shape(body,9,-34,58)}" fill="{pal["side"]}"/>')          # the thick edge, like the rind
    # volume knob on the top edge (drawn before the face so the face overlaps it)
    knob=rrect(LW-180,-46,LW-80,10,16)
    g.append(f'<path d="{shape(knob,5,-14,22)}" fill="{pal["side"]}"/><path d="{shape(knob,5)}" fill="{pal["knob"]}"/>')
    g.append(f'<path d="{shape(body,9)}" fill="{pal["face"]}"/>')
    scr=rrect(34,32,scrx1,LH-32,26)
    g.append(f'<path d="{shape(scr,6)}" fill="{pal["screen"]}"/>')
    # control strip: play button + two small dots, like the pith specks
    pc=[(LW-65+34*math.cos(a/40*6.283),LH/2+34*math.sin(a/40*6.283)) for a in range(40)]
    g.append(f'<path d="{shape(pc,3)}" fill="{pal["screen"]}"/>')
    tri=[(LW-74,LH/2-15),(LW-49,LH/2),(LW-74,LH/2+15)]
    g.append(f'<path d="M{"L".join(f"{x:.1f},{y:.1f}" for x,y in (M(a,b,2) for a,b in tri))}Z" fill="{pal["face"]}"/>')
    for yy in (LH/2-80, LH/2+80):
        dot=[(LW-65+9*math.cos(a/16*6.283),yy+9*math.sin(a/16*6.283)) for a in range(16)]
        g.append(f'<path d="{shape(dot,2)}" fill="{pal["screen"]}"/>')
    # the word, bulged to fill the screen
    f=TTFont(font); gs=f.getGlyphSet(); cmap=f.getBestCmap(); upm=f["head"].unitsPerEm
    recs=[]; x=0; track=-10
    for ch in word:
        rp=RecordingPen(); gs[cmap[ord(ch)]].draw(rp); recs.append((rp,x)); x+=gs[cmap[ord(ch)]].width+track
    total=x-track; capH=f["OS/2"].sCapHeight or upm*.7
    sx0,sx1,sy0,sy1=58,scrx1-24,52,LH-52
    if len(word)==1:      # one letter keeps its own proportions, centred on the screen
        wpx=(sy1-sy0)*.75*total/capH; mid=(34+scrx1)/2; sx0,sx1=mid-wpx/2,mid+wpx/2
    rnd=random.Random(seed)
    d=""
    for i,(rp,ox) in enumerate(recs):
        rot=math.radians(rnd.uniform(-5,5)); dy=rnd.uniform(-.04,.04)
        cxl=ox+gs[cmap[ord(word[i])]].width/2
        def P(pt):
            px,py=pt[0]+ox,pt[1]
            # little per-letter tilt in font units around the letter centre
            qx=cxl+(px-cxl)*math.cos(rot)-(py-capH/2)*math.sin(rot); qy=capH/2+(px-cxl)*math.sin(rot)+(py-capH/2)*math.cos(rot)
            u=qx/total; t=qy/capH+dy
            bul=.13*math.sin(math.pi*u)            # taller in the middle, like the reference's arc
            top=sy0+ (sy1-sy0)*(0.2-bul); bot=sy1-(sy1-sy0)*(0.17-bul*.5)
            lx=sx0+(sx1-sx0)*u; ly=bot-(bot-top)*t
            return M(lx,ly,4)
        for op,args in rp.value:
            if op=="moveTo": d+="M%.1f,%.1f"%P(args[0])
            elif op=="lineTo": d+="L%.1f,%.1f"%P(args[0])
            elif op=="qCurveTo":
                pts=[P(a) for a in args[:-1]]+[P(args[-1])] if args[-1] else [P(a) for a in args]
                # expand implied on-curve points
                for j in range(len(pts)-1):
                    c=pts[j]; e=pts[j+1] if j==len(pts)-2 else ((pts[j][0]+pts[j+1][0])/2,(pts[j][1]+pts[j+1][1])/2)
                    d+="Q%.1f,%.1f %.1f,%.1f"%(c[0],c[1],e[0],e[1])
            elif op=="curveTo": d+="C"+" ".join("%.1f,%.1f"%P(a) for a in args)
            elif op=="closePath": d+="Z"
    g.append(f'<path d="{d}" fill="{pal["letters"]}"/>')
    vx,vy,vw,vh=view
    back=f'<rect x="{vx}" y="{vy}" width="{vw}" height="{vh}" fill="{pal["bg"]}"/>' if bg else ""
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vx} {vy} {vw} {vh}" width="{vw}" height="{vh}">{back}{"".join(g)}</svg>'
    open(out,"w").write(svg)

CHERRY=dict(bg="#ffffff",side="#c1121f",face="#fff1e6",screen="#ff4d6d",letters="#ffd6a5",knob="#c1121f")
if __name__=="__main__":
    import os, urllib.request
    from pathlib import Path
    root=Path(__file__).resolve().parent.parent
    F=Path.home()/".cache/squelch/TitanOne-Regular.ttf"
    if not F.exists():
        F.parent.mkdir(parents=True,exist_ok=True)
        urllib.request.urlretrieve("https://github.com/google/fonts/raw/main/ofl/titanone/TitanOne-Regular.ttf",F)
    F=str(F)
    build(CHERRY,F,str(root/"docs/logo.svg"),bg=False)
    # app icon: a shorter player, one big S, filling a square
    build(CHERRY,F,str(root/"packaging/squelch.svg"),word="S",LW=430,scrx1=300,bg=False,
          Q=[(52,168),(452,66),(500,322),(96,436)],view=(0,0,512,512))
