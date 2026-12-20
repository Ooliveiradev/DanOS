# Roteiro: Look and Feel `org.danos.dark` e `org.danos.light` (C4, #32)

Exige a VM com 3D (`start-com3d.cmd`) e a ISO deste PR (artefato `danos-iso`). O CI já prova o `.deb`, a troca de tema e a remoção no Plasma real **sem sessão gráfica**; este roteiro cobre o que só aparece em tela. Capturas: `scripts/capturar-tema.sh` (`docs/testes/capturas-tema.md`).

## Usuário novo
1. Inicie a ISO e entre na sessão **Plasma (Wayland)**.
2. O desktop abre no tema **escuro**, com vidro fosco no painel e nos menus (VM com 3D).
3. O painel é uma barra **flutuante e translúcida** na parte de baixo, com o lançador e os ícones no centro e a bandeja e o relógio à direita.
4. `plasma-apply-lookandfeel --list` mostra `org.danos.dark` e `org.danos.light`.
5. Em **Configurações do Sistema > Aparência > Temas globais** (ou **Tema global**), os dois aparecem como "DanOS Escuro" e "DanOS Claro", cada um com a própria miniatura (provisória, até a #40).
6. Troque o tema por esse seletor (ou por `plasma-apply-lookandfeel`) e rode `danos-appearance status`: deve mostrar o tema escolhido. Faça logout e login: o tema escolhido continua.

## Alternar com aplicativos abertos
1. Abra Dolphin, Kate, Konsole e Configurações do Sistema. O Firefox não vem na ISO (volta na #22); se tiver um navegador, abra-o também.
2. No Konsole da própria sessão: `plasma-apply-lookandfeel --apply org.danos.light`.
3. Confira: cores, ícones (Breeze claro), Plasma Style do painel mudam **sem reiniciar** os aplicativos; o painel **não** é recriado (mova um ícone do painel antes e confira que ele continua no lugar depois da troca). Anote o que não mudou na hora (cursor e aplicativos GTK costumam precisar reabrir).
4. `plasma-apply-lookandfeel --apply org.danos.dark` e confira que tudo voltou ao que era (cores, ícones, Plasma Style).
5. Repita pelo `danos-appearance light` e `danos-appearance dark` e depois `danos-appearance blur off`: o painel fica opaco (`danos-solid-*`) e o resto do tema não muda.
6. `danos-appearance accent pink` e depois `light`: a cor de destaque continua rosa.

## Tela de abertura
Faça logout e login depois de trocar o tema com `plasma-apply-lookandfeel`. Nenhuma tela de abertura deve aparecer (o Plasma 6.6 grava `Engine=KSplashQML` com `Theme=None`). Se aparecer alguma, anote qual.

## Fontes
Não mudam: o Look and Feel não grava fonte (decisão do dono; pendência da C6). Confira em **Configurações do Sistema > Fontes** que continuam as do sistema.

## O que anotar para o dono
Ícones, cursor, fontes, papel de parede, ícone do menu e estilo dos widgets continuam do Breeze/padrão do sistema (lista em `packages/danos-theme/README.md`, "Pendências do dono"). Diga se a centralização dos ícones (feita com espaçadores) está aceitável.
