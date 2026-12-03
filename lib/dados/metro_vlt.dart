import 'package:latlong2/latlong.dart';

import 'linha.dart';

/// Linhas, estações e intervalos públicos do MetrôRio e do VLT Carioca.
///
/// Não há GTFS oficial aberto desses modais; posições das estações vêm do
/// OpenStreetMap e horários/tarifas vêm dos sites oficiais (metrorio.com.br e
/// vltrio.com.br), conferidos em 03/12/2026. Feriados podem seguir grade
/// especial.
const fonteMetro = 'MetrôRio (metrorio.com.br) · estações © OpenStreetMap';
const fonteVlt = 'VLT Carioca (vltrio.com.br) · paradas © OpenStreetMap';

const tarifaMetro = Tarifa(
  valor: 7.90,
  fonte: 'MetrôRio (metrorio.com.br)',
  observacao: 'Tarifa básica (Tarifa Social R\$ 5,00 no Bilhete Único Intermunicipal)',
);

const tarifaVlt = Tarifa(
  valor: 5.00,
  fonte: 'VLT Carioca (vltrio.com.br)',
  observacao: 'Integração com Bilhete Único Carioca/Intermunicipal',
);

const _horariosMetro = {
  TipoDia.util: [Janela(300, 1440, 6)],
  TipoDia.sabado: [Janela(300, 1440, 7)],
  TipoDia.domingo: [Janela(420, 1380, 9)],
};

const _horariosVlt = {
  TipoDia.util: [Janela(300, 1380, 8)],
  TipoDia.sabado: [Janela(300, 1380, 9)],
  TipoDia.domingo: [Janela(300, 1380, 10)],
};

// ------------------------------------------------------------ Estações Metrô

