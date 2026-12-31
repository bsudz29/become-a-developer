# Roof fan for the hardware store: all nine blades are one smooth mesh, and the hub is another.
import bpy,bmesh,math,os
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'out'); bpy.ops.wm.read_factory_settings(use_empty=True)
def obj(n,bm):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new(n); bm.to_mesh(me); 
    for p in me.polygons: p.use_smooth=True
    o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); print('TRIS',n,sum(len(p.vertices)-2 for p in me.polygons)); return o
N,RI,RO,NR,NC=9,3.5,15.9,18,14
bm=bmesh.new()
for b in range(N):
    grid=[]
    for i in range(NR+1):
        t=i/NR; r=RI+(RO-RI)*t; mid=math.radians(b*360/N+26*t**1.4)
        half=math.radians(17.5+1.5*t)*(1-.55*max(0,(t-.8)/.2)**2.6) # rounded tip
        lift=1.45-.55*t; row=[]
        for s in (1,-1):
            for j in range(NC+1):
                u=j/NC*2-1; a=mid+half*u
                z=-lift*u+.42*(1-u*u)+s*.13*math.sqrt(max(0,1-u*u))*(1-.45*t)
                if abs(u)==1 and s==-1: row.append(None)
                else: row.append(bm.verts.new((r*math.cos(a),r*math.sin(a),z)))
        grid.append(row)
    K=NC+1; g=lambda i,s,j: grid[i][j] if s==0 or j in(0,NC) else grid[i][K+j]
    for i in range(NR):
        for s in (0,1):
            for j in range(NC): bm.faces.new((g(i,s,j),g(i,s,j+1),g(i+1,s,j+1),g(i+1,s,j)))
    for i in (0,NR):
        for j in range(NC):
            q=[g(i,0,j),g(i,0,j+1),g(i,1,j+1),g(i,1,j)]; bm.faces.new(list(dict.fromkeys(q)))
obj('store_fan_blades',bm)
# hub: a lathed profile with a soft shoulder and shallow dish
bm=bmesh.new(); pr=[(0,-1.4),(3.5,-1.4),(3.8,-1.25),(3.9,-1),(3.9,.75),(3.8,1.1),(3.5,1.35),(3.1,1.45),(2.9,1.4),(2.75,1.3),(0,1.3)]; S=64; rows=[]
for r,z in pr: rows.append([bm.verts.new((0,0,z))]*S if r==0 else [bm.verts.new((r*math.cos(k*2*math.pi/S),r*math.sin(k*2*math.pi/S),z)) for k in range(S)])
for p,q in zip(rows,rows[1:]):
    for k in range(S): bm.faces.new(list(dict.fromkeys((p[k],p[(k+1)%S],q[(k+1)%S],q[k]))))
o=obj('store_fan_hub',bm)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{OUT}/StoreFan.glb',export_format='GLB',export_yup=True)
