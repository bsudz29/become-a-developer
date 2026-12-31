import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
blk=mat('blk','#1c1e21',.55,0,.25); blk2=mat('blk2','#2a2d31',.45,0,.2); ivory=mat('ivory','#e4dcc4',.5,0,.15); white=mat('white','#ecebe4',.45); steel=mat('steel','#b9bec4',.32,1,brushed='x'); steeld=mat('steeld','#80868d',.38,1,brushed='y'); gold=mat('gold','#d8a441',.28,1); alu=mat('alu','#8d949b',.36,1,brushed='x'); copper=mat('copper','#b8734a',.35,1)
hole=mat('hole','#08090a',.8); blue=mat('blue','#24599c',.42,0,.12); chip=mat('chip','#191a1c',.62,0,.3); solder=mat('solder','#c9ced3',.25,1); tan=mat('tan','#a8875a',.6); smd=mat('smd','#3a3b3d',.5); ferr=mat('ferr','#55595e',.55,.4,.3); capb=mat('capb','#2b3a52',.4); red=mat('red','#a83a32',.42,0,.12); usb=mat('usb','#2c67b8',.45); g1=mat('ledg','#66d98a',.3); a1=mat('leda','#f0b050',.3); jb=mat('jb','#5aa0d8',.4); jg=mat('jg','#6cc06a',.4); jp=mat('jp','#e58aa6',.4)
def quad(name,w,h,top,z,maps):
    a=Asset(name); m=mat(name+'p','#ffffff',maps=maps); e=mat(name+'edge','#1d3a2a',.6)
    a.decal(0,top-h/2,z,w,h,m); a.box(0,top-h/2,z-.0185,w,h,.035,e); return a
def screw(a,x,y,z,r=.028):
    a.cyl(x,y,z+.006,r,.012,steel,n=16,bev=.003); a.box(x,y,z+.0125,r*1.2,.006,.002,hole); a.box(x,y,z+.0125,.006,r*1.2,.002,hole)
def dimm(a,x,y,z,body,clip,L=.9):
    a.box(x,y,z+.014,.09,L+.02,.028,body,.004)
    for s in (-1,1): a.box(x+s*.031,y,z+.045,.024,L,.07,body,.005)
    a.box(x,y,z+.03,.038,L,.004,hole); a.box(x,y-.1,z+.05,.04,.018,.05,body)
    for i in range(30):
        yy=y-L/2+.03+i*(L-.06)/29
        for s in (-1,1): a.box(x+s*.0165,yy,z+.055,.004,.014,.045,gold)
    for s in (-1,1):
        yy=y+s*(L/2+.03); a.box(x,yy,z+.05,.094,.06,.1,body,.006); a.box(x,yy+s*.008,z+.1,.05,.05,.1,clip,.008,Matrix.Rotation(-s*.22,4,'X')); a.box(x,yy+s*.03,z+.155,.075,.03,.022,clip,.007)
def atx(a,x,y,z,n,m,rows=2,p=.036):
    h=n*p+.02; a.box(x,y,z+.05,rows*.046+.018,h,.1,m,.006); 
    for i in range(n):
        for r in range(rows):
            xx=x+(r-(rows-1)/2)*.046; yy=y-h/2+.028+i*p; a.box(xx,yy,z+.0985,.033,.027,.006,hole,.006); a.box(xx,yy,z+.099,.01,.01,.0065,gold)
    a.box(x+(rows*.023+.016),y,z+.06,.016,.07,.09,m,.004)
def qfp(a,x,y,z,w,h,n=12,leg=True):
    a.box(x,y,z+.016,w,h,.024,chip,.004); a.cyl(x-w*.36,y+h*.36,z+.0285,.007,.002,smd,n=10)
    if leg:
        for i in range(n):
            t=-.42+.84*i/(n-1)
            for s in (-1,1): a.box(x+t*w,y+s*(h/2+.008),z+.007,w*.45/n,.02,.008,solder); a.box(x+s*(w/2+.008),y+t*h,z+.007,.02,h*.45/n,.008,solder)
def sink(a,x,y,z,w,h,H,m,fins,along='x'):
    a.box(x,y,z+.012,w,h,.024,m,.003)
    for i in range(fins):
        t=-.5+(i+.5)/fins
        if along=='x': a.box(x,y+t*h,z+H/2+.01,w,h/fins*.42,H-.02,m,.002)
        else: a.box(x+t*w,y,z+H/2+.01,w/fins*.42,h,H-.02,m,.002)
