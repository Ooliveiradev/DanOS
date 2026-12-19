<!-- SPDX-License-Identifier: MIT -->
# Roteiro manual: Energia e Bateria (CF27, #154)

Para o dono, em **notebook real** (a suspensão, a tampa e a bateria não existem em VM). O CI prova só que os dois módulos do KDE (`kcm_powerdevilprofilesconfig` e `kcm_energyinfo`) carregam no app, que o tempo para suspender grava no `powerdevilrc` e persiste numa leitura nova do arquivo, e que a página fica indisponível, com o motivo, quando o serviço ou o módulo falta. O resto está **a confirmar** e é o que este roteiro cobre. Nenhum passo exige terminal: abra o app pelo menu e use a barra lateral ou a busca. Marque "não executado" até haver o aparelho.

Pré-requisito: DanOS instalado no notebook, com `powerdevil`, `kinfocenter`, `upower` e `power-profiles-daemon` (a ISO os traz; o `.deb` do app recomenda os três primeiros e o `powerdevil` recomenda o último).

| # | Passo | Resultado esperado | Tarefa |
|---|---|---|---|
| 1 | Configurações, **Sistema**, **Energia**. Na aba **Na bateria** (nomes do módulo do KDE), em "Outras configurações", escolha em "Mudar para o modo de energia" o **Power Save** (Economia) e aplique. Repita na aba **Na tomada** com outro modo. | O campo aparece (ele some sozinho se o `power-profiles-daemon` não estiver instalado). O módulo grava o modo **por estado de energia**, não troca na hora: ligue e desligue o carregador e **confira o modo ativo por outra leitura**, o applet de bateria na bandeja do sistema. Anote se o modo muda na troca de fonte e o que "Deixar como está" faz. | RF26-19 |
| 2 | Mude **Desligar a tela** e **Suspender** (na tomada e na bateria) e feche o app. Reabra a página. | Os valores continuam. Deixe o notebook parado até o prazo e confira que a tela apaga e que ele suspende; acorde e confira. | RF26-19 |
| 3 | Reinicie a sessão (sair e entrar) e reabra **Energia**. | Os valores continuam (o `powerdevilrc` guarda). | RF26-19 |
| 4 | **Ao fechar a tampa**: escolha "Suspender", feche a tampa, abra. Repita com "Não fazer nada" e um monitor externo ligado. | O notebook faz a ação escolhida. Anote como o módulo trata o monitor externo. | RF26-19 |
| 5 | **Ao apertar o botão de energia**: escolha a ação que pede confirmação (se o módulo a oferecer), aperte o botão. Repita com "Suspender". | Aparece a pergunta do sistema (ou ele suspende). **Hibernar e desligar nunca acontecem sem confirmação pela página:** a página só grava a escolha e não executa a ação. Anote se a hibernação aparece (depende de swap, fora desta entrega). | RF26-19 |
| 6 | **Sistema**, **Bateria**. Compare o nível de carga e a saúde (capacidade em relação ao projeto) com o applet da bandeja e, se quiser, com a tela de informações do fabricante. | Nível e estado de carga (carregando, descarregando, cheia) batem. Anote como a saúde é mostrada. | RF26-19 |
| 7 | Desligue o carregador e espere 2 minutos com a página **Bateria** aberta. | O estado muda para "descarregando" sem reabrir a página. Anote se o histórico de consumo aparece. | RF26-19 |
| 8 | Em um **desktop sem bateria** ou VM: abra **Bateria**. | A página abre sem erro. Anote o texto que o módulo mostra quando não há bateria (a issue pede "Sem bateria"; o texto é do KDE, **a confirmar**). Abra **Energia**: perfil e suspensão aparecem. | |
| 9 | Pare o serviço de energia da sessão (sair e entrar já cobre; ou use a VM sem Plasma) e abra **Energia**. | A página fica indisponível, com "O serviço de gerenciamento de energia (PowerDevil) não está em execução." O app continua aberto. | |
| 10 | Pela busca, procure `economia de energia`, `fechar a tampa`, `suspender`, `saúde da bateria` e `battery`. | Cada resultado abre a página certa (a opção ainda não destaca o controle: está a confirmar). | |

Anote o que divergir (nome do modo, texto sem bateria, comportamento da tampa com monitor externo) na issue #154. Textos e ícones destas páginas são provisórios (ícones do Breeze, textos simples), e os nomes "Energia" e "Bateria" são uma decisão de design pendente do dono.
