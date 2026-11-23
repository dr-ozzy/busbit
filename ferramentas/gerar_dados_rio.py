"""Gera assets/dados/rio.dados (JSON compactado com gzip; a extensão própria evita que a compilação do Android descompacte o arquivo) a partir do GTFS da Prefeitura do Rio.

Fonte: https://dados.mobilidade.rio/gtfs/schedule (licença CC BY 4.0,
Secretaria Municipal de Transportes - SMTR).

Uso: python -I gerar_dados_rio.py <gtfs.zip> <saida.dados>

Para cada linha e sentido guarda: destino, traçado simplificado, paradas em
ordem e horários por tipo de dia (janelas "entre HH:MM e HH:MM, a cada N min").
"""

import collections
import csv
import datetime
import gzip
import io
import json
import sys
import zipfile

TOLERANCIA = 0.00008  # graus (~8 m) para simplificar o traçado
DIAS = {"U_REG": "util", "S_REG": "sabado", "D_REG": "domingo"}


def ler(z, nome):
    return csv.DictReader(io.TextIOWrapper(z.open(nome), "utf-8-sig"))


def simplificar(pontos, tol):
    """Douglas-Peucker iterativo."""
    if len(pontos) < 3:
        return pontos
    manter = [False] * len(pontos)
    manter[0] = manter[-1] = True
    pilha = [(0, len(pontos) - 1)]
    while pilha:
        a, b = pilha.pop()
        (y1, x1), (y2, x2) = pontos[a], pontos[b]
        dx, dy = x2 - x1, y2 - y1
        norma = (dx * dx + dy * dy) ** 0.5 or 1e-12
        maior, indice = 0.0, -1
        for i in range(a + 1, b):
            y, x = pontos[i]
            d = abs(dy * x - dx * y + x2 * y1 - y2 * x1) / norma
            if d > maior:
                maior, indice = d, i
        if maior > tol:
            manter[indice] = True
            pilha += [(a, indice), (indice, b)]
    return [p for p, m in zip(pontos, manter) if m]


def minutos(hhmmss):
    h, m, s = (int(x) for x in hhmmss.split(":"))
    return h * 60 + m + (1 if s >= 30 else 0)


