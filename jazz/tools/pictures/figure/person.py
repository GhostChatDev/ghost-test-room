"""The solid one of tools/pictures/people.py, in a Python with Blender:  person.py <recipe.json> <bones.json> look=mira.png at=idle:0,run:3 glb=mira.glb
Clay by formula (clay.py, form.py), the moves of the drawn hero (motion.py), the picture with one thin line and white touches (ink.py)."""
import colorsys, json, math, os, sys, time
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(HERE+'/../../..')
sys.path[:0]=[HERE,ROOT+'/tools/pictures',ROOT+'/tools/godot/blender']
import bpy, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import form, ink, motion, people, arms, desk
HEAD=np.array([-0.012,0,1.40]); BIG=1.13
rgb=lambda h:[int(h[i:i+2],16)/255 for i in (1,3,5)]
def cel(c,v,s=1.0,turn=0.0):
    h,q,b=colorsys.rgb_to_hsv(*c); to=((0.72-h+0.5)%1)-0.5; return list(colorsys.hsv_to_rgb((h+max(min(to,turn),-turn))%1,min(q*s,1),b*v))
def tone(c,kind='cloth'):
    c=rgb(c); return dict(base=c,shade=cel(c,0.70,1.10,0.03),deep=cel(c,0.48,1.15,0.06),light=[x+(1-x)*0.45 for x in c],kind=kind)
def tones(p):
    mid=lambda k: p[k][2] if isinstance(p[k],list) else p[k]
    T={n:tone(mid(k)) for n,k in dict(coat='coat',lining='lining',trim='trim',shirt='shirt',legs='legs',boots='boots').items()}
    T['hair']=tone(mid('hair_colour'),'hair'); T['scarf']=tone(mid('scarf')) if p['scarf'] else T['trim']
    sk=people.SKIN[p['skin']]; T['skin']=dict(base=rgb(sk[3]),shade=rgb(sk[2]),deep=rgb(sk[1]),light=rgb(sk[4]),kind='skin')
    T['face']={**T['skin'],'kind':'face','blush':rgb('#f58a78')}
    T['gold']=tone('#f0b848','metal'); T['belt']=tone('#5a3a30'); T['sole']=tone('#3a2c34'); T['plate']=tone(mid('coat'),'metal'); T['straw']=tone(mid('hat') if 'hat' in p else '#c8963c')
    e=people.ramp(p['eyes']); 
    for n,c in dict(white='#ffffff',iris_dark=e[1],iris=e[2],iris_light=e[3],pupil='#1c1028',glint='#ffffff',lash='#2a1626',brow=people.ramp(mid('hair_colour'))[1],mouth='#a04848').items(): T[n]=dict(base=rgb(c),shade=rgb(c),deep=rgb(c),light=rgb(c),kind='eye')
    return T
def smooth(spots,faces,times):
    """Each point a little towards its neighbours."""
    f=np.asarray(faces); e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,3]],f[:,[3,0]]]); e=np.concatenate([e,e[:,::-1]]); n=np.bincount(e[:,0],minlength=len(spots))[:,None]
    for _ in range(times):
        m=np.stack([np.bincount(e[:,0],spots[e[:,1],i],len(spots)) for i in range(3)],1)/np.maximum(n,1); spots=spots*0.5+m*0.5
    return spots
