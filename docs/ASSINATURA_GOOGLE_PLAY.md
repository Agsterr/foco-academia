# Assinatura Foco Premium (Google Play)

O código já está pronto no app e na API. Enquanto `BILLING_ENFORCE=false`, **ninguém é bloqueado**:
contas novas ganham 7 dias de teste, e o cartão "Foco Premium" aparece, mas tudo continua liberado.

## Academias

Mensalidade da academia: **R$ 149/mês até 100 alunos, instrutores ilimitados**
(`ACADEMY_MONTHLY_PRICE` / `ACADEMY_INCLUDED_STUDENTS` no `.env`). O painel admin mostra o plano
e avisa quando a academia passa do limite. A cobrança da academia é feita fora do app (Pix/boleto).

Personal autônomo (instrutor que trabalha sozinho): **R$ 39,90/mês até 30 alunos**
(`PERSONAL_MONTHLY_PRICE` / `PERSONAL_INCLUDED_STUDENTS`), cobrado do mesmo jeito.

## Quem paga o quê

Com `BILLING_ENFORCE=true`:

| Quem | Paga | Sem assinatura, depois do teste |
|---|---|---|
| Aluno avulso | `foco_academia_mensal` (R$ 19,99) | não começa treinos prontos nem monta fichas novas |
| Aluno de academia ou personal | `foco_academia_aluno_mensal` (R$ 14,99) | também não abre a ficha do instrutor |
| E-mail em `BILLING_FREE_EMAILS` | nada | tudo liberado |

Treino outdoor livre, peso e histórico continuam grátis. O teste de quem é de academia começa a contar
no primeiro acesso depois do bloqueio ligado. A academia e o personal continuam pagando por fora e não
cadastram alunos acima do limite do plano.

`BILLING_FREE_EMAILS` é uma lista separada por vírgulas, só no `.env` do servidor (testadores e revisor
da loja). O cadastro não confirma o e-mail, então não publique a lista.

**Antes de ligar o bloqueio:** criar `foco_academia_aluno_mensal` no Play Console (com a oferta de teste),
publicar o app em produção com a versão nova, desvincular as contas avulsas que o servidor antigo colocou
numa academia, preencher `BILLING_FREE_EMAILS` e fazer uma compra de teste.

## Passo a passo (uma vez)

1. **Conta de desenvolvedor Google Play** — https://play.google.com/console (taxa única de US$ 25).
2. **Criar o app** com o pacote `com.focodev.academia.aluno` e enviar um build (AAB) para o
   teste interno. O Google só mostra produtos de assinatura para apps já enviados.
3. **Perfil de pagamentos** (Play Console → Configurações → Perfil de pagamentos), com conta bancária.
4. **Criar as assinaturas** (Monetizar → Produtos → Assinaturas).

   **Situação atual (11/11/2026):** já criada e ativa no Play Console:
   - `foco_academia_mensal` — plano base `mensal`, renovação automática, **R$ 19,99/mês, só Brasil**;
   - oferta `teste-15-dias` (novos assinantes): **8 dias grátis**. Somados aos 7 dias de teste do
     servidor (`BILLING_TRIAL_DAYS=7`) o aluno tem 15 dias grátis no total;
   - o servidor usa `BILLING_PRODUCT_IDS=foco_academia_mensal` (no `.env` da Hetzner).
   Não existe plano anual por enquanto.

   O ID do produto não pode ser trocado depois de criado; ele precisa bater com `BILLING_PRODUCT_IDS`.
   O preço mostrado no app vem da Play Store, não do código.
5. **Conta de serviço para a API confirmar as compras** (já feito: `foco-academia-billing@salao-max-play.iam.gserviceaccount.com`,
   projeto Google Cloud `salao-max-play`, convidada só no Foco Academia com "Ver dados financeiros" e
   "Gerenciar pedidos e assinaturas"; chave já gravada no `.env` do servidor):
   - Google Cloud Console → criar projeto (ou usar um) → ativar **Google Play Android Developer API**;
   - IAM → Contas de serviço → criar → Chaves → **Adicionar chave JSON** (baixa um arquivo);
   - Play Console → Usuários e permissões → convidar o e-mail da conta de serviço com permissão
     **"Ver dados financeiros"** e **"Gerenciar pedidos e assinaturas"**.
6. **No servidor** (`.env` da Hetzner), colar o JSON **em uma linha** e ligar o bloqueio:
   ```
   GOOGLE_PLAY_SERVICE_ACCOUNT_JSON={"type":"service_account",...}
   BILLING_ENFORCE=true
   ```
   e rodar o deploy. Antes de ligar o `BILLING_ENFORCE`, faça uma compra de teste com uma
   conta de testador de licença (Play Console → Configuração → Teste de licença).

## Como funciona

- O app compra pelo Google Play (`in_app_purchase`) e manda o token da compra para
  `POST /api/student/subscription/google-play`.
- A API consulta o Google (`purchases.subscriptionsv2`) com a conta de serviço — o app nunca
  é a fonte da verdade. Só depois disso o app confirma a compra ao Google; se a API não
  confirmar, a compra é reentregue na próxima abertura do app (o Google estorna compras não
  confirmadas em 3 dias).
- Renovação: quando o prazo salvo passa, a API reconsulta o Google ao abrir o status.
- Suporte/cortesia: `POST /api/admin/users/{id}/subscription/grant` com `{"days": 30}` (admin).

## App instalado por APK (fora da Play Store)

A compra só funciona no app baixado pela Play Store. No APK atual, a tela Foco Premium
explica isso; a conta é a mesma, então o aluno pode instalar pela loja e continuar.

## Situação na Play Console (12/12/2026)

Três assinaturas ativas, todas com plano base `mensal` (só Brasil) e a oferta `teste-14-dias`
(teste gratuito de 14 dias, para quem nunca teve a assinatura). As ofertas antigas `teste-15-dias`
(8 dias) foram desativadas.

| Assinatura | Preço |
|---|---|
| `foco_academia_mensal` (aluno avulso) | R$ 19,99 |
| `foco_academia_aluno_mensal` (aluno de academia/personal) | R$ 14,99 |
| `foco_academia_instrutor_mensal` (instrutor de academia) | R$ 29,99 (preço inicial, ajustável no Play Console) |

No servidor: `BILLING_TRIAL_DAYS=0` (o teste é só o da Play) e `BILLING_ENFORCE=false` até a compra
de teste com uma conta testadora de licença confirmar que o app destrava.
