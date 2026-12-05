package br.com.focodev.academia.auth;

/** Confere o token de identidade que o app recebe do Google e devolve quem é a pessoa. */
public interface GoogleIdTokenVerifier {

    /** Dados confiáveis da conta Google (só existem se o token foi validado). */
    record GoogleIdentity(String email, String name, boolean emailVerified) {}

    /** Lança {@link br.com.focodev.academia.exception.ApiException} se o token for inválido ou de outro app. */
    GoogleIdentity verify(String idToken);
}
