import bpy,bmesh,math,os,sys,random
import numpy as np
from mathutils import Matrix,Vector
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'out')
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS={}
def srgb(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]; return [x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]
def mat(name,hexc,rough=.5,metal=0,grain=0,var=.06,brushed=False,edge=.004,img=None,maps=None,rust=0):
    if name in MATS: return MATS[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links; N.clear()
    out=N.new('ShaderNodeOutputMaterial'); b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],out.inputs[0])
    tc=N.new('ShaderNodeTexCoord')
    if img or maps:
        uv=N.new('ShaderNodeUVMap'); uv.uv_map='decal'
        def tex(p,nc=False):
            t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(p,check_existing=True); t.interpolation='Cubic'
            if nc: t.image.colorspace_settings.name='Non-Color'
            L.new(uv.outputs[0],t.inputs[0]); return t.outputs[0]
    if img: col=tex(img)
    elif maps: col=tex(maps+'_col.png')
    else:
        no=N.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=9; no.inputs['Detail'].default_value=6
        mp=N.new('ShaderNodeMapping'); L.new(tc.outputs['Object'],mp.inputs[0]); L.new(mp.outputs[0],no.inputs['Vector'])
        if brushed: mp.inputs['Scale'].default_value=(1,40,40) if brushed=='x' else (40,1,40)
        mx=N.new('ShaderNodeMix'); mx.data_type='RGBA'; c=srgb(hexc); L.new(no.outputs['Fac'],mx.inputs['Factor'])
        mx.inputs[6].default_value=(*[max(0,x*(1-var*3)) for x in c],1); mx.inputs[7].default_value=(*[min(1,x*(1+var*3)) for x in c],1); col=mx.outputs[2]
        # light catches worn edges
        be=N.new('ShaderNodeBevel'); be.inputs['Radius'].default_value=edge*1.6; be.samples=4; ge=N.new('ShaderNodeNewGeometry'); dt=N.new('ShaderNodeVectorMath'); dt.operation='DOT_PRODUCT'; L.new(be.outputs[0],dt.inputs[0]); L.new(ge.outputs['Normal'],dt.inputs[1])
        rm=N.new('ShaderNodeMapRange'); rm.inputs[1].default_value=.995; rm.inputs[2].default_value=.8; rm.inputs[3].default_value=0; rm.inputs[4].default_value=.35 if metal else .16; L.new(dt.outputs['Value'],rm.inputs[0])
        m2=N.new('ShaderNodeMix'); m2.data_type='RGBA'; L.new(rm.outputs[0],m2.inputs['Factor']); L.new(col,m2.inputs[6]); m2.inputs[7].default_value=(*[min(1,x*1.8+.08) for x in c],1); col=m2.outputs[2]
        if rust: # blotchy rust with fine speckle
            n1=N.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value=3.2; n1.inputs['Detail'].default_value=12; n1.inputs['Roughness'].default_value=.72; L.new(tc.outputs['Object'],n1.inputs['Vector'])
            cr=N.new('ShaderNodeMapRange'); cr.inputs[1].default_value=.66-rust*.2; cr.inputs[2].default_value=.72-rust*.2; L.new(n1.outputs['Fac'],cr.inputs[0])
            n2=N.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=38; n2.inputs['Detail'].default_value=8; L.new(tc.outputs['Object'],n2.inputs['Vector'])
            rc=N.new('ShaderNodeMix'); rc.data_type='RGBA'; L.new(n2.outputs['Fac'],rc.inputs['Factor']); rc.inputs[6].default_value=(*srgb('#40261a'),1); rc.inputs[7].default_value=(*srgb('#865034'),1)
            m3=N.new('ShaderNodeMix'); m3.data_type='RGBA'; L.new(cr.outputs[0],m3.inputs['Factor']); L.new(col,m3.inputs[6]); L.new(rc.outputs[2],m3.inputs[7]); col=m3.outputs[2]
    L.new(col,b.inputs['Base Color'])
    if maps:
        ro=tex(maps+'_rgh.png',True); me=tex(maps+'_met.png',True); L.new(ro,b.inputs['Roughness']); L.new(me,b.inputs['Metallic']); hg=tex(maps+'_hgt.png',True)
        bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.5; bp.inputs['Distance'].default_value=.004; L.new(hg,bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal'])
    else:
        ro=me=None; b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
        be=N.new('ShaderNodeBevel'); be.inputs['Radius'].default_value=edge; be.samples=8; nrm=be.outputs[0]
        if grain or brushed:
            g=N.new('ShaderNodeTexNoise'); g.inputs['Scale'].default_value=160 if not brushed else 30; L.new(mp.outputs[0] if (brushed and not img) else tc.outputs['Object'],g.inputs['Vector'])
            bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=grain or .12; bp.inputs['Distance'].default_value=.002; L.new(g.outputs['Fac'],bp.inputs['Height']); L.new(nrm,bp.inputs['Normal']); nrm=bp.outputs[0]
        L.new(nrm,b.inputs['Normal'])
    MATS[name]=m; m['r']=rough; m['m']=metal
    m['_c']=col.node.name+'|'+str(list(col.node.outputs).index(col))
    if ro: m['_r']=ro.node.name; m['_m']=me.node.name
    return m
class Asset:
    def __init__(s,name): s.name=name; s.bm=bmesh.new(); s.uv=s.bm.loops.layers.uv.new('decal'); s.mats=[]; s.cull=0
    def mi(s,m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def _add(s,tmp,m,M):
        i=s.mi(m); vm={}; tuv=tmp.loops.layers.uv.active
        for v in tmp.verts: vm[v]=s.bm.verts.new(M@v.co)
        for f in tmp.faces:
            try: nf=s.bm.faces.new([vm[v] for v in f.verts])
            except ValueError: continue
            nf.material_index=i; nf.smooth=f.smooth
            if tuv:
                for a,b in zip(nf.loops,f.loops): a[s.uv].uv=b[tuv].uv
        tmp.free()
    def box(s,x,y,z,sx,sy,sz,m,bev=0,rot=None,seg=1):
        t=bmesh.new(); bmesh.ops.create_cube(t,size=1); bmesh.ops.scale(t,vec=(sx,sy,sz),verts=t.verts)
        if s.cull and not rot and z-sz/2<s.cull: bmesh.ops.delete(t,geom=[f for f in t.faces if f.normal.z<-.9],context='FACES_ONLY')
        if s.cull and bev and max(sx,sy,sz)<.12: bev=0 # the baked normal map rounds small edges
        if bev: bmesh.ops.bevel(t,geom=list(t.edges),offset=min(bev,min(sx,sy,sz)*.45),segments=seg,affect='EDGES',profile=.6)
        s._add(t,m,Matrix.Translation((x,y,z))@(rot or Matrix()))
    def cyl(s,x,y,z,r,h,m,axis='z',n=20,r2=None,bev=0,rot=None):
        t=bmesh.new(); bmesh.ops.create_cone(t,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
        for f in t.faces: f.smooth=len(f.verts)==4
        if bev: bmesh.ops.bevel(t,geom=[e for e in t.edges if any(len(f.verts)>4 for f in e.link_faces)],offset=bev,segments=1,affect='EDGES')
        R={'z':Matrix(),'x':Matrix.Rotation(math.pi/2,4,'Y'),'y':Matrix.Rotation(math.pi/2,4,'X')}[axis]
        s._add(t,m,Matrix.Translation((x,y,z))@(rot or Matrix())@R)
    def ring(s,x,y,z,r,ri,h,m,n=28,axis='z'):
        t=bmesh.new(); V=[]
        for i in range(n):
            a=2*math.pi*i/n; c,q=math.cos(a),math.sin(a); V.append([t.verts.new((c*k,q*k,w)) for k,w in ((r,h/2),(r,-h/2),(ri,-h/2),(ri,h/2))])
        for i in range(n):
            A,B=V[i],V[(i+1)%n]
            for k in range(4): f=t.faces.new((A[k],A[(k+1)%4],B[(k+1)%4],B[k])); f.smooth=k%2==0
        R={'z':Matrix(),'x':Matrix.Rotation(math.pi/2,4,'Y'),'y':Matrix.Rotation(math.pi/2,4,'X')}[axis]; bmesh.ops.recalc_face_normals(t,faces=t.faces); s._add(t,m,Matrix.Translation((x,y,z))@R)
    def decal(s,x,y,z,w,h,m,rot=None):
        t=bmesh.new(); u=t.loops.layers.uv.new('d'); v=[t.verts.new(p) for p in ((-w/2,-h/2,0),(w/2,-h/2,0),(w/2,h/2,0),(-w/2,h/2,0))]; f=t.faces.new(v)
        for l,c in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): l[u].uv=c
        s._add(t,m,Matrix.Translation((x,y,z))@(rot or Matrix()))
    def tube(s,pts,r,m,n=8,sub=5):
        P=[Vector(p) for p in pts]; C=[]
        for i in range(len(P)-1):
            a,b=P[i],P[i+1]; p=P[i-1] if i else a; q=P[i+2] if i+2<len(P) else b
            for k in range(sub): x=k/sub; C.append(.5*(2*a+(b-p)*x+(2*p-5*a+4*b-q)*x**2+(3*a-p-3*b+q)*x**3))
        C.append(P[-1]); t=bmesh.new(); rings=[]; up=Vector((0.03,.02,1)).normalized()
        for i,c in enumerate(C):
            d=(C[min(i+1,len(C)-1)]-C[max(i-1,0)]).normalized(); e=d.cross(up); 
            if e.length<.1: e=d.cross(Vector((0,1,0)))
            e.normalize(); g=d.cross(e); rings.append([t.verts.new(c+(e*math.cos(2*math.pi*k/n)+g*math.sin(2*math.pi*k/n))*r) for k in range(n)])
        for A,B in zip(rings,rings[1:]):
            for k in range(n): f=t.faces.new((A[k],B[k],B[(k+1)%n],A[(k+1)%n])); f.smooth=True
        t.faces.new(rings[0]); t.faces.new(rings[-1][::-1]); bmesh.ops.recalc_face_normals(t,faces=t.faces); s._add(t,m,Matrix())
    def fan(s,x,y,z,r,depth,blade,hub,n=9,rot=None,lab=None):
        t=bmesh.new()
        for b in range(n):
            pr=[]
            for i in range(6):
                q=i/5; rr=r*(.3+.66*q); a0=2*math.pi*b/n+q*.42; w=(2*math.pi/n)*(.82-.1*q); tw=depth*(.42-.12*q)
                row=[]
                for k in range(4): e=k/3; a=a0+w*e; row.append(t.verts.new((rr*math.cos(a),rr*math.sin(a),tw*(1-2*e)+.12*depth*math.sin(math.pi*e))))
                pr.append(row)
            for i in range(5):
                for k in range(3): f=t.faces.new((pr[i][k],pr[i+1][k],pr[i+1][k+1],pr[i][k+1])); f.smooth=True
        g=bmesh.ops.solidify(t,geom=list(t.faces),thickness=r*.02); bmesh.ops.recalc_face_normals(t,faces=t.faces)
        M=Matrix.Translation((x,y,z))@(rot or Matrix()); s._add(t,blade,M)
        t=bmesh.new(); bmesh.ops.create_cone(t,cap_ends=True,segments=24,radius1=r*.34,radius2=r*.3,depth=depth*1.05)
        for f in t.faces: f.smooth=len(f.verts)==4
        s._add(t,hub,M)
        if lab: s.decal(0,0,0,r*.4,r*.4,lab,rot=M@Matrix.Translation((0,0,depth*.535)))
    def build(s):
        me=bpy.data.meshes.new(s.name); bmesh.ops.triangulate(s.bm,faces=[f for f in s.bm.faces if len(f.verts)>4]); s.bm.to_mesh(me)
        o=bpy.data.objects.new(s.name,me); bpy.context.scene.collection.objects.link(o)
        for m in s.mats: me.materials.append(m)
        me.calc_loop_triangles(); o['tris']=len(me.loop_triangles); return o
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=16; sc.cycles.use_denoising=False
try:
    p=bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type='METAL'; p.get_devices(); [setattr(d,'use',True) for d in p.devices]; sc.cycles.device='GPU'
except Exception as e: print('cpu',e)
def bake(o,size,keepuv=False,ao=.75):
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active=o; me=o.data
    b=me.uv_layers.new(name='bake')
    if keepuv:
        for i,l in enumerate(me.uv_layers['decal'].data): b.data[i].uv=l.uv
    me.uv_layers.active=b; b.active_render=True
    if not keepuv:
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.0015); 
        bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.002,rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
    res={}
    def run(kind,typ,samples,nc):
        im=bpy.data.images.new(o.name+kind,size,size,float_buffer=False); im.colorspace_settings.name='Non-Color' if nc else 'sRGB'
        for m in me.materials:
            n=m.node_tree.nodes.new('ShaderNodeTexImage'); n.image=im; n.name='BK'; m.node_tree.nodes.active=n; n.select=True
        sc.cycles.samples=samples; sc.render.bake.margin=6
        if typ=='NORMAL': bpy.ops.object.bake(type='NORMAL',normal_space='TANGENT')
        else: bpy.ops.object.bake(type=typ)
        for m in me.materials: m.node_tree.nodes.remove(m.node_tree.nodes['BK'])
        a=np.empty(size*size*4,dtype=np.float32); im.pixels.foreach_get(a); res[kind]=a.reshape(size,size,4); bpy.data.images.remove(im)
    def emit(kind,fn,nc):
        und=[]
        for m in me.materials:
            nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); out=[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0]; old=out.inputs[0].links[0].from_socket; fn(m,nt,e); nt.links.new(e.outputs[0],out.inputs[0]); und.append((nt,e,out,old))
        run(kind,'EMIT',8,nc)
        for nt,e,out,old in und: nt.links.new(old,out.inputs[0]); nt.nodes.remove(e)
    def fc(m,nt,e): n,i=m['_c'].split('|'); nt.links.new(nt.nodes[n].outputs[int(i)],e.inputs[0])
    def fv(k):
        def f(m,nt,e):
            if '_'+k in m: nt.links.new(nt.nodes[m['_'+k]].outputs[0],e.inputs[0])
            else: v=m[k]; e.inputs[0].default_value=(v,v,v,1)
        return f
    emit('col',fc,False); emit('rgh',fv('r'),True); emit('met',fv('m'),True); run('nrm','NORMAL',16,True)
    w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.light_settings.distance=.35; run('ao','AO',64,True)
    a=res['ao'][:,:,:1]; res['col'][:,:,:3]*=(1-ao)+ao*np.clip(a,0,1)**1.1
    paths={}
    for k in ('col','rgh','met','nrm'):
        im=bpy.data.images.new(o.name+'_f'+k,size,size); im.colorspace_settings.name='sRGB' if k=='col' else 'Non-Color'; d=res[k].copy(); d[:,:,3]=1; im.pixels.foreach_set(d.ravel()); p=f'{OUT}/{o.name}_{k}.png'; im.filepath_raw=p; im.file_format='PNG'; im.save(); paths[k]=p
    # swap to one game-ready material
    m=bpy.data.materials.new(o.name+'_M'); m.use_nodes=True; nt=m.node_tree; bs=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
    def tex(k,nc): t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(paths[k]); t.image.colorspace_settings.name='Non-Color' if nc else 'sRGB'; return t.outputs[0]
    nt.links.new(tex('col',0),bs.inputs['Base Color']); nt.links.new(tex('rgh',1),bs.inputs['Roughness']); nt.links.new(tex('met',1),bs.inputs['Metallic']); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tex('nrm',1),nm.inputs['Color']); nt.links.new(nm.outputs[0],bs.inputs['Normal'])
    return m
