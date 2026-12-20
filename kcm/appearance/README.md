<!-- SPDX-License-Identifier: MIT -->
# Módulo de Aparência (KCM)

Módulo das Configurações do Sistema do Plasma 6 (C++/QML com Kirigami) para as issues #37 (RF13) e #136 (CF12: RF10, RF12, RF14). É só a interface do `danos-appearance`: o módulo chama o CLI e nunca repete a lógica dele. A mesma página roda no app Configurações do DanOS (`settings/`, ADR 0006), que a carrega com `KQuickConfigModuleLoader::loadModule` (CF24, #151): o QML desta pasta é o único da página, sem cópia no app. O teste `appearancehost` de `settings/` compila este plugin e o carrega no app.

## Estado (CF12)
- **Tema:** dois cartões com prévia (claro e escuro). O cartão do tema ativo fica marcado. Cada clique chama `danos-appearance dark|light`.
- **Vidro fosco:** interruptor, `danos-appearance blur on|off`.
- **Intensidade do blur:** barra deslizante com 3 marcas, **Suave 4**, **Padrão 8** e **Intenso 12** (escala `BlurStrength` do KWin). Só assume as 3 posições e só fica ativa com o vidro ligado. Chama `danos-appearance blur-strength 4|8|12`.
- **Cor de destaque:** 5 círculos (azul, violeta, rosa, verde, laranja), com o nome ao passar o mouse e em `Accessible.name`. Chama `danos-appearance accent <nome>`.
- **Sem 3D (RF14):** se o `danos-detect-3d` desligou o vidro (o campo `auto_blur_disabled` do `status --json` vem `true` e `blur` vem `off`), o interruptor e a barra ficam desativados e uma mensagem explica "sem aceleração 3D". Não há botão para ligar mesmo assim.
- **Manter/Reverter:** depois de cada mudança abre um diálogo com contagem de 10 s. **Reverter** (ou Esc, ou o fim dos 10 s sem escolha) volta ao estado de antes da primeira mudança da sequência (tema, vidro, intensidade e destaque). **Manter** confirma. Nova mudança reinicia a contagem. **Fechar a página sem escolher também reverte** (o motor roda o Reverter ao ser destruído, em sequência e com limite de 3 s no total); se o Plasma encerrar o processo à força, nada roda (limite conhecido). Cada chamada do CLI tem limite de 15 s: passado isso o processo é encerrado, a página mostra o erro e relê o estado real. O diálogo é um componente reutilizável (`ui/KeepRevertDialog.qml`, só recebe segundos e emite `kept` e `reverted`).
- **Serialização:** mudanças em sequência com o CLI ocupado são juntadas: vale o último valor de cada campo e as intermediárias são descartadas. Se parte dos comandos falhar, o motor relê o estado real e a contagem continua.
- **Valores fora das marcas:** só a barra limita o que o KCM oferece (4, 8 ou 12). Se a intensidade foi escrita à mão (por exemplo 5 em ppearance.conf), a barra mostra a marca mais próxima, não muda nada sozinha e o Reverter devolve exatamente o valor anterior.

## Estrutura
| Caminho | O que é |
|---|---|
| `src/appearancebackend.*` | Motor (Qt Core e Gui). Roda `danos-appearance status --json`, `dark`, `light`, `blur on\|off`, `accent`, `blur-strength` com `QProcess`, guarda o estado de antes da primeira mudança, reverte no fim da janela e lê as cores de `design/tokens.json`. |
| `src/danosappearancekcm.cpp` | Plugin `KQuickConfigModule`. Só expõe o motor ao QML. |
| `ui/main.qml` | Entrada do KCM (`SimpleKCM`). Só hospeda `AppearancePage`. |
| `ui/AppearancePage.qml` | Página. Não depende do KCM, por isso roda também nos testes QML. |
| `ui/ThemeCard.qml`, `ui/AccentSwatch.qml`, `ui/KeepRevertDialog.qml` | Cartão de tema, círculo de cor e diálogo Manter/Reverter. Só componentes Kirigami e Qt Quick Controls (Breeze). |
| `kcm_danos_appearance.json` | Metadado (nome, ícone, categoria) e origem do `.desktop` de busca. |
| `po/pt_BR/` | Tradução. Os textos de origem estão em inglês (en-US). |
| `tests/` | Testes Qt Test do motor e `tests/qml/` (Qt Quick Test da página), ambos contra um dublê do CLI (`tests/fake-danos-appearance`). |

