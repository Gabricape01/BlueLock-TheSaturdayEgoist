import numpy as np, trimesh as tm, json, struct, math, os
from scipy.spatial.transform import Rotation as R
from pathlib import Path
D=Path(__file__).parent
nodes=[]; meshes=[]; mats=[]; blobs=bytearray(); views=[]; acc=[]; pieces=[]
colors={ 'skin':('#f5c2a0',), 'skinShadow':('#dc9c7d',), 'hair':('#142034',), 'hairLight':('#253b57',), 'blue':('#194cb6',), 'blueLight':('#2979df',), 'black':('#111927',), 'white':('#e9f4ff',), 'iris':('#2e8de5',), 'pupil':('#101b38',), 'mouth':('#773e42',), 'sole':('#d7edf7',), 'ball':('#f2f5ee',), 'panel':('#18334b',)}
def color(k): return [int(colors[k][0][i:i+2],16)/255 for i in (1,3,5)]
def mat(k):
 if k not in [m['name'] for m in mats]: mats.append({'name':k,'pbrMetallicRoughness':{'baseColorFactor':[*color(k),1],'metallicFactor':0,'roughnessFactor':.85}})
 return [m['name'] for m in mats].index(k)
def accessor(a,ctype,typ,target=None):
 a=np.ascontiguousarray(a); n=len(blobs); blobs.extend(a.tobytes()); size=len(blobs)-n
 while len(blobs)%4: blobs.append(0)
 v={'buffer':0,'byteOffset':n,'byteLength':size};
 if target:v['target']=target
 views.append(v); d={'bufferView':len(views)-1,'componentType':ctype,'count':len(a),'type':typ}
 if typ=='VEC3' and target==34962:d.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
 if typ=='SCALAR' and ctype==5126:d.update(min=[float(a.min())],max=[float(a.max())])
 acc.append(d);return len(acc)-1
def node(name,t=(0,0,0),parent=None):
 i=len(nodes);nodes.append({'name':name,'translation':list(t),'children':[]})
 if parent is not None:nodes[parent]['children'].append(i)
 return i
def add(parent,name,mesh,k):
 mesh=mesh.copy(); mesh.remove_unreferenced_vertices(); p=np.array(mesh.vertices,dtype='<f4'); f=np.array(mesh.faces,dtype='<u4').reshape(-1); norm=np.array(mesh.vertex_normals,dtype='<f4')
 m={'name':name,'primitives':[{'attributes':{'POSITION':accessor(p,5126,'VEC3',34962),'NORMAL':accessor(norm,5126,'VEC3',34962)},'indices':accessor(f,5125,'SCALAR',34963),'material':mat(k)}]}; meshes.append(m); n=node(name,parent=parent);nodes[n]['mesh']=len(meshes)-1;pieces.append((n,mesh,k));return n
def ell(p,name,c,s,k,sub=2):
 m=tm.creation.icosphere(subdivisions=sub);m.vertices*=s;m.vertices+=c;return add(p,name,m,k)
def tapered(p,name,a,b,r1,r2,k,n=12,flat=False):
 a=np.array(a); b=np.array(b); axis=(b-a)/np.linalg.norm(b-a);u=np.cross(axis,[0,0,1] if abs(axis[2])<.9 else [1,0,0]);u/=np.linalg.norm(u);v=np.cross(axis,u)
 if np.isscalar(r1):r1=(r1,r1)
 if np.isscalar(r2):r2=(r2,r2)
 verts=[a+u*r1[0]*np.cos(t)+v*r1[1]*np.sin(t) for t in np.linspace(0,2*np.pi,n,endpoint=False)]+[b+u*r2[0]*np.cos(t)+v*r2[1]*np.sin(t) for t in np.linspace(0,2*np.pi,n,endpoint=False)]+[a,b];faces=[]
 for i in range(n):j=(i+1)%n;faces.extend([(i,j,n+j),(i,n+j,n+i),(2*n,j,i),(2*n+1,n+i,n+j)])
 m=tm.Trimesh(verts,faces,process=False);m.fix_normals();return add(p,name,m,k)
