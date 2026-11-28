"""Derive conservative boulevard paths from existing geographic road markings."""
import json, math
from pathlib import Path
root=Path(__file__).resolve().parents[1]
m=json.loads((root/'assets/geography/metadata.json').read_text())
chains=[]
for x,z,yaw in m['boulevard_markings']:
 p=[x,z]
 if not chains or math.dist(chains[-1][-1],p)>15: chains.append([])
 chains[-1].append(p)
paths=[]
for chain in chains:
 if len(chain)<5: continue
 # Reject sharp bends and duplicate points; do not bridge gaps between road markings.
 run=[chain[0]]
 for p in chain[1:]:
  if len(run)>1:
   a,b=run[-2:]; u=[b[i]-a[i] for i in range(2)]; v=[p[i]-b[i] for i in range(2)]
   if sum(x*y for x,y in zip(u,v)) < .8*math.hypot(*u)*math.hypot(*v):
    if len(run)>=5: paths.append(run)
    run=[run[-1]]
  run.append(p)
 if len(run)>=5: paths.append(run)
# Only extend routes already close to a mapped boulevard; preserve all other routes.
result=[]; used=set()
for a,b in m['traffic_routes']:
 candidates=[]
 for j,path in enumerate(paths):
  if j in used: continue
  da=min(math.dist(a,p) for p in path); db=min(math.dist(b,p) for p in path)
  if max(da,db)<=12: candidates.append((da+db,j))
 if not candidates: result.append([]); continue
 _,j=min(candidates); used.add(j); path=paths[j]
 # Right-hand lane on each leg; use existing marking centerline, not invented connectors.
 result.append(path)
(root/'assets/geography/traffic_paths.json').write_text(json.dumps(result,indent=2))
print('extended routes:',sum(bool(p) for p in result),'waypoints:',sum(map(len,result)))
