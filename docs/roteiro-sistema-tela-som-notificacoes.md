<!-- SPDX-License-Identifier: MIT -->
# Roteiro manual: Tela, Som e Notificações (CF25, #152)

Para o dono, com hardware real. O CI prova só que os módulos do KDE (`kcm_kscreen`, `kcm_nightlight`, `kcm_pulseaudio`, `kcm_notifications`) carregam no app e que a página fica indisponível, com o motivo, quando o módulo ou o serviço falta. O funcionamento com PipeWire, compositor e monitor reais está **a confirmar** e é o que este roteiro cobre. Nenhum passo exige terminal: abra o app pelo menu e use a barra lateral ou a busca.

Pré-requisito: DanOS instalado (VM Wayland para os passos 1 a 3 e 6; monitor externo e fone Bluetooth para 4 e 5), com os pacotes `kscreen`, `plasma-pa` e `plasma-workspace` (o `.deb` do app os recomenda).

| # | Passo | Resultado esperado | Tarefa |
|---|---|---|---|
| 1 | Configurações, **Sistema**, **Tela**. Mude a escala de 100% para 125%. Não confirme e espere o prazo do módulo. | A tela volta a 100% sozinha. Confira em **Tela** que a escala é 100%. O aviso "Will revert to previous configuration in 14 seconds" aparece e o prazo é de **15 s**: é o prazo fixo do próprio módulo do KDE (`kcm_kscreen`), que o app não altera. A Aparência, que usa o diálogo do DanOS, tem 10 s. | RF26-14 |
| 2 | Repita e **confirme** 125%. Volte para 100% e confirme. | A escala fica no valor confirmado, e a leitura independente (a própria página reaberta) mostra o mesmo valor. | RF26-14 |
| 3 | Mude a orientação e depois a resolução, sem confirmar. | A tela volta ao estado anterior. | RF26-14 |
| 4 | Com monitor externo: estenda, duplique e mude a taxa de atualização. | O monitor responde. Anote se a taxa de atualização aparece. | RF26-14 |
| 5 | **Sistema**, **Tela**, e na faixa no alto da página o atalho **Luz noturna** (a página não está na barra lateral; o botão **Tela** volta). Ligue a luz noturna, escolha o modo de luz sempre ligada (no KDE em inglês, "Always on") e aplique. Reabra a página. | As cores da tela ficam mais quentes na hora. O estado ligado é lido de novo ao reabrir. Desligue e confira que as cores voltam. | RF26-15 |
| 6 | **Som**: com uma só saída, a lista mostra uma só. Conecte o fone Bluetooth e escolha-o como saída. | A saída padrão muda e o som sai no fone. Ajuste o volume, e o volume de um aplicativo que toca som. | RF26-16 |
| 7 | **Notificações**: silencie um aplicativo, envie uma notificação de teste desse aplicativo. | A notificação não aparece. Ligue o **Não perturbe** e confira que o aviso também some. | RF26-17 |
| 8 | Pare o PipeWire (sessão sem som) e abra **Som**. Saia da sessão gráfica e abra **Tela**, se possível. | A página fica indisponível, com "O serviço de som (PipeWire) não está em execução." (ou o aviso do KWin para a Tela). O app continua aberto. | |
| 9 | Pela busca, procure `resolução`, `luz noturna`, `luz azul`, `night light`, `volume por aplicativo` e `não perturbe`. | Cada resultado abre a página certa (a opção ainda não destaca o controle: está a confirmar). | |

Anote o que divergir (nome de página, prazo, efeito da luz noturna) na issue #152. Textos e ícones desta página são provisórios (ícones do Breeze, textos simples).
