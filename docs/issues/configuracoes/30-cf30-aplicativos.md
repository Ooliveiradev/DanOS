---
key: CF30
parent: ECF
title: Página Aplicativos (instalados, padrão, inicialização e permissões)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-20 a RF26-22), RF24, RF32
**Dependências:** {{CF22}}

## Problema
Desinstalar um programa, escolher o navegador padrão e impedir que algo inicie com a sessão são tarefas comuns. O DanOS não tem Snap (RF32) e inclui Flatpak (RF24); a página precisa tratar pacotes `.deb` e Flatpak, sem terminal.

## Dados verificados
- **[V]** `kcm_componentchooser` (`plasma-workspace`), `kcm_autostart` (`plasma-workspace`), `kcm_app-permissions` (`kde-config-flatpak` 6.6.4, `resolute-updates` 6.6.7) existem em `systemsettings/` (QML provável **[NV]**). `kcm_filetypes` (`kde-cli-tools`) é QtWidgets.
- **[V, na `main`]** `iso/config/package-lists/desktop.list.chroot` já traz `plasma-discover` e `plasma-discover-backend-flatpak` (RF35 cita o Discover como interface de atualização). O `scripts/check-packages.sh` só reprova o pacote `discover` (outro pacote, de detecção de hardware). **A confirmar:** se o motor de remoção do app é o PackageKit do Discover ou chamada direta a ele.
- **[NV]** PackageKit como motor para `.deb`; `flatpak` como motor dos Flatpak.
- RF32: `snap` ausente.

## Escopo
Lista de aplicativos instalados (nome, ícone, tamanho, origem `.deb` ou Flatpak) com desinstalar; aplicativos padrão (navegador, e-mail, arquivos, terminal, tipos de arquivo); aplicativos de inicialização; permissões de Flatpak.

## Fora de escopo
Loja de aplicativos e instalação (é do Discover ou do `danos-dev`), recursos opcionais do sistema, mapas offline.

## Especificação
- **Desinstalar:** pelo PackageKit (`.deb`) e `flatpak` (Flatpak), com `polkit` e **confirmação com o resumo** do que sai (inclusive dependências arrastadas). **Lista protegida:** pacotes do sistema (metapacotes do DanOS, `plasma-desktop`, `systemd` etc.) aparecem sem botão de remover.
- **Padrão:** hospedar `kcm_componentchooser` se carregar; senão, página própria sobre `xdg-mime`/`KApplicationTrader` (sem chamar `xdg-mime` pelo shell).
- **Inicialização:** hospedar `kcm_autostart` ou própria sobre os arquivos `.desktop` de `~/.config/autostart` (leitura e escrita por API, nunca `sed`).
- **Permissões Flatpak:** hospedar `kcm_app-permissions`.
- **Estados:** sem Flatpak instalado, a seção não aparece; PackageKit ausente, a seção mostra "indisponível".
- Sem terminal; textos em pt-BR e en-US.
- **Plano de PRs:** PR 1 lista e desinstalar; PR 2 padrão, inicialização e permissões.

## Tarefas
- [ ] Camada `PackageBackend` (listar, desinstalar) com PackageKit e Flatpak, testável com simulação
- [ ] Lista de aplicativos com origem e tamanho
- [ ] Desinstalar com confirmação e lista protegida
- [ ] Padrão, inicialização e permissões (hospedar ou própria)
- [ ] Entradas de busca, textos e teclado

## Critérios de aceite
- [ ] Com PackageKit simulado, a lista mostra os pacotes `.deb` e Flatpak simulados com o tamanho correto
- [ ] Desinstalar um aplicativo de teste (com `polkit` simulado) o remove e a lista é atualizada (RF26-20)
- [ ] Pacote da lista protegida não tem ação de remover (teste com `plasma-desktop` e `systemd`)
- [ ] Definir o navegador padrão altera o padrão lido por `KApplicationTrader` (RF26-21)
- [ ] Desligar um aplicativo de inicialização grava `Hidden=true` ou remove a entrada e o item some da lista de inicialização (RF26-22)
- [ ] A página não executa como administrador (verificação do UID do processo)
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Lista (cartões, linhas, ordenação), tom das confirmações, onde ficam as permissões.

## Riscos
- Remover pacote essencial. Mitigação: lista protegida e confirmação com dependências.
- Dois formatos de pacote confundirem o usuário. Mitigação: coluna de origem.
- Interface de pacotes da ISO ainda não definida (pergunta do RF35). Mitigação: camada `PackageBackend` isolada.
- Tamanho L. Mitigação: dois PRs.
