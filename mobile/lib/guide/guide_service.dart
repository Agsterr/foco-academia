import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';

/// Cada dica do guia do app. Aparece uma vez por conta, na primeira vez que a pessoa abre a tela.
enum GuideTip {
  welcome,
  homeWorkouts,
  homeWorkoutDetail,
  workouts,
  workoutDay,
  myPrograms,
  programEditor,
  templates,
  cardio,
  weight,
  profile,
  staff,
}

/// Lembra quais dicas já foram mostradas (por conta, neste celular).
class GuideService {
  GuideService._();
  static final instance = GuideService._();

  /// Ligado só no app de verdade (`main`). Nos testes fica desligado para as dicas não atrapalharem as telas.
  bool enabled = false;

  String _key(GuideTip tip) => 'guide_${AuthService.instance.userId ?? 'local'}_${tip.name}';

  Future<bool> seen(GuideTip tip) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(tip)) ?? false;
  }

  Future<void> markSeen(GuideTip tip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(tip), true);
  }

  /// Faz o guia mostrar tudo de novo (botão "Rever as dicas" do Guia do app).
  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final tip in GuideTip.values) {
      await prefs.remove(_key(tip));
    }
  }
}
