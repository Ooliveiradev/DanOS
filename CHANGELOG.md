# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). Versionamento [SemVer](https://semver.org/lang/pt-BR/).

## [Não lançado]

### Adicionado
- Épico **Configurações do DanOS** (`docs/issues/configuracoes/`, chave `ECF`) e ADR 0004 (estilo B, formato híbrido em fases, Aparência como KCM). Especificações das Fases 0 e 1: generalização do esqueleto de KCM (`kcm/<nome>/`, a partir do PR #128), CI de build e de teste em Plasma real, `danos-appearance` como motor (`status --json`, `accent`, `blur-strength`), páginas de Painel e Dock, Privacidade, Snapshots e Sobre. A issue #37 (C9) passa a ser o KCM "DanOS Aparência". As Fases 2 e 3 não têm issues; nenhum requisito novo foi criado (RF13, RF33 e RNF06 existentes).
- Módulo de Aparência (KCM) das Configurações do Sistema, primeira fatia (#37, RF13): decisão do dono por KCM em C++/QML com Kirigami (e não app PyQt6; spec C9 atualizada). Página com alternador claro/escuro, interruptor de vidro fosco e **Desfazer** por 10 s, sempre chamando `danos-appearance` (`kcm/appearance/`), tradução pt-BR/en-US, `.deb` do módulo, testes Qt Test do motor contra um dublê do CLI, `scripts/build-kcm.sh` e workflow `kcm` (motor no runner e módulo completo em contêiner Ubuntu 26.04 fixado por digest). Intensidade do blur e cor de destaque ficam para a próxima fatia; design provisório listado em `kcm/appearance/README.md`.
- Esquemas de cores `DanOSDark` e `DanOSLight` para o Plasma 6 (#29, RF10, RF11): `design/tokens.json` como fonte única dos tokens visuais, gerador `tools/gen-colorscheme.py` (Python 3, sem dependências, saída determinística, `--check` para o CI) e os dois `.colors` instalados em `/usr/share/color-schemes/`. Testes `pytest` em `tests/colorscheme/` (mapeamento, idempotência, validação e contraste AA) e job `colorscheme` no workflow `tests`. `docs/05-design-visual.md` passa a remeter ao JSON.
- Primeira ISO no CI pelo caminho O3 (#11, RF01, RF02, RNF05): `scripts/build-iso.sh` remasteriza o Kubuntu 26.04.1 (base fixada por SHA-256 em `iso/base.conf`), remove Snap e LibreOffice (`iso/config/purge.list`), instala as listas de pacotes, copia `includes.chroot`, roda os hooks e monta a ISO híbrida (BIOS e UEFI). `scripts/check-packages.sh` confere as listas contra o índice `resolute` e reprova `firefox` e `discover`. `scripts/boot-test.sh` inicia a ISO no QEMU (BIOS e UEFI) com captura de tela. Workflow `build-iso` com jobs `packages`, `build` e `boot-test`, artefato de 14 dias, e gatilhos de `pull_request` e `push` em `main` restritos a `iso/**` e aos scripts. Testes em `tests/iso/`.
- ADR 0002 (aceito, O3: remasterizar a ISO oficial do Kubuntu): comparação das ferramentas de build da ISO (O1 `livecd-rootfs`, O2 `live-build` do Debian, O3 remasterização da ISO do Kubuntu, O4 `mmdebstrap`) com notas por critério, evidências de CI e recomendação. Bancada do spike em `spikes/iso-build/` com testes de boot em BIOS, UEFI e UEFI com Secure Boot (#108, RF01, RF02, RNF02, RNF05).
- ADR 0003 (aceito, B1: Kubuntu 26.04.1 com Plasma 6.6.6, somente Wayland): comparação entre o Kubuntu 24.04 (Plasma 5.27) e o 26.04 (Plasma 6.6) como base da remasterização, com dados das ISOs e do arquivo do Ubuntu, prazos de suporte e impacto no tema. `docs/01-visao.md` e `docs/10-glossario.md` atualizados: sessão somente Wayland, sem X11 (#12).
- Docs: removidas as menções a sessão X11 em `docs/03-arquitetura.md`, `docs/git-ssh-gpg.md` e nas especificações C7, C13, G5 e épicos (ADR 0003, #12).
- `danos-git-setup`: assistente de Git, chave SSH Ed25519 com senha (sem senha é recusada) e GPG opcional; agente SSH de sessão com `ksshaskpass`/KWallet, `pinentry-qt` como padrão e testes `bats` em `tests/gitsetup/`. Guia em `docs/git-ssh-gpg.md` (RF20, #60).
- `scripts/audit-workflows.sh` e job `workflows` no `lint`: reprova action sem SHA ou fora da lista de permitidas, workflow sem `permissions:`, checkout sem `persist-credentials: false`, `${{ }}` em `run:` e `pull_request_target`. Testes em `tests/supply-chain/` e roteiro de revisão trimestral em `docs/seguranca-ci.md` (#66).
- `danos-appearance` mais robusto (#35, RF11, RF12): lê `appearance.conf` sem `source` (só chaves e valores válidos), preserva `AUTO_BLUR_DISABLED` do `danos-detect-3d`, confere dependências antes de gravar e mostra o pacote que falta em pt-BR. Testes T-APP-10 a T-APP-19 verdes, com T-APP-18 sem `skip`.
- Matriz de hardware testado (`docs/hardware.md`) e template de issue **Relatório de hardware**, com coleta por `inxi -Fxxz` e aviso de privacidade (#68).
- Especificação: visão, requisitos, arquitetura, roadmap, design visual, instalador, testes e releases.
- Esqueleto da ISO baseada em Ubuntu com KDE Plasma (`iso/`).
- Testes `bats` do `danos-appearance` (`tests/appearance/`, casos T-APP-10 a T-APP-19, RF11 e RF12) e workflow `tests`.
- Comando `danos-appearance` (tema claro/escuro e vidro fosco).
- `danos-detect-3d`: detecta renderizador por software no login, inicia sem vidro fosco e avisa uma vez (RF14, #36). Veja `docs/sem-3d.md`.
- ADR 0001 (estratégia de boot e Secure Boot para dual boot) e 20 especificações detalhadas do épico de dual boot em `docs/issues/dual-boot/`.
- Scripts `create-issues.ps1` e `sync-spec-issues.ps1` para manter as issues versionadas.
- Especificação detalhada das 89 issues do backlog (mais 15 novas), com fatos verificados nos arquivos do Ubuntu 24.04 e 26.04, estimativas por tamanho e critérios de aceite.
- Tracker de progresso (issue fixada) gerado por `scripts/update-tracker.ps1` e workflow `tracker`.
- Regras de conformidade REUSE em `CONTRIBUTING.md`: cobertura de pastas novas, arquivos de terceiros, pacotes Debian (DEP-5) e `reuse lint` local (RNF08).
- Pipeline de CI em jobs separados (`lint` com `reuse`, `shellcheck` e `signoff`; `build` com cache de pacotes e bootstrap, resumo e controle de disco). Cache opcional em `scripts/build-iso.sh` via `DANOS_CACHE_DIR` (RNF05).
- Documentação do projeto: contribuição, conduta, segurança, licenças (MIT e CC BY-SA 4.0), marcas e terceiros.
- Modelo de registro de testes por release em `docs/testes/_modelo.md` (#81).
