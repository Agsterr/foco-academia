# Entrar com o Google (app do aluno)

O app mostra "Entrar com o Google" só quando o build recebe `GOOGLE_SERVER_CLIENT_ID`. Sem isso, só aparece e-mail e senha.
A conta Google vale como o e-mail dela: quem já tem cadastro com aquele e-mail entra na mesma conta (aluno, instrutor ou gestor);
quem não tem vira aluno avulso com o teste grátis. O admin da plataforma não usa Google.

## Configurar (uma vez, no Google Cloud Console)
1. Projeto → APIs e serviços → Tela de consentimento OAuth (escopo só `email` e `profile`).
2. Credenciais → criar **ID do cliente OAuth** tipo **Aplicativo da Web**. Esse é o `GOOGLE_SERVER_CLIENT_ID`.
3. Credenciais → criar **ID do cliente OAuth** tipo **Android**: pacote `com.focodev.academia.aluno` + SHA-1 da chave de assinatura.
   Crie um para a chave de upload e outro para a chave de assinatura do app da Play (Play Console → Integridade do app).
4. Servidor: `GOOGLE_CLIENT_IDS=<ID do cliente Web>` no `.env` (vários separados por vírgula) e reinicie a API.
5. GitHub → Settings → Variables → `GOOGLE_SERVER_CLIENT_ID` com o mesmo ID Web (não é segredo). Os workflows de build já repassam.

## Como funciona
`POST /api/auth/google { idToken, deviceId, ... }` → a API valida o token em `oauth2.googleapis.com/tokeninfo`, confere que o
`aud` é um dos IDs configurados e que o e-mail é verificado, e devolve o mesmo `AuthResponse` do login por e-mail.
Quem entrou pelo Google renova a sessão em silêncio pelo Google quando o token vence (no lugar da senha lembrada).
