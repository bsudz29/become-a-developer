# Network switch, power strip, and cardboard boxes. Run labels.py first. +Y up, front at -Z, origin on the floor.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from pc_parts import *
blue=mat('nblue','#24508c',.42,.35,.3,.03); face=mat('nface','#16181c',.45,.2,.2); cream=mat('pcream','#e6dfc8',.45,0,.3,.02); creamd=mat('pcreamd','#cfc6aa',.5,0,.25)
card=mat('card','#c0935f',.88,0,.3,.05); cardd=mat('cardd','#94693f',.9,0,.3,.05); tape=mat('tape','#d9b988',.3,0,.1); glow=mat('rglow','#e8452c',.3)
def front(a,fn): moved(a,Matrix.Rotation(math.pi,4,'Y'),fn)
def switch():
    a=S('net_switch'); W,H,D=2.2,.5,1.3; y0=.05; J=[(.1,.24),(-.31,.24),(-.72,.24)] # x as seen from the front (+Z here)
    a.b(0,y0+.012,0,W,.024,D,blue); a.b(0,H-.012,0,W,.024,D,blue,.004); a.b(0,(H+y0)/2,D/2-.012,W,H-y0,.024,blue)
    for s in (-1,1):
        a.panel('x',s*(W/2-.012),.024,-D/2,D/2,y0,H,[(-.42+k*.085,-.42+k*.085+.04,.17,.4) for k in range(11)],blue)
        for z in (-.5,.5): a.c(s*.92,.026,z,.08,.052,rub,'y',20,r2=.07)
        for z in (-.55,.55): screw(a,s*W/2,.1,z,'x',s,.02,steeld)
    a.b(0,(H+y0)/2,0,W-.06,H-y0-.05,D-.12,hole)
    for r in range(3):
        for k in range(16): a.b(-.62+k*.083,H+.0005,.12+r*.16,.05,.002,.11,hole)
    a.d(.45,H+.0015,-.34,(-1,0,0),(0,0,1),.96,.15,lm('lab_net')); 
    for x in (-1.03,1.03):
        for z in (-.58,.58): screw(a,x,H,z,'y',1,.022,steeld)
    def f():
        z=D/2+.008; ix,iy=.82,.26; w,h=.066,.058
        a.panel('z',z,.03,-1.06,1.06,y0+.02,H-.02,[(ix-.155,ix+.155,iy-.1,iy+.1)]+[(x-w,x+w,y-h,y+h) for x,y in J],face)
        inlet(a,ix,iy,z+.012)
        for x,y in J:
            F=z+.015
            a.o(x,y,F,.001,.0005,.001,hole)
            for s in (-1,1): a.b(x+s*(w+.009),y,F+.004,.018,2*h+.036,.02,steel,.003); a.b(x,y+s*(h+.009),F+.004,2*w+.036,.018,.02,steel,.003); a.b(x+s*.047,y-h+.012,F-.02,.038,.026,.05,blk)
            a.b(x,y,F-.11,2*w,2*h,.006,hole)
            for s in (-1,1): a.b(x+s*(w-.003),y,F-.06,.006,2*h,.1,blk); a.b(x,y+s*(h-.003),F-.06,2*w,.006,.1,blk)
            for i in range(8): a.b(x-.0385+i*.011,y+.03,F-.05,.005,.004,.07,gold,0,Matrix.Rotation(.35,4,'X'))
            a.b(x-.05,y+.105,F-.001,.034,.02,.006,g1,.002); a.b(x+.05,y+.105,F-.001,.034,.02,.006,mat('leda','#f0b050',.3),.002)
        a.d(.47,.36,z+.0156,(1,0,0),(0,1,0),.36,.056,lm('lab_net')); a.b(.42,.2,z+.017,.16,.02,.004,b1,.002)
        for x in (-1.0,1.0):
            for y in (.11,.43): screw(a,x,y,z+.015,'z',1,.02,steeld)
        for k in range(8): a.b(.39+k*.03,.13,z+.0152,.014,.05,.002,hole)
    front(a,f); return a