## Contrato com o CLI e com os arquivos
- O estado vem de `danos-appearance status --json` (`version` 1, `theme`, `blur`, `accent`, `blur_strength`, `auto_blur_disabled`). Outra `version` é tratada como erro de leitura. Se o formato mudar, `parseStatus` e os testes mudam juntos.
- O KCM **não grava** configuração e **não lê** `appearance.conf`: só o CLI mexe nele. O motor lê um arquivo, sem executá-lo: `design/tokens.json` (instalado pela ISO em `/usr/share/danos/tokens.json`, ou `DANOS_TOKENS`) para as cores e os nomes de destaque. O estado sem 3D vem do campo aditivo `auto_blur_disabled` do `status --json` (`version` continua 1; um CLI sem o campo conta como `false`).
- A ordem dos círculos (azul, violeta, rosa, verde, laranja) é uma constante do motor; nomes e cores vêm do `tokens.json`. Sem o arquivo, a página avisa e esconde os círculos.
- Os níveis do blur são uma constante única (`AppearanceBackend::kBlurLevels`); um teste confere que Padrão é igual a `glass.blur-strength` do `tokens.json`.

## Compilar e testar
No CI (job `modulo`, em `kcm.yml`), por `scripts/build-kcm.sh`, dentro de um contêiner Ubuntu 26.04 (a 24.04 não tem KDE Frameworks 6). Roda `ctest` offscreen (motor e página QML), `qmllint` e gera o `.deb` em `.build/kcm/`. O pacote leva `copyright` (DEP-5, MIT) e `changelog.Debian.gz` (de `cmake/DanosDebDocs.cmake`, versão `0.1.0-1`); não leva página de manual, porque o módulo é só um plugin, sem executável (o `lintian` só cobra `no-manual-page` de binário em `/usr/bin`). Um contêiner novo extrai o `.deb`, roda `scripts/check-package-docs.sh` e o `lintian`, que reprova o job por `no-copyright-file`, `no-changelog` e `no-manual-page`; os outros avisos ficam em `lintian.txt` no artefato.

Só o motor e os testes dele, em qualquer Linux com Qt 6 e CMake (sem KDE Frameworks; job `motor`):
```sh
cmake -S kcm/appearance -B build -DDANOS_BUILD_KCM=OFF
cmake --build build
QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
```
O teste QML (`tests/qml/`) entra com `DANOS_BUILD_KCM=ON` e exige `qml6-module-qttest`, Kirigami e KI18n. Pacotes de desenvolvimento do módulo completo: `libkf6kcmutils-dev`, `libkirigami-dev`, `libkf6i18n-dev`, `libkf6coreaddons-dev`, `extra-cmake-modules`, `qt6-declarative-dev`, `gettext`.

## Roteiro de teste manual (dono, Plasma real)
O CI testa o motor e a página sem Plasma, mas não a aparência real nem o KWin. Use uma VM ou o DanOS com Plasma 6 Wayland e o `danos-appearance` no `PATH` (o CLI vem na ISO, em `/usr/bin`, com `/usr/share/danos/tokens.json`; o `.deb` do módulo não depende dele porque não há pacote do CLI ainda). Para conferir o que o CLI gravou, use `danos-appearance status --json` no terminal da VM (o módulo em si não exige terminal).

