import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:foco_academia_mobile/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, dynamic>> googleCalls;
  late List<bool> silentFlags;
  String? idToken;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    googleCalls = [];
    silentFlags = [];
    idToken = 'id-token-do-google';
    AuthService.instance
      ..token = null
      ..googleIdTokenProvider = ({required bool silent}) async {
        silentFlags.add(silent);
        return idToken;
      };
  });

  MockClient api() => MockClient((request) async {
        switch (request.url.path) {
          case '/api/auth/google':
            googleCalls.add(jsonDecode(request.body) as Map<String, dynamic>);
            return http.Response(
              jsonEncode({
                'token': 'token-google',
                'user': {'name': 'Maria', 'role': 'ALUNO', 'academySlug': ''},
              }),
              200,
            );
          case '/api/auth/refresh':
            return http.Response('{}', 401);
        }
        return http.Response('{}', 200);
      });

  test('entrar com o Google manda o token ao servidor e abre a sessão', () async {
    await http.runWithClient(() async {
      expect(await AuthService.instance.loginWithGoogle(), isTrue);
    }, api);

    expect(googleCalls.single['idToken'], 'id-token-do-google');
    expect(AuthService.instance.token, 'token-google');
    expect(AuthService.instance.role, 'ALUNO');
    expect(AuthService.instance.userName, 'Maria');
  });

  test('fechar a janela do Google não entra nem dá erro', () async {
    idToken = null;
    await http.runWithClient(() async {
      expect(await AuthService.instance.loginWithGoogle(), isFalse);
    }, api);

    expect(googleCalls, isEmpty);
    expect(AuthService.instance.token, isNull);
  });

  test('token vencido de quem entrou pelo Google renova sozinho em silêncio', () async {
    await http.runWithClient(() async {
      await AuthService.instance.loginWithGoogle();
      silentFlags.clear();
      expect(await AuthService.instance.refreshSession(), isTrue);
    }, api);

    expect(silentFlags, [true]);
    expect(googleCalls, hasLength(2));
  });
}
