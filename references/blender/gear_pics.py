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
go((.9,1.9,-3.4),(1.0,.2,0),'gear1',res=(1500,900),lens=50,exp=.5)
go((3.6,4.4,-4.2),(2.4,.4,3.0),'gear2',res=(1500,900),lens=42,exp=.5)
