import 'package:flutter/material.dart';
import '../l10n/strings.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';
import '../screens/cardio_screen.dart';
import '../screens/home_workouts_screen.dart';
import '../screens/program_editor_screen.dart';
import '../screens/templates_screen.dart';
import '../screens/workouts_screen.dart';
import '../services/auth_service.dart';
import 'guide_screen.dart';
import 'guide_service.dart';

/// Abre a pergunta de boas-vindas na primeira vez que a pessoa entra com a conta (uma vez por conta).
void maybeShowWelcome(BuildContext context) {
  if (!GuideService.instance.enabled) return;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!context.mounted) return;
    if (await GuideService.instance.seen(GuideTip.welcome)) return;
    if (!context.mounted) return;
    await GuideService.instance.markSeen(GuideTip.welcome);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WelcomeScreen(), fullscreenDialog: true));
  });
}

/// Primeira tela do aluno: pergunta o que ele quer treinar e leva direto para a tela certa,
/// onde a dica da própria tela explica como usar.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  /// Aluno de academia ou de instrutor: o login já diz que a ficha vem de lá.
  bool get _hasInstructor => (AuthService.instance.academySlug ?? '').isNotEmpty;

  /// Troca a pergunta pela tela escolhida (o botão voltar leva ao início do app).
  void _go(BuildContext context, Widget screen) =>
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => screen));

  Future<void> _gym(BuildContext context) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Como você quer o seu treino de academia?'.tr,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              VibrantTile(
                key: const Key('welcome-gym-build'),
                icon: Icons.edit_note_rounded,
                gradient: AppTheme.fireGradient,
                title: 'Montar a minha ficha'.tr,
                subtitle: 'Você escolhe os exercícios e vê o movimento de cada um.'.tr,
                onTap: () => Navigator.pop(ctx, 1),
              ),
              VibrantTile(
                key: const Key('welcome-gym-ready'),
                icon: Icons.auto_awesome_rounded,
                gradient: AppTheme.berryGradient,
                title: 'Usar um treino pronto'.tr,
                subtitle: 'Escolha o nível e comece, sem montar nada.'.tr,
                onTap: () => Navigator.pop(ctx, 2),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    _go(context, choice == 1 ? const ProgramEditorScreen() : const TemplatesScreen());
  }

  Future<void> _waitInstructor(BuildContext context) async {
    final tryHome = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('É só aguardar o convite'.tr, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              const Text(
                'Peça ao seu instrutor o link de convite. Ao tocar nele, o app abre e você já entra com a ficha pronta. '
                'Se ele mandar só um código, use "Tenho um código de convite" na tela de entrada.',
                style: TextStyle(fontSize: 14.5, height: 1.35),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Enquanto isso, treinar em casa'.tr,
                icon: Icons.home_rounded,
                gradient: AppTheme.freshGradient,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Entendi'.tr)),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || tryHome == null) return;
    if (tryHome) {
      _go(context, const HomeWorkoutsScreen());
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = AuthService.instance.userName?.trim().split(' ').first;
    final linked = _hasInstructor;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              key: const Key('welcome'),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottom),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: IconBadge(icon: Icons.waving_hand_rounded, gradient: AppTheme.brandGradient, size: 64),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      name == null || name.isEmpty ? 'Bem-vindo!' : 'Bem-vindo, {0}!'.trf({'0': name}),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      linked
                          ? 'Seu instrutor ou sua academia já cuida da sua ficha. O que você quer fazer agora?'
                          : 'Vamos começar pelo que importa. O que você quer treinar? Eu te levo direto e explico como usar.'.tr,
                      style: const TextStyle(color: AppTheme.muted, fontSize: 15),
                    ),
                    const SizedBox(height: 20),
                    if (linked)
                      VibrantTile(
                        key: const Key('welcome-my-plan'),
                        icon: Icons.fitness_center_rounded,
                        gradient: AppTheme.fireGradient,
                        title: 'Ver o meu treino de hoje'.tr,
                        subtitle: 'A ficha que o seu instrutor montou'.tr,
                        onTap: () => _go(context, const WorkoutsScreen()),
                      ),
                    VibrantTile(
                      key: const Key('welcome-home'),
                      icon: Icons.home_rounded,
                      gradient: AppTheme.freshGradient,
                      title: 'Treino em casa'.tr,
                      subtitle: 'Sem equipamento, com bonequinho mostrando como fazer'.tr,
                      onTap: () => _go(context, const HomeWorkoutsScreen()),
                    ),
                    if (!linked) ...[
                      VibrantTile(
                        key: const Key('welcome-gym'),
                        icon: Icons.fitness_center_rounded,
                        gradient: AppTheme.fireGradient,
                        title: 'Musculação na academia'.tr,
                        subtitle: 'Monte a sua ficha ou use um treino pronto'.tr,
                        onTap: () => _gym(context),
                      ),
                    ],
                    VibrantTile(
                      key: const Key('welcome-outdoor'),
                      icon: Icons.directions_run_rounded,
                      gradient: AppTheme.oceanGradient,
                      title: 'Correr ou pedalar ao ar livre'.tr,
                      subtitle: 'GPS, ritmo, distância e aviso por voz'.tr,
                      onTap: () => _go(context, const CardioScreen()),
                    ),
                    if (!linked)
                      VibrantTile(
                        key: const Key('welcome-instructor'),
                        icon: Icons.person_rounded,
                        gradient: AppTheme.berryGradient,
                        title: 'Meu instrutor vai passar o treino'.tr,
                        subtitle: 'Veja como receber a ficha dele'.tr,
                        onTap: () => _waitInstructor(context),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('welcome-explore'),
                      onPressed: () => _go(context, const GuideScreen()),
                      child: Text('Só quero conhecer o app'.tr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
