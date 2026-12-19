---
key: CF24
parent: ECF
title: Página Aparência dentro do app (reaproveita o KCM do PR #128)
labels: type: feature | area: theme | priority: high
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF13, RF11, RF12, RF26 (tarefas RF26-01 a RF26-04)
**Dependências:** {{CF21}}, {{CF22}}, {{C9}} (fatia 1, PR #128, mesclado)

## Problema
O trabalho do #128 (`kcm/appearance`) é a primeira página do app. Ele precisa aparecer no shell sem ser copiado, e continuar funcionando como KCM do `systemsettings` do KDE. Sem isso o app abre vazio, e o #128 vira código duplicado.

## Dados verificados
- **[V, na `main`]** `kcm/appearance/` tem o motor `AppearanceBackend` (só Qt Core: roda `danos-appearance`, guarda o estado anterior, expira o Desfazer de 10 s), o plugin `KQuickConfigModule`, `ui/main.qml`, tradução `kcm_danos_appearance` e testes Qt Test contra um dublê do CLI.
- O que a página mostra e como cumpre sem terminal está no mapa `docs/configuracoes-paginas.md`, seção Aparência. As funções novas (cartões, blur, destaque, Manter/Reverter) são do {{CF12}}, e os idiomas e a acessibilidade do {{CF13}}.
- **Decidido (ADR 0006, aceito pelo DanOSeiro em 2026-12-18):** o caminho é carregar o KCM por KCMUtils (`KQuickConfigModuleLoader`), sem extrair o QML. **A confirmar** (dono, Plasma real): o `danos-appearance` real, a paleta e a fonte do tema DanOS.

## Escopo
Registrar a página Aparência no shell, pelo caminho que o {{CF21}} decidir, com as entradas de busca do {{CF23}}, e provar que o KCM e o app compartilham o mesmo código.

## Fora de escopo
Funções novas da Aparência ({{CF12}}), idiomas e acessibilidade extras ({{CF13}}), pacote na ISO ({{CF14}}), e os demais módulos do mapa de Aparência (cores, fontes, ícones, cursor, tela de bloqueio), que seguem como atalhos para os módulos do Plasma.

## Especificação
- **Caminho L (carregar):** o shell carrega `kcm_danos_appearance` como está. **Caminho X (extrair):** o QML e o motor vão para um módulo comum de `kcm/appearance/` consumido pelo KCM e pelo app; o KCM passa a ser um invólucro fino. Em ambos, **um só `main.qml` da página**.
- **Sem lógica duplicada:** o app nunca grava `appearance.conf` nem chama o KWin; só o `danos-appearance` (via `AppearanceBackend`).
- **Busca:** entradas de tema, vidro, destaque e intensidade com palavras-chave em pt-BR e en-US.
- **Papel de parede (RF26-04):** a página inclui a escolha da imagem e do modo de apresentação. Hospeda `kcm_wallpaper` (`plasma-workspace`, **[V]** existe) se o {{CF21}} mostrar que carrega; senão, seletor próprio de imagem sobre a configuração do `plasmashell` (por API, nunca por `sed`).
- **Compatibilidade:** o KCM continua listado no `systemsettings` e passa nos mesmos testes do job `kcm`.
- **Estado de erro:** se o `danos-appearance` não estiver no `PATH`, mostrar o erro com "Tentar de novo" como hoje, sem derrubar o app.

## Tarefas
- [ ] Aplicar a decisão do {{CF21}} (L ou X) em `kcm/appearance/` e `settings/`
- [ ] Registrar a página no modelo de navegação com ícone provisório do Breeze
- [ ] Papel de parede (hospedar `kcm_wallpaper` ou seletor próprio)
- [ ] Entradas de busca da página
- [ ] Teste de que a página no app e o KCM mostram o mesmo estado (`danos-appearance status`)
- [ ] Atualizar `kcm/appearance/README.md` e o roteiro manual (abrir pelo app)

## Critérios de aceite
- [ ] `settings --page aparencia` abre a página (id provisório) com o estado igual ao de `danos-appearance status` (teste com o dublê do CLI)
- [ ] Mudar o tema na página chama `danos-appearance dark|light` e o Desfazer restaura em até 10 s (teste Qt Test existente do motor segue verde, mais um teste no app)
- [ ] `git grep` mostra um único `main.qml` da página; nenhum arquivo QML copiado
- [ ] O KCM continua abrindo por `kcmshell6 kcm_danos_appearance` na VM de CI ({{CF04}}), com a mesma captura de estado
- [ ] Escolher uma imagem de teste como papel de parede altera o papel de parede lido do `plasmashell` (RF26-04)
- [ ] O app não grava `appearance.conf` (verificado por teste que monitora o arquivo com o dublê)
- [ ] `ctest`, `qmllint`, `reuse lint` e `shellcheck` passam; `kcm/appearance` continua gerando o `.deb` de antes

## Decisões de design pendentes do dono
Herdadas da Aparência: nome, ícone, formato dos controles. Provisórias no {{CF12}}.

## Riscos
- Refatorar `kcm/appearance` quebrar o #128. Mitigação: os testes Qt Test existentes e a comparação do `.deb` (`dpkg-deb --contents`) antes e depois.
- Dois pontos de entrada confundirem o usuário (app e `systemsettings`). Mitigação: decisão do dono sobre esconder ou não (épico, item 8).
