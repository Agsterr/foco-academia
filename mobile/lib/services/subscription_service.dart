import 'dart:async';
import '../l10n/strings.dart';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'auth_service.dart';

/// Estado da assinatura vindo da API (quem decide o acesso é o servidor, não o app).
class SubscriptionStatus {
  const SubscriptionStatus({
    required this.premium,
    required this.reason,
    this.expiresAt,
    this.autoRenewing = false,
    this.enforced = false,
    this.storeConfigured = false,
    this.productIds = const ['foco_academia_mensal'],
    this.academyStudent = false,
  });

  final bool premium;

  /// COURTESY, TRIAL, SUBSCRIPTION ou NONE.
  final String reason;
  final DateTime? expiresAt;
  final bool autoRenewing;
  final bool enforced;
  final bool storeConfigured;
  final List<String> productIds;

  /// Aluno de academia ou personal: paga o plano reduzido.
  final bool academyStudent;

  /// E-mail liberado: não paga.
  bool get courtesy => reason == 'COURTESY';
  bool get onTrial => reason == 'TRIAL';
  bool get subscribed => reason == 'SUBSCRIPTION';

  int? get daysLeft {
    final end = expiresAt;
    if (end == null) return null;
    final hours = end.difference(DateTime.now()).inHours;
    return hours <= 0 ? 0 : (hours / 24).ceil();
  }

  /// Linha curta para o cartão da tela inicial.
  String get summary {
    if (courtesy) return 'Acesso liberado para sua conta'.tr;
    if (onTrial) {
      final d = daysLeft ?? 0;
      return d <= 1 ? 'Teste grátis termina hoje'.tr : 'Teste grátis: faltam {d} dias'.trf({'d': d});
    }
    if (subscribed) return autoRenewing ? 'Assinatura ativa'.tr : 'Ativo até {d}'.trf({'d': _date(expiresAt)});
    return 'Assine para continuar treinando'.tr;
  }

  static String _date(DateTime? d) {
    if (d == null) return '';
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
  }

  factory SubscriptionStatus.fromJson(Map<String, dynamic> json) => SubscriptionStatus(
        premium: json['premium'] as bool? ?? false,
        reason: json['reason'] as String? ?? 'NONE',
        expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
        autoRenewing: json['autoRenewing'] as bool? ?? false,
        enforced: json['enforced'] as bool? ?? false,
        storeConfigured: json['storeConfigured'] as bool? ?? false,
        productIds: (json['productIds'] as List<dynamic>?)?.cast<String>() ??
            const ['foco_academia_mensal'],
        academyStudent: json['academyStudent'] as bool? ?? false,
      );
}

/// Plano à venda, com o preço que a Play Store mostra no país do usuário.
class StorePlan {
  const StorePlan({required this.id, required this.title, required this.price, this.trial = false, this.details});

  final String id;
  final String title;
  /// Mensalidade cobrada depois de qualquer período grátis.
  final String price;

  /// A compra começa com o teste grátis da Play Store.
  final bool trial;
  final ProductDetails? details;

  bool get yearly => id.contains('anual');
}

/// A Play devolve uma entrada por plano e por oferta do mesmo produto. Fica uma por produto: a com
/// teste grátis quando a conta ainda pode usar (a Play só envia ofertas elegíveis).
List<StorePlan> onePlanPerProduct(Iterable<StorePlan> all) {
  final byId = <String, StorePlan>{};
  for (final plan in all) {
    final current = byId[plan.id];
    if (current == null || (plan.trial && !current.trial)) byId[plan.id] = plan;
  }
  return byId.values.toList()..sort((a, b) => a.yearly ? 1 : (b.yearly ? -1 : 0));
}

StorePlan _planFrom(ProductDetails p) {
  var price = p.price;
  var trial = false;
  if (p is GooglePlayProductDetails && p.subscriptionIndex != null) {
    final phases = p.productDetails.subscriptionOfferDetails![p.subscriptionIndex!].pricingPhases;
    trial = phases.first.priceAmountMicros == 0;
    price = phases.last.formattedPrice;
  }
  return StorePlan(id: p.id, title: p.title, price: price, trial: trial, details: p);
}

/// Loja de compras (Google Play). Interface para os testes não dependerem do plugin.
abstract class StoreGateway {
  Future<bool> isAvailable();
  Future<List<StorePlan>> plans(List<String> ids);
  Future<bool> buy(StorePlan plan);
  Future<void> restore();
  Stream<List<PurchaseDetails>> get purchases;
  Future<void> complete(PurchaseDetails purchase);
}

class PlayStoreGateway implements StoreGateway {
  // Acesso preguiçoso: criar a instância já conecta ao Google Play.
  InAppPurchase get _iap => InAppPurchase.instance;

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StorePlan>> plans(List<String> ids) async {
    final response = await _iap.queryProductDetails(ids.toSet());
    return onePlanPerProduct(response.productDetails.map(_planFrom));
  }

  @override
  Future<bool> buy(StorePlan plan) =>
      _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: plan.details!));

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Stream<List<PurchaseDetails>> get purchases => _iap.purchaseStream;

  @override
  Future<void> complete(PurchaseDetails purchase) => _iap.completePurchase(purchase);
}

/// Assinatura do Foco Academia: compra no Google Play, confirmação no servidor e estado de acesso.
class SubscriptionService {
  SubscriptionService._();
  static final instance = SubscriptionService._();

  StoreGateway store = PlayStoreGateway();
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  /// Avisa a tela de assinatura sobre o resultado de uma compra.
  final _events = StreamController<String>.broadcast();
  Stream<String> get events => _events.stream;

  SubscriptionStatus? _last;
  SubscriptionStatus? get last => _last;

  /// Aluno e instrutor de academia assinam pelo mesmo fluxo, em rotas separadas do servidor.
  String get _base => AuthService.instance.role == 'INSTRUTOR' ? '/api/instructor' : '/api/student';

  Future<SubscriptionStatus> status() async {
    final data = await AuthService.instance.get('$_base/subscription');
    return _last = SubscriptionStatus.fromJson(data);
  }

  /// Escuta compras da loja (inclusive as concluídas com o app fechado). Chamar ao abrir o app.
  void listen() {
    _purchaseSub ??= store.purchases.listen(_handlePurchases, onError: (_) {});
  }

  /// Só para testes: troca a loja e volta a escutar as compras dela.
  Future<void> debugListenForTests(StoreGateway fake) async {
    await _purchaseSub?.cancel();
    _purchaseSub = null;
    store = fake;
    listen();
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      var finish = true;
      switch (p.status) {
        case PurchaseStatus.pending:
          finish = false;
          _events.add('Pagamento em processamento…');
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          try {
            final data = await AuthService.instance.post('$_base/subscription/google-play', {
              'productId': p.productID,
              'purchaseToken': p.verificationData.serverVerificationData,
            });
            _last = SubscriptionStatus.fromJson(data);
            _events.add('ok');
          } catch (e) {
            // Sem confirmar no servidor, não conclui: o Google entrega a compra de novo
            // na próxima abertura do app e tentamos outra vez (e não estorna antes de 3 dias).
            finish = false;
            _events.add(e.toString().replaceFirst('Exception: ', ''));
          }
        case PurchaseStatus.error:
          _events.add(p.error?.message ?? 'Não foi possível concluir a compra.'.tr);
        case PurchaseStatus.canceled:
          _events.add('Compra cancelada.'.tr);
      }
      if (finish && p.pendingCompletePurchase) {
        await store.complete(p);
      }
    }
  }
}
