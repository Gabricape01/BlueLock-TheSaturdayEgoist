from pathlib import Path
import struct,json
root=Path(__file__).resolve().parents[1]
for p in sorted((root/'assets').glob('*.glb')):
    data=p.read_bytes(); magic,version,length=struct.unpack_from('<4sII',data)
    assert magic==b'glTF' and version==2 and length==len(data)
    size,kind=struct.unpack_from('<I4s',data,12); assert kind==b'JSON'
    doc=json.loads(data[20:20+size]); bsize,bkind=struct.unpack_from('<I4s',data,20+size)
    assert bkind==b'BIN\0' and bsize>=doc['buffers'][0]['byteLength']
    assert {a['name'] for a in doc['animations']}=={'Idle','Run','Pass','Shot','Sprint','Receive'}
    for a in doc['animations']:
        for channel in a['channels']:
            assert channel['target']['node']<len(doc['nodes'])
            sampler=a['samplers'][channel['sampler']]
            assert doc['accessors'][sampler['input']]['count']==doc['accessors'][sampler['output']]['count']
    for view in doc['bufferViews']:
        assert view['byteOffset']+view['byteLength']<=bsize
    # V5.6 requires a real skin, not merely a hierarchy of rigid mesh objects.
    assert len(doc['skins'])==1 and len(doc['meshes'])==1
    skin=doc['skins'][0]
    assert len(skin['joints'])==15 and len(set(skin['joints']))==15
    assert doc['accessors'][skin['inverseBindMatrices']]['type']=='MAT4'
    assert doc['accessors'][skin['inverseBindMatrices']]['count']==15
    assert any(n.get('skin')==0 and n.get('mesh')==0 for n in doc['nodes'])
    bin_offset=28+size
    def rows(idx,fmt):
        a=doc['accessors'][idx]; v=doc['bufferViews'][a['bufferView']]
        return struct.iter_unpack(fmt,data[bin_offset+v['byteOffset']:bin_offset+v['byteOffset']+v['byteLength']])
    names={n['name'] for n in doc['nodes']}
    assert 'Sculpted scalp cap' in names
    if p.stem=='BLMan':
        assert {'Face plate','Visor','Visor luminous eye'}<=names
    else:
        assert {'Eyeliner','Sclera','Iris','Brow','Mouth line'}<=names
        assert sum(n.startswith('Authored hair lock') for n in names)>=5
    assert doc['meshes'][0]['extras']['targetNames']==['Blink','Focus','Joy','Effort','Surprise']
    mixed=0
    vertices=0
    for primitive in doc['meshes'][0]['primitives']:
        attrs=primitive['attributes']
        assert len(primitive['targets'])==5
        for target in primitive['targets']:
            assert doc['accessors'][target['POSITION']]['count']==doc['accessors'][attrs['POSITION']]['count']
        assert {'POSITION','NORMAL','JOINTS_0','WEIGHTS_0'}<=set(attrs)
        for js,ws in zip(rows(attrs['JOINTS_0'],'<4H'),rows(attrs['WEIGHTS_0'],'<4f')):
            assert all(j<15 for j in js) and all(0<=w<=1 for w in ws)
            assert abs(sum(ws)-1)<1e-5
            mixed+=int(ws[1]>0.001)
            vertices+=1
    assert mixed>0 and vertices<40000
    print(f'RIG {p.name}: {vertices} vertices, {mixed} blended, {len(doc["meshes"][0]["primitives"])} materials')
    print(f'PASS {p.name}: {len(doc["meshes"])} meshes, 6 animation clips')
assert len(list((root/'assets').glob('*.glb')))==7
