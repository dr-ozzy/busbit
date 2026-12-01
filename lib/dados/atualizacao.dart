import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uma versão publicada no GitHub.
class VersaoPublicada {
  const VersaoPublicada({required this.versao, required this.pagina, this.apk});

  /// Número da versão, sem o "v" ("1.2.0").
  final String versao;

  /// Página da versão no GitHub.
  final String pagina;

  /// Endereço direto do arquivo .apk (baixa no navegador).
  final String? apk;

  String get endereco => apk ?? pagina;
}

/// Procura versão nova do BusBit nas versões publicadas no GitHub.
///
/// Uma consulta por dia, no máximo, ao abrir o app (ou quando a pessoa pede em
/// Mais). Não envia nada além do pedido em si; o GitHub vê só o endereço de
/// internet do celular. O app não instala nada sozinho: o botão abre o arquivo
/// no navegador, e o Android pede a confirmação de sempre.
class Atualizacao extends ChangeNotifier {
  Atualizacao._();
  static final instancia = Atualizacao._();

  static const _endereco =
      'https://api.github.com/repos/dr-ozzy/busbit/releases/latest';
  static const _chaveUltima = 'atualizacao_ultima_consulta';
  static const _chaveDispensada = 'atualizacao_dispensada';
  static const _intervalo = Duration(hours: 20);

  String? instalada;
  VersaoPublicada? nova;
  String? _dispensada;

  /// Versão nova que ainda não foi dispensada pela pessoa.
  VersaoPublicada? get aviso =>
      nova != null && nova!.versao != _dispensada ? nova : null;

  Future<String> versaoInstalada() async =>
      instalada ??= (await PackageInfo.fromPlatform()).version;

  /// Consulta o GitHub. Sem [forcar], respeita o intervalo de um dia.
  /// Devolve a versão nova (ou null se esta já é a mais recente). Lança erro
  /// só quando [forcar] é verdadeiro e não houve resposta.
  Future<VersaoPublicada?> verificar({bool forcar = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _dispensada = prefs.getString(_chaveDispensada);
      final atual = await versaoInstalada();
      final ultima = DateTime.fromMillisecondsSinceEpoch(
        prefs.getInt(_chaveUltima) ?? 0,
      );
      if (!forcar && DateTime.now().difference(ultima) < _intervalo) {
        return nova;
      }
      final r = await http
          .get(
            Uri.parse(_endereco),
            headers: {
              'User-Agent': 'BusBit (app livre; Android)',
              'Accept': 'application/vnd.github+json',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        throw http.ClientException('HTTP ${r.statusCode}');
      }
      await prefs.setInt(_chaveUltima, DateTime.now().millisecondsSinceEpoch);
      final publicada = lerVersaoPublicada(
        jsonDecode(utf8.decode(r.bodyBytes)),
      );
      nova = publicada != null && versaoMaior(publicada.versao, atual)
          ? publicada
          : null;
      notifyListeners();
      return nova;
    } catch (e) {
      debugPrint('BusBit atualização: $e');
      if (forcar) rethrow;
      return nova;
    }
  }

  /// "Agora não": esconde o aviso desta versão (volta na próxima).
  Future<void> dispensar() async {
    final v = nova?.versao;
    if (v == null) return;
    _dispensada = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveDispensada, v);
  }
}

/// Lê a resposta de "releases/latest" do GitHub.
VersaoPublicada? lerVersaoPublicada(Object? j) {
  if (j is! Map) return null;
  final tag = j['tag_name'];
  final pagina = j['html_url'];
  if (tag is! String || pagina is! String || !_doGitHub(pagina)) return null;
  if (j['draft'] == true || j['prerelease'] == true) return null;
  String? apk;
  final arquivos = j['assets'];
  if (arquivos is List) {
    for (final a in arquivos) {
      if (a is Map &&
          a['name'] is String &&
          (a['name'] as String).endsWith('.apk') &&
          a['browser_download_url'] is String &&
          _doGitHub(a['browser_download_url'] as String)) {
        apk = a['browser_download_url'] as String;
        break;
      }
    }
  }
  return VersaoPublicada(
    versao: tag.replaceFirst(RegExp('^[vV]'), ''),
    pagina: pagina,
    apk: apk,
  );
}

/// Só abre endereços do repositório do BusBit no GitHub.
bool _doGitHub(String url) =>
    url.startsWith('https://github.com/dr-ozzy/busbit/');

/// Verdadeiro se a versão [a] é mais nova que [b] ("1.10.0" > "1.9.2").
bool versaoMaior(String a, String b) {
  List<int> partes(String v) => [
    for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = partes(a), y = partes(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}
