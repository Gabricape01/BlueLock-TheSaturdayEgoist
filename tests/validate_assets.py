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
    print(f'PASS {p.name}: {len(doc["meshes"])} meshes, 6 animation clips')
assert len(list((root/'assets').glob('*.glb')))==7
