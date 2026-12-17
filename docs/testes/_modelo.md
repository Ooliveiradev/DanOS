# DanOS `<versão>`: Registro de testes

> Modelo reutilizável. Copie para `docs/testes/<versão>.md` (exemplo: `docs/testes/0.1.0.md`), apague as instruções em citação e preencha. Casos e metas vêm de [`docs/07-testes.md`](../07-testes.md). O processo de release está em [`docs/08-releases.md`](../08-releases.md).

## Cabeçalho
| Campo | Valor |
|---|---|
| Versão do DanOS | `<x.y.z ou x.y.z-rc.N>` |
| Tipo | Release / **Não é release** (build noturna importante, resultado parcial) |
| Hash SHA-256 da ISO | `<sha256>` |
| Nome do arquivo da ISO | `danos-<versão>-amd64.iso` |
| Commit ou tag | `<hash curto ou tag>` |
| Data dos testes | `AAAA-MM-DD` |
| Quem testou | `<nome ou usuário do GitHub>` |

> Resultado parcial: use este mesmo modelo, marque o tipo como "Não é release" e deixe `não executado` (com motivo) nos casos que não rodaram.

## Ambientes
Use as siglas de `07-testes.md`. Liste só os ambientes usados.

> **Privacidade:** nunca registre número de série, MAC, UUID de disco ou qualquer identificador único da máquina. Informe só modelo e versão de firmware. Ver #68.

| Sigla | Modelo (VM: hipervisor e versão; hardware: fabricante e modelo) | Firmware (OVMF, BIOS/UEFI e versão) | Observações |
|---|---|---|---|
| VM-UEFI | | | |
| VM-BIOS | | | |
| VM-SB | | | |
| VM-NOGPU | | | |
| HW-INTEL | | | |
| HW-AMD | | | |
| HW-NVIDIA | | | |

## Resultados

Legenda de **Resultado**: `passou`, `falhou` ou `não executado`.

- Em `falhou`, preencha a coluna **Issue** com o link da issue aberta.
- Em `não executado`, escreva o motivo em **Observações**.
- Em **Ambiente**, use a sigla onde o caso rodou.

> **Regra de release:** nenhum caso ligado a requisito de prioridade M (ver `docs/02-requisitos.md`) pode ficar `falhou`. A prioridade do caso é a do requisito da coluna "Requisito" em `07-testes.md`. Sem exceção, o release só sai com zero `falhou` em M.

### Build e boot (T-BLD)
| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-BLD-01 | | | | |
| T-BLD-02 | | | | |
| T-BLD-03 | | | | |
| T-BLD-04 | | | | |

### Instalador (T-INS)
| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-INS-01 | | | | |
| T-INS-02 | | | | |
| T-INS-03 | | | | |
| T-INS-04 | | | | |
| T-INS-05 | | | | |
| T-INS-06 | | | | |

### Aparência (T-APP)
| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-APP-01 | | | | |
| T-APP-02 | | | | |
| T-APP-03 | | | | |
| T-APP-04 | | | | |
| T-APP-05 | | | | |
| T-APP-06 | | | | |

### Ambiente de desenvolvimento (T-DEV)
| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-DEV-01 | | | | |
| T-DEV-02 | | | | |
| T-DEV-03 | | | | |
| T-DEV-04 | | | | |
| T-DEV-05 | | | | |

### Sistema (T-SYS)
| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-SYS-01 | | | | |
| T-SYS-02 | | | | |
| T-SYS-03 | | | | |
| T-SYS-04 | | | | |

### Dual boot e Secure Boot (T-BOOT)
Casos definidos em `docs/issues/dual-boot/19-n10-testes-ovmf.md`. Quando esses casos entrarem em `07-testes.md`, ele passa a ser a fonte.

| ID | Ambiente | Resultado | Observações | Issue |
|---|---|---|---|---|
| T-BOOT-01 | | | | |
| T-BOOT-02 | | | | |
| T-BOOT-03 | | | | |
| T-BOOT-04 | | | | |
| T-BOOT-05 | | | | |
| T-BOOT-06 | | | | |
| T-BOOT-07 | | | | |

### Casos não executados
Repita aqui cada `não executado` com o motivo, para leitura rápida.

| ID | Motivo |
|---|---|
| | |

## Medições
Máquina de referência: `<modelo, CPU, RAM, disco, firmware>` (sem números de série nem MAC). Métodos e metas em `07-testes.md`.

| Medição | Requisito | Meta | Valor medido | Ambiente | Passou? | Observações |
|---|---|---|---|---|---|---|
| RAM em repouso (mediana de 3, `free -m`, coluna `used`) | RNF01 | menor que 700 MiB | | | | |
| Boot até a tela de login (mediana de 5, `systemd-analyze`) | RNF03 | menor que 20 s | | HW-INTEL, SSD SATA | | |
| Fluidez com blur (p95 do tempo de quadro, 30 s) | RNF04 | menor que 16,7 ms (60 fps) | | HW-INTEL | | Informar a ferramenta usada (ver issue H3). |
| Tamanho da ISO | RNF02 | menor que 3,5 GiB | | | | |

## Problemas conhecidos
Liste o que o usuário precisa saber ao instalar esta versão. Isto alimenta o anúncio do release (`08-releases.md`, passo 8).

| Problema | Impacto | Contorno | Issue |
|---|---|---|---|
| | | | |

## Conclusão
- Casos `falhou` de prioridade M: `<número, deve ser 0 para release>`
- Casos `não executado`: `<número, com motivos acima>`
- Parecer: **Aprovado para release** / **Reprovado** / **Não é release**