def apply(o,m):
    o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.material_index=0
    d=o.data.uv_layers['decal']; o.data.uv_layers.remove(d)
def scene(cam,look,path,res=(1500,1000),lens=50,floor=None,exp=0):
    w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value=(.55,.6,.7,1); bg.inputs[1].default_value=.55
    for n,loc,e,s,c in (('k',(-2.5,3,4),130,1.4,(1,.86,.68)),('f',(3,1,3),45,2,(.75,.85,1)),('r',(0,-3,2),25,2,(1,1,1))):
        l=bpy.data.lights.new(n,'AREA'); l.energy=e; l.size=s; l.color=c; o=bpy.data.objects.new(n,l); sc.collection.objects.link(o); o.location=Vector(loc)+Vector(look); o.rotation_euler=(Vector(look)-o.location).to_track_quat('-Z','Y').to_euler()
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); sc.collection.objects.link(o); o.location=cam; o.rotation_euler=(Vector(look)-Vector(cam)).to_track_quat('-Z','Y').to_euler(); sc.camera=o
    sc.render.resolution_x,sc.render.resolution_y=res; sc.cycles.samples=64; sc.cycles.use_denoising=True; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=exp; sc.render.filepath=path; sc.render.image_settings.file_format='JPEG'; bpy.ops.render.render(write_still=True)
