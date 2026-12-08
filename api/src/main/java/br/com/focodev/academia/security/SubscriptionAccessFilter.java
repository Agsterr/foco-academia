package br.com.focodev.academia.security;

import br.com.focodev.academia.billing.BillingService;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Map;

/**
 * Instrutor criado por uma academia paga a própria mensalidade: acabado o teste, o painel dele
 * responde 402 até assinar. A tela de assinatura continua liberada. Só vale com o bloqueio ligado.
 */
@Component
@RequiredArgsConstructor
public class SubscriptionAccessFilter extends OncePerRequestFilter {

    private final BillingService billingService;
    private final ObjectMapper objectMapper;

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String uri = request.getRequestURI();
        boolean panel = uri.startsWith("/api/instructor/") || uri.startsWith("/api/manager/");
        if (!panel || uri.startsWith("/api/instructor/subscription")) {
            filterChain.doFilter(request, response);
            return;
        }
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication != null
                && authentication.getPrincipal() instanceof AuthUser authUser
                && billingService.instructorNeedsSubscription(authUser)) {
            response.setStatus(HttpServletResponse.SC_PAYMENT_REQUIRED);
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            objectMapper.writeValue(response.getOutputStream(), Map.of(
                    "message", "Seu teste grátis acabou. Assine o Foco Academia para continuar usando o painel."));
            return;
        }
        filterChain.doFilter(request, response);
    }
}
