import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foco_academia_mobile/core/theme/app_theme.dart';
import 'package:foco_academia_mobile/guide/guide_content.dart';
import 'package:foco_academia_mobile/guide/guide_screen.dart';
import 'package:foco_academia_mobile/guide/guide_service.dart';
import 'package:foco_academia_mobile/guide/welcome_screen.dart';
import 'package:foco_academia_mobile/screens/home_workouts_screen.dart';
import 'package:foco_academia_mobile/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(theme: AppTheme.dark(), home: home);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    GuideService.instance.enabled = true;
    AuthService.instance
      ..userId = 'u1'
      ..userName = 'Maria Souza'
      ..academySlug = '';
  });
  tearDown(() => GuideService.instance.enabled = false);

  // Tela de celular alta: a folha da dica cabe inteira.
  Future<void> phone(WidgetTester tester) => tester.binding.setSurfaceSize(const Size(420, 1000));

  test('toda dica do guia tem título e passos', () {
    for (final tip in GuideTip.values.where((t) => t != GuideTip.welcome)) {
      final c = guideContentFor(tip);
      expect(c.title, isNotEmpty, reason: tip.name);
      expect(c.steps, isNotEmpty, reason: tip.name);
    }
  });

  test('o guia lembra o que já mostrou, separado por conta', () async {
    expect(await GuideService.instance.seen(GuideTip.workouts), isFalse);
    await GuideService.instance.markSeen(GuideTip.workouts);
    expect(await GuideService.instance.seen(GuideTip.workouts), isTrue);

    AuthService.instance.userId = 'u2';
    expect(await GuideService.instance.seen(GuideTip.workouts), isFalse, reason: 'outra conta vê o guia');

    AuthService.instance.userId = 'u1';
    await GuideService.instance.resetAll();
    expect(await GuideService.instance.seen(GuideTip.workouts), isFalse);
  });

  testWidgets('aluno sem instrutor escolhe o que treinar e vai direto para a tela', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(const WelcomeScreen()));
    expect(find.text('Bem-vindo, Maria!'), findsOneWidget);
    expect(find.byKey(const Key('welcome-gym')), findsOneWidget);
    expect(find.byKey(const Key('welcome-instructor')), findsOneWidget);
    expect(find.byKey(const Key('welcome-my-plan')), findsNothing);

    await tester.tap(find.byKey(const Key('welcome-home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Treino em casa'), findsWidgets);
    // A tela de destino já explica como usar.
    expect(find.byKey(const Key('guide-tip')), findsOneWidget);
    expect(find.textContaining('Leve, Médio, Alto ou Extremo'), findsOneWidget);
  });

  testWidgets('aluno de instrutor não é perguntado: vê a ficha dele primeiro', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AuthService.instance.academySlug = 'forca-total';
    await tester.pumpWidget(_app(const WelcomeScreen()));
    expect(find.byKey(const Key('welcome-my-plan')), findsOneWidget);
    expect(find.byKey(const Key('welcome-gym')), findsNothing);
    expect(find.byKey(const Key('welcome-instructor')), findsNothing);
  });

  testWidgets('musculação sem instrutor pergunta se monta a ficha ou usa treino pronto', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(const WelcomeScreen()));
    await tester.tap(find.byKey(const Key('welcome-gym')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('welcome-gym-build')), findsOneWidget);
    expect(find.byKey(const Key('welcome-gym-ready')), findsOneWidget);
  });

  testWidgets('a dica da tela aparece só na primeira vez e o "?" mostra de novo', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(const HomeWorkoutsScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('guide-tip')), findsOneWidget);

    await tester.tap(find.byKey(const Key('guide-tip-ok')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('guide-tip')), findsNothing);

    // Abrir a tela de novo: não repete.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(const HomeWorkoutsScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('guide-tip')), findsNothing);

    await tester.tap(find.byKey(const Key('guide-help-homeWorkouts')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('guide-tip')), findsOneWidget);
  });

  testWidgets('guia desligado (testes) não mostra dica nenhuma', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    GuideService.instance.enabled = false;
    await tester.pumpWidget(_app(const HomeWorkoutsScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('guide-tip')), findsNothing);
  });

  testWidgets('Guia do app lista as funções e "Rever as dicas" limpa o que já foi visto', (tester) async {
    await phone(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await GuideService.instance.markSeen(GuideTip.cardio);
    await tester.pumpWidget(_app(const GuideScreen()));
    expect(find.text('Treino em casa'), findsOneWidget);
    expect(find.text('Musculação'), findsOneWidget);
    expect(find.text('Treino outdoor'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('guide-reset')), 300);
    await tester.tap(find.byKey(const Key('guide-reset')));
    await tester.pump();
    await tester.runAsync(() async => expect(await GuideService.instance.seen(GuideTip.cardio), isFalse));
  });
}
