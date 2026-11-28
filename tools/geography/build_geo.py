import glob,os,json,re,math,collections,sys
from pathlib import Path
import fiona,shapely
from shapely.geometry import shape,box,Point,LineString,Polygon
from shapely.geometry.polygon import orient
from shapely.ops import transform,unary_union,polygonize
from pyproj import Transformer
from PIL import Image,ImageDraw
p=sys.argv[1]; bounds=(-5.816,35.767,-5.780,35.790); clip=box(*bounds)
T=Transformer.from_crs(4326,32630,always_xy=True); ox,oy=T.transform(-5.798,35.7785)
def project(g):return transform(lambda x,y,z=None:(T.transform(x,y)[0]-ox,oy-T.transform(x,y)[1]),g)
def parts(g,kind):
 if g.is_empty:return
 if g.geom_type==kind:yield g
 elif hasattr(g,'geoms'):
  for q in g.geoms:yield from parts(q,kind)
def tags(p):return dict(re.findall(r'"([^"\n]+)"=>"([^"\n]*)"',p.get('other_tags') or ''))
lines=[]; coasts=[]; features=[]; counts=collections.Counter()
with fiona.open(p,layer='lines') as s:
 for f in s.filter(bbox=bounds):
  pr=dict(f.properties); t=tags(pr); g=shape(f.geometry).intersection(clip)
  if t.get('natural')=='coastline':coasts.append(g)
  if pr['highway'] and t.get('tunnel') not in ('yes','building_passage') and t.get('bridge')!='yes':
   for q in parts(project(g),'LineString'):
    if q.length>1:lines.append((q,pr,t))
landgeo=list(polygonize(unary_union([clip.boundary]+coasts)));print('coast polygons',[(g.area,g.centroid.coords[:]) for g in landgeo]);assert len(landgeo)>=2
land=project(max(landgeo,key=lambda g:g.area)); land=shapely.make_valid(land)
with fiona.open(p,layer='multipolygons') as s:
 for f in s.filter(bbox=bounds):
  pr=dict(f.properties); t=tags(pr); g=shape(f.geometry)
  if not g.is_valid:g=shapely.make_valid(g)
  g=project(g.intersection(clip))
  for q in parts(g,'Polygon'):
   if q.area>5:features.append((q,pr,t))
# Build explicit triangle lists; clockwise viewed from outside, Godot convention.
meshes=collections.defaultdict(list)
def tri(key,a,b,c):meshes[key].extend(round(v,3) for pt in [a,b,c] for v in pt)
def quad(key,a,b,c,d):tri(key,a,b,c);tri(key,a,c,d)
def flat(key,g,y):
 for poly in parts(shapely.make_valid(g),'Polygon'):
  if poly.area<.03:continue
  for t in shapely.constrained_delaunay_triangles(poly).geoms:
   pts=list(orient(t,sign=1).exterior.coords)[:3];tri(key,*[(x,y,z) for x,z in pts])
def extrude(g,h,key):
 g=orient(g,sign=1);flat('roof',g,h)
 for ring in [g.exterior,*g.interiors]:
  pts=list(ring.coords)
  for a,b in zip(pts,pts[1:]):
   x,z=a;X,Z=b; L=math.hypot(X-x,Z-z)
   if L<.05:continue
   quad(key,(x,0,z),(X,0,Z),(X,h,Z),(x,h,z))
   # synthetic facade glazing, outward 4cm; geometry follows real wall edges
   if L<3.2 or h<5.5:continue
   ux,uz=(X-x)/L,(Z-z)/L; nx,nz=uz,-ux
   n=min(24,int(L/3.3)); floors=min(15,int(h/3.0));
   for i in range(n):
    d=(i+.5)*L/n; w=min(1.45,L/n*.55); a1=(x+ux*(d-w/2)+nx*.045,z+uz*(d-w/2)+nz*.045); b1=(x+ux*(d+w/2)+nx*.045,z+uz*(d+w/2)+nz*.045)
    for f in range(floors):
     y=1.25+f*3.; top=min(h-.35,y+1.35)
     if top-y<.35:continue
     quad('windows',(a1[0],y,a1[1]),(b1[0],y,b1[1]),(b1[0],top,b1[1]),(a1[0],top,a1[1]))
flat('land',land,0)
# map image colors, true projected shape and extent
minx,minz,maxx,maxz=project(clip).bounds; W=1200; H=round(W*(maxz-minz)/(maxx-minx)); im=Image.new('RGB',(W,H),'#43849a'); d=ImageDraw.Draw(im)
def pix(x,z):return ((x-minx)/(maxx-minx)*(W-1),(z-minz)/(maxz-minz)*(H-1))
def drawpoly(g,col):
 for q in parts(g,'Polygon'):
  d.polygon([pix(*p) for p in q.exterior.coords],fill=col)
  for ring in q.interiors:d.polygon([pix(*p) for p in ring.coords],fill='#43849a')
