---
key: N12
parent: EJ
title: Guia de solução de problemas de dual boot
labels: type: docs | area: installer | priority: low | good first issue
milestone: 4
size: S
---
**Épico:** {{EJ}}
**Dependências:** {{J5}}

## Contexto
Quando o dual boot falha, o usuário costuma estar sem nenhum dos dois sistemas. O guia precisa funcionar de outro computador, no celular ou impresso.

## Conteúdo (`docs/guia-dual-boot.md`, seção Problemas)
| Sintoma | Causa provável | O que fazer |
|---|---|---|
| Vai direto para o Windows, sem menu | Windows Update reordenou o boot | Entrar no firmware, escolher "DanOS" como primeiro, ou rodar `danos-boot-repair` pela ISO live ({{J5}}). |
| "Security Violation" ou "Invalid signature" ao iniciar | `shim` não aceito pelo firmware (CA 2023, {{N7}}) ou Secure Boot com chaves próprias | Atualizar o firmware e o `db`. Conferir a matriz de compatibilidade. |
| Tela azul pedindo senha MOK | Módulo de terceiros (NVIDIA) precisa ser enrolado | Seguir o passo a passo do MokManager ({{D5}}). |
| Windows pede a chave de recuperação do BitLocker | Medições do TPM mudaram | Usar a chave de recuperação. Não repetir a ação que causou ({{N5}}). |
| Windows não aparece no menu | Detecção falhou ou disco ausente | Reconectar o disco e rodar `sudo update-grub`. Conferir `/etc/danos/boot.conf` ({{N4}}). |
| Valorant não abre (códigos VAN 9003 e similares) | Secure Boot ou TPM desativados no firmware | Ativar no firmware e verificar no `msinfo32`. |
| Arquivos do Windows em modo somente leitura | Fast Startup ativo | Desativar o Fast Startup no Windows ({{N13}}). |
| Hora errada em um dos sistemas | Windows usa hora local no relógio de hardware, Linux usa UTC | `timedatectl set-local-rtc 1` ou ajustar o Windows para UTC (explicar prós e contras). |

Também: como entrar no firmware, como fazer o *boot* pela ISO live, como restaurar a tabela de partições salva ({{J2}}).

## Tarefas
- [ ] Escrever a seção e testar cada solução
- [ ] Versão imprimível (PDF) e em en-US

## Critérios de aceite
- [ ] Cada linha da tabela foi reproduzida e resolvida em VM ou hardware
