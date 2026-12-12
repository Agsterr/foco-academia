import 'package:flutter/material.dart';
import '../l10n/strings.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';
import 'guide_content.dart';
import 'guide_service.dart';

/// Abre a folha com a dica da tela (quantas vezes a pessoa quiser).
Future<void> showGuideTip(BuildContext context, GuideTip tip) {
  final content = guideContentFor(tip);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        key: const Key('guide-tip'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const IconBadge(icon: Icons.lightbulb_rounded, gradient: AppTheme.goldGradient, size: 40, glow: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(content.title.tr, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            if (content.intro.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(content.intro.tr, style: const TextStyle(color: AppTheme.muted, fontSize: 14)),
            ],
            const SizedBox(height: 16),
            for (final (i, step) in content.steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppTheme.brand.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(step.icon, size: 18, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${i + 1}. ${step.text.tr}', style: const TextStyle(fontSize: 14.5, height: 1.3)),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            GradientButton(
              key: const Key('guide-tip-ok'),
              label: 'Entendi'.tr,
              icon: Icons.check_rounded,
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Na primeira vez que a pessoa abre a tela, mostra a dica dela. Chame no `initState`.
void maybeShowGuideTip(BuildContext context, GuideTip tip) {
  if (!GuideService.instance.enabled) return;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!context.mounted) return;
    if (await GuideService.instance.seen(tip)) return;
    if (!context.mounted) return;
    await GuideService.instance.markSeen(tip);
    if (!context.mounted) return;
    await showGuideTip(context, tip);
  });
}

/// Botão "?" para rever a dica da tela.
class GuideHelpButton extends StatelessWidget {
  const GuideHelpButton(this.tip, {super.key});

  final GuideTip tip;

  @override
  Widget build(BuildContext context) => IconButton(
        key: Key('guide-help-${tip.name}'),
        tooltip: 'Como usar esta tela'.tr,
        icon: const Icon(Icons.help_outline_rounded),
        onPressed: () => showGuideTip(context, tip),
      );
}

/// Mostra a dica na primeira vez que a tela abre (para telas sem estado próprio).
class GuideTipOnOpen extends StatefulWidget {
  const GuideTipOnOpen({super.key, required this.tip, required this.child});

  final GuideTip tip;
  final Widget child;

  @override
  State<GuideTipOnOpen> createState() => _GuideTipOnOpenState();
}

class _GuideTipOnOpenState extends State<GuideTipOnOpen> {
  @override
  void initState() {
    super.initState();
    maybeShowGuideTip(context, widget.tip);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
