# Capturas de tela do tema (C2 e C3)

Este roteiro gera as capturas de tela reais do tema do DanOS: claro e escuro, com vidro (`danos-glass`) e sem vidro (`danos-solid`). **Ninguém mescla o PR do tema sem estas capturas.** O CI não substitui este roteiro: a prévia que ele gera (`previa-renderizada-NAO-E-CAPTURA-REAL`) é montada só dos SVG, sem Plasma e sem blur do KWin.

## O que o script faz

`scripts/capturar-tema.sh` roda **dentro da sessão Plasma Wayland**. Para cada uma das quatro combinações (`claro-vidro`, `claro-solido`, `escuro-vidro`, `escuro-solido`) ele:

1. aplica o tema com `danos-appearance` (`light` ou `dark`, `blur on` ou `blur off`);
2. abre Dolphin, Kate, Configurações do Sistema e Konsole, espera `DANOS_ESPERA` segundos (padrão 4) e captura cada um com `spectacle -b -n -f -o`;
3. abre o menu de aplicativos e captura;
4. captura o painel, com a área de trabalho limpa;
5. escreve `indice.md` em cada pasta e um `indice.md` geral;
6. devolve o tema e o blur ao estado em que estavam.

Os arquivos ficam em `~/capturas-danos/<combinação>/`, numerados (`01-dolphin.png` a `06-painel.png`).

## Como o dono roda (VM com 3D)

1. No Windows, inicie a VM com aceleração 3D: `D:\Dev\VMs\DanOS\start-com3d.cmd`. Sem 3D o KWin não liga o blur e as capturas de vidro ficam sem valor.
2. Inicie a ISO gerada pelo CI deste PR (artefato `danos-iso`, que já traz os temas `danos-glass` e `danos-solid`). Entre na sessão Plasma (Wayland).
3. Abra o Konsole e baixe o script. Troque `BRANCH` pelo nome do branch do PR:

   ```bash
   BRANCH=feat/tema-plasma-glass-solid
   curl -fsSLO "https://raw.githubusercontent.com/Ooliveiradev/DanOS/$BRANCH/scripts/capturar-tema.sh"
   bash capturar-tema.sh
   ```

   Se a VM não for a ISO deste PR (por exemplo, um Kubuntu comum), clone o repositório e use `bash scripts/capturar-tema.sh --instalar`, que copia os temas e os esquemas de cores para `~/.local/share`.
4. Não mexa no mouse e no teclado enquanto o script roda (cerca de 2 minutos por combinação). Para repetir uma só: `bash capturar-tema.sh --combinacao escuro-vidro`.
5. Compacte a pasta e a envie ao DanOSeiro:

   ```bash
   tar czf ~/capturas-danos.tar.gz -C ~ capturas-danos
   ```

   Copie `capturas-danos.tar.gz` para o Windows pelo meio que você já usa com a VM e envie a pasta `capturas-danos` (ou o arquivo).

`bash capturar-tema.sh --dry-run` mostra o que seria feito sem alterar nada.

## O que olhar

| Item | Esperado |
|---|---|
| Painel e menu em `*-vidro` | Fundo translúcido com o papel de parede desfocado atrás (T-APP-03). |
| Painel e menu em `*-solido` | Fundo opaco, nenhuma parte transparente (T-APP-02). |
| Cantos | Sem artefatos nos cantos de 12 px. Se aparecerem, registre na issue #30. |
| Texto | Legível (4,5:1 ou mais) sobre papel de parede claro e escuro. |
| Sombra | Presente no vidro, ausente no sólido. |

## Limites conhecidos do script

- Ele depende de `spectacle`, `plasma-apply-desktoptheme`, `plasma-apply-colorscheme` e de `qdbus6` (menu). Falta de qualquer um é avisada e a captura correspondente é pulada.
- O menu é aberto por `org.kde.PlasmaShell.activateLauncherMenu`. Não foi testado em um Plasma real; se falhar, o `indice.md` mostra a lacuna e o script termina com código 1.
- Menus de contexto e dicas (tooltips) não são capturados automaticamente.

## Teste de decisão da C2 (opcional)

O PR implementa o caso de **dois temas**, que funciona qualquer que seja a resposta. Para saber se um tema só bastaria, o dono pode, na VM com 3D: aplicar `danos-glass` com `plasma-apply-desktoptheme danos-glass`, desligar o blur do KWin (`danos-appearance blur off` troca de tema, então use `kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false` e `qdbus6 org.kde.KWin /KWin reconfigure`) e ver se painel e menus passam a usar as imagens base opacas. Se passarem, o tema único (`translucent/` mais base) é possível, e a C3 pode ser simplificada depois.
