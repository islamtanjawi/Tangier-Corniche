"""Deduplicate active human textures and build review-only GLBs from decoded PNGs."""
import argparse, hashlib, json, tempfile
from pathlib import Path
from human_texture_bridge import parse, maps, repack
ROOT = Path(__file__).resolve().parents[1]
def digest(data): return hashlib.sha256(data).hexdigest()
def sources(root):
    return [root/'assets/human.glb', *sorted((root/'assets/production').glob('npc_*.glb'))]
def inventory(root):
    models, unique = {}, {}
    for p in sources(root):
        raw=p.read_bytes(); doc,binary=parse(raw); entries={}
        for i,data,dims in maps(doc,binary):
            h=digest(data); unique[h]=(data,dims); entries[i]=h
        if not entries: raise ValueError(f'No KTX2 maps: {p}')
        models[str(p.relative_to(root))]=(digest(raw),entries)
    return models,unique
def extract(root, folder):
    models,unique=inventory(root); folder.mkdir(parents=True,exist_ok=True)
    for h,(data,dims) in unique.items():
        p=folder/(h+'.ktx2')
        if p.exists() and p.read_bytes()!=data: raise ValueError(f'Conflicting file: {p}')
        p.write_bytes(data)
    manifest={'models':models,'maps':{h:list(dims) for h,(_,dims) in unique.items()}}
    (folder/'manifest.json').write_text(json.dumps(manifest,indent=2))
    return len(models),len(unique)
def build(root, folder, output):
    models,unique=inventory(root)
    manifest=json.loads((folder/'manifest.json').read_text())
    expected={'models':models,'maps':{h:list(dims) for h,(_,dims) in unique.items()}}
    if manifest!=json.loads(json.dumps(expected)): raise ValueError('Source models changed since extraction')
    if output.exists(): raise FileExistsError(output)
    pngs={h:(folder/(h+'.png')).read_bytes() for h in unique}
    output.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        stage=Path(temp)/'review'; stage.mkdir(); (stage/'.gdignore').touch()
        for rel,(sha,entries) in models.items():
            raw=(root/rel).read_bytes()
            if digest(raw)!=sha: raise ValueError(f'Source changed: {rel}')
            target=stage/rel; target.parent.mkdir(parents=True,exist_ok=True)
            target.write_bytes(repack(raw,{i:pngs[h] for i,h in entries.items()}))
        stage.rename(output)
    return len(models)
def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('mode',choices=['extract','build']); p.add_argument('folder',type=Path); p.add_argument('--output',type=Path,default=ROOT/'human_review'); a=p.parse_args()
    if a.mode=='extract': print('Models, unique maps:',extract(ROOT,a.folder))
    else: print('Review models:',build(ROOT,a.folder,a.output))
if __name__=='__main__': main()
