import 'package:flutter/material.dart';

import 'guide_service.dart';

/// Um passo numa dica: um ícone e uma frase curta.
class GuideStep {
  const GuideStep(this.icon, this.text);
  final IconData icon;
  final String text;
}

class GuideContent {
  const GuideContent(this.title, this.intro, this.steps);
  final String title;
  final String intro;
  final List<GuideStep> steps;
}

/// Textos do guia, em linguagem simples. Cada tela tem a sua dica.
GuideContent guideContentFor(GuideTip tip) {
  switch (tip) {
    case GuideTip.welcome:
      return const GuideContent('Bem-vindo', '', []);
    case GuideTip.homeWorkouts:
      return const GuideContent(
        'Treino em casa',
        'Treinos sem equipamento. Um bonequinho mostra como fazer cada exercício.',
        [
          GuideStep(Icons.speed_rounded, 'Escolha a intensidade: Leve, Médio, Alto ou Extremo. Na dúvida, comece pelo Leve.'),
          GuideStep(Icons.touch_app_rounded, 'Toque em um treino para ver os exercícios, o tempo e as calorias.'),
          GuideStep(Icons.play_arrow_rounded, 'Toque em "Começar treino": o app conta o tempo e avisa cada exercício por voz.'),
          GuideStep(Icons.emoji_events_rounded, 'Cada treino concluído dá XP, dias seguidos e conquistas.'),
        ],
      );
    case GuideTip.homeWorkoutDetail:
      return const GuideContent(
        'Antes de começar',
        'Veja o que vem pela frente.',
        [
          GuideStep(Icons.list_alt_rounded, 'A lista mostra cada exercício, quanto tempo fazer e quanto descansar.'),
          GuideStep(Icons.water_drop_rounded, 'Separe um espaço livre e uma garrafa de água. Não precisa de equipamento.'),
          GuideStep(Icons.play_arrow_rounded, 'Quando estiver pronto, toque em "Começar treino". O app conduz com voz e relógio.'),
          GuideStep(Icons.skip_next_rounded, 'Durante o treino, as setas pulam de exercício e o alto-falante liga ou desliga a voz.'),
          GuideStep(Icons.close_rounded, 'Precisa parar? Toque no X: dá para encerrar e salvar o que já fez.'),
        ],
      );
    case GuideTip.workouts:
      return const GuideContent(
        'Sua ficha da semana',
        'Aqui fica o treino de musculação da semana.',
        [
          GuideStep(Icons.calendar_month_rounded, 'Cada dia da semana tem um cartão. Toque no dia de hoje para treinar.'),
          GuideStep(Icons.person_rounded, 'Se o seu instrutor montou a ficha, ela já aparece aqui sozinha.'),
          GuideStep(Icons.list_alt_rounded, 'Treina sem instrutor? Toque no ícone de lista, no alto, para montar o seu treino.'),
        ],
      );
    case GuideTip.workoutDay:
      return const GuideContent(
        'Como fazer o treino do dia',
        'Siga a lista de cima para baixo.',
        [
          GuideStep(Icons.play_arrow_rounded, 'Toque em "Iniciar treino": o relógio começa a contar.'),
          GuideStep(Icons.accessibility_new_rounded, 'Em cada exercício veja o desenho do movimento e a descrição.'),
          GuideStep(Icons.check_circle_rounded, 'Marque cada série quando terminar.'),
          GuideStep(Icons.flag_rounded, 'No fim, toque em "Finalizar treino" e confirme. Suas calorias e sequência são atualizadas.'),
        ],
      );
    case GuideTip.myPrograms:
      return const GuideContent(
        'Meus treinos',
        'Todas as suas fichas ficam aqui.',
        [
          GuideStep(Icons.add_rounded, 'Toque em "Montar treino" para criar uma ficha nova.'),
          GuideStep(Icons.check_rounded, 'A ficha ativa é a que aparece em Musculação.'),
          GuideStep(Icons.school_rounded, 'As fichas feitas pela academia só podem ser lidas; as suas você edita e apaga.'),
        ],
      );
    case GuideTip.programEditor:
      return const GuideContent(
        'Montar o seu treino',
        'Leva uns 2 minutos.',
        [
          GuideStep(Icons.edit_rounded, 'Dê um nome ao treino no alto.'),
          GuideStep(Icons.calendar_month_rounded, 'Cada dia da semana tem um cartão. Nos dias que você treina, toque em "Adicionar exercício".'),
          GuideStep(Icons.play_circle_outline_rounded, 'Busque na biblioteca e toque no ▶ para ver o movimento antes de escolher.'),
          GuideStep(Icons.tune_rounded, 'Ajuste as séries e as repetições e toque em "Salvar".'),
        ],
      );
    case GuideTip.templates:
      return const GuideContent(
        'Treinos prontos',
        'Não quer montar nada? Use um treino pronto.',
        [
          GuideStep(Icons.filter_list_rounded, 'Escolha a modalidade e o nível: musculação, corrida, spinning ou bike.'),
          GuideStep(Icons.touch_app_rounded, 'Toque em um treino para ver os detalhes.'),
          GuideStep(Icons.play_arrow_rounded, 'Toque em "Começar este treino" e ele vira o seu treino.'),
        ],
      );
    case GuideTip.cardio:
      return const GuideContent(
        'Treino ao ar livre',
        'Corrida, caminhada ou bike com GPS.',
        [
          GuideStep(Icons.location_on_rounded, 'Importante: o treino só inicia com a localização permitida. Na primeira vez o Android pede permissões (localização, notificações e bateria): toque em “Permitir” em todas.'),
          GuideStep(Icons.directions_run_rounded, 'Escolha Caminhada ou Corrida e inicie. O app mede distância, ritmo e calorias e avisa por voz.'),
          GuideStep(Icons.map_rounded, 'Ao finalizar, a rota fica salva no Histórico.'),
        ],
      );
    case GuideTip.weight:
      return const GuideContent(
        'Evolução e peso',
        'Acompanhe o seu progresso.',
        [
          GuideStep(Icons.monitor_weight_rounded, 'Registre o seu peso de vez em quando.'),
          GuideStep(Icons.show_chart_rounded, 'O gráfico mostra como você está evoluindo.'),
          GuideStep(Icons.bluetooth_rounded, 'Tem balança com Bluetooth? Dá para ler o peso por ela.'),
        ],
      );
    case GuideTip.profile:
      return const GuideContent(
        'Perfil físico',
        'Quanto mais completo, mais certas as calorias.',
        [
          GuideStep(Icons.badge_rounded, 'Preencha peso, altura, idade e objetivo.'),
          GuideStep(Icons.local_fire_department_rounded, 'O app usa esses dados para calcular as calorias dos seus treinos.'),
        ],
      );
    case GuideTip.staff:
      return const GuideContent(
        'Seu painel',
        'Tudo para cuidar dos alunos fica aqui.',
        [
          GuideStep(Icons.groups_rounded, 'Use as abas de baixo para trocar de área: alunos, retorno e, para gestor, instrutores e painel.'),
          GuideStep(Icons.link_rounded, 'Em Alunos, convide por link: o aluno toca no link e já entra com a ficha dele.'),
          GuideStep(Icons.fitness_center_rounded, 'Monte a ficha do aluno e acompanhe o que ele treinou e o retorno que ele mandar.'),
        ],
      );
  }
}
