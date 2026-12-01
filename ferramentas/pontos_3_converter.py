import json, gzip, sys, collections
els=json.load(open('osm.json',encoding='utf8'))['elements']
lim=json.load(open('limites.json',encoding='utf8'))['elements']
def poligono(rel):
    segs=[]
    for m in rel.get('members',[]):
        g=m.get('geometry')
        if m.get('type')=='way' and g:
            for a,b in zip(g,g[1:]): segs.append((a['lon'],a['lat'],b['lon'],b['lat']))
    if not segs: return None
    xs=[s[0] for s in segs]+[s[2] for s in segs]; ys=[s[1] for s in segs]+[s[3] for s in segs]
    return (min(xs),min(ys),max(xs),max(ys),segs)
def dentro(p,x,y):
    x0,y0,x1,y1,segs=p
    if not(x0<=x<=x1 and y0<=y<=y1): return False
    c=False
    for ax,ay,bx,by in segs:
        if (ay>y)!=(by>y) and x < (bx-ax)*(y-ay)/(by-ay)+ax: c=not c
    return c
cidades={e['tags']['name']:poligono(e) for e in lim if e['tags'].get('admin_level')=='8' and e['tags']['name'] in('Niterói','Rio de Janeiro')}
bairros=[(e['tags']['name'],poligono(e)) for e in lim if e['tags'].get('admin_level')=='10']
bairros=[b for b in bairros if b[1]]
TIPO=[('amenity','hospital','Hospital'),('amenity','clinic','Clínica'),('amenity','university','Universidade'),('amenity','college','Faculdade'),('amenity','school','Escola'),
('amenity','bus_station','Terminal de ônibus'),('amenity','ferry_terminal','Cais / barcas'),('amenity','townhall','Prefeitura / órgão público'),('amenity','courthouse','Fórum / tribunal'),
('amenity','police','Polícia'),('amenity','fire_station','Bombeiros'),('amenity','library','Biblioteca'),('amenity','theatre','Teatro'),('amenity','cinema','Cinema'),('amenity','arts_centre','Centro cultural'),
('amenity','community_centre','Centro comunitário'),('amenity','social_facility','Assistência social'),('amenity','marketplace','Mercado'),('amenity','post_office','Correios'),
('amenity','public_building','Prédio público'),('amenity','conference_centre','Centro de convenções'),('amenity','exhibition_centre','Centro de exposições'),('amenity','events_venue','Casa de eventos'),
('office','government','Órgão público'),('office','ngo','ONG'),('office','association','Associação'),('office','research','Instituto de pesquisa'),('office','educational_institution','Instituição de ensino'),('office','diplomatic','Consulado'),
('tourism','museum','Museu'),('tourism','attraction','Ponto turístico'),('tourism','viewpoint','Mirante'),('tourism','gallery','Galeria'),('tourism','zoo','Zoológico'),('tourism','aquarium','Aquário'),('tourism','theme_park','Parque de diversões'),
('leisure','park','Parque / praça'),('leisure','stadium','Estádio'),('leisure','sports_centre','Centro esportivo'),('leisure','nature_reserve','Reserva natural'),('leisure','garden','Jardim'),('leisure','marina','Marina'),
('shop','mall','Shopping'),('railway','station','Estação'),('railway','halt','Estação'),('public_transport','station','Estação'),
('place','square','Praça'),('place','neighbourhood','Bairro'),('place','suburb','Bairro'),('place','quarter','Bairro'),('place','island','Ilha'),
('highway','pedestrian','Calçadão / praça'),('natural','beach','Praia'),('natural','peak','Morro'),('natural','bay','Enseada'),('aeroway','aerodrome','Aeroporto'),('healthcare',None,'Saúde'),('historic',None,'Monumento histórico'),('government',None,'Órgão público')]
def tipo(t):
    for k,v,n in TIPO:
        if k in t and (v is None or t[k]==v): return n
saida=[];vistos=set();cont=collections.Counter()
for e in els:
    t=e['tags'];c=e.get('center',e);x,y=c.get('lon'),c.get('lat')
    if x is None: continue
    cid=next((n for n,p in cidades.items() if p and dentro(p,x,y)),None)
    if not cid: continue
    nome=' '.join(t['name'].split())
    tp=tipo(t)
    if not tp: continue
    bai=t.get('addr:suburb') or next((n for n,p in bairros if dentro(p,x,y)),'')
    if bai==nome: bai=''
    ap=[t[k] for k in ('alt_name','short_name','official_name','old_name','loc_name') if t.get(k) and t[k]!=nome]
    chave=(nome.lower(),cid,round(x,3),round(y,3))
    if chave in vistos: continue
    vistos.add(chave);cont[tp]+=1
    l='\t'.join([nome.replace('\t',' '),tp,bai,cid,f'{y:.6f}',f'{x:.6f}','|'.join(a.replace('|',' ').replace('\t',' ') for a in ap)])
    saida.append(l)
saida.sort()
dados='\n'.join(saida).encode('utf8')
open(sys.argv[1],'wb').write(gzip.compress(dados,9,mtime=0))
print(len(saida),'pontos',len(dados),'bytes ->',len(gzip.compress(dados,9)));print(cont.most_common(12))
for l in saida:
    if 'Roberto Silveira' in l or 'Goulart' in l or 'Novo Rio' in l: print(l)
