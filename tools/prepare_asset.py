"""Convert quarantined GLB assets using an installed glTF Transform CLI.
Never overwrite original assets or activate untested imports.
Usage: python tools/prepare_asset.py asset_library/v72_source/road-worker.glb.source
"""
import argparse, json, pathlib, shutil, struct, subprocess, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[1]
def inspect(path):
    b = path.read_bytes()
    magic, version, total, size, kind = struct.unpack_from('<5I', b)
    if (magic,version,total,kind) != (0x46546c67,2,len(b),0x4e4f534a):
        raise ValueError('Invalid GLB header')
    return json.loads(b[20:20+size])
def animation_signature(doc):
    from collections import Counter
    result = []
    for anim in doc.get('animations', []):
        channels = Counter()
        for channel in anim['channels']:
            target = channel['target']
            sampler = anim['samplers'][channel['sampler']]
            accessor = doc['accessors'][sampler['input']]
            node = doc['nodes'][target['node']]
            channels[(node.get('name', ''), target['path'], sampler.get('interpolation', 'LINEAR'), accessor['count'])] += 1
        result.append((anim.get('name', ''), channels))
    return result

def geometry_signature(doc):
    from collections import Counter
    accessors = doc.get('accessors', [])
    def count(index):
        return accessors[index]['count']
    return Counter((p.get('mode', 4), count(p['attributes']['POSITION']),
                    count(p['indices']) if 'indices' in p else None,
                    tuple(sorted((k, count(v)) for k,v in p['attributes'].items())),
                    len(p.get('targets', [])))
                   for mesh in doc.get('meshes', []) for p in mesh['primitives'])

def verify(original, converted):
    if animation_signature(original) != animation_signature(converted):
        raise ValueError('Animation names, target channels or keyframe counts changed')
    if [len(s['joints']) for s in original.get('skins', [])] != [len(s['joints']) for s in converted.get('skins', [])]:
        raise ValueError('Skeleton joint counts changed')

    for key in ('skins','animations'):
        if len(original.get(key,[])) != len(converted.get(key,[])):
            raise ValueError(f'{key} count changed')
    for key in ('extensionsRequired','extensionsUsed'):
        if set(converted.get(key,[])) & {'EXT_meshopt_compression','KHR_texture_basisu'}:
            raise ValueError('Unsupported compression remains')
    if any(i.get('mimeType') not in ('image/png','image/jpeg') for i in converted.get('images',[])):
        raise ValueError('Nonstandard image remains')
    if geometry_signature(original) != geometry_signature(converted):
        raise ValueError('Geometry topology or vertex attributes changed')
    if len(original.get('textures', [])) != len(converted.get('textures', [])):
        raise ValueError('Texture count changed')
    if any('EXT_meshopt_compression' in v.get('extensions',{}) for v in converted.get('bufferViews',[])):
        raise ValueError('Compressed buffer remains')
def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('source',type=pathlib.Path); p.add_argument('--cli',default='gltf-transform'); a=p.parse_args()
    original=inspect(a.source)
    cli=shutil.which(a.cli)
    if not cli: p.error('Install glTF Transform CLI with KTX-Software support first; no conversion performed.')
    target=ROOT/'asset_library'/'converted_review'/(a.source.name.removesuffix('.source')+'.review')
    if target.exists(): p.error('Review output already exists')
    with tempfile.TemporaryDirectory() as d:
        src=pathlib.Path(d)/'input.glb'; out=pathlib.Path(d)/'output.glb'; shutil.copyfile(a.source,src)
        subprocess.run([cli,'decompress',str(src),str(out)],check=True)
        verify(original,inspect(out))
        target.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(out,target)
    print('Prepared for manual Godot import review:',target)
if __name__=='__main__': main()
