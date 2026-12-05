import '../widgets/exercise_figure.dart';
import 'exercise_library.dart';
import 'home_workouts.dart';

/// Desenho animado dos exercícios de academia (o mesmo boneco dos treinos em casa), para quem monta
/// o treino sozinho ver como se faz o movimento. Ângulos em graus: 0 baixo, 90 frente, 180 cima, 270 trás.
///
/// O boneco é visto de lado, então movimentos laterais (elevação lateral, crucifixo, abdução) aparecem
/// simplificados; a descrição escrita do exercício continua valendo.

// ---- Poses de apoio
const _benchLegs = [100.0, 5.0];
const _benchLegs2 = [98.0, 8.0];

FigurePose _bench({
  double torso = 270,
  List<double> arm = const [180, 180],
  List<double>? arm2,
  List<double> leg = _benchLegs,
  List<double> leg2 = _benchLegs2,
}) =>
    FigurePose(torso: torso, arm: arm, arm2: arm2 ?? arm, leg: leg, leg2: leg2);

/// Em pé, com as pernas levemente afastadas.
FigurePose _up({
  double torso = 180,
  List<double> arm = const [6, 8],
  List<double> arm2 = const [-4, 6],
  List<double> leg = const [4, 2],
  List<double> leg2 = const [-5, -3],
  double lift = 0,
}) =>
    FigurePose(torso: torso, arm: arm, arm2: arm2, leg: leg, leg2: leg2, lift: lift);

/// Sentado, coxas para a frente e canelas para baixo.
FigurePose _sit({
  double torso = 182,
  List<double> arm = const [20, 40],
  List<double>? arm2,
  List<double> leg = const [90, 0],
  List<double> leg2 = const [88, 2],
}) =>
    FigurePose(torso: torso, arm: arm, arm2: arm2 ?? arm, leg: leg, leg2: leg2);

/// Tronco inclinado para a frente (remadas, terra, stiff).
FigurePose _bent({
  double torso = 125,
  List<double> arm = const [4, 4],
  List<double>? arm2,
  List<double> leg = const [36, -18],
  List<double> leg2 = const [32, -20],
}) =>
    FigurePose(torso: torso, arm: arm, arm2: arm2 ?? arm, leg: leg, leg2: leg2);

