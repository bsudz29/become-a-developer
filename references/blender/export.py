import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
bpy.ops.wm.open_mainfile(filepath=f'{OUT}/stage1.blend')
def ex(names,file):
    for o in bpy.data.objects: o.select_set(o.name in names)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{file}.glb',export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO')
    for n in names: o=bpy.data.objects[n]; print('OBJ',n,[round(x,4) for x in o.dimensions],[round(sum(c[i] for c in o.bound_box)/8,4) for i in range(3)])
bpy.data.objects['srv_ram'].location=(0,0,0)
ex(['srv_pcb','srv_parts','srv_io'],'ServerMotherboard'); ex(['srv_ram'],'ServerRam')
