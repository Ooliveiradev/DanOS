---
key: CF32
parent: ECF
title: Página Hora e idioma (data e hora, fuso, idioma, região e teclado)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-25 a RF26-27), RNF07
**Dependências:** {{CF22}}.

## Problema
Fuso, hora automática, idioma e layout de teclado são tarefas básicas. O módulo de relógio do KDE (`kcm_clock`) é QtWidgets e não hospeda no shell; as outras páginas de idioma e teclado são QML.

## Dados verificados
- **[V]** `kcm_clock` (`plasma-desktop`) instala em `systemsettings_qwidgets/`. `kcm_regionandlang` (`plasma-workspace`) e `kcm_keyboard` (`plasma-desktop`) instalam em `systemsettings/` (QML provável **[NV]**).
- **[NV]** Motores `systemd`: `timedated` (`org.freedesktop.timedate1`) para fuso e NTP, `localed` (`org.freedesktop.locale1`) para idioma e layout. Presença e `polkit` padrão: conferir.
- **[NV]** Quais idiomas estão instalados na ISO (pt-BR e en-US são os exigidos por RNF07); outros exigem pacotes de idioma.
- Mudar o idioma do sistema só vale na próxima sessão.

## Escopo
Data e hora automática, fuso, formato 12 ou 24 h; idioma do sistema e formatos regionais; layouts de teclado e atalho de troca.

## Fora de escopo
Instalação de pacotes de idioma além dos já presentes, métodos de entrada complexos (CJK), reconhecimento de voz.

## Especificação
- **Hora e fuso:** página própria sobre `timedated` (D-Bus); hospedar `kcm_clock` não é possível.
- **Idioma e região:** hospedar `kcm_regionandlang` se carregar; senão, própria sobre `localed` e `KConfig`.
- **Teclado:** hospedar `kcm_keyboard` ou própria.
- **Avisos:** mudar idioma mostra "Sair e entrar de novo para aplicar" com botão para encerrar a sessão (não faz logout sem confirmar).
- **Hora manual** só com a hora automática desligada; ligar a hora automática chama `timedated`, sem acessar servidores pela página.
- Textos pt-BR e en-US; teclado completo; sem terminal.

## Tarefas
- [ ] Hora, fuso e NTP sobre `timedated` com backend simulado
- [ ] Idioma e região (hospedar ou própria)
- [ ] Layouts de teclado
- [ ] Aviso e botão de encerrar a sessão
- [ ] Entradas de busca e textos

## Critérios de aceite
- [ ] Com `timedated` simulado, mudar o fuso para `America/Sao_Paulo` grava e é relido igual (RF26-25)
- [ ] Ligar a hora automática chama `SetNTP(true)` e a página mostra o estado devolvido (teste)
- [ ] Trocar o idioma para pt-BR ou en-US grava no `localed` e mostra o aviso de nova sessão (RF26-26)
- [ ] Adicionar um layout de teclado o lista e o remove ao remover (RF26-27, teste com simulação)
- [ ] Idioma indisponível (sem pacote) aparece desabilitado com a razão
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Formato dos seletores de fuso (lista, mapa); textos dos avisos.

## Riscos
- Idioma sem pacote de tradução deixar o sistema misto. Mitigação: só listar o que está instalado.
- Mudar a hora com a automática ligada. Mitigação: controle desabilitado.