def box(p,name,c,s,k):
 m=tm.creation.box(extents=s);m.apply_translation(c);return add(p,name,m,k)
def patch(p,name,verts,k):
 m=tm.Trimesh(vertices=verts,faces=[(0,i,i+1) for i in range(1,len(verts)-1)],process=False);return add(p,name,m,k)
# Coordinate Y up, face +Z. Character is 1.83m tall.
root=node('Isagi_Yoichi');hip=node('Hips',(0,.91,0),root);spine=node('Spine',(0,.08,0),hip);head=node('Head',(0,.455,0),spine)
ell(hip,'Shorts pelvis',(0,.015,0),(.16,.11,.105),'black')
# torso built with custom elliptical rings
rings=[(0,.135,.091),(.10,.141,.10),(.25,.195,.112),(.35,.188,.09),(.39,.105,.073)]
verts=[];N=24
for y,rx,rz in rings:
 for t in np.linspace(0,2*np.pi,N,endpoint=False):verts.append([rx*np.cos(t),y,rz*np.sin(t)])
faces=[]
for j in range(len(rings)-1):
 for i in range(N): a=j*N+i;b=j*N+(i+1)%N;faces.extend([(a,b,b+N),(a,b+N,a+N)])
faces.extend([(0,i+1,i) for i in range(1,N-1)]);base=(len(rings)-1)*N;faces.extend([(base,base+i,base+i+1) for i in range(1,N-1)])
m=tm.Trimesh(verts,faces,process=False);m.fix_normals();add(spine,'Athletic jersey',m,'blue')
# jersey front details, surface conforming patches / lines
for s in [-1,1]:
 patch(spine,'Black side panel',[(s*.115,.015,.065),(s*.14,.12,.064),(s*.185,.28,.066),(s*.153,.30,.087),(s*.108,.17,.10),(s*.085,.015,.075)],'black')
 patch(spine,'Shoulder blue accent',[(s*.04,.365,.078),(s*.16,.33,.083),(s*.18,.28,.066),(s*.09,.30,.102)],'blueLight')
# collar/neck
ell(spine,'Collar',(0,.376,0),(.094,.026,.076),'black');tapered(spine,'Neck',(0,.37,0),(0,.455,0),.052,.049,'skin')
# chest number 11, thin 3D strips plus crest
for x in [-.025,.018]:
 box(spine,'11 vertical',(x,.205,.112),(.015,.083,.006),'white');box(spine,'11 cap',(x-.008,.239,.112),(.022,.014,.006),'white')
for x in [-.025,.018]:
 box(spine,'Back 11 vertical',(x,.205,-.111),(.015,.083,.006),'white');box(spine,'Back 11 cap',(x+.008,.239,-.111),(.022,.014,.006),'white')
patch(spine,'Chest badge',[(.085,.30,.101),(.121,.30,.091),(.121,.268,.093),(.103,.251,.103),(.084,.27,.107)],'white')
# head, sculpted outline with tapered jaw, rings
rings=[(-.008,.043,.054,.008),(.021,.071,.074,.006),(.062,.095,.086,.005),(.113,.105,.089,0),(.162,.099,.085,-.006),(.205,.070,.064,-.01),(.220,.025,.025,-.01)]
vs=[]; fs=[]
for y,rx,rz,z in rings:
 for t in np.linspace(0,2*np.pi,32,endpoint=False):vs.append((rx*np.cos(t),y,z+rz*np.sin(t)))
for j in range(len(rings)-1):
 for i in range(32):a=j*32+i;b=j*32+(i+1)%32;fs.extend([(a,b,b+32),(a,b+32,a+32)])
