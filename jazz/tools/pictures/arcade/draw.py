"""The arcade look: clay (../figure/clay.py) lit by Blender, then painted as pixels: few tones, a hard dark line, crevices and folds. Used by wardrobe.py and cast.py."""
import math, os, sys, tempfile, time
HERE=os.path.dirname(os.path.abspath(__file__)); TOOLS=os.path.abspath(HERE+'/../..')+'/'
sys.path[:0]=[HERE,TOOLS+'pictures/figure',TOOLS+'pictures',TOOLS+'godot/blender']
import numpy as np
try:
    import bpy
    from mathutils import Matrix, Vector
except ImportError: bpy=None                                # the clay and the bones need no Blender, only the light does
from clay import ball, bone, box, carve, common, grid, lock, melt, skin, way
A=np.array
def unit(v): v=A(v,float); return v/np.linalg.norm(v)
def noise(q,f,seed=0):
    r=np.random.default_rng(seed); out=0
    for i in range(5):
        k=r.normal(size=3); k=k/np.linalg.norm(k)*f*(0.7+0.25*i); out=out+np.sin(q@k+r.uniform(0,6.28))/(1+0.3*i)
    return out/3
def ridges(q,at,axis,wide,deep,many,seed=0,twist=1.0):
    """gathered cloth round a joint"""
    axis=unit(axis); d=q-A(at); z=d@axis; side=unit(np.cross(axis,[0.3,1,0.2])); up=np.cross(axis,side)
    a=np.arctan2(d@up,d@side); r=np.sin(z*many*6.28/wide*0.5+twist*2.0*np.sin(a+seed)+1.1*np.sin(2*a+seed*1.7))
    return deep*np.exp(-(z/wide)**2)*np.maximum(r,-0.45)
class Model:
    def __init__(s): s.parts=[]
    def add(s,name,low,high,f,mat,step=0.0045,times=3):
        axes,q=grid(low,high,step); d=f(q)
        if not (d<0).any(): print('empty',name); return
        p,fc=skin(d,axes); s.parts.append([name,smooth(p,fc,times),fc,mat])
    def raw(s,name,p,f,mat): s.parts.append([name,A(p),f,mat])
def smooth(spots,faces,times):
    f=A(faces); e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,3]],f[:,[3,0]]]); e=np.concatenate([e,e[:,::-1]]); n=np.bincount(e[:,0],minlength=len(spots))[:,None]
    for _ in range(times): spots=spots*0.5+0.5*np.stack([np.bincount(e[:,0],spots[e[:,1],i],len(spots)) for i in range(3)],1)/np.maximum(n,1)
    return spots
def _glow(name,wire):
    m=bpy.data.materials.new(name); m.cycles.emission_sampling='NONE'; m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e,o=t.nodes.new('ShaderNodeEmission'),t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],o.inputs['Surface']); wire(t,e); return m
def read(path):
    im=bpy.data.images.load(path,check_existing=False); w,h=im.size; o=np.empty(w*h*4,np.float32); im.pixels.foreach_get(o); bpy.data.images.remove(im); return o.reshape(h,w,4)[::-1].copy()
