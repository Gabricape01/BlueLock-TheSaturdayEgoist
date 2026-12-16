"""Character-specific art pass for the weighted procedural football rig.

Coordinates are local to the head: +Z forward, Y up. Geometry is authored
in code; no imported images or external meshes are required.
"""
import math
import numpy as np
import trimesh as tm

# eye tilt, opening, iris size, brow angle, jaw width, hair crown height
FACE = {
    'Grise':   (.10, .020, .0105, .15, 1.00, .244),
    'Isagi':   (.16, .022, .0115, .23, .95, .251),
    'Bachira': (-.08,.025, .0130,-.08, .93, .242),
    'Rin':     (.25, .014, .0095, .36, .90, .247),
    'Barou':   (.26, .015, .0090, .39, 1.10, .288),
    'Nagi':    (.02, .014, .0110, .03, .95, .252),
    'BLMan':   (.00, .019, .0110, .00, 1.02, .231),
}
# Each entry is (root, bend, tip, half-width, accent).
# Individual asymmetric silhouettes replace a shared set of recoloured locks.
HAIR = {
 'Grise': [
 ((-.085,.211,-.025),(-.097,.237,.045),(-.099,.139,.071),.037,0),
 ((-.060,.228,.015),(-.024,.255,.070),(.041,.157,.102),.044,1),
 ((-.022,.237,.008),(.025,.248,.055),(.084,.142,.077),.040,0),
 ((.048,.221,-.020),(.085,.234,.020),(.103,.116,.045),.039,0),
 ((.084,.190,-.025),(.111,.162,.015),(.103,.091,.012),.032,0),
 ],
 'Isagi': [
 ((-.080,.207,-.028),(-.112,.216,.020),(-.095,.125,.070),.037,0),
 ((-.057,.229,.010),(-.064,.213,.086),(-.047,.113,.099),.039,0),
 ((-.018,.241,.015),(.004,.213,.089),(.010,.146,.107),.039,1),
 ((.026,.236,.009),(.049,.207,.080),(.061,.105,.093),.039,0),
 ((.068,.217,-.006),(.100,.191,.038),(.106,.092,.032),.033,0),
 ((-.044,.239,-.048),(-.079,.268,-.035),(-.116,.255,-.041),.031,0),
 ((.015,.240,-.048),(.043,.266,-.030),(.068,.246,-.075),.030,1),
 ],
 'Bachira': [
 ((-.075,.205,-.015),(-.114,.176,.035),(-.112,.067,.028),.041,1),
 ((-.049,.222,.020),(-.066,.199,.085),(-.049,.101,.098),.047,0),
 ((-.003,.234,.010),(.010,.202,.095),(.015,.123,.110),.046,0),
 ((.046,.224,.002),(.071,.190,.081),(.068,.099,.085),.043,0),
 ((.081,.202,-.022),(.117,.171,.025),(.107,.064,.029),.043,1),
 ((-.087,.177,-.038),(-.117,.138,-.008),(-.105,.058,-.014),.035,1),
 ((.087,.177,-.038),(.115,.135,-.012),(.105,.058,-.018),.035,1),
 ],
 'Rin': [
 ((.065,.228,-.020),(.090,.209,.029),(.096,.126,.069),.035,0),
 ((.038,.246,.012),(.004,.225,.083),(-.071,.102,.090),.043,0),
 ((.008,.245,.023),(-.030,.212,.101),(-.039,.087,.110),.040,1),
 ((-.042,.236,.009),(-.076,.204,.080),(-.095,.119,.084),.043,0),
 ((-.077,.211,-.025),(-.113,.182,.025),(-.109,.087,.025),.035,0),
 ((.082,.199,-.035),(.113,.17,.018),(.104,.089,.012),.032,0),
 ],
 'Barou': [
 ((-.083,.202,-.021),(-.107,.250,-.027),(-.078,.306,-.055),.040,0),
 ((-.054,.221,.030),(-.067,.282,.010),(-.040,.343,-.031),.041,0),
 ((-.015,.235,.034),(-.005,.308,.011),(.009,.354,-.032),.043,1),
 ((.027,.230,.025),(.039,.290,.004),(.054,.342,-.045),.041,0),
 ((.068,.211,-.007),(.095,.255,-.020),(.093,.304,-.057),.038,0),
 ((-.055,.239,-.060),(-.038,.291,-.082),(-.017,.328,-.112),.039,0),
 ],
 'Nagi': [
 ((-.083,.211,-.025),(-.113,.199,.024),(-.107,.082,.046),.042,0),
 ((-.067,.234,.013),(-.034,.215,.085),(.011,.102,.109),.047,0),
 ((-.026,.245,.019),(.023,.227,.080),(.066,.113,.096),.045,1),
 ((.020,.245,.004),(.077,.220,.060),(.106,.103,.057),.046,0),
 ((.074,.211,-.024),(.115,.170,.016),(.105,.074,.013),.036,0),
 ((-.025,.240,-.062),(-.073,.261,-.074),(-.111,.233,-.098),.038,1),
 ],
 'BLMan': [],
}
def apply_art(g, name, face_width):
    nodes, pieces, head = g['nodes'], g['pieces'], g['head']
    add, ell, patch = g['add'],g['ell'],g['patch']
    tilt, opening, iris, brow, jaw, crown = FACE[name]
    # Remove obsolete face and hair pieces, keeping the underlying skin and ears.
    prefixes=('Hair crown','Back hair','Hair lock','Signature lock','Eye outline',
              'Eye white','Blue iris','Pupil','Eye glint','Angled brow','Lower eyelid','Mouth')
    for item in list(pieces):
        idx, mesh, material=item
        if nodes[idx]['name'].startswith(prefixes):
            nodes[head]['children'].remove(idx)
            nodes[idx].pop('mesh',None)
            pieces.remove(item)
        elif nodes[idx]['name']=='Sculpted anime face':
            y=mesh.vertices[:,1]
            mesh.vertices[:,0]*=1+(jaw-1)*np.clip((.10-y)/.10,0,1)
    # Front facial surface, sampled from the actual jaw rings.
    levels=np.array([-.008,.021,.062,.113,.162,.205,.220])
    widths=np.array([.043,.071,.095,.105,.099,.070,.025])*face_width
    depth=np.array([.054,.074,.086,.089,.085,.064,.025])
    center=np.array([.008,.006,.005,0,-.006,-.01,-.01])
    def front(x,y,offset=.003):
        rx=np.interp(y,levels,widths)*(1+(jaw-1)*np.clip((.10-y)/.10,0,1))
        rz=np.interp(y,levels,depth)
        return float(np.interp(y,levels,center)+rz*math.sqrt(max(.02,1-(x/rx)**2))+offset)
    def surface(name_,xy,k,offset=.003):
        # Front-wound fan; each vertex follows face curvature.
        points=[(x,y,front(x,y,offset)) for x,y in xy]
        c=np.mean(points,axis=0)
        c[2]=front(c[0],c[1],offset)
        verts=[c,*points]
        faces=[(0,i+1,(i+1)%len(points)+1) for i in range(len(points))]
        m=tm.Trimesh(verts,faces,process=False)
        if m.face_normals[:,2].mean()<0: m.invert()
        add(head,name_,m,k)
    def eye_shape(s, margin):
        xc=s*.045*face_width
        pts=[]
        for t in np.linspace(0,2*np.pi,32,endpoint=False):
            u=math.cos(t)*(.029+margin)
            v=math.sin(t)*(opening*(.60 if math.sin(t)<0 else 1.0)+margin)
            pts.append((xc+u,.119+s*tilt*u+v))
        return pts
    if name!='BLMan':
        for s in [-1,1]:
            x=s*.045*face_width
            surface('Eyeliner',eye_shape(s,.003),'pupil',.004)
            surface('Sclera',eye_shape(s,0),'white',.006)
            y=.119
            z=front(x,y,.008)
            r=min(iris,opening*.78)
            ell(head,'Iris',(x,y,z),(r,r*1.08,.004),'iris',2)
            ell(head,'Pupil',(x,y,z+.004),(r*.48,r*.66,.0025),'pupil',2)
            ell(head,'Eye glint',(x-r*.28,y+r*.43,z+.006),(r*.24,r*.23,.0016),'white',1)
            surface('Brow',[(x-s*.030,.144-brow*.011),(x+s*.031,.144+brow*.022),
                           (x+s*.030,.151+brow*.022),(x-s*.027,.152-brow*.011)],'hair',.004)
        mouth_y=.045
        smile=.005 if name=='Bachira' else (-.002 if name in ('Rin','Barou') else .001)
        surface('Mouth line',[(-.024,mouth_y+smile),(-.008,mouth_y+.001),(.012,mouth_y+.001),
                              (.024,mouth_y+smile),(.012,mouth_y-.002),(-.012,mouth_y-.002)],'mouth',.003)
    else:
        # Distinct synthetic keeper: smooth face plate and luminous visor.
        ell(head,'Face plate',(0,.112,.066),(.084,.085,.037),'skinShadow',2)
        ell(head,'Visor',(0,.132,.093),(.084,.025,.024),'black',2)
        for s in [-1,1]:
            ell(head,'Visor luminous eye',(s*.039,.132,.114),(.029,.006,.004),'iris',2)
    # Scalp cap: varying hairline covers temples and nape but leaves the face open.
    V=[]; F=[]; N=48; rings=10
    for j in range(rings+1):
        frac=j/rings
        for i in range(N):
            t=2*np.pi*i/N
            frontness=max(0,math.cos(t))
            end=1.48+(.72 if name!='Barou' else .52)*(1-frontness)
            phi=.025+frac*(end-.025)
            V.append((.113*math.sin(phi)*math.sin(t),.145+(crown-.145)*math.cos(phi),
                      -.014+.108*math.sin(phi)*math.cos(t)))
    for j in range(rings):
        for i in range(N):
            a=j*N+i;b=j*N+(i+1)%N
            F.extend([(a,b,b+N),(a,b+N,a+N)])
    m=tm.Trimesh(V,F,process=False);m.fix_normals()
    add(head,'Sculpted scalp cap',m,'hair')
    # Smooth swept locks with a flattened front and a sharply tapered end.
    for i,(a,b,c,width,accent) in enumerate(HAIR[name]):
        a,b,c=map(np.asarray,(a,b,c))
        pts=np.array([(1-t)**2*a+2*(1-t)*t*b+t*t*c for t in np.linspace(0,1,7)])
        v=[];f=[];n=10
        for j,p in enumerate(pts):
            t=j/(len(pts)-1)
            tangent=pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]
            tangent/=np.linalg.norm(tangent)
            u=np.cross(tangent,[0,0,1])
            if np.linalg.norm(u)<.01:u=np.cross(tangent,[1,0,0])
            u/=np.linalg.norm(u); z=np.cross(tangent,u)
            w=max(.001,width*(1-t)**.7)
            for theta in np.linspace(0,2*np.pi,n,endpoint=False):
                v.append(p+w*(u*math.cos(theta)+.45*z*math.sin(theta)))
        for j in range(len(pts)-1):
            for k in range(n):
                x=j*n+k;y=j*n+(k+1)%n
                f.extend([(x,y,y+n),(x,y+n,x+n)])
        m=tm.Trimesh(v,f,process=False);m.fix_normals()
        add(head,f'Authored hair lock {i:02d}',m,'hairLight' if accent else 'hair')
    # A small secondary color accent along the upper ridge of selected locks.
    # Avoid adding extra materials/draw calls; use the existing palette.