const _mUruguai = Parada(
  id: 'metro-uruguai',
  nome: 'Metrô Uruguai / Tijuca',
  posicao: LatLng(-22.930942, -43.238251),
);
const _mSaensPena = Parada(
  id: 'metro-saens-pena',
  nome: 'Metrô Saens Peña / Tijuca',
  posicao: LatLng(-22.924168, -43.232574),
);
const _mSaoFranciscoTijuca = Parada(
  id: 'metro-sfx-tijuca',
  nome: 'Metrô São Francisco Xavier / Tijuca',
  posicao: LatLng(-22.920576, -43.223672),
);
const _mAfonsoPena = Parada(
  id: 'metro-afonso-pena',
  nome: 'Metrô Afonso Pena / Tijuca',
  posicao: LatLng(-22.918448, -43.217745),
);
const _mEstacio = Parada(
  id: 'metro-estacio',
  nome: 'Metrô Estácio',
  posicao: LatLng(-22.913537, -43.206571),
);
const _mPracaOnze = Parada(
  id: 'metro-praca-onze',
  nome: 'Metrô Praça Onze',
  posicao: LatLng(-22.909917, -43.200283),
);
const _mCentral = Parada(
  id: 'metro-central',
  nome: 'Metrô Central do Brasil',
  posicao: LatLng(-22.904611, -43.191057),
);
const _mPresidenteVargas = Parada(
  id: 'metro-pres-vargas',
  nome: 'Metrô Saara / Presidente Vargas',
  posicao: LatLng(-22.903286, -43.186205),
);
const _mUruguaiana = Parada(
  id: 'metro-uruguaiana',
  nome: 'Metrô Uruguaiana',
  posicao: LatLng(-22.902893, -43.181799),
);
const _mCarioca = Parada(
  id: 'metro-carioca',
  nome: 'Metrô Carioca / Centro',
  posicao: LatLng(-22.907567, -43.178045),
);
const _mCinelandia = Parada(
  id: 'metro-cinelandia',
  nome: 'Metrô Cinelândia / Centro',
  posicao: LatLng(-22.910897, -43.175680),
);
const _mGloria = Parada(
  id: 'metro-gloria',
  nome: 'Metrô Glória',
  posicao: LatLng(-22.920635, -43.176622),
);
const _mCatete = Parada(
  id: 'metro-catete',
  nome: 'Metrô Catete',
  posicao: LatLng(-22.925955, -43.176550),
);
const _mLargoMachado = Parada(
  id: 'metro-largo-machado',
  nome: 'Metrô Largo do Machado',
  posicao: LatLng(-22.931135, -43.177677),
);
const _mFlamengo = Parada(
  id: 'metro-flamengo',
  nome: 'Metrô Flamengo',
  posicao: LatLng(-22.937180, -43.178539),
);
const _mBotafogo = Parada(
  id: 'metro-botafogo',
  nome: 'Metrô Botafogo',
  posicao: LatLng(-22.950365, -43.184201),
);
const _mArcoverde = Parada(
  id: 'metro-arcoverde',
  nome: 'Metrô Cardeal Arcoverde / Copacabana',
  posicao: LatLng(-22.963825, -43.181372),
);
const _mSiqueiraCampos = Parada(
  id: 'metro-siqueira-campos',
  nome: 'Metrô Siqueira Campos / Copacabana',
  posicao: LatLng(-22.967307, -43.187337),
);
const _mCantagalo = Parada(
  id: 'metro-cantagalo',
  nome: 'Metrô Cantagalo / Copacabana',
  posicao: LatLng(-22.975488, -43.194457),
);
const _mGeneralOsorio = Parada(
  id: 'metro-general-osorio',
  nome: 'Metrô General Osório / Ipanema',
  posicao: LatLng(-22.982116, -43.196436),
);
const _mPavuna = Parada(
  id: 'metro-pavuna',
  nome: 'Metrô Pavuna',
  posicao: LatLng(-22.806318, -43.365475),
);
const _mRubensPaiva = Parada(
  id: 'metro-rubens-paiva',
  nome: 'Metrô Engenheiro Rubens Paiva',
  posicao: LatLng(-22.816296, -43.358482),
);
const _mAcari = Parada(
  id: 'metro-acari',
  nome: 'Metrô Acari / Fazenda Botafogo',
  posicao: LatLng(-22.824997, -43.349302),
);
const _mCoelhoNeto = Parada(
  id: 'metro-coelho-neto',
  nome: 'Metrô Coelho Neto',
  posicao: LatLng(-22.831874, -43.342919),
);
const _mColegio = Parada(
  id: 'metro-colegio',
  nome: 'Metrô Colégio',
  posicao: LatLng(-22.842660, -43.334546),
);
const _mIraja = Parada(
  id: 'metro-iraja',
  nome: 'Metrô Irajá',
  posicao: LatLng(-22.848023, -43.323265),
);
const _mVicenteCarvalho = Parada(
  id: 'metro-vicente-carvalho',
  nome: 'Metrô Vicente de Carvalho',
  posicao: LatLng(-22.854041, -43.313154),
);
const _mThomazCoelho = Parada(
  id: 'metro-thomaz-coelho',
  nome: 'Metrô Thomáz Coelho',
  posicao: LatLng(-22.862600, -43.306794),
);
const _mEngenhoRainha = Parada(
  id: 'metro-engenho-rainha',
  nome: 'Metrô Engenho da Rainha',
  posicao: LatLng(-22.867924, -43.297376),
);
const _mInhauma = Parada(
  id: 'metro-inhauma',
  nome: 'Metrô Inhaúma',
  posicao: LatLng(-22.874568, -43.283456),
);
const _mDelCastilho = Parada(
  id: 'metro-del-castilho',
  nome: 'Metrô Del Castilho',
  posicao: LatLng(-22.879276, -43.271927),
);
const _mMariaGraca = Parada(
  id: 'metro-maria-graca',
  nome: 'Metrô Maria da Graça',
  posicao: LatLng(-22.881494, -43.260188),
);
const _mTriagem = Parada(
  id: 'metro-triagem',
  nome: 'Metrô Triagem',
  posicao: LatLng(-22.896717, -43.244097),
);
const _mMaracana = Parada(
  id: 'metro-maracana',
  nome: 'Metrô Maracanã (UERJ)',
  posicao: LatLng(-22.909716, -43.233890),
);
const _mSaoCristovao = Parada(
  id: 'metro-sao-cristovao',
  nome: 'Metrô São Cristóvão',
  posicao: LatLng(-22.909533, -43.222822),
);
const _mCidadeNova = Parada(
  id: 'metro-cidade-nova',
  nome: 'Metrô Cidade Nova',
  posicao: LatLng(-22.908746, -43.206298),
);
const _mNossaSenhoraPaz = Parada(
  id: 'metro-nossa-senhora-paz',
  nome: 'Metrô Nossa Senhora da Paz / Ipanema',
  posicao: LatLng(-22.983721, -43.206023),
);
const _mJardimAlah = Parada(
  id: 'metro-jardim-alah',
  nome: 'Metrô Jardim de Alah / Leblon',
  posicao: LatLng(-22.983735, -43.216266),
);
const _mAnteroQuental = Parada(
  id: 'metro-antero-quental',
  nome: 'Metrô Antero de Quental / Leblon',
  posicao: LatLng(-22.984543, -43.223627),
);
const _mSaoConrado = Parada(
  id: 'metro-sao-conrado',
  nome: 'Metrô São Conrado',
  posicao: LatLng(-22.991230, -43.255027),
);
const _mJardimOceanico = Parada(
  id: 'metro-jardim-oceanico',
  nome: 'Metrô Jardim Oceânico / Barra',
  posicao: LatLng(-23.006834, -43.310962),
);

