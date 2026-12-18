<!-- SPDX-License-Identifier: MIT -->
# Módulo de Aparência (KCM)

Módulo das Configurações do Sistema do Plasma 6 (C++/QML com Kirigami) para a issue #37 (RF13). É só a interface do `danos-appearance`: o módulo chama o CLI e nunca repete a lógica dele.

## Estado (fatia 1)
Alternador claro/escuro, interruptor de vidro fosco e **Desfazer** por 10 s. Falta (fatia seguinte): intensidade do blur e cor de destaque. Eles dependem de comandos novos no CLI e de decisões de design do dono.

## Estrutura
| Caminho | O que é |
|---|---|
| `src/appearancebackend.*` | Motor (só Qt Core). Roda `danos-appearance status`, `dark`, `light`, `blur on\|off` com `QProcess`, guarda o estado de antes da primeira mudança e expira o Desfazer. |
| `src/danosappearancekcm.cpp` | Plugin `KQuickConfigModule`. Só expõe o motor ao QML. |
| `ui/main.qml` | Página. Só componentes padrão do Kirigami e do Qt Quick Controls (Breeze). |
| `kcm_danos_appearance.json` | Metadado (nome, ícone, categoria) e origem do `.desktop` de busca. |
| `po/pt_BR/` | Tradução. Os textos de origem estão em inglês (en-US). |
| `tests/` | Testes Qt Test do motor contra um dublê do CLI. |

## Contrato com o CLI
O motor lê o estado de `danos-appearance status`, que imprime `Tema: dark|light` e `Vidro fosco: on|off`. Se o CLI mudar essas linhas, `parseStatus` e os testes mudam juntos. Uma saída para máquina (`status --porcelain`) seria melhor e fica como decisão do dono para a próxima fatia.

## Compilar e testar
No CI (job `kcm`), por `scripts/build-kcm.sh`, dentro de um contêiner Ubuntu 26.04 (a 24.04 não tem KDE Frameworks 6). Gera o `.deb` em `.build/kcm/`.

Só o motor e os testes, em qualquer Linux com Qt 6 e CMake (sem KDE Frameworks):
```sh
cmake -S kcm/appearance -B build -DDANOS_BUILD_KCM=OFF
cmake --build build
QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
```
Pacotes de desenvolvimento do módulo completo: `libkf6kcmutils-dev`, `libkirigami-dev`, `libkf6i18n-dev`, `libkf6coreaddons-dev`, `extra-cmake-modules`, `qt6-declarative-dev`, `gettext`.

## Roteiro de teste manual (dono, Plasma real)
Não há teste visual no CI. Use uma VM ou o DanOS com Plasma 6 Wayland e o `danos-appearance` no `PATH` (o CLI vem na ISO, em `/usr/bin`; o `.deb` do módulo não depende dele porque não há pacote do CLI ainda).

1. Baixe o artefato `danos-appearance-kcm-deb` do job `kcm` e instale: `sudo apt install ./danos-appearance-kcm_*.deb`.
2. Abra Configurações do Sistema. Procure **DanOS Appearance** (ou **Aparência do DanOS** em pt-BR), em Aparência. Ele também aparece na busca.
3. Com o tema escuro e o vidro ligado, confira que os controles mostram o estado de `danos-appearance status`.
4. Clique em **Claro**. O tema muda na hora, sem logout, e aparece a faixa "Mudança aplicada... por 10 segundos" com **Desfazer**. A contagem diminui.
5. Clique em **Desfazer** antes de 10 s. O tema volta ao escuro e a faixa some. Repita e espere 10 s: a faixa some sozinha e o tema continua claro.
6. Desligue o **Vidro fosco**. Painel e menus ficam opacos. Ligue de novo e confira o blur sobre o papel de parede. Teste nos dois temas (4 combinações).
7. Faça duas mudanças seguidas (tema e vidro) e clique em Desfazer: as duas voltam ao estado de antes da primeira.
8. Navegue só com o teclado (Tab, setas, Espaço, Enter) e confirme o foco visível em todos os controles.
9. Troque o idioma da sessão entre pt-BR e inglês e confira os textos e o plural ("1 segundo", "2 segundos").
10. Remova o CLI do `PATH` (ou renomeie) e abra o módulo: deve mostrar o erro e **Tentar de novo**, com os controles desativados.
11. Feche e reabra o módulo e faça logout/login: o estado persiste (`~/.config/danos/appearance.conf`).

## Decisões de design pendentes (dono)
Nada de design novo foi criado nesta fatia. Itens provisórios:

| Item | Estado atual (provisório) | Decisão necessária |
|---|---|---|
| Ícone do módulo | `preferences-desktop-theme-global` (Breeze) | Ícone próprio (#39). |
| Nome e descrição do módulo | "DanOS Appearance" / "Aparência do DanOS" | Nome final e texto de marca. |
| Textos da página | Frases funcionais simples (en-US e pt-BR) | Revisão do tom de voz. |
| Controles | Rádio (Claro/Escuro) e interruptor padrão do Breeze | Aprovar o formato (outras opções: botões segmentados, cartões com prévia). |
| Faixa do Desfazer | `Kirigami.InlineMessage` informativa | Aprovar o formato (outras opções: notificação do Plasma, botão fixo). |
| Cores, espaçamentos, raios | Do tema do Plasma (herdados dos esquemas DanOS) | Nenhuma por enquanto. |
| Intensidade do blur | Fora desta fatia | Limites e passos permitidos (referência: padrão 8, escala de 1 a 15). |
| Cor de destaque | Fora desta fatia | Forma do seletor e se o claro usa as variantes provisórias de `design/tokens.json`. |
