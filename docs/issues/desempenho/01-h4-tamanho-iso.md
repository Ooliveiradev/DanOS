---
key: H4
size: M
---
**Épico:** {{EH}}
**Requisitos:** RNF02
**Dependências:** {{A1}}

## Problema
A ISO cresce com cada pacote. A meta é de até 3,5 GiB. Sem relatório por build, o tamanho estoura sem ninguém perceber.

## Dados verificados
Tamanhos instalados individuais relevantes (26.04) estão no épico {{EH}}. A compressão do `squashfs` define a diferença entre tamanho instalado e tamanho da ISO. As ferramentas `zstd` (1.5.5 e 1.5.7), `xz-utils` e `squashfs-tools` (4.6.1 e 4.7.5) existem nas duas bases.

## Escopo
Medir, relatar e controlar o tamanho a cada build, e decidir cortes quando necessário.

## Especificação
- **Relatório:** o CI registra o tamanho da ISO, o do `squashfs` e a lista dos 30 maiores pacotes instalados (`dpkg-query` com `Installed-Size`).
- **Compressão:** comparar `xz` (menor, boot do live mais lento) e `zstd` (um pouco maior, mais rápido). Decidir com medição e registrar.
- **Cortes seguros:** páginas de manual e documentação (`/usr/share/doc`, `man`) de idiomas não suportados, locales não usados, caches do `apt`.
- **O que não cortar:** os arquivos `copyright` de cada pacote ficam, por razão de licença ({{F6}}). Firmware e drivers só entram em cortes com teste de hardware ({{G2}}).
- **Candidatos a sair da ISO:** `fonts-noto-cjk` (89 MiB, opcional), `buildah` (122 MiB, recomendado, não obrigatório, ver {{E2}}), toolchains pesadas (sob demanda por {{E4}}).
- **Limite no CI:** falhar se a ISO exceder o limite (3,5 GiB) ou crescer mais de um percentual configurável entre builds, com exceção justificada.

## Tarefas
- [ ] Relatório de tamanho no CI ({{A7}})
- [ ] Comparar `xz` e `zstd` (tamanho, tempo de build, tempo de boot do live)
- [ ] Lista de cortes com impacto medido
- [ ] Limite configurável em arquivo versionado
- [ ] Documentar o orçamento de tamanho por componente

## Critérios de aceite
- [ ] T-BLD-02 passa: ISO menor que 3,5 GiB
- [ ] Orçamento por componente documentado
- [ ] Um PR que adiciona um pacote grande de teste falha o CI pelo limite
