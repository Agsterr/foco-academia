import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../guide/guide_service.dart';
import '../guide/guide_widgets.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';

import '../core/ui/insets.dart';
import '../services/auth_service.dart';
import '../services/workout_service.dart';
import 'login_screen.dart';
import 'program_editor_screen.dart';
import 'templates_screen.dart';

/// Todas as fichas do aluno: as da academia (só leitura) e as próprias (editar, apagar).
/// A ficha ativa é a que aparece em Musculação.
class MyProgramsScreen extends StatefulWidget {
  const MyProgramsScreen({super.key});

  @override
  State<MyProgramsScreen> createState() => _MyProgramsScreenState();
}

class _MyProgramsScreenState extends State<MyProgramsScreen> {
  List<WorkoutProgram> _programs = const [];
  bool _loading = true;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    maybeShowGuideTip(context, GuideTip.myPrograms);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await WorkoutService.instance.listPrograms();
      if (!mounted) return;
      setState(() {
        _programs = list;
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
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _changed = true;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openEditor([WorkoutProgram? program]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProgramEditorScreen(program: program)),
    );
    if (saved == true) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _confirmDelete(WorkoutProgram program) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Apagar treino?'.tr),
        content: Text('"{0}" sai da sua lista. Os treinos que você já fez continuam no histórico.'.trf({'0': program.title})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancelar'.tr)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Apagar'.tr)),
        ],
      ),
    );
    if (ok == true) await _run(() => WorkoutService.instance.deleteProgram(program.id));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text('Meus treinos'.tr), actions: const [GuideHelpButton(GuideTip.myPrograms)]),
        floatingActionButton: Padding(
          padding: EdgeInsets.only(bottom: systemBottomInset(context)),
          child: FloatingActionButton.extended(
            key: const Key('create-program'),
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add_rounded),
            label: Text('Montar treino'.tr),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: scrollablePadding(context).copyWith(bottom: 96 + systemBottomInset(context)),
                  children: [
                    VibrantTile(
                        icon: Icons.auto_awesome_rounded,
                        gradient: AppTheme.berryGradient,
                        title: 'Treinos prontos'.tr,
                        subtitle: 'Musculação, corrida, spinning e bike por nível'.tr,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const TemplatesScreen()),
                          );
                          _changed = true;
                          await _load();
                        },
                    ),
                    const SizedBox(height: 12),
                    if (_error != null)
                      Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
                    else if (_programs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Você ainda não tem treinos. Monte o seu ou escolha um treino pronto.'.tr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white54),
                        ),
                      )
                    else
                      for (final p in _programs) _programCard(p),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _programCard(WorkoutProgram p) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: p.active
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AppTheme.green, width: 1.4),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: p.ownedByStudent ? Icons.edit_note_rounded : Icons.fitness_center_rounded,
                  gradient: p.active ? AppTheme.freshGradient : (p.ownedByStudent ? AppTheme.berryGradient : AppTheme.fireGradient),
                  size: 40,
                  glow: false,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                if (p.active)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('Ativo'.tr, style: const TextStyle(color: AppTheme.green, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${p.originLabel} · ${p.trainingDays} ${p.trainingDays == 1 ? 'dia' : 'dias'} de treino',
              style: const TextStyle(color: Colors.white60, fontSize: 13),
            ),
            Row(
              children: [
                if (!p.active)
                  TextButton(
                    onPressed: () => _run(() => WorkoutService.instance.activateProgram(p.id)),
                    child: Text('Usar este'.tr),
                  ),
                const Spacer(),
                if (p.ownedByStudent) ...[
                  IconButton(
                    tooltip: 'Editar'.tr,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _openEditor(p),
                  ),
                  IconButton(
                    tooltip: 'Apagar'.tr,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _confirmDelete(p),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
