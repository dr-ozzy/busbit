import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Cena em pixel art 16 bits (marca dos apps do dono), desenhada por código:
/// céu conforme a hora, morros, baía com ondas, uma barca atravessando e um ônibus
/// passando na rua. Cada pixel de arte tem 3 pontos. Animação a 10 quadros por
/// segundo; fica parada quando o Android pede para remover animações.
class CenaPixel extends StatefulWidget {
  const CenaPixel({
    super.key,
    this.comRua = true,
    this.agora,
    this.margemTopo = 0,
  });

  /// Altura (em pontos) da barra de status do Android sobre a cena; o sol e a lua
  /// ficam abaixo dela.
  final double margemTopo;

  /// Sem rua (e sem ônibus), para a aba Barcas.
  final bool comRua;

  /// Hora fixa (para testes). Nula = relógio do aparelho.
  final DateTime? agora;

  @override
  State<CenaPixel> createState() => _CenaPixelState();
}

class _CenaPixelState extends State<CenaPixel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _relogio = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _relogio.stop();
    } else if (!_relogio.isAnimating) {
      _relogio.repeat();
    }
  }

  @override
  void dispose() {
    _relogio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _relogio,
        builder: (context, _) {
          // 10 quadros por segundo: arredonda o tempo para décimos.
          final segundos = (_relogio.value * 600).floor() / 10;
          return CustomPaint(
            painter: PintorCenaPixel(
              segundos: segundos,
              hora: widget.agora ?? DateTime.now(),
              comRua: widget.comRua,
              margemTopo: widget.margemTopo,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

/// Período do dia, para escolher as cores do céu.
enum Periodo { noite, amanhecer, dia, entardecer }

Periodo periodoDe(DateTime h) => switch (h.hour) {
  < 5 || >= 19 => Periodo.noite,
  < 7 => Periodo.amanhecer,
  < 17 => Periodo.dia,
  _ => Periodo.entardecer,
};

const _bayer = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

const _contorno = Color(0xFF263248);

const _ceus = {
  Periodo.noite: [
    Color(0xFF0B1630),
    Color(0xFF14254A),
    Color(0xFF1E3564),
    Color(0xFF2B4A80),
  ],
  Periodo.amanhecer: [
    Color(0xFF3A5BA8),
    Color(0xFF8C7BC0),
    Color(0xFFF0A07A),
    Color(0xFFFFD08A),
  ],
  Periodo.dia: [
    Color(0xFF245CC4),
    Color(0xFF3E80DC),
    Color(0xFF64A8EE),
    Color(0xFF96D0FA),
  ],
  Periodo.entardecer: [
    Color(0xFF2E3E8C),
    Color(0xFF8A4F9E),
    Color(0xFFE8705A),
    Color(0xFFFFB25C),
  ],
};

const _morroLonge = {
  Periodo.noite: Color(0xFF1C2E4E),
  Periodo.amanhecer: Color(0xFF6A6A9E),
  Periodo.dia: Color(0xFF5E9A82),
  Periodo.entardecer: Color(0xFF6A4A7E),
};
const _morroPerto = {
  Periodo.noite: Color(0xFF142238),
  Periodo.amanhecer: Color(0xFF4E5A7E),
  Periodo.dia: Color(0xFF3E7A52),
  Periodo.entardecer: Color(0xFF4E3A60),
};
const _agua = {
  Periodo.noite: [Color(0xFF0E2A4E), Color(0xFF16406E), Color(0xFF3A6EA8)],
  Periodo.amanhecer: [Color(0xFF2E5C9A), Color(0xFF4A7EBE), Color(0xFFFFD6A8)],
  Periodo.dia: [Color(0xFF1868A8), Color(0xFF2486C8), Color(0xFF96D8FA)],
  Periodo.entardecer: [Color(0xFF34407E), Color(0xFF5A5A9A), Color(0xFFFFB27A)],
};

/// Desenhos (sprites). "." é transparente.
const spriteOnibus = [
  '.KKKKKKKKKKKKKKKKKKKK.',
  'KWWWWWWWWWWWWWWWWWWWWK',
  'KWVVKVVKVVKVVKVVKVVVWK',
  'KWVVKVVKVVKVVKVVKVVVWK',
  'KWWWWWWWWWWWWWWWWWWWWK',
  'KBBBBBBBBBBBBBBBBBBBYK',
  'KWWWWWWWWWWWWWWWWWWWWK',
  '.KKTTTKKKKKKKKKKTTTKK.',
  '...TTT..........TTT...',
];

const spriteBarca = [
  '.......KKKKK........',
  '......KWWWWWK.......',
  '...KKKKWVWVWKKKKK...',
  '..KWWWWWWWWWWWWWWK..',
  '.KWVWVWVWVWVWVWVWWK.',
  'KBBBBBBBBBBBBBBBBBBK',
  '.KWWWWWWWWWWWWWWWWK.',
  '..KKKKKKKKKKKKKKKK..',
];

const _coresSprite = {
  'K': _contorno,
  'W': Color(0xFFF0F3F8),
  'V': Color(0xFF6EC4F0),
  'B': Color(0xFF1B5E8C),
  'Y': Color(0xFFFFD65A),
  'T': Color(0xFF1E2028),
};

class PintorCenaPixel extends CustomPainter {
  PintorCenaPixel({
    required this.segundos,
    required this.hora,
    required this.comRua,
    this.margemTopo = 0,
  });

  final double segundos;
  final DateTime hora;
  final bool comRua;

  /// Altura da barra de status sobre a cena (o sol e a lua ficam abaixo dela).
  final double margemTopo;

  static const px = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final largura = (size.width / px).ceil();
    final altura = (size.height / px).ceil();
    if (largura <= 0 || altura <= 0) return;
    // Nada é desenhado fora da área da cena (ônibus e barca entram pelas bordas).
    canvas.clipRect(Offset.zero & size);
    final periodo = periodoDe(hora);
    final tinta = Paint()..isAntiAlias = false;

    void ponto(int x, int y, Color c) {
      tinta.color = c;
      canvas.drawRect(Rect.fromLTWH(x * px, y * px, px, px), tinta);
    }

    void faixa(int x, int y, int w, Color c) {
      tinta.color = c;
      canvas.drawRect(Rect.fromLTWH(x * px, y * px, w * px, px), tinta);
    }

    // Divisão da altura: céu, morros, água, rua.
    final alturaRua = comRua ? math.max(6, (altura * 0.16).round()) : 0;
    final topoRua = altura - alturaRua;
    final alturaAgua = math.max(8, (altura * (comRua ? 0.24 : 0.34)).round());
    final topoAgua = topoRua - alturaAgua;

    // Céu: 4 faixas com pontilhado de Bayer nas transições.
    final ceu = _ceus[periodo]!;
    for (var y = 0; y < topoAgua; y++) {
      final pos = y / math.max(1, topoAgua - 1) * (ceu.length - 1);
      final i = pos.floor().clamp(0, ceu.length - 1);
      final prox = math.min(i + 1, ceu.length - 1);
      final frac = pos - i;
      if (frac * 16 <= 0.5 || i == prox) {
        faixa(0, y, largura, ceu[i]);
        continue;
      }
      for (var x = 0; x < largura; x++) {
        ponto(x, y, frac * 16 > _bayer[y % 4][x % 4] ? ceu[prox] : ceu[i]);
      }
    }

    // Estrelas piscando (noite) ou sol / lua, abaixo da barra de status.
    final topoAstro = (margemTopo / px).ceil() + 2;
    final aleatorio = math.Random(7);
    if (periodo == Periodo.noite) {
      for (var n = 0; n < largura ~/ 6; n++) {
        final x = aleatorio.nextInt(largura);
        final y = aleatorio.nextInt(math.max(1, topoAgua - 10));
        final fase = aleatorio.nextDouble() * 6;
        if (math.sin(segundos * 1.7 + fase) > -0.3) {
          ponto(x, y, const Color(0xFFFFF4C8));
        }
      }
      _disco(
        ponto,
        largura - 22,
        topoAstro + 4,
        4,
        const Color(0xFFF4F0DC),
        const Color(0xFFC8C4B0),
      );
    } else {
      final cor = periodo == Periodo.dia
          ? const Color(0xFFFFE066)
          : const Color(0xFFFFB04A);
      final y = periodo == Periodo.dia ? topoAstro + 5 : topoAgua - 12;
      _disco(ponto, largura - 20, y, 5, cor, const Color(0xFFFFF4B0));
    }

    // Nuvens andando devagar (de dia, amanhecer e entardecer).
    if (periodo != Periodo.noite) {
      for (var n = 0; n < 3; n++) {
        final x =
            ((n * largura / 3 + segundos * (0.8 + n * 0.3)) % (largura + 30)) -
            15;
        _nuvem(ponto, x.floor(), 5 + n * 5, periodo);
      }
    }

    // Morros (silhuetas genéricas da baía), atrás e na frente.
    for (var x = 0; x < largura; x++) {
      final longe =
          (topoAgua -
                  6 -
                  8 * (0.5 + 0.5 * math.sin(x * 0.045 + 1.3)) -
                  5 * (0.5 + 0.5 * math.sin(x * 0.11 + 0.4)))
              .round();
      for (var y = math.max(0, longe); y < topoAgua; y++) {
        ponto(x, y, _morroLonge[periodo]!);
      }
      final perto =
          (topoAgua -
                  2 -
                  6 * math.max(0, math.sin(x * 0.06 - 0.8)) -
                  3 * (0.5 + 0.5 * math.sin(x * 0.19)))
              .round();
      for (var y = math.max(0, perto); y < topoAgua; y++) {
        ponto(x, y, _morroPerto[periodo]!);
      }
    }

    // Água com ondas que andam.
    final agua = _agua[periodo]!;
    for (var y = topoAgua; y < topoRua; y++) {
      faixa(0, y, largura, y < topoAgua + 2 ? agua[1] : agua[0]);
    }
    final desloc = (segundos * 2).floor();
    for (var y = topoAgua + 2; y < topoRua - 1; y += 3) {
      for (var x = 0; x < largura; x++) {
        if ((x + desloc + y * 5) % 11 < 2) ponto(x, y, agua[2]);
      }
    }

    // Barca atravessando a baía (vai e volta), balançando.
    final largBarca = spriteBarca.first.length;
    final percurso = largura + largBarca;
    final t = (segundos * 3) % (2 * percurso);
    final indo = t < percurso;
    final xBarca = (indo ? t : 2 * percurso - t).floor() - largBarca;
    final balanco = (math.sin(segundos * 2.4) > 0.4) ? 1 : 0;
    _sprite(
      ponto,
      spriteBarca,
      xBarca,
      topoAgua + 1 + balanco,
      espelhar: !indo,
    );

    // Rua com faixas e o ônibus passando.
    if (comRua) {
      for (var y = topoRua; y < altura; y++) {
        faixa(0, y, largura, const Color(0xFF5C6270));
      }
      faixa(0, topoRua, largura, const Color(0xFF7A808E));
      final meio = topoRua + alturaRua ~/ 2 + 1;
      for (var x = 0; x < largura; x++) {
        if (x % 8 < 4) ponto(x, meio, const Color(0xFFE6E6DC));
      }
      final largOnibus = spriteOnibus.first.length;
      final xOnibus =
          ((segundos * 9) % (largura + largOnibus * 3)).floor() - largOnibus;
      final sacode = (segundos * 10).floor() % 4 == 0 ? 1 : 0;
      _sprite(
        ponto,
        spriteOnibus,
        xOnibus,
        topoRua - spriteOnibus.length + 3 - sacode,
      );
    }
  }

  void _disco(
    void Function(int, int, Color) ponto,
    int cx,
    int cy,
    int r,
    Color cor,
    Color brilho,
  ) {
    for (var y = -r; y <= r; y++) {
      for (var x = -r; x <= r; x++) {
        if (x * x + y * y <= r * r) {
          ponto(
            cx + x,
            cy + y,
            (x < 0 && y < 0 && x * x + y * y < r * r / 3) ? brilho : cor,
          );
        }
      }
    }
  }

  void _nuvem(void Function(int, int, Color) ponto, int x, int y, Periodo p) {
    final cor = p == Periodo.dia
        ? const Color(0xFFF4F7FC)
        : const Color(0xFFFFE2D0);
    final sombra = p == Periodo.dia
        ? const Color(0xFFC6D4E8)
        : const Color(0xFFE0A8A0);
    const forma = [
      '...WWWW.....',
      '.WWWWWWWWW..',
      'WWWWWWWWWWWW',
      '.SSSSSSSSSS.',
    ];
    for (var dy = 0; dy < forma.length; dy++) {
      for (var dx = 0; dx < forma[dy].length; dx++) {
        final c = forma[dy][dx];
        if (c == 'W') ponto(x + dx, y + dy, cor);
        if (c == 'S') ponto(x + dx, y + dy, sombra);
      }
    }
  }

  void _sprite(
    void Function(int, int, Color) ponto,
    List<String> desenho,
    int x,
    int y, {
    bool espelhar = false,
  }) {
    for (var dy = 0; dy < desenho.length; dy++) {
      final linha = desenho[dy];
      for (var dx = 0; dx < linha.length; dx++) {
        final c = linha[espelhar ? linha.length - 1 - dx : dx];
        final cor = _coresSprite[c];
        if (cor != null) ponto(x + dx, y + dy, cor);
      }
    }
  }

  @override
  bool shouldRepaint(PintorCenaPixel antigo) =>
      antigo.segundos != segundos ||
      antigo.comRua != comRua ||
      periodoDe(antigo.hora) != periodoDe(hora);
}
