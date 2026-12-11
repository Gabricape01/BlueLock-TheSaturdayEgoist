"""Generate seven articulated GLB variants from the original prototype source.
Requires numpy, scipy, trimesh. No network or external assets.
"""
from pathlib import Path
import tempfile
BASE=Path(__file__).with_name('character_base.py').read_text().split('# preview helpers')[0]
OUT=Path(__file__).resolve().parents[1]/'assets'
PROFILES={
 'Grise':('805747','aa7655','e8bf9c','657f48',9,1.00),
 'Isagi':('142034','253b57','f5c2a0','2e8de5',11,.98),
 'Bachira':('392820','e4ba39','e7ba8a','d7a93f',8,.94),
 'Rin':('17312f','31554e','efc5ae','45a99c',10,1.04),
 'Barou':('21212b','45414b','d7a47f','8c3541',13,1.08),
 'Nagi':('c6cbd6','f0f3f5','f3d0b6','817b89',7,1.07),
 'BLMan':('9cc1d4','c6e7ed','b5d3df','77edff',1,1.05),
}
EXTRA_CLIPS = r"""
# Sprint loop with a greater forward lean and longer stride.
t=np.linspace(0,.64,9); tracks={hip:tr([(0,.91+.045*abs(np.sin(2*np.pi*x/.64)),0) for x in t]),spine:rot([(18,5*np.sin(2*np.pi*x/.64),0) for x in t])}
for side,phase,sgn in [('L',0,-1),('R',np.pi,1)]:
 a=np.sin(2*np.pi*t/.64+phase);th,kn,ft=leg[side];sh,el,h=arm[side]
 tracks[th]=rot([(-60*v,0,0) for v in a]);tracks[kn]=rot([(12+82*max(0,-v),0,0) for v in a]);tracks[ft]=rot([(-15-20*v,0,0) for v in a]);tracks[sh]=rot([(55*v,0,sgn*10) for v in a]);tracks[el]=rot([(-82+15*v,0,0) for v in a])
clip('Sprint',t,tracks)
# Receive: flexion of the supporting leg, cushioning foot, settling into neutral.
t=[0,.12,.27,.42,.65];L,Lk,Lf=leg['L'];T,K,F=leg['R'];A,E,_=arm['L'];B,C,_=arm['R']
clip('Receive',t,{hip:tr([(0,.91,0),(-.035,.89,0),(-.04,.87,.02),(-.02,.9,0),(0,.91,0)]),spine:rot([(0,0,0),(5,0,5),(11,0,7),(4,0,3),(0,0,0)]),T:rot([(0,0,0),(-28,0,6),(-16,0,3),(-7,0,0),(0,0,0)]),K:rot([(0,0,0),(23,0,0),(25,0,0),(10,0,0),(0,0,0)]),F:rot([(0,0,0),(-15,0,0),(-20,0,0),(-5,0,0),(0,0,0)]),L:rot([(0,0,0),(-8,0,-3),(-15,0,-3),(-6,0,0),(0,0,0)]),Lk:rot([(0,0,0),(12,0,0),(22,0,0),(8,0,0),(0,0,0)]),A:rot([(0,0,-12),(-10,0,-27),(-12,0,-34),(0,0,-20),(0,0,-12)]),B:rot([(0,0,12),(8,0,26),(12,0,30),(0,0,20),(0,0,12)])})
# Full neutral limb tracks for the Idle clip (otherwise a prior run may leave limbs posed).
# Add omitted tracks to every clip with the authored rest rotation.
for animation in animations:
 used={c['target']['node'] for c in animation['channels'] if c['target']['path']=='rotation'}
 ti=animation['samplers'][0]['input']; count=acc[ti]['count']
 for idx in [head,spine]+[j for pair in list(arm.values())+list(leg.values()) for j in pair]:
  if idx in used: continue
  rest=nodes[idx].get('rotation',[0.,0.,0.,1.]); v=np.tile(np.array(rest,dtype='<f4'),(count,1))
  oi=accessor(v,5126,'VEC4'); animation['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});animation['channels'].append({'sampler':len(animation['samplers'])-1,'target':{'node':idx,'path':'rotation'}})
"""
for name,(hair,highlight,skin,iris,number,scale) in PROFILES.items():
 s=BASE.replace("'#142034'",repr('#'+hair)).replace("'#253b57'",repr('#'+highlight)).replace("'#f5c2a0'",repr('#'+skin)).replace("'#2e8de5'",repr('#'+iris)).replace("'Isagi_Yoichi'",repr(name))
 if name in ('Rin','Barou','Nagi'):
  s=s.replace("'#194cb6'","'#a33447'").replace("'#2979df'","'#e16b71'")
 if name=='BLMan':s=s.replace("'#194cb6'","'#24566a'").replace("'#2979df'","'#79c5cc'")
 # Hair silhouettes: adjust the generated locks, not merely their color.
 style={'Grise':(.90,.85),'Isagi':(1,1),'Bachira':(1.13,1.10),'Rin':(.88,1.12),'Barou':(.84,1.53),'Nagi':(1.18,1.02),'BLMan':(.68,.65)}[name]
 s=s.replace('pts=np.array(pts); V=[];',f'pts=np.array(pts); pts[:,0]*={style[0]}; pts[:,1]=.15+(pts[:,1]-.15)*{style[1]}; V=[];')
 # Remove the old #11 strips; Godot renders each individual shirt number.
 start=s.index('for x in [-.025,.018]:'); end=s.index("patch(spine,'Chest badge'",start);s=s[:start]+s[end:]
 s=s.replace('# serialize glb',EXTRA_CLIPS+f"\nnodes[root]['scale']=[{scale},{scale},{scale}]\n# serialize glb")
 s=s.replace("(D/'Isagi_Prototype.glb').write_bytes(data)",f"(Path({str(OUT)!r})/'{name}.glb').write_bytes(data)")
 exec(compile(s,'character_base.py','exec'),{'__file__':str(Path(__file__)), '__name__':'asset_generator'})
