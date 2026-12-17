---
key: F2
size: M
---
**Épico:** {{EF}}
**Dependências:** {{A1}}

## Problema
Um desktop não precisa aceitar conexões de entrada. Um firewall com política padrão negando entrada reduz risco, desde que não quebre o dia a dia (compartilhamento local, contêineres, VPN).

## Dados verificados (24.04 e 26.04)
Existem: `ufw` (0.36.2, componente `main`), `gufw`, `firewalld`, `nftables` e `plasma-firewall` (5.27 e 6.6), o módulo do KDE nas Configurações do Sistema. Docker (`docker.io`) manipula regras do `iptables` e **contorna** o `ufw` ao publicar portas. Isso é relevante para {{E7}}.

## Escopo
Firewall ativo por padrão, simples de entender e com interface nas Configurações.

## Especificação
- **Ferramenta:** `ufw` com a interface `plasma-firewall`. `firewalld` fica de fora, para não ter dois sistemas.
- **Política padrão:** entrada negada, saída permitida, tráfego local permitido. Configurar em `/etc/ufw/ufw.conf` (`ENABLED=yes`) e `/etc/default/ufw`, e habilitar o serviço no sistema instalado. **Confirmar** os arquivos e chaves na versão da base.
- **Portas abertas por padrão: nenhuma.** Teste: na imagem, `ss -tulpn` não mostra serviços escutando fora de `localhost`, exceto os documentados.
- **Descoberta de rede (mDNS e impressoras):** só abrir se um serviço que precise disso for instalado ({{G3}}).
- **Contêineres:** Podman rootless usa rede em espaço de usuário e não depende de regras de encaminhamento. Para Docker ({{E7}}), documentar que publicar portas ignora o `ufw`.
- **VPN e Wi-Fi:** verificar que perfis do NetworkManager não são bloqueados.
- **Interface:** `plasma-firewall` com explicação em pt-BR de cada regra.

## Tarefas
- [ ] Configurar `ufw` e habilitar no primeiro boot (sem exigir rede)
- [ ] Teste de portas abertas na imagem recém-instalada
- [ ] Incluir `plasma-firewall` e verificar que gerencia o `ufw`
- [ ] Testar VPN, Wi-Fi, impressão e contêineres com o firewall ligado
- [ ] Documentar como liberar uma porta e o caso do Docker

## Critérios de aceite
- [ ] `ufw status` ativo, entrada negada, logo após a instalação
- [ ] Nenhuma porta escutando fora de `localhost` por padrão
- [ ] VPN, Wi-Fi e Podman funcionam com o firewall ligado
