import 'dart:async';
import '../l10n/strings.dart';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/vibrant.dart';
import '../core/ui/insets.dart';
import '../services/auth_service.dart';
import '../services/subscription_service.dart';

/// Assinatura do Foco Academia: não há plano grátis nem "premium". Depois do teste, só usa quem assina.
/// Com [blocked] a tela substitui o app inteiro (teste acabou) e só oferece assinar, restaurar ou sair.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.reason, this.blocked = false, this.onChanged, this.onLogout});

  /// Teste grátis acabou: sem botão de voltar; o app só volta depois de assinar.
  final bool blocked;

  /// Chamado quando a assinatura muda (compra confirmada).
  final VoidCallback? onChanged;

  /// Sair da conta (usado quando [blocked]).
  final VoidCallback? onLogout;

  /// Mensagem de por que a tela abriu (ex.: recurso bloqueado).
  final String? reason;

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _service = SubscriptionService.instance;
  SubscriptionStatus? _status;
  List<StorePlan> _plans = const [];
  bool _storeAvailable = false;
  bool _loading = true;
  bool _buying = false;
  String? _message;
  StreamSubscription<String>? _events;

  static List<(IconData, String, String)> get _staffBenefits => [
    (Icons.groups_rounded, 'Seus alunos'.tr, 'Vincule alunos e acompanhe o desempenho de cada um'.tr),
    (Icons.edit_note_rounded, 'Fichas de treino'.tr, 'Monte e envie a ficha para o aluno'.tr),
    (Icons.forum_rounded, 'Retorno'.tr, 'Veja como o aluno avaliou cada treino'.tr),
  ];

  static List<(IconData, String, String)> get _benefits => [
    (Icons.lock_open_rounded, 'Tudo liberado'.tr, 'Treino em casa, academia, corrida e bike, sem limite'.tr),
    (Icons.edit_note_rounded, 'Monte seus treinos'.tr, 'Fichas por dia da semana com 70+ exercícios'.tr),
    (Icons.directions_run_rounded, 'Corrida guiada'.tr, 'Fases de corrida e caminhada avisadas no fone'.tr),
    (Icons.insights_rounded, 'Evolução'.tr, 'Histórico, calorias e progresso'.tr),
  ];

  @override
  void initState() {
    super.initState();
    _events = _service.events.listen(_onEvent);
    _load();
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    SubscriptionStatus? status;
    var plans = <StorePlan>[];
    var available = false;
    try {
      status = await _service.status();
    } catch (_) {}
    try {
      available = await _service.store.isAvailable();
      if (available) {
        plans = await _service.store.plans(status?.productIds ?? const ['foco_academia_mensal']);
      }
    } catch (_) {
      available = false;
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _plans = plans;
      _storeAvailable = available;
      _loading = false;
    });
  }

  void _onEvent(String event) {
    if (!mounted) return;
    if (event == 'ok') {
      setState(() {
        _buying = false;
        _status = _service.last ?? _status;
        _message = 'Pronto! Assinatura ativa.'.tr;
      });
      widget.onChanged?.call();
      return;
    }
    setState(() {
      _buying = event.startsWith('Pagamento em processamento');
      _message = event.tr;
    });
  }

  Future<void> _buy(StorePlan plan) async {
    setState(() {
      _buying = true;
      _message = null;
    });
    try {
      await _service.store.buy(plan);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buying = false;
        _message = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _restore() async {
    setState(() => _message = 'Procurando compras anteriores…'.tr);
    try {
      await _service.store.restore();
    } catch (e) {
      if (mounted) setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    // Conta que nunca assinou: o teste grátis é o da Play Store (cartão cadastrado agora, cobrança só depois).
    // Com a loja carregada, quem diz se há teste grátis é a oferta que a Play mandou.
    final firstTime = _plans.isNotEmpty
        ? _plans.any((p) => p.trial)
        : status != null && status.reason == 'NONE' && status.expiresAt == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.blocked ? 'Assine para continuar'.tr : 'Assinatura'.tr),
        automaticallyImplyLeading: !widget.blocked,
        actions: [
          if (widget.blocked && widget.onLogout != null)
            IconButton(
              key: const Key('blocked-logout'),
              tooltip: 'Sair da conta'.tr,
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: scrollablePadding(context, all: 20),
              children: [
                HeroCard(
                  gradient: AppTheme.goldGradient,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 44),
                      const SizedBox(height: 10),
                      Text(
                        widget.blocked ? (firstTime ? 'Comece seus 14 dias grátis'.tr : 'Seu teste grátis acabou'.tr) : 'Assine o Foco Academia'.tr,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.blocked
                            ? (firstTime
                                ? 'Cadastre a forma de pagamento na Play Store. Você só paga depois dos 14 dias e pode cancelar antes, sem custo.'.tr
                                : 'Para continuar usando o app, assine. Seus dados e seu histórico ficam guardados.'.tr)
                            : (status?.summary ?? 'Um plano só: tudo liberado'.tr),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                if (widget.reason != null) ...[
                  const SizedBox(height: 12),
                  Text(widget.reason!, style: const TextStyle(color: Colors.amberAccent)),
                ],
                const SizedBox(height: 16),
                for (final (i, (icon, title, subtitle)) in (AuthService.instance.isStaff ? _staffBenefits : _benefits).indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: IconBadge(
                      icon: icon,
                      gradient: const [
                        AppTheme.fireGradient,
                        AppTheme.berryGradient,
                        AppTheme.oceanGradient,
                        AppTheme.freshGradient,
                      ][i % 4],
                      size: 42,
                      glow: false,
                    ),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(subtitle),
                  ),
                const SizedBox(height: 12),
                if (status?.academyStudent ?? false)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Preço de aluno de academia ou personal. Inclui a ficha do seu instrutor.'.tr,
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (status?.courtesy ?? false)
                  Text(
                    'Sua conta tem acesso liberado: você não precisa assinar.'.tr,
                    textAlign: TextAlign.center,
                  )
                else if (status?.subscribed ?? false)
                  Text(
                    'Sua assinatura está ativa. Para cancelar, use Assinaturas na Play Store.'.tr,
                    textAlign: TextAlign.center,
                  )
                else if (!_storeAvailable || _plans.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.outline),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'A assinatura é feita pela Play Store. Instale o Foco Academia pela Play Store para assinar — seus treinos continuam na mesma conta.'.tr,
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (final plan in _plans)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FilledButton(
                        key: Key('buy-${plan.id}'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(60),
                          backgroundColor: plan.yearly ? AppTheme.orange : AppTheme.brand,
                        ),
                        onPressed: _buying ? null : () => _buy(plan),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              plan.trial
                                  ? 'Começar 14 dias grátis'.tr
                                  : (plan.yearly ? 'Anual · {p}'.tr : 'Mensal · {p}'.tr).trf({'p': plan.price}),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (plan.trial)
                              Text('depois {p} por mês'.trf({'p': plan.price}), style: const TextStyle(fontSize: 12))
                            else if (plan.yearly)
                              Text('o melhor preço por mês'.tr, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                if (_message != null) ...[
                  const SizedBox(height: 8),
                  Text(_message!, textAlign: TextAlign.center),
                ],
                if (_storeAvailable && !(status?.courtesy ?? false))
                  TextButton(
                    onPressed: _buying ? null : _restore,
                    child: Text('Já assinei — restaurar compra'.tr),
                  ),
                const SizedBox(height: 8),
                Text(
                  firstTime
                      ? '${'Renova automaticamente pelo mesmo valor até você cancelar na Play Store.'.tr} '
                          '${'Teste de 14 dias grátis pela Play Store: cancele em Assinaturas na Play Store antes do fim para não pagar.'.tr}'
                      : 'Renova automaticamente pelo mesmo valor até você cancelar na Play Store.'.tr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
