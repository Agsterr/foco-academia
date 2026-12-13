import 'dart:async';
import '../l10n/strings.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';
import '../guide/guide_service.dart';
import '../guide/guide_widgets.dart';

import '../services/active_run_store.dart';
import '../services/auth_service.dart';
import '../services/calorie_estimator.dart';
import '../services/calories_service.dart';
import '../services/cardio_feedback.dart';
import '../services/cardio_service.dart';
import '../services/cardio_workout_cache.dart';
import '../services/activity_share_service.dart';
import '../services/gps_config.dart';
import '../services/gps_diagnostic.dart';
import '../services/gps_diagnostic_store.dart';
import '../services/gps_quality_service.dart';
import '../services/gps_service.dart';
import '../services/gps_tracking_engine.dart';
import '../services/health_sync_service.dart';
import '../services/compass_heading_service.dart';
import '../services/lap_detector_service.dart';
import '../services/location_permission_helper.dart';
import '../services/map_matching_service.dart';
import '../services/run_export_service.dart';
import '../services/sync_service.dart';
import '../services/cardio_workout_library.dart';
import '../services/online_auth_gate.dart';
import '../services/outdoor_goal.dart';
import '../services/looping_intervals.dart';
import '../services/outdoor_workout_service.dart';
import '../widgets/coach_workout_picker.dart';
import '../widgets/outdoor_goal_planner.dart';
import '../widgets/route_map_view.dart';
import '../screens/online_reconnect_screen.dart';
import '../services/checkpoint_schedule.dart';
import '../core/ui/error_text.dart';

class CardioScreen extends StatefulWidget {
  const CardioScreen({super.key, this.autoResume = false});

  /// Quando true (ex.: após reboot), tenta retomar sem perguntar se houver snapshot.
  final bool autoResume;

  @override
  State<CardioScreen> createState() => _CardioScreenState();
}

class _CardioScreenState extends State<CardioScreen> with WidgetsBindingObserver {
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  Timer? _clockTimer;
  Timer? _gpsWatchdog;

  CardioWorkout? _workout;
  CardioSession? _session;
  List<CardioInterval> _intervals = [];
  int _phaseIndex = 0;
  int _phaseRemaining = 0;

  final _engine = GpsTrackingEngine();
  final _mapMatching = MapMatchingService();
  final _laps = LapDetectorService();
  List<LatLng> _matchedRoute = [];
  LatLng? _snappedLive;
  bool _mapMatchBusy = false;
  int _lastMatchedPointCount = 0;
  DateTime? _lastMatchAt;
  int _lastLapToast = 0;
  int _poorAccuracyStreak = 0;
  DateTime? _lastPoorAccuracyDiagAt;
  EnergyThreatStatus? _energyThreat;
  bool _energyBannerDismissed = false;
  /// Pedimos para desligar a Economia no início → oferecer religar ao finalizar.
  bool _askedToDisablePowerSaver = false;
  bool _mapExpanded = false;
  bool _compassMode = true;
  /// Preserva o FlutterMap ao expandir (evita tela branca por remount).
  final GlobalKey _routeMapKey = GlobalKey();
  double? _headingDegrees;
  StreamSubscription<double>? _compassSub;
  /// Ponta ao vivo máxima anexada ao match — acima disso = “corda” elástica.
  static const _maxMatchedTipMeters = 32.0;
  double _distance = 0;
  double _estimatedGap = 0;
  int _elapsed = 0;
  bool _running = false;
  bool _loading = true;
  bool _starting = false;
  bool _finishing = false;
  GpsConfig _gpsConfig = GpsConfig.defaults;
  bool _wasGpsLost = false;
  bool _autoPauseEnabled = false;
  bool _autoPaused = false;
  bool _manualPaused = false;
  String? _error;
  String? _workoutNotice;
  String? _clientSessionId;
  double _weightKg = CalorieEstimator.defaultWeightKg;
  double? _heightCm;
  bool _usingDefaultWeight = true;
  OutdoorGoal _outdoorGoal = const OutdoorGoal();
  bool _goalReachedNotified = false;
  List<CardioWorkout> _coachWorkouts = [];
  String? _gpsStatus;

  bool get _useCoachIntervals =>
      _outdoorGoal.mode == OutdoorGoalMode.coach && _intervals.isNotEmpty;

  bool get _useLoopingIntervals =>
      _outdoorGoal.mode == OutdoorGoalMode.intervals &&
      _outdoorGoal.walkSec > 0 &&
      _outdoorGoal.runSec > 0;

  bool get _useAnyIntervals => _useCoachIntervals || _useLoopingIntervals;

  double? get _goalTargetKm {
    switch (_outdoorGoal.mode) {
      case OutdoorGoalMode.distanceKm:
        final km = _outdoorGoal.targetKm;
        return km != null && km > 0 ? km : null;
      case OutdoorGoalMode.intervals:
        final km = _outdoorGoal.targetKm;
        return km != null && km > 0 ? km : null;
      case OutdoorGoalMode.caloriesKcal:
        final kcal = _outdoorGoal.targetKcal;
        if (kcal == null || kcal <= 0) return null;
        return CalorieEstimator.kmForTargetCalories(
          weightKg: _weightKg,
          targetKcal: kcal,
          assumedSpeedKmh: _outdoorGoal.assumedSpeedKmh,
        );
      default:
        return null;
    }
  }

  Future<void> _reloadAthleteMetrics() async {
    try {
      final metrics = await CaloriesService.instance.loadAthleteMetrics();
      if (!mounted) return;
      setState(() {
        _weightKg = metrics.weightKg;
        _heightCm = metrics.heightCm;
        _usingDefaultWeight = metrics.usingDefaultWeight;
      });
    } catch (_) {}
  }

