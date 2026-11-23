"""Gera o ícone do BusBit em pixel art 16 bits (marca dos apps do dono).

Grade de 27 x 27 pixels de arte para o ícone adaptável de 108 dp: cada pixel de arte
vira 4 px no mdpi, 6 no hdpi, 8 no xhdpi, 12 no xxhdpi e 16 no xxxhdpi (sempre inteiro,
sem borrar). Camadas:
- fundo: céu em degradê pontilhado (matriz de Bayer), rua e água da baía com ondas;
- frente: ônibus visto de frente, com contorno escuro (dentro da área segura);
- mono: silhueta do ônibus (ícones temáticos do Android 13+).
Também gera os ícones antigos (ic_launcher e ic_launcher_round) e uma prévia 512 px.

Uso: python -I ferramentas/gerar_icone.py android/app/src/main/res icone/icone_512.png
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

RES = Path(sys.argv[1])
PREVIA = Path(sys.argv[2])
G = 27

# Paleta (16 bits: poucas cores, contorno escuro).
K = (38, 50, 72)        # contorno
W = (240, 243, 248)     # carroceria
S = (176, 190, 210)     # sombra da carroceria
B = (27, 94, 140)       # faixa azul (cor do app)
V = (110, 196, 240)     # vidro
H = (214, 240, 255)     # brilho do vidro
Y = (255, 214, 90)      # farol
L = (255, 176, 48)      # letreiro
D = (78, 88, 110)       # para-choque
T = (30, 32, 40)        # pneu

CEU = [(36, 92, 196), (62, 128, 220), (100, 168, 238), (150, 208, 250)]
RUA = (92, 98, 112)
FAIXA = (230, 230, 220)
AGUA = (24, 104, 168)
AGUA_ESCURA = (16, 78, 132)
ESPUMA = (150, 216, 250)

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

# Ônibus (11 x 13), colunas 8 a 18, linhas 7 a 19 (cabe com folga na máscara redonda).
ONIBUS = [
    "..KKKKKKK..",
    ".KWWWWWWWK.",
    "KWKLLLLLKWK",
    "KWKKKKKKKWK",
    "KWKHVVVVKWK",
    "KWKVVVVVKWK",
    "KWKKKKKKKWK",
    "KBBBBBBBBBK",
    "KYYWWWWWYYK",
    "KSSSSSSSSSK",
    "KDDDDDDDDDK",
    ".KTK...KTK.",
    ".KKK...KKK.",
]
CORES = {"K": K, "W": W, "S": S, "B": B, "V": V, "H": H, "Y": Y, "L": L, "D": D, "T": T}
COL0, LIN0 = 8, 7


def grade_fundo():
    g = [[None] * G for _ in range(G)]
    for y in range(G):
        for x in range(G):
            if y <= 19:
                # Céu: 4 faixas; na transição, pontilhado de Bayer.
                pos = y / 19 * (len(CEU) - 1)
                i = int(pos)
                frac = pos - i
                proxima = min(i + 1, len(CEU) - 1)
                g[y][x] = CEU[proxima] if frac * 16 > BAYER[y % 4][x % 4] else CEU[i]
            elif y <= 22:
                g[y][x] = RUA
                if y == 21 and x % 4 in (0, 1):
                    g[y][x] = FAIXA
            else:
                g[y][x] = AGUA_ESCURA if (y == 26) else AGUA
                if (y == 23 and x % 6 in (1, 2)) or (y == 25 and x % 6 in (4, 5)):
                    g[y][x] = ESPUMA
    return g


def grade_onibus(cor=None):
    g = [[None] * G for _ in range(G)]
    for dy, linha in enumerate(ONIBUS):
        for dx, c in enumerate(linha):
            if c != ".":
                g[LIN0 + dy][COL0 + dx] = cor or CORES[c]
    return g


def pintar(grade, px):
    img = Image.new("RGBA", (G * px, G * px), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for y in range(G):
        for x in range(G):
            c = grade[y][x]
            if c is not None:
                d.rectangle([x * px, y * px, (x + 1) * px - 1, (y + 1) * px - 1], fill=c + (255,))
    return img


def juntas(px):
    base = pintar(grade_fundo(), px)
    base.alpha_composite(pintar(grade_onibus(), px))
    return base


def mascara(img, redonda):
    n = img.size[0]
    m = Image.new("L", (n, n), 0)
    dm = ImageDraw.Draw(m)
    if redonda:
        dm.ellipse([0, 0, n - 1, n - 1], fill=255)
    else:
        dm.rounded_rectangle([0, 0, n - 1, n - 1], radius=int(n * 0.18), fill=255)
    saida = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    saida.paste(img, (0, 0), m)
    return saida


densidades = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
for nome, f in densidades.items():
    pasta = RES / f"mipmap-{nome}"
    pasta.mkdir(parents=True, exist_ok=True)
    px = int(4 * f)  # 108 dp / 27 = 4 dp por pixel de arte
    pintar(grade_fundo(), px).save(pasta / "ic_launcher_fundo.png")
    pintar(grade_onibus(), px).save(pasta / "ic_launcher_frente.png")
    pintar(grade_onibus((255, 255, 255)), px).save(pasta / "ic_launcher_mono.png")
    # Ícones antigos (48 dp): área central de 72 dp do ícone adaptável (18 x 18 pixels
    # de arte), como o Android faz, redimensionada sem borrar.
    lado = int(48 * f)
    completo = juntas(px)
    corte = completo.crop((int(4.5 * px), int(4.5 * px), int(22.5 * px), int(22.5 * px)))
    corte = corte.resize((lado, lado), Image.NEAREST)
    mascara(corte, False).save(pasta / "ic_launcher.png")
    mascara(corte, True).save(pasta / "ic_launcher_round.png")
    # Remove as camadas do desenho liso anterior, se existirem.
    for antigo in ("ic_launcher_foreground.png", "ic_launcher_monochrome.png"):
        (pasta / antigo).unlink(missing_ok=True)

xml = RES / "mipmap-anydpi-v26"
xml.mkdir(parents=True, exist_ok=True)
conteudo = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_fundo"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_frente"/>\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_mono"/>\n'
    '</adaptive-icon>\n'
)
(xml / "ic_launcher.xml").write_text(conteudo, encoding="utf-8")
(xml / "ic_launcher_round.xml").write_text(conteudo, encoding="utf-8")

PREVIA.parent.mkdir(parents=True, exist_ok=True)
mascara(juntas(19).resize((512, 512), Image.NEAREST), False).save(PREVIA)
print("ícone gerado")
