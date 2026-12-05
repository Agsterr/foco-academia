package br.com.focodev.academia.dto;

import br.com.focodev.academia.domain.AppClientType;
import jakarta.validation.constraints.NotBlank;

public record GoogleLoginRequest(
        @NotBlank String idToken,
        String deviceId,
        String deviceLabel,
        AppClientType appClient,
        String appVersion
) {}