XS=(-.56,-.08,.4)
def strip():
    a=S('power_strip'); W,H,D=1.9,.36,.62
    a.b(0,H/2+.01,0,W-.04,H-.06,D-.04,cream,.05); a.b(0,.035,0,W,.05,D,creamd,.02); a.b(0,.115,0,W-.028,.012,D-.028,creamd,.004)
    top=H-.02
    for x in XS:
        a.b(x,top,0,.44,.024,.5,creamd,.01); y=top+.022
        a.panel('y',y,.024,x-.2,x+.2,-.23,.23,[(x-.079,x-.051,-.11,.05),(x+.053,x+.077,-.09,.05),(x-.03,x+.03,.09,.155)],cream)
        a.b(x,y-.0125,0,.3,.002,.32,hole)
        for s in (-1,1): a.b(x+s*.2,y,0,.012,.03,.47,creamd,.004); a.b(x,y,s*.23,.41,.03,.012,creamd,.004)
    x=.79; a.b(x,top+.012,0,.2,.05,.34,blk,.01); a.b(x,top+.04,-.0,.13,.045,.26,glow,.01,Matrix.Rotation(.12,4,'X')); a.b(x,top+.066,-.07,.012,.004,.06,B.white,0,Matrix.Rotation(.12,4,'X')); a.o(x,top+.064,.07,.028,.02,.004,B.white,'y',18)
    a.b(x,top+.012,.245,.05,.02,.03,g1,.004)
    a.d(.0,.2,-D/2+.0185,(-1,0,0),(0,1,0),.8,.166,lm('lab_strip')); a.d(.0,.2,D/2-.0185,(1,0,0),(0,1,0),.8,.166,lm('lab_strip'))
    for s in (-1,1):
        a.b(s*(W/2+.02),.1,0,.06,.04,.2,creamd,.012); a.c(s*(W/2+.025),.123,0,.03,.004,hole,'y',14)
        for k in range(5): a.b(s*(W/2-.0195),.2,-.12+k*.06,.004,.16,.02,creamd,.001)
    return a
def carton(name,W,H,D,lab,ship=True):
    a=S(name); a.b(0,H/2,0,W,H,D,card,.02); a.b(0,H+.001,0,.008,.004,D-.03,cardd)
    a.b(0,H+.004,0,.2,.006,D+.004,tape,.001)
    for s in (-1,1): a.b(0,H-.05*H-.005,s*(D/2+.003),.2,.1*H,.006,tape,.001); a.b(s*(W/2-.004),H-.012,0,.012,.01,D-.04,cardd)
    lw=min(W*.78,H*1.62); 
    for r,n in (((-1,0,0),(0,0,-1)),((1,0,0),(0,0,1))): a.d(-r[0]*0-n[2]*0+ (0),H*.44,n[2]*(D/2+.0015),r,(0,1,0),lw,lw/2,lm(lab,.88))
    lw=min(D*.78,H*1.6)
    for s in (-1,1): a.d(s*(W/2+.0015),H*.42,0,(0,0,-s),(0,1,0),lw,lw/2,lm(lab,.88))
    for s in (-1,1): a.b(s*(W/2+.001),H*.86,0,.004,H*.09+.02,min(.42,D*.3),hole,.0); a.b(s*(W/2+.002),H*.86+H*.05+.012,0,.006,.012,min(.44,D*.32),cardd)
    if ship: s=min(W*.3,.72); a.d(W*.3,H+.0025,D*.2,(1,0,0),(0,0,-1),s,s*2/3,lm('lab_ship',.5))
    return a