def cap(a,x,y,z,r=.026,h=.085,m=None):
    a.cyl(x,y,z+.006,r*1.12,.012,blk,n=14); a.cyl(x,y,z+h/2+.008,r,h,m or capb,n=18,bev=.004); a.cyl(x,y,z+h+.0085,r*.82,.003,solder,n=18); a.box(x,y,z+h+.011,r*1.3,.004,.001,hole); a.box(x,y,z+h+.011,.004,r*1.3,.001,hole); a.box(x+r*.75,y,z+h/2+.01,r*.6,r*1.1,h*.9,white,.002)
def jack(a,x,y,z,d,m): # openings face -X (left edge)
    a.box(x,y,z+.045,d,.068,.085,blk,.005); a.ring(x-d/2-.004,y,z+.05,.026,.014,.014,m,20,'x'); a.cyl(x-d/2-.002,y,z+.05,.014,.006,hole,'x',14)
def port(a,x,y,z,d,h,t,m,o=None): # metal shell with a recessed mouth on -X
    a.box(x,y,z+t/2,d,h,t,m,.004)
    X=x-d/2; a.box(X-.0005,y,z+t/2,.002,h*.86,t*.82,hole)
def usbs(a,x,y,z,d,n=2):
    port(a,x,y,z,d,.12,.15,steel); X=x-d/2
    for i in range(n): zz=z+.045+i*.062; a.box(X-.002,y,zz+.006,.006,.1,.014,usb); a.box(X-.003,y,zz-.018,.004,.1,.004,steel)
def rj45(a,x,y,z,d):
    a.box(x,y,z+.075,d,.135,.15,steel,.005); X=x-d/2; a.box(X-.001,y,z+.07,.004,.1,.1,hole); a.box(X-.001,y,z+.125,.004,.04,.02,hole)
    for i in range(8): a.box(X-.003,y-.035+i*.01,z+.028,.004,.005,.024,gold)
    a.box(X-.003,y-.052,z+.138,.006,.022,.014,g1); a.box(X-.003,y+.052,z+.138,.006,.022,.014,a1)
def sata(a,x,y,z,m):
    a.box(x,y,z+.035,.1,.058,.07,m,.005); a.box(x+.0505,y,z+.036,.002,.044,.03,hole); a.box(x+.051,y,z+.03,.003,.034,.007,gold)
def header(a,x,y,z,n,rows=2,shroud=None):
    p=.026; a.box(x,y,z+.012,n*p,rows*p,.024,blk,.002)
    for i in range(n):
        for r in range(rows): a.box(x+(i-(n-1)/2)*p,y+(r-(rows-1)/2)*p,z+.045,.008,.008,.07,gold)
    if shroud:
        w,h=n*p+.03,rows*p+.03
        for s in (-1,1): a.box(x,y+s*h/2,z+.045,w,.01,.09,shroud,.002); a.box(x+s*w/2,y,z+.045,.01,h+.01,.09,shroud,.002)
def pcie(a,x,y,z,L,m,clipm):
    a.box(x,y,z+.012,L,.08,.024,m,.003)
    for s in (-1,1): a.box(x,y+s*.027,z+.045,L,.022,.08,m,.004)
    a.box(x,y,z+.03,L-.02,.03,.004,hole); a.box(x-L*.32,y,z+.05,.02,.04,.06,m)
    n=int(L/.022)
    for i in range(n):
        for s in (-1,1): a.box(x-L/2+.02+i*(L-.04)/(n-1),y+s*.0145,z+.06,.009,.004,.045,gold)
    a.box(x+L/2+.02,y,z+.05,.05,.075,.1,clipm,.007); a.box(x+L/2+.045,y,z+.085,.03,.05,.02,clipm,.006)
def m2(a,x,y,z,end):
    a.box(x,y,z+.03,.075,.2,.055,blk,.005); a.box(x+.03,y,z+.03,.02,.17,.014,hole)
    for i in range(16): a.box(x+.036,y-.075+i*.01,z+.028,.012,.005,.006,gold)
    a.cyl(end,y,z+.014,.028,.028,gold,n=6); screw(a,end,y,z+.028,.022)
