import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foco_academia_mobile/data/exercise_library.dart';
import 'package:foco_academia_mobile/data/gym_figures.dart';
import 'package:foco_academia_mobile/widgets/exercise_figure.dart';
import 'package:foco_academia_mobile/widgets/gym_movement.dart';

void main() {
  test('todo exercício da biblioteca de academia tem o desenho do movimento', () {
    expect(gymLibraryWithoutFigure.toList(), isEmpty);
  });

  test('exercícios digitados à mão acham o movimento pelo nome', () {
    expect(gymFigureFor('Stiff com halteres'), same(gymFigureFor('Stiff (terra romeno)')));
    expect(gymFigureFor('  SUPINO   reto '), isNotNull);
    expect(gymFigureFor('Elevação pélvica'), same(gymFigureFor('Elevação de quadril (hip thrust)')));
    expect(gymFigureFor('Rosca 21'), isNotNull);
    expect(gymFigureFor('Alongamento do pescoço'), isNull);
    expect(gymFigureFor(''), isNull);
  });

  test('toda animação tem poses válidas (ângulos finitos) e ciclo com duração', () {
    for (final e in exerciseLibrary) {
      final figure = gymFigureFor(e.name)!;
      expect(figure.poses, isNotEmpty, reason: e.name);
      expect(figure.cycleMs, greaterThan(0), reason: e.name);
      for (var t = 0.0; t < 1; t += 0.1) {
        final joints = FigureJoints.fromPose(figure.at(t));
        for (final p in joints.points) {
          expect(p.dx.isFinite && p.dy.isFinite, isTrue, reason: '${e.name} t=$t');
        }
      }
    }
  });

  testWidgets('cartão mostra o boneco; sem desenho não mostra nada', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GymMovementCard(name: 'Agachamento livre'))));
    expect(find.byKey(const Key('gym-movement')), findsOneWidget);
    expect(find.byType(ExerciseFigure), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GymMovementCard(name: 'Exercício inventado'))));
    expect(find.byKey(const Key('gym-movement')), findsNothing);
  });

  testWidgets('folha de movimento mostra o nome e a descrição', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMovementSheet(context, name: 'Prancha', description: 'Corpo reto.'),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pump(const Duration(milliseconds: 500)); // o boneco anima sem parar: não dá para esperar "assentar"
    expect(find.text('Prancha'), findsOneWidget);
    expect(find.text('Corpo reto.'), findsOneWidget);
    expect(find.byType(ExerciseFigure), findsOneWidget);
  });
}
