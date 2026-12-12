package br.com.focodev.academia.integration;

import br.com.focodev.academia.billing.GooglePlayVerifier;
import br.com.focodev.academia.repository.SubscriptionRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Com trial-days=0 o teste grátis é o da Play Store: conta nova só entra depois de assinar (cartão na Play). */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
@TestPropertySource(properties = {"app.billing.enforce=true", "app.billing.trial-days=0"})
class BillingPlayTrialIntegrationTest {

    @Autowired MockMvc mockMvc;
    @Autowired ObjectMapper objectMapper;
    @Autowired SubscriptionRepository subscriptionRepository;
    @MockitoBean GooglePlayVerifier verifier;

    @Test
    void newAccountHasNoServerTrialAndNeedsThePlayTrial() throws Exception {
        String body = mockMvc.perform(post("/api/auth/register")
                        .header("X-Real-IP", "10.8." + (int) (Math.random() * 250) + "." + (int) (Math.random() * 250))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Aluno Novo", "email", "novo-" + UUID.randomUUID() + "@teste.com",
                                "password", "segredo123"))))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        String token = objectMapper.readTree(body).get("token").asText();
        UUID userId = UUID.fromString(objectMapper.readTree(body).get("user").get("id").asText());

        mockMvc.perform(get("/api/student/subscription").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.premium").value(false))
                .andExpect(jsonPath("$.reason").value("NONE"))
                .andExpect(jsonPath("$.enforced").value(true));
        assertThat(subscriptionRepository.findByUserId(userId)).isEmpty();
        mockMvc.perform(post("/api/student/cardio-sessions/start")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientSessionId\":\"" + UUID.randomUUID() + "\"}"))
                .andExpect(status().isPaymentRequired());
    }
}
