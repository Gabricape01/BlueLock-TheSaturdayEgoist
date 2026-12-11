"""V5.6: build a unified, weighted glTF skin from authored character parts.
The input rig and animation channels are retained. Meshes are combined by
material; vertices around elbow/knee/shoulder boundaries get blended weights.
All geometry is original procedural geometry; no external model dependencies.
"""
import numpy as np
from scipy.spatial.transform import Rotation

EXPRESSION_NAMES = ['Blink','Focus','Joy','Effort','Surprise']

def expression_deltas(part,p):
    """Five local-space morph targets; non-facial geometry stays unchanged."""
    result=np.zeros((len(EXPRESSION_NAMES),len(p),3),dtype='<f4')
    x,y,z=p.T
    if part in ('Eyeliner','Sclera','Iris','Pupil','Eye glint'):
        result[0,:,1]=(.119-y)*.96
        if part!='Eyeliner': result[0,:,2]=-.010
        result[1,:,1]=(.119-y)*.40
        result[3,:,1]=(.119-y)*.56
        result[4,:,1]=(y-.119)*.22
    elif part=='Brow':
        side=np.sign(x.mean())
        inner=np.clip(1-np.abs(x)/.08,0,1)
        result[1,:,1]=-.008*inner
        result[2,:,1]=.004
        result[3,:,1]=-.011*inner
        result[4,:,1]=.010
    elif part=='Mouth line':
        edge=np.clip(np.abs(x)/.024,0,1)
        result[2,:,1]=.010*edge-.002
        result[2,:,0]=x*.14
        result[3,:,1]=(y-.045)*2.0-.005
        result[4,:,1]=(y-.045)*3.0-.004
    elif part=='Visor luminous eye':
        result[0,:,1]=(.132-y)*.90
        result[1,:,1]=(.132-y)*.38
        result[3,:,1]=(.132-y)*.60
        result[4,:,1]=(y-.132)*.28
    return result

def skin_character(g):
    nodes, meshes = g['nodes'], g['meshes']
    root, hip = g['root'], g['hip']
    joints = [hip, g['spine'], g['head']]
    for side in ('L','R'):
        joints.extend(g['arm'][side])
        joints.extend(g['leg'][side])
    index = {n:i for i,n in enumerate(joints)}
    parents = {c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
    matrices = []
    for i,n in enumerate(nodes):
        m = np.eye(4)
        if i != root:
            m[:3,:3] = Rotation.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()
            m[:3,3] = n['translation']
            if i in parents: m = matrices[parents[i]] @ m
        matrices.append(m)
    joint_children = {j:[k for k in nodes[j].get('children',[]) if k in index] for j in joints}
    groups = {}
    for mesh_node, mesh, material in g['pieces']:
        joint = parents[mesh_node]
        if joint not in index:
            raise ValueError(f'No joint for {nodes[mesh_node]["name"]}')
        p = np.asarray(mesh.vertices)
        m = matrices[mesh_node]
        world = p @ m[:3,:3].T + m[:3,3]
        normal = np.asarray(mesh.vertex_normals) @ m[:3,:3].T
        ids = np.zeros((len(p),4),dtype='<u2')
        w = np.zeros((len(p),4),dtype='<f4')
        ids[:,0] = index[joint]
        w[:,0] = 1
        # Only clothing/limb volumes around real anatomical joints blend.
        # Face, hair, laces and other small details stay rigidly bound.
        part = nodes[mesh_node]['name']
        if any(word in part for word in ('Sleeve','arm skin','Forearm','Elbow','Thigh','Knee','Sock upper','Hip joint','Shorts leg')):
            adjacent = list(joint_children[joint])
            parent = parents.get(joint)
            if parent in index: adjacent.append(parent)
            for other in adjacent:
                pivot = matrices[other if parents.get(other)==joint else joint][:3,3]
                proximity = np.linalg.norm(world-pivot,axis=1)
                alpha = np.clip(1-proximity/.085,0,1)*.5
                mask = alpha>w[:,1]
                ids[mask,1]=index[other]
                w[mask,1]=alpha[mask]
                w[mask,0]=1-alpha[mask]
        group = groups.setdefault(material, {'p':[],'n':[],'j':[],'w':[],'f':[],'morph':[],'uv':[],'count':0})
        group['morph'].append(expression_deltas(part,p) @ m[:3,:3].T)
        # UVs are required by Godot's morph tangent generation. Untextured
        # material geometry gets a stable planar projection on its widest axes.
        axes=np.argsort(np.ptp(p,axis=0))[-2:]
        uv=p[:,axes]
        uv=(uv-uv.min(axis=0))/np.maximum(np.ptp(uv,axis=0),1e-6)
        group['uv'].append(uv.astype('<f4'))
        group['p'].append(world.astype('<f4'))
        group['n'].append(normal.astype('<f4'))
        group['j'].append(ids)
        group['w'].append(w)
        group['f'].append(np.asarray(mesh.faces,dtype='<u4').reshape(-1)+group['count'])
        group['count'] += len(p)
        nodes[joint]['children'].remove(mesh_node)
        nodes[mesh_node].pop('mesh',None)
    primitives=[]
    acc=g['accessor']
    for material,group in groups.items():
        attr={}
        for key,semantic,component,kind in [('p','POSITION',5126,'VEC3'),('n','NORMAL',5126,'VEC3'),('j','JOINTS_0',5123,'VEC4'),('w','WEIGHTS_0',5126,'VEC4')]:
            attr[semantic]=acc(np.concatenate(group[key]),component,kind,34962)
        attr['TEXCOORD_0']=acc(np.concatenate(group['uv']),5126,'VEC2',34962)
        targets=[{'POSITION':acc(np.concatenate(group['morph'],axis=1)[k].astype('<f4'),5126,'VEC3',34962)} for k in range(len(EXPRESSION_NAMES))]
        primitives.append({'attributes':attr,'indices':acc(np.concatenate(group['f']).astype('<u4'),5125,'SCALAR',34963),'material':g['mat'](material),'targets':targets})
    # Keep one mesh, one skin, and the original bone animation targets.
    meshes.clear()
    meshes.append({'name':'Weighted anime character','primitives':primitives,'weights':[0.0]*len(EXPRESSION_NAMES),'extras':{'targetNames':EXPRESSION_NAMES}})
    mesh_node=g['node']('CharacterMesh',parent=root)
    nodes[mesh_node].update(mesh=0,skin=0)
    # glTF stores MAT4 columns in sequence, unlike NumPy row-major matrices.
    binds=np.array([np.linalg.inv(matrices[j]).T.reshape(16) for j in joints],dtype='<f4')
    return [{'name':'FootballRig','skeleton':hip,'joints':joints,'inverseBindMatrices':acc(binds,5126,'MAT4')}]
