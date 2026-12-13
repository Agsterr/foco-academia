# Imagens da Play Store

Prontas para enviar em **Play Console → Presença na loja → Página principal da loja**.

| Arquivo | Onde vai |
|---|---|
| `celular_01_inicio.png` … `celular_08_cadastro.png` | Capturas de tela do **telefone** (1080 × 1920, 9:16). A loja aceita de 2 a 8; a ordem do nome é a ordem sugerida. |
| `banner_1024x500.png` | **Gráfico de recursos** (obrigatório, 1024 × 500). |
| `icone_512.png` | **Ícone do app** (obrigatório, 512 × 512, PNG). Vai quadrado: a loja arredonda os cantos sozinha. |

As telas são do app de verdade (tema novo), com dados de demonstração.

## Gerar de novo (depois de mudar o visual)

1. Capturas das telas reais, renderizadas pelo Flutter com as fontes de verdade:
   ```bash
   cd mobile
   flutter test test/play_store_screenshots_test.dart \
     --dart-define=FONT_DIR=$(dirname $(which flutter))/cache/artifacts/material_fonts \
     --dart-define=SHOTS_DIR=/tmp/telas --dart-define=PLAY_SCREENSHOTS=true
   ```
   (No CI esse teste fica pulado, porque não recebe `FONT_DIR`.) Para as imagens do site, rode também com
   `--dart-define=SHOT_HEIGHT=2340`.
2. Celular, fundo e frase (precisa do Playwright com Chromium):
   ```bash
   node scripts/play-store/make_store_images.js /tmp/telas docs/play-store mobile/assets/fonts
   ```

## Sugestão de textos da loja

**Nome:** Foco Academia

**Descrição curta (até 80 caracteres):**
Treino em casa, corrida e evolução. Painel para academias e personais.

**Descrição completa:**

> Treine com foco, do seu jeito ou com a sua academia.
>
> **Para quem treina**
> • Ficha da semana com cada exercício, séries e cronômetro
> • **Treino em casa**, sem equipamento: 12 treinos do leve ao extremo, com cada exercício desenhado, cronômetro, descanso e Tabata
> • Calorias, nível, sequência de dias, meta da semana e conquistas a cada treino
> • Treinos prontos de musculação, corrida, spinning e bike, do iniciante ao avançado
> • Monte os seus próprios treinos
> • Treino outdoor com GPS, ritmo, voz e mapa da rota
> • Calorias, quilômetros, histórico e evolução do peso
>
> **Para academias e personais**
> • Painel com alunos ativos, treinos do mês, notas e gráficos
> • Ranking dos instrutores e recados dos alunos para responder
> • Convide alunos e instrutores com um link: a conta já vem pronta
> • Segurança: cada conta funciona em um aparelho por vez
>
> Alunos que treinam sozinhos têm 15 dias grátis do Foco Premium.

## Inglês e espanhol

O app escolhe o idioma pelo aparelho (pt, en ou es; qualquer outro cai em inglês). Para a loja:

- Imagens: `docs/play-store/en/` e `docs/play-store/es/` (mesmos nomes da versão em português). Geradas assim:
  ```bash
  cd mobile
  flutter test test/play_store_screenshots_test.dart \
    --dart-define=FONT_DIR=<pasta material_fonts> --dart-define=SHOTS_DIR=/tmp/telas_en \
    --dart-define=PLAY_SCREENSHOTS=true --dart-define=SHOT_LANG=en
  node scripts/play-store/make_store_images.js /tmp/telas_en docs/play-store/en mobile/assets/fonts en
  ```
  (use `es` no lugar de `en` para o espanhol). Os nomes de treinos e alunos de demonstração continuam em português.
- Na Play Console → **Presença na loja → Traduções** adicione inglês (en-US) e espanhol (es-419) e envie as imagens de cada pasta.

### English (en-US)

**Name:** Foco Academia

**Short description (up to 80 characters):**
Home workouts, running and progress. Dashboard for gyms and trainers.

**Full description:**

> Train with focus, your way or with your gym.
>
> **For people who train**
> • Weekly plan with every exercise, sets and a timer
> • **Home workouts**, no equipment: 12 workouts from light to extreme, with every exercise drawn, timer, rest and Tabata
> • Calories, level, day streak, weekly goal and achievements after each workout
> • Ready-made strength, running, spinning and bike workouts, from beginner to advanced
> • Build your own workouts
> • Outdoor workouts with GPS, pace, voice and route map
> • Calories, kilometers, history and weight progress
>
> **For gyms and personal trainers**
> • Dashboard with active students, monthly workouts, ratings and charts
> • Instructor ranking and student messages to reply to
> • Invite students and instructors with a link: the account comes ready
> • Security: each account works on one device at a time
>
> Subscription: 14 days free, then billed monthly through Google Play. Cancel anytime in Google Play.

### Español (es-419)

**Nombre:** Foco Academia

**Descripción corta (hasta 80 caracteres):**
Entrenos en casa, carrera y progreso. Panel para gimnasios y entrenadores.

**Descripción completa:**

> Entrena con foco, a tu manera o con tu gimnasio.
>
> **Para quien entrena**
> • Ficha semanal con cada ejercicio, series y cronómetro
> • **Entreno en casa**, sin equipamiento: 12 entrenos de suave a extremo, con cada ejercicio dibujado, cronómetro, descanso y Tabata
> • Calorías, nivel, racha de días, meta semanal y logros en cada entreno
> • Entrenos listos de musculación, carrera, spinning y bici, de principiante a avanzado
> • Arma tus propios entrenos
> • Entreno al aire libre con GPS, ritmo, voz y mapa de la ruta
> • Calorías, kilómetros, historial y evolución del peso
>
> **Para gimnasios y entrenadores personales**
> • Panel con alumnos activos, entrenos del mes, valoraciones y gráficos
> • Ranking de instructores y mensajes de los alumnos para responder
> • Invita a alumnos e instructores con un enlace: la cuenta viene lista
> • Seguridad: cada cuenta funciona en un dispositivo a la vez
>
> Suscripción: 14 días gratis, luego cobro mensual por Google Play. Cancela cuando quieras en Google Play.
