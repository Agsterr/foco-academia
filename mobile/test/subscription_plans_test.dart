import 'package:flutter_test/flutter_test.dart';
import 'package:foco_academia_mobile/services/subscription_service.dart';

void main() {
  const base = StorePlan(id: 'foco_academia_mensal', title: 'Mensal', price: 'R\$ 19,99');
  const offer = StorePlan(id: 'foco_academia_mensal', title: 'Mensal', price: 'R\$ 19,99', trial: true);

  test('a Play manda plano e oferta: fica só o que tem teste grátis, em qualquer ordem', () {
    expect(onePlanPerProduct([base, offer]).single.trial, isTrue);
    expect(onePlanPerProduct([offer, base]).single.trial, isTrue);
  });

  test('quem já usou o teste só recebe o plano normal', () {
    expect(onePlanPerProduct([base]).single.trial, isFalse);
  });
}
