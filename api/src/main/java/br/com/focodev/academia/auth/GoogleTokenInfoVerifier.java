package br.com.focodev.academia.auth;

import br.com.focodev.academia.exception.ApiException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;

/**
 * Valida o ID token no endpoint oficial do Google (assinatura, validade e emissor são conferidos lá)
 * e aqui confere que o token foi emitido para o nosso app (campo {@code aud}).
 */
@Component
public class GoogleTokenInfoVerifier implements GoogleIdTokenVerifier {

    private static final String TOKEN_INFO = "https://oauth2.googleapis.com/tokeninfo?id_token=";

    private final List<String> clientIds;
    private final ObjectMapper mapper = new ObjectMapper();
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    public GoogleTokenInfoVerifier(@Value("${app.google.client-ids:}") String clientIds) {
        this.clientIds = Arrays.stream(clientIds.split(","))
                .map(String::trim).filter(s -> !s.isEmpty()).toList();
    }

    @Override
    public GoogleIdentity verify(String idToken) {
        if (clientIds.isEmpty()) {
            throw new ApiException("Entrar com o Google ainda não está disponível. Use seu e-mail e senha.",
                    HttpStatus.SERVICE_UNAVAILABLE);
        }
        if (idToken == null || idToken.isBlank()) {
            throw invalid();
        }
        try {
            HttpRequest request = HttpRequest.newBuilder(
                            URI.create(TOKEN_INFO + URLEncoder.encode(idToken.trim(), StandardCharsets.UTF_8)))
                    .timeout(Duration.ofSeconds(8)).GET().build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) throw invalid();
            return parse(mapper.readTree(response.body()));
        } catch (ApiException e) {
            throw e;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw unavailable();
        } catch (Exception e) {
            throw unavailable();
        }
    }

    /** Separado para teste: confere emissor, app de destino e e-mail. */
    GoogleIdentity parse(JsonNode json) {
        String iss = json.path("iss").asText("");
        if (!iss.equals("accounts.google.com") && !iss.equals("https://accounts.google.com")) throw invalid();
        if (!clientIds.contains(json.path("aud").asText(""))) throw invalid();
        String email = json.path("email").asText("").trim().toLowerCase();
        boolean verified = "true".equalsIgnoreCase(json.path("email_verified").asText("false"));
        if (email.isEmpty() || !verified) {
            throw new ApiException("Sua conta Google não tem e-mail verificado.");
        }
        return new GoogleIdentity(email, json.path("name").asText(""), true);
    }

    private static ApiException invalid() {
        return new ApiException("Não foi possível confirmar sua conta Google. Tente novamente.", HttpStatus.UNAUTHORIZED);
    }

    private static ApiException unavailable() {
        return new ApiException("Não foi possível falar com o Google agora. Tente novamente.", HttpStatus.SERVICE_UNAVAILABLE);
    }
}
