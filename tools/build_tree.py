"""Original branching tree mesh for the geographic tree nodes, not a species survey."""
from pathlib import Path
import numpy as np, trimesh
from trimesh.visual import TextureVisuals
from trimesh.visual.material import PBRMaterial
rng=np.random.default_rng(2701)
wood=[]; leaves=[[],[],[]]
def limb(a,b,r0,r1):
 a=np.asarray(a);b=np.asarray(b);d=b-a;l=np.linalg.norm(d);d/=l;u=np.cross(d,[0,0,1] if abs(d[2])<.85 else [1,0,0]);u/=np.linalg.norm(u);v=np.cross(d,u);pts=[]
 for p,r in [(a,r0),(b,r1)]:
  for t in np.linspace(0,2*np.pi,10,endpoint=False):pts.append(p+r*(np.cos(t)*u+np.sin(t)*v))
 f=[]
 for i in range(10):j=(i+1)%10;f.extend([[i,j,10+i],[j,10+j,10+i]])
 m=trimesh.Trimesh(vertices=pts,faces=f,process=False);wood.append(m)
def leaf(center,axis,size,shade):
 d=np.asarray(axis);d/=np.linalg.norm(d);u=np.cross(d,rng.normal(size=3));u/=np.linalg.norm(u);v=np.cross(d,u);c=np.asarray(center)
 p=np.array([c-d*size*.5,c-d*size*.18+u*size*.25,c+d*size*.21+u*size*.20,c+d*size*.5,c+d*size*.21-u*size*.20,c-d*size*.18-u*size*.25,c+v*size*.055]);f=[[6,i,(i+1)%6] for i in range(6)];leaves[shade].append(trimesh.Trimesh(vertices=p,faces=f,process=False))
limb([0,0,0],[.05,1.8,0],.19,.105);limb([.05,1.8,0],[0,3.6,.03],.105,.027)
for k in range(11):
 a=k*2.399;h=1.55+k*.145;v=np.array([np.cos(a),0,np.sin(a)]);start=np.array([.04,h,0]);r=1.25-abs(k-5)*.07;mid=start+v*r*.57+[0,.55,0];tip=start+v*r+[0,1.02,0];limb(start,mid,.07*(1-k*.035),.035);limb(mid,tip,.035,.009)
 for j in range(4):
  a2=a+(j-1.5)*.52;off=np.array([np.cos(a2),0,np.sin(a2)])*.46;end=tip+off+[0,rng.uniform(-.14,.38),0];limb(mid,end,.017,.004)
  for i in range(24):
   c=end+rng.normal(size=3)*[.26,.20,.26];leaf(c,rng.normal(size=3),rng.uniform(.15,.29),int(rng.integers(3)))
s=trimesh.Scene()
for name,parts,col in [('Bark',wood,[.24,.15,.085,1])]+[(f'Leaves{i}',l,c) for i,(l,c) in enumerate(zip(leaves,[[.16,.27,.065,1],[.23,.36,.085,1],[.33,.44,.14,1]]))]:
 m=trimesh.util.concatenate(parts);m.visual=TextureVisuals(material=PBRMaterial(name=name,baseColorFactor=col,roughnessFactor=.89,metallicFactor=0,doubleSided=name!='Bark'));s.add_geometry(m,node_name=name,geom_name=name)
p=Path(__file__).resolve().parents[1]/'assets/production/v27_tree.glb';p.write_bytes(trimesh.exchange.gltf.export_glb(s,include_normals=True));print(p,len(s.geometry),sum(len(m.faces) for m in s.geometry.values()))