// ---- Peito
final _supinoReto = FigureAnimation(
  [_bench(), _bench(arm: const [30, 175])],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2400,
);
final _supinoInclinado = FigureAnimation(
  [_bench(torso: 235), _bench(torso: 235, arm: const [40, 170])],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2400,
);
final _supinoDeclinado = FigureAnimation(
  [_bench(torso: 298), _bench(torso: 298, arm: const [30, 175])],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2400,
);
final _supinoMaquina = FigureAnimation(
  [
    _sit(arm: const [15, 105]),
    _sit(arm: const [90, 90]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
final _crucifixo = FigureAnimation(
  [_bench(), _bench(arm: const [10, 200])],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2600,
);
final _crossover = FigureAnimation(
  [
    _up(torso: 170, arm: const [140, 125], arm2: const [135, 120], leg: const [22, 8], leg2: const [-26, -10]),
    _up(torso: 166, arm: const [48, 70], arm2: const [42, 65], leg: const [22, 8], leg2: const [-26, -10]),
  ],
  cycleMs: 2200,
);
final _peckDeck = FigureAnimation(
  [
    _sit(arm: const [40, 110], arm2: const [35, 105]),
    _sit(arm: const [90, 92], arm2: const [88, 90]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
final _pullover = FigureAnimation(
  [_bench(arm: const [180, 180]), _bench(arm: const [245, 248])],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2800,
);

// ---- Costas
final _puxadaFrontal = FigureAnimation(
  [
    _sit(torso: 188, arm: const [175, 178], arm2: const [172, 176], leg: const [88, 0]),
    _sit(torso: 192, arm: const [-18, 150], arm2: const [-16, 148], leg: const [88, 0]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2400,
);
const _barraFixa = FigureAnimation(
  [
    FigurePose(arm: [180, 180], arm2: [178, 180], leg: [0, -55], leg2: [-4, -58], lift: 0.06),
    FigurePose(arm: [-22, 175], arm2: [-20, 175], leg: [0, -55], leg2: [-4, -58], lift: 0.3),
  ],
  prop: FigureProp.bar,
  cycleMs: 2800,
);
final _remadaCurvada = FigureAnimation(
  [
    _bent(),
    _bent(arm: const [250, 25], arm2: const [252, 28]),
  ],
  load: true,
  cycleMs: 2000,
);
final _remadaUnilateral = FigureAnimation(
  [
    _bent(torso: 105, arm: const [0, 0], arm2: const [30, 5], leg: const [18, -10], leg2: const [12, -14]),
    _bent(torso: 105, arm: const [248, 20], arm2: const [30, 5], leg: const [18, -10], leg2: const [12, -14]),
  ],
  load: true,
  loadBothHands: false,
  cycleMs: 2000,
);
final _remadaBaixa = FigureAnimation(
  [
    _sit(torso: 160, arm: const [95, 92], arm2: const [92, 90], leg: const [82, 98], leg2: const [80, 96]),
    _sit(torso: 190, arm: const [-40, 88], arm2: const [-38, 86], leg: const [82, 98], leg2: const [80, 96]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2400,
);
final _remadaCavalinho = FigureAnimation(
  [
    _bent(torso: 135, arm: const [6, 6]),
    _bent(torso: 135, arm: const [250, 20], arm2: const [252, 24]),
  ],
  load: true,
  cycleMs: 2000,
);
final _terra = FigureAnimation(
  [
    _up(arm: const [4, 4], arm2: const [2, 3]),
    _bent(torso: 118, arm: const [8, 8], leg: const [58, -25], leg2: const [55, -27]),
  ],
  load: true,
  cycleMs: 2600,
);

// ---- Pernas e glúteos
final _agachamentoLivre = FigureAnimation(
  [
    _up(arm: const [30, 200], arm2: const [28, 198], leg: const [0, 0], leg2: const [-3, -2]),
    _up(torso: 150, arm: const [30, 200], arm2: const [28, 198], leg: const [80, -22], leg2: const [75, -25]),
  ],
  load: true,
  cycleMs: 2400,
);
final _goblet = FigureAnimation(
  [
    _up(arm: const [28, 150], arm2: const [26, 148], leg: const [0, 0], leg2: const [-3, -2]),
    _up(torso: 158, arm: const [28, 150], arm2: const [26, 148], leg: const [80, -22], leg2: const [75, -25]),
  ],
  load: true,
  cycleMs: 2400,
);
final _hackSquat = FigureAnimation(
  [
    _up(torso: 188, arm: const [20, 20], arm2: const [18, 18], leg: const [0, 0], leg2: const [-3, -2]),
    _up(torso: 190, arm: const [20, 20], arm2: const [18, 18], leg: const [76, -10], leg2: const [72, -12]),
  ],
  cycleMs: 2400,
);
const _legPress = FigureAnimation(
  [
    FigurePose(torso: 235, arm: [70, 70], arm2: [72, 72], leg: [150, 85], leg2: [148, 88]),
    FigurePose(torso: 235, arm: [70, 70], arm2: [72, 72], leg: [125, 125], leg2: [123, 123]),
  ],
  prop: FigureProp.bench,
  cycleMs: 2600,
);
final _extensora = FigureAnimation(
  [
    _sit(torso: 184, arm: const [30, 60], leg: const [90, 2], leg2: const [88, 4]),
    _sit(torso: 184, arm: const [30, 60], leg: const [90, 88], leg2: const [88, 86]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
const _mesaFlexora = FigureAnimation(
  [
    FigurePose(torso: 270, arm: [255, 255], arm2: [250, 250], leg: [92, 92], leg2: [90, 90]),
    FigurePose(torso: 270, arm: [255, 255], arm2: [250, 250], leg: [92, 190], leg2: [90, 188]),
  ],
  prop: FigureProp.bench,
  cycleMs: 2200,
);
final _stiff = FigureAnimation(
  [
    _up(arm: const [4, 4], arm2: const [2, 3]),
    _bent(torso: 108, arm: const [6, 6], leg: const [12, 6], leg2: const [9, 4]),
  ],
  load: true,
  cycleMs: 2600,
);
final _adutora = FigureAnimation(
  [
    _sit(arm: const [20, 50], leg: const [104, 8], leg2: const [76, -8]),
    _sit(arm: const [20, 50], leg: const [90, 0], leg2: const [90, 0]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
final _abdutora = FigureAnimation(
  [
    _sit(arm: const [20, 50], leg: const [90, 0], leg2: const [90, 0]),
    _sit(arm: const [20, 50], leg: const [104, 8], leg2: const [76, -8]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
const _hipThrust = FigureAnimation(
  [
    FigurePose(torso: 238, arm: [90, 90], arm2: [90, 90], leg: [150, 25], leg2: [148, 28]),
    FigurePose(torso: 282, arm: [90, 90], arm2: [90, 90], leg: [100, -5], leg2: [98, -3]),
  ],
  prop: FigureProp.shoulderBench,
  load: true,
  cycleMs: 2400,
);
final _abducaoQuadril = FigureAnimation(
  [
    _up(arm: const [30, 70], arm2: const [28, 68], leg: const [2, 2], leg2: const [-2, -2]),
    _up(arm: const [30, 70], arm2: const [28, 68], leg: const [2, 2], leg2: const [-34, -30]),
  ],
  cycleMs: 2200,
);
final _coiceCabo = FigureAnimation(
  [
    _up(torso: 158, arm: const [100, 100], arm2: const [98, 98], leg: const [2, 2], leg2: const [-4, -6]),
    _up(torso: 158, arm: const [100, 100], arm2: const [98, 98], leg: const [2, 2], leg2: const [-52, -48]),
  ],
  cycleMs: 2000,
);

// ---- Panturrilha
final _panturrilhaEmPe = FigureAnimation(
  [
    _up(arm: const [4, 4], arm2: const [2, 2], leg: const [0, 0], leg2: const [-2, -1]),
    _up(arm: const [4, 4], arm2: const [2, 2], leg: const [0, 0], leg2: const [-2, -1], lift: 0.045),
  ],
  cycleMs: 1800,
);
final _panturrilhaSentado = FigureAnimation(
  [
    _sit(arm: const [30, 60], leg: const [88, 2], leg2: const [86, 4]),
    _sit(arm: const [30, 60], leg: const [78, -12], leg2: const [76, -10]),
  ],
  prop: FigureProp.seat,
  cycleMs: 1800,
);
const _panturrilhaLegPress = FigureAnimation(
  [
    FigurePose(torso: 235, arm: [70, 70], arm2: [72, 72], leg: [124, 124], leg2: [122, 122]),
    FigurePose(torso: 235, arm: [70, 70], arm2: [72, 72], leg: [132, 134], leg2: [130, 132]),
  ],
  prop: FigureProp.bench,
  cycleMs: 1800,
);
final _panturrilhaUnilateral = FigureAnimation(
  [
    _up(arm: const [25, 60], arm2: const [20, 55], leg: const [0, 0], leg2: const [-6, -75]),
    _up(arm: const [25, 60], arm2: const [20, 55], leg: const [0, 0], leg2: const [-6, -75], lift: 0.045),
  ],
  cycleMs: 1800,
);

// ---- Ombros
final _desenvolvimento = FigureAnimation(
  [
    _up(arm: const [22, 168], arm2: const [18, 166]),
    _up(arm: const [170, 176], arm2: const [168, 174]),
  ],
  load: true,
  cycleMs: 2400,
);
final _desenvolvimentoMaquina = FigureAnimation(
  [
    _sit(torso: 186, arm: const [22, 168], arm2: const [18, 166]),
    _sit(torso: 186, arm: const [170, 176], arm2: const [168, 174]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2400,
);
final _arnold = FigureAnimation(
  [
    _up(arm: const [30, 150], arm2: const [28, 148]),
    _up(arm: const [100, 175], arm2: const [98, 172]),
    _up(arm: const [170, 176], arm2: const [168, 174]),
    _up(arm: const [100, 175], arm2: const [98, 172]),
  ],
  load: true,
  cycleMs: 3200,
);
final _elevacaoLateral = FigureAnimation(
  [
    _up(arm: const [8, 12], arm2: const [6, 10]),
    _up(arm: const [86, 80], arm2: const [84, 78]),
  ],
  load: true,
  cycleMs: 2200,
);
final _elevacaoFrontal = FigureAnimation(
  [
    _up(arm: const [6, 8], arm2: const [4, 6]),
    _up(arm: const [90, 90], arm2: const [92, 92]),
  ],
  load: true,
  cycleMs: 2200,
);
final _facePull = FigureAnimation(
  [
    _up(arm: const [88, 88], arm2: const [90, 90], leg: const [14, 4], leg2: const [-12, -6]),
    _up(arm: const [262, 110], arm2: const [264, 112], leg: const [14, 4], leg2: const [-12, -6]),
  ],
  cycleMs: 2400,
);
final _remadaAlta = FigureAnimation(
  [
    _up(arm: const [4, 4], arm2: const [2, 3]),
    _up(arm: const [100, -35], arm2: const [98, -33]),
  ],
  load: true,
  cycleMs: 2200,
);
final _crucifixoInverso = FigureAnimation(
  [
    _bent(arm: const [6, 6], arm2: const [4, 4]),
    _bent(arm: const [-70, -60], arm2: const [-72, -62]),
  ],
  load: true,
  cycleMs: 2200,
);

// ---- Bíceps
final _roscaDireta = FigureAnimation(
  [
    _up(arm: const [0, 2], arm2: const [-2, 0]),
    _up(arm: const [0, 150], arm2: const [-2, 148]),
  ],
  load: true,
  cycleMs: 2200,
);
final _roscaAlternada = FigureAnimation(
  [
    _up(arm: const [0, 152], arm2: const [-2, 2]),
    _up(arm: const [0, 2], arm2: const [-2, 150]),
  ],
  load: true,
  cycleMs: 2800,
);
final _scott = FigureAnimation(
  [
    _sit(torso: 168, arm: const [52, 52], arm2: const [50, 50], leg: const [84, 4]),
    _sit(torso: 168, arm: const [52, 165], arm2: const [50, 163], leg: const [84, 4]),
  ],
  prop: FigureProp.seat,
  load: true,
  cycleMs: 2400,
);
final _concentrada = FigureAnimation(
  [
    _sit(torso: 138, arm: const [18, 18], arm2: const [25, 40], leg: const [76, 4], leg2: const [74, 6]),
    _sit(torso: 138, arm: const [18, 168], arm2: const [25, 40], leg: const [76, 4], leg2: const [74, 6]),
  ],
  prop: FigureProp.seat,
  load: true,
  loadBothHands: false,
  cycleMs: 2400,
);

// ---- Tríceps
final _tricepsPolia = FigureAnimation(
  [
    _up(torso: 172, arm: const [2, 100], arm2: const [0, 98], leg: const [16, 6], leg2: const [-18, -8]),
    _up(torso: 172, arm: const [2, 2], arm2: const [0, 0], leg: const [16, 6], leg2: const [-18, -8]),
  ],
  cycleMs: 2000,
);
final _tricepsTesta = FigureAnimation(
  [
    _bench(arm: const [180, 180]),
    _bench(arm: const [180, 262]),
  ],
  prop: FigureProp.bench,
  load: true,
  cycleMs: 2400,
);
final _tricepsFrances = FigureAnimation(
  [
    _up(arm: const [180, 180], arm2: const [178, 178]),
    _up(arm: const [180, 330], arm2: const [178, 328]),
  ],
  load: true,
  cycleMs: 2400,
);
const _tricepsBanco = FigureAnimation(
  [
    FigurePose(torso: 186, arm: [-10, -12], arm2: [-12, -14], leg: [62, 55], leg2: [60, 53]),
    FigurePose(torso: 186, arm: [-62, 18], arm2: [-60, 16], leg: [75, 70], leg2: [73, 68]),
  ],
  prop: FigureProp.handBench,
  cycleMs: 2200,
);
final _tricepsCoice = FigureAnimation(
  [
    _bent(torso: 122, arm: const [262, 8]),
    _bent(torso: 122, arm: const [262, 262]),
  ],
  load: true,
  cycleMs: 2200,
);

// ---- Abdômen
const _prancha = FigureAnimation(
  [
    FigurePose(torso: 102, arm: [0, 90], arm2: [2, 88], leg: [-78, -78], leg2: [-80, -80]),
    FigurePose(torso: 104, arm: [0, 90], arm2: [2, 88], leg: [-76, -76], leg2: [-78, -78]),
  ],
  cycleMs: 2400,
);
const _pranchaLateral = FigureAnimation(
  [
    FigurePose(torso: 102, arm: [0, 90], arm2: [178, 180], leg: [-78, -78], leg2: [-80, -80]),
    FigurePose(torso: 104, arm: [0, 90], arm2: [178, 180], leg: [-76, -76], leg2: [-78, -78]),
  ],
  cycleMs: 2400,
);
const _russianTwist = FigureAnimation(
  [
    FigurePose(torso: 205, arm: [96, 96], arm2: [94, 94], leg: [125, 40], leg2: [128, 42]),
    FigurePose(torso: 205, arm: [55, 60], arm2: [52, 58], leg: [125, 40], leg2: [128, 42]),
  ],
  load: true,
  cycleMs: 1800,
);

// ---- Cardio e funcional
List<FigurePose> _walkCycle({
  double torso = 180,
  double lift = 0,
  List<double> armFront = const [40, 90],
  List<double> armBack = const [-35, 20],
}) {
  FigurePose p(List<double> leg, List<double> leg2, List<double> arm, List<double> arm2, [double l = 0]) =>
      FigurePose(torso: torso, arm: arm, arm2: arm2, leg: leg, leg2: leg2, lift: l + lift);
  return [
    p(const [26, 23], const [-1, -35], armBack, armFront),
    p(const [19, -5], const [24, -32], const [0, 25], const [10, 55], 0.01),
    p(const [-1, -35], const [26, 23], armFront, armBack),
    p(const [24, -32], const [19, -5], const [10, 55], const [0, 25], 0.01),
  ];
}

final _esteira = FigureAnimation(_walkCycle(torso: 174), cycleMs: 1400);
final _corrida = FigureAnimation(
  _walkCycle(torso: 172, lift: 0.025, armFront: const [60, 110], armBack: const [-50, 60]),
  cycleMs: 900,
);
final _farmers = FigureAnimation(
  [
    for (final p in _walkCycle())
      FigurePose(torso: p.torso, arm: [4, 4], arm2: [2, 2], leg: p.leg, leg2: p.leg2, lift: p.lift),
  ],
  load: true,
  cycleMs: 1500,
);
final _bike = FigureAnimation(
  [
    for (final (a, b) in const [
      ([65.0, 16.0], [62.0, -24.0]),
      ([42.0, 9.0], [87.0, -10.0]),
      ([62.0, -24.0], [65.0, 16.0]),
      ([87.0, -10.0], [42.0, 9.0]),
    ])
      FigurePose(torso: 146, arm: const [58, 100], arm2: const [55, 98], leg: a, leg2: b),
  ],
  prop: FigureProp.seat,
  cycleMs: 1600,
);
const _eliptico = FigureAnimation(
  [
    FigurePose(arm: [-30, -30], arm2: [38, 38], leg: [14, 8], leg2: [-14, -8]),
    FigurePose(arm: [4, 4], arm2: [4, 4], leg: [2, 0], leg2: [-2, 0], lift: 0.02),
    FigurePose(arm: [38, 38], arm2: [-30, -30], leg: [-14, -8], leg2: [14, 8]),
    FigurePose(arm: [4, 4], arm2: [4, 4], leg: [-2, 0], leg2: [2, 0], lift: 0.02),
  ],
  cycleMs: 1600,
);
const _escada = FigureAnimation(
  [
    FigurePose(arm: [50, 60], arm2: [46, 58], leg: [62, -8], leg2: [0, 0], lift: 0.0),
    FigurePose(arm: [50, 60], arm2: [46, 58], leg: [0, 0], leg2: [62, -8], lift: 0.0),
  ],
  cycleMs: 1200,
);
final _remo = FigureAnimation(
  [
    _sit(torso: 150, arm: const [92, 92], arm2: const [90, 90], leg: const [154, 38], leg2: const [152, 40]),
    _sit(torso: 205, arm: const [-70, 80], arm2: const [-68, 78], leg: const [92, 92], leg2: const [90, 90]),
  ],
  prop: FigureProp.seat,
  cycleMs: 2200,
);
final _kettlebell = FigureAnimation(
  [
    _bent(torso: 125, arm: const [15, 15], arm2: const [14, 14], leg: const [52, -25], leg2: const [50, -27]),
    _up(arm: const [88, 88], arm2: const [86, 86]),
  ],
  load: true,
  cycleMs: 1400,
);

HomeExercise _home(String id) => homeExerciseById(id);

/// Nome (sem acento, minúsculas) → desenho, para os exercícios da biblioteca.
final Map<String, FigureAnimation> _byName = () {
  final map = <String, FigureAnimation>{};
  void add(List<String> names, FigureAnimation figure) {
    for (final n in names) {
      map[_normalize(n)] = figure;
    }
  }

  add(['Supino reto com barra'], _supinoReto);
  add(['Supino inclinado com halteres'], _supinoInclinado);
  add(['Supino declinado'], _supinoDeclinado);
  add(['Supino na máquina'], _supinoMaquina);
  add(['Crucifixo no banco'], _crucifixo);
  add(['Crossover na polia'], _crossover);
  add(['Peck deck (voador)'], _peckDeck);
  add(['Flexão de braço'], _home('flexao').figure);
  add(['Pullover com halter'], _pullover);
  add(['Puxada frontal', 'Pulldown com triângulo', 'Puxada aberta'], _puxadaFrontal);
  add(['Barra fixa (assistida se precisar)'], _barraFixa);
  add(['Remada curvada'], _remadaCurvada);
  add(['Remada unilateral com halter'], _remadaUnilateral);
  add(['Remada baixa no cabo'], _remadaBaixa);
  add(['Remada cavalinho (T-bar)'], _remadaCavalinho);
  add(['Levantamento terra'], _terra);
  add(['Agachamento livre'], _agachamentoLivre);
  add(['Leg press 45°'], _legPress);
  add(['Cadeira extensora'], _extensora);
  add(['Mesa flexora'], _mesaFlexora);
  add(['Afundo caminhando', 'Passada no lugar'], _home('afundo').figure);
  add(['Stiff (terra romeno)'], _stiff);
  add(['Hack squat'], _hackSquat);
  add(['Agachamento goblet'], _goblet);
  add(['Cadeira adutora'], _adutora);
  add(['Cadeira abdutora'], _abdutora);
  add(['Panturrilha em pé'], _panturrilhaEmPe);
  add(['Panturrilha sentado'], _panturrilhaSentado);
  add(['Panturrilha no leg press'], _panturrilhaLegPress);
  add(['Panturrilha unilateral'], _panturrilhaUnilateral);
  add(['Elevação de quadril (hip thrust)'], _hipThrust);
  add(['Ponte de glúteo'], _home('ponte').figure);
  add(['Abdução de quadril (cabo/elástico)'], _abducaoQuadril);
  add(['Coice no cabo'], _coiceCabo);
  add(['Desenvolvimento com halteres'], _desenvolvimento);
  add(['Elevação lateral'], _elevacaoLateral);
  add(['Elevação frontal'], _elevacaoFrontal);
  add(['Face pull'], _facePull);
  add(['Desenvolvimento Arnold'], _arnold);
  add(['Remada alta'], _remadaAlta);
  add(['Desenvolvimento na máquina'], _desenvolvimentoMaquina);
  add(['Crucifixo inverso'], _crucifixoInverso);
  add(['Rosca direta com barra'], _roscaDireta);
  add(['Rosca alternada com halteres', 'Rosca martelo'], _roscaAlternada);
  add(['Rosca Scott'], _scott);
  add(['Rosca concentrada'], _concentrada);
  add(['Tríceps na polia (corda)'], _tricepsPolia);
  add(['Tríceps testa'], _tricepsTesta);
  add(['Tríceps francês'], _tricepsFrances);
  add(['Tríceps no banco'], _tricepsBanco);
  add(['Tríceps coice'], _tricepsCoice);
  add(['Prancha'], _prancha);
  add(['Abdominal crunch'], _home('abdominal').figure);
  add(['Elevação de pernas'], _home('elevacao_pernas').figure);
  add(['Abdominal bicicleta'], _home('bicicleta').figure);
  add(['Russian twist'], _russianTwist);
  add(['Prancha lateral'], _pranchaLateral);
  add(['Esteira — caminhada inclinada'], _esteira);
  add(['Bike ergométrica'], _bike);
  add(['Elíptico'], _eliptico);
  add(['Intervalado caminhada/corrida'], _corrida);
  add(['Escada / stairclimber'], _escada);
  add(['Remo ergômetro'], _remo);
  add(['Pular corda'], _home('pular_corda').figure);
  add(['Burpee (adaptado)'], _home('burpee').figure);
  add(['Farmers walk'], _farmers);
  add(['Kettlebell swing'], _kettlebell);
  add(['Mountain climber'], _home('escalador').figure);
  return map;
}();

/// Palavras no nome (já normalizado) que indicam o movimento, para exercícios digitados à mão
/// ("Stiff com halteres", "Elevação pélvica"). A primeira regra que combinar vale; as mais específicas vêm antes.
final List<(List<String>, FigureAnimation Function())> _rules = [
  (['hip thrust', 'pelvica', 'elevacao de quadril'], () => _hipThrust),
  (['stiff', 'romeno'], () => _stiff),
  (['terra', 'deadlift'], () => _terra),
  (['goblet'], () => _goblet),
  (['hack'], () => _hackSquat),
  (['agachamento', 'squat'], () => _agachamentoLivre),
  (['leg press'], () => _legPress),
  (['extensora'], () => _extensora),
  (['flexora'], () => _mesaFlexora),
  (['adutora'], () => _adutora),
  (['abdutora'], () => _abdutora),
  (['afundo', 'passada', 'avanco', 'lunge'], () => _home('afundo').figure),
  (['panturrilha', 'gemeos'], () => _panturrilhaEmPe),
  (['gluteo', 'ponte'], () => _home('ponte').figure),
  (['supino inclinado'], () => _supinoInclinado),
  (['supino declinado'], () => _supinoDeclinado),
  (['supino'], () => _supinoReto),
  (['crucifixo inverso', 'voador inverso'], () => _crucifixoInverso),
  (['crucifixo', 'fly'], () => _crucifixo),
  (['peck', 'voador'], () => _peckDeck),
  (['crossover'], () => _crossover),
  (['pullover'], () => _pullover),
  (['flexao'], () => _home('flexao').figure),
  (['barra fixa', 'pull up', 'pullup'], () => _barraFixa),
  (['puxada', 'pulldown', 'puxador'], () => _puxadaFrontal),
  (['remada unilateral', 'serrote'], () => _remadaUnilateral),
  (['remada baixa'], () => _remadaBaixa),
  (['remada alta'], () => _remadaAlta),
  (['remada'], () => _remadaCurvada),
  (['remo'], () => _remo),
  (['face pull'], () => _facePull),
  (['arnold'], () => _arnold),
  (['desenvolvimento maquina'], () => _desenvolvimentoMaquina),
  (['desenvolvimento', 'militar', 'shoulder press'], () => _desenvolvimento),
  (['elevacao lateral'], () => _elevacaoLateral),
  (['elevacao frontal'], () => _elevacaoFrontal),
  (['scott'], () => _scott),
  (['concentrada'], () => _concentrada),
  (['martelo', 'alternada'], () => _roscaAlternada),
  (['rosca', 'biceps'], () => _roscaDireta),
  (['triceps testa', 'testa'], () => _tricepsTesta),
  (['frances'], () => _tricepsFrances),
  (['triceps banco', 'mergulho', 'paralela'], () => _tricepsBanco),
  (['triceps coice'], () => _tricepsCoice),
  (['triceps', 'pushdown'], () => _tricepsPolia),
  (['prancha lateral'], () => _pranchaLateral),
  (['prancha'], () => _prancha),
  (['russian', 'rotacao'], () => _russianTwist),
  (['bicicleta'], () => _home('bicicleta').figure),
  (['elevacao de pernas'], () => _home('elevacao_pernas').figure),
  (['abdominal', 'crunch'], () => _home('abdominal').figure),
  (['mountain', 'escalador'], () => _home('escalador').figure),
  (['burpee'], () => _home('burpee').figure),
  (['pular corda', 'corda'], () => _home('pular_corda').figure),
  (['kettlebell', 'swing'], () => _kettlebell),
  (['farmers', 'caminhada do fazendeiro'], () => _farmers),
  (['eliptico'], () => _eliptico),
  (['escada', 'stair'], () => _escada),
  (['bike', 'spinning', 'ergometrica'], () => _bike),
  (['corrida', 'correr', 'trote'], () => _corrida),
  (['esteira', 'caminhada'], () => _esteira),
];

String _normalize(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final buffer = StringBuffer();
  for (final unit in text.toLowerCase().trim().runes) {
    final ch = String.fromCharCode(unit);
    final i = from.indexOf(ch);
    buffer.write(i >= 0 ? to[i] : ch);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Desenho do movimento do exercício pelo nome, ou null se não houver (aí a tela não mostra nada).
FigureAnimation? gymFigureFor(String name) {
  final key = _normalize(name);
  if (key.isEmpty) return null;
  final exact = _byName[key];
  if (exact != null) return exact;
  for (final (words, figure) in _rules) {
    if (words.any(key.contains)) return figure();
  }
  return null;
}

/// Todos os exercícios da biblioteca têm desenho (conferido no teste).
Iterable<String> get gymLibraryWithoutFigure =>
    exerciseLibrary.where((e) => gymFigureFor(e.name) == null).map((e) => e.name);
