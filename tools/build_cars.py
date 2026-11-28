"""Original parametric vehicle art, metres, nose -Z. No external assets."""
from pathlib import Path
import numpy as np
import trimesh
from scipy.interpolate import PchipInterpolator
from trimesh.visual.material import PBRMaterial
from trimesh.visual import TextureVisuals
OUT=Path(__file__).resolve().parents[1]/'assets'/'production'
Z=np.array([-2.24,-2.13,-1.9,-1.45,-.9,0,.9,1.45,1.93,2.12,2.24])
W=PchipInterpolator(Z,[.70,.85,.92,.95,.93,.925,.94,.95,.91,.82,.68])
H=PchipInterpolator(Z,[.70,.80,.88,.93,.99,1.0,.99,.95,.91,.80,.70])
MATS={'BodyPaint':([.18,.32,.46,1],.63,.23),'Glass':([.045,.085,.12,1],.35,.12),'Rubber':([.022,.026,.03,1],.05,.82),'Chrome':([.63,.68,.72,1],.85,.24),'Headlamp':([.83,.89,.93,1],.3,.2),'Taillamp':([.55,.018,.026,1],.2,.22),'Grille':([.03,.035,.04,1],.35,.35),'Plate':([.85,.83,.77,1],.05,.6)}
def generate(kind):
 s=trimesh.Scene(); serial={}
 def add(name,v,f):
  v=np.asarray(v,dtype=float);f=np.asarray(f,dtype=int)
  m=trimesh.Trimesh(vertices=v,faces=f,process=False)
  col,metal,rough=MATS[name];m.visual=TextureVisuals(material=PBRMaterial(name=name,baseColorFactor=col,metallicFactor=metal,roughnessFactor=rough,doubleSided=False))
  n=serial.get(name,0);serial[name]=n+1
  tag=f'{name}_{n:02d}';s.add_geometry(m,node_name=tag,geom_name=tag)
 def grid(name,rows,normal):
  a=np.asarray(rows); h,w,_=a.shape; v=a.reshape(-1,3); f=[]
  for i in range(h-1):
   for j in range(w-1):
    k=i*w+j
    f.extend([(k,k+w,k+1),(k+1,k+w,k+w+1)])
  f=np.asarray(f); n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
  if np.sum(n@np.array(normal))<0:f=f[:,::-1]
  add(name,v,f)
 def cuboid(name,center,size):
  m=trimesh.creation.box(extents=size);m.apply_translation(center);add(name,m.vertices,m.faces)
 def lower(z):
  d=min(abs(z-1.45),abs(z+1.45));return .28+np.sqrt(max(0,.445**2-d*d)) if d<.445 else .28
 zs=np.unique(np.r_[np.linspace(-2.24,2.24,181),[-1.895,-1.005,1.005,1.895]])
 for side in [-1,1]:
  # continuous painted side with real open wheel arches; convex door panel profile
  rows=[]
  for z in zs:
   low=lower(z); high=float(H(z));wid=float(W(z));row=[]
   for t in np.linspace(0,1,12):
    y=low+(high-low)*t;x=wid*(.955+.045*np.sin(np.pi*t)-.13*t**5)
    row.append([side*x,y,z])
   rows.append(row)
  grid('BodyPaint',rows,[side,0,0])
  # recessed wheel arch lip. Black lip sits behind outer body, leaves tire exposed.
  for center in [-1.45,1.45]:
   arc=[]
   for a in np.linspace(0,np.pi,41):
    z=center+.445*np.cos(a);y=.28+.445*np.sin(a); x=float(W(z))*.955
    arc.append([[side*x,y,z],[side*(x-.13),y-.012,z]])
   grid('Rubber',arc,[0,-1,0])
  # thin door seam lines, integrated with curved side
  for z in [-.60,.35,1.0]:
   x=float(W(z)); grid('Rubber',[[[side*(x*(.955+.045*np.sin(np.pi*t)-.13*t**5)+.002),lower(z)+(float(H(z))-lower(z))*t,z+q] for q in [-.003,.003]] for t in np.linspace(.15,.84,12)],[side,0,0])
  for z in [-.12,.72]:
   cuboid('Chrome',[side*(float(W(z))-.012),.83,z],[.026,.026,.14])
 # hood and trunk cover between shoulder curves, crowned center
 grid('BodyPaint',[[[float(W(z))*.87*t,float(H(z))+.035*(1-t*t),z] for t in np.linspace(-1,1,21)] for z in zs],[0,1,0])
 # underfloor (narrow, leaving wheel arches open from the side)
 grid('Rubber',[[[t*.66,.27,z] for t in [-1,1]] for z in [-2.24,2.24]],[0,-1,0])
 for end in [-1,1]:
  z=end*2.24; wid=float(W(z));top=float(H(z));grid('BodyPaint',[[[t*wid*(.955-.085*k),.28+(top-.28)*k,z] for t in np.linspace(-1,1,25)] for k in np.linspace(0,1,10)],[0,0,end])
  cuboid('Grille',[0,.43,z+end*.008],[1.08,.15,.025]);cuboid('Plate',[0,.45,z+end*.026],[.44,.105,.015])
  if end==-1:
   for i in range(4):cuboid('Chrome',[0,.52+i*.033,z-.018],[.80,.012,.018])
  # shaped wraparound light housings: nose/tail then along fender
  for side in [-1,1]:
   pts=[]
   for q in np.linspace(0,1,12):
    zz=end*(2.245-.28*q);xx=side*(.38+.52*q); yy=(.64 if end<0 else .67)+.085*q
    pts.append([[xx,yy-.055*(1-.35*q),zz],[xx,yy+.055*(1-.35*q),zz]])
   grid('Headlamp' if end<0 else 'Taillamp',pts,[side*.5,0,end])
 # cabin profile: y, shoulder and roof width at each longitudinal station
 if kind=='sedan': stations=[(-1.19,.99,.99,.74,.70),(-.58,1.0,1.42,.82,.63),(.49,1.0,1.43,.82,.65),(1.22,.97,.97,.76,.70)]
 elif kind=='suv': stations=[(-1.30,.98,.98,.75,.70),(-.70,1.0,1.66,.83,.72),(1.32,.96,1.65,.84,.73),(1.98,.89,.94,.78,.70)]
 elif kind=='wagon': stations=[(-1.19,.99,.99,.74,.70),(-.58,1.0,1.48,.82,.64),(1.30,.96,1.46,.83,.66),(2.03,.87,.91,.75,.68)]
 else:stations=[(-1.19,.99,.99,.74,.70),(-.58,1.0,1.45,.82,.64),(1.04,.97,1.43,.83,.64),(1.85,.92,.99,.78,.69)]
 # windshield, roof, rear window with integrated painted perimeter strips
 for i,(lo,hi) in enumerate(zip(stations,stations[1:])):
  def top(u,t):
   z=(1-u)*lo[0]+u*hi[0];y=(1-u)*lo[2]+u*hi[2];w=(1-u)*lo[4]+u*hi[4];return [w*t,y+.025*(1-t*t),z]
  grid('BodyPaint' if i==1 else 'Glass',[[top(u,t) for t in np.linspace(-.91,.91,19)] for u in np.linspace(0,1,16)],[0,1,0])
  for side in [-1,1]:
   grid('BodyPaint',[[top(u,t*side) for t in [.90,1]] for u in np.linspace(0,1,16)],[0,1,0])
   def sidept(u,t):
    z=(1-u)*lo[0]+u*hi[0];yb=(1-u)*lo[1]+u*hi[1];yt=(1-u)*lo[2]+u*hi[2];wb=(1-u)*lo[3]+u*hi[3];wt=(1-u)*lo[4]+u*hi[4];return [side*(wb+(wt-wb)*t),yb+(yt-yb)*t,z]
   # all side segments framed, central B pillar divides the window
   splits=[0,.05,.47,.53,.95,1] if i==1 else [0,.08,.92,1]
   for a,b in zip(splits,splits[1:]):
    is_pillar=(a==0 or b==1 or (i==1 and a==.47))
    grid('BodyPaint' if is_pillar else 'Glass',[[sidept(u,t) for t in np.linspace(.12,.93,7)] for u in np.linspace(a,b,9)],[side,0,0])
   for a,b in [(0,.12),(.93,1)]:grid('BodyPaint',[[sidept(u,t) for t in [a,b]] for u in np.linspace(0,1,15)],[side,0,0])
 if kind in ('suv','wagon'):
  for side in [-1,1]:
   for z in [-.42,1.05]:cuboid('Rubber',[side*.57,1.69 if kind=='suv' else 1.51,z],[.055,.07,.12])
   cuboid('Chrome',[side*.57,1.74 if kind=='suv' else 1.56,.31],[.055,.045,1.65])
 # mirrors (smooth capsule-like housing)
 for side in [-1,1]:
  m=trimesh.creation.uv_sphere(count=[20,24]);m.apply_scale([.115,.062,.13]);m.apply_translation([side*.985,1.065,-.65]);add('BodyPaint',m.vertices,m.faces)
  cuboid('Chrome',[side*.985,1.065,-.535],[.16,.075,.008])
  cuboid('Rubber',[side*.88,1.035,-.66],[.12,.045,.09])
 # Batch by material: 8 draw surfaces rather than 81 separate objects.
 result=trimesh.Scene()
 for name,(col,metal,rough) in MATS.items():
  parts=[m for tag,m in s.geometry.items() if tag.startswith(name+'_')]
  if not parts:continue
  m=trimesh.util.concatenate(parts);m.update_faces(m.nondegenerate_faces());m.remove_unreferenced_vertices()
  m.visual=TextureVisuals(material=PBRMaterial(name=name,baseColorFactor=col,metallicFactor=metal,roughnessFactor=rough,doubleSided=False))
  result.add_geometry(m,node_name=name,geom_name=name)
 return result
if __name__=='__main__':
 for kind in ['sedan','hatch']:
  s=generate(kind); p=OUT/f'v27_{kind}_body.glb';p.write_bytes(trimesh.exchange.gltf.export_glb(s,include_normals=True));print(kind,len(s.geometry),sum(len(m.faces) for m in s.geometry.values()),s.bounds.tolist(),p.stat().st_size)
