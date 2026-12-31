# Draws motherboard textures (colour, roughness, height) with PIL.
# Run this first, from this folder, then: blender -b --factory-startup -P board.py
import random, math, os
os.makedirs('out',exist_ok=True)
from PIL import Image, ImageDraw, ImageFont, ImageFilter
def font(*names):
    for n in names: # PIL looks these up in the system font folders on macOS and Windows
        try: ImageFont.truetype(n,20); return n
        except OSError: pass
    raise SystemExit('Install Arial or edit the font names')
F=font('Arial Bold.ttf','arialbd.ttf','DejaVuSans-Bold.ttf'); FN=font('Arial Narrow Bold.ttf','ARIALNB.TTF','arialbd.ttf','DejaVuSans-Bold.ttf')
def make(o,out):
    W=2048; pxu=W/o['w']; H=int(o['h']*pxu); left,top=-o['w']/2,o['top']
    P=lambda u,v:((u-left)*pxu,(top-v)*pxu)
    base,lite,pour,silk,gold=o['mask'],o['trace'],o['pour'],o['silk'],(212,170,84)
    rnd=random.Random(o['seed'])
    col=Image.new('RGB',(W,H),base); hgt=Image.new('L',(W,H),110); rgh=Image.new('L',(W,H),105); met=Image.new('L',(W,H),0)
    dc,dh,dr,dm=[ImageDraw.Draw(x) for x in (col,hgt,rgh,met)]
    def rect(u0,v0,u1,v1,fill,h=None,r=0):
        a=P(min(u0,u1),max(v0,v1)); b=P(max(u0,u1),min(v0,v1)); dc.rounded_rectangle([*a,*b],r,fill=fill)
        if h is not None: dh.rounded_rectangle([*a,*b],r,fill=h)
    # copper pours under the mask
    for p in o['pours']:
        pts=[P(*q) for q in p]; dc.polygon(pts,fill=pour); dh.polygon(pts,fill=128); dc.line(pts+[pts[0]],fill=base,width=5)
    def offs(pts,d):
        r=[]
        for i,(x,y) in enumerate(pts):
            def n(a,b): l=math.hypot(b[0]-a[0],b[1]-a[1]) or 1; return (-(b[1]-a[1])/l,(b[0]-a[0])/l)
            n1=n(pts[i-1],pts[i]) if i else n(pts[0],pts[1]); n2=n(pts[i],pts[i+1]) if i<len(pts)-1 else n1
            mx,my=n1[0]+n2[0],n1[1]+n2[1]; l=mx*mx+my*my; k=2/l if l>.2 else 1; r.append((x+mx*d*k,y+my*d*k))
        return r
    def via(x,y,s=5):
        for d,c in ((dc,gold),(dm,255),(dh,140)): d.ellipse([x-s,y-s,x+s,y+s],fill=c)
        dc.ellipse([x-s*.45,y-s*.45,x+s*.45,y+s*.45],fill=(20,24,22)); dh.ellipse([x-s*.45,y-s*.45,x+s*.45,y+s*.45],fill=40)
    def bus(pts,n,pitch=9,w=4,wig=False):
        q=[P(*a) for a in pts]
        for i in range(n):
            l=offs(q,(i-(n-1)/2)*pitch)
            if wig and i%2==0 and len(l)>=2:
                (x0,y0),(x1,y1)=l[0],l[1]
                if abs(y0-y1)<2:
                    s=1 if x1>x0 else -1; xs=x0+s*30; z=[(x0,y0)]
                    for _ in range(rnd.randint(2,4)): z+=[(xs,y0),(xs+s*4,y0-pitch*.8),(xs+s*12,y0-pitch*.8),(xs+s*16,y0)]; xs+=s*26
                    if (x1-xs)*s>0: l=z+l[1:]
            dc.line(l,fill=lite,width=w,joint='curve'); dh.line(l,fill=150,width=w,joint='curve')
            for e in (l[0],l[-1]): via(*e,4)
    for b in o['buses']: bus(*b[:2],**(b[2] if len(b)>2 else {}))
    # random short hops and stitching vias
    for _ in range(o.get('hops',90)):
        u,v=rnd.uniform(left+.08,-left-.08),rnd.uniform(top-o['h']+.08,top-.06); a=rnd.choice([(1,0),(0,1),(1,1),(1,-1)]); L=rnd.uniform(.03,.13)
        bus([(u,v),(u+a[0]*L,v+a[1]*L),(u+a[0]*L+.04,v+a[1]*L+ (0 if a[1] else .0))],rnd.choice([1,1,2,3]))
    for _ in range(260): via(*P(rnd.uniform(left+.03,-left-.03),rnd.uniform(top-o['h']+.03,top-.03)),rnd.choice([3,4,4,5]))
    # pads and small components' footprints
    for (u,v,w,h) in o['pads']:
        rect(u-w/2,v-h/2,u+w/2,v+h/2,(196,200,204),150); a=P(u-w/2,v+h/2); b=P(u+w/2,v-h/2); dm.rectangle([*a,*b],fill=255); dr.rectangle([*a,*b],fill=70)
    # holes
    for (u,v) in o['holes']:
        x,y=P(u,v)
        for r,c,m in ((58,gold,255),(34,(12,14,13),0)): dc.ellipse([x-r,y-r,x+r,y+r],fill=c); dm.ellipse([x-r,y-r,x+r,y+r],fill=m)
        for k in range(8): via(x+47*math.cos(k*math.pi/4),y+47*math.sin(k*math.pi/4),4)
    # silkscreen
    def st(d,box,**k): d.rounded_rectangle(box,3,outline=silk,width=k.get('w',3))
    for (u,v,w,h) in o['outlines']: a=P(u-w/2,v+h/2); b=P(u+w/2,v-h/2); st(dc,[*a,*b])
    for t in o['texts']:
        u,v,s,size=t[:4]; rot=t[4] if len(t)>4 else 0; f=ImageFont.truetype(F if size>40 else FN,size)
        bb=f.getbbox(s); im=Image.new('L',(bb[2]+8,bb[3]+8),0); ImageDraw.Draw(im).text((4,2),s,font=f,fill=255); im=im.rotate(rot,expand=True)
        x,y=P(u,v); x=int(x-im.width/2); y=int(y-im.height/2); col.paste(silk,(x,y),im); rgh.paste(150,(x,y),im); hgt.paste(140,(x,y),im)
    for _ in range(120): # reference designators
        u,v=rnd.uniform(left+.06,-left-.06),rnd.uniform(top-o['h']+.05,top-.05); s=rnd.choice('RCQLUD')+str(rnd.randint(1,399)); dc.text(P(u,v),s,font=ImageFont.truetype(FN,rnd.choice([13,15,17])),fill=silk)
    # soft variation
    n=Image.effect_noise((W//4,H//4),26).resize((W,H)).filter(ImageFilter.GaussianBlur(3)); col=Image.blend(col,Image.composite(Image.new('RGB',(W,H),tuple(min(255,int(c*1.35)+6) for c in base)),col,n.point(lambda v:max(0,min(255,(v-128)*3)))),.12)
    col.save(out+'_col.png'); hgt.filter(ImageFilter.GaussianBlur(.8)).save(out+'_hgt.png'); rgh.save(out+'_rgh.png'); met.save(out+'_met.png')

def label(path,size,bg,items,fg=(20,22,26)):
    im=Image.new('RGB',size,bg); d=ImageDraw.Draw(im)
    for i in items:
        if i[0]=='t': d.text((i[1],i[2]),i[3],font=ImageFont.truetype(F if len(i)<7 else FN,i[4]),fill=i[5] if len(i)>5 and i[5] else fg)
        if i[0]=='r': d.rectangle(i[1:5],fill=i[5])
        if i[0]=='bar':
            r=random.Random(i[5]); x=i[1]
            while x<i[3]: w=r.randint(1,5); d.rectangle([x,i[2],min(x+w,i[3]),i[4]],fill=fg); x+=w+r.randint(2,5)
    im.save(path)

def server():
    ram=[(.17,.3),(.35,.3)]; pads=[]; r=random.Random(3)
    for _ in range(150):
        u,v=r.uniform(-.62,.62),r.uniform(-.62,.78); pads+= [(u-.008,v,.007,.012),(u+.008,v,.007,.012)]
    make(dict(w=1.4,h=1.5,top=.83,seed=5,mask=(16,72,50),trace=(34,112,78),pour=(20,84,58),silk=(222,232,224),pads=pads,
      pours=[[(-.55,.8),(.05,.8),(.05,.56),(-.02,.5),(-.48,.5),(-.55,.58)],[(.42,.72),(.69,.72),(.69,.02),(.52,.02),(.42,.12)],[(-.68,-.3),(-.5,-.3),(-.42,-.36),(-.42,-.66),(-.68,-.66)]],
      buses=[([(-.02,.42),(.12,.42)],10,dict(wig=True)),([(-.02,.27),(.3,.27)],14,dict(wig=True)),([(-.02,.13),(.08,.13),(.12,.17),(.3,.17)],9,dict(wig=True)),
        ([(-.3,.08),(-.3,-.05),(-.36,-.11),(-.36,-.18)],14,dict(pitch=8)),([(-.14,.08),(-.14,-.1),(.02,-.26),(.02,-.44),(.12,-.54),(.24,-.54)],16,dict(pitch=8)),
        ([(-.22,.08),(-.22,-.3),(-.3,-.38),(-.3,-.54)],10,dict(pitch=8)),([(.5,-.5),(.56,-.44),(.56,-.2),(.62,-.2)],8,dict(pitch=9)),([(.5,-.58),(.6,-.48),(.6,-.36),(.64,-.36)],4),
        ([(-.6,-.05),(-.52,-.13),(-.52,-.46),(-.44,-.54),(-.2,-.54)],7),([(.1,-.2),(.4,-.2),(.46,-.14),(.46,.06)],6),([(.24,-.62),(-.1,-.62),(-.16,-.56)],8),([(.42,.6),(.42,.4)],5),([(-.56,.1),(-.5,.04),(-.5,-.08),(-.4,-.18)],5)],
      holes=[(-.64,.77),(.64,.77),(-.64,-.61),(.64,-.61),(.64,-.02),(-.02,-.61)],
      outlines=[(.17,.3,.115,1.02),(.35,.3,.115,1.02),(-.25,.3,.52,.5),(.36,-.555,.32,.22),(-.41,-.4,.19,.19),(.605,.36,.16,.5),(.2,-.38,.82,.2),(-.4,-.05,.1,.05)],
      texts=[(-.06,-.045,'DEVBLOCK S1',54),(-.06,-.085,'SERVER BOARD  REV 1.2',22),(.17,-.225,'DIMM_A1',20),(.43,-.225,'DIMM_B1',20),(-.4,-.262,'PCIE_X16_1',22),(-.4,-.63,'PCIE_X8_2',22),(.0,-.27,'M2_1',22),(.51,.62,'ATX_PWR',20,90),(-.39,.7,'CPU_PWR',20),(-.25,.02,'SOCKET S1',22),(.5,-.28,'SATA',20,90),(-.41,-.51,'BAT 3V',18),(.45,.72,'CPU_FAN',18),(-.56,-.35,'LAN',18),(-.5,-.5,'AUDIO',18),(.22,-.655,'F_PANEL',18)]),'out/srv')

def oldpc():
    pads=[]; r=random.Random(8)
    for _ in range(150):
        u,v=r.uniform(-.72,.72),r.uniform(-.82,.82); pads+=[(u-.008,v,.007,.012),(u+.008,v,.007,.012)]
    make(dict(w=1.6,h=1.75,top=.875,seed=11,mask=(58,74,36),trace=(92,112,58),pour=(68,86,42),silk=(228,226,204),pads=pads,
      pours=[[(-.6,.85),(-.1,.85),(-.1,.63),(-.6,.63)],[(.5,.7),(.79,.7),(.79,.1),(.5,.1)]],
      buses=[([(-.1,.5),(.34,.5)],16,dict(wig=True)),([(-.1,.3),(.34,.3)],14,dict(wig=True)),([(-.4,.1),(-.4,-.1),(-.48,-.18),(-.48,-.28)],14),([(-.25,.1),(-.25,-.1),(-.05,-.3),(.2,-.3)],16),([(-.32,.1),(-.32,-.5),(-.38,-.56),(-.38,-.62)],12),([(.5,-.35),(.6,-.45),(.6,-.6),(.7,-.6)],8),([(.4,-.45),(.4,-.7),(.3,-.8),(.1,-.8)],8),([(-.7,-.05),(-.62,-.13),(-.62,-.75),(-.5,-.75)],8),([(.05,-.12),(.3,-.12),(.36,-.18)],7)],
      holes=[(-.74,.81),(.74,.81),(-.74,-.81),(.74,-.81),(.74,.0)],
      outlines=[(.4,.37,.115,1.0),(.55,.37,.115,1.0),(-.35,.37,.54,.54),(.4,-.33,.32,.22),(.25,-.12,.19,.19),(.725,.4,.16,.5)],
      texts=[(-.02,-.02,'HOMEBASE 98',56),(-.02,-.07,'PERSONAL COMPUTER MAINBOARD',20),(.4,-.17,'DIMM1',20),(.57,-.17,'DIMM2',20),(-.5,-.36,'PCI1',22),(-.0,-.72,'AGP',22),(-.62,-.86,'PCI2',20),(-.35,.07,'SOCKET 98',22),(.62,.42,'ATX POWER',20,90)]),'out/pc')
server(); oldpc()
S=(1024,384)
def ramlab(n,bg,acc,t1,t2): label(n,S,bg,[('r',0,0,1024,70,acc),('t',24,8,'DEVBLOCK',50,(255,255,255)),('t',24,92,t1,92),('t',28,205,t2,38,(70,74,80)),('bar',28,262,520,350,n.__len__()),('t',560,280,'MADE FOR SERVERS',32,(90,94,100))])
ramlab('out/lab_srv.png',(236,236,230),(52,116,176),'4 GB ECC','PC4-2400  REGISTERED  1.2V')
ramlab('out/lab_8.png',(236,236,230),(70,150,205),'8 GB','PC4-2666  UNBUFFERED  1.2V')
ramlab('out/lab_old.png',(222,214,190),(110,92,66),'4 GB','PC3-1066  DESKTOP')
label('out/logo.png',(512,512),(44,47,52),[('t',56,150,'DEV',150,(214,218,222)),('t',58,300,'BLOCK',96,(70,170,150))])