class Stage:
    """Per ray: material, piece, normal, depth, key light with its shadows, rim light, how open it lies. stand(points) moves the pieces, take() looks again."""
    def __init__(z,parts,look,at,tall,w,h,fine=4,key=(-0.55,0.75,0.62),rim=(0.9,0.35,-0.55),reach=0.16,threads=0):
        bpy.ops.wm.read_factory_settings(use_empty=True); s=z.s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles; c.device='CPU'; c.use_denoising=False; c.max_bounces=0; c.use_adaptive_sampling=False; c.pixel_filter_type='BOX'; c.filter_width=0.01
        s.render.resolution_x,s.render.resolution_y=w*fine,h*fine; s.render.film_transparent=True; s.view_settings.view_transform='Raw'; i=s.render.image_settings; i.file_format,i.color_mode,i.color_depth='OPEN_EXR','RGBA','32'; i.exr_codec='NONE'
        if threads: s.render.threads_mode='FIXED'; s.render.threads=threads
        # one mesh for all pieces: which one a point belongs to stands in an attribute, so that a new pose costs little
        z.mats=sorted({p[3] for p in parts}); z.key,z.rim=key,rim; z.info=dict(named=[p[0] for p in parts],w=w,h=h,fine=fine,tall=tall,at=A(at,float)); faces=[]; start=0; who=[]; hard=[]
        for n,(name,p,f,mat) in enumerate(parts):
            faces+=[tuple(int(k)+start for k in q) for q in f]; start+=len(p); who.append(np.tile([(z.mats.index(mat)+1)/64,(n+1)/256,0,1],(len(p),1))); hard.append(np.full(len(p),mat.startswith('steel') or name.startswith('hard')))
        m=z.mesh=bpy.data.meshes.new('all'); m.from_pydata(np.concatenate([p[1] for p in parts]).tolist(),[],faces); m.polygons.foreach_set('use_smooth',[True]*len(m.polygons)); m.set_sharp_from_angle(angle=math.radians(28))
        if 'sharp_edge' in m.attributes:
            e=np.zeros(len(m.edges)*2,np.int32); m.edges.foreach_get('vertices',e); q=m.attributes['sharp_edge'].data; v=np.zeros(len(q),bool); q.foreach_get('value',v); q.foreach_set('value',v&np.concatenate(hard)[e[::2]])
        m.attributes.new('who','FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate(who).astype(np.float32).ravel()); m.materials.append(None); s.collection.objects.link(bpy.data.objects.new('all',m))
        look=Vector(look).normalized(); eye=bpy.data.objects.new('eye',bpy.data.cameras.new('eye')); s.collection.objects.link(eye); eye.data.type='ORTHO'; eye.data.ortho_scale=tall*max(w/h,1.0); eye.matrix_world=Matrix.Translation(Vector(at)+look*6)@look.to_track_quat('Z','Y').to_matrix().to_4x4(); s.camera=eye
        R=eye.matrix_world.to_3x3(); z.right,z.up,z.L=A(R@Vector((1,0,0))),A(R@Vector((0,1,0))),A(look); z.info.update(right=z.right,up=z.up,look=z.L)
        z.sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); s.collection.objects.link(z.sun); z.sun.data.energy=math.pi; z.sun.data.angle=0.05
        def ao(t,e): a=t.nodes.new('ShaderNodeAmbientOcclusion'); a.inputs['Distance'].default_value=reach; a.samples=8; t.links.new(a.outputs['AO'],e.inputs[0])
        geo=lambda k:_glow(k,lambda t,e:t.links.new(t.nodes.new('ShaderNodeNewGeometry').outputs[k],e.inputs[0]))
        z.white=bpy.data.materials.new('white'); z.white.use_nodes=True; nt=z.white.node_tree; nt.nodes.clear(); d,o=nt.nodes.new('ShaderNodeBsdfDiffuse'),nt.nodes.new('ShaderNodeOutputMaterial'); d.inputs[0].default_value=(1,1,1,1); nt.links.new(d.outputs[0],o.inputs['Surface'])
        z.normal,z.spot,z.open=geo('Normal'),geo('Position'),_glow('ao',ao)
        def tell(t,e): a=t.nodes.new('ShaderNodeAttribute'); a.attribute_name='who'; t.links.new(a.outputs['Color'],e.inputs[0])
        z.ids=_glow('ids',tell)
    def stand(z,points):
        z.mesh.vertices.foreach_set('co',np.concatenate(points).astype(np.float32).ravel()); z.mesh.update()
    def lamp(z,v): z.sun.matrix_world=Vector(unit(v[0]*z.right+v[1]*z.up+v[2]*z.L)).to_track_quat('Z','Y').to_matrix().to_4x4()
    def take(z,fast=False):
        out={}; s=z.s
        with tempfile.TemporaryDirectory() as desk:
            def shot(what,choose,samples=1):
                z.mesh.materials[0]=choose
                s.cycles.samples=samples; s.render.filepath=os.path.join(desk,what+'.exr'); bpy.ops.render.render(write_still=True); out[what]=read(s.render.filepath)
            shot('id',z.ids); shot('normal',z.normal); shot('place',z.spot)
            z.lamp(z.key); shot('key',z.white,1 if fast else 2); z.lamp(z.rim); shot('rim',z.white,1); shot('ao',z.open,1 if fast else 4)
        seen=out['id'][...,3]>0.5; g=dict(z.info)
        g.update(seen=seen,mat=np.where(seen,np.rint(out['id'][...,0]*64).astype(int)-1,-1),piece=np.where(seen,np.rint(out['id'][...,1]*256).astype(int)-1,-1),n=out['normal'][...,:3],far=np.where(seen,-(out['place'][...,:3]@z.L),1e3),key=out['key'][...,0],rim=out['rim'][...,0],ao=out['ao'][...,0],names=z.mats); return g
