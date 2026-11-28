"""Create procedural reaction animation and clothing color variants from the supplied CC0 human."""
from pathlib import Path
import struct,json,copy
import numpy as np
from scipy.spatial.transform import Rotation as R
root=Path(__file__).resolve().parents[1]
p=root/'assets/human.glb'
raw=p.read_bytes(); l,t=struct.unpack_from('<II',raw,12); j=json.loads(raw[20:20+l]); n,t=struct.unpack_from('<II',raw,20+l); b=bytearray(raw[28+l:28+l+n])

def read(j,b,i):
 a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; dtype={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]; off=v.get('byteOffset',0)+a.get('byteOffset',0); dt=np.dtype(dtype); return np.ndarray((a['count'],k),dtype=dt,buffer=b,offset=off,strides=(v.get('byteStride',k*dt.itemsize),dt.itemsize)).copy()

def append(j,b,arr,typ,ctype=5126,normalized=False,target=None):
 while len(b)%4:b.append(0)
 off=len(b); d=arr.tobytes();b.extend(d); v={'buffer':0,'byteOffset':off,'byteLength':len(d)}
 if target:v['target']=target
 j['bufferViews'].append(v); a={'bufferView':len(j['bufferViews'])-1,'componentType':ctype,'count':len(arr),'type':typ}
 if normalized:a['normalized']=True
 if typ=='SCALAR':a.update(min=[float(arr.min())],max=[float(arr.max())])
 j['accessors'].append(a); return len(j['accessors'])-1

def save(j,b,p):
 while len(b)%4:b.append(0)
 j['buffers'][0]['byteLength']=len(b)
 d=json.dumps(j,separators=(',',':')).encode();d+=b' '*(-len(d)%4)
 p.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(d)+8+len(b))+struct.pack('<I4s',len(d),b'JSON')+d+struct.pack('<I4s',len(b),b'BIN\0')+b)

if not any(a['name']=='impact_brace_procedural' for a in j['animations']):
 idle=next(a for a in j['animations'] if a['name']=='idle'); base={}
 for c in idle['channels']:
  s=idle['samplers'][c['sampler']];base[(c['target']['node'],c['target']['path'])]=read(j,b,s['output'])[0]
 parents={k:i for i,node in enumerate(j['nodes']) for k in node.get('children',[])}
 def worldrot(i):
  q=R.from_quat(base.get((i,'rotation'),j['nodes'][i].get('rotation',[0,0,0,1])))
  return worldrot(parents[i])*q if i in parents else q
 # Degree offsets in world axes relative to the idle pose: arms protect torso, knees bend.
 times=np.array([0,.16,.38,.80,1.55,2.02,2.43,2.8],dtype='<f4')
 weights=[0,.65,1,.8,.70,1,.40,0]
 angles={'thigh_L':(-28,0,0),'thigh_R':(-40,0,0),'calf_L':(45,0,0),'calf_R':(58,0,0),'spine':(12,0,0),'chest':(8,0,0),'head':(10,0,0),'upperarm_L':(-30,0,20),'upperarm_R':(-30,0,-20),'forearm_L':(-40,0,0),'forearm_R':(-40,0,0)}
 inp=append(j,b,times,'SCALAR'); clip={'name':'impact_brace_procedural','channels':[],'samplers':[]}
 for c in idle['channels']:
  node=c['target']['node']; path=c['target']['path']; name=j['nodes'][node]['name']; val=base[(node,path)]; vals=[]
  for w in weights:
   if path=='rotation' and name in angles:
    pr=worldrot(parents[node]) if node in parents else R.identity(); offset=R.from_euler('xyz',np.array(angles[name])*w,degrees=True); q=(pr.inv()*offset*pr*R.from_quat(val)).as_quat(); vals.append(q if np.dot(q,val)>=0 else -q)
   else:vals.append(val)
  out=append(j,b,np.array(vals,dtype='<f4'),'VEC4' if path=='rotation' else 'VEC3'); clip['channels'].append({'sampler':len(clip['samplers']),'target':dict(c['target'])});clip['samplers'].append({'input':inp,'output':out,'interpolation':'LINEAR'})
 j['animations'].append(clip);save(j,b,p)
attrs=j['meshes'][0]['primitives'][0]['attributes'];pos=read(j,b,attrs['POSITION']); joints=read(j,b,attrs['JOINTS_0']); weights=read(j,b,attrs['WEIGHTS_0']).astype(float)/255
names=[j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
# Restrict tint to core torso and leg vertices, preserving face and hands.
torso=np.array([n in ('hips','spine','spine1','chest') for n in names]);leg=np.array([n.startswith(('thigh','calf')) for n in names]); top=(weights*torso[joints]).sum(1)*np.clip((pos[:,1]-.98)/.10,0,1)*np.clip((1.49-pos[:,1])/.10,0,1);bottom=(weights*leg[joints]).sum(1)*np.clip((pos[:,1]-.12)/.12,0,1)
for name,tc,bc in [('olive',[.72,.91,.56],[.80,.78,.72]),('burgundy',[.95,.48,.49],[.78,.79,.86]),('navy',[.48,.63,.91],[.88,.84,.70]),('charcoal',[.48,.48,.48],[.82,.85,.91]),('sand',[.95,.83,.62],[.59,.68,.82]),('forest',[.48,.76,.63],[.78,.72,.64])]:
 jj=copy.deepcopy(j);bb=bytearray(b); colors=1-top[:,None]*(1-np.array(tc))-bottom[:,None]*(1-np.array(bc));colors=np.rint(np.clip(colors,0,1)*255).astype('u1');rgba=np.column_stack([colors,np.full(len(colors),255,dtype='u1')]); a=append(jj,bb,rgba,'VEC4',5121,True,34962);jj['meshes'][0]['primitives'][0]['attributes']['COLOR_0']=a;save(jj,bb,root/f'assets/production/npc_{name}.glb')
print('Generated 6 variants, reaction clip with',len(j['animations'][-1]['channels']),'channels')
