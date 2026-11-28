"""Extract KTX2 maps and repack externally decoded PNG maps without touching rig data.
Usage: python tools/human_texture_bridge.py extract assets/human.glb maps
       python tools/human_texture_bridge.py pack assets/human.glb maps review.glb
PNG files must be named 0.png, 1.png, etc. Decode the matching KTX2 files externally.
Use lossless PNG, preserve channel order and do not apply gamma to normal/roughness maps.
"""
import argparse, copy, hashlib, json, struct
from pathlib import Path

def parse(raw):
    magic, version, total, n, kind = struct.unpack_from('<4sIIII', raw)
    if (magic, version, total, kind) != (b'glTF', 2, len(raw), 0x4e4f534a):
        raise ValueError('Invalid GLB')
    size, kind = struct.unpack_from('<II', raw, 20+n)
    if kind != 0x004e4942 or 28+n+size != len(raw):
        raise ValueError('Expected one BIN chunk')
    return json.loads(raw[20:20+n]), raw[28+n:]

def maps(doc, binary):
    for i, im in enumerate(doc.get('images', [])):
        if im.get('mimeType') != 'image/ktx2':
            continue
        v = doc['bufferViews'][im['bufferView']]
        off = v.get('byteOffset', 0)
        data = binary[off:off+v['byteLength']]
        if v['buffer'] != 0 or data[:12] != b'\xabKTX 20\xbb\r\n\x1a\n':
            raise ValueError('Invalid embedded KTX2')
        w,h = struct.unpack_from('<II',data,20)
        yield i, data, (w,h)

def repack(raw, pngs):
    from PIL import Image
    from io import BytesIO
    doc, original = parse(raw)
    d = copy.deepcopy(doc)
    b = bytearray(original)
    expected = list(maps(doc, original))
    if not expected or set(pngs) != {i for i,_,_ in expected}:
        raise ValueError('Supply every KTX2 map exactly once')
    for i, _, dims in expected:
        data = pngs[i]
        with Image.open(BytesIO(data)) as im:
            if im.format != 'PNG' or im.size != dims or im.mode not in ('RGB','RGBA'):
                raise ValueError(f'Map {i}: expected RGB/RGBA PNG at {dims}')
            im.verify()
        b.extend(b'\0' * (-len(b)%4))
        d['bufferViews'].append({'buffer':0,'byteOffset':len(b),'byteLength':len(data)})
        d['images'][i].update(mimeType='image/png',bufferView=len(d['bufferViews'])-1)
        b.extend(data)
    for tex in d['textures']:
        ext = tex.get('extensions', {})
        if 'KHR_texture_basisu' in ext:
            tex['source'] = ext.pop('KHR_texture_basisu')['source']
            if not ext: tex.pop('extensions')
    for key in ('extensionsUsed','extensionsRequired'):
        if key in d:
            d[key] = [x for x in d[key] if x != 'KHR_texture_basisu']
            if not d[key]: del d[key]
    b.extend(b'\0' * (-len(b)%4)); d['buffers'][0]['byteLength'] = len(b)
    j = json.dumps(d,separators=(',',':')).encode(); j += b' '*(-len(j)%4)
    out = struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(b),len(j),0x4e4f534a)+j+struct.pack('<II',len(b),0x004e4942)+b
    check, payload = parse(out)
    assert payload[:len(original)] == original
    for key in ('nodes','skins','animations','meshes','accessors','materials','asset'):
        assert check.get(key) == doc.get(key), key
    assert check['bufferViews'][:len(doc['bufferViews'])] == doc['bufferViews']
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('mode',choices=['extract','pack']); p.add_argument('source',type=Path); p.add_argument('maps',type=Path); p.add_argument('output',type=Path,nargs='?'); a=p.parse_args()
    raw=a.source.read_bytes(); doc,b=parse(raw); entries=list(maps(doc,b))
    if a.mode=='extract':
        a.maps.mkdir(parents=True,exist_ok=True)
        for i,data,dims in entries:
            dest=a.maps/f'{i}.ktx2'
            if dest.exists() and dest.read_bytes()!=data: raise ValueError(f'Conflicting map: {dest}')
            dest.write_bytes(data); print(i,doc['images'][i].get('name'),dims,hashlib.sha256(data).hexdigest())
    else:
        if a.output is None or a.output.exists(): p.error('Specify a new review GLB output path')
        out=repack(raw,{i:(a.maps/f'{i}.png').read_bytes() for i,_,_ in entries})
        with a.output.open('xb') as f: f.write(out)
        print('Review GLB created; import and visual checks still required:',a.output)
if __name__=='__main__': main()