def clay(p):
    j,parts=form.body(p); b=motion.rest({**j}); out=[]
    big=lambda s:HEAD+(np.asarray(s)-HEAD)*BIG
    for n,(s,f,c,bones) in parts.items():
        s=smooth(s,f,3 if n in ('face','ears') else 5)
        if n=='face': face=(s,f)
        out.append([n,big(s) if bones==['head'] else s,f,'face' if n=='face' else c,bones,0.13 if n in('tails','skirt') else 0.055])
    tree=BVHTree.FromPolygons([tuple(v) for v in face[0]],[tuple(int(i) for i in q) for q in face[1]])
    front=lambda y,z:np.array([(tree.ray_cast(Vector((0.3,a,c)),Vector((-1,0,0)))[0] or Vector((0.06,0,0))).x for a,c in zip(y,z)])
    for i,(s,f,c,bones) in enumerate(form.hair(p)): out.append(['hair',big(s),f,c,bones,0.10])
    for s,f,c,bones in form.eyes(p,front): out.append(['eye',big(s),f,c,bones,0.05])
    if p.get('scarf'):
        for name,y,x in (('sash',-0.035,-0.105),('sash_end',0.04,-0.10)):
            k=motion.CHAINS[name]; seg=b[name+'_0'][0]-b[name+'_0'][1]; way=[b[name+'_0'][0]+[0.03,0,0.02]]+[b[f'{name}_{i}'][1]+[0.012*math.sin(i*2+y*9),0,0] for i in range(k)]
            s,f=form.lock(way,[0.045,0.062,0.070,0.074,0.080],[0.02,0.014,0.012,0.012,0.010],way[0]+[1.0,0,-0.3],turns=30); out.append([name,s,f,'scarf',[f'{name}_{i}' for i in range(k)],0.06])
    T=tones(p)
    if p.get('weapon'):
        book=json.load(open(ROOT+'/starters/side-action/game/arms.json')); u=motion.M/4*0.74; at=b['weapon'][0]
        for i,q in enumerate(book['arms'][p['weapon']]['parts']):
            if not q['ramp']: continue
            pts=[(x*u,-y*u) for x,y in arms.points(q['path'])]
            keep=[pts[0]]; [keep.append(c) for c in pts[1:] if math.dist(c,keep[-1])>0.004]
            if math.dist(keep[0],keep[-1])<0.004: keep.pop()
            blade=q['ramp'] in arms.BLADES; deep=(0.011 if blade else 0.020)+0.0012*i; n=len(keep)
            c=np.array(keep); mid=c.mean(0)
            inner=inset(c,0.010 if blade else 0.006)
            rows=[np.stack([v[:,0],np.full(n,d),v[:,1]],1) for v,d in ((inner,-deep),(c,-0.0015 if blade else -deep*0.6),(c,0.0015 if blade else deep*0.6),(inner,deep))]
            f=[(r*n+a,r*n+(a+1)%n,(r+1)*n+(a+1)%n,(r+1)*n+a) for r in range(3) for a in range(n)]+[tuple(range(n))[::-1],tuple(3*n+a for a in range(n))]
            name='arm_'+q['ramp']; T.setdefault(name,tone(book['ramps'][q['ramp']][2],'metal' if blade else 'cloth')); out.append(['weapon',np.concatenate(rows)+at,f,name,['weapon'],1])
    return j,b,out,T
def inset(c,d):
    a,b=np.roll(c,1,0),np.roll(c,-1,0); t=b-a; t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-9); n=np.stack([-t[:,1],t[:,0]],1)
    area=0.5*np.sum(c[:,0]*np.roll(c[:,1],-1)-np.roll(c[:,0],-1)*c[:,1]); n*=np.sign(area)
    wide=np.array([np.min(np.linalg.norm(c[(np.arange(len(c))-i)%len(c)>0]-q,axis=1)) for i,q in enumerate(c)])
    # never over the middle of a thin place: as far as the other side allows
    far=np.full(len(c),d)
    for i,(q,m) in enumerate(zip(c,n)):
        v=c-q; along=v@m; side=np.abs(v@np.array([m[1],-m[0]])); hit=along[(along>1e-4)&(side<0.012)]; 
        if len(hit): far[i]=min(d,hit.min()*0.45)
    return c+n*far[:,None]
def scene(out,b,mats=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); M={}; O=[]; by={}
    for n,s,f,c,bones,soft in out:
        if mats is not None: s=motion.bend(s,bones,motion.weights(s,bones,b,soft),mats)
        by.setdefault(c,[]).append((s,f))
    for c,L in by.items():
        at=0; V=[]; F=[]
        for s,f in L: V.append(s); F+= [tuple(int(i)+at for i in q) for q in f]; at+=len(s)
        m=bpy.data.meshes.new(c); m.from_pydata(np.concatenate(V).tolist(),[],F); o=bpy.data.objects.new(c,m); bpy.context.collection.objects.link(o); m.materials.append(bpy.data.materials.new(c))
        m.polygons.foreach_set('use_smooth',[True]*len(m.polygons)); 
        if c.startswith('arm_'): m.set_sharp_from_angle(angle=math.radians(30))
        O.append(o)
    return O
def aim(T,mats):
    m=mats['head'] if mats else np.eye(4); f=lambda q:(m@np.append(np.asarray(q),1))[:3]
    T['face']['round']=f(HEAD+np.array([-0.012,0,0.10])*BIG); T['face']['cheeks']=[f(HEAD+(np.array([0.06,y*0.050,1.4375])-HEAD)*BIG) for y in (-1,1)]
    return T

