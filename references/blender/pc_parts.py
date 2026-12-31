# Dev PC: motherboard, tower cases, original and upgrade parts. Run labels.py first.
# Parts use slot space (X out of the board, Y up); X = 0 is the top of the board. Cases use the tower's own space.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from server_parts import *
import server_parts as sp, board as B
CONV=Matrix(((0,0,-1,0),(0,1,0,0),(1,0,0,0),(0,0,0,1)))
def moved(a,M,fn): # run fn, then move what it added; M acts in slot space
    n=len(a.bm.verts); fn(); a.bm.verts.ensure_lookup_table(); Q=CONV@M@CONV.inverted()
    for v in a.bm.verts[n:]: v.co=Q@v.co
def rename(a,n): a.name=n; return a
TX=lambda x,y,z:Matrix.Translation((x,y,z))
def pcboard():
    a=Asset('pc_board'); z=.06; a.cull=.2; tanp=mat('tanp','#6d4a34',.5,0,.15)
    q=mat('pcp','#ffffff',maps=f'{OUT}/pc'); a.decal(0,0,z,1.6,1.75,q); a.box(0,0,z-.0185,1.6,1.75,.035,mat('pcedge','#3a4a26',.6))
    B.socket(a,-.35,.37,z,B.ivory); B.dimm(a,.4,.37,z,blk,B.white,.8); B.dimm(a,.55,.37,z,blk,B.white,.8); B.atx(a,.725,.4,z,10,ivory)
    for y in (-.3,-.46): B.pcie(a,-.34,y,z,.62,B.white,B.white)
    B.pcie(a,-.0,-.65,z,.56,tanp,tanp); B.sink(a,.4,-.33,z,.27,.2,.09,alu,9,'x')
    a.cyl(.25,-.12,z+.012,.082,.024,blk,n=28); a.cyl(.25,-.12,z+.032,.066,.022,steel,n=32,bev=.005); a.box(.25,-.12,z+.044,.05,.007,.002,steeld); a.box(.25,-.12,z+.044,.007,.05,.002,steeld)
    for i in range(7): B.cap(a,-.6+i*.085,.72,z,.03,.11)
    for i in range(4): B.cap(a,.0+i*.075,-.02,z,.026,.09)
    for i in range(3): B.cap(a,.25,.72-i*.08,z,.026,.09)
    for i in range(3): a.cyl(-.52+i*.14,.82,z+.03,.05,.045,ferr_,n=18); a.ring(-.52+i*.14,.82,z+.03,.053,.028,.05,copper,18)
    for i in range(2): B.sata(a,.72,-.5-i*.09,z,red) 
    B.header(a,.45,-.62,z,14); B.header(a,.45,-.75,z,12,2,blk); B.header(a,-.1,.8,z,3,1,B.white)
    B.qfp(a,-.05,-.12,z,.1,.1); B.qfp(a,.1,-.4,z,.13,.09,8); B.qfp(a,.62,-.1,z,.09,.09,10); B.qfp(a,.05,.55,z,.08,.08,8)
    for p in ((-.74,.81),(.74,.81),(-.74,-.81),(.74,-.81),(.74,.0)): B.screw(a,*p,z,.03)
    av=[(-.35,.37,.56,.56),(.475,.37,.3,1),(.725,.4,.16,.5),(-.34,-.38,.76,.3),(0,-.65,.7,.13),(.4,-.33,.32,.24),(.25,-.12,.2,.2),(-.3,.75,.7,.24),(.1,-.02,.4,.1),(.25,.64,.1,.3),(.72,-.55,.16,.2),(.45,-.68,.5,.24),(-.05,-.12,.15,.15),(.1,-.4,.18,.14),(.62,-.1,.13,.13),(.05,.55,.12,.12),(-.75,.4,.2,1.1),(-.02,-.05,.44,.1)]
    B.lots(a,z,9,1.6,.875,-.875,av,120); return a
ferr_=mat('ferr2','#4a5a3a',.6,0,.2)
def pcio():
    a=rename(B.io_parts(),'pc_io'); a.bm.verts.ensure_lookup_table()
    for v in a.bm.verts: v.co.x-=.1
    x=-.75; z=.06; d=.14 # keyboard and mouse
    a.box(x+.01,.78,z+.08,d-.02,.12,.16,steeld,.004)
    pur,grn=mat('ps2p','#6d58a8',.45),mat('ps2g','#4fa866',.45)
    for i,m in enumerate((grn,pur)):
        zz=z+.042+i*.077; X=x-d/2; a.cyl(X+.006,.78,zz,.036,.02,m,'x',24); a.ring(X-.005,.78,zz,.036,.029,.01,steel,24,'x')
        for k in range(6): an=k/6*2*math.pi+.5; a.cyl(X-.0045,.78+.018*math.cos(an),zz+.018*math.sin(an),.0042,.001,hole,'x',8)
        a.box(X-.0045,.78,zz,.001,.008,.014,hole)
    return a
