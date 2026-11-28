"""Replace the procedural brace with staggered limb motion; no external assets."""
from pathlib import Path
import struct,json
import numpy as np
from scipy.spatial.transform import Rotation as R
root=Path(__file__).resolve().parents[1]
# Reuse the existing GLB helpers without executing the variant generator.
source=(root/'tools/build_npc_variants.py').read_text()
exec(source[source.index('def read('):source.index('if not any(')])
for p in [root/'assets/human.glb', *sorted((root/'assets/production').glob('npc_*.glb'))]:
 raw=p.read_bytes(); l=struct.unpack_from('<I',raw,12)[0]; j=json.loads(raw[20:20+l]); n=struct.unpack_from('<I',raw,20+l)[0]; b=bytearray(raw[28+l:28+l+n])
 idle=next(a for a in j['animations'] if a['name']=='idle'); base={}
 for c in idle['channels']:
  base[(c['target']['node'],c['target']['path'])]=read(j,b,idle['samplers'][c['sampler']]['output'])[0]
 parents={k:i for i,node in enumerate(j['nodes']) for k in node.get('children',[])}
 def worldrot(i):
  q=R.from_quat(base.get((i,'rotation'),j['nodes'][i].get('rotation',[0,0,0,1])))
  return worldrot(parents[i])*q if i in parents else q
 times=np.array([0,.10,.23,.40,.65,1.10,1.65,2.05,2.35,2.65,2.8],dtype='<f4')
 profiles={
 'upperarm_L':((-45,0,25),[0,.8,1,.7,.45,.25,.25,.8,.6,.2,0]),
 'upperarm_R':((-32,0,-35),[0,.3,.85,1,.6,.35,.35,.65,.85,.3,0]),
 'forearm_L':((-55,0,0),[0,.4,1,.85,.6,.4,.4,1,.7,.2,0]),
 'forearm_R':((-65,0,0),[0,.15,.7,1,.7,.5,.5,.8,1,.3,0]),
 'thigh_L':((-38,0,0),[0,.2,.65,1,.7,.4,.4,.8,1,.35,0]),
 'thigh_R':((-48,0,0),[0,.5,1,.85,.55,.3,.3,1,.7,.25,0]),
 'calf_L':((65,0,0),[0,.1,.5,1,.8,.45,.45,.9,1,.3,0]),
 'calf_R':((55,0,0),[0,.3,.85,1,.65,.4,.4,1,.75,.25,0]),
 'spine':((15,0,0),[0,.4,1,.9,.65,.45,.45,1,.7,.2,0]),
 'chest':((10,0,0),[0,.3,.8,1,.6,.4,.4,.8,1,.2,0]),
 'head':((12,0,0),[0,.1,.6,1,.5,.3,.3,.6,.4,.1,0])}
 inp=append(j,b,times,'SCALAR'); clip={'name':'impact_brace_procedural','channels':[],'samplers':[]}; seen=set()
 for c in idle['channels']:
  node=c['target']['node']; path=c['target']['path']; name=j['nodes'][node]['name']; val=base[(node,path)]; vals=[]
  for k in range(len(times)):
   if path=='rotation' and name in profiles:
    seen.add(name); angles,weights=profiles[name]; pr=worldrot(parents[node]) if node in parents else R.identity(); q=(pr.inv()*R.from_euler('xyz',np.array(angles)*weights[k],degrees=True)*pr*R.from_quat(val)).as_quat(); vals.append(q if np.dot(q,val)>=0 else -q)
   else: vals.append(val)
  arr=np.array(vals,dtype='<f4'); assert np.isfinite(arr).all()
  if path=='rotation': assert np.allclose(np.linalg.norm(arr,axis=1),1,atol=1e-4)
  out=append(j,b,arr,'VEC4' if path=='rotation' else 'VEC3'); clip['channels'].append({'sampler':len(clip['samplers']),'target':dict(c['target'])});clip['samplers'].append({'input':inp,'output':out,'interpolation':'LINEAR'})
 assert seen==set(profiles), (p,seen)
 j['animations']=[a for a in j['animations'] if a['name']!=clip['name']]+[clip]; save(j,b,p); print(p.name,len(seen),'animated bones',len(times),'keys')
