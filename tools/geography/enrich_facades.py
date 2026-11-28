"""V26: generate local facade dressing from the existing geographic GLB.
No additional geographical claims: trims, balconies and materials are artistic estimates.
"""
import json,struct,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
ROOT=Path(__file__).resolve().parents[2]; GEO=ROOT/'assets/geography'; ART=ROOT/'assets/production'
meta=json.loads((GEO/'metadata.json').read_text()); lights=np.array(meta['boulevard_lights'])[:,:2]; tree=cKDTree(lights)
f=open(GEO/'tangier.glb','rb'); f.read(12); size,_=struct.unpack('<I4s',f.read(8)); doc=json.loads(f.read(size)); f.read(8); data=f.read(); f.close()
rows=[]
for node in doc['nodes']:
 if node['name'] not in ('windows','windows_dark'):continue
 p=doc['meshes'][node['mesh']]['primitives'][0]; a=doc['accessors'][p['attributes']['POSITION']]; bv=doc['bufferViews'][a['bufferView']]; v=np.frombuffer(data,dtype='<f4',count=a['count']*3,offset=bv.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,6,3)
 centers=v.mean(axis=1); d,_=tree.query(centers[:,[0,2]]); v=v[d<95]
 for q in v:
  a,b,c=q[:3]; width=float(np.linalg.norm((c-a)[[0,2]])); height=float(q[:,1].max()-q[:,1].min())
  if width<.6 or height<.6:continue
  n=np.cross(b-a,c-a); n[1]=0; n/=np.linalg.norm(n)
  # glTF outward normal; local +Z is outside, X spans the window.
  center=(q.min(axis=0)+q.max(axis=0))/2; angle=math.atan2(float(n[0]),float(n[2])); key=int(abs(center[0]*127+center[1]*317+center[2]*71))
  rows.append([*[round(float(i),3) for i in center],round(angle,5),round(width,3),round(height,3),bool(key%13==0 and center[1]>4 and width>1.0),key%3])
(GEO/'facade_details.json').write_text(json.dumps(rows,separators=(',',':')))
# Tileable multiscale material maps, original generated textures, not photos.
rng=np.random.default_rng(2601); N=2048

def field(k):
 a=rng.random((k,k)); a=np.pad(a,((0,1),(0,1)),mode='wrap'); return np.asarray(Image.fromarray(a.astype('float32'),mode='F').resize((N+N//k,N+N//k),Image.Resampling.BICUBIC),dtype=np.float32)[:N,:N]-.5
fine=rng.random((N,N),dtype=np.float32)-.5
cloud=field(16); med=field(128); detail=field(512)
def material(name,base,h,rough):
 arr=np.clip(np.array(base)[None,None,:]+h[:,:,None]*np.array([1,1,1]),0,255).astype('uint8'); Image.fromarray(arr).save(ART/(name+'.png'),optimize=True)
 dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*0.011; dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*0.011
 norm=np.stack([-dx,dy,np.ones_like(dx)],axis=2); norm/=np.linalg.norm(norm,axis=2,keepdims=True); Image.fromarray(np.uint8((norm*.5+.5)*255)).save(ART/(name+'_normal.png'),optimize=True)
 Image.fromarray(np.uint8(np.clip(rough+h*.45,0,255))).save(ART/(name+'_roughness.png'),optimize=True)
material('asphalt_hq',[118,119,117],cloud*18+med*17+detail*25+fine*24,220)
material('stucco_hq',[218,215,206],cloud*17+med*11+detail*9+fine*8,218)
material('sand_hq',[222,202,159],cloud*15+med*12+detail*15+fine*10,237)
material('grass_hq',[109,134,79],cloud*35+med*26+detail*24+fine*22,230)
print('window detail records',len(rows),'balconies',sum(r[6] for r in rows))
