import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import 'package:flutter/services.dart';
import '../guide/guide_service.dart';
import '../guide/guide_widgets.dart';

import '../services/auth_service.dart';
import '../services/health_sync_service.dart';
import '../services/profile_service.dart';
import '../services/weight_service.dart';
import '../widgets/scale_scan_sheet.dart';
import 'login_screen.dart';
import '../core/ui/insets.dart';
import '../core/ui/error_text.dart';
import '../core/ui/body_input.dart';
import '../core/ui/date_input.dart';

/// Lê o peso da balança Bluetooth (em kg). Nulo se a pessoa cancelar.
typedef ScaleReader = Future<double?> Function(BuildContext context);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.scaleReader = showScaleScanSheet});

  /// Troca a leitura da balança (nos testes não há Bluetooth).
  final ScaleReader scaleReader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _birthCtrl = TextEditingController();
  /// A pessoa tentou salvar com a data pela metade: mostra o aviso no campo até ela digitar de novo.
  bool _birthIncomplete = false;
  String? _heightError;
  String? _weightError;
  String? _sex;
  String? _activity;
  String? _goal;
  bool _loading = true;
  bool _saving = false;
  bool _healthOptIn = false;
  String? _error;

  /// O perfil não carregou (sem internet, servidor fora): mostra "Tentar de novo" junto do aviso.
  bool _loadFailed = false;

  static Map<String, String> get _goals => {
    'EMAGRECER': 'Emagrecer'.tr,
    'GANHAR_MASSA': 'Ganhar massa'.tr,
    'CONDICIONAMENTO': 'Condicionamento'.tr,
    'CORRIDA': 'Corrida'.tr,
    'ALONGAMENTO': 'Alongamento'.tr,
    'MANUTENCAO': 'Manutenção'.tr,
  };

  static Map<String, String> get _activities => {
    'SEDENTARIO': 'Sedentário'.tr,
    'LEVE': 'Leve'.tr,
    'MODERADO': 'Moderado'.tr,
    'INTENSO': 'Intenso'.tr,
    'MUITO_INTENSO': 'Muito intenso'.tr,
  };

  @override
  void initState() {
    super.initState();
    maybeShowGuideTip(context, GuideTip.profile);
    _load();
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _birthCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
      _error = null;
    });
    try {
      final p = await ProfileService.instance.getProfile();
      final health = await HealthSyncService.instance.load();
      // Conta sem peso no perfil (criada pelo app): usa o último peso medido, da balança ou da Evolução.
      final latestWeight = p.currentWeightKg == null ? await _latestMeasuredWeight() : null;
      if (!mounted) return;
      setState(() {
        // No mesmo formato em que se digita: vírgula e sem casa decimal quando não precisa.
        _heightCtrl.text = p.heightCm == null ? '' : formatCm(p.heightCm!);
        final weight = p.currentWeightKg ?? latestWeight;
        _weightCtrl.text = weight == null ? '' : formatKg(weight);
        _birthCtrl.text = _formatBirthForDisplay(p.birthDate);
        _sex = p.sex;
        _activity = p.activityLevel;
        _goal = p.goal;
        _healthOptIn = health;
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
        _loadFailed = true;
        _error = errorText(e);
      });
    }
  }

  /// Último peso registrado (medições vêm da mais nova para a mais antiga). Nunca falha a tela.
  Future<double?> _latestMeasuredWeight() async {
    try {
      final list = await WeightService.instance.list().timeout(ProfileService.requestTimeout);
      return list.isEmpty ? null : list.first.weightKg;
    } catch (_) {
      return null;
    }
  }

  /// Conecta na balança Bluetooth e põe o peso direto no campo (a pessoa confere e toca em Salvar).
  Future<void> _readScale() async {
    final kg = await widget.scaleReader(context);
    if (kg == null || !mounted) return;
    final rounded = double.parse(kg.toStringAsFixed(1));
    setState(() {
      _weightCtrl.text = formatKg(rounded);
      _weightError = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Peso da balança: ${formatKg(rounded)} kg. Toque em Salvar para guardar.')),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Confere tudo antes de enviar; cada motivo aparece embaixo do próprio campo.
      final height = checkHeightCm(_heightCtrl.text);
      final weight = checkWeightKg(_weightCtrl.text);
      final birth = _birthCtrl.text.trim().isEmpty ? null : checkBirthDate(_birthCtrl.text);
      if (!height.isValid || !weight.isValid || (birth != null && !birth.isValid)) {
        setState(() {
          _saving = false;
          _heightError = height.error;
          _weightError = weight.error;
          _birthIncomplete = birth != null && !birth.isValid && !birth.complete;
        });
        return;
      }
      final birthIso = birth == null ? null : _formatIso(birth.date!);
      await ProfileService.instance.updateProfile(
        heightCm: height.value,
        weightKg: weight.value,
        goal: _goal,
        sex: _sex,
        birthDate: birthIso,
        activityLevel: _activity,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Perfil atualizado'.tr)),
      );
      Navigator.of(context).pop();
    } on SessionExpiredException {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final passwordCtrl = TextEditingController();
    String? error;
    var busy = false;
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Excluir conta?'.tr),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Seus treinos, rotas de GPS, peso, perfil e assinatura neste app serão '
                'apagados para sempre. Se você assina o Foco Academia, cancele também '
                'na Google Play (Pagamentos e assinaturas).',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passwordCtrl,
                obscureText: true,
                enabled: !busy,
                decoration: InputDecoration(
                  labelText: 'Digite sua senha para confirmar'.tr,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: Colors.redAccent)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: Text('Cancelar'.tr),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: busy
                  ? null
                  : () async {
                      if (passwordCtrl.text.isEmpty) {
                        setLocal(() => error = 'Digite sua senha'.tr);
                        return;
                      }
                      setLocal(() {
                        busy = true;
                        error = null;
                      });
                      final result = await AuthService.instance.deleteAccount(passwordCtrl.text);
                      if (result == null) {
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } else {
                        setLocal(() {
                          busy = false;
                          error = result;
                        });
                      }
                    },
              child: Text(busy ? 'Excluindo...' : 'Excluir conta'.tr),
            ),
          ],
        ),
      ),
    );
    passwordCtrl.dispose();
    if (deleted == true && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(1900);
    var initial = _parseBirthDate(_birthCtrl.text) ?? DateTime(now.year - 25, 1, 1);
    if (initial.isAfter(today)) initial = today;
    if (initial.isBefore(first)) initial = first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
      // Para data de nascimento é mais rápido escolher o ano primeiro e depois o dia.
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Data de nascimento'.tr,
      cancelText: 'Cancelar'.tr,
      confirmText: 'Escolher'.tr,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _birthCtrl.text = _formatBr(picked);
      _birthIncomplete = false;
    });
  }

  /// Dica embaixo da altura: em centímetros, e avisa quando entendeu metros (1,60 -> 160 cm).
  String get _heightHelper {
    final h = checkHeightCm(_heightCtrl.text);
    if (h.convertedFromMeters && h.value != null) {
      return 'Entendi ${_heightCtrl.text.trim()} m como ${formatCm(h.value!)} cm.';
    }
    return 'Em centímetros. Ex.: 170 (se digitar 1,70, eu converto).'.tr;
  }

  /// Aviso embaixo do campo de data: dia que não existe, futuro ou data pela metade ao salvar.
  String? get _birthErrorText {
    final check = checkBirthDate(_birthCtrl.text);
    if (check.error != null) return check.error;
    if (_birthIncomplete && !check.complete && _birthCtrl.text.trim().isNotEmpty) {
      return 'Complete a data: dia, mês e ano. Ex.: 15/03/1988'.tr;
    }
    return null;
  }

  static String _formatBirthForDisplay(String? raw) {
    final parsed = _parseBirthDate(raw);
    return parsed == null ? (raw ?? '') : _formatBr(parsed);
  }

  static String _formatBr(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  static String _formatIso(DateTime d) {
    final month = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$month-$day';
  }

  static DateTime? _parseBirthDate(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;
    final iso = DateTime.tryParse(text);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 8) {
      final day = int.tryParse(digits.substring(0, 2));
      final month = int.tryParse(digits.substring(2, 4));
      final year = int.tryParse(digits.substring(4));
      if (day != null && month != null && year != null) {
        final candidate = DateTime(year, month, day);
        if (candidate.year == year && candidate.month == month && candidate.day == day) {
          return candidate;
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Perfil físico'.tr), actions: const [GuideHelpButton(GuideTip.profile)]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: scrollablePadding(context),
              children: [
                Text(
                  'Usados na estimativa de calorias (MET). Sempre uma estimativa.'.tr,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Health Connect / Apple Health'),
                  subtitle: Text(
                    'Opt-in para espelhar treinos outdoor no app de saúde do aparelho'.tr,
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: _healthOptIn,
                  onChanged: (v) async {
                    try {
                      await HealthSyncService.instance.setOptIn(v);
                      if (mounted) setState(() => _healthOptIn = v);
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Não foi possível salvar essa opção. Tente de novo.'.tr)),
                      );
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('weight-field'),
                  controller: _weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  onChanged: (_) => setState(() => _weightError = null),
                  decoration: InputDecoration(
                    labelText: 'Peso (kg)'.tr,
                    helperText: 'Em quilos. Ex.: 78,5. Ou toque no ícone para pegar da balança.'.tr,
                    helperMaxLines: 2,
                    errorText: _weightError,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      key: const Key('weight-scale'),
                      tooltip: 'Pegar o peso da balança Bluetooth'.tr,
                      icon: const Icon(Icons.bluetooth_searching_rounded),
                      onPressed: _readScale,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('height-field'),
                  controller: _heightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  onChanged: (_) => setState(() => _heightError = null),
                  decoration: InputDecoration(
                    labelText: 'Altura (cm)'.tr,
                    helperText: _heightHelper,
                    helperMaxLines: 2,
                    errorText: _heightError,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('birth-field'),
                  controller: _birthCtrl,
                  // Só números: as barras entram sozinhas (15031988 vira 15/03/1988).
                  keyboardType: TextInputType.number,
                  inputFormatters: const [BrDateInputFormatter()],
                  onChanged: (_) => setState(() => _birthIncomplete = false),
                  decoration: InputDecoration(
                    labelText: 'Data de nascimento'.tr,
                    // Rótulo sempre no alto: o formato DD/MM/AAAA fica visível dentro do campo desde o início.
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    hintText: 'DD/MM/AAAA',
                    helperText: 'Ex.: 15/03/1988. Digite só os números ou toque no calendário.'.tr,
                    helperMaxLines: 2,
                    errorText: _birthErrorText,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      key: const Key('birth-calendar'),
                      tooltip: 'Abrir calendário'.tr,
                      icon: const Icon(Icons.calendar_month_rounded),
                      onPressed: _pickBirthDate,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _sex,
                  decoration: InputDecoration(
                    labelText: 'Sexo'.tr,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(value: 'MASCULINO', child: Text('Masculino'.tr)),
                    DropdownMenuItem(value: 'FEMININO', child: Text('Feminino'.tr)),
                    DropdownMenuItem(value: 'NAO_INFORMADO', child: Text('Não informado'.tr)),
                  ],
                  onChanged: (v) => setState(() => _sex = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _activity,
                  decoration: InputDecoration(
                    labelText: 'Nível de atividade'.tr,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final e in _activities.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _activity = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _goal,
                  decoration: InputDecoration(
                    labelText: 'Objetivo'.tr,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final e in _goals.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _goal = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('profile-error'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                            const SizedBox(width: 10),
                            Expanded(child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
                          ],
                        ),
                        if (_loadFailed) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const Key('profile-retry'),
                            onPressed: _loading ? null : _load,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text('Tentar de novo'.tr),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Salvando...' : 'Salvar'.tr),
                ),
                if (AuthService.instance.role == 'ALUNO') ...[
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _confirmDeleteAccount,
                    icon: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                    label: Text(
                      'Excluir minha conta'.tr,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                  Text(
                    'Apaga seus treinos, rotas de GPS, peso e perfil. Não dá para desfazer.'.tr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ],
            ),
    );
  }
}
