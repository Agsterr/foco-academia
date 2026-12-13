// Monta as imagens da Play Store: capturas reais do app dentro de um celular, com fundo e frase.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const SHOTS = process.argv[2];
const OUT = process.argv[3];
const FONTS = process.argv[4];
const LANG = process.argv[5] || 'pt'; // pt | en | es
fs.mkdirSync(OUT, { recursive: true });

const TEXTS = {
  en: {
    '01_inicio': ['Your workout of the day<br>in one tap', 'Calories, km and everything you need on the home screen'],
    '11_treino_em_casa': ['Home workouts,<br>light to extreme', 'No equipment, with levels, XP and a weekly goal'],
    '13_treino_em_casa_exercicio': ['See the exercise<br>and the right timing', 'Every move drawn, with timer and rest'],
    '14_treino_em_casa_resumo': ['Calories, level<br>and achievements', 'Day streaks, XP and medals after every workout'],
    '02_ficha': ['Your weekly plan<br>at your fingertips', 'Built by your instructor, with every day in color'],
    '04_treinos_prontos': ['Ready-made workouts<br>for every level', 'Strength, running, spinning and bike'],
    '05_painel_academia': ['Your gym<br>in numbers', 'Active students, ratings, messages and charts'],
    '07_convite': ['Invite students<br>with a link', 'The account comes ready and stays on one device'],
    tag: 'Workouts, running and progress for students. A full dashboard for gyms and personal trainers.',
  },
  es: {
    '01_inicio': ['Tu entreno del día<br>en un toque', 'Calorías, km y todo lo que necesitas en la pantalla de inicio'],
    '11_treino_em_casa': ['Entrenos en casa,<br>de suave a extremo', 'Sin equipamiento, con nivel, XP y meta semanal'],
    '13_treino_em_casa_exercicio': ['Mira el ejercicio<br>y el tiempo justo', 'Cada movimiento dibujado, con cronómetro y descanso'],
    '14_treino_em_casa_resumo': ['Calorías, nivel<br>y logros', 'Racha de días, XP y medallas en cada entreno'],
    '02_ficha': ['Tu ficha semanal<br>siempre a mano', 'Armada por tu instructor, con cada día en color'],
    '04_treinos_prontos': ['Entrenos listos<br>para cada nivel', 'Musculación, carrera, spinning y bici'],
    '05_painel_academia': ['Tu gimnasio<br>en números', 'Alumnos activos, valoraciones, mensajes y gráficos'],
    '07_convite': ['Invita alumnos<br>con un enlace', 'La cuenta viene lista y queda en un solo dispositivo'],
    tag: 'Entrenos, carrera y progreso para alumnos. Panel completo para gimnasios y entrenadores personales.',
  },
};
const T = TEXTS[LANG] || null;

const slides = [
  ['01_inicio', 'Seu treino do dia<br>num toque', 'Calorias, km e tudo que você precisa na tela inicial', 'linear-gradient(160deg,#7C5CFF 0%,#C04DFF 50%,#FF4D9D 100%)'],
  ['11_treino_em_casa', 'Treino em casa,<br>do leve ao extremo', 'Sem equipamento, com nível, XP e meta da semana', 'linear-gradient(160deg,#14D2C4 0%,#22D97A 55%,#B4F02B 100%)'],
  ['13_treino_em_casa_exercicio', 'Veja o exercício<br>e o tempo certo', 'Cada movimento desenhado, com cronômetro e descanso', 'linear-gradient(160deg,#8B5CF6 0%,#FF4D9D 100%)'],
  ['14_treino_em_casa_resumo', 'Calorias, nível<br>e conquistas', 'Sequência de dias, XP e medalhas a cada treino', 'linear-gradient(160deg,#FF7A1A 0%,#FF4D9D 100%)'],
  ['02_ficha', 'A ficha da semana<br>na palma da mão', 'Montada pelo seu instrutor, com cada dia colorido', 'linear-gradient(160deg,#FF4D5E 0%,#FF7A1A 55%,#FFB020 100%)'],
  ['04_treinos_prontos', 'Treinos prontos<br>para todo nível', 'Musculação, corrida, spinning e bike', 'linear-gradient(160deg,#3D8BFF 0%,#22C7F5 100%)'],
  ['05_painel_academia', 'Sua academia<br>em números', 'Alunos ativos, notas, recados e gráficos', 'linear-gradient(160deg,#5B3DF5 0%,#3D8BFF 100%)'],
  ['07_convite', 'Convide alunos<br>com um link', 'A conta já vem pronta e fica em um só aparelho', 'linear-gradient(160deg,#22D97A 0%,#14D2C4 100%)'],
];

const fontFace = ['Regular:400', 'SemiBold:600', 'Bold:700', 'ExtraBold:800']
  .map((s) => {
    const [n, w] = s.split(':');
    return `@font-face{font-family:Poppins;font-weight:${w};src:url('file://${FONTS}/Poppins-${n}.ttf')}`;
  })
  .join('\n');

