# BusBit

App de transporte público para Niterói e Rio de Janeiro, para Android, com dados **abertos e oficiais**.

- Para onde você quer ir: viagem de ônibus ou de barca, com caminhada, espera e preço.
- Linhas, paradas e horários; ônibus e BRT em tempo real no mapa.
- Barcas (Arariboia, Charitas, Praça XV, Paquetá e Cocotá), NitBike e pontos de táxi.
- Aviso de ônibus chegando e de "desça no próximo ponto".
- Arte em pixel art 16 bits.
- **Sem anúncios e sem rastreadores.** Favoritos e lugares ficam no aparelho.

## Fontes dos dados

O app cita a fonte de cada informação (tela Mais > Sobre):

- Niterói: Gêmeo Digital e SIG da Prefeitura de Niterói (ônibus em tempo real, linhas e paradas, NitBike).
- Rio: MOBILIDADE.RIO / SMTR (GTFS, GTFS-RT e GPS do BRT), CC BY 4.0.
- Barcas: horários do Consórcio Barcas Rio.
- MetrôRio (linhas 1, 2 e 4) e VLT Carioca (linhas 1, 2, 3 e 4): estações pelo OpenStreetMap e horários/tarifas dos operadores.
- Mapa, lugares conhecidos e pontos de táxi: © colaboradores do OpenStreetMap (ODbL).
- Endereços offline (ruas, bairros, CEPs e números de porta de Niterói e Rio): IBGE — CNEFE (Censo Demográfico 2022), em `assets/dados/enderecos.dados` (`ferramentas/gerar_enderecos_cnefe.py`).
- Busca complementar de endereços e comércios pela internet: Nominatim e Photon (komoot), ambos com dados do OpenStreetMap.

A busca de lugares (terminais, órgãos públicos, hospitais, praças) funciona sem internet, com uma lista tirada do OpenStreetMap (`assets/dados/pontos.dados`, gerada pelos scripts `ferramentas/pontos_*.py`) e completada à mão com nomes populares (`assets/dados/pontos_extra.tsv`).

## Instalar

Baixe o arquivo `.apk` da [versão mais recente](https://github.com/dr-ozzy/busbit/releases/latest) (para celulares de 64 bits, quase todos desde 2017)
e abra no celular.

## Compilar

Flutter (canal stable): `flutter build apk --release`.

## Licença

Software livre, sob a [GNU GPL versão 3 ou posterior](LICENSE).
