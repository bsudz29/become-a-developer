# Server CPU, cooler, NVMe drive, power supply, and case, in slot space: X out of the board, Y up, Z = -Blender x.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
import json
AX={'x':'z','y':'y','z':'x'}
class S(Asset):
    def b(s,X,Y,Z,sX,sY,sZ,m,bev=0,rot=None): s.box(-Z,Y,X,sZ,sY,sX,m,bev,rot)
    def c(s,X,Y,Z,r,h,m,axis='x',n=20,**k): s.cyl(-Z,Y,X,r,h,m,AX[axis],n,**k)
    def o(s,X,Y,Z,r,ri,h,m,axis='x',n=28): s.ring(-Z,Y,X,r,ri,h,m,n,AX[axis])
    def t(s,pts,r,m,n=8,sub=4): s.tube([(-p[2],p[1],p[0]) for p in pts],r,m,n,sub)
    def d(s,X,Y,Z,right,up,w,h,m): # right/up: slot-space unit vectors as read by the viewer
        f=lambda v:Vector((-v[2],v[1],v[0])); R,U=f(right),f(up); N=R.cross(U); M=Matrix((R,U,N)).transposed().to_4x4(); s.decal(-Z,Y,X,w,h,m,rot=M)
    def f(s,X,Y,Z,r,dep,blade,hub,face,n=9,lab=None): # face: slot-space direction the front points
        v=Vector((-face[2],face[1],face[0])); s.fan(-Z,Y,X,r,dep,blade,hub,n,rot=v.to_track_quat('Z','Y').to_matrix().to_4x4(),lab=lab)
    def panel(s,axis,pos,t,u0,u1,v0,v1,holes,m,bev=.003): # sheet with rectangular openings; axis z:(X,Y) x:(Z,Y) y:(X,Z)
        us=sorted({u0,u1,*[h[0] for h in holes],*[h[1] for h in holes]})
        for a,b in zip(us,us[1:]):
            cuts=sorted((h[2],h[3]) for h in holes if h[0]<(a+b)/2<h[1]); y=v0
            for c0,c1 in cuts+[(v1,v1)]:
                if c0-y>1e-4:
                    u,v,w,h=(a+b)/2,(y+c0)/2,b-a,c0-y
                    if axis=='z': s.b(u,v,pos,w,h,t,m,0)
                    elif axis=='x': s.b(pos,v,u,t,h,w,m,0)
                    else: s.b(u,pos,v,w,t,h,m,0)
                y=max(y,c1)
