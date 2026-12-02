"""Gera `assets/dados/enderecos.dados` a partir dos arquivos oficiais do CNEFE 2022 (IBGE).

Baixa (se ainda nao estiverem em cache) os CSVs de Niteroi (3303302) e
Rio de Janeiro (3304557) do FTP do IBGE, agrupa por (cidade, bairro, logradouro),
converte para capitalizacao legivel em portugues e salva em formato compacto
gzip com extensao `.dados` (mesmo motivo de `pontos.dados`: o Android remove
`.gz` ao empacotar o APK).
"""

from __future__ import annotations

import collections
import csv
import gzip
import io
import os
import sys
import urllib.request
import zipfile

_BASE_FTP = (
    "https://ftp.ibge.gov.br/"
    "Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/"
    "Censo_Demografico_2022/Arquivos_CNEFE/CSV/Municipio/33_RJ/"
)

_MUNICIPIOS = [
    ("N", "3303302_NITEROI.zip", "cnefe_niteroi.zip"),
    ("R", "3304557_RIO_DE_JANEIRO.zip", "cnefe_rio.zip"),
]

_MINUSCULAS = {
    "a",
    "ao",
    "aos",
    "as",
    "com",
    "da",
    "das",
    "de",
    "do",
    "dos",
    "e",
    "em",
    "na",
    "nas",
    "no",
    "nos",
    "o",
    "os",
    "para",
    "por",
    "sem",
    "sob",
}

_ROMANOS = {
    "i",
    "ii",
    "iii",
    "iv",
    "v",
    "vi",
    "vii",
    "viii",
    "ix",
    "x",
    "xi",
    "xii",
    "xiii",
    "xiv",
    "xv",
    "xvi",
    "xvii",
    "xviii",
    "xix",
    "xx",
    "xxi",
}

