import 'package:flutter/material.dart';
import '../l10n/strings.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';

import '../services/auth_service.dart';
import '../services/profile_service.dart';
import 'login_screen.dart';
import '../core/ui/insets.dart';
import '../core/ui/error_text.dart';

class CalorieStatsScreen extends StatefulWidget {
  const CalorieStatsScreen({super.key});

  @override
  State<CalorieStatsScreen> createState() => _CalorieStatsScreenState();
}

class _CalorieStatsScreenState extends State<CalorieStatsScreen> {
  CalorieStats? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await ProfileService.instance.getCalorieStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } on SessionExpiredException {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      appBar: AppBar(title: Text('Estatísticas'.tr)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? Center(child: Text(_error ?? 'Sem dados'.tr))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: scrollablePadding(context),
                    children: [
                      SectionHeader('Quilômetros'.tr, gradient: AppTheme.oceanGradient),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Tile('Total'.tr, '${s.totalKm.toStringAsFixed(1)} km', icon: Icons.route_rounded)),
                          const SizedBox(width: 8),
                          Expanded(child: _Tile('Hoje'.tr, '${s.kmToday.toStringAsFixed(1)} km', icon: Icons.route_rounded)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Tile('7 dias'.tr, '${s.kmLast7Days.toStringAsFixed(1)} km', icon: Icons.route_rounded)),
                          const SizedBox(width: 8),
                          Expanded(child: _Tile('30 dias'.tr, '${s.kmLast30Days.toStringAsFixed(1)} km', icon: Icons.route_rounded)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Tile('12 meses'.tr, '${s.kmLast12Months.toStringAsFixed(1)} km', icon: Icons.route_rounded)),
                          const SizedBox(width: 8),
                          Expanded(child: _Tile('Corridas'.tr, '${s.cardioSessions}', gradient: AppTheme.freshGradient, icon: Icons.directions_run_rounded)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SectionHeader('Calorias'.tr, gradient: AppTheme.fireGradient),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Tile('Hoje'.tr, '{0} kcal'.trf({'0': s.caloriesToday}), gradient: AppTheme.fireGradient, icon: Icons.local_fire_department_rounded)),
                          const SizedBox(width: 8),
                          Expanded(child: _Tile('7 dias'.tr, '{0} kcal'.trf({'0': s.caloriesLast7Days}), gradient: AppTheme.fireGradient, icon: Icons.local_fire_department_rounded)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Tile('30 dias'.tr, '{0} kcal'.trf({'0': s.caloriesLast30Days}), gradient: AppTheme.fireGradient, icon: Icons.local_fire_department_rounded)),
                          const SizedBox(width: 8),
                          Expanded(child: _Tile('12 meses'.tr, '{0} kcal'.trf({'0': s.caloriesLast12Months}), gradient: AppTheme.fireGradient, icon: Icons.local_fire_department_rounded)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SectionHeader('Km por dia (7 dias)'.tr, gradient: AppTheme.oceanGradient),
                      const SizedBox(height: 8),
                      ...s.weekly.map((b) {
                        final maxKm = s.weekly.map((e) => e.km).fold<double>(0, (a, v) => v > a ? v : a);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 56,
                                child: Text(b.label, style: const TextStyle(color: Colors.white70)),
                              ),
                              Expanded(
                                child: LinearProgressIndicator(
                                  value: maxKm > 0 ? (b.km / maxKm).clamp(0.0, 1.0) : 0,
                                  minHeight: 10,
                                  borderRadius: BorderRadius.circular(4),
                                  color: AppTheme.cyan,
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 52,
                                child: Text(
                                  '${b.km.toStringAsFixed(1)} km',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      SectionHeader('Km por mês'.tr, gradient: AppTheme.brandGradient),
                      const SizedBox(height: 8),
                      ...s.monthly.reversed.take(6).map((b) {
                        final maxKm = s.monthly.map((e) => e.km).fold<double>(0, (a, v) => v > a ? v : a);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 64,
                                child: Text(b.label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              ),
                              Expanded(
                                child: LinearProgressIndicator(
                                  value: maxKm > 0 ? (b.km / maxKm).clamp(0.0, 1.0) : 0,
                                  minHeight: 10,
                                  borderRadius: BorderRadius.circular(4),
                                  color: Colors.tealAccent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 52,
                                child: Text(
                                  '${b.km.toStringAsFixed(1)} km',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      SectionHeader('Histórico de distâncias'.tr, gradient: AppTheme.freshGradient),
                      const SizedBox(height: 8),
                      if (s.recentDistances.isEmpty)
                        Text(
                          'Nenhuma corrida/caminhada registrada ainda.'.tr,
                          style: const TextStyle(color: Colors.white54, fontSize: 13),
                        )
                      else
                        ...s.recentDistances.map(
                          (r) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.outline),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 2),
                                      Text(
                                        r.dateLabel,
                                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${r.distanceKm.toStringAsFixed(2)} km',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.cyan,
                                      ),
                                    ),
                                    if (r.caloriesKcal != null)
                                      Text(
                                        '{0} kcal'.trf({'0': r.caloriesKcal}),
                                        style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      SectionHeader('Ranking pessoal'.tr, gradient: AppTheme.goldGradient),
                      const SizedBox(height: 8),
                      _Tile('Maior distância'.tr, '${s.maxDistanceKm.toStringAsFixed(2)} km', gradient: AppTheme.goldGradient, icon: Icons.route_rounded),
                      const SizedBox(height: 8),
                      _Tile('Maior gasto calórico'.tr, '{0} kcal'.trf({'0': s.maxCaloriesSingleSession}), gradient: AppTheme.goldGradient, icon: Icons.local_fire_department_rounded),
                      const SizedBox(height: 8),
                      _Tile('Maior duração'.tr, '{0} min'.trf({'0': s.maxDurationMinutes}), gradient: AppTheme.goldGradient, icon: Icons.timer_rounded),
                      const SizedBox(height: 8),
                      _Tile('Sequência'.tr, '{0} dias'.trf({'0': s.currentStreakDays}), gradient: AppTheme.goldGradient, icon: Icons.bolt_rounded),
                      const SizedBox(height: 12),
                      Text(
                        s.estimateDisclaimer,
                        style: const TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, {this.gradient = AppTheme.oceanGradient, this.icon});

  final String label;
  final String value;
  final Gradient gradient;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final glow = AppTheme.glowOf(gradient);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [glow.withValues(alpha: 0.22), AppTheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: glow.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: glow, size: 22),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
