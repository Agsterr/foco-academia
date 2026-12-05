package br.com.focodev.academia.auth;

import br.com.focodev.academia.exception.ApiException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class GoogleTokenInfoVerifierTest {

    private final GoogleTokenInfoVerifier verifier = new GoogleTokenInfoVerifier("meu-app.apps.googleusercontent.com");
    private final ObjectMapper mapper = new ObjectMapper();

    private GoogleIdTokenVerifier.GoogleIdentity parse(String json) throws Exception {
        return verifier.parse(mapper.readTree(json));
    }

    @Test
    void acceptsTokenFromOurApp() throws Exception {
        var id = parse("{\"iss\":\"https://accounts.google.com\",\"aud\":\"meu-app.apps.googleusercontent.com\","
                + "\"email\":\"Ana@Gmail.com\",\"email_verified\":\"true\",\"name\":\"Ana\"}");
        assertEquals("ana@gmail.com", id.email());
        assertEquals("Ana", id.name());
    }

    @Test
    void rejectsTokenIssuedForAnotherApp() {
        assertThrows(ApiException.class, () -> parse(
                "{\"iss\":\"accounts.google.com\",\"aud\":\"outro-app\",\"email\":\"a@b.com\",\"email_verified\":\"true\"}"));
    }

    @Test
    void rejectsUnverifiedEmail() {
        assertThrows(ApiException.class, () -> parse(
                "{\"iss\":\"accounts.google.com\",\"aud\":\"meu-app.apps.googleusercontent.com\",\"email\":\"a@b.com\",\"email_verified\":\"false\"}"));
    }

    @Test
    void disabledWhenNoClientIdConfigured() {
        var off = new GoogleTokenInfoVerifier("");
        assertThrows(ApiException.class, () -> off.verify("qualquer"));
    }
}
