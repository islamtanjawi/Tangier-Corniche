"""OSM-derived coast distance texture and street furniture positions. Run with source GPKG."""
import sys,json,math,re
from pathlib import Path
import fiona,numpy as np
from scipy.ndimage import distance_transform_edt
from shapely.geometry import shape,box,Point,LineString
from shapely.ops import transform,unary_union,polygonize
from shapely.strtree import STRtree
from pyproj import Transformer
from PIL import Image,ImageDraw
out=Path(__file__).resolve().parents[2]/'assets/geography'
m=json.loads((out/'metadata.json').read_text()); bbox=m['bbox']; clip=box(*bbox); minx,minz,maxx,maxz=m['bounds']; T=Transformer.from_crs(4326,32630,always_xy=True); ox,oy=T.transform(*m['origin_lonlat'])
def project(g):return transform(lambda x,y,z=None:(T.transform(x,y)[0]-ox,oy-T.transform(x,y)[1]),g)
def tags(p):return dict(re.findall(r'"([^"\n]+)"=>"([^"\n]*)"',p.get('other_tags') or ''))
def parts(g,k):
 if g.geom_type==k:yield g
 elif hasattr(g,'geoms'):
  for q in g.geoms:yield from parts(q,k)
coasts=[]; roads=[]; widths=[]
widths_by_type={'trunk':12,'primary':11,'secondary':9,'tertiary':7,'residential':5.5,'unclassified':5,'living_street':4,'service':3.3,'primary_link':5,'secondary_link':5,'trunk_link':5}
with fiona.open(sys.argv[1],layer='lines') as s:
 for f in s.filter(bbox=bbox):
  p=dict(f.properties);t=tags(p); g=shape(f.geometry).intersection(clip)
  if t.get('natural')=='coastline':coasts.append(g)
  w=widths_by_type.get(p.get('highway'),0)
  if not w or t.get('tunnel') in ('yes','building_passage') or t.get('bridge')=='yes':continue
  try:
   if float(t.get('lanes','0'))>0:w=max(3,min(18,float(t['lanes'])*3.1))
  except ValueError:pass
  for q in parts(project(g),'LineString'):
   if q.length>1:roads.append(q);widths.append(w)
land=project(max(polygonize(unary_union([clip.boundary]+coasts)),key=lambda g:g.area))
W=2048; H=round(W*(maxz-minz)/(maxx-minx)); mask=Image.new('L',(W,H)); d=ImageDraw.Draw(mask)
def pix(pt):return ((pt[0]-minx)/(maxx-minx)*(W-1),(pt[1]-minz)/(maxz-minz)*(H-1))
for q in parts(land,'Polygon'):
 d.polygon([pix(p) for p in q.exterior.coords],fill=255)
 for ring in q.interiors:d.polygon([pix(p) for p in ring.coords],fill=0)
a=np.asarray(mask)>0; dist=distance_transform_edt(~a,sampling=((maxz-minz)/(H-1),(maxx-minx)/(W-1)))
# R: land occupancy; G: distance to coastline up to 90 m, B reserved.
Image.fromarray(np.stack([a.astype('uint8')*255,np.minimum(dist/90*255,255).astype('uint8'),np.zeros_like(a,dtype='uint8')],axis=2),'RGB').save(out/'coast_distance.png')
rt=STRtree(roads); result={'crossings':[],'bus_stops':[],'benches':[],'bins':[]}; seen={k:[] for k in result}; ramp=Point(m['parking_ramp']['start']).buffer(48)
with fiona.open(sys.argv[1],layer='points') as s:
 for f in s.filter(bbox=bbox):
  p=dict(f.properties);t=tags(p);pt=project(shape(f.geometry)); kind={'crossing':'crossings','bus_stop':'bus_stops'}.get(p.get('highway')) or {'bench':'benches','waste_basket':'bins'}.get(t.get('amenity'))
  if not kind or not land.covers(pt) or ramp.covers(pt):continue
  if any(pt.distance(old)<(7 if kind=='crossings' else 2) for old in seen[kind]):continue
  qidx=int(rt.nearest(pt)); road=roads[qidx]; v=road.project(pt); c=road.interpolate(v); a0=road.interpolate(max(0,v-3)); b0=road.interpolate(min(road.length,v+3)); dx=b0.x-a0.x; dz=b0.y-a0.y
  if math.hypot(dx,dz)<0.1:continue
  if kind=='crossings':
   if pt.distance(c)>3.0 or widths[qidx]<4:continue
   pos=c
  else:
   pos=pt
   if kind=='bus_stops' and pt.distance(c)<widths[qidx]/2+0.8:
    L=math.hypot(dx,dz); nx,nz=dz/L,-dx/L; side=1 if (pt.x-c.x)*nx+(pt.y-c.y)*nz>=0 else -1; pos=Point(c.x+side*nx*(widths[qidx]/2+1),c.y+side*nz*(widths[qidx]/2+1))
   if not land.covers(pos):continue
  seen[kind].append(pt);result[kind].append([round(pos.x,3),round(pos.y,3),round(math.atan2(dx,dz),5),round(widths[qidx],2)])
(out/'street_details.json').write_text(json.dumps(result,separators=(',',':'))); print({k:len(v) for k,v in result.items()}, 'coast texture',W,H)