def main(origem, destino):
    z = zipfile.ZipFile(origem)

    linhas = {r["route_id"]: r for r in ler(z, "routes.txt")}
    # Tarifas: preço por linha (fare_rules liga a linha à tarifa).
    tarifas = {r["fare_id"]: r for r in ler(z, "fare_attributes.txt")}
    tarifa_da_linha = {}
    for r in ler(z, "fare_rules.txt"):
        t = tarifas.get(r["fare_id"])
        if t and r.get("route_id"):
            integra = (t.get("transfers") or "0") not in ("", "0")
            duracao = t.get("transfer_duration") or ""
            tarifa_da_linha[r["route_id"]] = {
                "valor": float(t["price"]),
                "integracao_min": (int(duracao) // 60) if integra and duracao else None,
                "pagar_antes": t.get("payment_method") == "1",
            }
    viagens = {r["trip_id"]: r for r in ler(z, "trips.txt")}

    # Viagem representativa por (linha, sentido): o traçado mais usado.
    contagem = collections.Counter(
        (v["route_id"], v["direction_id"], v["shape_id"]) for v in viagens.values()
    )
    melhor_tracado = {}
    for (linha, sentido, tracado), n in contagem.items():
        atual = melhor_tracado.get((linha, sentido))
        if atual is None or n > atual[1]:
            melhor_tracado[(linha, sentido)] = (tracado, n)
    representante = {}
    for v in viagens.values():
        chave = (v["route_id"], v["direction_id"])
        if v["shape_id"] != melhor_tracado[chave][0]:
            continue
        atual = representante.get(chave)
        # Prefere viagem de dia útil.
        if atual is None or (v["service_id"] == "U_REG" and atual["service_id"] != "U_REG"):
            representante[chave] = v
    viagens_rep = {v["trip_id"]: chave for chave, v in representante.items()}
    tracados_rep = {v["shape_id"] for v in representante.values()}

    # Paradas em ordem, só das viagens representativas.
    sequencia = collections.defaultdict(list)
    for r in ler(z, "stop_times.txt"):
        if r["trip_id"] in viagens_rep:
            sequencia[r["trip_id"]].append((int(r["stop_sequence"]), r["stop_id"]))

    pontos = collections.defaultdict(list)
    for r in ler(z, "shapes.txt"):
        if r["shape_id"] in tracados_rep:
            pontos[r["shape_id"]].append(
                (int(r["shape_pt_sequence"]), float(r["shape_pt_lat"]), float(r["shape_pt_lon"]))
            )

    # Horários: janelas de frequência por (linha, sentido, dia).
    janelas = collections.defaultdict(list)
    for r in ler(z, "frequencies.txt"):
        v = viagens.get(r["trip_id"])
        if not v or v["service_id"] not in DIAS:
            continue
        janelas[(v["route_id"], v["direction_id"], DIAS[v["service_id"]])].append(
            (minutos(r["start_time"]), minutos(r["end_time"]), round(int(r["headway_secs"]) / 60))
        )

    def juntar(lista):
        lista = sorted(set(lista))
        saida = []
        for ini, fim, intervalo in lista:
            if fim - ini < 2:
                continue
            if saida and saida[-1][2] == intervalo and saida[-1][1] >= ini:
                saida[-1][1] = max(saida[-1][1], fim)
            else:
                saida.append([ini, fim, intervalo])
        return saida

    paradas_usadas = set()
    saida_linhas = []
    for linha_id, linha in linhas.items():
        sentidos = []
        for sentido in ("0", "1"):
            v = representante.get((linha_id, sentido))
            if not v:
                continue
            seq = [p for _, p in sorted(sequencia[v["trip_id"]])]
            paradas_usadas.update(seq)
            tracado = [(round(la, 5), round(lo, 5)) for _, la, lo in sorted(pontos[v["shape_id"]])]
            sentidos.append({
                "destino": v["trip_headsign"],
                "tracado": [list(p) for p in simplificar(tracado, TOLERANCIA)],
                "paradas": seq,
                "horarios": {
                    dia: juntar(janelas[(linha_id, sentido, dia)])
                    for dia in DIAS.values()
                    if janelas[(linha_id, sentido, dia)]
                },
            })
        if not sentidos:
            continue
        saida_linhas.append({
            "id": linha_id,
            "numero": linha["route_short_name"],
            "nome": linha["route_long_name"],
            "tipo": "brt" if linha["route_type"] == "702" else "onibus",
            "cor": linha["route_color"] or None,
            "tarifa": tarifa_da_linha.get(linha_id),
            "sentidos": sentidos,
        })

    paradas = {}
    for r in ler(z, "stops.txt"):
        if r["stop_id"] in paradas_usadas:
            paradas[r["stop_id"]] = [r["stop_name"], round(float(r["stop_lat"]), 6), round(float(r["stop_lon"]), 6)]

    info = next(iter(ler(z, "feed_info.txt")), {})
    dados = {
        "fonte": "Secretaria Municipal de Transportes do Rio (SMTR) - MOBILIDADE.RIO, CC BY 4.0",
        "gerado_em": datetime.date.today().isoformat(),
        "validade": [info.get("feed_start_date"), info.get("feed_end_date")],
        "linhas": sorted(saida_linhas, key=lambda l: (l["numero"].zfill(6), l["nome"])),
        "paradas": paradas,
    }
    texto = json.dumps(dados, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(destino, "wb", compresslevel=9) as f:
        f.write(texto)
    print(f"{len(saida_linhas)} linhas, {len(paradas)} paradas, "
          f"{len(texto) // 1024} KB sem compactar")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