drawpoly(land,'#b4b5a0')
for q,pr,t in features:
 if pr.get('natural')=='beach':flat('sand',q.intersection(land),.018);drawpoly(q,'#e6cc95');counts['beach_polygons']+=1
 elif pr.get('landuse') in ('grass','forest') or pr.get('leisure') in ('park','garden') or pr.get('natural') in ('wood','grassland'):
  flat('grass',q.intersection(land),.015);drawpoly(q,'#849766');counts['green_polygons']+=1
roadtypes={'trunk':12,'primary':11,'secondary':9,'tertiary':7,'residential':5.5,'unclassified':5,'living_street':4,'service':3.3,'primary_link':5,'secondary_link':5,'trunk_link':5,'pedestrian':4,'footway':1.8,'path':1.5,'steps':1.6,'track':2.5,'cycleway':2.2}
roads=[]; main=[]; veh=[]
for q,pr,t in lines:
 typ=pr['highway'];w=roadtypes.get(typ,0)
 if not w:continue
 walk=typ in ('footway','path','steps','pedestrian','cycleway')
 if not walk:
  try:w=max(3,min(18,float(t.get('lanes','0'))*3.1)) if float(t.get('lanes','0'))>0 else w
  except:pass
 poly=q.buffer(w/2,quad_segs=3).intersection(land)
 if poly.is_empty:continue
 flat('walk' if walk else 'road',poly,.035 if walk else .047)
 drawpoly(poly,'#e2dcca' if walk else '#515c62');counts['footway_segments' if walk else 'road_segments']+=1
 if not walk:veh.append((q,w))
 if 'Mohammed VI' in (pr['name'] or '') and not walk:main.append((q,w));counts['mohammed_vi_segments']+=1
# buildings after roads; only real footprints, heights from tags or estimated
buildings=[]
for q,pr,t in features:
 if not pr.get('building') or q.area<12:continue
 q=q.intersection(land).simplify(.16,preserve_topology=True)
 for g in parts(q,'Polygon'):
  if g.area<12:continue
  h=None
  for field,mult in [('height',1),('building:levels',3.05)]:
   try:
    h=float(re.match(r'\d+(?:\.\d+)?',t.get(field,'')).group())*mult
    if h>1:counts['tagged_heights']+=1;break
   except: h=None
  if not h:h=3.2 if g.area<65 else (6.4 if g.area<140 else 9.5 if g.area<350 else 15.4)
  h=max(3,min(75,h)); idx=int(pr.get('osm_way_id') or pr.get('osm_id') or 0)%4
  extrude(g,h,'facade'+str(idx));buildings.append(g);drawpoly(g,['#c9b49c','#d7c7b6','#b9b3a8','#e1d6c5'][idx]);counts['buildings']+=1
# Pick spawn on named boulevard, near midpoint, away from building and coastline
from shapely.strtree import STRtree
bt=STRtree(buildings); candidates=[]
for q,w in main:
 if q.length<20:continue
 for t in [.25,.5,.75]:
  c=q.interpolate(t,normalized=True); a=q.interpolate(max(0,q.project(c)-3)); b=q.interpolate(min(q.length,q.project(c)+3));dx,dz=b.x-a.x,b.y-a.y;L=math.hypot(dx,dz)
  if L<1:continue
  dx,dz=dx/L,dz/L
  for s in [-1,1]:
   pos=Point(c.x+s*dz*(w/2+1.3),c.y-s*dx*(w/2+1.3));
   if not land.buffer(-2).contains(pos) or len(bt.query(pos.buffer(1.1),predicate='intersects')):continue
   if len(bt.query(c.buffer(2.8),predicate='intersects')):continue
   candidates.append((c.distance(Point(0,0)),[pos.x,pos.y],[c.x,c.y],math.atan2(-dx,-dz)))
assert candidates
_,spawn,car,yaw=min(candidates); print('spawn',spawn,car,yaw,'counts',counts,'tris',sum(len(v)//9 for v in meshes.values()))
out=str(Path(__file__).resolve().parents[2] / 'assets/geography');os.makedirs(out,exist_ok=True)
# split into files per material to avoid one huge parser, all generated data embedded
for k,v in meshes.items():
 with open(f'{out}/{k}.json','w') as f:json.dump(v,f,separators=(',',':'))
im.save(out+'/minimap.png')
meta={'bounds':[minx,minz,maxx,maxz],'bbox':bounds,'origin_lonlat':[-5.798,35.7785],'projection':'EPSG:32630','spawn':spawn,'car':car,'yaw':yaw,'counts':dict(counts),'surfaces':list(meshes),'source':'OpenStreetMap contributors, BBBike extract 2026-11-24','triangles':sum(len(v)//9 for v in meshes.values())}
json.dump(meta,open(out+'/metadata.json','w'),indent=2)
print(meta)
