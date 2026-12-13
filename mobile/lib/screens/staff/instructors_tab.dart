import 'package:flutter/material.dart';
import '../../l10n/strings.dart';

import '../../services/staff_service.dart';
import 'invite_sheet.dart';
import 'person_form.dart';
import 'staff_home_screen.dart';

/// Instrutores da academia com alunos, treinos do mês, nota média e recados pendentes.
class InstructorsTab extends StatefulWidget {
  const InstructorsTab({super.key, required this.service});

  final StaffService service;

  @override
  State<InstructorsTab> createState() => _InstructorsTabState();
}

class _InstructorsTabState extends State<InstructorsTab> {
  final _listKey = GlobalKey<AsyncListViewState<InstructorStats>>();

  Future<void> _add() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text('Convidar por link (recomendado)'.tr),
              subtitle: Text('O instrutor toca no link e cria a própria senha'.tr),
              onTap: () => Navigator.pop(context, 'invite'),
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_rounded),
              title: Text('Cadastrar com e-mail e senha'.tr),
              onTap: () => Navigator.pop(context, 'create'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'invite') await showCreateInvite(context, service: widget.service, role: 'INSTRUTOR');
    if (choice == 'create') await _create();
  }

  Future<void> _actions(InstructorStats i) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(i.email)),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.phonelink_erase_rounded),
              title: Text('Liberar aparelho'.tr),
              subtitle: Text('Trocou de celular: libera para entrar no novo'.tr),
              onTap: () => Navigator.pop(context, 'release'),
            ),
            ListTile(
              leading: Icon(i.active ? Icons.block_rounded : Icons.check_circle_outline_rounded),
              title: Text(i.active ? 'Desativar instrutor' : 'Reativar instrutor'.tr),
              onTap: () => Navigator.pop(context, 'active'),
            ),
          ],
        ),
      ),
    );
    if (choice == 'active') await _toggle(i);
    if (choice == 'release') {
      try {
        await widget.service.releaseDevices(i.id);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Aparelho liberado.'.tr)));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }

  Future<void> _create() async {
    final created = await showPersonForm(
      context,
      title: 'Novo instrutor'.tr,
      onSubmit: (name, email, password, _) =>
          widget.service.createInstructor(name: name, email: email, password: password),
    );
    if (created == true) _listKey.currentState?.reload();
  }

  Future<void> _toggle(InstructorStats i) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(i.active ? 'Desativar {0}?'.trf({'0': i.name}) : 'Reativar {0}?'.trf({'0': i.name})),
        content: Text(i.active
            ? 'Ele não consegue mais entrar. Os alunos dele continuam na academia; troque o instrutor deles na aba Alunos.'
            : 'Ele volta a entrar no app.'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancelar'.tr)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(i.active ? 'Desativar' : 'Reativar'.tr)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.service.setActive(i.id, !i.active);
      _listKey.currentState?.reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-instructor'),
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text('Instrutor'.tr),
      ),
      body: AsyncListView<InstructorStats>(
        key: _listKey,
        load: widget.service.instructors,
        empty: 'Nenhum instrutor ainda. Toque em "Instrutor" para convidar.'.tr,
        itemBuilder: (context, i, _) => Card(
          child: ListTile(
            onTap: () => _actions(i),
            leading: PersonAvatar(name: i.name, dimmed: !i.active),
            title: Text(i.active ? i.name : '{0} (desativado)'.trf({'0': i.name})),
            subtitle: Text(
              '{0} alunos · {1} treinos em 30 dias'.trf({'0': i.students, '1': i.sessions30d}) +
              (i.pendingSuggestions > 0 ? '\n{0} recado(s) sem resposta'.trf({'0': i.pendingSuggestions}) : ''),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            isThreeLine: i.pendingSuggestions > 0,
            trailing: i.averageRating == null
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                      Text(i.averageRating!.toStringAsFixed(1).replaceAll('.', ',')),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
