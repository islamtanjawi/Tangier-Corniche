"""Offline structural checks; not a Godot parser or runtime test."""
from pathlib import Path
import json, re, struct, math, wave
root = Path(__file__).resolve().parents[1]
checks = []
def check(condition, label):
    checks.append((bool(condition), label))
for p in [*root.glob('scripts/*.gd'), root/'Main.tscn', root/'project.godot']:
    for ref in re.findall(r'"res://([^"\n]+)"', p.read_text(encoding='utf-8')):
        if '%' in ref or ref.endswith('/') or ref.startswith('assets/audio/') and ref.endswith('/'): continue
        check((root/ref).is_file(), f'{p.name}: {ref}')
for p in root.glob('assets/geography/*.json'):
    json.loads(p.read_text()); check(True, p.name)
m = json.loads((root/'assets/geography/metadata.json').read_text())
def point(p,n=2): return isinstance(p,list) and len(p)>=n and all(isinstance(x,(int,float)) and math.isfinite(x) for x in p)
for k in ('spawn','car','training_point'): check(point(m[k]), k)
for k in ('park_points','mission_points','place_points'):
    for i,p in enumerate(m[k]): check(point(p,3 if k=='park_points' else 2), f'{k}[{i}]')
for k in ('traffic_routes','walk_routes'):
    for i,r in enumerate(m[k]): check(len(r)==2 and all(point(p) for p in r) and r[0]!=r[1], f'{k}[{i}]')
paths = json.loads((root/'assets/geography/traffic_paths.json').read_text())
check(len(paths)==len(m['traffic_routes']), 'traffic path count')
for i,path in enumerate(paths):
    check(not path or (len(path)>=2 and all(point(p) for p in path) and all(a!=b for a,b in zip(path,path[1:]))), f'traffic path {i}')
check(len(m['place_points'])==3,'three interiors')
for p in root.glob('assets/**/*.glb'):
    with p.open('rb') as f: magic,version,length=struct.unpack('<4sII',f.read(12))
    check(magic==b'glTF' and version==2 and length==p.stat().st_size, str(p.relative_to(root)))
for name in ['engine','road','surf','rain','siren','coastal_wind',*[f'step_{i}' for i in range(4)]]:
    p = root/'assets/audio'/f'{name}.wav'
    check(p.is_file(), f'audio exists: {name}')
    try:
        with wave.open(str(p),'rb') as w:
            check(w.getnchannels() in (1,2) and w.getsampwidth() in (1,2) and w.getframerate()>0 and w.getnframes()>0 and len(w.readframes(w.getnframes()))==w.getnframes()*w.getnchannels()*w.getsampwidth(), f'audio PCM: {name}')
    except (OSError, EOFError, wave.Error): check(False, f'audio PCM: {name}')
for ok,label in checks:
    if not ok: print('FAIL',label)
print(f'{sum(ok for ok,_ in checks)}/{len(checks)} checks passed')
raise SystemExit(0 if all(ok for ok,_ in checks) else 1)