  void _checkPersonalGoal() {
    if (!_running || _goalReachedNotified || !_outdoorGoal.hasNumericTarget) {
      return;
    }
    var reached = false;
    String message = '';
    switch (_outdoorGoal.mode) {
      case OutdoorGoalMode.distanceKm:
        final targetM = (_outdoorGoal.targetKm ?? 0) * 1000;
        if (targetM > 0 && _distance >= targetM) {
          reached = true;
          message =
              'Meta de {0} km atingida!'.trf({'0': _outdoorGoal.targetKm!.toStringAsFixed(1)});
        }
        break;
      case OutdoorGoalMode.caloriesKcal:
        final target = _outdoorGoal.targetKcal ?? 0;
        if (target > 0 && _liveCalories >= target) {
          reached = true;
          message = 'Meta de {0} kcal atingida!'.trf({'0': target});
        }
        break;
      case OutdoorGoalMode.intervals:
        final targetM = (_outdoorGoal.targetKm ?? 0) * 1000;
        if (targetM > 0 && _distance >= targetM) {
          reached = true;
          message =
              'Intervalado: {0} km concluídos!'.trf({'0': OutdoorGoal.formatKm(_outdoorGoal.targetKm!)});
        }
        final mins = _outdoorGoal.targetMinutes ?? 0;
        if (!reached && mins > 0 && _elapsed >= mins * 60) {
          reached = true;
          message = 'Intervalado: {0} min concluídos!'.trf({'0': mins});
        }
        break;
      default:
        break;
    }
    if (!reached || !mounted) return;
    _goalReachedNotified = true;
    unawaited(CardioFeedback.playBeeps(3));
    if (_outdoorGoal.mode == OutdoorGoalMode.intervals) {
      unawaited(_finish(auto: true));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }
  DateTime? _startedAt;
  bool _gpsLost = false;
  int _lastCloudSeq = 0;
  DateTime? _lastCloudBackupAt;
  String? _lastSplitToast;
  DateTime? _lastPersistAt;
  int? _lastPersistElapsedSec;
  int? _lastCloudElapsedSec;

  /// Mapa: rota encaixada nas ruas + ponta ao vivo (snap).
  /// Com 2+ voltas, prioriza traço colorido por lap (campo/pista).
  List<RoutePointView> get _mapRoutePoints {
    final lapViews = _lapViews;
    if (lapViews.length >= 2) {
      return lapViews
          .expand((l) => l.points)
          .toList();
    }

    final cleanedTrail = _cleanedAcceptedTrail();
    final matched = _matchedRoute;
    if (matched.length >= 2) {
      LatLng? tip;
      if (_engine.liveTipReliable) {
        tip = _snappedLive ??
            (_engine.liveLatitude != null && _engine.liveLongitude != null
                ? LatLng(_engine.liveLatitude!, _engine.liveLongitude!)
                : null);
      }
      final last = matched.last;
      final tipDist = tip == null
          ? 0.0
          : Geolocator.distanceBetween(
              last.latitude,
              last.longitude,
              tip.latitude,
              tip.longitude,
            );
      // Match velho / ponta longe = efeito “corda”. Prefere trilha acumulada.
      final staleMatch = tip != null && tipDist > _maxMatchedTipMeters;
      final matchTooShort = cleanedTrail.length >= 5 &&
          matched.length <= 3 &&
          cleanedTrail.length > matched.length + 2;
      if (!staleMatch && !matchTooShort) {
        final out = matched
            .map((p) =>
                RoutePointView(latitude: p.latitude, longitude: p.longitude))
            .toList();
        if (tip != null && tipDist >= 0.5) {
          out.add(RoutePointView(
            latitude: tip.latitude,
            longitude: tip.longitude,
          ));
        }
        return out;
      }
    }

    // Fallback: trilha limpa acumulada (desenha o formato do caminho).
    final points = cleanedTrail
        .map((p) => RoutePointView(latitude: p.latitude, longitude: p.longitude))
        .toList();
    final lat = _engine.liveLatitude;
    final lng = _engine.liveLongitude;
    if (_running &&
        _engine.liveTipReliable &&
        lat != null &&
        lng != null) {
      final tip = _snappedLive ?? LatLng(lat, lng);
      if (points.isEmpty ||
          Geolocator.distanceBetween(
                points.last.latitude,
                points.last.longitude,
                tip.latitude,
                tip.longitude,
              ) >=
              0.4) {
        // Cap na ponta também no fallback (evita elástico longo).
        final d = points.isEmpty
            ? 0.0
            : Geolocator.distanceBetween(
                points.last.latitude,
                points.last.longitude,
                tip.latitude,
                tip.longitude,
              );
        if (d <= _maxMatchedTipMeters) {
          points.add(RoutePointView(latitude: tip.latitude, longitude: tip.longitude));
        }
      }
    }
    return points;
  }

  List<LatLng> _cleanedAcceptedTrail() {
    final raw = _engine.acceptedPoints;
    if (raw.isEmpty) return const [];
    final cleaned = _mapMatching.cleanTrail(
      raw.map((p) => LatLng(p.latitude, p.longitude)).toList(),
      accuraciesMeters: raw.map((p) => p.accuracyMeters ?? 25.0).toList(),
      recordedAt: raw.map((p) => p.recordedAt).toList(),
    );
    return cleaned.points;
  }

  List<RouteLapView> get _lapViews {
    return _laps.allLaps
        .where((l) => l.points.length >= 2)
        .map(
          (l) => RouteLapView(
            lapNumber: l.lapNumber,
            distanceMeters: l.distanceMeters,
            points: l.points
                .map((p) => RoutePointView(
                      latitude: p.latitude,
                      longitude: p.longitude,
                    ))
                .toList(),
          ),
        )
        .toList();
  }

  Future<void> _refreshMapMatching({bool force = false}) async {
    if (!_running || _finishing || _mapMatchBusy) return;
    final accepted = _engine.acceptedPoints;
    if (accepted.length < 3) return;

    final now = DateTime.now();
    final grew = accepted.length - _lastMatchedPointCount >= 3;
    final due = _lastMatchAt == null ||
        now.difference(_lastMatchAt!) >= const Duration(seconds: 3);
    if (!force && !grew && !due) return;

    _mapMatchBusy = true;
    try {
      final pts = accepted
          .map((p) => LatLng(p.latitude, p.longitude))
          .toList();
      final accuracies = accepted
          .map((p) => p.accuracyMeters ?? 25.0)
          .toList();
      final times = accepted.map((p) => p.recordedAt).toList();
      final matched = await _mapMatching.matchToRoads(
        pts,
        accuraciesMeters: accuracies,
        recordedAt: times,
      );

      LatLng? snapped;
      if (_engine.liveTipReliable &&
          _engine.liveLatitude != null &&
          _engine.liveLongitude != null) {
        snapped = await _mapMatching.snapPoint(
          LatLng(_engine.liveLatitude!, _engine.liveLongitude!),
          radiusMeters: 40,
        );
      }

      if (!mounted || !_running) return;
      setState(() {
        if (matched != null && matched.length >= 2) {
          _matchedRoute = matched;
          _lastMatchedPointCount = accepted.length;
          _lastMatchAt = now;
        } else {
          // Sem OSRM: limpa match velho para não esticar “corda” no mapa.
          _matchedRoute = [];
          _lastMatchAt = now;
        }
        if (snapped != null) _snappedLive = snapped;
      });
    } finally {
      _mapMatchBusy = false;
    }
  }

  @override
  void initState() {
    super.initState();
    maybeShowGuideTip(context, GuideTip.cardio);
    WidgetsBinding.instance.addObserver(this);
    _loadWorkout();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_reloadAthleteMetrics());
    }
    if (state == AppLifecycleState.resumed && _running) {
      _inBackground = false;
      _stopBackgroundKeepalive();
      _engine.setBackgroundMode(false);
      _engine.markForegroundRecovery();
      _snappedLive = null;
      unawaited(_emitDiagnostic(
        GpsDiagnosticEvent.screenOffMode,
        message: 'Tela ligada / foreground — saindo do modo bolso',
      ));
      _syncFromWallClock();
      _persistActiveRun(force: true);
      unawaited(_reacquireGps());
      // Rematch forçado: o traço acumulado com tela apagada precisa reencaixar.
      unawaited(_refreshMapMatching(force: true));
    } else if (state == AppLifecycleState.paused && _running) {
      // Só `paused` (tela apagada / app atrás). `inactive` (notificação) NÃO
      // entra em modo bolso — senão o GPS endurece no meio do treino.
      _inBackground = true;
      _engine.setBackgroundMode(true);
      unawaited(_emitDiagnostic(
        GpsDiagnosticEvent.screenOffMode,
        message: 'Tela apagada / background — modo bolso ativo',
      ));
      _persistActiveRun(force: true);
      unawaited(_restartGpsStreamOnly());
      _startBackgroundKeepalive();
    }
  }

  bool _inBackground = false;
  Timer? _bgKeepalive;

  /// Só puxa fix se o stream do FGS silenciar — getCurrentFix a cada 8s
  /// misturava posição cacheada e riscava o mapa errado com a tela apagada.
  void _startBackgroundKeepalive() {
    _bgKeepalive?.cancel();
    _bgKeepalive = Timer.periodic(const Duration(seconds: 12), (_) async {
      if (!_running || _finishing || !_inBackground) return;
      final last = _engine.lastRawFixAt;
      if (last != null &&
          DateTime.now().difference(last) < const Duration(seconds: 18)) {
        return;
      }
      final pos = await GpsService.instance.getCurrentFix(
        timeLimit: const Duration(seconds: 8),
      );
      if (pos != null && _running && _inBackground) {
        // Accuracy péssima de fix pontual não entra no mapa.
        if (!pos.accuracy.isNaN && pos.accuracy > 40) return;
        unawaited(_emitDiagnostic(
          GpsDiagnosticEvent.keepaliveFix,
          message:
              'Keepalive após silêncio do stream · acc=${pos.accuracy.toStringAsFixed(0)}m',
        ));
        _onPosition(pos);
      }
    });
  }

  void _stopBackgroundKeepalive() {
    _bgKeepalive?.cancel();
    _bgKeepalive = null;
  }

  /// Após tela apagada o Android pode silenciar o stream — força fix + reinicia.
  Future<void> _reacquireGps() async {
    if (!_running || _finishing) return;
    final current = await GpsService.instance.getCurrentFix(
      timeLimit: const Duration(seconds: 12),
    );
    if (!_running) return;
    if (current != null) {
      _onPosition(current);
      if (mounted) {
        setState(() {
          _gpsLost = false;
          _gpsStatus = _engine.isPaused
              ? (_manualPaused
                  ? 'Pausado — toque em Retomar'
                  : 'Auto-pause — ande para continuar'.tr)
              : 'GPS retomado — {0} pontos'.trf({'0': _engine.acceptedPoints.length});
        });
      }
    }
    if (!_running || _finishing) return;
    await _restartGpsStreamOnly();
  }

  Future<void> _loadWorkout() async {
    final showSpinner = !_running && _workout == null;
    setState(() {
      if (showSpinner) _loading = true;
      _error = null;
      _workoutNotice = null;
    });
    try {
      CardioWorkout? workout;
      String? notice;
      try {
        workout = await CardioService.instance.getActiveWorkout();
      } catch (_) {
        workout = await CardioWorkoutCache.instance.load();
        if (workout != null) {
          notice = 'Plano do coach carregado localmente (sem conexão com o servidor)'.tr;
        }
      }
      if (workout == null || workout.intervals.isEmpty) {
        final cached = await CardioWorkoutCache.instance.load();
        if (cached != null && cached.intervals.isNotEmpty) {
          workout = cached;
          notice ??= 'Usando último plano salvo neste aparelho'.tr;
        }
      }
      try {
        await _reloadAthleteMetrics();
      } catch (_) {}
      _outdoorGoal = await OutdoorGoalStore.instance.load();
      try {
        _coachWorkouts = await CardioService.instance.listWorkouts();
      } catch (_) {
        _coachWorkouts = await CardioWorkoutLibrary.instance.listAll();
      }
      if (workout != null &&
          workout.intervals.isNotEmpty &&
          _outdoorGoal.mode == OutdoorGoalMode.free) {
        _outdoorGoal = _outdoorGoal.copyWith(mode: OutdoorGoalMode.coach);
      }
      _gpsConfig = await GpsConfigStore.instance.load();
      _autoPauseEnabled = _gpsConfig.autoPauseEnabled;
      _engine.applyConfig(_gpsConfig);
      // Remote defaults (best-effort).
      try {
        final remote = await AuthService.instance.get('/api/student/gps-config');
        _gpsConfig = await GpsConfigStore.instance.applyRemote(remote);
        _autoPauseEnabled = _gpsConfig.autoPauseEnabled;
        _engine.applyConfig(_gpsConfig);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _applyWorkout(workout, notice: notice);
        _loading = false;
      });
      await _offerResumeIfNeeded();
    } on SessionExpiredException {
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(e);
      });
      await _offerResumeIfNeeded();
    }
  }

  void _applyWorkout(CardioWorkout? workout, {String? notice}) {
    final intervals = workout?.intervals ?? [];
    _workout = workout;
    _intervals = intervals;
    _phaseIndex = 0;
    _phaseRemaining = intervals.isNotEmpty ? intervals.first.durationSec : 0;
    _workoutNotice = notice;
  }

  void _restoreIntervalsFromSnapshot(ActiveRunSnapshot snapshot) {
    if (snapshot.intervalsJson == null || snapshot.intervalsJson!.isEmpty) {
      return;
    }
    final intervals = parseIntervals(snapshot.intervalsJson);
    if (intervals.isEmpty) return;
    _intervals = intervals;
    if (_workout == null && snapshot.workoutId != null) {
      _workout = CardioWorkout(
        id: snapshot.workoutId!,
        title: 'Treino outdoor'.tr,
        type: 'INTERVAL',
        intervals: intervals,
      );
    }
    _phaseIndex = snapshot.phaseIndex.clamp(0, intervals.length - 1);
  }

  String? _intervalsJsonForSnapshot() {
    if (_intervals.isEmpty) return null;
    return jsonEncode(
      _intervals
          .map((i) => {'phase': i.phase, 'durationSec': i.durationSec})
          .toList(),
    );
  }

  bool _looksLikeNetworkError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('socket') ||
        lower.contains('timed out') ||
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection refused') ||
        lower.contains('clientexception');
  }

  Future<void> _emitDiagnostic(
    GpsDiagnosticEvent type, {
    String? message,
    double? accuracy,
  }) async {
    await GpsDiagnosticStore.instance.add(
      GpsDiagnosticEventRecord(
        eventType: type,
        timestamp: DateTime.now(),
        message: message,
        latitude: _engine.liveLatitude,
        longitude: _engine.liveLongitude,
        accuracy: accuracy ?? _engine.lastRawAccuracy,
        clientSessionId: _clientSessionId,
      ),
    );
  }

  Future<void> _emitStartupDiagnostics() async {
    try {
      final snap = await LocationPermissionHelper.debugPermissionSnapshot();
      if (snap['battery'] == 'optimized') {
        await _emitDiagnostic(
          GpsDiagnosticEvent.batteryOptimization,
          message: 'Otimização de bateria ativa — GPS com tela apagada pode falhar',
        );
      }
      if (snap['powerSaver'] == 'on') {
        await _emitDiagnostic(
          GpsDiagnosticEvent.powerSaverMode,
          message: 'Economia de energia do sistema ligada — GPS em background degradado',
        );
      }
      final level = int.tryParse(snap['batteryLevel'] ?? '');
      if (level != null && level <= 15) {
        await _emitDiagnostic(
          GpsDiagnosticEvent.lowBattery,
          message: 'Bateria em {0}%'.trf({'0': level}),
        );
      }
      final perm = snap['location'] ?? '';
      if (perm.contains('denied') || perm.contains('Denied')) {
        await _emitDiagnostic(
          GpsDiagnosticEvent.permissionDenied,
          message: 'Permissão: {0}'.trf({'0': perm}),
        );
      } else if (perm == 'whileInUse') {
        await _emitDiagnostic(
          GpsDiagnosticEvent.backgroundRestricted,
          message: 'Só while-in-use — peça "sempre permitir" para tela apagada',
        );
      }
    } catch (_) {}
  }

  int get _liveCalories {
    return CaloriesService.instance.cardioKcal(
      weightKg: _weightKg,
      avgSpeedKmh: _engine.averageSpeedKmh,
      elapsedMs: _elapsed * 1000,
      distanceMeters: _engine.distanceMeters,
    );
  }

  Future<void> _offerResumeIfNeeded() async {
    final snapshot = await ActiveRunStore.instance.load();
    if (snapshot == null || !mounted || _running) return;

    final age = DateTime.now().difference(snapshot.startedAt);
    if (age > const Duration(hours: 12)) {
      await ActiveRunStore.instance.clear();
      return;
    }

    if (widget.autoResume) {
      await _resumeFromSnapshot(snapshot);
      return;
    }

    final resume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Corrida em andamento'.tr),
        content: Text(
          'Há um treino interrompido '
          '(${(snapshot.distanceMeters / 1000).toStringAsFixed(2)} km, '
          '${_fmt(snapshot.movingElapsedSec > 0 ? snapshot.movingElapsedSec : snapshot.elapsedSec)}).\n\n'
          'Deseja continuar o monitoramento?'.tr,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Descartar'.tr),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Continuar'.tr),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (resume == true) {
      await _resumeFromSnapshot(snapshot);
    } else {
      await ActiveRunStore.instance.clear();
    }
  }

  Future<void> _resumeFromSnapshot(ActiveRunSnapshot snapshot) async {
    if (!await LocationPermissionHelper.ensureTrackingPermissions(context)) {
      return;
    }

    _engine.restore(
      points: snapshot.points,
      distanceMeters: snapshot.distanceMeters,
      estimatedGapMeters: snapshot.estimatedGapMeters,
      elevationGainMeters: snapshot.elevationGainMeters,
      movingElapsedSec: snapshot.movingElapsedSec > 0
          ? snapshot.movingElapsedSec
          : snapshot.elapsedSec,
      pausedSec: snapshot.pausedSec,
      pauseCount: snapshot.pauseCount,
      splits: snapshot.splits,
      autoPaused: snapshot.autoPaused,
      manualPaused: snapshot.manualPaused,
      runStartedAt: snapshot.startedAt,
    );
    _laps.rebuildFrom(
      snapshot.points
          .map((p) => LatLng(p.latitude, p.longitude))
          .toList(),
    );
    _lastLapToast = _laps.completedLaps.length;

    _restoreIntervalsFromSnapshot(snapshot);

    setState(() {
      _clientSessionId = snapshot.clientSessionId;
      _session = snapshot.serverSessionId != null
          ? CardioSession(id: snapshot.serverSessionId!)
          : null;
      _running = true;
      _distance = snapshot.distanceMeters;
      _estimatedGap = snapshot.estimatedGapMeters;
      _elapsed = _engine.movingElapsedSec;
      _autoPaused = snapshot.autoPaused;
      _manualPaused = snapshot.manualPaused;
      _phaseIndex = snapshot.phaseIndex.clamp(
        0,
        _intervals.isEmpty ? 0 : _intervals.length - 1,
      );
      _startedAt = snapshot.startedAt;
      _gpsStatus = snapshot.manualPaused
          ? 'Pausado — toque em Retomar'
          : 'Retomando GPS...'.tr;
      _gpsLost = false;
      _lastCloudSeq = snapshot.points.isEmpty ? 0 : snapshot.points.last.sequenceNum + 1;
    });

    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _syncFromWallClock(),
    );
    _startGpsWatchdog();
    _startMotionSensor();
    await _startGpsTracking();
  }

  LocationSettings get _locationSettings {
    final calories = _liveCalories;
    final notifText = OutdoorWorkoutService.instance.formatNotificationText(
      paused: _engine.isPaused,
      manualPaused: _manualPaused,
      distanceMeters: _distance,
      paceSecPerKm: _engine.currentPaceSecPerKm,
      speedKmh: _engine.displaySpeedKmh,
      calories: calories,
      elapsedSec: _elapsed,
    );

    return GpsService.instance.buildSettings(
      notificationTitle: _engine.isPaused
          ? 'Corrida pausada'
          : 'Corrida em andamento'.tr,
      notificationText: notifText,
      backgroundMode: _inBackground,
    );
  }

  Future<void> _startGpsTracking() async {
    setState(() {
      _gpsStatus = 'Buscando sinal GPS...'.tr;
      _gpsLost = false;
    });
    final current = await GpsService.instance.getCurrentFix();
    if (current != null) {
      _onPosition(current);
      if (mounted && !_gpsLost) {
        setState(() => _gpsStatus = 'GPS ok — pode apagar a tela'.tr);
      }
    } else if (mounted) {
      setState(
        () => _gpsStatus =
            'Sem fix ainda — mantenha o GPS ligado e vá para área aberta'.tr,
      );
    }

    await _gpsSub?.cancel();
    _gpsSub = GpsService.instance.listen(
      settings: _locationSettings,
      onPosition: _onPosition,
      onError: (Object err) {
        if (mounted) {
          setState(() => _gpsStatus = 'Erro no GPS: {0}'.trf({'0': err}));
        }
      },
    );
  }

  void _startGpsWatchdog() {
    _gpsWatchdog?.cancel();
    _gpsWatchdog = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_running || _finishing) return;
      final lost = !_engine.hasGpsSignal;
      final pausedChanged = _autoPaused != _engine.autoPaused ||
          _manualPaused != _engine.manualPaused;
      if ((lost != _gpsLost || pausedChanged) && mounted) {
        if (lost && !_wasGpsLost) {
          unawaited(_emitDiagnostic(
            GpsDiagnosticEvent.gpsLost,
            message: 'Sinal GPS fraco ou ausente'.tr,
          ));
        } else if (!lost && _wasGpsLost) {
          unawaited(_emitDiagnostic(
            GpsDiagnosticEvent.gpsRecovered,
            message: 'Sinal GPS recuperado'.tr,
          ));
        }
        _wasGpsLost = lost;
        setState(() {
          _gpsLost = lost && !_engine.isPaused;
          _autoPaused = _engine.autoPaused;
          _manualPaused = _engine.manualPaused;
          _gpsStatus = _engine.manualPaused
              ? 'Pausado — toque em Retomar'
              : _engine.autoPaused
                  ? 'Auto-pause — ande para continuar'
                  : lost
                      ? 'Aguardando fix GPS (sinal fraco ou tela apagada)...'
                      : 'GPS ok — {0} pontos'.trf({'0': _engine.acceptedPoints.length});
        });
      }
    });
  }

  void _startClocks() {
    _startedAt = DateTime.now();
    _elapsed = 0;
    _phaseIndex = 0;
    _phaseRemaining = _useLoopingIntervals
        ? _outdoorGoal.walkSec
        : (_intervals.isNotEmpty ? _intervals.first.durationSec : 0);
    _matchedRoute = [];
    _snappedLive = null;
    _lastMatchedPointCount = 0;
    _lastMatchAt = null;
    _lastLapToast = 0;
    _poorAccuracyStreak = 0;
    _laps.reset();
    _engine.markRunStarted(_startedAt!);
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _syncFromWallClock(),
    );
    _startGpsWatchdog();
    _startMotionSensor();
    unawaited(_emitStartupDiagnostics());
  }

  void _syncFromWallClock() {
    if (!_running || _finishing) return;
    _engine.tickMovingTime(DateTime.now());

    final elapsed = _engine.movingElapsedSec;
    if (elapsed < 0) return;

    var phaseIndex = _phaseIndex;
    var phaseRemaining = _phaseRemaining;
    var phaseChanged = false;

    if (_useCoachIntervals && !_engine.isPaused) {
      var cursor = elapsed;
      var finished = true;
      for (var i = 0; i < _intervals.length; i++) {
        final dur = _intervals[i].durationSec;
        if (cursor < dur) {
          phaseIndex = i;
          phaseRemaining = dur - cursor;
          finished = false;
          break;
        }
        cursor -= dur;
      }
      if (finished) {
        if (!_finishing) {
          unawaited(CardioFeedback.playFinish());
          unawaited(_finish(auto: true));
        }
        return;
      }
      if (phaseIndex != _phaseIndex) {
        phaseChanged = true;
      }
    } else if (_useLoopingIntervals && !_engine.isPaused) {
      final walkSec = _outdoorGoal.walkSec;
      final runSec = _outdoorGoal.runSec;
      final next = LoopingIntervals.phaseAt(
        elapsedSec: elapsed,
        walkSec: walkSec,
        runSec: runSec,
      );
      phaseRemaining = LoopingIntervals.remainingSec(
        elapsedSec: elapsed,
        walkSec: walkSec,
        runSec: runSec,
      );
      phaseIndex = next.isRun ? 1 : 0;
      if (phaseIndex != _phaseIndex) {
        phaseChanged = true;
      }
    }

    if (!mounted) return;
    // Tempo real: atualiza tempo + distância/velocidade ao vivo a cada tick.
    setState(() {
      _elapsed = elapsed;
      _distance = _engine.distanceMeters;
      _estimatedGap = _engine.estimatedGapMeters;
      _autoPaused = _engine.autoPaused;
      _manualPaused = _engine.manualPaused;
      _phaseIndex = phaseIndex;
      _phaseRemaining = phaseRemaining;
    });
    if (phaseChanged) {
      final phase = _useLoopingIntervals
          ? LoopingIntervals.phaseAt(
              elapsedSec: elapsed,
              walkSec: _outdoorGoal.walkSec,
              runSec: _outdoorGoal.runSec,
            )
          : _intervals[phaseIndex];
      unawaited(CardioFeedback.playPhase(phase.phase));
    }
    _checkPersonalGoal();
    if (checkpointDue(lastSec: _lastPersistElapsedSec, nowSec: elapsed, everySec: 10)) {
      _lastPersistElapsedSec = elapsed;
      unawaited(_persistActiveRun());
    }
    if (checkpointDue(lastSec: _lastCloudElapsedSec, nowSec: elapsed, everySec: 30)) {
      _lastCloudElapsedSec = elapsed;
      unawaited(_cloudBackup());
    }
  }

  Future<void> _persistActiveRun({bool force = false}) async {
    if (!_running || _clientSessionId == null || _startedAt == null) return;
    await ActiveRunStore.instance.save(
      ActiveRunSnapshot(
        clientSessionId: _clientSessionId!,
        serverSessionId: _session?.id,
        workoutId: _workout?.id,
        intervalsJson: _intervalsJsonForSnapshot(),
        startedAt: _startedAt!,
        distanceMeters: _distance,
        estimatedGapMeters: _estimatedGap,
        elevationGainMeters: _engine.elevationGainMeters,
        elapsedSec: _elapsed,
        movingElapsedSec: _engine.movingElapsedSec,
        phaseIndex: _phaseIndex,
        autoPaused: _engine.autoPaused,
        manualPaused: _engine.manualPaused,
        pausedSec: _engine.pausedSec,
        pauseCount: _engine.pauseCount,
        points: _engine.acceptedPoints,
        splits: _engine.splits,
      ),
      force: force,
    );
  }

  Future<void> _cloudBackup() async {
    final session = _session;
    if (session == null || !_running) return;
    final now = DateTime.now();
    if (_lastCloudBackupAt != null &&
        now.difference(_lastCloudBackupAt!) < const Duration(seconds: 25)) {
      return;
    }
    final pending = _engine.acceptedPoints
        .where((p) => p.sequenceNum >= _lastCloudSeq)
        .map((p) => p.toJson())
        .toList();
    if (pending.isEmpty) return;
    // API limita a 500 pontos por request.
    final chunk = pending.take(500).toList();
    try {
      await CardioService.instance.backupRoutePoints(
        sessionId: session.id,
        points: chunk,
      );
      _lastCloudSeq = (chunk.last['sequenceNum'] as num).toInt() + 1;
      _lastCloudBackupAt = now;
    } catch (_) {
      // Best-effort — local + sync final cobrem falhas.
    }
  }

  void _selectCoachWorkout(CardioWorkout workout) {
    setState(() {
      _applyWorkout(workout);
      _outdoorGoal = _outdoorGoal.copyWith(mode: OutdoorGoalMode.coach);
    });
    unawaited(CardioWorkoutLibrary.instance.saveOne(workout));
  }

  Future<bool> _ensureOnlineIfRequired() async {
    if (!await OnlineAuthGate.instance.requiresOnlineReconnect()) {
      return true;
    }
    if (!mounted) return false;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const OnlineReconnectScreen()),
    );
    return result == true || !(await OnlineAuthGate.instance.requiresOnlineReconnect());
  }

  Future<void> _start() async {
    if (_running || _finishing || _starting) return;
    setState(() => _starting = true);
    try {
      if (!await _ensureOnlineIfRequired()) return;
      await _reloadAthleteMetrics();
      await OutdoorGoalStore.instance.save(_outdoorGoal);
      _goalReachedNotified = false;
      if (!mounted) return;
      if (!await LocationPermissionHelper.ensureTrackingPermissions(context)) {
        return;
      }
      if (!mounted) return;
      final energyFlow =
          await LocationPermissionHelper.promptEnergyForWorkout(context);
      if (!mounted) return;

      setState(() {
        _error = null;
        _finishing = false;
        _energyThreat = energyFlow.status;
        _askedToDisablePowerSaver = energyFlow.askedToDisablePowerSaver;
        _energyBannerDismissed = false;
      });

      _clientSessionId = const Uuid().v4();
      _engine.reset();
      _engine.applyConfig(_gpsConfig.copyWith(autoPauseEnabled: _autoPauseEnabled));
      _engine.setAutoPauseEnabled(_autoPauseEnabled);
      _wasGpsLost = false;
      _lastCloudSeq = 0;
      _lastCloudBackupAt = null;
      await ActiveRunStore.instance.clear();

      try {
        final session = await CardioService.instance.startSession(
          workoutId: _workout?.id,
          clientSessionId: _clientSessionId!,
        );
        if (!mounted) return;

        setState(() {
          _session = session;
          _running = true;
          _distance = 0;
          _estimatedGap = 0;
          _gpsLost = false;
          _autoPaused = false;
          _manualPaused = false;
        });

        await _playStartCue();
        _startClocks();
        await _persistActiveRun(force: true);
        await _startGpsTracking();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('GPS em segundo plano ativo — pode apagar a tela'.tr),
            duration: const Duration(seconds: 3),
          ),
        );
      } on SessionExpiredException {
        if (!mounted) return;
        setState(() => _error = 'Sessão expirada. Faça login novamente.'.tr);
      } catch (e) {
        final msg = e is Exception
            ? e.toString().replaceFirst('Exception: ', '')
            : '$e';
        if (!_looksLikeNetworkError(msg)) {
          if (!mounted) return;
          setState(() => _error = msg);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
          return;
        }
        if (!mounted) return;
        setState(() {
          _session = null;
          _running = true;
          _distance = 0;
          _estimatedGap = 0;
          _gpsLost = false;
          _autoPaused = false;
          _manualPaused = false;
        });
        await _playStartCue();
        _startClocks();
        await _persistActiveRun(force: true);
        await _startGpsTracking();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Sem conexão com o servidor — GPS ativo; sincroniza ao finalizar'.tr,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _playStartCue() async {
    if (_useCoachIntervals) {
      await CardioFeedback.playPhase(_intervals.first.phase);
    } else if (_useLoopingIntervals) {
      await CardioFeedback.playPhase('WALK');
    } else {
      await CardioFeedback.playBeeps(1);
    }
  }

  void _onPosition(Position pos) {
    if (!_running) return;
    _engine.tickMovingTime(DateTime.now());
    final wasPaused = _engine.isPaused;
    final result = _engine.process(pos);

    // Heading: estilo Google Maps — a bússola (orientação do celular) manda.
    // GPS course só preenche se a bússola ainda não entregou nada.
    final gpsHeading = pos.heading;
    final gpsHeadingOk =
        !gpsHeading.isNaN && gpsHeading >= 0 && gpsHeading <= 360;
    if (gpsHeadingOk &&
        _engine.displaySpeedKmh >= 1.2 &&
        _headingDegrees == null) {
      _headingDegrees = gpsHeading;
    }

    _distance = _engine.distanceMeters;
    _estimatedGap = _engine.estimatedGapMeters;
    // Salva também a cada ponto de GPS (o store limita a 1 save a cada 3 s):
    // com a tela apagada o GPS continua chegando mesmo quando o relógio atrasa.
    unawaited(_persistActiveRun());

    // Accuracy ruim em rajada → telemetria (ajuda a ver falha com tela apagada).
    final acc = pos.accuracy.isNaN ? 99.0 : pos.accuracy;
    if (acc > 35) {
      _poorAccuracyStreak++;
      if (_poorAccuracyStreak >= 6) {
        final now = DateTime.now();
        if (_lastPoorAccuracyDiagAt == null ||
            now.difference(_lastPoorAccuracyDiagAt!) >=
                const Duration(seconds: 45)) {
          _lastPoorAccuracyDiagAt = now;
          unawaited(_emitDiagnostic(
            GpsDiagnosticEvent.poorAccuracy,
            message:
                'Accuracy ${acc.toStringAsFixed(0)}m ×$_poorAccuracyStreak'
                '${_inBackground ? ' (tela apagada)' : ''}',
            accuracy: acc,
          ));
        }
      }
    } else {
      _poorAccuracyStreak = 0;
    }

    if (result.accepted && result.point != null && !result.isPaused) {
      final beforeLaps = _laps.completedLaps.length;
      _laps.addPoint(LatLng(result.point!.latitude, result.point!.longitude));
      final afterLaps = _laps.completedLaps.length;
      if (afterLaps > beforeLaps && afterLaps != _lastLapToast) {
        _lastLapToast = afterLaps;
        _lastSplitToast = 'Volta {0} concluída'.trf({'0': afterLaps});
        unawaited(CardioFeedback.playBeeps(2));
      }
    }

    if (result.newSplit != null) {
      final s = result.newSplit!;
      _lastSplitToast =
          'Km ${s.km}: ${GpsTrackingEngine.formatPace(s.paceSecPerKm)}';
      unawaited(CardioFeedback.playBeeps(1));
    }

    if (!mounted) return;
    // Todo o painel em tempo real a cada fix GPS (~200 ms).
    setState(() {
      _elapsed = _engine.movingElapsedSec.clamp(0, 86400 * 7);
      _gpsLost = false;
      _autoPaused = result.autoPaused;
      _manualPaused = result.manualPaused;
      if (result.manualPaused) {
        _gpsStatus = 'Pausado — toque em Retomar'.tr;
      } else if (result.autoPaused) {
        _gpsStatus = 'Auto-pause — ande para continuar'.tr;
      } else if (wasPaused && !result.isPaused) {
        _gpsStatus =
            'Retomado — {0} km/h'.trf({'0': _engine.displaySpeedKmh.toStringAsFixed(1)});
      } else if (_engine.acceptedPoints.length < 2) {
        _gpsStatus = _engine.weakGpsSignal
            ? 'GPS fraco — vá para área aberta (dentro de casa quase não funciona)'
            : 'GPS ok — pode apagar a tela'.tr;
      } else {
        final lapHint = _laps.lapCount >= 2 ? ' · {0} voltas'.trf({'0': _laps.lapCount}) : '';
        if (_engine.weakGpsSignal) {
          _gpsStatus =
              'GPS fraco (±${(_engine.lastRawAccuracy ?? 0).toStringAsFixed(0)} m) — '
              'km/rota só contam com sinal melhor$lapHint';
        } else {
          _gpsStatus =
              '${_engine.displaySpeedKmh.toStringAsFixed(1)} km/h · '
              'ritmo ${GpsTrackingEngine.formatPace(_engine.currentPaceSecPerKm)} · '
              '${_engine.acceptedPoints.length} pts$lapHint';
        }
      }
    });

    // Persistência em background, não a cada fix (evita travar a UI).
    final now = DateTime.now();
    if (_lastPersistAt == null ||
        now.difference(_lastPersistAt!) >= const Duration(seconds: 5)) {
      _lastPersistAt = now;
      unawaited(_persistActiveRun());
    }
    // Com voltas ativas o traço colorido prevalece; OSRM ainda ajuda na 1ª volta.
    if (_laps.lapCount < 2) {
      unawaited(_refreshMapMatching());
    }
  }

  Future<void> _restartGpsStreamOnly() async {
    if (!_running || _finishing) return;
    await _gpsSub?.cancel();
    _gpsSub = GpsService.instance.listen(
      settings: _locationSettings,
      onPosition: _onPosition,
      onError: (Object err) {
        if (mounted) {
          setState(() => _gpsStatus = 'Erro no GPS: {0}'.trf({'0': err}));
        }
      },
    );
  }

  void _toggleManualPause() {
    if (!_running || _finishing) return;
    _engine.toggleManualPause();
    setState(() {
      _manualPaused = _engine.manualPaused;
      _autoPaused = _engine.autoPaused;
      _gpsLost = false;
      _gpsStatus = _manualPaused
          ? 'Pausado — toque em Retomar'
          : 'Retomado — continue o treino'.tr;
    });
    unawaited(_persistActiveRun(force: true));
    unawaited(CardioFeedback.playBeeps(1));
  }

  void _startMotionSensor() {
    _accelSub?.cancel();
    _compassSub?.cancel();
    try {
      _accelSub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 200),
      ).listen((e) {
        if (!_running || _finishing) return;
        _engine.notePhoneAcceleration(e.x, e.y, e.z);
      });
    } catch (_) {}
    try {
      CompassHeadingService.instance.start();
      _compassSub = CompassHeadingService.instance.stream.listen((h) {
        if (!_running || _finishing) return;
        // Fusão gyro+mag já filtra tremor; deadband baixo só evita rebuilds.
        final next = h;
        if (_headingDegrees == null ||
            _headingDeltaAbs(_headingDegrees!, next) > 0.4) {
          if (mounted) setState(() => _headingDegrees = next);
        }
      });
    } catch (_) {}
  }

  static double _headingDeltaAbs(double a, double b) {
    var d = (b - a).abs() % 360.0;
    if (d > 180) d = 360 - d;
    return d;
  }

  void _stopMotionSensor() {
    _accelSub?.cancel();
    _accelSub = null;
    _compassSub?.cancel();
    _compassSub = null;
    CompassHeadingService.instance.stop();
  }

  Future<void> _export(String format) async {
    final points = _engine.acceptedPoints;
    if (points.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sem pontos GPS para exportar'.tr)),
      );
      return;
    }
    final title = _workout?.title ?? 'Treino outdoor'.tr;
    final started = _startedAt ?? points.first.recordedAt;
    try {
      if (format == 'gpx') {
        await RunExportService.instance.shareGpx(
          points: points,
          title: title,
          startedAt: started,
          distanceMeters: _distance + _estimatedGap,
          elevationGainMeters: _engine.elevationGainMeters,
        );
      } else {
        await RunExportService.instance.shareTcx(
          points: points,
          title: title,
          startedAt: started,
          elapsedSec: _engine.movingElapsedSec,
          distanceMeters: _distance + _estimatedGap,
          elevationGainMeters: _engine.elevationGainMeters,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao exportar: {0}'.trf({'0': errorText(e)}))),
      );
    }
  }

  Future<void> _finish({bool auto = false}) async {
    if (_finishing) return;
    _finishing = true;
    _stopMotionSensor();
    _stopBackgroundKeepalive();
    await _gpsSub?.cancel();
    _gpsSub = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    _gpsWatchdog?.cancel();
    _gpsWatchdog = null;

    _elapsed = _engine.movingElapsedSec.clamp(0, 86400 * 7);

    if (mounted) {
      setState(() => _running = false);
    }

    // Fecha o último intervalo de pausa/movimento antes de enviar.
    _engine.tickMovingTime(DateTime.now());
    _elapsed = _engine.movingElapsedSec.clamp(0, 86400 * 7);

    final totalDistance = _distance; // km oficial (sem gap inventado)
    final avgSpeedKmh = _engine.averageSpeedKmh > 0
        ? _engine.averageSpeedKmh
        : (_elapsed > 0 ? (totalDistance / 1000) / (_elapsed / 3600) : 0.0);
    final elapsedMs = _elapsed * 1000;
    final pausedMs = _engine.pausedMs;
    final pauseCount = _engine.pauseCount;
    final caloriesKcal = CaloriesService.instance.cardioKcal(
      weightKg: _weightKg,
      avgSpeedKmh: avgSpeedKmh,
      elapsedMs: elapsedMs,
      distanceMeters: totalDistance,
    );
    final points = _engine.pointsForSync();

    if (totalDistance < 20) {
      await ActiveRunStore.instance.clear();
      if (_session != null) {
        try {
          await CardioService.instance.completeSession(
            sessionId: _session!.id,
            distanceMeters: totalDistance,
            avgSpeedKmh: avgSpeedKmh,
            elapsedMs: elapsedMs,
            pausedMs: pausedMs,
            pauseCount: pauseCount,
            caloriesKcal: 0,
            points: points,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Treino não contabilizado — sem deslocamento suficiente.'.tr,
          ),
        ),
      );
      setState(() {
        _session = null;
        _running = false;
        _finishing = false;
      });
      return;
    }
    final quality = GpsQualityService.instance.evaluate(
      acceptedPoints: _engine.acceptedPoints,
      rejectCounts: Map.of(_engine.rejectCounts),
      gpsGapSec: _engine.gpsGapSec,
    );

    // Oferece exportação antes de sair.
    if (mounted && points.length >= 2) {
      final export = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Treino finalizado'.tr),
          content: Text(
            'GPS: ${quality.display}\n'
            'Estimativa: $caloriesKcal kcal\n\n'
            'Deseja exportar a rota (GPX/TCX)?'.tr,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Agora não'.tr),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'gpx'),
              child: const Text('GPX'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'tcx'),
              child: const Text('TCX'),
            ),
          ],
        ),
      );
      if (export != null) {
        await _export(export);
      }
    }

    try {
      if (_session != null) {
        await CardioService.instance.completeSession(
          sessionId: _session!.id,
          distanceMeters: totalDistance,
          avgSpeedKmh: avgSpeedKmh,
          elapsedMs: elapsedMs,
          pausedMs: pausedMs,
          pauseCount: pauseCount,
          caloriesKcal: caloriesKcal,
          gpsQualityScore: quality.score,
          gpsQualityLabel: quality.label,
          gpsAlgorithmVersion: _gpsConfig.gpsAlgorithmVersion,
          filterVersion: _gpsConfig.filterVersion,
          kalmanVersion: _gpsConfig.kalmanVersion,
          distanceVersion: _gpsConfig.distanceVersion,
          caloriesVersion: _gpsConfig.caloriesVersion,
          gpsConfigSnapshot: jsonEncode(_gpsConfig.toJson()),
          points: points,
        );
      } else {
        final payload = {
          'clientSessionId': _clientSessionId ?? const Uuid().v4(),
          'workoutId': _workout?.id,
          'startedAt': (_startedAt ?? DateTime.now()).toUtc().toIso8601String(),
          'completedAt': DateTime.now().toUtc().toIso8601String(),
          'distanceMeters': totalDistance,
          'avgSpeedKmh': avgSpeedKmh,
          'elapsedMs': elapsedMs,
          'pausedMs': pausedMs,
          'pauseCount': pauseCount,
          'caloriesKcal': caloriesKcal,
          'gpsQualityScore': quality.score,
          'gpsQualityLabel': quality.label,
          'gpsAlgorithmVersion': _gpsConfig.gpsAlgorithmVersion,
          'filterVersion': _gpsConfig.filterVersion,
          'kalmanVersion': _gpsConfig.kalmanVersion,
          'distanceVersion': _gpsConfig.distanceVersion,
          'caloriesVersion': _gpsConfig.caloriesVersion,
          'gpsConfigSnapshot': jsonEncode(_gpsConfig.toJson()),
          'points': points,
          if (_estimatedGap > 0) 'estimatedGapMeters': _estimatedGap,
        };
        try {
          await AuthService.instance.post('/api/student/sync', {
            'measurements': [],
            'cardioSessions': [payload],
          });
        } catch (_) {
          await SyncService.instance.queue('cardio_session', payload);
          await ActiveRunStore.instance.clear();
          if (!mounted) return;
          await LocationPermissionHelper.promptRestorePowerSaverIfNeeded(
            context,
            askedToDisablePowerSaver: _askedToDisablePowerSaver,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Salvo offline — sincronize depois'.tr)),
          );
          _finishing = false;
          return;
        }
      }
      await ActiveRunStore.instance.clear();
      // Health opt-in + compartilhar resumo (best-effort).
      try {
        await HealthSyncService.instance.load();
        await HealthSyncService.instance.syncCompletedSession(
          CardioSession(
            id: _session?.id ?? _clientSessionId ?? '',
            workoutTitle: _workout?.title ?? 'Treino outdoor'.tr,
            startedAt: _startedAt,
            completedAt: DateTime.now(),
            distanceMeters: totalDistance,
            avgSpeedKmh: avgSpeedKmh,
            elapsedMs: elapsedMs,
            caloriesKcal: caloriesKcal,
            gpsQualityScore: quality.score,
            gpsQualityLabel: quality.label,
            routePoints: _engine.acceptedPoints,
          ),
        );
      } catch (_) {}
      if (!mounted) return;
      await LocationPermissionHelper.promptRestorePowerSaverIfNeeded(
        context,
        askedToDisablePowerSaver: _askedToDisablePowerSaver,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auto
                ? 'Intervalos concluídos — treino sincronizado!'
                : 'Treino sincronizado na nuvem!'.tr,
          ),
          action: SnackBarAction(
            label: 'Compartilhar'.tr,
            onPressed: () {
              unawaited(
                ActivityShareService.instance.shareSummary(
                  title: _workout?.title ?? 'Treino outdoor'.tr,
                  distanceMeters: totalDistance,
                  elapsedMs: elapsedMs,
                  avgSpeedKmh: avgSpeedKmh,
                  caloriesKcal: caloriesKcal,
                  gpsQualityScore: quality.score,
                  gpsQualityLabel: quality.label,
                  completedAt: DateTime.now(),
                ),
              );
            },
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      final payload = {
        'clientSessionId': _clientSessionId ?? const Uuid().v4(),
        'workoutId': _workout?.id,
        'startedAt': (_startedAt ?? DateTime.now()).toUtc().toIso8601String(),
        'completedAt': DateTime.now().toUtc().toIso8601String(),
        'distanceMeters': totalDistance,
        'avgSpeedKmh': avgSpeedKmh,
        'elapsedMs': elapsedMs,
        'pausedMs': pausedMs,
        'pauseCount': pauseCount,
        'caloriesKcal': caloriesKcal,
        'points': points,
        if (_estimatedGap > 0) 'estimatedGapMeters': _estimatedGap,
      };
      await SyncService.instance.queue('cardio_session', payload);
      await ActiveRunStore.instance.clear();
      if (!mounted) return;
      await LocationPermissionHelper.promptRestorePowerSaverIfNeeded(
        context,
        askedToDisablePowerSaver: _askedToDisablePowerSaver,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Salvo offline — sincronize depois'.tr)),
      );
    } finally {
      _finishing = false;
    }
  }

  String _fmt(int s) {
    final m = s ~/ 60;
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  CardioInterval? get _currentPhase {
    if (_useLoopingIntervals) {
      return LoopingIntervals.phaseAt(
        elapsedSec: _elapsed,
        walkSec: _outdoorGoal.walkSec,
        runSec: _outdoorGoal.runSec,
      );
    }
    if (_useCoachIntervals && _phaseIndex < _intervals.length) {
      return _intervals[_phaseIndex];
    }
    return null;
  }

  String _subtitleForGoal() {
    return switch (_outdoorGoal.mode) {
      OutdoorGoalMode.coach => _intervals.isNotEmpty
          ? (_workout?.intervalsSummary.isNotEmpty == true
              ? _workout!.intervalsSummary
              : '{0} fases · plano do coach'.trf({'0': _intervals.length}))
          : 'Plano do coach indisponível — escolha distância ou calorias'.tr,
      OutdoorGoalMode.intervals => _outdoorGoal.label,
      OutdoorGoalMode.distanceKm =>
        'Meta: ${_outdoorGoal.targetKm?.toStringAsFixed(1) ?? '?'} km',
      OutdoorGoalMode.caloriesKcal => () {
          final kcal = _outdoorGoal.targetKcal;
          final km = kcal != null
              ? CalorieEstimator.kmForTargetCalories(
                  weightKg: _weightKg,
                  targetKcal: kcal,
                  assumedSpeedKmh: _outdoorGoal.assumedSpeedKmh,
                )
              : null;
          return 'Meta: {0} kcal'.trf({'0': kcal}) +
              (km != null ? ' (≈ ${km.toStringAsFixed(1)} km caminhando)' : '');
        }(),
      OutdoorGoalMode.free => _workout == null
          ? 'Modo livre — sem plano do coach'.tr
          : (_intervals.isEmpty
              ? 'Treino do coach — modo contínuo'
              : 'Plano do coach disponível — escolha "Coach" ou defina sua meta'.tr),
    };
  }

  Widget? _goalProgressCard() {
    if (!_running || !_outdoorGoal.hasNumericTarget) return null;
    final targetKm = _goalTargetKm;
    final progressKm = targetKm != null && targetKm > 0
        ? (_distance / 1000 / targetKm).clamp(0.0, 1.0)
        : null;
    final targetKcal = _outdoorGoal.mode == OutdoorGoalMode.caloriesKcal
        ? _outdoorGoal.targetKcal
        : null;
    final progressKcal = targetKcal != null && targetKcal > 0
        ? (_liveCalories / targetKcal).clamp(0.0, 1.0)
        : null;
    final targetMin = _outdoorGoal.mode == OutdoorGoalMode.intervals
        ? _outdoorGoal.targetMinutes
        : null;
    final progressMin = targetMin != null && targetMin > 0
        ? (_elapsed / (targetMin * 60)).clamp(0.0, 1.0)
        : null;
    final progress = progressKcal ?? progressKm ?? progressMin;
    if (progress == null) return null;

    final label = _outdoorGoal.mode == OutdoorGoalMode.caloriesKcal
        ? '$_liveCalories / $targetKcal kcal'
        : progressMin != null && progressKm == null
            ? '${_fmt(_elapsed)} / $targetMin min'
            : '${(_distance / 1000).toStringAsFixed(2)} / ${targetKm!.toStringAsFixed(1)} km';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Meta: {0}'.trf({'0': label}),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white12,
              color: progress >= 1 ? Colors.greenAccent : Colors.blueAccent,
            ),
          ),
        ],
      ),
    );
  }

  /// Cada rodada prescrita = 1 caminhada + 1 corrida (2 fases no app).
  String get _roundLabel {
    final paused = _manualPaused || _autoPaused ? ' · pausado' : '';
    if (_useLoopingIntervals) {
      final cycle = _outdoorGoal.walkSec + _outdoorGoal.runSec;
      final roundNum = cycle > 0 ? (_elapsed ~/ cycle) + 1 : 1;
      if (_outdoorGoal.targetKm != null && _outdoorGoal.targetKm! > 0) {
        return 'Rodada {0} · até {1} km{2}'.trf({'0': roundNum, '1': OutdoorGoal.formatKm(_outdoorGoal.targetKm!), '2': paused});
      }
      if (_outdoorGoal.targetMinutes != null && _outdoorGoal.targetMinutes! > 0) {
        return 'Rodada {0} · até {1} min{2}'.trf({'0': roundNum, '1': _outdoorGoal.targetMinutes, '2': paused});
      }
      return 'Rodada {0}{1}'.trf({'0': roundNum, '1': paused});
    }
    if (_intervals.isEmpty) return '';
    final totalRounds = (_intervals.length + 1) ~/ 2;
    final roundNum = (_phaseIndex ~/ 2) + 1;
    return 'Rodada {0} de {1}{2}'.trf({'0': roundNum, '1': totalRounds, '2': paused});
  }

  double get _avgSpeedKmh => _engine.averageSpeedKmh;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_running) {
      unawaited(_persistActiveRun(force: true));
    }
    _stopMotionSensor();
    _stopBackgroundKeepalive();
    _gpsSub?.cancel();
    _clockTimer?.cancel();
    _gpsWatchdog?.cancel();
    _mapMatching.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = _currentPhase;
    final title = _workout?.title ?? 'Corrida/caminhada livre'.tr;
    final mapPoints = _mapRoutePoints;
    final weakGps = _engine.weakGpsSignal;
    // Com GPS fraco a vel. instantânea mente — não mostra número louco.
    final currentSpeedLabel = (!_running ||
            (weakGps && _engine.displaySpeedKmh < 1.2))
        ? '--'
        : (weakGps && _engine.displaySpeedKmh > 8.0)
            ? '--'
            : _engine.displaySpeedKmh.toStringAsFixed(1);
    final currentPace = (!_running ||
            (weakGps && _engine.displaySpeedKmh < 1.2) ||
            (weakGps && _engine.displaySpeedKmh > 8.0))
        ? '--'
        : GpsTrackingEngine.formatPace(_engine.currentPaceSecPerKm);
    final avgPace = GpsTrackingEngine.formatPace(_engine.averagePaceSecPerKm);
    final avgSpeedLabel = _avgSpeedKmh > 0
        ? _avgSpeedKmh.toStringAsFixed(1)
        : '--';

    final expanded = _running && _mapExpanded;
    // Edge-to-edge no Android zera MediaQuery.padding; viewPadding (com
    // fallback) mantém Iniciar/Pausar/Finalizar acima da barra do sistema.
    final mq = MediaQuery.of(context);
    final bottomInset = [
      mq.viewPadding.bottom,
      mq.padding.bottom,
    ].fold<double>(0, (a, b) => a > b ? a : b);
    final liveLat = _running && _engine.hasLiveFix
        ? (_engine.liveTipReliable
            ? (_snappedLive?.latitude ?? _engine.liveLatitude)
            : _engine.liveLatitude)
        : null;
    final liveLng = _running && _engine.hasLiveFix
        ? (_engine.liveTipReliable
            ? (_snappedLive?.longitude ?? _engine.liveLongitude)
            : _engine.liveLongitude)
        : null;

    return PopScope(
      canPop: !expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && expanded) {
          setState(() => _mapExpanded = false);
        }
      },
      child: Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: expanded ? AppTheme.surfaceHigh : null,
      appBar: expanded
          ? null
          : AppBar(
              title: Text('Treino outdoor'.tr),
              actions: [
                if (!_running) const GuideHelpButton(GuideTip.cardio),
                if (_engine.acceptedPoints.isNotEmpty)
                  PopupMenuButton<String>(
                    tooltip: 'Exportar'.tr,
                    onSelected: (v) => unawaited(_export(v)),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'gpx', child: Text('Exportar GPX'.tr)),
                      PopupMenuItem(value: 'tcx', child: Text('Exportar TCX'.tr)),
                    ],
                    icon: const Icon(Icons.ios_share),
                  ),
                if (!_running)
                  IconButton(
                    onPressed: _loading ? null : _loadWorkout,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Atualizar treino'.tr,
                  ),
              ],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _subtitleForGoal(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    if (!_running) ...[
                      const SizedBox(height: 10),
                      OutdoorGoalPlanner(
                        weightKg: _weightKg,
                        heightCm: _heightCm,
                        usingDefaultWeight: _usingDefaultWeight,
                        hasCoachPlan: _intervals.isNotEmpty,
                        goal: _outdoorGoal,
                        onChanged: (g) => setState(() => _outdoorGoal = g),
                      ),
                    ],
                    if (_useAnyIntervals && !_running) ...[
                      const SizedBox(height: 10),
                      _IntervalPlanCard(
                        intervals: _useLoopingIntervals
                            ? [
                                CardioInterval(
                                  phase: 'WALK',
                                  durationSec: _outdoorGoal.walkSec,
                                ),
                                CardioInterval(
                                  phase: 'RUN',
                                  durationSec: _outdoorGoal.runSec,
                                ),
                              ]
                            : _intervals,
                        looping: _useLoopingIntervals,
                      ),
                    ],
                    if (_outdoorGoal.mode == OutdoorGoalMode.coach && !_running) ...[
                      const SizedBox(height: 10),
                      CoachWorkoutPicker(
                        workouts: _coachWorkouts,
                        selectedId: _workout?.id,
                        onSelected: _selectCoachWorkout,
                      ),
                    ],
                    if (_workoutNotice != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _workoutNotice!,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (_running) ...[
                      const SizedBox(height: 6),
                      if (_goalProgressCard() != null) _goalProgressCard()!,
                      Text(
                        _manualPaused
                            ? 'Pausado — o tempo em movimento está congelado'
                            : _autoPaused
                                ? 'Auto-pause ativo — ande para retomar'
                                : _gpsLost
                                    ? 'Sinal de GPS perdido. Tentando reconectar...'.tr
                                    : (_energyThreat?.threatensBackgroundGps ==
                                            true
                                        ? 'Economia ligada: com tela apagada a rota pode sair torta'
                                        : 'Pode apagar a tela — modo bolso ativo (GPS + nuvem)'.tr),
                        style: TextStyle(
                          color: _manualPaused ||
                                  _autoPaused ||
                                  _gpsLost ||
                                  (_energyThreat?.threatensBackgroundGps ==
                                      true)
                              ? Colors.orangeAccent
                              : Colors.lightGreenAccent,
                          fontSize: 12,
                        ),
                      ),
                      if (_energyThreat?.threatensBackgroundGps == true &&
                          !_energyBannerDismissed) ...[
                        const SizedBox(height: 8),
                        Material(
                          color: const Color(0x33F59E0B),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.battery_alert,
                                  color: Color(0xFFFBBF24),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _energyThreat!.shortWarning ??
                                        'Economia de energia pode atrapalhar o GPS'.tr,
                                    style: const TextStyle(
                                      color: Color(0xFFFDE68A),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Abrir economia de energia'.tr,
                                  iconSize: 20,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () async {
                                    if (_energyThreat?.powerSaverOn == true) {
                                      await EnergySettingsLauncher
                                          .openBatterySaverSettings();
                                    } else {
                                      await EnergySettingsLauncher
                                          .openIgnoreBatteryOptimizations();
                                    }
                                    final e = await LocationPermissionHelper
                                        .readEnergyThreats();
                                    if (mounted) {
                                      setState(() => _energyThreat = e);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.settings,
                                    color: Color(0xFFFBBF24),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Fechar'.tr,
                                  iconSize: 20,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => setState(
                                    () => _energyBannerDismissed = true,
                                  ),
                                  icon: const Icon(
                                    Icons.close,
                                    color: Color(0xFFFBBF24),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 8),
                          if (!expanded)
                            RouteMapView(
                              key: _routeMapKey,
                              height: 220,
                              statusMessage: _running
                                  ? (_gpsStatus ?? 'Buscando sinal GPS...'.tr)
                                  : 'Inicie para começar o rastreio GPS'.tr,
                              liveLatitude: liveLat,
                              liveLongitude: liveLng,
                              liveAccuracyMeters: _running
                                  ? _engine.lastRawAccuracy
                                  : null,
                              points: mapPoints,
                              laps: _lapViews,
                              headingDegrees: _headingDegrees,
                              rotateWithHeading: _running && _compassMode,
                              onToggleExpand: _running
                                  ? () =>
                                      setState(() => _mapExpanded = true)
                                  : null,
                              onToggleCompass: _running
                                  ? () => setState(
                                        () => _compassMode = !_compassMode,
                                      )
                                  : null,
                            )
                          else
                            const SizedBox(height: 220),
                          const SizedBox(height: 12),
                          if (phase != null && _running)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: phase.isRun
                                    ? const Color(0xFF7F1D1D)
                                    : const Color(0xFF14532D),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: phase.isRun
                                      ? Colors.redAccent
                                      : Colors.greenAccent,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    phase.isRun ? 'CORRIDA' : 'CAMINHADA',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _fmt(_phaseRemaining),
                                    style: const TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _roundLabel,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (_intervals.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.outline),
                              ),
                              child: Text(
                                _running
                                    ? (_gpsStatus ??
                                        'GPS ativo · {0} pontos'.trf({'0': _engine.acceptedPoints.length}))
                                    : 'Inicie para começar o rastreio GPS'.tr,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _Stat('Tempo'.tr, _fmt(_elapsed))),
                              Expanded(
                                child: _Stat(
                                  'Pausado'.tr,
                                  _fmt(_engine.pausedSec),
                                ),
                              ),
                              Expanded(
                                child: _Stat(
                                  'Distância'.tr,
                                  '${(_engine.distanceMeters / 1000).toStringAsFixed(2)} km',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _Stat('Ritmo agora'.tr, currentPace),
                              ),
                              Expanded(child: _Stat('Ritmo médio'.tr, avgPace)),
                              Expanded(
                                child: _Stat(
                                  'Elevação +'.tr,
                                  '${_engine.elevationGainMeters.toStringAsFixed(0)} m',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _Stat(
                                  'Vel. agora'.tr,
                                  currentSpeedLabel == '--'
                                      ? '--'
                                      : '$currentSpeedLabel km/h',
                                ),
                              ),
                              Expanded(
                                child: _Stat(
                                  'Vel. média'.tr,
                                  avgSpeedLabel == '--'
                                      ? '--'
                                      : '$avgSpeedLabel km/h',
                                ),
                              ),
                              Expanded(
                                child: _Stat(
                                  'Voltas'.tr,
                                  '${_laps.lapCount}',
                                ),
                              ),
                              Expanded(
                                child: _Stat(
                                  'Calorias*',
                                  '{0} kcal'.trf({'0': _liveCalories}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _weightKg == CalorieEstimator.defaultWeightKg && _usingDefaultWeight
                                ? '*Estimativa MET com {0} kg (padrão) — atualize o peso no perfil ou na balança'.trf({'0': _weightKg.toStringAsFixed(0)})
                                : '*Estimativa MET com {0} kg (peso × ritmo × tempo)'.trf({'0': _weightKg.toStringAsFixed(1)}),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                          if (_lastSplitToast != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _lastSplitToast!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (_engine.splits.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Splits por km'.tr,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            ..._engine.splits.reversed.take(8).map(
                                  (s) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      children: [
                                        Text(
                                          'Km ${s.km}',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          GpsTrackingEngine.formatPace(
                                            s.paceSecPerKm,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          '+${s.elevationGainMeters.toStringAsFixed(0)} m',
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                          ],
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                    Material(
                      elevation: 8,
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: SafeArea(
                        top: false,
                        left: false,
                        right: false,
                        maintainBottomViewPadding: true,
                        minimum: EdgeInsets.only(
                          bottom: bottomInset > 0 ? bottomInset : 24,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text(
                        'Auto-pause',
                        style: TextStyle(fontSize: 14),
                      ),
                      subtitle: Text(
                        'Pausa se ficar parado (~30s)'.tr,
                        style: const TextStyle(fontSize: 11, color: Colors.white54),
                      ),
                      value: _autoPauseEnabled,
                      onChanged: (v) {
                        setState(() => _autoPauseEnabled = v);
                        _engine.setAutoPauseEnabled(v);
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('outdoor-start-button'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.green,
                              foregroundColor: const Color(0xFF052E1B),
                              minimumSize: const Size.fromHeight(48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: _running || _finishing || _starting
                                ? null
                                : _start,
                            child: _starting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : _ActionLabel('Iniciar'.tr),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _manualPaused
                                  ? AppTheme.green
                                  : AppTheme.orange,
                              minimumSize: const Size.fromHeight(48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: _running && !_finishing
                                ? _toggleManualPause
                                : null,
                            child: _ActionLabel(
                                _manualPaused ? 'Retomar' : 'Pausar'.tr),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.red,
                              minimumSize: const Size.fromHeight(48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: _running && !_finishing
                                ? () => _finish()
                                : null,
                            child: _ActionLabel(
                                _finishing ? 'Salvando...' : 'Finalizar'.tr),
                          ),
                        ),
                      ],
                    ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (expanded)
                  Positioned.fill(
                    child: Material(
                      color: AppTheme.surfaceHigh,
                      child: RouteMapView(
                        key: _routeMapKey,
                        points: mapPoints,
                        laps: _lapViews,
                        expanded: true,
                        height: 220,
                        followUser: true,
                        headingDegrees: _headingDegrees,
                        rotateWithHeading: _compassMode,
                        showLapLegend: false,
                        liveLatitude: liveLat,
                        liveLongitude: liveLng,
                        liveAccuracyMeters: _engine.lastRawAccuracy,
                        onToggleExpand: () =>
                            setState(() => _mapExpanded = false),
                        onToggleCompass: () =>
                            setState(() => _compassMode = !_compassMode),
                        statusMessage: _gpsStatus,
                        hud: _MapHud(
                          elapsed: _fmt(_elapsed),
                          distanceKm: (_engine.distanceMeters / 1000)
                              .toStringAsFixed(2),
                          pace: currentPace,
                          speed: currentSpeedLabel,
                          phaseLabel: phase == null
                              ? null
                              : (phase.isRun ? 'CORRIDA' : 'CAMINHADA'),
                          roundLabel: phase == null ? null : _roundLabel,
                          onPause: _toggleManualPause,
                          paused: _manualPaused,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

/// Plano da sequência prescrita (visível ao entrar, antes de iniciar).
class _IntervalPlanCard extends StatelessWidget {
  const _IntervalPlanCard({required this.intervals, this.looping = false});

  final List<CardioInterval> intervals;
  final bool looping;

  @override
  Widget build(BuildContext context) {
    final walk = intervals.where((i) => !i.isRun).toList();
    final run = intervals.where((i) => i.isRun).toList();
    if (intervals.isEmpty) return const SizedBox.shrink();
    final walkSec = walk.isNotEmpty ? walk.first.durationSec : 0;
    final runSec = run.isNotEmpty ? run.first.durationSec : 0;
    final rounds = (intervals.length + 1) ~/ 2;
    final first = intervals.first;

    String fmt(int sec) {
      final m = sec ~/ 60;
      final s = (sec % 60).toString().padLeft(2, '0');
      return '$m:$s';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: first.isRun
            ? const Color(0xFF7F1D1D)
            : const Color(0xFF14532D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: first.isRun ? Colors.redAccent : Colors.greenAccent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            looping ? 'Seu intervalado' : 'Sequência do coach'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (walkSec > 0)
                Expanded(
                  child: _PlanPhaseChip(
                    label: 'CAMINHADA',
                    duration: fmt(walkSec),
                    accent: Colors.lightGreenAccent,
                  ),
                ),
              if (walkSec > 0 && runSec > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '→',
                    style: TextStyle(color: Colors.white54, fontSize: 18),
                  ),
                ),
              if (runSec > 0)
                Expanded(
                  child: _PlanPhaseChip(
                    label: 'CORRIDA',
                    duration: fmt(runSec),
                    accent: Colors.redAccent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            looping
                ? 'Repete até a meta · começa em ${first.isRun ? 'CORRIDA' : 'CAMINHADA'}'
                : (rounds <= 1
                    ? 'Começa em ${first.isRun ? 'CORRIDA' : 'CAMINHADA'}'
                    : 'Repete $rounds vezes · começa em ${first.isRun ? 'CORRIDA' : 'CAMINHADA'}'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PlanPhaseChip extends StatelessWidget {
  const _PlanPhaseChip({
    required this.label,
    required this.duration,
    required this.accent,
  });

  final String label;
  final String duration;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            duration,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// HUD flutuante no mapa tela cheia (estilo tela de bloqueio de corrida).
class _MapHud extends StatelessWidget {
  const _MapHud({
    required this.elapsed,
    required this.distanceKm,
    required this.pace,
    required this.speed,
    required this.onPause,
    required this.paused,
    this.phaseLabel,
    this.roundLabel,
  });

  final String elapsed;
  final String distanceKm;
  final String pace;
  final String speed;
  final VoidCallback onPause;
  final bool paused;
  final String? phaseLabel;
  final String? roundLabel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xE00F172A),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (phaseLabel != null) ...[
              Text(
                phaseLabel!,
                style: TextStyle(
                  color: phaseLabel == 'CORRIDA'
                      ? Colors.redAccent
                      : Colors.lightGreenAccent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              if (roundLabel != null)
                Text(
                  roundLabel!,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(child: _hudStat('Tempo'.tr, elapsed)),
                Expanded(child: _hudStat('Distância'.tr, '$distanceKm km')),
                Expanded(child: _hudStat('Ritmo'.tr, pace)),
                Expanded(
                  child: _hudStat(
                    'Vel.'.tr,
                    speed == '--' ? '--' : '$speed km/h',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: onPause,
                style: FilledButton.styleFrom(
                  backgroundColor: paused ? AppTheme.green : AppTheme.orange,
                  foregroundColor: Colors.white,
                ),
                child: Text(paused ? 'Retomar' : 'Pausar'.tr),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.fullscreen_exit_rounded, color: Colors.white38, size: 14),
                const SizedBox(width: 4),
                Text(
                  'Minimize o mapa para ver as estatísticas completas'.tr,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _hudStat(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Rótulo dos botões de ação: uma linha só, diminui a fonte se não couber
/// (fonte grande do sistema quebrava "Finalizar" em duas linhas).
class _ActionLabel extends StatelessWidget {
  const _ActionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}