// ------------------------------------------------------------ Paradas VLT

const _vSantosDumont = Parada(
  id: 'vlt-santos-dumont',
  nome: 'VLT Santos Dumont',
  posicao: LatLng(-22.912297, -43.167685),
);
const _vAntonioCarlos = Parada(
  id: 'vlt-antonio-carlos',
  nome: 'VLT Antônio Carlos / MAM',
  posicao: LatLng(-22.911340, -43.172194),
);
const _vCinelandia = Parada(
  id: 'vlt-cinelandia',
  nome: 'VLT Cinelândia',
  posicao: LatLng(-22.910759, -43.175448),
);
const _vCarioca = Parada(
  id: 'vlt-carioca',
  nome: 'VLT Carioca',
  posicao: LatLng(-22.907565, -43.176683),
);
const _vSeteSetembro = Parada(
  id: 'vlt-sete-setembro',
  nome: 'VLT Sete de Setembro',
  posicao: LatLng(-22.905318, -43.177530),
);
const _vCandelaria = Parada(
  id: 'vlt-candelaria',
  nome: 'VLT Candelária',
  posicao: LatLng(-22.901722, -43.178876),
);
const _vSaoBento = Parada(
  id: 'vlt-sao-bento',
  nome: 'VLT São Bento',
  posicao: LatLng(-22.898999, -43.179903),
);
const _vMuseus = Parada(
  id: 'vlt-museus',
  nome: 'VLT Parada dos Museus',
  posicao: LatLng(-22.895979, -43.182016),
);
const _vNavios = Parada(
  id: 'vlt-navios',
  nome: 'VLT Parada dos Navios / Valongo',
  posicao: LatLng(-22.894167, -43.187258),
);
const _vAquaRio = Parada(
  id: 'vlt-aquario',
  nome: 'VLT Utopia AquaRio',
  posicao: LatLng(-22.893120, -43.190311),
);
const _vCidadeSamba = Parada(
  id: 'vlt-cidade-samba',
  nome: 'VLT Cidade do Samba / Tia Ciata',
  posicao: LatLng(-22.894139, -43.196898),
);
const _vSantoCristo = Parada(
  id: 'vlt-santo-cristo',
  nome: 'VLT Santo Cristo',
  posicao: LatLng(-22.895338, -43.200381),
);
const _vCordeiroGraca = Parada(
  id: 'vlt-cordeiro-graca',
  nome: 'VLT Cordeiro da Graça',
  posicao: LatLng(-22.897112, -43.204291),
);
const _vHarmonia = Parada(
  id: 'vlt-harmonia',
  nome: 'VLT Harmonia',
  posicao: LatLng(-22.895698, -43.191338),
);
const _vProvidencia = Parada(
  id: 'vlt-providencia',
  nome: 'VLT Providência',
  posicao: LatLng(-22.897497, -43.196678),
);
const _vGamboa = Parada(
  id: 'vlt-gamboa',
  nome: 'VLT Gamboa',
  posicao: LatLng(-22.897947, -43.199408),
);
const _vPereiraReis = Parada(
  id: 'vlt-pereira-reis',
  nome: 'VLT Pereira Reis',
  posicao: LatLng(-22.896672, -43.201806),
);
const _vEquador = Parada(
  id: 'vlt-equador',
  nome: 'VLT Equador',
  posicao: LatLng(-22.897912, -43.204825),
);
const _vRodoviaria = Parada(
  id: 'vlt-rodoviaria',
  nome: 'VLT Rodoviária',
  posicao: LatLng(-22.898753, -43.207540),
);
const _vGentileza = Parada(
  id: 'vlt-gentileza',
  nome: 'VLT Terminal Gentileza',
  posicao: LatLng(-22.898949, -43.211221),
);
const _vPracaXV = Parada(
  id: 'vlt-praca-xv',
  nome: 'VLT Praça XV',
  posicao: LatLng(-22.902140, -43.173097),
);
const _vColombo = Parada(
  id: 'vlt-colombo',
  nome: 'VLT Colombo',
  posicao: LatLng(-22.905183, -43.178063),
);
const _vTiradentes = Parada(
  id: 'vlt-tiradentes',
  nome: 'VLT Tiradentes',
  posicao: LatLng(-22.906583, -43.182900),
);
const _vSaara = Parada(
  id: 'vlt-saara',
  nome: 'VLT Saara',
  posicao: LatLng(-22.905858, -43.187435),
);
const _vCristianoOttoni = Parada(
  id: 'vlt-cristiano-ottoni',
  nome: 'VLT Cristiano Ottoni / Pequena África',
  posicao: LatLng(-22.903083, -43.190756),
);
const _vCentral = Parada(
  id: 'vlt-central',
  nome: 'VLT Central',
  posicao: LatLng(-22.902896, -43.192935),
);
const _vVilaOlimpica = Parada(
  id: 'vlt-vila-olimpica',
  nome: 'VLT Vila Olímpica',
  posicao: LatLng(-22.899050, -43.199679),
);
const _vPraiaFormosa = Parada(
  id: 'vlt-praia-formosa',
  nome: 'VLT Praia Formosa',
  posicao: LatLng(-22.903454, -43.208221),
);
const _vSantaRita = Parada(
  id: 'vlt-santa-rita',
  nome: 'VLT Santa Rita / Pretos Novos',
  posicao: LatLng(-22.900643, -43.181678),
);
const _vCamerino = Parada(
  id: 'vlt-camerino',
  nome: 'VLT Camerino / Rosas Negras',
  posicao: LatLng(-22.902278, -43.185518),
);

