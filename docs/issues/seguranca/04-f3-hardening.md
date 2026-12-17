---
key: F3
size: M
---
**Épico:** {{EF}}
**Dependências:** {{A1}}

## Problema
O Ubuntu já vem com padrões razoáveis (AppArmor, atualizações de segurança). O trabalho do DanOS é **não enfraquecer** esses padrões, ajustar o que ajuda a quem desenvolve e medir o resultado, sem afirmar mais do que se prova.

## Dados verificados
Existem nas duas bases: `apparmor` e `apparmor-utils` (4.0 e 5.0), `lynis` (3.0.9 e 3.1.6), `debsums`, `needrestart`, `unattended-upgrades`. Existem também `aide`, `rkhunter`, `fail2ban` e `clamav`, mas **não** fazem sentido por padrão em um desktop leve.

## Escopo
1. Linha de base de segurança, medida com `lynis`.
2. Política de **user namespaces** (decisão de segurança, ver abaixo).
3. Serviços e superfície mínima.
4. Pequenos ajustes de `sysctl` justificados.

## Política de user namespaces
O Ubuntu restringe a criação de user namespaces por processos sem privilégio, via AppArmor. Isso protege contra uma classe de ataques de escalonamento local, mas quebra Podman, Docker rootless e alguns apps em sandbox. **Decisão proposta:** manter a restrição **ativa** e conceder permissão por **perfil AppArmor por binário** (Podman, Buildah, `bwrap` do Flatpak e navegadores que precisem), em vez de desligar a sysctl para o sistema todo. Implementação na {{E2}}. Esta issue registra a política e os testes.

## Especificação
- **Medição:** rodar `lynis audit system` na imagem recém-instalada e registrar o índice e os avisos. Meta: não piorar a linha de base do Ubuntu. Qualquer item "corrigido" precisa de justificativa e de teste de que nada quebrou.
- **Serviços:** inventário de unidades `systemd` ativas e das portas ouvindo. Nenhum servidor de rede ativo por padrão (sem `sshd`).
- **Contas:** root sem senha de login interativo, usuário no grupo `sudo`, sem login automático no sistema instalado ({{B8}}).
- **`sysctl`:** só ajustes com benefício claro e sem quebrar ferramentas de desenvolvimento (por exemplo, depuradores que usam `ptrace`). Cada ajuste em arquivo comentado em `/etc/sysctl.d/`.
- **Atualizações:** de segurança, com consentimento ({{B6}}).
- **Sem antivírus e sem fail2ban por padrão**, para manter a leveza. Documentar como instalar.

## Tarefas
- [ ] Rodar o `lynis` e registrar a linha de base
- [ ] Inventário de serviços e portas
- [ ] Registrar a política de user namespaces e os testes de Podman e Flatpak
- [ ] Decidir e documentar os ajustes de `sysctl`
- [ ] Repetir o `lynis` depois dos ajustes e comparar

## Critérios de aceite
- [ ] Relatório do `lynis` antes e depois anexado
- [ ] Nenhum serviço de rede ativo por padrão, fora os documentados
- [ ] Podman rootless e apps Flatpak funcionam com a restrição de user namespaces ativa
