import json, time, urllib.request, urllib.parse, sys
UA={'User-Agent':'BusBit/1.0 (app livre; Android)'}
q='[out:json][timeout:180];rel["boundary"="administrative"]["admin_level"~"^(8|9|10)$"](-23.09,-43.80,-22.74,-42.95);out geom;'
for s in ['https://overpass-api.de/api/interpreter','https://overpass.kumi.systems/api/interpreter']*2:
    try:
        d=json.loads(urllib.request.urlopen(urllib.request.Request(s,data=urllib.parse.urlencode({'data':q}).encode(),headers=UA),timeout=240).read())
        json.dump(d,open('limites.json','w',encoding='utf8'),ensure_ascii=False); print('ok',len(d['elements'])); break
    except Exception as e: print('falhou',e); time.sleep(10)