Linha _linhaBidirecional({
  required String id,
  required String numero,
  required String nome,
  required TipoLinha tipo,
  required int cor,
  required String fonte,
  required Tarifa tarifa,
  required Map<TipoDia, List<Janela>> horarios,
  required List<Parada> ida,
  required String destinoIda,
  required String destinoVolta,
}) {
  final volta = ida.reversed.toList();
  return Linha(
    id: id,
    numero: numero,
    nome: nome,
    cidade: Cidade.rio,
    tipo: tipo,
    cor: cor,
    fonte: fonte,
    tarifa: tarifa,
    sentidos: [
      Sentido(
        destino: destinoIda,
        tracado: [for (final p in ida) p.posicao],
        paradas: ida,
        horarios: horarios,
      ),
      Sentido(
        destino: destinoVolta,
        tracado: [for (final p in volta) p.posicao],
        paradas: volta,
        horarios: horarios,
      ),
    ],
  );
}

List<Linha> linhasMetroEVlt() => [
  _linhaBidirecional(
    id: 'rio-metro-1',
    numero: 'M1',
    nome: 'Metrô L1 · Uruguai – General Osório',
    tipo: TipoLinha.metro,
    cor: 0xFFF57C00,
    fonte: fonteMetro,
    tarifa: tarifaMetro,
    horarios: _horariosMetro,
    destinoIda: 'General Osório / Ipanema',
    destinoVolta: 'Uruguai / Tijuca',
    ida: const [
      _mUruguai,
      _mSaensPena,
      _mSaoFranciscoTijuca,
      _mAfonsoPena,
      _mEstacio,
      _mPracaOnze,
      _mCentral,
      _mPresidenteVargas,
      _mUruguaiana,
      _mCarioca,
      _mCinelandia,
      _mGloria,
      _mCatete,
      _mLargoMachado,
      _mFlamengo,
      _mBotafogo,
      _mArcoverde,
      _mSiqueiraCampos,
      _mCantagalo,
      _mGeneralOsorio,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-metro-2',
    numero: 'M2',
    nome: 'Metrô L2 · Pavuna – Botafogo',
    tipo: TipoLinha.metro,
    cor: 0xFF2E7D32,
    fonte: fonteMetro,
    tarifa: tarifaMetro,
    horarios: _horariosMetro,
    destinoIda: 'Botafogo',
    destinoVolta: 'Pavuna',
    ida: const [
      _mPavuna,
      _mRubensPaiva,
      _mAcari,
      _mCoelhoNeto,
      _mColegio,
      _mIraja,
      _mVicenteCarvalho,
      _mThomazCoelho,
      _mEngenhoRainha,
      _mInhauma,
      _mDelCastilho,
      _mMariaGraca,
      _mTriagem,
      _mMaracana,
      _mSaoCristovao,
      _mCidadeNova,
      _mCentral,
      _mPresidenteVargas,
      _mUruguaiana,
      _mCarioca,
      _mCinelandia,
      _mGloria,
      _mCatete,
      _mLargoMachado,
      _mFlamengo,
      _mBotafogo,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-metro-4',
    numero: 'M4',
    nome: 'Metrô L4 · Ipanema – Jardim Oceânico',
    tipo: TipoLinha.metro,
    cor: 0xFFFBC02D,
    fonte: fonteMetro,
    tarifa: tarifaMetro,
    horarios: _horariosMetro,
    destinoIda: 'Jardim Oceânico / Barra',
    destinoVolta: 'General Osório / Ipanema',
    ida: const [
      _mGeneralOsorio,
      _mNossaSenhoraPaz,
      _mJardimAlah,
      _mAnteroQuental,
      _mSaoConrado,
      _mJardimOceanico,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-vlt-1',
    numero: 'V1',
    nome: 'VLT L1 · Santos Dumont – Terminal Gentileza',
    tipo: TipoLinha.vlt,
    cor: 0xFF1565C0,
    fonte: fonteVlt,
    tarifa: tarifaVlt,
    horarios: _horariosVlt,
    destinoIda: 'Terminal Gentileza',
    destinoVolta: 'Santos Dumont',
    ida: const [
      _vSantosDumont,
      _vAntonioCarlos,
      _vCinelandia,
      _vCarioca,
      _vSeteSetembro,
      _vCandelaria,
      _vSaoBento,
      _vMuseus,
      _vNavios,
      _vAquaRio,
      _vCidadeSamba,
      _vSantoCristo,
      _vCordeiroGraca,
      _vHarmonia,
      _vProvidencia,
      _vGamboa,
      _vPereiraReis,
      _vEquador,
      _vRodoviaria,
      _vGentileza,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-vlt-2',
    numero: 'V2',
    nome: 'VLT L2 · Praça XV – Praia Formosa',
    tipo: TipoLinha.vlt,
    cor: 0xFF388E3C,
    fonte: fonteVlt,
    tarifa: tarifaVlt,
    horarios: _horariosVlt,
    destinoIda: 'Praia Formosa',
    destinoVolta: 'Praça XV',
    ida: const [
      _vPracaXV,
      _vColombo,
      _vTiradentes,
      _vSaara,
      _vCristianoOttoni,
      _vCentral,
      _vGamboa,
      _vSantoCristo,
      _vCordeiroGraca,
      _vVilaOlimpica,
      _vPereiraReis,
      _vEquador,
      _vRodoviaria,
      _vPraiaFormosa,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-vlt-3',
    numero: 'V3',
    nome: 'VLT L3 · Santos Dumont – Central',
    tipo: TipoLinha.vlt,
    cor: 0xFFF9A825,
    fonte: fonteVlt,
    tarifa: tarifaVlt,
    horarios: _horariosVlt,
    destinoIda: 'Central',
    destinoVolta: 'Santos Dumont',
    ida: const [
      _vSantosDumont,
      _vAntonioCarlos,
      _vCinelandia,
      _vCarioca,
      _vSeteSetembro,
      _vCandelaria,
      _vSantaRita,
      _vCamerino,
      _vCristianoOttoni,
      _vCentral,
    ],
  ),
  _linhaBidirecional(
    id: 'rio-vlt-4',
    numero: 'V4',
    nome: 'VLT L4 · Praça XV – Terminal Gentileza',
    tipo: TipoLinha.vlt,
    cor: 0xFFEF6C00,
    fonte: fonteVlt,
    tarifa: tarifaVlt,
    horarios: _horariosVlt,
    destinoIda: 'Terminal Gentileza',
    destinoVolta: 'Praça XV',
    ida: const [
      _vPracaXV,
      _vColombo,
      _vTiradentes,
      _vSaara,
      _vCristianoOttoni,
      _vCentral,
      _vVilaOlimpica,
      _vPereiraReis,
      _vEquador,
      _vGamboa,
      _vSantoCristo,
      _vCordeiroGraca,
      _vRodoviaria,
      _vGentileza,
    ],
  ),
];