# ---- cooling
def finblock(a,x0,x1,w,h,n,m):
    a.b(x0+.02,0,0,.04,w,h,m,.004)
    for i in range(n): a.b((x0+x1)/2+.02,0,-h/2+h/n*(i+.5),x1-x0-.04,w,h/n*.42,m)
def topfan(a,X,r,blade,frame,n=7,ringm=None):
    h=r+.022
    def go():
        for s in (-1,1): a.b(s*h,0,0,.018,2*h,.085,frame,.005); a.b(0,s*h,0,2*h,.018,.085,frame,.005)
        a.o(0,0,.036,r+.04,r+.003,.012,frame,'z',36)
        if ringm: a.o(0,0,.043,r+.03,r+.006,.006,ringm,'z',36)
        for sx in (-1,1):
            for sy in (-1,1): a.b(sx*(h-.03),sy*(h-.03),.036,.07,.07,.012,frame,.004); screw(a,sx*(h-.03),sy*(h-.03),.042,'z',1,.018,steeld)
        a.f(0,0,0,r,.065,blade,frame,(0,0,1),n,lm('lab_fan')); a.b(0,0,-.05,2*h-.02,2*h-.02,.01,hole)
    moved(a,TX(X,0,0)@Matrix.Rotation(math.pi/2,4,'Y'),go)
def clips(a,w,X):
    for s in (-1,1): a.t([(.05,s*(w/2+.03),0),(.12,s*(w/2+.04),0),(X,s*(w/2+.01),0)],.012,steel,6,3); a.b(.05,s*(w/2+.035),0,.03,.04,.07,steel,.004)
def cpu_old():
    a=S('pc_cpu_old'); finblock(a,.055,.25,.42,.42,11,alu); topfan(a,.3,.17,fanb,fanf); clips(a,.42,.2); a.t([(.3,.15,-.2),(.24,.22,-.26),(.1,.3,-.24),(.05,.38,-.2)],.012,red,6,4); return a
def cpu_basic():
    a=S('pc_cpu_basic'); a.c(.09,0,0,.13,.07,copper,'x',28); 
    for i in range(28): an=i/28*2*math.pi; a.b(.21,.185*math.cos(an),.185*math.sin(an),.2,.17,.012,alu,0,Matrix.Rotation(an,4,'Z'))
    a.c(.21,0,0,.11,.2,alu,'x',28); topfan(a,.36,.225,mat('bblade','#5f9fd0',.4),fanf,9)
    for sx in (-1,1):
        for sy in (-1,1): a.c(.2,sx*.235,sy*.235,.018,.3,steeld,'x',10); a.c(.075,sx*.235,sy*.235,.035,.03,blk,'x',14)
    a.t([(.34,.2,-.24),(.24,.28,-.28),(.08,.33,-.26)],.012,blk,6,4); return a
def cpu_pro():
    keep=(sp.blade2,sp.fanf,sp.blk); sp.blade2=mat('oblade','#d9822f',.4,0,.08); a=rename(sp.cooler(),'pc_cpu_pro'); sp.blade2=keep[0]; a.bm.verts.ensure_lookup_table()
    for v in a.bm.verts: v.co.z=v.co.z+.04 
    return a
# ---- graphics cards: board flat at Y=-.12, cooler underneath, bracket at +Z
def gbase(a,z0,z1,pm,slots,ports=True):
    Y=-.12; a.b(.235,Y,(z0+z1)/2,.39,.018,z1-z0,pm,.002); a.b(.02,Y,0,.05,.018,.5,pm)
    for i in range(30):
        if i!=8:
            for s in (-1,1): a.b(.018,Y+s*.0095,-.235+i*.0162,.036,.001,.01,gold)
    h=.05+.155*slots; yc=Y+.03-h/2; a.b(.24,yc,.82,.6,h,.012,steel,.002); a.b(.545,Y-.01,.80,.012,.1,.06,steel,.002); a.b(.235,Y+.012,.76,.34,.03,.11,steeld)
    def out(X,w,m,inner): a.b(X,Y+.02,.826,w,.058,.012,m,.003); a.b(X,Y+.02,.8325,w-.022,.034,.002,hole); a.b(X,Y+.02,.834,w-.045,.01,.002,inner)
    if ports: 
        for X in (.09,.235,.38): out(X,.12,steeld,gold)
    else: out(.13,.16,B.blue,gold); out(.34,.12,steeld,gold)
    for k in range(slots-1): [a.b(.06+j*.05,Y-.17-k*.155,.827,.03,.06,.002,hole) for j in range(9)]
