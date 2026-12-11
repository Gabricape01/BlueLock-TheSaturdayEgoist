"""Generate seven articulated GLB variants from the original prototype source.
Requires numpy, scipy, trimesh. No network or external assets.
"""
from pathlib import Path
import sys
from skin_character import skin_character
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
# Character-specific silhouettes and facial proportions, in metres.
BODY = {
 'Grise':(1.02,1.00,1.00,.97), 'Isagi':(.98,.98,1.00,.96),
 'Bachira':(.94,.94,1.02,1.04), 'Rin':(1.02,.99,.96,.91),
 'Barou':(1.18,1.13,.97,.86), 'Nagi':(1.01,.98,1.03,1.02),
 'BLMan':(1.10,1.06,1.00,1.00),
}
HAIR_EXTRA = {
 'Grise': [((-.06,.22,.02),(.02,.26,.055),(.08,.14,.08),.038)],
 'Isagi': [((-.03,.22,-.015),(-.015,.255,.035),(.024,.135,.102),.033)],
 'Bachira': [((-.08,.19,.015),(-.116,.16,.045),(-.106,.075,.035),.04),((.07,.20,.02),(.11,.18,.06),(.11,.07,.04),.038)],
 'Rin': [((.015,.23,.015),(-.03,.22,.09),(-.055,.095,.105),.043),((.04,.22,.02),(.014,.19,.10),(-.01,.115,.11),.033)],
 'Barou': [((-.045,.21,-.03),(-.06,.29,-.018),(-.057,.36,-.04),.039),((.02,.22,-.025),(.045,.30,-.025),(.036,.365,-.035),.04)],
 'Nagi': [((-.07,.22,.015),(-.02,.24,.065),(.057,.12,.10),.049),((.02,.22,-.01),(.08,.23,.065),(.101,.105,.08),.04)],
 'BLMan': [],
}
DETAILS = r"""
# Extra garment construction, visible seams, boot studs and facial detail.
for side in [-1,1]:
 patch(spine,'Shoulder seam',[(side*.06,.35,.085),(side*.16,.325,.080),(side*.175,.314,.078),(side*.068,.338,.090)],'white')
 patch(spine,'Jersey rib panel',[(side*.135,.065,.082),(side*.155,.19,.076),(side*.16,.22,.071),(side*.145,.085,.081)],'blueLight')
 patch(head,'Lower eyelid',[(side*.025,.103,.096),(side*.069,.104,.081),(side*.066,.101,.082),(side*.027,.100,.095)],'skinShadow')
for side in ['L','R']:
 sh,el,hand=arm[side]; th,kn,ft=leg[side]
 for x in [-.025,.025]:
  for z in [.015,.075,.125]:
   ell(ft,'Stud',(x,-.078,z),(.009,.009,.012),'black',1)
 tapered(kn,'Sock rib',(0,-.091,0),(0,-.105,0),.052,.051,'blueLight')
# Neckline insert and chest badge detail.
patch(spine,'V neck insert',[(-.045,.368,.071),(0,.328,.101),(.045,.368,.071),(.024,.373,.075),(0,.350,.091),(-.024,.373,.075)],'white')
"""
for name,(hair,highlight,skin,iris,number,scale) in PROFILES.items():
 s=BASE.replace("'#142034'",repr('#'+hair)).replace("'#253b57'",repr('#'+highlight)).replace("'#f5c2a0'",repr('#'+skin)).replace("'#2e8de5'",repr('#'+iris)).replace("'Isagi_Yoichi'",repr(name))
 if name in ('Rin','Barou','Nagi'):
  s=s.replace("'#194cb6'","'#a33447'").replace("'#2979df'","'#e16b71'")
 if name=='BLMan':s=s.replace("'#194cb6'","'#24566a'").replace("'#2979df'","'#79c5cc'")
 # Hair silhouettes: adjust the generated locks, not merely their color.
 style={'Grise':(.90,.85),'Isagi':(1,1),'Bachira':(1.13,1.10),'Rin':(.88,1.12),'Barou':(.84,1.53),'Nagi':(1.18,1.02),'BLMan':(.68,.65)}[name]
 s=s.replace('pts=np.array(pts); V=[];',f'pts=np.array(pts); pts[:,0]*={style[0]}; pts[:,1]=.15+(pts[:,1]-.15)*{style[1]}; V=[];')
 # Different body proportions without breaking animation joint lengths.
 shoulder, torso, face_width, eye_shape=BODY[name]
 s=s.replace("s*.185,.31,0",f"s*.185*{shoulder},.31,0")
 s=s.replace("verts.append([rx*np.cos(t),y,rz*np.sin(t)])",f"verts.append([rx*np.cos(t)*{torso},y,rz*np.sin(t)])")
 s=s.replace("rx*np.cos(t),y,z+rz*np.sin(t)",f"rx*np.cos(t)*{face_width},y,z+rz*np.sin(t)")
 s=s.replace("x=s*.047; z=.081",f"x=s*.047; z=.081")
 # Adjust eye vertices only, not the skin or eye position.
 s=s.replace("def patch(p,name,verts,k):",f"def patch(p,name,verts,k):\n if name in ('Eye outline','Eye white'): verts=[(x,.118+(y-.118)*{eye_shape},z) for x,y,z in verts]")
 extras="\n".join(f"lock('Signature lock {i}',{list(points[:3])!r},[{points[3]},{points[3]*.68},.0015],'hairLight' if {i}%2==0 else 'hair')" for i,points in enumerate(HAIR_EXTRA[name]))
 s=s.replace("# Arms and legs.",extras+"\n# Arms and legs.")
 # Remove the old #11 strips; Godot renders each individual shirt number.
 start=s.index('for x in [-.025,.018]:'); end=s.index("patch(spine,'Chest badge'",start);s=s[:start]+s[end:]
 s=s.replace('# serialize glb',DETAILS+EXTRA_CLIPS+f"\nfrom skin_character import skin_character\nfrom character_art import apply_art\napply_art(globals(),{name!r},{face_width})\nskins=skin_character(globals())\nnodes[root]['scale']=[{scale},{scale},{scale}]\n# serialize glb")
 s=s.replace("'animations':animations}","'animations':animations,'skins':skins}")
 s=s.replace("(D/'Isagi_Prototype.glb').write_bytes(data)",f"(Path({str(OUT)!r})/'{name}.glb').write_bytes(data)")
 exec(compile(s,'character_base.py','exec'),{'__file__':str(Path(__file__)), '__name__':'asset_generator'})
