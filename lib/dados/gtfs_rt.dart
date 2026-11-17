import 'dart:typed_data';

/// Posição de um veículo lida de um arquivo GTFS-Realtime.
class PosicaoGtfsRt {
  const PosicaoGtfsRt({
    required this.veiculoId,
    required this.rotaId,
    required this.viagemId,
    required this.latitude,
    required this.longitude,
    this.direcao,
    this.horario,
  });

  final String veiculoId;
  final String rotaId;
  final String viagemId;
  final double latitude;
  final double longitude;
  final double? direcao;

  /// Segundos desde 1970 (UTC).
  final int? horario;
}

/// Leitor mínimo de GTFS-Realtime (formato protobuf), só com os campos de
/// posição de veículo. Escrito à mão para não depender de mais bibliotecas.
///
/// Estrutura usada (números dos campos da especificação GTFS-Realtime):
/// FeedMessage.entity(2) > FeedEntity.vehicle(4) > VehiclePosition:
/// trip(1){trip_id 1, route_id 5}, position(2){latitude 1, longitude 2,
/// bearing 3}, timestamp(5), vehicle(8){id 1}.
List<PosicaoGtfsRt> lerPosicoesGtfsRt(Uint8List bytes) {
  final saida = <PosicaoGtfsRt>[];
  for (final entidade in _campos(bytes).where((c) => c.numero == 2)) {
    final veiculo = _primeiro(_campos(entidade.bytes!), 4);
    if (veiculo == null) continue;
    final campos = _campos(veiculo);
    final viagem = _primeiro(campos, 1);
    final posicao = _primeiro(campos, 2);
    if (posicao == null) continue;
    final p = _campos(posicao);
    final lat = _float(p, 1), lon = _float(p, 2);
    if (lat == null || lon == null) continue;
    final t = viagem == null ? const <_Campo>[] : _campos(viagem);
    final identificacao = _primeiro(campos, 8);
    saida.add(
      PosicaoGtfsRt(
        viagemId: _texto(t, 1) ?? '',
        rotaId: _texto(t, 5) ?? '',
        veiculoId: identificacao == null
            ? '${lat}_$lon'
            : (_texto(_campos(identificacao), 1) ?? '${lat}_$lon'),
        latitude: lat,
        longitude: lon,
        direcao: _float(p, 3),
        horario: campos.where((c) => c.numero == 5).firstOrNull?.valor,
      ),
    );
  }
  return saida;
}

class _Campo {
  const _Campo(this.numero, {this.valor, this.bytes, this.float});
  final int numero;
  final int? valor;
  final Uint8List? bytes;
  final double? float;
}

Uint8List? _primeiro(List<_Campo> campos, int numero) => campos
    .where((c) => c.numero == numero && c.bytes != null)
    .firstOrNull
    ?.bytes;

String? _texto(List<_Campo> campos, int numero) {
  final b = _primeiro(campos, numero);
  return b == null ? null : String.fromCharCodes(b);
}

double? _float(List<_Campo> campos, int numero) => campos
    .where((c) => c.numero == numero && c.float != null)
    .firstOrNull
    ?.float;

List<_Campo> _campos(Uint8List b) {
  final saida = <_Campo>[];
  final dados = ByteData.sublistView(b);
  var i = 0;
  (int, int) varint(int i) {
    var resultado = 0, deslocamento = 0;
    while (i < b.length) {
      final c = b[i++];
      resultado |= (c & 0x7f) << deslocamento;
      if (c < 0x80) break;
      deslocamento += 7;
    }
    return (resultado, i);
  }

  while (i < b.length) {
    final (chave, j) = varint(i);
    i = j;
    final numero = chave >> 3, tipo = chave & 7;
    switch (tipo) {
      case 0:
        final (v, k) = varint(i);
        i = k;
        saida.add(_Campo(numero, valor: v));
      case 1:
        if (i + 8 > b.length) return saida;
        saida.add(_Campo(numero, float: dados.getFloat64(i, Endian.little)));
        i += 8;
      case 2:
        final (tamanho, k) = varint(i);
        i = k;
        if (i + tamanho > b.length) return saida;
        saida.add(
          _Campo(numero, bytes: Uint8List.sublistView(b, i, i + tamanho)),
        );
        i += tamanho;
      case 5:
        if (i + 4 > b.length) return saida;
        saida.add(_Campo(numero, float: dados.getFloat32(i, Endian.little)));
        i += 4;
      default:
        return saida; // tipo desconhecido: para de ler esta mensagem
    }
  }
  return saida;
}
