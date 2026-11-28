import urllib.request, urllib.parse, pathlib, json, time, zipfile
root=pathlib.Path(__file__).resolve().parent
out=root/'data'; out.mkdir(exist_ok=True)
# Approximate rectangular study area, not the official municipal boundary.
bbox='35.65,-5.98,35.86,-5.65'
queries={'buildings':'nwr[building];nwr["building:part"];','roads':'nwr[highway];nwr[railway];nwr[route];','places':'nwr[name];nwr[amenity];nwr[shop];nwr[tourism];nwr[office];nwr[leisure];','land_water':'nwr[natural];nwr[landuse];nwr[waterway];nwr[water];','infrastructure':'nwr[man_made];nwr[barrier];nwr[power];nwr[parking];nwr[bridge];nwr[tunnel];nwr[historic];'}
servers=['https://overpass-api.de/api/interpreter','https://overpass.kumi.systems/api/interpreter']
failed=[]
for name,body in queries.items():
 p=out/(name+'.osm.json')
 if p.exists(): continue
 q=f'[out:json][timeout:180][bbox:{bbox}];({body});out body geom;'
 for server in servers:
  try:
   req=urllib.request.Request(server,data=urllib.parse.urlencode({'data':q}).encode(),headers={'User-Agent':'TangierGeoPack/1.0'})
   with urllib.request.urlopen(req,timeout=240) as r: data=json.load(r)
   if 'elements' not in data or 'remark' in data: raise ValueError(str(data.get('remark','Invalid data')))
   p.write_text(json.dumps(data,ensure_ascii=False),encoding='utf-8'); print(name,len(data['elements'])); break
  except Exception as e: print(server,e)
 else: failed.append(name)
 time.sleep(3)
if failed: print('Missing layers:',failed)
else: print('All OSM layers downloaded.')
with zipfile.ZipFile(root/'Tangier_OSM_Data.zip','w',zipfile.ZIP_DEFLATED) as z:
 for p in out.glob('*.json'): z.write(p,p.name)
 z.writestr('LICENSE.txt','Map data © OpenStreetMap contributors, ODbL 1.0 https://www.openstreetmap.org/copyright')
print('Archive created. Check missing layers above.')
