"""Inventory retained GLBs without modifying or importing them."""
import json, struct, hashlib
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
def inspect(p):
    b = p.read_bytes()
    magic, version, total, size, kind = struct.unpack_from('<5I', b)
    if (magic, version, total, kind) != (0x46546c67, 2, len(b), 0x4e4f534a) or size % 4 or 20+size > len(b):
        raise ValueError(f'Invalid GLB: {p}')
    j = json.loads(b[20:20+size]); pos = 20+size
    while pos < len(b):
        length, chunk = struct.unpack_from('<2I', b, pos)
        pos += 8+length
        if length % 4 or pos > len(b): raise ValueError(f'Invalid chunk: {p}')
    ext = set(j.get('extensionsRequired', [])) | set(j.get('extensionsUsed', []))
    if any('EXT_meshopt_compression' in v.get('extensions', {}) for v in j.get('bufferViews', [])): ext.add('EXT_meshopt_compression')
    if any(i.get('mimeType') == 'image/ktx2' for i in j.get('images', [])): ext.add('KHR_texture_basisu')
    blockers = sorted(ext & {'EXT_meshopt_compression','KHR_texture_basisu'})
    return dict(path=p.relative_to(ROOT).as_posix(), sha256=hashlib.sha256(b).hexdigest(), bytes=len(b), license_metadata=j.get('asset',{}).get('copyright',''), meshes=len(j.get('meshes',[])), skins=len(j.get('skins',[])), animations=len(j.get('animations',[])), blockers=blockers, status='conversion_required' if blockers else 'manual_import_review')
def main():
    paths=sorted(p for p in (ROOT/'asset_library').rglob('*') if p.is_file() and p.name.endswith(('.glb','.glb.source')))
    rows=[inspect(p) for p in paths]
    print(json.dumps(rows,ensure_ascii=False,indent=2))
if __name__=='__main__': main()