def bserver(): return carton('box_server',2.7,1.05,2.9,'lab_bsrv')
def bswitch(): return carton('box_switch',2.3,.75,1.5,'lab_bnet')
def bstrip(): return carton('box_strip',2.05,.55,.95,'lab_bpow')
def bparts(): # open box worn on the back; parts poke out of the top
    a=S('box_parts'); W,H,D=1.8,1.25,1.05; t=.035
    a.b(0,t/2,0,W,t,D,card)
    for s in (-1,1): a.b(s*(W/2-t/2),H/2,0,t,H,D,card,.008); a.b(0,H/2,s*(D/2-t/2),W,H,t,card,.008)
    for s in (-1,1): # flaps folded outwards, hinged on the rim
        moved(a,TX(s*(W/2-.01),H-.012,0)@Matrix.Rotation(s*.3,4,'Z'),lambda:a.b(s*.17,0,0,.34,t*.8,D-.02,card,.006))
        moved(a,TX(0,H-.012,s*(D/2-.01))@Matrix.Rotation(-s*.12,4,'X'),lambda:a.b(0,0,s*.16,W-.02,t*.8,.32,card,.006))
    a.b(0,H-.3,0,W-.1,.1,D-.1,cardd)
    for i in range(16): # packing peanuts
        a.c(-.8+(i*.37)%1.6,H-.22+(i%3)*.012,-.42+(i*.29)%.84,.05,.1,B.white,('x','y','z')[i%3],10,bev=.02)
    bag=mat('bag','#8d98a6',.22,.6,.1); a.b(-.42,H-.08,.12,.62,.62,.05,bag,.02,Matrix.Rotation(.18,4,'Z')@Matrix.Rotation(-.15,4,'X')); a.b(-.42,H-.1,.05,.6,.6,.03,pcb,.004,Matrix.Rotation(.1,4,'Z')@Matrix.Rotation(-.2,4,'X'))
    a.b(.42,H-.05,-.1,.5,.42,.32,mat('pbx','#23272d',.5,0,.2),.012,Matrix.Rotation(-.12,4,'Z')); a.b(.42,H-.1,-.1,.505,.09,.325,teal,.004,Matrix.Rotation(-.12,4,'Z'))
    a.b(.38,H-.02,.3,.6,.34,.05,blk,.008,Matrix.Rotation(.2,4,'Z')); [a.b(.38+(k-3)*.075,H-.0+(k-3)*.0152,.27,.05,.2,.02,steeld,.002,Matrix.Rotation(.2,4,'Z')) for k in range(7)]
    lw=1.35
    for r,n in (((-1,0,0),-1),((1,0,0),1)): a.d(0,.52,n*(D/2+.0015),r,(0,1,0),lw,lw/2,lm('lab_bprt',.88))
    for s in (-1,1): a.d(s*(W/2+.0015),.5,0,(0,0,-s),(0,1,0),.9,.45,lm('lab_bprt',.88))
    return a
SIZES={'net_switch':1024,'power_strip':1024}
FILES={'NetSwitch':['net_switch'],'PowerStrip':['power_strip'],'Cartons':['box_server','box_switch','box_strip','box_parts']}
if __name__=='__main__':
    objs={}
    for fn in (switch,strip,bserver,bswitch,bstrip,bparts): o=fn().build(); objs[o.name]=o; print('TRIS',o.name,o['tris'])
    for n,o in objs.items():
        for q in objs.values(): q.hide_render=q is not o
        apply(o,bake(o,SIZES.get(n,1024)))
    for q in objs.values(): q.hide_render=False
    for f,ns in FILES.items():
        for o in bpy.data.objects: o.select_set(o.name in ns)
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/{f}.glb',export_format='GLB',use_selection=True,export_yup=True)
    json.dump({n:[sum(c[i] for c in objs[n].bound_box)/8 for i in range(3)] for n in objs},open(f'{OUT}/gear_parts.json','w'))
    for n,p in {'net_switch':(0,0,0),'power_strip':(2.4,0,0),'box_server':(0,0,3.6),'box_switch':(3,0,3.2),'box_strip':(3,.75,3.2),'box_parts':(5.4,0,2.6)}.items(): objs[n].matrix_world=CONV@TX(*p)@CONV.inverted()
    bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/pc.blend')
