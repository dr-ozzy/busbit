import 'package:busbit/dados/atualizacao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compara versões', () {
    expect(versaoMaior('1.2.0', '1.1.0'), isTrue);
    expect(versaoMaior('1.10.0', '1.9.2'), isTrue);
    expect(versaoMaior('2.0', '1.9.9'), isTrue);
    expect(versaoMaior('1.1.0', '1.1.0'), isFalse);
    expect(versaoMaior('1.1.0', '1.1.0+2'), isFalse);
    expect(versaoMaior('1.0.9', '1.1.0'), isFalse);
  });

  test('lê a versão publicada e o arquivo .apk', () {
    final v = lerVersaoPublicada({
      'tag_name': 'v1.2.0',
      'html_url': 'https://github.com/dr-ozzy/busbit/releases/tag/v1.2.0',
      'assets': [
        {
          'name': 'busbit-1.2.0.apk',
          'browser_download_url': 'https://github.com/dr-ozzy/busbit/releases/download/v1.2.0/busbit-1.2.0.apk',
        },
      ],
    })!;
    expect(v.versao, '1.2.0');
    expect(v.endereco, endsWith('busbit-1.2.0.apk'));
  });

  test('sem .apk, abre a página da versão', () {
    final v = lerVersaoPublicada({
      'tag_name': 'v1.2.0',
      'html_url': 'https://github.com/dr-ozzy/busbit/releases/tag/v1.2.0',
      'assets': <Object>[],
    })!;
    expect(v.endereco, v.pagina);
  });

  test('ignora rascunho, pré-versão e endereço fora do repositório', () {
    const pagina = 'https://github.com/dr-ozzy/busbit/releases/tag/v9.0.0';
    expect(
      lerVersaoPublicada({'tag_name': 'v9', 'html_url': pagina, 'draft': true}),
      isNull,
    );
    expect(
      lerVersaoPublicada({
        'tag_name': 'v9',
        'html_url': pagina,
        'prerelease': true,
      }),
      isNull,
    );
    expect(
      lerVersaoPublicada({
        'tag_name': 'v9',
        'html_url': 'https://exemplo.com/busbit',
      }),
      isNull,
    );
    final v = lerVersaoPublicada({
      'tag_name': 'v9',
      'html_url': pagina,
      'assets': [
        {'name': 'x.apk', 'browser_download_url': 'https://exemplo.com/x.apk'},
      ],
    })!;
    expect(v.apk, isNull);
  });
}