def glb(p,said,path,most=15000):
    """For a game: fewer triangles, one skin, one bone for each part, every move at 30 pictures a second."""
    from mathutils import Matrix
    j,b,out,T=clay(p); bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene; s.render.fps=30
    names=[n for n in b if n!='weapon' or p.get('weapon')]
    frame=bpy.data.armatures.new('bones'); rig=bpy.data.objects.new(p['name'],frame); s.collection.objects.link(rig); bpy.context.view_layer.objects.active=rig; bpy.ops.object.mode_set(mode='EDIT')
    for n in names:
        e=frame.edit_bones.new(n); e.head=Vector(b[n][0]); e.tail=Vector(b[n][0])+Vector((0,0,0.1)); e.roll=0
    bpy.ops.object.mode_set(mode='OBJECT'); rest={n:np.array(frame.bones[n].matrix_local) for n in names}
    by={}; total=sum(len(f) for _,_,f,_,_,_ in out)*2
    for n,v,f,c,bones,soft in out: by.setdefault(c,[]).append((v,f,bones,motion.weights(v,bones,b,soft)))
    for c,L in by.items():
        V=[];F=[];at=0
        for v,f,_,_ in L: V.append(v); F+=[tuple(int(i)+at for i in q) for q in f]; at+=len(v)
        m=bpy.data.meshes.new(c); m.from_pydata(np.concatenate(V).tolist(),[],F); o=bpy.data.objects.new(c,m); s.collection.objects.link(o)
        mat=bpy.data.materials.new(c); mat.use_nodes=True; col=T[c]['base']; lin=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in col]
        q=mat.node_tree.nodes['Principled BSDF']; q.inputs['Base Color'].default_value=(*lin,1); q.inputs['Roughness'].default_value=0.9; mat['kind']=T[c]['kind']; m.materials.append(mat)
        at=0
        for v,_,bones,w in L:
            for i,n in enumerate(bones):
                g=o.vertex_groups.get(n) or o.vertex_groups.new(name=n)
                for k in np.nonzero(w[:,i]>0.01)[0]: g.add([int(k)+at],float(w[k,i]),'REPLACE')
            at+=len(v)
        m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
        if T[c]['kind']!='eye' and not c.startswith('arm_') and total>most:
            d=o.modifiers.new('less','DECIMATE'); d.ratio=min(1.0,most/total*(1.8 if c in('face','hair') else 1.0)); bpy.context.view_layer.update()
            less=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data=less
        o.parent=rig; o.modifiers.new('bones','ARMATURE').object=rig
    rig.animation_data_create()
    for clip,mv in said.items():
        a=bpy.data.actions.new(clip); a.use_fake_user=True; rig.animation_data.action=a; last={}
        for i,st in enumerate(mv['steps']):
            mats=motion.pose(st,j,b)
            for n in names:
                k=Matrix(np.linalg.inv(rest[n])@mats[n]@rest[n]); loc,rot,_=k.decompose(); pb=rig.pose.bones[n]; pb.rotation_mode='QUATERNION'
                if n in last and rot.dot(last[n])<0: rot.negate()
                last[n]=rot.copy(); pb.location=loc; pb.rotation_quaternion=rot; pb.keyframe_insert('location',frame=i); pb.keyframe_insert('rotation_quaternion',frame=i)
        a.use_frame_range,a.frame_start,a.frame_end,a.use_cyclic=True,0,len(mv['steps'])-1,mv['loop']
    rig.animation_data.action=None
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_yup=True,export_animation_mode='ACTIONS',export_force_sampling=True,export_optimize_animation_size=True,export_extras=True)
    return sum(len(o.data.polygons) for o in s.collection.objects if o.type=='MESH')
if __name__=='__main__':
    o=dict(w.split('=',1) for w in sys.argv[3:]); p={**people.FIRST,**json.load(open(sys.argv[1]))}; said=json.load(open(sys.argv[2]))['clips']
    if 'look' in o:
        j,b,out,T=clay(p); pics=[]; n=int(o.get('px',640)); bg=np.array(rgb(o.get('ground','#ccdbe3')))
        for q in o.get('at','idle:0').split(','):
            clip,i=q.split(':'); st=said[clip]['steps']; mats=motion.pose(st[min(int(i),len(st)-1)],j,b); O=scene(out,b,mats); aim(T,mats)
            pics.append(ink.draw(ink.passes(O,(0.62,-0.78,0.10),(0.10,0,0.92),2.05,n,n,2),T,bg,1.2*n/640))
        w=min(int(o.get('across',3)),len(pics))
        while len(pics)%w: pics.append(np.concatenate([np.broadcast_to(bg,(n,n,3)),np.ones((n,n,1))],-1))
        desk.write_png(o['look'],np.concatenate([np.concatenate(pics[i:i+w],1) for i in range(0,len(pics),w)],0)); print('PERSON:',o['look'])
    if 'glb' in o: print('PERSON:',o['glb'],glb(p,said,o['glb'],int(o.get('faces',15000))),'faces')
