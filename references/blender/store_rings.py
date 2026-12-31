# Smooth round trims for the hardware store. Each ring is its own mesh, centred on its origin.
import bpy,bmesh,math,os
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'out'); bpy.ops.wm.read_factory_settings(use_empty=True); S=128
R,Ht=24,13
RINGS={'Roof':(R+.7,13,.5),'RoofLip':(R+.9,R+.3,.7),'SkylightTrim':(13.3,12.6,.5),'CeilingGlow':(14,13.6,.12),'FloorRing':(13.5,13.2,.03),'FanDrum':(15.6,14.6,5.6),'FanShroud':(17.4,16.3,4.2),'FanRim':(17.8,16,.35),'FanGlow':(17.55,17.3,.3),'StageTrim':(5.52,5.4,.26)}
for n,(ro,ri,h) in RINGS.items():
    bm=bmesh.new(); b=min(.08,h/4,(ro-ri)/4) # small bevel; bands do not share vertices, so edges stay crisp
    pr=[(ro,-h/2+b),(ro,h/2-b),(ro-b,h/2),(ri+b,h/2),(ri,h/2-b),(ri,-h/2+b),(ri+b,-h/2),(ro-b,-h/2)]
    for i in range(8):
        a,c=pr[i],pr[(i+1)%8]; A,B=[[bm.verts.new((r*math.cos(k*2*math.pi/S),r*math.sin(k*2*math.pi/S),z)) for k in range(S)] for r,z in (a,c)]
        for k in range(S): bm.faces.new((A[k],A[(k+1)%S],B[(k+1)%S],B[k]))
    me=bpy.data.meshes.new('ring_'+n); bm.to_mesh(me)
    for p in me.polygons: p.use_smooth=True
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('ring_'+n,me)); print('TRIS',n,len(me.polygons)*2)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{OUT}/StoreRings.glb',export_format='GLB',export_yup=True)