def gpu_old():
    a=S('pc_gpu_old'); grn=mat('ggrn','#2c6a40',.42,0,.06); gbase(a,-.42,.76,grn,1,False); Y=-.111
    def go(): finblock(a,0,.09,.24,.24,8,alu)
    moved(a,TX(.23,Y,.18)@Matrix.Rotation(math.pi/2,4,'Z'),go)
    for z in (-.12,-.26): 
        for X in (.14,.31): a.b(X,Y+.012,z,.1,.022,.1,chip,.003)
    for i in range(5): a.c(.38,Y+.03,-.02+i*.1,.018,.06,B.capb,'y',12); a.c(.38,Y+.0605,-.02+i*.1,.015,.002,solder,'y',12)
    for i in range(14): a.b(.09+(i%4)*.09,Y+.006,.36+(i//4)*.08,.012,.012,.022,(tan,smd)[i%2])
    a.b(.4295,-.12,.16,.002,.017,.4,B.white); return a
def gcard(name,z0,z1,fans,r,shroud,accent,blade,lab,slots,thick,back):
    a=S(name); gbase(a,z0,z1,mat('gblk','#17191c',.45,0,.05),slots); Yt=-.135; L=z1-z0; zc=(z0+z1)/2; Yb=Yt-thick
    a.b(.25,Yt-.03,zc,.36,.05,L-.04,alu); 
    for i in range(int(L/.028)): a.b(.25,Yt-thick*.45,z0+.03+i*.028,.36,thick*.6,.007,alu)
    a.panel('y',Yb+.018,.036,.04,.47,z0,z1,[(.255-r-.012,.255+r+.012,c-r-.012,c+r+.012) for c in fans],shroud)
    for s,X in ((-1,.045),(1,.465)): a.b(X,Yt-thick/2-.0,zc,.018,thick*.96,L,shroud,.006)
    for z in (z0+.008,z1-.008): a.b(.255,Yt-thick/2,z,.42,thick*.96,.016,shroud,.005)
    for c in fans:
        a.f(.255,Yb+.05,c,r,.05,blade,fanf,(0,-1,0),9,lm('lab_fan')); a.o(.255,Yb+.004,c,r+.03,r+.004,.014,accent,'y',40)
        for sx in (-1,1):
            for sz in (-1,1): a.b(.255+sx*r*.86,Yb+.018,c+sz*r*.86,r*.55,.034,r*.55,shroud,0,Matrix.Rotation(math.pi/4,4,'Y')); screw(a,.255+sx*r*.98,Yb,c+sz*r*.98,'y',-1,.014,steeld)
    a.d(.4748,Yt-thick*.5,zc,(0,0,-1),(0,1,0),min(L*.62,thick*4.8),min(L*.62,thick*4.8)/8,lm(lab)); a.b(.476,Yb+.03,zc,.006,.014,L*.94,accent,.002)
    a.b(.25,-.105,zc,.4,.012,L-.03,back,.003) # backplate, seen from above
    a.d(.26,-.0985,zc+.12,(0,0,-1),(-1,0,0),.64,.08,lm(lab)); [a.b(.26,-.0986,z0+.08+k*.045,.26,.002,.018,hole) for k in range(5)]
    for X in (.09,.41):
        for z in (z0+.06,z1-.06): screw(a,X,-.099,z,'y',1,.016,steeld)
    if slots>1 or len(fans)>1: a.b(.44,-.108,z0+.2,.06,.05,.2,blk,.004); [a.b(.472,-.108+s*.012,z0+.128+k*.036,.002,.016,.022,hole) for k in range(5) for s in (-1,1)]
    return a
def gpu_basic(): return gcard('pc_gpu_basic',-.35,.76,(.2,),.165,mat('gshb','#7f878f',.45,.2,.25),mat('gab','#6ea8d8',.4),fanb,'lab_gb',2,.2,mat('gbb','#3b4046',.45,.5))
def gpu_pro(): return gcard('pc_gpu_pro',-.62,.76,(-.27,.4),.17,mat('gshp','#25282d',.42,.2,.25),mat('gap','#e08a3a',.35),mat('gblp','#3a3e44',.42),'lab_gp',2,.22,mat('gbp','#2c3036',.4,.7,brushed='x'))
def gpu_elite(): return gcard('pc_gpu_elite',-.78,.76,(-.52,-.01,.5),.172,mat('gshe','#17181c',.35,.3,.2),mat('gae','#a068f0',.3),mat('gble','#55506a',.3,.2),'lab_ge',2,.25,mat('gbe','#22232a',.35,.8,brushed='x'))
def ram_old(): return B.ram('pc_ram_old',.21,.76,'lab_old.png',4,'#2c6a40')
def ram_basic(): return B.ram('pc_ram_basic',.25,.76,'lab_ram16.png',8,'#17573c')
def ram_pro(): return B.ram('pc_ram_pro',.27,.76,None,8,'#17191c',(mat('rpb','#30343a',.4,.7,.1,brushed='y'),mat('rpa','#e08a3a',.35),mat('rpf','#464b52',.4,.7),lm('lab_rp')))
def ram_elite(): return B.ram('pc_ram_elite',.29,.76,None,8,'#17191c',(mat('reb','#1d1e23',.32,.8,.1,brushed='y'),mat('rea','#a068f0',.3),mat('ref','#3a3a46',.35,.8),lm('lab_re'),mat('rel','#d9c8ff',.25)))
# ---- tower, in its own space: ports at +X, open side at -Z, floor at Y=-1.39
def tower(office=False):
    a=S('pc_case_office' if office else 'pc_case')
    if office: sh,bz,dk,inn=mat('osh','#2c2f34',.45,.2,.3,.03),mat('obz','#1f2125',.4,0,.3),mat('odk','#121316',.5),mat('oin','#3a3e44',.45,.6,.15,.04)
    else: sh,bz,dk,inn=mat('bsh','#c9bf9f',.55,0,.35,.05,rust=.16),mat('bbz','#c2b792',.5,0,.4,.07),mat('bdk','#4a463c',.6),mat('bin','#a8aaa6',.42,.8,.12,.06,brushed='y')
    a.b(0,-.04,.0,1.98,2.62,.03,inn); a.b(0,1.295,-.47,2,.03,1,sh,.006); a.b(0,-1.31,-.47,2,.03,1,sh,.006)
    a.b(-.975,-.01,-.47,.03,2.6,1,inn)
    for x in (-.75,.75):
        for z in (-.12,-.82): a.b(x,-1.357,z,.2,.066,.14,rub,.012)
    for y in (1.268,-1.283): a.b(0,y,-.955,1.95,.05,.02,sh,.004)
    for x in (-.95,.965): a.b(x,-.01,-.955,.05,2.56,.02,sh,.004)
    for y,z in ((.77+.33,-.575),(.77+.33,.905),(-.48,-.575),(-.48,.905)): a.c(z,y,-.04,.03,.05,gold,'z',6)
    for y in (1.16,-.58): a.b(-.05,y,-.022,1.7,.03,.014,inn,.004)
    for y in (-.3,.35,.95): a.b(-.8,y,-.018,.1,.22,.006,hole); a.o(-.8,y,-.018,.001,.0005,.001,hole)
    def rear():
        IO=(.055,.262,.21,1.18); PS=(.05,.87,-1.265,-.6); FN=(.42,.9,.48,.98); SL=[(.09,.72,y-.042,y+.042) for y in (.03,-.13,-.32,-.47)]
        a.panel('z',.985,.03,-.03,.97,-1.325,1.28,[IO,PS,FN]+SL,galv if not office else inn)
        for y in (.03,-.13,-.47): a.b(.405,y,.99,.62,.078,.012,galv,.003); [a.b(.14+k*.053,y,.9965,.026,.04,.002,hole) for k in range(11)]
        for y in (.03,-.13,-.32,-.47): screw(a,.78,y,1.0,'z',1,.022)
        fanunit(a,.66,.73,.9,.2,-1,fanb); guard(a,.66,.73,.99,.19,1)
        a.d(.62,1.12,1.0006,(1,0,0),(0,1,0),.5,.2,lm('perf_psu',.45,.6))
        for x,y in ((.0,1.24),(.93,1.24),(.93,-.58),(0,-.58),(.93,-1.29)): screw(a,x,y,1.0,'z',1,.02)
        # power supply face
        ix,iy=.235,-.78; fx,fy=.62,-.93
        a.panel('z',.99,.014,.05,.87,-1.265,-.6,[(ix-.155,ix+.155,iy-.1,iy+.1),(fx-.18,fx+.18,fy-.18,fy+.18)],sp.psu)
        inlet(a,ix,iy,.997); rocker(a,ix,-1.03,.997); a.f(fx,fy,.93,.172,.06,fanb,fanf,(0,0,1),9); a.b(fx,fy,.88,.38,.38,.01,hole); guard(a,fx,fy,1.003,.17,1)
        for x in (.09,.83):
            for y in (-1.23,-.635): screw(a,x,y,.997,'z',1,.02)
    moved(a,Matrix.Rotation(math.pi/2,4,'Y'),rear)
    # power supply body and its label
    a.b(.55,-.932,-.46,.87,.66,.8,sp.psu,.006); a.d(.55,-.95,-.8615,(-1,0,0),(0,1,0),.72,.36,lm('lab_psu2' if not office else 'lab_psu')); 
    for x in (.16,.94):
        for y in (-1.22,-.64): screw(a,x,y,-.86,'z',-1,.018)
    a.b(.4,-.592,-.46,1.2,.016,.88,inn,.003)
    # hard drive in a small cage
    a.b(-.55,-1.12,-.5,.62,.2,.56,steeld,.008); a.b(-.55,-1.245,-.5,.68,.02,.7,inn); a.b(-.23,-1.13,-.5,.014,.26,.66,inn); a.b(-.86,-1.13,-.5,.014,.26,.66,inn)
    a.d(-.55,-1.0195,-.5,(-1,0,0),(0,0,1),.4,.4,lm('lab_hdd')); a.b(-.55,-1.12,-.782,.5,.12,.006,B.capb if 0 else mat('hpcb','#1f5b3a',.45)); a.b(-.42,-1.16,-.8,.2,.05,.04,blk,.004)
    # wires: main power, plus a grey ribbon to the drive
    for r in range(2):
        for i in range(8):
            q=(i-3.5)/3.5; y=.73+q*.15; lx=.30; x=-.56+(r-.5)*.046; m=wires[(i*3+r*5)%8]
            a.t([(.13,-.8+r*.05,-.34-i*.022),(.02,-.78+r*.05,-.34-i*.022),(-.45,-.62+r*.04+q*.02,-.4-i*.012),(-.76-r*.03,-.25,-.38-i*.012),(-.8-r*.03,.3+q*.04,-.36-q*.03),(-.74,y-.03,-.42+r*.02),(x,y,-.4),(x,y,-.25)],.0155,m,5,4)
    a.b(-.56,.73,-.2,.1,.4,.11,ivory,.006)
    rib=mat('rib','#b9b7ae',.6); [a.t([(-.45+k*.0125,-1.16,-.82),(-.45+k*.0125,-1.1,-.9),(-.4+k*.0125,-.8,-.88),(-.33+k*.0125,-.52,-.5),(-.33+k*.0125,-.4,-.2)],.0068,rib if k else red,4,4) for k in range(12)]
    # front bezel, facing -X
    def front():
        c=-.47; a.b(c,-.02,1.0,1.0,2.62,.05,bz,.018); 
        a.b(c,.98,1.03,.86,.26,.03,bz,.01); a.b(c,1.0,1.046,.8,.13,.012,sh,.006); a.b(c,.91,1.047,.8,.006,.006,dk); a.d(c-.02,1.04,1.0525,(1,0,0),(0,1,0),.4,.05,lm('lab_cd')) if not office else None
        a.c(c+.33,.945,1.05,.014,.02,dk,'z',12); a.b(c-.34,.945,1.05,.05,.02,.01,g1,.002)
        a.b(c,.68,1.03,.86,.26,.03,bz,.01); a.b(c,.7,1.047,.7,.02,.006,hole); a.b(c+.28,.64,1.05,.09,.035,.016,sh,.004); a.b(c-.3,.64,1.047,.03,.012,.006,mat('leda','#f0b050',.3)); a.b(c,.7,1.05,.16,.05,.01,dk,.004)
        a.d(c,.42,1.0258,(1,0,0),(0,1,0),.72,.135,lm('lab_office' if office else 'lab_home'))
        a.o(c+.28,.12,1.03,.1,.08,.02,dk,'z',28); a.c(c+.28,.12,1.035,.076,.03,sh,'z',28,bev=.008); a.o(c+.28,.12,1.051,.03,.022,.002,dk,'z',18); a.b(c+.28,.145,1.051,.009,.03,.003,dk)
        a.c(c+.28,-.06,1.03,.03,.02,dk,'z',16); a.b(c-.1,.14,1.028,.06,.022,.008,g1,.002); a.b(c-.1,.08,1.028,.06,.022,.008,mat('leda','#f0b050',.3),.002)
        for i in range(12): a.b(c,-.28-i*.07,1.027,.7,.026,.006,hole)
        if not office: a.d(c-.24,-.02,1.0258,(.98,.17,0),(-.17,.98,0),.22,.22,lm('lab_potato'))
        a.b(c,-1.24,1.03,.9,.07,.03,bz,.01)
    moved(a,Matrix.Rotation(-math.pi/2,4,'Y'),front); return a
def tower_office(): return tower(True)
SIZES={'pc_board':2048,'pc_io':1024,'pc_case':2048,'pc_case_office':2048,'pc_cpu_old':512,'pc_cpu_basic':1024,'pc_cpu_pro':1024}
FILES={'PcBoard':['pc_board','pc_io'],'PcCase':['pc_case'],'PcCaseOffice':['pc_case_office'],'PcOldParts':['pc_cpu_old','pc_ram_old','pc_gpu_old'],'PcCpus':['pc_cpu_basic','pc_cpu_pro'],'PcGpus':['pc_gpu_basic','pc_gpu_pro','pc_gpu_elite'],'PcRams':['pc_ram_basic','pc_ram_pro','pc_ram_elite']}
if __name__=='__main__':
    only=[a[5:] for a in sys.argv if a.startswith('only=')]; files={f:n for f,n in FILES.items() if not only or f in only}; want={n for v in files.values() for n in v}
    objs={}
    for fn in (pcboard,pcio,tower,tower_office,cpu_old,cpu_basic,cpu_pro,gpu_old,gpu_basic,gpu_pro,gpu_elite,ram_old,ram_basic,ram_pro,ram_elite):
        o=fn().build()
        if o.name not in want: bpy.data.objects.remove(o); continue
        objs[o.name]=o; print('TRIS',o.name,o['tris'])
    if 'check' in sys.argv: sys.exit()
    meta={}
    for n,o in objs.items():
        for q in objs.values(): q.hide_render=q is not o
        apply(o,bake(o,SIZES.get(n,1024 if 'gpu' in n else 512)))
    for q in objs.values(): q.hide_render=False
    for f,ns in files.items():
        for o in bpy.data.objects: o.select_set(o.name in ns)
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/{f}.glb',export_format='GLB',use_selection=True,export_yup=True)
        for n in ns: meta[n]=[sum(c[i] for c in objs[n].bound_box)/8 for i in range(3)]
    J=f'{OUT}/pc_parts.json'; json.dump({**(json.load(open(J)) if os.path.exists(J) else {}),**meta},open(J,'w'))
    if only: sys.exit()
    SL=Matrix(((0,0,1),(0,1,0),(-1,0,0))).to_4x4() # slot axes in tower space: X -> -Z, Z -> +X
    def put(o,pos,flat=True): o.matrix_world=CONV@TX(*pos)@(SL if flat else Matrix())@CONV.inverted()
    def rig(dx,case,cpu,ram,gpu,first):
        put(objs[case],(dx,0,0),False)
        for n,p in (('pc_board',(.165,.33,0)),('pc_io',(.165,.33,0)),(cpu,(.515,.7,-.06)),(ram,(-.235,.7,-.06)),(gpu,(.165,-.2,-.06))):
            o=objs[n]
            if n in ('pc_board','pc_io') and not first: o=o.copy(); sc.collection.objects.link(o)
            put(o,(p[0]+dx,p[1],p[2]))
    rig(0,'pc_case','pc_cpu_old','pc_ram_old','pc_gpu_old',True); rig(2.9,'pc_case_office','pc_cpu_pro','pc_ram_elite','pc_gpu_elite',False)
    for i,n in enumerate(('pc_gpu_basic','pc_gpu_pro','pc_cpu_basic','pc_ram_basic','pc_ram_pro')): put(objs[n],(-2.2-(i//3)*.9,.9-(i%3)*.95,-.1))
    bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/pc.blend')
