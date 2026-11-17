import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'fontes_tempo_real.dart';
import 'gtfs_rt.dart';
import 'linha.dart';
import 'repositorio_linhas.dart';
import 'veiculo.dart';

/// Reúne os ônibus em tempo real de todas as fontes. Uma única instância é
/// usada pelo mapa e pelas telas de linha, para não baixar os dados duas vezes.
class TempoReal extends ChangeNotifier {
  TempoReal._() {
    _niteroi.veiculos.listen((v) => _atualizar(() => niteroi = v));
    _niteroi.estado.listen((e) => _atualizar(() => estadoNiteroi = e));
    _brt.veiculos.listen((v) => _atualizar(() => brtRio = v));
    _brt.estado.listen((e) => _atualizar(() => estadoBrt = e));
    _gtfsRt.posicoes.listen(_converterRio);
    _gtfsRt.estado.listen((e) => _atualizar(() => estadoOnibusRio = e));
    RepositorioLinhas.instancia.linhas().then((linhas) {
      _linhasRio = {
        for (final l in linhas)
          if (l.cidade == Cidade.rio) l.id: l,
      };
      if (_ultimasPosicoesRio != null) _converterRio(_ultimasPosicoesRio!);
    });
  }

  static final instancia = TempoReal._();

  final _niteroi = FonteNiteroi();
  final _brt = FonteBrtRio();
  final _gtfsRt = FonteRioGtfsRt();
  Map<String, Linha> _linhasRio = const {};
  List<PosicaoGtfsRt>? _ultimasPosicoesRio;
  bool _ativo = false;

  List<Veiculo> niteroi = const [];
  List<Veiculo> brtRio = const [];
  List<Veiculo> onibusRio = const [];
  EstadoFonte estadoNiteroi = EstadoFonte.conectando;
  EstadoFonte estadoBrt = EstadoFonte.conectando;
  EstadoFonte estadoOnibusRio = EstadoFonte.conectando;

  void iniciar() {
    if (_ativo) return;
    _ativo = true;
    _niteroi.iniciar();
    _brt.iniciar();
    _gtfsRt.iniciar();
  }

  void parar() {
    _ativo = false;
    _niteroi.parar();
    _brt.parar();
    _gtfsRt.parar();
  }

  /// Ônibus que pertencem à linha (qualquer sentido).
  List<Veiculo> daLinha(Linha linha) => switch (linha.cidade) {
    Cidade.niteroi => [
      for (final v in niteroi)
        if (v.linhaId == linha.id) v,
    ],
    Cidade.rio when linha.tipo == TipoLinha.brt => [
      for (final v in brtRio)
        if (v.linha == linha.numero) v,
    ],
    Cidade.rio => [
      for (final v in onibusRio)
        if (v.linhaId == linha.id) v,
    ],
  };

  void _converterRio(List<PosicaoGtfsRt> posicoes) {
    _ultimasPosicoesRio = posicoes;
    final agora = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final veiculos = <Veiculo>[];
    for (final p in posicoes) {
      final linha = _linhasRio['rio-${p.rotaId}'];
      // O BRT já vem da fonte própria, com mais veículos.
      if (linha == null || linha.tipo == TipoLinha.brt) continue;
      if (p.horario != null && (agora - p.horario!).abs() > 600) continue;
      veiculos.add(
        Veiculo(
          id: 'rio-${p.veiculoId}',
          linha: linha.numero,
          nomeLinha: linha.nome,
          posicao: LatLng(p.latitude, p.longitude),
          fonte: FonteVeiculo.rioOnibus,
          direcao: p.direcao,
          linhaId: linha.id,
        ),
      );
    }
    _atualizar(() => onibusRio = veiculos);
  }

  void _atualizar(VoidCallback mudanca) {
    mudanca();
    notifyListeners();
  }
}