1. Baixe o artefato `danos-appearance-kcm-deb` do job `modulo` e instale (o arquivo se chama `danos-appearance-kcm_0.1.0-1_amd64.deb`, com a revisão `-1`; o curinga serve para qualquer versão): `sudo apt install ./danos-appearance-kcm_*.deb`.
2. Abra Configurações do Sistema, ou o app com `danos-settings --page appearance` (ou clique em **Appearance**/**Aparência** na barra lateral; o app vem do `.deb` `danos-settings`). As etapas abaixo valem nos dois. Procure **DanOS Appearance** (ou **Aparência do DanOS** em pt-BR), em Aparência.
3. **Estado inicial:** com tema escuro e vidro ligado, o cartão **Escuro** está marcado, o círculo **azul** marcado, o interruptor ligado e a barra em **Padrão**. Confira com `danos-appearance status --json`.
4. **Tema:** clique no cartão **Claro**. O tema muda na hora, sem logout, e abre o diálogo com a contagem de 10 s. Clique em **Reverter**: volta ao escuro. Repita e clique em **Manter**: fica claro e o diálogo fecha.
5. **Sem escolha:** mude o tema e não clique em nada. Ao zerar a contagem (10 s) o tema volta sozinho e o diálogo fecha. Repita com a tecla **Esc**: também reverte.
6. **Intensidade:** com o vidro ligado, mova a barra para **Suave**, **Intenso** e **Padrão**. A barra só para nas 3 marcas. Confira `blur_strength` igual a 4, 12 e 8 em `status --json`, e que o desfoque do painel e dos menus muda (teste sobre um papel de parede claro e outro escuro). Reverter volta à intensidade anterior.
7. **Vidro:** desligue o interruptor. Painel e menus ficam opacos e a barra fica desativada. Ligue de novo e confira o blur. Teste nos dois temas (4 combinações) e os 3 níveis, procurando piscadas e cantos errados do blur (risco do épico #3).
8. **Destaque:** passe o mouse em cada círculo e confira o nome (azul, violeta, rosa, verde, laranja). Clique em **violeta**: a cor de destaque do Plasma muda (botões, seleção). Reverter volta ao azul. Repita no tema claro. **Atenção:** a opção `plasma-apply-colorscheme --accent-color` é do Plasma 6.1 ou mais novo e não foi verificada em Plasma real; se a cor não mudar, anote a versão do Plasma.
9. **Sequência:** em 10 s faça três mudanças (tema, destaque, intensidade). A contagem reinicia a cada mudança. Clique em **Reverter**: as três voltam ao estado de antes da primeira.
10. **Rápido:** clique várias vezes e depressa em círculos de cores diferentes. A cor final vale e o CLI não fica com chamadas atrasadas.
11. **Sem 3D (RF14):** em uma VM Plasma 6 **sem** GPU 3D (veja `docs/sem-3d.md`), no primeiro login o blur está desligado. No módulo, o interruptor e a barra aparecem **desativados**, com a mensagem "O vidro fosco está desligado porque este computador não tem aceleração 3D.", e o blur continua desligado. Tema e destaque continuam livres. Em VM com virtio-gpu e 3D ligado, o interruptor e a barra funcionam. Para repetir a detecção: apague `~/.config/danos/graphics.state`.
12. **Teclado e leitor de tela:** navegue só com Tab, setas, Espaço e Enter e confirme o foco visível nos cartões, na barra e nos círculos. Com o Orca ligado, o diálogo é anunciado ao abrir e os círculos são lidos pelo nome da cor.
13. **Idioma:** troque entre pt-BR e inglês e confira os textos e o plural ("1 segundo", "2 segundos").
14. **CLI ausente:** remova o CLI do `PATH` (ou renomeie) e abra o módulo: deve mostrar o erro e **Tentar de novo**, com os controles desativados.
15. Feche e reabra o módulo e faça logout/login: o estado persiste (`~/.config/danos/appearance.conf`).

## Decisões de design pendentes (dono)
Nada de design novo foi criado. Itens provisórios:

| Item | Estado atual (provisório) | Decisão necessária |
|---|---|---|
| Ícone do módulo | `adjustlevels` (Breeze, controles deslizantes; o mesmo do app de Configurações) | Ícone próprio (#39, #40). |
| Nome e descrição do módulo | "DanOS Appearance" / "Aparência do DanOS" | Nome final e texto de marca. |
| Textos da página e do diálogo | Frases funcionais simples (en-US e pt-BR) | Revisão do tom de voz. |
| Prévia dos cartões | Janela simples feita com as cores e os raios de `design/tokens.json` | Aprovar ou trocar por captura/miniatura. |
| Barra de blur | `Slider` do Breeze com 3 rótulos embaixo | Aprovar o formato (marcas, rótulos). |
| Círculos de destaque | Círculos com anel do tema do Plasma para selecionado, foco e mouse | Aprovar tamanho e anel. |
| Diálogo Manter/Reverter | `Dialog` não modal, centralizado, foco em **Reverter**, Esc reverte | Posição, texto, contagem visível e foco padrão (Manter ou Reverter). |
| Prévia do blur | Aplica de verdade e usa o diálogo como rede de segurança | Se deve mostrar uma miniatura sem aplicar. |
| Localização do diálogo | `ui/KeepRevertDialog.qml` neste módulo | Mover para um módulo comum quando as páginas Tela, Painel e Acessibilidade o usarem (#148, #152, #140, #160). A página Tamanho do texto do app (R18-1, #160) já o usa, como **cópia** em `settings/ui/KeepRevertDialog.qml`; o teste `dialogIsTheSameAsTheAppearanceOne` falha se as duas divergirem. |
| Cores, espaçamentos, raios | Do tema do Plasma e de `design/tokens.json` | Nenhuma por enquanto. |