def shoot(model,look,at,tall,w,h,fine=4,**more): return Stage(model.parts,look,at,tall,w,h,fine,**more).take()
def project(g,p): d=A(p)-g['at']; k=g['h']/g['tall']; return g['w']/2+(d@g['right'])*k, g['h']/2-(d@g['up'])*k
def hexs(c): return A([int(c[i:i+2],16) for i in (1,3,5)],float)
def pixels(g,ramps,line='#0b0a10',gain=None):
    f=g['fine']; h,w=g['h'],g['w']; blocks=lambda a:a.reshape(h,f,w,f).swapaxes(1,2).reshape(h,w,-1)
    piece,mat,far=blocks(g['piece']),blocks(g['mat']),blocks(g['far']); full=(piece>=0).sum(-1)*2>=f*f
    many=np.where(piece>=0,(piece[...,None]==piece[...,None,:]).sum(-1),0); who=np.where(full,np.take_along_axis(piece,many.argmax(-1)[...,None],-1)[...,0],-1)
    mine=(piece==who[...,None])&full[...,None]; cnt=np.maximum(mine.sum(-1),1); mean=lambda a:np.where(mine,blocks(a),0).sum(-1)/cnt
    m=np.where(full,np.where(mine,mat,-1).max(-1),-1); key,rim,ao=mean(g['key']),mean(g['rim']),mean(g['ao']); depth=np.where(full,mean(np.where(g['seen'],g['far'],0)),1e3)
    ny=mean((g['n']@g['up'])); nx=mean(g['n']@g['right']); nz=mean(g['n']@g['look'])
    val=np.clip(0.16+0.78*np.clip(key,0,1)**0.85,0,1)*np.clip(0.30+0.85*ao,0,1.05)+0.05*ny
    if 'calm' in g:                                         # a small face: big soft planes instead of every hollow
        on=who==g['calm']; many=total=0
        for a in (-1,0,1):
            for b in (-1,0,1): o=np.roll(np.roll(on,a,0),b,1); many=many+o; total=total+np.where(o,np.roll(np.roll(val,a,0),b,1),0)
        val=np.where(on,0.40*val+0.35*total/np.maximum(many,1)+0.25*0.70,val)
    out=np.zeros((h,w,4),np.uint8); T=np.zeros((h,w),int); N={}
    for i,name in enumerate(g['names']):
        r=ramps[name]; n=len(r); on=m==i; v=val.copy(); 
        if name.startswith('steel'): v=np.clip(0.12+0.55*key**0.7+0.55*np.clip(np.sin(ny*5.2+nx*3.0+0.6),0,1)**2.0+0.25*ny,0,1)*np.clip(0.4+0.7*ao,0,1)
        if name.startswith('leather'): v=v+0.35*(np.clip(key,0,1)**6)
        v=v+(gain or {}).get(name,0); t=np.clip((v*n).astype(int),0,n-1); t=np.where((rim>g.get('edge',(0.45,3))[0])&(key<0.35)&(nz<(0.62 if 'edge' not in g else 0.70)),np.maximum(t,n-g.get('edge',(0.45,3))[1]),t); T=np.where(on,t,T); N[i]=n
    # fingers: a fine shade between two of them, no hard line where hand, finger and arm are one
    finger=np.array([q.startswith('finger') for q in g['named']]+[False]); flesh=np.array([q.startswith(('finger','hand','arm')) and not q.startswith('hard') for q in g['named']]+[False]); shade=np.zeros((h,w),bool)
    for a,b in ((0,1),(1,0),(0,-1),(-1,0)):
        o=np.roll(np.roll(who,-a,0),-b,1); shade|=full&(o>=0)&(o!=who)&finger[who]&flesh[o]&((who>o)|~finger[o])
    small=g['h']/g['tall']<100                              # in a game a hand is seven dots wide: two pairs of fingers and one line, four lines would be a chessboard
    if small:
        pair=np.array([{'0':1,'1':1,'2':2,'3':2}.get(q[-1],3) if q.startswith('finger') else 0 for q in g['named']]+[0]); shade[:]=False
        for a,b in ((0,1),(1,0),(0,-1),(-1,0)): o=np.roll(np.roll(who,-a,0),-b,1); shade|=full&(o>=0)&(pair[who]==2)&(pair[o]==1)
    # no lonely pixels
    for _ in range(2):
        near=np.stack([np.where(np.roll(np.roll(who,a,0),b,1)==who,np.roll(np.roll(T,a,0),b,1),-1) for a,b in ((0,1),(0,-1),(1,0),(-1,0))],-1); n4=np.where(near>=0,(near[...,None]==near[...,None,:]).sum(-1),0); best=np.take_along_axis(near,n4.argmax(-1)[...,None],-1)[...,0]
        T=np.where(full&((near>=0).sum(-1)>=3)&(near!=T[...,None]).all(-1),best,T)
    if 'edge' in g:                                         # a fine light line right beside the dark one, along the back and the top only
        gone=lambda a,b:~np.roll(np.roll(full,a,0),b,1); lit=full&(gone(0,1)|gone(1,0))&~gone(-1,0)&(ny>-0.15)
        for i in N: T=np.where(lit&(m==i),np.maximum(T,N[i]-(1 if g['names'][i] in ('coat','mantle','trousers','cape','hat','shirt','tabard') else 2)),T)
    for i in np.nonzero(finger)[0]:                         # a finger is two dots thick: one tone for all of it, or it is only speckles
        on=who==i
        if on.any(): T[on]=max(int(np.floor(np.sort(T[on])[int(on.sum()*0.62)])),2)
    if small:                                               # one light for each pair, and the one that lies lower a tone darker: so the hand is round
        for k in ('fingerR','fingerL'):
            two=[np.isin(who,[i for i,q in enumerate(g['named']) if q.startswith(k) and pair[i]==j]) for j in (1,2)]; both=two[0]|two[1]
            if not both.any(): continue
            light=min(max(int(np.sort(T[both])[int(both.sum()*0.6)]),2),4); low=[np.nonzero(p)[0].mean() if p.any() else -1 for p in two]
            for p,y in zip(two,low): T[p]=light-(y==max(low) and min(low)>=0)
            thumb=np.isin(who,[i for i,q in enumerate(g['named']) if q==k+'t']); T[thumb]=np.minimum(T[thumb],4)
    T=np.where(shade,np.maximum(T-2,1),T)
    for i,name in enumerate(g['names']):
        r=A([hexs(c) for c in ramps[name]]); on=m==i; out[on,:3]=r[T[on]]; out[on,3]=255
    L=hexs(line); k=g['tall']/h; edge=np.zeros((h,w),bool)
    for a,b in ((0,1),(0,-1),(1,0),(-1,0)):
        o=np.roll(np.roll(who,-a,0),-b,1); df=np.roll(np.roll(depth,-a,0),-b,1); lean=k*1.7/np.maximum(nz,0.25)
        edge|=full&(o>=0)&(o!=who)&~(flesh[who]&flesh[o])&(depth-df>0.012+lean)|full&(o==who)&(depth-df>0.030+2.2*lean)
    out[edge,:3]=L*0.75+out[edge,:3]*0.12
    ring=np.zeros_like(full); ring[1:]|=full[:-1]; ring[:-1]|=full[1:]; ring[:,1:]|=full[:,:-1]; ring[:,:-1]|=full[:,1:]; ring&=~full; out[ring]=(*L,255); g['who'],g['depth']=who,depth
    return out
def stamp(im,rows,at,colours):
    x0,y0=int(round(at[0])),int(round(at[1]))
    for y,r in enumerate(rows):
        for x,ch in enumerate(r):
            if ch in colours and 0<=y0+y<im.shape[0] and 0<=x0+x<im.shape[1]: im[y0+y,x0+x]=(*hexs(colours[ch]).astype(int),255)
