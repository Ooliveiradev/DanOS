---
key: E7
size: M
---
**Épico:** {{EE}}
**Dependências:** {{E2}}, {{E4}}

## Problema
Muitos projetos e tutoriais assumem o comando `docker` e o `docker compose`. O DanOS usa Podman por padrão. É preciso oferecer compatibilidade sem sacrificar o tamanho da ISO e sem esconder uma diferença de segurança importante.

## Dados verificados (Ubuntu 26.04)
- `podman-docker` **conflita** com `docker.io` e `docker-ce-cli`. Os dois não coexistem.
- `docker.io` (29.1.3): 131 MiB. `docker-compose-v2`: 64 MiB. `docker-buildx`: 68 MiB. Soma de cerca de 262 MiB, só dos pacotes diretos.
- `podman-docker` recomenda `docker-compose` (a versão antiga em Python), que **não existe** no 26.04. `podman-compose` existe (1.5.0).
- O `distrobox` funciona com `podman` ou com `docker.io`.

## Opções
| Modo | O que o usuário tem | Custo |
|---|---|---|
| **A. Podman com compatibilidade** (padrão proposto) | `docker` como alias do Podman (`podman-docker`), `podman-compose` ou `podman compose` | pequeno |
| **B. Docker Engine** (opcional, sob demanda) | daemon do Docker, `docker compose`, `buildx` | cerca de 262 MiB |

A troca A para B remove `podman-docker` e instala `docker.io` com `docker-compose-v2` e `docker-buildx`.

## Especificação
- **Padrão (A):** `podman-docker` instalado, `podman-compose` disponível sob demanda ({{E4}}). Testar o fluxo `docker compose up` com um projeto de exemplo.
- **Sob demanda (B):** `danos-dev install docker`, que faz a troca de forma atômica e reversível.
- **Aviso de segurança em B:** adicionar o usuário ao grupo `docker` concede, na prática, privilégio de root. O comando deve **avisar e pedir confirmação** e documentar a alternativa rootless.
- **Diferenças documentadas:** rede, volumes, `docker.sock`, `host.docker.internal`, ferramentas que exigem o daemon (por exemplo, Testcontainers). Link para o guia.
- **Sem os dois ao mesmo tempo.** A ferramenta verifica o conflito antes de instalar.

## Tarefas
- [ ] Teste do modo A com um `compose.yaml` com banco e aplicação
- [ ] Implementar a troca A para B e B para A em `danos-dev`
- [ ] Texto de aviso do grupo `docker`
- [ ] Documentar diferenças e problemas conhecidos

## Critérios de aceite
- [ ] `docker run hello-world` funciona no modo A (via Podman) em usuário novo
- [ ] A troca para o modo B não deixa pacotes conflitantes e é reversível
- [ ] O aviso de segurança aparece antes de adicionar ao grupo `docker`