function slideHtml(img, title, sub, bg) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>
${fontFace}
*{margin:0;padding:0;box-sizing:border-box}
body{width:1080px;height:1920px;overflow:hidden;font-family:Poppins;background:${bg};position:relative;color:#fff}
.blob{position:absolute;border-radius:50%;background:rgba(255,255,255,.14)}
.title{position:absolute;top:110px;left:0;right:0;text-align:center;font-size:84px;font-weight:800;line-height:1.08;letter-spacing:-2px;text-shadow:0 6px 30px rgba(0,0,0,.18)}
.sub{position:absolute;top:330px;left:90px;right:90px;text-align:center;font-size:38px;font-weight:600;opacity:.95;line-height:1.3}
.phone{position:absolute;left:50%;top:500px;transform:translateX(-50%);width:760px;height:1352px;border-radius:84px;background:#0B0A1A;padding:22px;box-shadow:0 40px 90px rgba(0,0,0,.45),0 0 0 6px rgba(255,255,255,.25)}
.screen{width:100%;height:100%;border-radius:64px;overflow:hidden;background:#0B0A1A}
.screen img{width:100%;display:block}
.status{height:64px;display:flex;align-items:center;justify-content:space-between;padding:6px 46px 0;font-size:24px;font-weight:600;background:#0B0A1A}
.status .icons{display:flex;gap:10px;align-items:center}
.status .bat{width:38px;height:18px;border:2.5px solid #fff;border-radius:5px;padding:2px}
.status .bat i{display:block;width:75%;height:100%;background:#fff;border-radius:2px}
.notch{position:absolute;top:40px;left:50%;transform:translateX(-50%);width:34px;height:34px;border-radius:50%;background:#000;box-shadow:0 0 0 4px #15142B}
</style></head><body>
<div class="blob" style="width:520px;height:520px;top:-180px;right:-160px"></div>
<div class="blob" style="width:420px;height:420px;bottom:180px;left:-220px;opacity:.6"></div>
<div class="title">${title}</div>
<div class="sub">${sub}</div>
<div class="phone"><div class="screen"><div class="status"><span>9:41</span><span class="icons"><svg width="26" height="20" viewBox="0 0 24 18" fill="#fff"><path d="M12 3C7.8 3 4 4.6 1 7.3L12 18 23 7.3C20 4.6 16.2 3 12 3z"/></svg><svg width="22" height="20" viewBox="0 0 22 20" fill="#fff"><rect x="0" y="14" width="4" height="6" rx="1"/><rect x="6" y="10" width="4" height="10" rx="1"/><rect x="12" y="5" width="4" height="15" rx="1"/><rect x="18" y="0" width="4" height="20" rx="1"/></svg><span class="bat"><i></i></span></span></div><img src="file://${img}"></div><div class="notch"></div></div>
</body></html>`;
}

function featureHtml(left, right) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>
${fontFace}
*{margin:0;padding:0;box-sizing:border-box}
body{width:1024px;height:500px;overflow:hidden;font-family:Poppins;color:#fff;position:relative;
background:linear-gradient(120deg,#5B3DF5 0%,#C04DFF 45%,#FF4D9D 75%,#FF7A1A 100%)}
.blob{position:absolute;border-radius:50%;background:rgba(255,255,255,.14)}
.logo{position:absolute;left:64px;top:92px;width:96px;height:96px;border-radius:30px;background:#140A33;display:flex;align-items:center;justify-content:center}
.logo svg{width:68px;height:68px}
.name{position:absolute;left:64px;top:216px;font-size:54px;font-weight:800;letter-spacing:-1.5px;line-height:1}
.tag{position:absolute;left:66px;top:296px;width:470px;font-size:25px;font-weight:600;line-height:1.35;opacity:.97}
.phone{position:absolute;width:250px;height:445px;border-radius:36px;background:#0B0A1A;padding:9px;box-shadow:0 24px 50px rgba(0,0,0,.45),0 0 0 3px rgba(255,255,255,.3)}
.phone div{width:100%;height:100%;border-radius:28px;overflow:hidden}
.phone img{width:100%;display:block}
</style></head><body>
<div class="blob" style="width:420px;height:420px;top:-200px;left:300px"></div>
<div class="blob" style="width:300px;height:300px;bottom:-160px;left:-80px;opacity:.6"></div>
<div class="logo"><svg viewBox="260 175 600 680"><defs><linearGradient id="n" gradientUnits="userSpaceOnUse" x1="300" y1="215" x2="760" y2="815"><stop offset="0" stop-color="#22D3EE"/><stop offset=".5" stop-color="#8B5CF6"/><stop offset="1" stop-color="#FF4D9D"/></linearGradient></defs><g fill="url(#n)"><rect x="300" y="215" width="150" height="600" rx="75"/><rect x="300" y="215" width="440" height="150" rx="75"/><rect x="300" y="450" width="350" height="140" rx="70"/></g><circle cx="760" cy="740" r="62" fill="#B4F02B"/></svg></div>
<div class="name">Foco Academia</div>
<div class="tag">${T ? T.tag : 'Treinos, corrida e evolução para alunos. Painel completo para academias e personais.'}</div>
<div class="phone" style="left:580px;top:70px;transform:rotate(-6deg)"><div><img src="file://${left}"></div></div>
<div class="phone" style="left:770px;top:40px;transform:rotate(5deg)"><div><img src="file://${right}"></div></div>
</body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 } });
  for (const [i, [name, ptTitle, ptSub, bg]] of slides.entries()) {
    const [title, sub] = T ? T[name] : [ptTitle, ptSub];
    const html = path.join(OUT, `_slide.html`);
    fs.writeFileSync(html, slideHtml(path.join(SHOTS, `${name}.png`), title, sub, bg));
    await page.goto('file://' + html);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(OUT, `celular_${String(i + 1).padStart(2, '0')}_${name.replace(/^\d+_/, '')}.png`) });
  }
  await page.setViewportSize({ width: 1024, height: 500 });
  const html = path.join(OUT, `_feature.html`);
  fs.writeFileSync(html, featureHtml(path.join(SHOTS, '01_inicio.png'), path.join(SHOTS, '05_painel_academia.png')));
  await page.goto('file://' + html);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(150);
  await page.screenshot({ path: path.join(OUT, 'banner_1024x500.png') });
  fs.rmSync(path.join(OUT, '_slide.html'));
  fs.rmSync(path.join(OUT, '_feature.html'));
  await browser.close();
})();
