# Capturas de tela do tema (C2 e C3)

Este roteiro gera as capturas de tela **reais** do tema do DanOS: claro e escuro, com vidro (`danos-glass-dark`, `danos-glass-light`) e sem vidro (`danos-solid-dark`, `danos-solid-light`). **Ninguém mescla o PR do tema sem estas capturas.**

> **A prévia do CI não é captura real.** O CI gera a prévia `previa-renderizada-NAO-E-CAPTURA-REAL`: uma imagem montada só dos SVG do tema, sem Plasma e sem o blur do KWin. Ela serve para achar erro de desenho (cantos, sombra). Não prova nada sobre o Plasma real. A tela `screen.png` do artefato `boot-*` é do QEMU sem aceleração 3D e também não vale como captura do vidro.

## O que o script faz

`scripts/capturar-tema.sh` roda **dentro da sessão Plasma Wayland** e não usa X11 (se a sessão não for Wayland, ele para com um aviso). Para cada uma das quatro combinações (`claro-vidro`, `claro-solido`, `escuro-vidro`, `escuro-solido`) ele:

1. aplica o tema com `danos-appearance` (`light` ou `dark`, `blur on` ou `blur off`), que escolhe o tema do shell do modo (`danos-glass-light`, `danos-solid-dark` etc.), e **espera o plasmashell desenhar o painel** (pergunta por D-Bus, até `DANOS_ESPERA_PAINEL` segundos, padrão 60; sem D-Bus espera 15 s na primeira combinação);
2. abre Dolphin, Kate, Configurações do Sistema e Konsole (`konsole --separate`, um processo próprio), espera `DANOS_ESPERA` segundos (padrão 4), captura cada um com `spectacle -b -n -o <arquivo>` e **fecha a janela** (os processos novos do aplicativo, achados por `pgrep`; o que já estava aberto antes do script não é tocado);
3. fecha qualquer janela de aplicativo que tenha sobrado, abre o menu de aplicativos e captura;
4. fecha as sobras de novo e captura o painel, com a área de trabalho limpa (se uma janela não fechar, o script avisa e conta uma falha);
5. escreve um `indice.md` (tabela em Markdown, com o estado de cada captura: gravado ou FALHOU) em cada pasta e um `indice.md` geral;
6. devolve o tema e o blur ao estado em que estavam.

Os arquivos ficam em `~/capturas-danos/<combinação>/`, numerados (`01-dolphin.png` a `06-painel.png`).

## Como o dono roda (VM com 3D)

1. No Windows, inicie a VM com aceleração 3D: `D:\Dev\VMs\DanOS\start-com3d.cmd`. Sem 3D o KWin não liga o blur e as capturas de vidro ficam sem valor.
2. Inicie a ISO gerada pelo CI deste PR (artefato `danos-iso`, que já traz os quatro temas). Entre na sessão **Plasma (Wayland)** na tela de login.
3. Abra o Konsole e baixe o script. Troque `BRANCH` pelo nome do branch do PR:

   ```bash
   BRANCH=feat/tema-plasma-glass-solid
   curl -fsSLO "https://raw.githubusercontent.com/Ooliveiradev/DanOS/$BRANCH/scripts/capturar-tema.sh"
   bash capturar-tema.sh
   ```

   Se a VM não for a ISO deste PR (por exemplo, um Kubuntu comum), clone o repositório e use `bash scripts/capturar-tema.sh --instalar`, que copia os temas e os esquemas de cores para `~/.local/share`.
4. Não mexa no mouse nem no teclado enquanto o script roda (cerca de 2 minutos por combinação). Para repetir uma só: `bash capturar-tema.sh --combinacao escuro-vidro`.
5. No fim ele escreve `Pronto: <pasta> (falhas: N)`. Com falhas, abra o `indice.md` da combinação: as linhas FALHOU dizem o que faltou. Compacte a pasta e envie ao DanOSeiro:

   ```bash
   tar czf ~/capturas-danos.tar.gz -C ~ capturas-danos
   ```

   Copie `capturas-danos.tar.gz` para o Windows pelo meio que você já usa com a VM.

`bash capturar-tema.sh --dry-run` mostra o que seria feito sem alterar nada.

## O que olhar

| Item | Esperado |
|---|---|
| Painel e menu em `*-vidro` | Fundo translúcido com o papel de parede desfocado atrás (T-APP-03). Opacidade 70% no escuro e 65% no claro. |
| Painel e menu em `*-solido` | Fundo opaco, nenhuma parte transparente (T-APP-02). |
| Cantos | Sem artefatos nos cantos de 12 px. Se aparecerem, registre na issue #30. |
| Texto | Legível (4,5:1 ou mais) sobre papel de parede claro e escuro. |
| Sombra | Presente no vidro (0 8 24 px, 25% preto) e ausente no sólido (issue C3). |
| Margens internas | Iguais às do Breeze (o design não define as do DanOS). Anote o que parecer errado. |

## Limites conhecidos do script

- Depende de `spectacle`, `plasma-apply-desktoptheme`, `plasma-apply-colorscheme`, `pgrep` e de `qdbus6` (menu e espera do painel). Falta de qualquer um é avisada em português e a captura correspondente é pulada.
- O menu é aberto por `org.kde.PlasmaShell.activateLauncherMenu`, os apps abrem com `dolphin --new-window`, `kate --new` e `konsole --separate`, e o painel é detectado por `evaluateScript 'print(panelIds.length)'`. **Não verificado no Plasma real** (o fechamento por `pgrep` só tem teste com dublês); se algo falhar, o `indice.md` mostra a lacuna e o script termina com código 1.
- Menus de contexto e dicas (tooltips) não são capturados automaticamente.

## Teste de decisão da C2 (opcional)

O PR implementa o caso de **dois tipos de tema** (vidro e sólido), que funciona qualquer que seja a resposta. Para saber se um tipo só bastaria, o dono pode, na VM com 3D: aplicar `danos-glass-dark` com `plasma-apply-desktoptheme danos-glass-dark`, desligar o blur do KWin (`danos-appearance blur off` troca de tema, então use `kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false` e `qdbus6 org.kde.KWin /KWin reconfigure`) e ver se painel e menus passam a usar as imagens base opacas. Se passarem, um tema por modo (`translucent/` mais base) é possível, e a C3 pode ser simplificada depois.
