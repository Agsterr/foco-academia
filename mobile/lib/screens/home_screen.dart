import 'package:flutter/foundation.dart';
import '../l10n/strings.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../data/services/app_update_service.dart';
import '../presentation/widgets/app_update_prompt.dart';
import '../services/active_run_store.dart';
import '../services/auth_service.dart';
import '../services/home_workout_progress.dart';
import '../services/online_auth_gate.dart';
import '../services/profile_service.dart';
import '../services/sync_service.dart';
import '../guide/guide_screen.dart';
import '../guide/welcome_screen.dart';
import 'calorie_stats_screen.dart';
import 'cardio_history_screen.dart';
import 'cardio_screen.dart';
import 'gps_debug_screen.dart';
import 'home_workouts_screen.dart';
import 'login_screen.dart';
import 'online_reconnect_screen.dart';
import 'profile_screen.dart';
import 'weight_screen.dart';
import 'workouts_screen.dart';
import 'premium_screen.dart';
import 'templates_screen.dart';
import '../services/subscription_service.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';
import '../core/ui/error_text.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _updateService = AppUpdateService();
  String _status = '';
  String _versionLabel = '...';
  bool _checkingUpdate = false;
  bool _hasActiveRun = false;
  int _caloriesToday = 0;
  double _kmToday = 0;
  double _totalKm = 0;
  int _minutesToday = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    maybeShowWelcome(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sendHeartbeat();
      _loadVersion();
      _checkActiveRun();
      _loadTodayStats();
      _loadSubscription();
    });
  }

  SubscriptionStatus? _subscription;

  Future<void> _loadSubscription() async {
    try {
      final status = await SubscriptionService.instance.status();
      if (mounted) setState(() => _subscription = status);
    } catch (_) {
      // Sem rede: o cartão some até a próxima abertura.
    }
  }

  Future<void> _loadTodayStats() async {
    try {
      final stats = await ProfileService.instance.getCalorieStats();
      if (!mounted) return;
      final home = await HomeWorkoutProgress.instance.loadStats();
      if (!mounted) return;
      setState(() {
        _caloriesToday = stats.caloriesToday + home.kcalToday;
        _kmToday = stats.kmToday;
        _totalKm = stats.totalKm;
        _minutesToday = stats.minutesToday + home.minutesToday;
      });
    } catch (_) {}
  }

  Future<void> _checkActiveRun() async {
    final flag = await ActiveRunStore.instance.hasActiveFlag();
    final snap = flag ? await ActiveRunStore.instance.load() : null;
    if (!mounted) return;
    setState(() => _hasActiveRun = snap != null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sendHeartbeat();
      _loadVersion();
      _checkActiveRun();
      _loadTodayStats();
      _loadSubscription();
    }
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _versionLabel = '${info.version}+${info.buildNumber}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _versionLabel = 'desconhecida'.tr);
    }
  }

  Future<void> _sendHeartbeat() async {
    try {
      if (await OnlineAuthGate.instance.requiresOnlineReconnect()) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const OnlineReconnectScreen()),
        );
        return;
      }
      await AuthService.instance.ensureSession();
      try {
        await SyncService.instance.syncAll();
      } catch (_) {}
    } on SessionExpiredException {
      if (!mounted) return;
      await _goToLogin();
    }
  }

  Future<void> _goToLogin() async {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  /// Sai desta conta e abre a tela de entrada (o login lembrado continua salvo neste celular).
  Future<void> _switchAccount() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Trocar de conta?'.tr),
        content: Text('Você sai desta conta e poderá entrar com outro e-mail, ou voltar depois com o seu.'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancelar'.tr)),
          FilledButton(
            key: const Key('switch-account-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Sair'.tr),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    await AuthService.instance.logout();
    await _goToLogin();
  }

  Future<void> _sync() async {
    setState(() => _status = 'Sincronizando...'.tr);
    try {
      final n = await SyncService.instance.syncAll();
      setState(() => _status = '{n} item(ns) sincronizado(s)'.trf({'n': n}));
    } on SessionExpiredException {
      setState(() => _status = 'Sessão expirada'.tr);
      await _goToLogin();
    } catch (e) {
      setState(() => _status = 'Offline ou erro: {e}'.trf({'e': errorText(e)}));
    }
  }

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final message = await AppUpdatePrompt.checkAndPrompt(
        context,
        service: _updateService,
        manual: true,
      );
      if (!mounted) return;
      await _loadVersion();
      if (!mounted) return;
      if (message != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao verificar atualização: {e}'.trf({'e': errorText(e)}))),
      );
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  /// Escondido nas capturas da Play Store (`--dart-define=PLAY_SCREENSHOTS=true`).
  static const _screenshotMode = bool.fromEnvironment('PLAY_SCREENSHOTS');

  Future<void> _open(Widget screen, {bool reloadStats = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (reloadStats) {
      await _checkActiveRun();
      await _loadTodayStats();
    }
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    final part = hour < 12 ? 'Bom dia'.tr : (hour < 18 ? 'Boa tarde'.tr : 'Boa noite'.tr);
    final name = AuthService.instance.userName?.trim().split(' ').first;
    return name == null || name.isEmpty ? part : '$part, $name';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // Teste acabou e não assinou: o app inteiro fica bloqueado até assinar.
    final sub = _subscription;
    if (sub != null && sub.enforced && !sub.premium) {
      return PremiumScreen(
        key: const Key('subscription-gate'),
        blocked: true,
        onChanged: _loadSubscription,
        onLogout: () async {
          await AuthService.instance.logout();
          if (!mounted) return;
          await _goToLogin();
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            IconBadge(icon: Icons.fitness_center_rounded, gradient: AppTheme.brandGradient, size: 34, glow: false),
            SizedBox(width: 10),
            Flexible(child: Text('Foco Academia', maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('open-guide'),
            tooltip: 'Guia do app'.tr,
            onPressed: () => _open(const GuideScreen()),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Sincronizar'.tr,
            onPressed: _sync,
            icon: const Icon(Icons.sync_rounded),
          ),
          IconButton(
            tooltip: 'Sair'.tr,
            onPressed: () async {
              await AuthService.instance.logout();
              if (!context.mounted) return;
              await _goToLogin();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottomInset),
          children: [
            Text(_greeting, style: Theme.of(context).textTheme.headlineSmall),
            Text('Bora treinar? Escolha o que vai fazer hoje.'.tr, style: const TextStyle(color: AppTheme.muted)),
            const SizedBox(height: 16),
            _TodaySummaryCard(
              caloriesToday: _caloriesToday,
              kmToday: _kmToday,
              minutesToday: _minutesToday,
              totalKm: _totalKm,
            ),
            if (_hasActiveRun) ...[
              const SizedBox(height: 12),
              VibrantTile(
                icon: Icons.restore_rounded,
                gradient: AppTheme.freshGradient,
                title: 'Corrida interrompida'.tr,
                subtitle: 'Toque para retomar o rastreamento GPS'.tr,
                onTap: () => _open(const CardioScreen(autoResume: true), reloadStats: true),
              ),
            ],
            SectionHeader('Treinar'.tr),
            HeroCard(
              key: const Key('home-workouts-card'),
              gradient: AppTheme.freshGradient,
              padding: const EdgeInsets.all(18),
              onTap: () => _open(const HomeWorkoutsScreen(), reloadStats: true),
              child: Row(
                children: [
                  const Icon(Icons.home_rounded, color: Colors.white, size: 42),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Treino em casa'.tr,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                        Text('Sem equipamento · do leve ao extremo · calorias, nível e conquistas'.tr,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              // Celulares estreitos (360 dp) precisam de atalhos mais altos para o texto caber.
              childAspectRatio: MediaQuery.sizeOf(context).width < 340
                  ? 1.0
                  : (MediaQuery.sizeOf(context).width < 380 ? 1.15 : 1.3),
              children: [
                FeatureTile(
                  icon: Icons.fitness_center_rounded,
                  gradient: AppTheme.fireGradient,
                  title: 'Musculação'.tr,
                  subtitle: 'Ficha da semana, séries e calorias'.tr,
                  onTap: () => _open(const WorkoutsScreen(), reloadStats: true),
                ),
                FeatureTile(
                  icon: Icons.directions_run_rounded,
                  gradient: AppTheme.freshGradient,
                  title: 'Treino outdoor'.tr,
                  subtitle: 'GPS, ritmo, splits e voz'.tr,
                  onTap: () => _open(const CardioScreen(), reloadStats: true),
                ),
                FeatureTile(
                  icon: Icons.auto_awesome_rounded,
                  gradient: AppTheme.berryGradient,
                  title: 'Treinos prontos'.tr,
                  subtitle: 'Musculação, corrida, spinning e bike'.tr,
                  onTap: () => _open(const TemplatesScreen(), reloadStats: true),
                ),
                FeatureTile(
                  icon: Icons.map_rounded,
                  gradient: AppTheme.oceanGradient,
                  title: 'Histórico'.tr,
                  subtitle: 'Calendário, rotas e replay'.tr,
                  onTap: () => _open(const CardioHistoryScreen()),
                ),
                FeatureTile(
                  icon: Icons.insights_rounded,
                  gradient: AppTheme.goldGradient,
                  title: 'Estatísticas'.tr,
                  subtitle: 'Calorias, km e rankings'.tr,
                  onTap: () => _open(const CalorieStatsScreen()),
                ),
                FeatureTile(
                  icon: Icons.monitor_weight_rounded,
                  gradient: AppTheme.nightGradient,
                  title: 'Evolução'.tr,
                  subtitle: 'Peso, gráfico e balança'.tr,
                  onTap: () => _open(const WeightScreen()),
                ),
              ],
            ),
            if (_subscription != null && !_subscription!.courtesy) ...[
              const SizedBox(height: 16),
              HeroCard(
                key: const Key('premium-card'),
                gradient: AppTheme.goldGradient,
                padding: const EdgeInsets.all(18),
                onTap: () async {
                  await _open(const PremiumScreen());
                  await _loadSubscription();
                },
                child: Row(
                  children: [
                    const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Assinatura'.tr,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                          Text(_subscription!.summary, style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ],
                ),
              ),
            ],
            SectionHeader('Sua conta'.tr, gradient: AppTheme.oceanGradient),
            VibrantTile(
              key: const Key('guide-tile'),
              icon: Icons.lightbulb_rounded,
              gradient: AppTheme.goldGradient,
              title: 'Guia do app'.tr,
              subtitle: 'Perdido? Veja o que cada coisa faz e como usar'.tr,
              onTap: () => _open(const GuideScreen()),
            ),
            VibrantTile(
              icon: Icons.person_rounded,
              gradient: AppTheme.berryGradient,
              title: 'Perfil físico'.tr,
              subtitle: 'Peso, altura, idade e objetivo'.tr,
              onTap: () => _open(const ProfileScreen(), reloadStats: true),
            ),
            VibrantTile(
              icon: Icons.cloud_sync_rounded,
              gradient: AppTheme.oceanGradient,
              title: 'Sincronizar dados'.tr,
              subtitle: _status.isEmpty ? 'Envia o que ficou salvo sem internet'.tr : _status,
              onTap: _sync,
            ),
            VibrantTile(
              icon: Icons.system_update_rounded,
              gradient: AppTheme.freshGradient,
              leading: _checkingUpdate
                  ? const SizedBox(
                      width: 46,
                      height: 46,
                      child: Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.4)),
                    )
                  : null,
              title: 'Atualização do app'.tr,
              subtitle: 'Versão instalada: {v}'.trf({'v': _versionLabel}),
              onTap: _checkingUpdate ? null : _checkUpdate,
            ),
            VibrantTile(
              key: const Key('switch-account'),
              icon: Icons.swap_horiz_rounded,
              gradient: AppTheme.fireGradient,
              title: 'Trocar de conta'.tr,
              subtitle: 'Sair e entrar com outro e-mail (aluno, personal ou academia)'.tr,
              onTap: _switchAccount,
            ),
            if (kDebugMode && !_screenshotMode)
              VibrantTile(
                icon: Icons.bug_report_rounded,
                gradient: AppTheme.fireGradient,
                title: 'Debug GPS',
                subtitle: 'Telemetria para testes de campo (dev)',
                onTap: () => _open(const GpsDebugScreen()),
              ),
            const SizedBox(height: 16),
            Text(
              'v$_versionLabel',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard({
    required this.caloriesToday,
    required this.kmToday,
    required this.minutesToday,
    required this.totalKm,
  });

  final int caloriesToday;
  final double kmToday;
  final int minutesToday;
  final double totalKm;

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.today_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text('Hoje'.tr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _StatCell(icon: Icons.local_fire_department_rounded, value: '$caloriesToday', label: 'kcal')),
              Expanded(child: _StatCell(icon: Icons.route_rounded, value: _decimal(kmToday), label: 'km')),
              Expanded(child: _StatCell(icon: Icons.timer_rounded, value: '$minutesToday', label: 'min')),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Total percorrido: {km} km'.trf({'km': _decimal(totalKm)}),
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 5.2 → "5,2" (formato brasileiro).
String _decimal(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

class _StatCell extends StatelessWidget {
  const _StatCell({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1),
        ),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
      ],
    );
  }
}
