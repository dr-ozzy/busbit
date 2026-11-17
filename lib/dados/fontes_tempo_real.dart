import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import 'gtfs_rt.dart';
import 'veiculo.dart';

const _agente = 'BusBit/0.1 (app livre; Android)';

/// Estado de uma fonte de dados, para a tela avisar quando algo falha.
enum EstadoFonte { conectando, ok, falha }

/// Ônibus de Niterói em tempo real (fluxo SSE do Gêmeo Digital de Niterói).
/// Cada evento `bus-update` traz a lista completa dos ônibus.
class FonteNiteroi {
  FonteNiteroi({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  static final _endereco = Uri.parse(
    'https://gemeo.niteroi.rj.gov.br/api/realtime/stream',
  );

  final http.Client _cliente;
  final _veiculos = StreamController<List<Veiculo>>.broadcast();
  final _estado = StreamController<EstadoFonte>.broadcast();
  StreamSubscription<String>? _assinatura;
  Timer? _religar;
  bool _parado = false;

  Stream<List<Veiculo>> get veiculos => _veiculos.stream;
  Stream<EstadoFonte> get estado => _estado.stream;

  void iniciar() {
    _parado = false;
    _conectar();
  }

  Future<void> _conectar() async {
    _estado.add(EstadoFonte.conectando);
    try {
      final pedido = http.Request('GET', _endereco)
        ..headers['Accept'] = 'text/event-stream'
        ..headers['User-Agent'] = _agente;
      final resposta = await _cliente.send(pedido);
      if (resposta.statusCode != 200) {
        throw http.ClientException('HTTP ${resposta.statusCode}');
      }
      String? evento;
      final dados = StringBuffer();
      _assinatura = resposta.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (linha) {
              if (linha.isEmpty) {
                if (evento == 'bus-update' && dados.isNotEmpty) {
                  _processar(dados.toString());
                }
                evento = null;
                dados.clear();
              } else if (linha.startsWith('event:')) {
                evento = linha.substring(6).trim();
              } else if (linha.startsWith('data:')) {
                dados.write(linha.substring(5).trimLeft());
              }
            },
            onError: (_) => _agendarReconexao(),
            onDone: _agendarReconexao,
            cancelOnError: true,
          );
    } catch (_) {
      _agendarReconexao();
    }
  }

  void _processar(String texto) {
    try {
      final json = jsonDecode(texto);
      final lista =
          (json is Map ? json['features'] : null) as List? ?? const [];
      final veiculos = <Veiculo>[];
      for (final item in lista) {
        if (item is Map<String, dynamic>) {
          final v = Veiculo.doGemeo(item);
          if (v != null) veiculos.add(v);
        }
      }
      _veiculos.add(veiculos);
      _estado.add(EstadoFonte.ok);
    } on FormatException {
      _estado.add(EstadoFonte.falha);
    }
  }

  void _agendarReconexao() {
    if (_parado) return;
    _estado.add(EstadoFonte.falha);
    _religar?.cancel();
    _religar = Timer(const Duration(seconds: 5), _conectar);
  }

  void parar() {
    _parado = true;
    _religar?.cancel();
    _assinatura?.cancel();
  }

  void fechar() {
    parar();
    _cliente.close();
    _veiculos.close();
    _estado.close();
  }
}

/// BRT do Rio em tempo real (GPS do MOBILIDADE.RIO), consultado a cada 20 s.
class FonteBrtRio {
  FonteBrtRio({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  static final _endereco = Uri.parse('https://dados.mobilidade.rio/gps/brt');

  final http.Client _cliente;
  final _veiculos = StreamController<List<Veiculo>>.broadcast();
  final _estado = StreamController<EstadoFonte>.broadcast();
  Timer? _relogio;

  Stream<List<Veiculo>> get veiculos => _veiculos.stream;
  Stream<EstadoFonte> get estado => _estado.stream;

  void iniciar() {
    _consultar();
    _relogio?.cancel();
    _relogio = Timer.periodic(const Duration(seconds: 20), (_) => _consultar());
  }

  Future<void> _consultar() async {
    try {
      final r = await _cliente.get(_endereco, headers: {'User-Agent': _agente});
      if (r.statusCode != 200) {
        throw http.ClientException('HTTP ${r.statusCode}');
      }
      // O servidor às vezes devolve o corpo compactado (gzip) sem avisar no
      // cabeçalho. Os bytes 1F 8B no início identificam esse caso.
      var bytes = r.bodyBytes;
      if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
        bytes = Uint8List.fromList(gzip.decode(bytes));
      }
      final json = jsonDecode(utf8.decode(bytes));
      final lista =
          (json is Map ? json['veiculos'] : null) as List? ?? const [];
      final veiculos = <Veiculo>[];
      for (final item in lista) {
        if (item is Map<String, dynamic>) {
          final v = Veiculo.doBrtRio(item);
          if (v != null) veiculos.add(v);
        }
      }
      _veiculos.add(veiculos);
      _estado.add(EstadoFonte.ok);
    } catch (e) {
      debugPrint('BusBit BRT Rio: $e');
      _estado.add(EstadoFonte.falha);
    }
  }

  void parar() => _relogio?.cancel();

  void fechar() {
    parar();
    _cliente.close();
    _veiculos.close();
    _estado.close();
  }
}

/// Ônibus comuns e BRT do Rio pelo GTFS-Realtime do MOBILIDADE.RIO,
/// consultado a cada 30 s. Traz a rota de cada veículo.
class FonteRioGtfsRt {
  FonteRioGtfsRt({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  static final _endereco = Uri.parse(
    'https://dados.mobilidade.rio/gtfs/realtime',
  );

  final http.Client _cliente;
  final _posicoes = StreamController<List<PosicaoGtfsRt>>.broadcast();
  final _estado = StreamController<EstadoFonte>.broadcast();
  Timer? _relogio;

  Stream<List<PosicaoGtfsRt>> get posicoes => _posicoes.stream;
  Stream<EstadoFonte> get estado => _estado.stream;

  void iniciar() {
    _consultar();
    _relogio?.cancel();
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) => _consultar());
  }

  Future<void> _consultar() async {
    try {
      final r = await _cliente.get(_endereco, headers: {'User-Agent': _agente});
      if (r.statusCode != 200) {
        throw http.ClientException('HTTP ${r.statusCode}');
      }
      var bytes = r.bodyBytes;
      if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
        bytes = Uint8List.fromList(gzip.decode(bytes));
      }
      _posicoes.add(lerPosicoesGtfsRt(bytes));
      _estado.add(EstadoFonte.ok);
    } catch (e) {
      debugPrint('BusBit GTFS-RT Rio: $e');
      _estado.add(EstadoFonte.falha);
    }
  }

  void parar() => _relogio?.cancel();
}
