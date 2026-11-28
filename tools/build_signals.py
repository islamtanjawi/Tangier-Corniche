import json, math
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'assets/geography'
m=json.loads((root/'metadata.json').read_text()); paths=json.loads((root/'traffic_paths.json').read_text()); crossings=json.loads((root/'street_details.json').read_text())['crossings']
out=[]
for x,z,yaw,w in crossings:
    dx,dz=math.sin(yaw),math.cos(yaw)
    for i,p in enumerate(paths):
        p=p or m['traffic_routes'][i]
        for a,b in zip(p,p[1:]):
            vx,vz=b[0]-a[0],b[1]-a[1]; l=math.hypot(vx,vz)
            if l<1: continue
            t=((x-a[0])*vx+(z-a[1])*vz)/l**2
            if 0<=t<=1 and math.hypot(x-a[0]-t*vx,z-a[1]-t*vz)<2.5 and abs((vx*dx+vz*dz)/l)>.9 and w>=7:
                if all(math.hypot(x-q[0],z-q[1])>25 for q in out): out.append([x,z,yaw,w]);
                break
        else: continue
        break
(root/'traffic_signals.json').write_text(json.dumps(out,indent=2)); print(len(out),out)
