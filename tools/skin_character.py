"""V5.6: build a unified, weighted glTF skin from authored character parts.
The input rig and animation channels are retained. Meshes are combined by
material; vertices around elbow/knee/shoulder boundaries get blended weights.
All geometry is original procedural geometry; no external model dependencies.
"""
import numpy as np
from scipy.spatial.transform import Rotation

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
        group = groups.setdefault(material, {'p':[],'n':[],'j':[],'w':[],'f':[],'count':0})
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
        primitives.append({'attributes':attr,'indices':acc(np.concatenate(group['f']).astype('<u4'),5125,'SCALAR',34963),'material':g['mat'](material)})
    # Keep one mesh, one skin, and the original bone animation targets.
    meshes.clear()
    meshes.append({'name':'Weighted anime character','primitives':primitives})
    mesh_node=g['node']('CharacterMesh',parent=root)
    nodes[mesh_node].update(mesh=0,skin=0)
    # glTF stores MAT4 columns in sequence, unlike NumPy row-major matrices.
    binds=np.array([np.linalg.inv(matrices[j]).T.reshape(16) for j in joints],dtype='<f4')
    return [{'name':'FootballRig','skeleton':hip,'joints':joints,'inverseBindMatrices':acc(binds,5126,'MAT4')}]
