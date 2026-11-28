"""Queue retained models, prioritizing animated characters. No automatic activation."""
import argparse, hashlib, json, pathlib, shutil, subprocess, sys
from asset_readiness import inspect, ROOT
from prepare_asset import inspect as glb, verify

def queue():
    rows=[inspect(p) for p in (ROOT/'asset_library').rglob('*') if p.is_file() and p.name.endswith(('.glb','.glb.source'))]
    return sorted(rows,key=lambda r:(-r['skins'],-r['animations'],r['path']))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--apply',action='store_true'); p.add_argument('--cli',default='gltf-transform'); p.add_argument('--limit',type=int,default=0)
    a=p.parse_args(); rows=queue(); cli=shutil.which(a.cli)
    if a.limit<0: p.error('limit must be nonnegative')
    print(json.dumps({'count':len(rows),'converter_available':bool(cli),'queue':[r['path'] for r in rows]},indent=2))
    if not a.apply: return 0
    if not cli: print('Converter missing; originals untouched.',file=sys.stderr); return 2
    failed=0
    names=[pathlib.Path(r['path']).name.removesuffix('.source') for r in rows]
    if len(names)!=len(set(names)):
        print('Duplicate output names; refusing ambiguous conversion.',file=sys.stderr); return 2
    for r in rows[:a.limit or None]:
        src=ROOT/r['path']; target=ROOT/'asset_library'/'converted_review'/(src.name.removesuffix('.source')+'.review')
        try:
            if target.exists():
                verify(glb(src),glb(target)); print('Existing review:',target.name); continue
            subprocess.run([sys.executable,str(ROOT/'tools/prepare_asset.py'),str(src),'--cli',cli],check=True)
            verify(glb(src),glb(target))
            if hashlib.sha256(src.read_bytes()).hexdigest()!=r['sha256']: raise ValueError('Original changed')
        except (ValueError,OSError,subprocess.CalledProcessError) as e:
            failed+=1; print(f'FAILED {src.name}: {e}',file=sys.stderr)
    return int(failed>0)
if __name__=='__main__': raise SystemExit(main())
