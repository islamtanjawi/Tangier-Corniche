"""Offline audit of embedded compressed payloads; does not decode them."""
import json, struct
from collections import Counter
from pathlib import Path
from prepare_asset import ROOT, inspect

def audit(path):
    doc=inspect(path); raw=path.read_bytes(); offset=20+struct.unpack_from('<I',raw,12)[0]
    length,kind=struct.unpack_from('<II',raw,offset)
    if kind!=0x004e4942 or offset+8+length!=len(raw): raise ValueError('Invalid BIN chunk')
    data=raw[offset+8:]; views=doc['bufferViews']; textures=[]; compressed=0
    def payload(view):
        start=view.get('byteOffset',0); size=view['byteLength']
        if view['buffer']!=0 or start<0 or size<=0 or start+size>len(data): raise ValueError('Invalid embedded payload range')
        return data[start:start+size]
    for view in views:
        ext=view.get('extensions',{}).get('EXT_meshopt_compression')
        if ext:
            payload(ext)
            if ext['count']*ext['byteStride']!=view['byteLength']: raise ValueError('Meshopt decoded size mismatch')
            compressed+=1
    for image in doc.get('images',[]):
        if image.get('mimeType')!='image/ktx2': continue
        b=payload(views[image['bufferView']])
        if len(b)<80 or b[:12]!=b'\xabKTX 20\xbb\r\n\x1a\n': raise ValueError('Invalid KTX2 header')
        fmt,typ,w,h,depth,layers,faces,levels,scheme=struct.unpack_from('<9I',b,12)
        if not w or not h or not levels or 80+24*levels>len(b): raise ValueError('Invalid KTX2 dimensions or levels')
        for i in range(levels):
            start,size,decoded=struct.unpack_from('<3Q',b,80+24*i)
            if not size or start+size>len(b): raise ValueError('Invalid KTX2 level range')
        textures.append(dict(name=image.get('name',''),width=w,height=h,levels=levels,vk_format=fmt,supercompression=scheme))
    return dict(path=path.relative_to(ROOT).as_posix(),meshopt_views=compressed,textures=textures)

def main():
    paths=sorted(p for p in (ROOT/'asset_library').rglob('*') if p.is_file() and p.name.endswith(('.glb','.glb.source')))
    rows=[]; errors=[]
    for p in paths:
        try: rows.append(audit(p))
        except (ValueError,KeyError,IndexError,struct.error) as e: errors.append(dict(path=str(p.relative_to(ROOT)),error=str(e)))
    print(json.dumps(dict(models=len(paths),passed=len(rows),errors=errors,meshopt_views=sum(r['meshopt_views'] for r in rows),textures=sum(len(r['textures']) for r in rows),schemes=dict(Counter(t['supercompression'] for r in rows for t in r['textures'])),assets=rows),indent=2))
    return bool(errors)
if __name__=='__main__': raise SystemExit(main())