P=lambda n:f'{OUT}/{n}.png'
blk=mat('blk','#1c1e21',.55,0,.25); hole=mat('hole','#08090a',.85); gold=mat('gold','#d8a441',.28,1); steel=mat('steel','#b9bec4',.32,1,brushed='x'); steeld=mat('steeld','#7d838a',.4,1); alu=mat('alu','#a4abb2',.34,1,brushed='y'); copper=mat('copper','#b9714a',.3,1); nickel=mat('nickel','#c6cacd',.26,1); chip=mat('chip','#191a1c',.6,0,.3); pcb=mat('pcbg','#16543a',.42,0,.05); pcbk=mat('pcbk','#16181c',.45,0,.05); tan=mat('tan','#a8875a',.6); smd=mat('smd','#3a3b3d',.5); solder=mat('solder','#c9ced3',.25,1); fanb=mat('fanb','#3b4046',.45,0,.08); fanf=mat('fanf','#22252a',.55,0,.2); blade2=mat('blade2','#3d8f86',.4,0,.08); ivory=mat('ivory','#e4dcc4',.5,0,.15); red=mat('red','#b23a30',.4)
coat=mat('coat','#3a3f46',.5,.15,.35,.03); coatl=mat('coatl','#555b63',.5,.2,.35,.03); galv=mat('galv','#9aa0a5',.42,.85,.12,.08,brushed='y'); plast=mat('plast','#1a1c20',.42,0,.3); rub=mat('rub','#0f1012',.85,0,.2); psu=mat('psu','#5c6268',.42,.7,.3,.04); teal=mat('teal','#46a595',.4)
def lm(n,r=.5,me=0): m=mat('L'+n,'#fff',r,me,img=P(n)); return m
wires=[mat('w'+c[1:],c,.55) for c in ('#1f2023','#b0382f','#d8a93a','#d9772f','#1f2023','#2e6bb0','#1f2023','#b0382f')]
def screw(a,X,Y,Z,axis,sgn,r=.026,m=None):
    m=m or steel; e={'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}[axis]; q=lambda k:(X+e[0]*sgn*k,Y+e[1]*sgn*k,Z+e[2]*sgn*k)
    a.c(*q(.006),r,.012,m,axis,14,bev=.003); L=r*1.2; T=.006
    for i in (0,1):
        sz=[T,T,T]; o=[k for k in range(3) if not e[k]]; sz[o[i]]=L; sz['xyz'.index(axis)]=.002; a.b(*q(.0125),*sz,hole)
def cpu():
    a=S('srv_cpu'); a.b(.043,0,0,.014,.368,.368,pcb,.002); a.b(.063,0,0,.028,.29,.29,nickel,.012); a.b(.052,0,0,.008,.33,.31,nickel,.003)
    a.d(.0775,0,0,(0,0,-1),(0,1,0),.255,.255,lm('lab_cpu',.36,.85))
    for i in range(6):
        for s in (-1,1): a.b(.053,-.11+i*.044,s*.17,.008,.02,.012,tan if i%2 else smd); a.b(.053,s*.174,-.11+i*.044,.008,.01,.02,solder)
    a.b(.0505,-.165,.165,.002,.024,.024,gold); return a
def cooler():
    a=S('srv_cooler'); a.b(.022,0,-.03,.044,.33,.33,copper,.006); a.b(.055,0,-.03,.03,.3,.36,alu,.006)
    for s in (-1,1): a.b(.05,s*.225,-.03,.016,.12,.07,steel,.004); screw(a,.058,s*.255,-.03,'x',1,.03); a.c(.036,s*.255,-.03,.02,.03,steeld)
    for i in range(24): X=.135+i*.0178; a.b(X,0,.0,.005,.58,.34,alu)
    for s in (-1,1): a.b(.34,s*.2905,.0,.42,.006,.06,alu); 
    ys=(-.2,-.07,.07,.2)
    for i,y in enumerate(ys):
        for s in (-1,1): Z=.0+s*.095; a.t([(.05,y*.55,Z*.4),(.07,y*.7,Z*.8),(.11,y,Z),(.2,y,Z),(.565,y,Z)],.021,nickel,10,3); a.c(.572,y,Z,.0205,.018,nickel,'x',14,r2=.006)
    a.b(.558,0,0,.008,.585,.345,blk,.003); a.d(.5632,0,0,(0,0,-1),(0,1,0),.12,.12,lm('lab_cool',.4,.4))
    Z=-.232 # fan on the intake side
    for s in (-1,1): a.b(.32+s*.245,0,Z,.02,.51,.105,fanf,.006); a.b(.32,s*.245,Z,.51,.02,.105,fanf,.006)
    a.o(.32,0,Z-.044,.262,.226,.014,fanf,'z',36); a.o(.32,0,Z+.044,.262,.226,.014,fanf,'z',36)
    for sx in (-1,1):
        for sy in (-1,1): a.b(.32+sx*.212,sy*.212,Z-.044,.07,.07,.014,fanf,.006); a.b(.32+sx*.212,sy*.212,Z+.044,.07,.07,.014,fanf); screw(a,.32+sx*.215,sy*.215,Z-.052,'z',-1,.018,steeld)
    a.f(.32,0,Z,.224,.075,blade2,fanf,(0,0,-1),9,lm('lab_fan'))
    for k in range(3): an=k*2*math.pi/3+.4; a.t([(.32,0,Z+.046),(.32+.23*math.cos(an),.23*math.sin(an),Z+.046)],.01,fanf,6,1)
    for s in (-1,1): a.t([(.1,s*.27,-.17),(.13,s*.27,-.2),(.3,s*.27,-.2),(.5,s*.27,-.2),(.54,s*.27,-.17)],.007,steel,6,3)
    a.t([(.52,.24,Z),(.5,.33,Z-.02),(.3,.4,Z+.02),(.12,.42,Z+.0)],.012,blk,6,4); return a
def drive():
    a=S('srv_drive'); X=.034; z0,z1=.27,-.53; a.b(X,0,(z0+z1)/2,.014,.18,z0-z1,pcbk,.002)
    a.b(X,0,z0+.012,.0145,.15,.03,pcbk); 
    for i in range(15): 
        for s in (-1,1):
            if i not in (4,): a.b(X+s*.0075,-.07+i*.01,z0+.008,.001,.006,.036,gold)
    a.b(X+.018,0,.17,.022,.13,.13,chip,.003); a.b(X+.018,0,.03,.022,.14,.1,chip,.003); a.b(X+.02,0,-.16,.026,.145,.19,chip,.003); a.b(X+.02,0,-.37,.026,.145,.19,chip,.003)
    a.d(X+.0345,0,-.15,(0,0,-1),(0,1,0),.62,.155,lm('lab_nvme',.42)); a.b(X+.0325,0,-.15,.003,.158,.625,blk)
    for i in range(12): a.b(X+.011,-.075+(i%2)*.15,.23-i*.025,.01,.012,.018,(tan,smd)[i%2])
    a.o(X,0,z1+.004,.04,.022,.016,gold,'x',20); screw(a,X+.008,0,z1+.004,'x',1,.034); return a
def inlet(a,ix,iy,z): # power socket facing +Z, front face at z
    a.panel('z',z-.003,.03,ix-.16,ix+.16,iy-.112,iy+.112,[(ix-.125,ix+.125,iy-.08,iy+.08)],plast); a.b(ix,iy,z-.094,.27,.18,.01,hole)
    for s in (-1,1): a.b(ix+s*.13,iy,z-.05,.01,.17,.09,plast); a.b(ix,iy+s*.085,z-.05,.27,.01,.09,plast)
    for x,y in ((-.06,-.01),(.06,-.01),(0,.03)): a.b(ix+x,iy+y,z-.05,.014,.05,.08,nickel,.002)
def rocker(a,x,y,z):
    a.b(x,y,z+.005,.2,.12,.012,plast,.004); a.b(x,y,z+.012,.15,.075,.03,red,.008); a.b(x-.04,y,z+.0275,.006,.035,.001,ivory); a.o(x+.04,y,z+.0275,.018,.012,.001,ivory,'z',16)
def fanunit(a,X,Y,Z,r,face,blade,wires_=True):
    f=face; h=r+.03
    for s in (-1,1): a.b(X+s*h,Y,Z,.02,2*h,.1,fanf,.005); a.b(X,Y+s*h,Z,2*h,.02,.1,fanf,.005)
    a.o(X,Y,Z+.045*f,r+.05,r+.004,.012,fanf,'z',36)
    for sx in (-1,1):
        for sy in (-1,1): a.b(X+sx*(h-.035),Y+sy*(h-.035),Z+.045*f,.09,.09,.012,fanf,.005); screw(a,X+sx*(h-.035),Y+sy*(h-.035),Z+.051*f,'z',f,.02,steeld)
    a.f(X,Y,Z,r,.075,blade,fanf,(0,0,f),9,lm('lab_fan') if r>.2 else None)
    for k in range(4): an=k*math.pi/2+.5; a.t([(X,Y,Z-.04*f),(X+r*1.05*math.cos(an),Y+r*1.05*math.sin(an),Z-.04*f)],.011 if r>.2 else .007,fanf,6,1)
def guard(a,X,Y,Z,r,f):
    n=4 if r<.2 else 5
    for k in range(1,n+1): q=r*k/n; a.o(X,Y,Z,q+.006,q-.006,.012,steel,'z',28)
    for k in range(4): an=math.pi/4+k*math.pi/2; a.t([(X,Y,Z-.004*f),(X+r*1.25*math.cos(an),Y+r*1.25*math.sin(an),Z-.004*f)],.007,steel,6,1); screw(a,X+r*1.27*math.cos(an),Y+r*1.27*math.sin(an),Z-.004*f,'z',f,.018)
def power():
    a=S('srv_psu'); H=.62; hx,hz=.36,.64
    for s in (-1,1): a.panel('x',s*(hx-.007),.014,-hz,hz,0,H,[],psu)
    a.b(0,.007,0,2*hx,.014,2*hz,psu); a.b(0,H-.007,0,2*hx,.014,2*hz,psu,.003); a.b(0,H/2,-hz+.007,2*hx,H,.014,psu)
    # top: sticker and vents, read from the +X side
    a.d(0,H+.0012,.13,(0,0,-1),(-1,0,0),.92,.46,lm('lab_psu')); a.d(0,H+.0012,-.47,(0,0,-1),(-1,0,0),.24,.6,lm('perf_psu',.45,.6))
    for x in (-.32,.32):
        for z in (-.6,.6): screw(a,x,H,z,'y',1,.022)
    ix,iy=-.185,.45; fx,fy=.165,.3
    a.panel('z',hz-.007,.014,-hx,hx,0,H,[(ix-.155,ix+.155,iy-.1,iy+.1),(fx-.165,fx+.165,fy-.165,fy+.165)],psu)
    inlet(a,ix,iy,hz); rocker(a,-.185,.2,hz); a.f(fx,fy,hz-.06,.158,.06,fanb,fanf,(0,0,1),9); a.b(fx,fy,hz-.12,.36,.36,.01,hole); guard(a,fx,fy,hz+.006,.155,1)
    a.c(-.185,.06,hz+.01,.03,.02,gold,'z',12)
    for x in (-.33,.33):
        for y in (.04,.58): screw(a,x,y,hz,'z',1,.018)
    a.b(.02,.3,-hz-.004,.34,.24,.02,rub,.006); a.b(.02,.3,-hz-.012,.28,.18,.012,hole); return a
def powercable(): # reaches the motherboard's 24-pin connector when both are in the case
    a=S('srv_psu_cable'); T=(.86,.16,-.725)
    for r in range(2):
        for i in range(8):
            q=(i-3.5)/3.5; m=wires[(i*3+r*5)%8]; x=T[0]+q*.19; z=T[2]+(r-.5)*.046; sx=.02+q*.11; sy=.26+r*.08
            a.t([(sx,sy,-.62),(sx,sy,-.72),(sx+.1+.03*(1-q),sy+.05,-.85-(1-q)*.03),(.45+q*.05,.42+r*.035-q*.03,-.9+q*.03),(x-.02*(1-q),.46+r*.03,-.86+q*.0),(x,.4+r*.03,z-.03),(x,.24,z)],.0155,m,6,4)
    a.b(T[0],T[1]+.05,T[2],.45,.11,.1,ivory,.006); a.b(T[0],T[1]+.02,T[2]+.056,.08,.12,.014,ivory,.003); return a
def ears(a,H,z):
    for s in (-1,1):
        a.b(s*1.26,H/2+.03,z,.14,H-.04,.03,coat,.008)
        for y in (.075,H-.05): a.b(s*1.275,y,z-.0165,.07,.035,.002,hole)
        q=.2 if H>.6 else .11; a.t([(s*1.225,q,z-.01),(s*1.225,q,z-.11),(s*1.225,q+.04,z-.15),(s*1.225,H-q,z-.15),(s*1.225,H-q+.04,z-.11),(s*1.225,H-q+.04,z-.01)],.022,steel,10,4)
def caddy(a,x,y,w,h,z,on=True): # hot-swap drive tray, front face at z looking toward -Z
    a.b(x,y,z+.05,w-.012,h-.012,.1,plast,.01); a.b(x-.02,y,z-.004,w-.1,h-.06,.02,coat,.008)
    a.d(x-.04,y+.02,z-.0146,(-1,0,0),(0,1,0),w-.2,h-.13,lm('perf_front',.45)); a.b(x+w/2-.045,y,z-.012,.05,h-.05,.035,coatl,.008); a.b(x+w/2-.045,y+h/2-.075,z-.031,.036,.06,.008,teal,.003)
    a.b(x-.05,y-h/2+.06,z-.0155,w-.22,.022,.004,steel,.001)
    for i,m in enumerate((g1,b1)): a.b(x-w/2+.075+i*.035,y+h/2-.065,z-.016,.018,.012,.006,m)
g1=mat('ledg','#66d98a',.3); b1=mat('ledb','#6ab4f0',.3); usb=mat('usb','#2c67b8',.45)
ZF,ZR=-1.42,1.3
def control(a,x,H): # power button, USB, and lamp recess
    a.b(x,H/2+.03,ZF+.02,.29,H-.09,.06,plast,.01); y=H-.2
    a.c(x,y,ZF-.016,.075,.02,steeld,'z',28,bev=.005); a.c(x,y,ZF-.028,.057,.018,steel,'z',28,bev=.004); a.o(x,y,ZF-.038,.026,.019,.002,hole,'z',18); a.b(x,y+.018,ZF-.038,.007,.026,.003,hole)
    a.b(x,y-.15,ZF-.012,.15,.07,.006,steel,.003); a.b(x,y-.15,ZF-.0155,.125,.046,.002,hole); a.b(x,y-.142,ZF-.017,.1,.014,.003,usb)
def shell(a,H,top,rear): # floor, sides, feet
    H-=.012
    a.b(0,.045,(ZF+ZR)/2+.02,2.38,.03,ZR-ZF-.04,coatl); 
    for s in (-1,1):
        a.panel('x',s*1.185,.03,ZF+.05,ZR,.03,H,[],coat)
        for z in (-1.15,1.05): a.c(s*1.0,.015,z,.07,.03,rub,'y',18,r2=.062)
        a.b(s*1.202,H*.52,.1,.012,.07,2.2,steel,.003) # slide rail
        for z in (-.8,-.1,.6,1.1): screw(a,s*1.208,H*.52,z,'x',s,.018,steeld)
    a.panel('z',ZR-.015,.03,-1.2,1.2,.03,H,rear,coatl)
def case():
    a=S('srv_case'); H=.95; xc,zc=.44,.555
    IO=(-.29,.555,.1,.318); PS=(-1.145,-.415,.055,.7); X1=(-.26,.14,.42,.82); X2=(.16,.56,.42,.82); SL=[(x-.045,x+.045,.16,.86) for x in (.655,.84,1.02)]
    shell(a,H,None,[IO,PS,X1,X2]+SL)
    for x in (.655,.84,1.02): a.b(x,.51,ZR-.012,.084,.69,.014,galv,.003); screw(a,x,.885,ZR,'z',1,.022); [a.b(x,.24+k*.06,ZR-.0045,.055,.025,.002,hole) for k in range(10)]
    for x in (-.06,.36): fanunit(a,x,.62,ZR-.09,.165,-1,fanb); guard(a,x,.62,ZR-.012,.165,1)
    for x,y in ((-1.17,.9),(1.17,.9),(-.35,.9),(-.35,.36),(1.17,.1)): screw(a,x,y,ZR,'z',1,.02)
    a.d(-.78,.82,ZR+.0005,(1,0,0),(0,1,0),.6,.17,lm('perf_case',.5,.1))
    # folded top lips
    for s in (-1,1): a.b(s*1.165,H-.012,.0,.07,.024,2.55,coat,.005)
    a.b(0,H-.012,ZR-.035,2.36,.024,.07,coatl,.005)
    # motherboard standoffs and a stamped floor
    for y,x in ((.77,-.64),(.77,.64),(-.61,-.64),(-.61,.64),(-.02,.64)): a.c(xc-y,.075,zc-x,.03,.034,gold,'y',6)
    for z in (-.66,-.5,-.34): a.b(.4,.064,z,1.4,.008,.03,coatl,.003)
    a.b(-.4,.2,.65,.014,.3,1.2,galv,.003)
    # fan wall with three fans
    a.b(0,.845,-.82,2.33,.02,.13,galv,.004); a.b(0,.068,-.82,2.33,.016,.13,galv,.004)
    for x in (-1.15,-.385,.385,1.15): a.b(x,.455,-.82,.018,.78,.12,galv,.003)
    a.t([(-1.0,.86,-.8),(-.5,.875,-.78),(.3,.87,-.79),(.95,.875,-.8),(1.08,.8,-.72),(1.1,.4,-.5),(1.1,.12,-.2)],.014,blk,8,4)
    # drive cage and front
    a.b(0,H-.02,-1.18,2.36,.03,.5,coat,.006); [a.d(-.92+k*.38,H-.0045,-1.18,(0,0,-1),(-1,0,0),.36,.36,lm('perf_psu2',.5,.1)) for k in range(5)]; a.b(0,.5,-1.03,2.3,.84,.012,galv)
    [a.d(-.75+k*.75,.5,-1.0235,(1,0,0),(0,1,0),.7,.7,lm('perf_psu',.45,.6)) for k in range(3)]
    a.b(0,.055,ZF+.02,2.38,.05,.06,plast,.01); a.b(-.15,.885,ZF+.02,2.08,.13,.06,plast,.012); a.d(-.72,.886,ZF-.0106,(-1,0,0),(0,1,0),.6,.1125,lm('lab_case'))
    for c in range(4):
        for r in range(2): caddy(a,-.935+c*.505,.245+r*.365,.5,.36,ZF+.02)
    control(a,1.035,H); ears(a,H,ZF+.02); return a
def casefans():
    a=S('srv_case_fans')
    for x in (-.77,0,.77): fanunit(a,x,.455,-.82,.335,-1,blade2)
    return a
def starter(): # slim, closed, and well past its best
    global coat,coatl,plast,teal,steel,galv
    keep=(coat,coatl,plast,teal,steel,galv)
    coat=mat('oldcoat','#8f887a',.68,.1,.4,.06,rust=.75); coatl=mat('oldcoat2','#7a7468',.7,.1,.4,.06,rust=.95); plast=mat('oldplast','#4a463e',.7,0,.35,.08,rust=.25); teal=mat('oldlatch','#c08a3e',.6,0,.2,.08); steel=mat('oldsteel','#8d8a84',.6,.7,.3,.08,rust=.7); galv=mat('oldgalv','#8b8880',.6,.6,.3,.06,rust=.8)
    a=starter_(True); coat,coatl,plast,teal,steel,galv=keep; return a
def starter_(old=False):
    a=S('srv_starter' if old else 'srv_starter_new'); H=.475
    c=.255; shell(a,H,None,[(-1.0,-.68,c-.11,c+.11),(-.44,-.3,c-.08,c+.08),(.22,.54,c-.16,c+.16),(.7,1.02,c-.16,c+.16)])
    a.b(0,H-.012,.12,2.41,.026,2.32,coat,.006); a.b(0,H-.012,-1.22,2.41,.026,.34,coatl,.006); a.b(0,H+.002,-1.045,2.3,.004,.012,hole)
    a.d(-.55,H+.0015,.45,(-1,0,0),(0,0,1),.95,.95,lm('perf_old' if old else 'perf_case',.6,.1)); a.d(.5,H+.0015,-.2,(-1,0,0),(0,0,1),.9,.169,lm('lab_st' if old else 'lab_s100',.6))
    if old: a.d(.5,H+.004,.35,(-.985,0,.17),(.17,0,.985),.86,.215,lm('lab_tape',.75))
    a.b(.0,H+.006,-.86,.5,.014,.13,plast,.005); a.b(0,H+.014,-.86,.4,.006,.06,steeld,.003)
    for x in (-1.12,1.12):
        for z in (-.95,.2,1.2):
            if not old or (x,z)!=(1.12,.2): screw(a,x,H,z,'y',1,.022)
            else: a.c(x,H+.002,z,.018,.002,hole,'y',14)
    inlet(a,-.84,c,ZR); rocker(a,-.56,c,ZR); px,py=-.37,c
    for s in (-1,1): a.b(px+s*.068,py,ZR-.05,.012,.16,.12,steel,.002); a.b(px,py+s*.078,ZR-.05,.14,.012,.12,steel,.002)
    a.b(px,py,ZR-.1,.13,.15,.01,hole)
    for i in range(8): a.b(px-.035+i*.01,py-.05,ZR-.05,.0045,.004,.07,gold)
    for s,m in ((-1,g1),(1,mat('leda','#f0b050',.3))): a.b(px+s*.045,py+.062,ZR-.002,.024,.016,.012,m,.002)
    for x in (.38,.86): fanunit(a,x,c,ZR-.09,.135,-1,fanb); guard(a,x,c,ZR-.012,.135,1)
    a.b(-.04,c,ZR+.002,.24,.26,.006,galv,.003); [a.b(-.04,c-.08+k*.04,ZR+.0055,.18,.016,.002,hole) for k in range(5)]
    for x,y in ((-1.16,.43),(1.16,.43),(-1.16,.07),(1.16,.07)): screw(a,x,y,ZR,'z',1,.02)
    a.b(0,.05,ZF+.02,2.38,.04,.06,plast,.01); a.b(-.15,.437,ZF+.02,2.08,.064,.06,plast,.01)
    for k in (0,1,3) if old else range(4): caddy(a,-.935+k*.505,.238,.5,.33,ZF+.02)
    if old: a.b(-.935+2*.505,.238,ZF+.3,.49,.33,.01,hole); [a.b(-.935+2*.505+s*.245,.238,ZF+.17,.008,.33,.26,galv) for s in (-1,1)]; a.b(-.935+2*.505,.08,ZF+.17,.49,.008,.26,galv)
    x=1.035; a.b(x,.24,ZF+.02,.29,.34,.06,plast,.01); a.c(x,.3,ZF-.016,.065,.02,steeld,'z',28,bev=.005); a.c(x,.3,ZF-.028,.048,.018,steel,'z',28,bev=.004); a.o(x,.3,ZF-.038,.023,.017,.002,hole,'z',18); a.b(x,.316,ZF-.038,.006,.022,.003,hole)
    ears(a,H,ZF+.02); return a
if __name__=='__main__':
    meta={}; size={'srv_cpu':512,'srv_cooler':1024,'srv_drive':1024,'srv_psu':1024,'srv_psu_cable':512,'srv_case':2048,'srv_case_fans':512,'srv_starter':2048,'srv_starter_new':2048}; files={'ServerCpu':['srv_cpu'],'ServerCooler':['srv_cooler'],'ServerDrive':['srv_drive'],'ServerPsu':['srv_psu','srv_psu_cable'],'ServerCase':['srv_case','srv_case_fans'],'ServerStarter':['srv_starter'],'ServerStarterNew':['srv_starter_new']}
    objs={}; only=[a[5:] for a in sys.argv if a.startswith('only=')]
    if only: files={f:n for f,n in files.items() if f in only}
    for fn in (cpu,cooler,drive,power,powercable,case,casefans,starter,starter_):
        o=fn().build()
        if only and not any(o.name in n for n in files.values()): bpy.data.objects.remove(o); continue
        objs[o.name]=o; print('TRIS',o.name,o['tris'])
    if 'check' in sys.argv: sys.exit()
    for n,o in objs.items():
        for q in objs.values(): q.hide_render=q is not o
        apply(o,bake(o,size[n]))
    for q in objs.values(): q.hide_render=False
    for f,ns in files.items():
        for o in bpy.data.objects: o.select_set(o.name in ns)
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/{f}.glb',export_format='GLB',use_selection=True,export_yup=True)
        for n in ns: o=objs[n]; meta[n]=[sum(c[i] for c in o.bound_box)/8 for i in range(3)]
    J=f'{OUT}/server_parts.json'; json.dump({**(json.load(open(J)) if os.path.exists(J) else {}),**meta},open(J,'w'))
    if only: sys.exit()
    # picture: everything in the case with the motherboard and RAM
    CONV=Matrix(((0,0,-1,0),(0,1,0,0),(1,0,0,0),(0,0,0,1))) # slot (X,Y,Z) -> Blender
    def put(o,pos,flat): # flat: slot X points up and slot Y points to -X of the case
        R=Matrix(((0,-1,0),(1,0,0),(0,0,1))).to_4x4() if flat else Matrix(); o.matrix_world=CONV@Matrix.Translation(pos)@R@CONV.inverted()
    MB=(.44,.07,.555)
    def on(o,X,Y,Z): put(o,(MB[0]-Y,MB[1]+X,MB[2]+Z),True)
    on(objs['srv_cpu'],.06,.3,.25); on(objs['srv_cooler'],.14,.3,.25); on(objs['srv_drive'],.06,-.38,-.1)
    for n in ('srv_psu','srv_psu_cable'): put(objs[n],(-.78,.07,.65),False)
    with bpy.data.libraries.load(f'{OUT}/stage1.blend') as (s,d): d.objects=['srv_pcb','srv_parts','srv_io','srv_ram']
    for o in d.objects: sc.collection.objects.link(o); on(o,0,0,0)
    r=bpy.data.objects['srv_ram']; on(r,.06,.3,-.17); r2=r.copy(); sc.collection.objects.link(r2); on(r2,.06,.3,-.35)
    put(objs['srv_starter'],(3.2,0,0),False)
    bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/server.blend')
