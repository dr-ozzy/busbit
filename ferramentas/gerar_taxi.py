"""Gera assets/dados/taxi.json: pontos de táxi (amenity=taxi) do OpenStreetMap
na região de Niterói e do Rio.

Fonte: © colaboradores do OpenStreetMap, licença ODbL. Lista feita por voluntários;
pode estar incompleta.

Uso: python -I gerar_taxi.py <resposta_overpass.json> <saida.json>
Consulta Overpass usada (servidor overpass-api.de):
  [out:json];(node["amenity"="taxi"](-23.10,-43.80,-22.74,-42.95);
  way["amenity"="taxi"](-23.10,-43.80,-22.74,-42.95););out center tags;
"""

import datetime
import json
import sys


def main(origem, destino):
    dados = json.load(open(origem, encoding="utf-8"))
    pontos = []
    for e in dados["elements"]:
        c = e.get("center", e)
        if "lat" not in c:
            continue
        t = e.get("tags", {})
        pontos.append([
            round(c["lat"], 6),
            round(c["lon"], 6),
            t.get("name") or t.get("operator") or "",
        ])
    saida = {
        "fonte": "© colaboradores do OpenStreetMap (ODbL)",
        "gerado_em": datetime.date.today().isoformat(),
        "pontos": pontos,
    }
    json.dump(saida, open(destino, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print(len(pontos), "pontos de táxi")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