fs.extend([(0,i+1,i) for i in range(1,31)]);b=6*32;fs.extend([(b,b+i,b+i+1) for i in range(1,31)])
m=tm.Trimesh(vs,fs,process=False);m.fix_normals();add(head,'Sculpted anime face',m,'skin')
for s in [-1,1]:
 ell(head,'Ear',(s*.102,.083,.005),(.021,.033,.019),'skin');ell(head,'Ear detail',(s*.111,.083,.017),(.008,.018,.009),'skinShadow')
 # eye shape front; use dark outer eye and white sclera
 x=s*.047; z=.081
 patch(head,'Eye outline',[(x-.033,.118,z-.003),(x-.018,.135,z+.004),(x+.021,.133,z+.004),(x+.033,.116,z-.003),(x+.016,.105,z+.004),(x-.017,.105,z+.004)],'hair')
 patch(head,'Eye white',[(x-.027,.117,z+.001),(x-.015,.129,z+.009),(x+.018,.128,z+.009),(x+.027,.116,z+.001),(x+.013,.109,z+.01),(x-.016,.109,z+.01)],'white')
 ell(head,'Blue iris',(x,.119,z+.013),(.012,.012,.006),'iris');ell(head,'Pupil',(x,.119,z+.019),(.006,.009,.0025),'pupil');ell(head,'Eye glint',(x-.003,.124,z+.021),(.003,.003,.0015),'white',1)
 patch(head,'Angled brow',[(s*.014,.145,.087),(s*.074,.154,.073),(s*.079,.147,.074),(s*.015,.138,.089)],'hair')
# nose wedge and mouth
patch(head,'Nose shaded plane',[(0,.116,.093),(.013,.083,.103),(0,.079,.105),(-.009,.083,.103)],'skinShadow');ell(head,'Nose',(0,.088,.093),(.010,.017,.010),'skin');
patch(head,'Mouth',[(-.022,.044,.080),(0,.046,.086),(.022,.045,.080),(.007,.041,.087),(-.012,.041,.085)],'mouth')
# Hair cap + individual tapered angular locks. Build curved locks with ring sweep
ell(head,'Hair crown',(0,.164,-.021),(.111,.084,.093),'hair');ell(head,'Back hair',(0,.107,-.050),(.105,.103,.057),'hair')
def lock(name,pts,width,k):
 pts=np.array(pts); V=[];F=[];N=7
 for i,c in enumerate(pts):
  axis=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)];axis=axis/np.linalg.norm(axis);u=np.cross(axis,[0,0,1]);
  if np.linalg.norm(u)<.01:u=np.cross(axis,[1,0,0])
  u/=np.linalg.norm(u);v=np.cross(axis,u)
  for t in np.linspace(0,2*np.pi,N,endpoint=False):V.append(c+width[i]*(u*np.cos(t)+.55*v*np.sin(t)))
 for i in range(len(pts)-1):
  for j in range(N):a=i*N+j;b=i*N+(j+1)%N;F.extend([(a,b,b+N),(a,b+N,a+N)])
 F.extend([(0,i+1,i) for i in range(1,N-1)]);b=(len(pts)-1)*N;F.extend([(b,b+i,b+i+1) for i in range(1,N-1)])
 m=tm.Trimesh(V,F,process=False);m.fix_normals();add(head,name,m,k)
for i,(a,b,c,w) in enumerate([
 ((-.07,.206,.025),(-.091,.23,.069),(-.087,.105,.084),.042),
 ((-.045,.225,.025),(-.048,.202,.085),(-.026,.117,.105),.042),
 ((-.005,.23,.025),(.006,.203,.091),(.006,.137,.107),.041),
 ((.037,.224,.015),(.049,.192,.09),(.06,.116,.088),.043),
 ((.074,.211,.005),(.096,.176,.065),(.101,.09,.03),.037),
 ((-.077,.20,-.025),(-.12,.166,.008),(-.104,.064,.018),.038),
 ((.073,.20,-.025),(.119,.161,.008),(.103,.065,.016),.038),
 ((-.055,.213,-.04),(-.05,.249,-.032),(-.09,.255,-.064),.033),
 ((.015,.217,-.045),(.032,.25,-.058),(.067,.237,-.094),.031),
 ((.057,.184,-.065),(.093,.174,-.087),(.112,.13,-.09),.033),
 ((-.058,.184,-.065),(-.093,.165,-.087),(-.11,.117,-.08),.033)]):lock('Hair lock %02d'%i,[a,b,c],[w,w*.7,.0015],'hairLight' if i in (1,3,7) else 'hair')
