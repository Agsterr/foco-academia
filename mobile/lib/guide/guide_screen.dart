import 'package:flutter/material.dart';
import '../l10n/strings.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';
import '../screens/calorie_stats_screen.dart';
import '../screens/cardio_history_screen.dart';
import '../screens/cardio_screen.dart';
import '../screens/home_workouts_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/templates_screen.dart';
import '../screens/weight_screen.dart';
import '../screens/workouts_screen.dart';
import 'guide_service.dart';

/// "Guia do app": o que cada coisa faz, com um toque para abrir. Para quem quer só conhecer, ou se perdeu.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(title: Text('Guia do app'.tr)),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottom),
          children: [
            Text('O que cada coisa faz'.tr, style: Theme.of(context).textTheme.headlineSmall),
            Text(
              'Toque em uma opção para abrir. Na primeira vez, cada tela explica como usar.'.tr,
              style: const TextStyle(color: AppTheme.muted),
            ),
            SectionHeader('Treinar'.tr),
            VibrantTile(
              icon: Icons.home_rounded,
              gradient: AppTheme.freshGradient,
              title: 'Treino em casa'.tr,
              subtitle: 'Sem equipamento. Escolha a intensidade e siga o bonequinho.'.tr,
              onTap: () => _open(context, const HomeWorkoutsScreen()),
            ),
            VibrantTile(
              icon: Icons.fitness_center_rounded,
              gradient: AppTheme.fireGradient,
              title: 'Musculação'.tr,
              subtitle: 'A ficha da semana: do seu instrutor ou montada por você.'.tr,
              onTap: () => _open(context, const WorkoutsScreen()),
            ),
            VibrantTile(
              icon: Icons.auto_awesome_rounded,
              gradient: AppTheme.berryGradient,
              title: 'Treinos prontos'.tr,
              subtitle: 'Sem tempo para montar? Escolha um pronto.'.tr,
              onTap: () => _open(context, const TemplatesScreen()),
            ),
            VibrantTile(
              icon: Icons.directions_run_rounded,
              gradient: AppTheme.freshGradient,
              title: 'Treino outdoor'.tr,
              subtitle: 'Corrida, caminhada ou bike com GPS, ritmo e voz.'.tr,
              onTap: () => _open(context, const CardioScreen()),
            ),
            SectionHeader('Acompanhar'.tr, gradient: AppTheme.oceanGradient),
            VibrantTile(
              icon: Icons.map_rounded,
              gradient: AppTheme.oceanGradient,
              title: 'Histórico'.tr,
              subtitle: 'Seus treinos no calendário, com as rotas.'.tr,
              onTap: () => _open(context, const CardioHistoryScreen()),
            ),
            VibrantTile(
              icon: Icons.insights_rounded,
              gradient: AppTheme.goldGradient,
              title: 'Estatísticas'.tr,
              subtitle: 'Calorias, quilômetros e rankings.'.tr,
              onTap: () => _open(context, const CalorieStatsScreen()),
            ),
            VibrantTile(
              icon: Icons.monitor_weight_rounded,
              gradient: AppTheme.nightGradient,
              title: 'Evolução'.tr,
              subtitle: 'Seu peso ao longo do tempo.'.tr,
              onTap: () => _open(context, const WeightScreen()),
            ),
            VibrantTile(
              icon: Icons.person_rounded,
              gradient: AppTheme.berryGradient,
              title: 'Perfil físico'.tr,
              subtitle: 'Peso, altura e objetivo: deixam as calorias mais certas.'.tr,
              onTap: () => _open(context, const ProfileScreen()),
            ),
            SectionHeader('Ajuda'.tr, gradient: AppTheme.goldGradient),
            VibrantTile(
              key: const Key('guide-reset'),
              icon: Icons.lightbulb_rounded,
              gradient: AppTheme.goldGradient,
              title: 'Rever as dicas'.tr,
              subtitle: 'As dicas de cada tela aparecem de novo na próxima vez que você abrir.'.tr,
              onTap: () async {
                await GuideService.instance.resetAll();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Pronto! As dicas vão aparecer de novo em cada tela.'.tr)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