def socket(a,x,y,z,pin):
    a.box(x,y,z+.012,.47,.47,.024,blk,.006)
    for s in (-1,1): a.box(x+s*.215,y,z+.036,.045,.47,.03,pin,.006); a.box(x,y+s*.215,z+.036,.39,.045,.03,pin,.006)
    a.box(x,y,z+.026,.385,.385,.006,tan)
    for i in range(17):
        for j in range(17):
            if abs(i-8)>2 or abs(j-8)>2: a.box(x-.168+i*.021,y-.168+j*.021,z+.031,.0085,.0085,.008,gold)
    a.box(x,y,z+.03,.1,.1,.012,blk,.003)
    for k in range(6): a.box(x-.03+(k%3)*.03,y-.015+(k//3)*.03,z+.038,.012,.02,.008,smd)
    a.tube([(x+.262,y-.2,z+.04),(x+.262,y+.0,z+.045),(x+.262,y+.2,z+.05),(x+.285,y+.235,z+.055)],.008,steel); a.box(x+.262,y-.215,z+.03,.04,.05,.05,steel,.006); a.box(x+.262,y+.1,z+.04,.03,.02,.05,pin,.004)
    for sx in (-1,1):
        for sy in (-1,1): a.cyl(x+sx*.225,y+sy*.225,z+.052,.018,.012,steeld,n=6)
def shell(a,x,y,z,d,w,h,m,t=.009,back=.075): # open metal box facing -X with a real recess
    for s in (-1,1): a.box(x,y+s*(w/2-t/2),z+h/2,d,t,h,m,.002)
    for s in (0,1): a.box(x,y,z+(h-t/2 if s else t/2),d,w-t*2,t,m,.002)
    a.box(x+back/2,y,z+h/2,d-back,w-t*2,h-t*2,hole)
    return x-d/2
def io_parts():
    a=Asset('srv_io'); z=.06; d=.14; x=-.65
    for y in (.64,.5): # stacked USB pairs
        X=shell(a,x,y,z,d,.125,.16,steel); a.box(x-.01,y,z+.08,d-.02,.107,.016,steel,.002)
        for zz in (.04,.115):
            a.box(X+.045,y,z+zz+.012,.07,.088,.014,usb,.002)
            for i in range(4): a.box(X+.032,y-.03+i*.02,z+zz+.004,.04,.009,.003,gold)
            for i in range(5): a.box(X+.058,y-.032+i*.016,z+zz+.0035,.012,.006,.004,gold)
            for s in (-1,1): a.box(X+.018,y+s*.03,z+zz-.0245,.034,.016,.005,steeld,.001,Matrix.Rotation(-.12,4,'Y'))
    y=.35; X=x-d/2 # Ethernet: stepped mouth, sprung contacts, lights
    for s in (-1,1):
        a.box(x,y+s*.0625,z+.08,d,.015,.16,steel,.003); a.box(X+.03,y+s*.0385,z+.122,.056,.033,.02,blk,.001)
        a.box(X+.004,y+s*.0425,z+.142,.014,.024,.016,g1 if s<0 else a1,.002)
    a.box(x,y,z+.156,d,.11,.008,steel,.002); a.box(x,y,z+.008,d,.11,.016,blk,.001); a.box(X+.03,y,z+.142,.056,.058,.02,blk,.001); a.box(x+.045,y,z+.08,d-.09,.11,.144,hole)
    for i in range(8): a.box(X+.05,y-.035+i*.01,z+.034,.07,.0045,.004,gold,0,Matrix.Rotation(-.5,4,'Y'))
    for i in range(9): a.box(X+.045,y-.04+i*.01,z+.02,.07,.002,.012,blk)
    y=.195 # video: flange, D-shaped shell, 15 holes, two hex posts
    a.box(x+.01,y,z+.075,d-.02,.165,.15,steeld,.004); a.box(X+.006,y,z+.075,.012,.17,.15,steel,.004)
    def dee(X0,w,h,dep,m,sl=.012):
        t=bmesh.new(); P=[(-w/2+sl,-h/2),(w/2-sl,-h/2),(w/2,h/2),(-w/2,h/2)]; A=[t.verts.new((-dep/2,p,q)) for p,q in P]; B=[t.verts.new((dep/2,p,q)) for p,q in P]
        t.faces.new(A[::-1]); t.faces.new(B)
        for i in range(4): t.faces.new((A[i],A[(i+1)%4],B[(i+1)%4],B[i]))
        bmesh.ops.recalc_face_normals(t,faces=t.faces); bmesh.ops.bevel(t,geom=[e for e in t.edges if abs((e.verts[0].co-e.verts[1].co).x)>dep*.9],offset=.008,segments=3,affect='EDGES'); a._add(t,m,Matrix.Translation((X0,y,z+.075)))
    dee(X-.008,.108,.068,.026,steel); dee(X-.0095,.098,.058,.026,usb)
    for r in range(3):
        for i in range(5): a.cyl(X-.0227,y-.034+i*.0165+(r%2)*.004,z+.092-r*.017,.0048,.001,hole,'x',10)
    for s in (-1,1): a.cyl(X-.01,y+s*.07,z+.075,.0125,.022,steeld,'x',6,bev=.002); a.cyl(X-.0212,y+s*.07,z+.075,.006,.001,hole,'x',10)
    for i,m in enumerate((jb,jg,jp)): # sound jacks with real holes
        y=.08-i*.075; h=.09
        a.box(x+.02,y,z+h/2,d-.04,.07,h,blk,.004); a.ring(X+.014,y,z+.047,.031,.0135,.03,m,28,'x'); a.ring(X-.003,y,z+.047,.0165,.0125,.006,gold,24,'x'); a.box(X+.026,y,z+h/2,.012,.07,h,blk,.004); a.cyl(X+.0195,y,z+.047,.0133,.002,hole,'x',20)
    return a
def lots(a,z,seed,W,t,b,avoid,n):
    r=random.Random(seed); c=0
    while c<n:
        x,y=r.uniform(-W/2+.1,W/2-.1),r.uniform(b+.06,t-.06)
        if any(abs(x-q[0])<q[2]/2+.02 and abs(y-q[1])<q[3]/2+.02 for q in avoid): continue
        c+=1; v=r.random()<.5; k=r.choice((0,0,1,2)); w,h=(.024,.012) if v else (.012,.024)
        a.box(x,y,z+.007,w,h,.012,solder); a.box(x,y,z+.0085,w*(.6 if v else 1.02),h*(1.02 if v else .6),.014,(tan,smd,blk)[k])
def server_parts():
    a=Asset('srv_parts'); z=.06; a.cull=.2
    socket(a,-.25,.3,z,steel); dimm(a,.17,.3,z,blk,white); dimm(a,.35,.3,z,blue,white)
    sink(a,-.25,.635,z,.5,.085,.15,alu,13,'y'); sink(a,-.545,.3,z,.075,.44,.15,alu,11,'x')
    for i in range(6): a.box(-.44+i*.076,.575,z+.028,.062,.045,.056,ferr,.008); a.box(-.44+i*.076,.575,z+.057,.036,.022,.002,solder)
    for i in range(7): cap(a,-.46+i*.07,-.005,z)
    for i in range(4): cap(a,.455,.62-i*.07,z,.022,.075); 
    atx(a,.63,.36,z,12,ivory); atx(a,-.42,.765,z,2,blk,4,.036)
    pcie(a,-.2,-.215,z,.6,blk,white); pcie(a,-.22,-.58,z,.52,blk,white); m2(a,-.19,-.38,z,.655 if 0 else .61)
    sink(a,.36,-.555,z,.27,.17,.075,alu,8,'x'); 
    a.cyl(-.41,-.4,z+.012,.082,.024,blk,n=28); a.cyl(-.41,-.4,z+.032,.066,.022,steel,n=32,bev=.005); a.box(-.41,-.4,z+.044,.05,.007,.002,steeld); a.box(-.41,-.4,z+.044,.007,.05,.002,steeld); a.box(-.41,-.32,z+.03,.04,.012,.05,steel,.003)
    for i in range(4): sata(a,.645,-.19-i*.072,z,blue if i<2 else blk)
    qfp(a,-.52,-.09,z,.11,.11); qfp(a,-.6,-.3,z,.075,.075,9); qfp(a,.5,-.09,z,.09,.09,10); qfp(a,.02,-.12,z,.05,.09,6); a.box(.0,-.63,z+.03,.0,.0,.0,blk) if 0 else None
    header(a,.13,-.63,z,8); header(a,-.52,-.63,z,5,2,blue); header(a,.45,.765,z,4,1,white); header(a,-.6,-.45,z,5)
    a.box(-.42,-.09,z+.014,.05,.022,.028,steel,.008); a.box(.56,-.6,z+.02,.05,.05,.03,steel,.004); a.cyl(.56,-.6,z+.04,.014,.014,red,n=16)
    for i in range(3): a.box(.5,-.62+i*.03,z+.007,.018,.012,.012,(g1,a1,red)[i])
    for p in ((-.64,.77),(.64,.77),(-.64,-.61),(.64,-.61),(.64,-.02)): screw(a,*p,z,.03)
    av=[(-.25,.3,.6,.5),(.17,.3,.12,1.06),(.35,.3,.12,1.06),(-.25,.62,.55,.2),(-.55,.3,.12,.5),(-.25,0,.56,.09),(.455,.5,.08,.34),(.63,.36,.16,.5),(-.42,.765,.2,.12),(-.65,.3,.18,1),(-.2,-.215,.72,.12),(-.22,-.58,.66,.12),(.2,-.38,.9,.2),(.36,-.555,.3,.2),(-.41,-.4,.2,.2),(.645,-.3,.14,.34),(-.52,-.09,.15,.15),(-.6,-.3,.12,.12),(.5,-.09,.13,.13),(.02,-.12,.09,.13),(.13,-.63,.24,.09),(-.52,-.63,.2,.12),(.45,.765,.15,.08),(-.6,-.45,.16,.08),(-.42,-.09,.08,.05),(.56,-.6,.12,.1),(.0,-.05,.42,.1)]
    lots(a,z,4,1.4,.83,-.67,av,150); return a
def ram(name,D,L,lab,chips,pcbh,style=None):
    a=Asset(name); p=mat('rp_'+name,pcbh,.42,0,.05); 
    # local: x across thickness, y length, z out of the slot
    t=.026; a.box(0,0,.05+(D-.05)/2,t,L,D-.05,p); a.box(0,-L/2-.0+.17,.03,t,.32,.06,p) ; a.box(0,.0+.105+.03,.03,t,L-.42,.06,p)
    lm=mat('l_'+name,'#ffffff',.55,img=f'{OUT}/{lab}') if lab else None
    n=46
    for i in range(n):
        y=-L/2+.025+i*(L-.05)/(n-1)
        if -.105<y<-.06: continue
        for s in (-1,1): a.box(s*(t/2+.001),y,.03,.003,.0115,.05,gold)
    for s in (-1,1):
        R=Matrix.Rotation(s*math.pi/2,4,'Y')
        if not style:
            for i in range(chips):
                y=(i-(chips-1)/2)*(L-.06)/chips; h=(L-.06)/chips; a.box(s*(t/2+.011),y,.05+(D-.05)*.56,.02,h*.8,D*.44,chip,.003); a.cyl(s*(t/2+.0215),y+h*.28,.05+(D-.05)*.56+D*.17,.005,.001,smd,'x',8)
                for k in range(4): a.box(s*(t/2+.004),y-h*.3+k*h*.2,.078,.007,.009,.014,tan if k%2 else smd)
            # the label lies flat over the chips, reading along the stick
            if lab: a.decal(s*(t/2+.0235),.06*s,.05+(D-.05)*.56,L*.46,D*.4,lm,rot=Matrix(((0,0,s,0),(s,0,0,0),(0,1,0,0),(0,0,0,1))))
        else:
            body,acc=style[:2]; a.box(s*(t/2+.016),0,.075+(D-.075)/2,.026,L*.985,D-.075,body,.006)
            for i in range(11): a.box(s*(t/2+.031),(i-5)*L*.078,.1+(D-.1)*.38,.006,L*.03,(D-.1)*.5,style[2],.002,Matrix.Rotation(.5,4,'X'))
            a.box(s*(t/2+.0305),0,D-.035,.005,L*.93,.012,acc,.001); a.decal(s*(t/2+.0355),.22*s,.1+(D-.1)*.38,.13,.13,style[3],rot=Matrix(((0,0,s,0),(s,0,0,0),(0,1,0,0),(0,0,0,1))))
            for e in (-1,1): a.cyl(s*(t/2+.03),e*L*.46,D*.5,.012,.006,steeld,'x',6)
    if style:
        if len(style)>4: a.box(0,0,D+.012,.05,L*.95,.045,style[4],.012,seg=2); [a.box(0,e*L*.3,D+.01,.066,.03,.05,style[1],.005) for e in (-1.55,-.5,.5,1.55)]
        else:
            for i in range(13): a.box(0,(i-6)*L*.074,D+.012,.062,L*.042,.045,style[0],.006)
            a.box(0,0,D-.004,.06,L*.96,.012,style[1],.002)
    return a
if __name__=='__main__':
    objs=[]
    b=quad('srv_pcb',1.4,1.5,.83,.06,f'{OUT}/srv').build(); parts=server_parts().build(); io=io_parts().build()
    r=ram('srv_ram',.3,.86,'lab_srv.png',9,'#17573c').build(); r.location=(3,0,0)
    print('TRIS',{o.name:o['tris'] for o in (b,parts,io,r)})
    m1=bake(b,2048,False); m2_=bake(parts,2048); m3=bake(r,1024); m4=bake(io,1024,ao=.9)
    apply(b,m1); apply(parts,m2_); apply(r,m3); apply(io,m4)
    bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/stage1.blend')
    for x in (.17,.35):
        c=r.copy(); sc.collection.objects.link(c); c.location=(x,.3,.06)
    r.location=(1.0,.1,.1); r.rotation_euler=(0,-math.pi/2,0)
    r.location=(1.05,-.1,.02); r.rotation_euler=(0,-math.pi/2,0)
    scene((.35,-1.5,3.0),(.18,.06,.05),f'{OUT}/r2.jpg',res=(1500,1200),lens=52,exp=.35)
