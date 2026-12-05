// Folha de contato dos desenhos de academia: cada exercício em 4 momentos do ciclo.
//   flutter test test/gym_figures_sheet_test.dart --dart-define=FONT_DIR=<material_fonts> --dart-define=SHOTS_DIR=<pasta>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foco_academia_mobile/data/exercise_library.dart';
import 'package:foco_academia_mobile/data/gym_figures.dart';
import 'package:foco_academia_mobile/widgets/exercise_figure.dart';

const _fontDir = String.fromEnvironment('FONT_DIR');
const _outDir = String.fromEnvironment('SHOTS_DIR');

void main() {
  testWidgets('folha de contato', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final w in ['Regular', 'Medium', 'Bold']) {
        roboto.addFont(Future.value(ByteData.view((await File('$_fontDir/Roboto-$w.ttf').readAsBytes()).buffer)));
      }
      await roboto.load();
    });

    const perSheet = 6;
    final names = [for (final e in exerciseLibrary) e.name];
    for (var start = 0; start < names.length; start += perSheet) {
      final chunk = names.sublist(start, (start + perSheet).clamp(0, names.length));
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(1280, 1000));
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF14122B)),
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Container(
              color: const Color(0xFF14122B),
              child: Column(children: [
                for (final name in chunk)
                  Expanded(
                    child: Row(children: [
                      SizedBox(width: 140, child: Padding(padding: const EdgeInsets.all(6), child: Text(name, style: const TextStyle(fontSize: 12, color: Colors.white)))),
                      for (final t in [0.0, 0.25, 0.5, 0.75])
                        Expanded(child: _Frame(name: name, t: t)),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
      ));
      await tester.pump();
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
      final bytes = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      await tester.runAsync(() async {
        File('$_outDir/sheet_${start ~/ perSheet}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  }, skip: _fontDir.isEmpty || _outDir.isEmpty);
}

class _Frame extends StatelessWidget {
  const _Frame({required this.name, required this.t});
  final String name;
  final double t;

  @override
  Widget build(BuildContext context) {
    final fig = gymFigureFor(name);
    if (fig == null) return const Center(child: Text('SEM DESENHO', style: TextStyle(color: Colors.red)));
    return LayoutBuilder(
      builder: (_, c) => Center(
        child: ExerciseFigure(animation: fig, size: c.biggest.shortestSide, animate: false, phase: t),
      ),
    );
  }
}
