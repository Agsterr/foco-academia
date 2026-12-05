import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/gym_figures.dart';
import 'exercise_figure.dart';

/// Boneco animado mostrando o movimento do exercício de academia (quando o exercício tem desenho).
/// Quem monta o treino sem instrutor vê como se faz; se o instrutor mandou foto ou vídeo, esse tem prioridade.
class GymMovementCard extends StatelessWidget {
  const GymMovementCard({super.key, required this.name, this.color = AppTheme.accent, this.size = 190});

  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final figure = gymFigureFor(name);
    if (figure == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        key: const Key('gym-movement'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            ExerciseFigure(animation: figure, color: color, size: size),
            const Text('Veja o movimento', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Miniatura parada do movimento, para listas.
class GymMovementThumb extends StatelessWidget {
  const GymMovementThumb({super.key, required this.name, this.size = 60});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final figure = gymFigureFor(name);
    if (figure == null) return SizedBox(width: size, height: size);
    return ExerciseFigure(animation: figure, size: size, animate: false, showFloor: false, phase: 0.5);
  }
}

/// Folha com o movimento animado e a descrição, aberta ao tocar no exercício antes de escolher.
Future<void> showMovementSheet(BuildContext context, {required String name, String? description}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            GymMovementCard(name: name, size: 230),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(description, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            ],
          ],
        ),
      ),
    ),
  );
}