# Arms and legs. Limb segments are articulated rigid meshes, not a weighted skin.
arm={};leg={}
for s,side in [(-1,'L'),(1,'R')]:
 sh=node('UpperArm_'+side,(s*.185,.31,0),spine);el=node('Forearm_'+side,(0,-.265,0),sh);hand=node('Hand_'+side,(0,-.24,0),el);arm[side]=(sh,el,hand)
 ell(sh,'Shoulder sleeve',(0,-.033,0),(.073,.086,.072),'blue');tapered(sh,'Sleeve',(0,-.035,0),(0,-.13,0),.071,.058,'blue');tapered(sh,'Sleeve hem',(0,-.122,0),(0,-.14,0),.059,.057,'black')
 tapered(sh,'Upper arm skin',(0,-.14,0),(0,-.265,0),.052,.038,'skin');ell(el,'Elbow',(0,0,0),(.039,.039,.037),'skin');tapered(el,'Forearm',(0,0,0),(0,-.24,0),.041,.026,'skin');ell(hand,'Hand',(0,-.039,.002),(.034,.064,.024),'skin');ell(hand,'Thumb',(s*-.026,-.025,.016),(.013,.033,.013),'skin')
 th=node('Thigh_'+side,(s*.083,0,0),hip);kn=node('Shin_'+side,(0,-.42,0),th);ft=node('Foot_'+side,(0,-.405,0),kn);leg[side]=(th,kn,ft)
 ell(th,'Hip joint',(0,-.045,0),(.081,.099,.083),'black');tapered(th,'Shorts leg',(0,-.025,0),(0,-.22,0),(.08,.084),(.067,.072),'black');tapered(th,'Shorts trim',(0,-.208,0),(0,-.231,0),.068,.066,'blueLight');tapered(th,'Thigh',(0,-.23,0),(0,-.42,0),.063,.043,'skin');ell(kn,'Knee',(0,0,0),(.048,.05,.05),'skin');tapered(kn,'Sock upper',(0,-.035,0),(0,-.22,0),.051,.045,'blue');tapered(kn,'Sock lower',(0,-.22,0),(0,-.405,0),.045,.032,'blue');tapered(kn,'Sock band',(0,-.065,0),(0,-.085,0),.053,.052,'white');ell(ft,'Boot',(0,-.035,.056),(.045,.044,.105),'black');ell(ft,'Boot toe',(0,-.041,.117),(.045,.031,.061),'blueLight');ell(ft,'Outsole',(0,-.063,.065),(.047,.012,.108),'sole');
 for i in range(3):box(ft,'Laces',(0,-.002,.048+i*.017),(.043,.005,.006),'white')
# animation channels. Euler x,y,z in degrees. Root remains in place for game loops.
def q(e):return R.from_euler('xyz',e,degrees=True).as_quat().astype('<f4')
animations=[]; clips={}
def clip(name,times,tracks):
 times=np.array(times,dtype='<f4'); ti=accessor(times,5126,'SCALAR');a={'name':name,'samplers':[],'channels':[]};clips[name]=(times,tracks)
 for idx, (path,vals) in tracks.items():
  v=np.array([q(e) for e in vals],dtype='<f4') if path=='rotation' else np.array(vals,dtype='<f4')
  if path=='rotation':
   for i in range(1,len(v)):
    if np.dot(v[i-1],v[i])<0:v[i]*=-1
  oi=accessor(v,5126,'VEC4' if path=='rotation' else 'VEC3');a['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':idx,'path':path}})
 animations.append(a)
