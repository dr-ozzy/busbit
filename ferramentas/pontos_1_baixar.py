import json, time, urllib.request, urllib.parse, sys
UA={'User-Agent':'BusBit/1.0 (app livre; Android)'}
SERV=['https://overpass-api.de/api/interpreter','https://overpass.kumi.systems/api/interpreter','https://maps.mail.ru/osm/tools/overpass/api/interpreter']
BB='(-23.09,-43.80,-22.74,-42.95)'
F=['amenity~"^(hospital|clinic|university|college|school|bus_station|ferry_terminal|townhall|courthouse|police|fire_station|library|theatre|cinema|arts_centre|community_centre|social_facility|marketplace|post_office|public_building|conference_centre|exhibition_centre|events_venue)$"',
   'office~"^(government|ngo|association|research|educational_institution|diplomatic)$"',
   'tourism~"^(museum|attraction|viewpoint|gallery|zoo|aquarium|theme_park)$"',
   'leisure~"^(park|stadium|sports_centre|nature_reserve|garden|marina|beach_resort)$"',
   'shop="mall"','railway~"^(station|halt)$"','public_transport="station"','place~"^(square|neighbourhood|suburb|quarter|island)$"',
   'highway="pedestrian"','natural~"^(beach|peak|bay)$"','historic','aeroway="aerodrome"','healthcare','government']
q='[out:json][timeout:180];('+''.join(f'nwr["name"][{f}]{BB};' for f in F)+');out center tags;'
for s in SERV*2:
    try:
        r=urllib.request.urlopen(urllib.request.Request(s,data=urllib.parse.urlencode({'data':q}).encode(),headers=UA),timeout=240).read()
        d=json.loads(r); open(sys.argv[1],'w',encoding='utf8').write(json.dumps(d,ensure_ascii=False)); print('ok',s,len(d['elements'])); break
    except Exception as e: print('falhou',s,e); time.sleep(10)
