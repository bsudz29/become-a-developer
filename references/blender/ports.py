import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
bpy.ops.wm.open_mainfile(filepath=f'{OUT}/stage1.blend')
lib.sc=bpy.context.scene
bpy.data.objects['srv_ram'].hide_render=True
scene((-1.95,-.1,.55),(-.68,.31,.12),f'{OUT}/ports.jpg',res=(1500,900),lens=60,exp=.35)
