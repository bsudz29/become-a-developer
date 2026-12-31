import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
def go(cam,look,name,**k):
    bpy.ops.wm.open_mainfile(filepath=f'{OUT}/server.blend'); lib.sc=bpy.context.scene
    for o in list(bpy.data.objects): # stand it upright for the camera: slot (X,Y,Z) -> (X,-Z,Y)
        if o.type=='MESH': o.matrix_world=Matrix(((0,0,1,0),(1,0,0,0),(0,1,0,0),(0,0,0,1)))@o.matrix_world
    scene(cam,look,f'{OUT}/{name}.jpg',**k)
go((1.7,-.2,4.0),(.15,-.1,.25),'sv_side',res=(1400,1050),lens=46,exp=.6)
go((3.2,-5.2,2.6),(1.5,-.6,.3),'sv_rear',res=(1500,900),lens=46,exp=.6)
go((-1.2,5.2,2.4),(1.4,.8,.3),'sv_front',res=(1500,900),lens=46,exp=.6)