def rot(vals):return ('rotation',vals)
def tr(vals):return ('translation',vals)
# rest: arms slightly away from torso; rotation around Z (left arm outward negative)
for side,s in [('L',-1),('R',1)]: nodes[arm[side][0]]['rotation']=q((0,0,s*12)).tolist()
clip('Idle',[0,.6,1.2],{hip:tr([(0,.91,0),(0,.918,0),(0,.91,0)]),spine:rot([(0,0,0),(1.5,0,0),(0,0,0)]),head:rot([(0,-3,0),(0,3,0),(0,-3,0)])})
t=np.linspace(0,.8,9);tracks={hip:tr([(0,.91+.026*abs(np.sin(2*np.pi*x/.8)),0) for x in t]),spine:rot([(10,4*np.sin(2*np.pi*x/.8),0) for x in t])}
for side,phase,s in [('L',0,-1),('R',np.pi,1)]:
 a=np.sin(2*np.pi*t/.8+phase);th,kn,ft=leg[side];sh,el,h=arm[side]
 tracks[th]=rot([(-45*v,0,0) for v in a]);tracks[kn]=rot([(12+65*max(0,-v),0,0) for v in a]);tracks[ft]=rot([(-15-15*v,0,0) for v in a]);tracks[sh]=rot([(42*v,0,s*12) for v in a]);tracks[el]=rot([(-72+20*v,0,0) for v in a])
clip('Run',t,tracks)
# kick: preparation, backswing, strike, follow-through, recovery
for name,power in [('Pass',.70),('Shot',1.0)]:
 t=[0,.18,.38,.55,.72,1.0,1.25];L,Lk,Lf=leg['L'];T,K,F=leg['R'];A,E,_=arm['L'];B,C,_=arm['R'];
 tracks={hip:tr([(0,.91,0),(-.035,.90,.025),(-.055,.895,.07),(-.065,.90,.13),(-.035,.91,.16),(0,.91,.08),(0,.91,0)]),spine:rot([(0,0,0),(-5,-15,4),(-10,-25,7),(14,22,-7),(18,35,-8),(5,5,0),(0,0,0)]),head:rot([(8,0,0),(14,0,0),(18,0,0),(12,0,0),(3,0,0),(0,0,0),(0,0,0)]),T:rot([(0,0,0),(14,0,6),(55*power,0,4),(-44*power,0,0),(-76*power,0,-6),(-16,0,0),(0,0,0)]),K:rot([(3,0,0),(35,0,0),(87*power,0,0),(9,0,0),(17,0,0),(20,0,0),(0,0,0)]),F:rot([(0,0,0),(15,0,0),(25,0,0),(-16,0,0),(-20,0,0),(0,0,0),(0,0,0)]),L:rot([(0,0,0),(-11,0,-4),(-16,0,-6),(-13,0,-4),(-7,0,0),(0,0,0),(0,0,0)]),Lk:rot([(0,0,0),(13,0,0),(20,0,0),(16,0,0),(7,0,0),(0,0,0),(0,0,0)]),A:rot([(0,0,-12),(-10,0,-25),(-35,0,-55),(23,0,-58),(38,0,-30),(0,0,-15),(0,0,-12)]),B:rot([(0,0,12),(25,0,24),(45,0,34),(-25,0,35),(-30,0,25),(0,0,15),(0,0,12)]),E:rot([(0,0,0),(-23,0,0),(-45,0,0),(-35,0,0),(-20,0,0),(0,0,0),(0,0,0)]),C:rot([(0,0,0),(-20,0,0),(-30,0,0),(-40,0,0),(-18,0,0),(0,0,0),(0,0,0)])}
 clip(name,t,tracks)
# serialize glb
for n in nodes:
 if not n['children']: del n['children']