# Acentos mais comuns que o CNEFE omite (o CSV oficial vem sem acentos).
_ACENTOS = {
    "acude": "Açude",
    "agua": "Água",
    "aguas": "Águas",
    "alcantara": "Alcântara",
    "alema": "Alemã",
    "alemao": "Alemão",
    "alvaro": "Álvaro",
    "america": "América",
    "americo": "Américo",
    "andaraí": "Andaraí",
    "andarai": "Andaraí",
    "angelica": "Angélica",
    "angelo": "Ângelo",
    "antonio": "Antônio",
    "arariboia": "Araribóia",
    "araujo": "Araújo",
    "arvore": "Árvore",
    "assuncao": "Assunção",
    "ataulfo": "Ataulfo",
    "atila": "Átila",
    "aurelio": "Aurélio",
    "aurora": "Aurora",
    "bacao": "Bação",
    "balao": "Balão",
    "barao": "Barão",
    "barbara": "Bárbara",
    "bebe": "Bebê",
    "belem": "Belém",
    "benedita": "Benedita",
    "benfica": "Benfica",
    "bento": "Bento",
    "bezerra": "Bezerra",
    "boavista": "Boavista",
    "botanico": "Botânico",
    "bras": "Brás",
    "brasilia": "Brasília",
    "cacador": "Caçador",
    "cachoeira": "Cachoeira",
    "caetano": "Caetano",
    "camara": "Câmara",
    "camboinhas": "Camboinhas",
    "candido": "Cândido",
    "capao": "Capão",
    "capitao": "Capitão",
    "carmo": "Carmo",
    "castelo": "Castelo",
    "ceara": "Ceará",
    "cesar": "César",
    "cesario": "Cesário",
    "chacara": "Chácara",
    "chagas": "Chagas",
    "charitas": "Charitas",
    "cidadania": "Cidadania",
    "clara": "Clara",
    "claudio": "Cláudio",
    "conceicao": "Conceição",
    "conego": "Cônego",
    "constanca": "Constança",
    "coracao": "Coração",
    "cristovao": "Cristóvão",
    "cruz": "Cruz",
    "dario": "Dário",
    "deodoro": "Deodoro",
    "desembargador": "Desembargador",
    "diario": "Diário",
    "diniz": "Diniz",
    "divisao": "Divisão",
    "domingues": "Domingues",
    "ducao": "Dução",
    "edgard": "Edgard",
    "eduardo": "Eduardo",
    "elias": "Elias",
    "elisio": "Elísio",
    "engenho": "Engenho",
    "epaminondas": "Epaminondas",
    "estacio": "Estácio",
    "estacao": "Estação",
    "estevao": "Estêvão",
    "eugenio": "Eugênio",
    "evaristo": "Evaristo",
    "expedicionario": "Expedicionário",
    "fabio": "Fábio",
    "fatima": "Fátima",
    "feliciano": "Feliciano",
    "felix": "Félix",
    "fernao": "Fernão",
    "flavio": "Flávio",
    "florianopolis": "Florianópolis",
    "fonseca": "Fonseca",
    "franca": "França",
    "francisco": "Francisco",
    "froes": "Fróes",
    "funchal": "Funchal",
    "galeria": "Galeria",
    "galvao": "Galvão",
    "gavea": "Gávea",
    "getulio": "Getúlio",
    "gloria": "Glória",
    "goncalo": "Gonçalo",
    "goncalves": "Gonçalves",
    "graca": "Graça",
    "gracas": "Graças",
    "gragoata": "Gragoatá",
    "grajau": "Grajaú",
    "guimaraes": "Guimarães",
    "gustavo": "Gustavo",
    "heitor": "Heitor",
    "helio": "Hélio",
    "henrique": "Henrique",
    "herculano": "Herculano",
    "heroi": "Herói",
    "herois": "Heróis",
    "higienopolis": "Higienópolis",
    "horto": "Horto",
    "humaita": "Humaitá",
    "icarai": "Icaraí",
    "igreja": "Igreja",
    "ilha": "Ilha",
    "inacio": "Inácio",
    "independencia": "Independência",
    "inga": "Ingá",
    "inhauma": "Inhaúma",
    "ipiranga": "Ipiranga",
    "iraja": "Irajá",
    "irmao": "Irmão",
    "irmaos": "Irmãos",
    "itaipu": "Itaipu",
    "itapuca": "Itapuca",
    "jacare": "Jacaré",
    "jacarepagua": "Jacarepaguá",
    "januario": "Januário",
    "jardim": "Jardim",
    "joao": "João",
    "joaquim": "Joaquim",
    "jorge": "Jorge",
    "jose": "José",
    "julio": "Júlio",
    "junho": "Junho",
    "jurujuba": "Jurujuba",
    "justica": "Justiça",
    "lagoa": "Lagoa",
    "laranjeiras": "Laranjeiras",
    "lazaro": "Lázaro",
    "leao": "Leão",
    "leblon": "Leblon",
    "leme": "Leme",
    "leoncio": "Leôncio",
    "libano": "Líbano",
    "liberdade": "Liberdade",
    "lins": "Lins",
    "lourenco": "Lourenço",
    "lucas": "Lucas",
    "lucio": "Lúcio",
    "luis": "Luís",
    "luiz": "Luiz",
    "maceio": "Maceió",
    "machado": "Machado",
    "madureira": "Madureira",
    "mae": "Mãe",
    "magalhaes": "Magalhães",
    "maio": "Maio",
    "maracana": "Maracanã",
    "marangá": "Marangá",
    "maranga": "Marangá",
    "marcio": "Márcio",
    "marco": "Março",
    "marcos": "Marcos",
    "marechal": "Marechal",
    "maria": "Maria",
    "marica": "Maricá",
    "mario": "Mário",
    "marques": "Marquês",
    "martim": "Martim",
    "martins": "Martins",
    "maua": "Mauá",
    "medeiros": "Medeiros",
    "meier": "Méier",
    "mendes": "Mendes",
    "mendonca": "Mendonça",
    "meriti": "Meriti",
    "miguel": "Miguel",
    "moncao": "Monção",
    "monteiro": "Monteiro",
    "moraes": "Moraes",
    "morais": "Morais",
    "moreira": "Moreira",
    "nacoes": "Nações",
    "natividade": "Natividade",
    "nazare": "Nazaré",
    "niteroi": "Niterói",
    "nossa": "Nossa",
    "nova": "Nova",
    "novembro": "Novembro",
    "nunes": "Nunes",
    "octavio": "Octávio",
    "olegario": "Olegário",
    "oliveira": "Oliveira",
    "osorio": "Osório",
    "otavio": "Otávio",
    "ouro": "Ouro",
    "pacheco": "Pacheco",
    "padrao": "Padrão",
    "paiva": "Paiva",
    "paqueta": "Paquetá",
    "paraiso": "Paraíso",
    "parana": "Paraná",
    "parque": "Parque",
    "passos": "Passos",
    "paulo": "Paulo",
    "pavuna": "Pavuna",
    "pecanha": "Peçanha",
    "pedro": "Pedro",
    "peixoto": "Peixoto",
    "penha": "Penha",
    "pereira": "Pereira",
    "petropolis": "Petrópolis",
    "piedade": "Piedade",
    "pinheiro": "Pinheiro",
    "piratininga": "Piratininga",
    "praca": "Praça",
    "prado": "Prado",
    "praia": "Praia",
    "presidente": "Presidente",
    "prof": "Prof.",
    "publica": "Pública",
    "publico": "Público",
    "quintino": "Quintino",
    "ramalho": "Ramalho",
    "ramos": "Ramos",
    "realengo": "Realengo",
    "recreio": "Recreio",
    "republica": "República",
    "riachuelo": "Riachuelo",
    "ribeiro": "Ribeiro",
    "rio": "Rio",
    "rocha": "Rocha",
    "rodrigues": "Rodrigues",
    "rogerio": "Rogério",
    "romao": "Romão",
    "rosa": "Rosa",
    "rosario": "Rosário",
    "sampaio": "Sampaio",
    "santa": "Santa",
    "santana": "Santana",
    "santo": "Santo",
    "santos": "Santos",
    "sao": "São",
    "saude": "Saúde",
    "sebastiao": "Sebastião",
    "senador": "Senador",
    "senhora": "Senhora",
    "sergio": "Sérgio",
    "serra": "Serra",
    "servidao": "Servidão",
    "silva": "Silva",
    "silveira": "Silveira",
    "simao": "Simão",
    "soares": "Soares",
    "sousa": "Sousa",
    "souza": "Souza",
    "tavares": "Tavares",
    "teixeira": "Teixeira",
    "tenente": "Tenente",
    "teofilo": "Teófilo",
    "teresa": "Teresa",
    "tereza": "Tereza",
    "tijuca": "Tijuca",
    "tiradentes": "Tiradentes",
    "tomas": "Tomás",
    "tome": "Tomé",
    "travessa": "Travessa",
    "tres": "Três",
    "tunel": "Túnel",
    "uniao": "União",
    "uruguai": "Uruguai",
    "valenca": "Valença",
    "vargas": "Vargas",
    "vasconcelos": "Vasconcelos",
    "vaz": "Vaz",
    "verissimo": "Veríssimo",
    "vicente": "Vicente",
    "vieira": "Vieira",
    "vigario": "Vigário",
    "vila": "Vila",
    "virginia": "Virgínia",
    "vitoria": "Vitória",
    "xavier": "Xavier",
    "ze": "Zé",
}


