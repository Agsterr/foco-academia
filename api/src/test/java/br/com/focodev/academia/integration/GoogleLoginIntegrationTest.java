package br.com.focodev.academia.integration;

import br.com.focodev.academia.auth.GoogleIdTokenVerifier;
import br.com.focodev.academia.auth.GoogleIdTokenVerifier.GoogleIdentity;
import br.com.focodev.academia.domain.User;
import br.com.focodev.academia.domain.UserRole;
import br.com.focodev.academia.exception.ApiException;
import br.com.focodev.academia.repository.UserRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Entrar com a conta Google; a validação do token no Google é simulada. */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class GoogleLoginIntegrationTest {

    @Autowired MockMvc mockMvc;
    @Autowired ObjectMapper objectMapper;
    @Autowired UserRepository userRepository;
    @Autowired PasswordEncoder passwordEncoder;

    @MockitoBean GoogleIdTokenVerifier verifier;

    private String email;

    @BeforeEach
    void setUp() {
        email = "google-" + UUID.randomUUID().toString().substring(0, 8) + "@gmail.com";
    }

    private org.springframework.test.web.servlet.ResultActions google(String idToken) throws Exception {
        MockHttpServletRequestBuilder req = post("/api/auth/google")
                .header("X-Real-IP", "10.1." + (int) (Math.random() * 250) + "." + (int) (Math.random() * 250))
                .contentType(MediaType.APPLICATION_JSON)
                .content(objectMapper.writeValueAsString(Map.of(
                        "idToken", idToken, "deviceId", "dev-" + email, "appClient", "MOBILE")));
        return mockMvc.perform(req);
    }

    @Test
    void newGoogleAccountBecomesIndependentStudent() throws Exception {
        when(verifier.verify("tok")).thenReturn(new GoogleIdentity(email, "Maria Souza", true));

        google("tok").andExpect(status().isOk())
                .andExpect(jsonPath("$.token").isNotEmpty())
                .andExpect(jsonPath("$.user.email").value(email))
                .andExpect(jsonPath("$.user.name").value("Maria Souza"))
                .andExpect(jsonPath("$.user.role").value("ALUNO"));

        assertThat(userRepository.findByEmailIgnoreCase(email)).isPresent();
    }

    @Test
    void existingEmailAccountEntersTheSameAccount() throws Exception {
        User user = new User();
        user.setEmail(email);
        user.setName("Joao");
        user.setRole(UserRole.ALUNO);
        user.setPasswordHash(passwordEncoder.encode("senha123"));
        userRepository.save(user);
        when(verifier.verify("tok")).thenReturn(new GoogleIdentity(email, "Outro Nome", true));

        google("tok").andExpect(status().isOk())
                .andExpect(jsonPath("$.user.id").value(user.getId().toString()))
                .andExpect(jsonPath("$.user.name").value("Joao"));
        assertThat(userRepository.findAll().stream().filter(u -> u.getEmail().equals(email))).hasSize(1);
    }

    @Test
    void invalidTokenIsRejected() throws Exception {
        when(verifier.verify("ruim")).thenThrow(new ApiException("inválido", HttpStatus.UNAUTHORIZED));
        google("ruim").andExpect(status().isUnauthorized());
    }

    @Test
    void platformAdminCannotUseGoogle() throws Exception {
        User admin = new User();
        admin.setEmail(email);
        admin.setName("Admin");
        admin.setRole(UserRole.ADMIN);
        admin.setPasswordHash(passwordEncoder.encode("senha123"));
        userRepository.save(admin);
        when(verifier.verify("tok")).thenReturn(new GoogleIdentity(email, "Admin", true));

        google("tok").andExpect(status().isBadRequest());
    }
}
