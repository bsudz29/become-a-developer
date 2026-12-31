import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
def go(cam,look,name,hide=(),**k): # tower space, Y up -> Blender Z up
    bpy.ops.wm.open_mainfile(filepath=f'{OUT}/pc.blend'); lib.sc=bpy.context.scene
    U=Matrix(((0,0,1,0),(1,0,0,0),(0,1,0,0),(0,0,0,1))); C=Matrix(((0,0,-1,0),(0,1,0,0),(1,0,0,0),(0,0,0,1)))
    T=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))@C.inverted()
    for o in list(bpy.data.objects):
        if o.type=='MESH': o.matrix_world=T@o.matrix_world
    for h in hide:
        for o in bpy.data.objects:
            if o.type=='MESH' and h(o.matrix_world.translation.x): o.hide_render=True
    f=lambda p:(p[0],-p[2],p[1]); scene(f(cam),f(look),f'{OUT}/{name}.jpg',**k)
go((-.7,.5,-4.2),(.0,-.05,-.2),'pc_in',res=(1100,1200),lens=48,exp=.5)
go((2.2,.5,-4.2),(2.9,-.05,-.2),'pc_off',res=(1100,1200),lens=48,exp=.5)
go((4.6,.7,-2.4),(1,-.05,-.4),'pc_rear',res=(1000,1200),lens=52,exp=.5) if 0 else None
go((-3.0,.4,-4.6),(-2.5,.1,-.2),'pc_parts',res=(1400,1200),lens=48,exp=.5)
go((4.4,.9,-2.6),(.9,-.05,-.45),'pc_rear',hide=(lambda x:x>1.6,),res=(1000,1200),lens=52,exp=.5)
go((-3.6,.5,-3.4),(-1,-.05,-.4),'pc_front',hide=(lambda x:x<-1.6,),res=(1000,1200),lens=52,exp=.5)