def formatar_pt(texto: str) -> str:
    """Converte texto em CAIXA ALTA do CNEFE para forma legivel em portugues."""
    palavras = texto.split()
    saida: list[str] = []
    for idx, raw in enumerate(palavras):
        low = raw.lower()
        if idx > 0 and low in _MINUSCULAS:
            saida.append(low)
        elif low in _ROMANOS and (idx > 0 or len(low) > 1):
            saida.append(low.upper())
        elif low in _ACENTOS:
            saida.append(_ACENTOS[low])
        elif "'" in low:
            partes = low.split("'")
            saida.append("'".join(p.capitalize() if len(p) > 1 else p for p in partes))
        else:
            saida.append(low.capitalize())
    return " ".join(saida)


def garantir_zip(cache_dir: str, nome_ftp: str, nome_local: str) -> str:
    """Garante que o zip do IBGE exista em `cache_dir`, baixando se necessario."""
    os.makedirs(cache_dir, exist_ok=True)
    destino = os.path.join(cache_dir, nome_local)
    if os.path.exists(destino) and os.path.getsize(destino) > 0:
        return destino
    url = _BASE_FTP + nome_ftp
    print(f"Baixando {url} ...")
    urllib.request.urlretrieve(url, destino)
    return destino


def processar_municipio(
    zip_path: str, codigo_cidade: str
) -> list[tuple[str, str, str, str, int, int, list[tuple[int, int, int]]]]:
    """Extrai ruas deduplicadas com numeros de porta e CEP predominante."""
    # chave = (logradouro, bairro) -> dict num_int: (lat_1e5, lon_1e5)
    ruas_nums: dict[tuple[str, str], dict[int, tuple[int, int]]] = (
        collections.defaultdict(dict)
    )
    ruas_sem_num: dict[tuple[str, str], tuple[int, int]] = {}
    ceps: dict[tuple[str, str], collections.Counter[str]] = (
        collections.defaultdict(collections.Counter)
    )

    with zipfile.ZipFile(zip_path) as zf:
        csv_name = zf.namelist()[0]
        with zf.open(csv_name) as f:
            reader = csv.DictReader(
                io.TextIOWrapper(f, encoding="utf-8-sig"), delimiter=";"
            )
            for row in reader:
                lat_s = row.get("LATITUDE", "").strip()
                lon_s = row.get("LONGITUDE", "").strip()
                if not lat_s or not lon_s:
                    continue
                tp = row.get("NOM_TIPO_SEGLOGR", "").strip()
                tit = row.get("NOM_TITULO_SEGLOGR", "").strip()
                nm = row.get("NOM_SEGLOGR", "").strip()
                logr = " ".join(p for p in (tp, tit, nm) if p)
                if not logr:
                    continue
                bai = row.get("DSC_LOCALIDADE", "").strip()
                key = (logr, bai)
                cep = row.get("CEP", "").strip()
                if len(cep) == 8 and cep.isdigit():
                    ceps[key][cep] += 1
                lat = int(round(float(lat_s) * 1e5))
                lon = int(round(float(lon_s) * 1e5))
                num_s = row.get("NUM_ENDERECO", "").strip()
                if num_s.isdigit():
                    num = int(num_s)
                    if num > 0:
                        if num not in ruas_nums[key]:
                            ruas_nums[key][num] = (lat, lon)
                    else:
                        ruas_sem_num.setdefault(key, (lat, lon))
                else:
                    ruas_sem_num.setdefault(key, (lat, lon))

    todas_chaves = set(ruas_nums.keys()) | set(ruas_sem_num.keys())
    saida = []
    for key in sorted(todas_chaves):
        logr, bai = key
        nums_dict = ruas_nums.get(key)
        if nums_dict:
            itens = sorted(nums_dict.items())
            lat0, lon0 = itens[len(itens) // 2][1]
            pts = [(n, la - lat0, lo - lon0) for n, (la, lo) in itens]
        else:
            lat0, lon0 = ruas_sem_num[key]
            pts = []
        cep_top = ceps[key].most_common(1)[0][0] if ceps[key] else ""
        saida.append(
            (
                codigo_cidade,
                formatar_pt(bai),
                formatar_pt(logr),
                cep_top,
                lat0,
                lon0,
                pts,
            )
        )
    return saida


def main() -> None:
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    workspace_raiz = os.path.dirname(os.path.dirname(os.path.dirname(raiz)))
    cache_dir = (
        sys.argv[1]
        if len(sys.argv) > 1
        else os.path.join(workspace_raiz, "tmp", "cnefe")
    )
    saida_path = (
        sys.argv[2]
        if len(sys.argv) > 2
        else os.path.join(raiz, "assets", "dados", "enderecos.dados")
    )

    registros = []
    for cod, nome_ftp, nome_local in _MUNICIPIOS:
        zip_path = garantir_zip(cache_dir, nome_ftp, nome_local)
        m_regs = processar_municipio(zip_path, cod)
        total_nums = sum(len(r[6]) for r in m_regs)
        print(f"Cidade {cod}: {len(m_regs)} ruas, {total_nums} numeros")
        registros.extend(m_regs)

    linhas = []
    for cod, bai, rua, cep, lat0, lon0, pts in registros:
        pts_txt = ";".join(f"{n}:{dla},{dlo}" for n, dla, dlo in pts)
        linhas.append(f"{cod}\t{bai}\t{rua}\t{cep}\t{lat0},{lon0}\t{pts_txt}")

    bruto = "\n".join(linhas).encode("utf-8")
    compactado = gzip.compress(bruto, compresslevel=9, mtime=0)
    os.makedirs(os.path.dirname(saida_path), exist_ok=True)
    with open(saida_path, "wb") as out:
        out.write(compactado)

    print(
        f"Gerado {saida_path}: {len(registros)} ruas, "
        f"{len(bruto) / (1024 * 1024):.2f} MB bruto -> "
        f"{len(compactado) / (1024 * 1024):.2f} MB gzip"
    )


if __name__ == "__main__":
    main()