gltf={'asset':{'version':'2.0','generator':'Ego Engine procedural character prototype'},'scene':0,'scenes':[{'nodes':[root]}],'nodes':nodes,'meshes':meshes,'materials':mats,'buffers':[{'byteLength':len(blobs)}],'bufferViews':views,'accessors':acc,'animations':animations}
j=json.dumps(gltf,separators=(',',':')).encode();j+=b' '*((-len(j))%4);data=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(blobs))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(blobs),b'BIN\0')+blobs
(D/'Isagi_Prototype.glb').write_bytes(data)
print(len(nodes),len(meshes),len(data),[a['name'] for a in animations])
# preview helpers use exact mesh geometry and animation transforms
if __name__=='__main__':
 import vtk
 from vtk.util.numpy_support import numpy_to_vtk,numpy_to_vtkIdTypeArray
 from PIL import Image,ImageDraw,ImageFont
 ren=vtk.vtkRenderer();ren.SetBackground(.035,.065,.105);ren.SetBackground2(.13,.21,.32);ren.GradientBackgroundOn()
 rw=vtk.vtkRenderWindow();rw.SetOffScreenRendering(1);rw.AddRenderer(ren);rw.SetSize(900,600);rw.SetMultiSamples(8)
 def actor(mesh,k):
  pts=vtk.vtkPoints();pts.SetData(numpy_to_vtk(np.asarray(mesh.vertices),deep=True));cells=vtk.vtkCellArray();f=np.asarray(mesh.faces,dtype=np.int64);cells.SetData(numpy_to_vtkIdTypeArray(np.arange(0,3*(len(f)+1),3,dtype=np.int64),deep=True),numpy_to_vtkIdTypeArray(f.flatten(),deep=True));poly=vtk.vtkPolyData();poly.SetPoints(pts);poly.SetPolys(cells);nr=vtk.vtkPolyDataNormals();nr.SetInputData(poly);nr.SplittingOff();nr.ComputePointNormalsOn();nr.Update();mp=vtk.vtkPolyDataMapper();mp.SetInputConnection(nr.GetOutputPort());ac=vtk.vtkActor();ac.SetMapper(mp);ac.GetProperty().SetColor(*color(k));ac.GetProperty().SetAmbient(.43);ac.GetProperty().SetDiffuse(.69);ac.GetProperty().SetSpecular(.12);ac.GetProperty().SetSpecularPower(25);ren.AddActor(ac);return ac
 actors={n:actor(m,k) for n,m,k in pieces}
 # presentation ground and ball, not part of glb
 ground=tm.creation.box(extents=[12,.035,12]);ground.apply_translation([0,-.11,0]);ga=actor(ground,'panel');ga.GetProperty().SetColor(.075,.20,.21)
 for x in [-2,2]:
  m=tm.creation.box(extents=[.025,.004,12]);m.apply_translation([x,-.09,0]);actor(m,'white')
 for z in [-2,2]:
  m=tm.creation.box(extents=[4,.004,.025]);m.apply_translation([0,-.089,z]);actor(m,'white')
 ball=tm.creation.icosphere(subdivisions=2,radius=.105);ba=actor(ball,'ball');panelactors=[]
 # pentagon-like panels on sphere
 ico=tm.creation.icosphere(subdivisions=0,radius=1)
 for v in ico.vertices:
  v=v/np.linalg.norm(v); u=np.cross(v,[0,1,0] if abs(v[1])<.9 else [1,0,0]);u/=np.linalg.norm(u);w=np.cross(v,u);vv=[.111*v]+[.111*(v*.94+(u*np.cos(t)+w*np.sin(t))*.342) for t in np.linspace(0,2*np.pi,5,endpoint=False)];m=tm.Trimesh(vv,[(0,i+1,(i+1)%5+1) for i in range(5)],process=False);panelactors.append(actor(m,'black'))
 lights=[((3,4,5),.85),((-4,2,-2),.55)]
 for pos,intensity in lights:
  light=vtk.vtkLight();light.SetPosition(*pos);light.SetFocalPoint(0,1,0);light.SetIntensity(intensity);ren.AddLight(light)
 parent={c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
 from scipy.spatial.transform import Slerp
 def pose(name,t):
  ts,tracks=clips[name];local=[]
  for i,n in enumerate(nodes):
   p=np.array(n['translation']);r=R.from_quat(n.get('rotation',[0,0,0,1]));
   if i in tracks:
    path,vs=tracks[i];t0=float(np.clip(t,ts[0],ts[-1]));
    if path=='rotation':r=Slerp(ts,R.from_euler('xyz',vs,degrees=True))([t0])[0]
    else:p=np.array([np.interp(t0,ts,np.array(vs)[:,k]) for k in range(3)])
   m=np.eye(4);m[:3,:3]=r.as_matrix();m[:3,3]=p
   if i in parent:m=local[parent[i]]@m
   local.append(m)
  for n,a in actors.items():
   mat=vtk.vtkMatrix4x4();mat.DeepCopy(local[n].ravel());a.SetUserMatrix(mat)
  return local
 def snap(name,t,az=24,close=False,showball=False):
  world=pose(name,t);ang=math.radians(az);cam=ren.GetActiveCamera();cam.SetPosition(3.2*math.sin(ang),1.55,3.2*math.cos(ang));cam.SetFocalPoint(0,.90,0);cam.SetViewUp(0,1,0);cam.SetParallelProjection(1);cam.SetParallelScale(1.12 if not close else .40)
  if close:cam.SetFocalPoint(0,1.58,0)
  for a in [ba,*panelactors]:a.SetVisibility(showball)
  if showball:
   # contextual ball animation starts at foot on impact; separate from character asset
   pos=(.085,.025,.32+max(0,t-.55)*4.5);ba.SetPosition(*pos)
   for a in panelactors:a.SetPosition(*pos)
  ren.ResetCameraClippingRange();rw.Render();w=vtk.vtkWindowToImageFilter();w.SetInput(rw);w.ReadFrontBufferOff();w.Update();from vtk.util.numpy_support import vtk_to_numpy
  arr=vtk_to_numpy(w.GetOutput().GetPointData().GetScalars()).reshape(600,900,3)[::-1];return Image.fromarray(arr.copy())
 font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';small='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
 def label(im,title,sub):
  d=ImageDraw.Draw(im);d.rectangle((0,0,900,76),fill='#0b1425');d.rectangle((0,0,7,76),fill='#3bbcff');d.text((24,12),title,font=ImageFont.truetype(font,28),fill='white');d.text((25,47),sub,font=ImageFont.truetype(small,16),fill='#a9c5e0');return im
 # still model showcase composite of actual renders
 imgs=[snap('Idle',0,8),snap('Idle',0,145),snap('Idle',0,4,True)]
 out=Image.new('RGB',(1260,690),'#0b1425');draw=ImageDraw.Draw(out);draw.text((24,16),'EGO ENGINE / ISAGI #11',font=ImageFont.truetype(font,32),fill='white');draw.text((25,60),'Prototipo 3D • geometria reale • articolazioni animate',font=ImageFont.truetype(small,17),fill='#a9c5e0')
 for i,(im,txt) in enumerate(zip(imgs,['FRONTE','RETRO','VOLTO'])):
  crop=im.crop((245,0,655,600)).resize((410,600));out.paste(crop,(i*420+5,90));draw.rectangle((i*420+5,650,i*420+415,690),fill='#0b1425');draw.text((i*420+20,660),txt,font=ImageFont.truetype(font,18),fill='#91d8ff')
 out.save(D/'Isagi_Model.png')
 frames=[]
 for name,az,duration,title in [('Run',48,.8,'01 / CORSA'),('Pass',48,1.25,'02 / PASSAGGIO'),('Shot',55,1.25,'03 / TIRO')]:
  for t in np.linspace(0,duration,round(duration*20),endpoint=False):frames.append(label(snap(name,t,az,False,name!='Run'),title,'Animazione 3D effettiva • anteprima del prototipo'))
 frames[0].save(D/'Isagi_Animation.gif',save_all=True,append_images=frames[1:],duration=50,loop=0,optimize=False)
 print('rendered',len(frames))
