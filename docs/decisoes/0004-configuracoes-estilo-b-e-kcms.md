# ADR 0004: Configurações do DanOS (estilo B, formato híbrido em fases, Aparência como KCM)

- **Status:** aceito
- **Data da proposta:** 2026-12-17
- **Data da decisão:** 2026-12-17
- **Decisão:** **estilo B** (barra lateral agrupada com busca inteligente, referência macOS e Zorin); **formato híbrido em fases** (KCMs próprios dentro das Configurações do Sistema do KDE agora, reorganização e app próprio depois); **a Aparência é um KCM** ("DanOS Aparência"), com o `danos-appearance` como motor. Autorizadas só as **Fases 0 e 1**. Decisão do dono do projeto, repassada pelo coordenador (data do registro: 2026-12-17).
- **Issues:** épico ECF (`docs/issues/configuracoes/`), que reescreve a #37 (chave C9). Não cria nem altera requisitos.

## Contexto
O DanOS quer Configurações completas e fáceis de achar, no nível das referências do mercado, sem manter um fork do KDE. A C9 (#37) (#37) previa um app em PyQt6 fora das Configurações e deixava "KCM ou app" como primeira tarefa. A proposta de pesquisa de 2026-12-17 comparou Windows 11, macOS, Zorin OS e Pop!_OS (COSMIC), mapeou as páginas do Plasma 6.6 e propôs três estilos de layout (A, B e C) e três fases.

## Dados verificados
Fonte: proposta de 2026-12-17 (índices `Packages.gz` e `Contents-amd64` do `resolute`, documentação do KDE e das referências). O que não foi confirmado está marcado.

| Item | Situação |
|---|---|
| Módulos `kcm_*` no arquivo `resolute` | Mais de 60 utilizáveis (lista extraída de `Contents-amd64`). Visibilidade e aparência de cada um em desktop: **a confirmar** em Plasma real |
| `libkf6kcmutils-dev`, `libkirigami-dev` (26.04) | 6.24.0-0ubuntu1 cada, em `universe` |
| Como é um KCM no Plasma 6 | KPackage com QML mais biblioteca C++; QtWidgets não recomendado (`develop.kde.org/docs/features/configuration/kcm/`) |
| Reorganização do upstream | A KDE já reorganizou a barra lateral do `systemsettings` no Plasma 6 (MR !259, 2023) |
| Busca com sugestões e recentes no `systemsettings` 6.6 | **A confirmar** (só importa na Fase 2) |
| Pacotes `kde-config-*` e `kcm_*` já na ISO 26.04.1 | **A confirmar** no manifesto da ISO |
| Base do DanOS | Kubuntu 26.04.1, Plasma 6.6.6, somente Wayland (ADR 0003) |
| `danos-appearance` hoje | `dark`, `light`, `blur on\|off`, `status`, `apply`. Sem destaque, intensidade nem `--json` |

## Alternativas

### Estilo de layout
| ID | Alternativa | Observação |
|---|---|---|
| A | Barra lateral plana com cartões (Windows 11 e KDE atual) | Menor esforço e risco; lista longa e sem hierarquia visual. **Descartada** |
| **B** | **Barra lateral agrupada com busca inteligente (macOS e Zorin)** | Reduz a sensação de lista longa; casa com layouts em um clique. Esforço médio a alto na Fase 2. **Escolhida** |
| C | Tela inicial em grade com trilha de navegação (COSMIC e telas móveis) | Um clique a mais; pode exigir shell próprio e aproximar da Fase 3. **Descartada** |

### Formato
| ID | Alternativa | Observação |
|---|---|---|
| **H** | **Híbrido em fases:** KCMs dentro do KDE (Fase 1), reorganização (Fase 2), app próprio só se necessário (Fase 3) | Aproveita as mais de 60 páginas existentes, com risco menor. **Escolhida** |
| P | App próprio completo desde o início | Reimplementa o que o KDE já tem. Exemplo negativo: o Zorin Appearance, separado das configurações do sistema, com relatos de falhas. **Descartada para agora** |
| K | Só reorganizar o `systemsettings` (sem KCMs próprios) | Não entrega as páginas que não existem (Aparência do DanOS, Privacidade, Snapshots, Sobre, Painel e Dock). **Descartada** |

### Aparência (a #37)
| ID | Alternativa | Observação |
|---|---|---|
| **K1** | **KCM em C++/QML com KF6** | Aparece dentro das Configurações do Sistema. Exige build C++ e `libkf6kcmutils-dev`, `libkirigami-dev`. **Escolhida pelo dono** |
| P1 | App independente em QML com PyQt6 | Rápido de iniciar, mas fica fora das Configurações. **Descartada** (era a recomendação da versão anterior da C9 (#37)) |

## Consequências
- Os KCMs do DanOS vivem em `kcm/<nome>/` (C++/QML), como a primeira fatia da Aparência no PR #128, com CI de build em contêiner `ubuntu:26.04` e CI em Plasma 6 real (CF02 a CF04). O PR #128 é a base; as issues CF02 e CF03 generalizam o que ele entrega. Os pacotes `-dev` entram só como dependência de build, e não na ISO (RNF02).
- O `danos-appearance` vira o motor: ganha `status --json`, `accent` e `blur-strength` (CF10). O Desfazer de 10 s fica no KCM (PR #128). Toda ação dos KCMs passa por ele; nenhuma lógica de tema fica na interface.
- A C9 (#37) passa a ser o **KCM DanOS Aparência**. Fecha com as issues CF12 a CF15.
- `docs/02-requisitos.md` **não muda**. O RF13 ("app de Aparência") é atendido pelo KCM sem alterar o texto. Os requisitos novos sugeridos pela proposta **não foram criados** e esperam aprovação do dono, sem número definitivo (os números RF20 a RF22 sugeridos já existem com outro assunto e não são usados).
- O marco segue o `docs/04-roadmap.md`: a Aparência (RF13) no v0.2; Snapshots (RF33) no v0.3. Painel e Dock não tem requisito no roadmap, e o marco v0.3 dele é provisório.
- **Fases 2 e 3 não têm issues.** Dependem de spike de viabilidade em Plasma real (sem *fork*, com resistência a atualizações do Plasma) e de nova autorização do dono.
- **Nenhuma decisão de design foi tomada.** Cores, tipografia, ícones, raios, espaçamentos, densidade e nomes finais das categorias continuam do dono. Os nomes de categoria no épico são **provisórios**.

## Pontos em aberto
A pergunta 1 da proposta (estilo) está decidida. As perguntas 2 a 13 seguem **em aberto** e estão listadas no épico ECF:
2. Nomes das categorias. 3. Quantidade de categorias. 4. Painel e Dock agora ou depois, e quais layouts. 5. Confirmar o novo título da #37. 6. Decidir "fork ou não" só depois do spike. 7. Pacotes na ISO. 8. Busca com sugestões e recentes. 9. Privacidade: esconder ou mostrar as páginas de coleta. 10. Aprovar requisitos novos. 11. Apps de terceiros nas categorias. 12. Critério de acessibilidade na Fase 1. 13. Gatilho para a Fase 3.

## Riscos
- Reorganizar categorias (Fase 2) pode ser desfeito por atualizações do Plasma, pois os arquivos `.desktop` pertencem a outros pacotes. Por isso a Fase 2 só começa depois de um spike.
- ABI e API dos KCMs mudam entre versões do KF6. Mitigação: faixa de versão no `Depends` e teste em `resolute-updates` (CF03).
- Copiar nomes e layouts de Windows, macOS ou Zorin traz risco de marca. Usar só a ideia de estrutura e conferir `TRADEMARKS.md`.
