import 'dart:ui';

import 'translations.dart';

/// Idioma do app: pt (padrão), en ou es, escolhido pelo idioma do aparelho.
/// Textos novos entram em `translations.dart` com a chave em português; sem tradução o texto aparece em português.
class AppLang {
  static String code = 'pt';

  static const supported = [Locale('pt', 'BR'), Locale('en'), Locale('es')];

  /// Escolhe o idioma pelo aparelho: pt e es como estão, qualquer outro cai em inglês.
  static Locale resolve(Locale? device, Iterable<Locale> _) {
    final lang = device?.languageCode ?? 'pt';
    final picked = lang == 'pt' ? supported[0] : (lang == 'es' ? supported[2] : supported[1]);
    code = picked.languageCode;
    return picked;
  }
}

extension Tr on String {
  /// Traduz um texto escrito em português para o idioma atual.
  String get tr {
    if (AppLang.code == 'pt') return this;
    final t = kTranslations[this];
    if (t == null) return this;
    return AppLang.code == 'es' ? t.$2 : t.$1;
  }

  /// Como [tr], trocando `{nome}` pelos valores de [args].
  String trf(Map<String, Object?> args) {
    var s = tr;
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }
}
