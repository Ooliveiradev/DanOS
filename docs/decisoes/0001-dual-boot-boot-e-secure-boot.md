# ADR 0001: Estratégia de boot e Secure Boot para dual boot com Windows

- **Status:** aceito
- **Data:** 2026-12
- **Épico:** dual boot opcional com Windows (`docs/issues/dual-boot/`)

## Contexto
Alguns programas, como o Valorant, só funcionam no Windows. O anticheat Vanguard exige UEFI com Secure Boot ativo. O DanOS quer oferecer, de forma opcional, um dual boot nativo com o Windows em que os dois sistemas nunca rodam juntos (desempenho 100% nativo).

Foram avaliadas duas arquiteturas e uma terceira.

| Opção | Resumo |
|---|---|
| 1. App UEFI próprio (`.efi`) | Menu escrito em Rust/C, que inicia o Linux e o Windows por *chainload*, sob chaves de Secure Boot do DanOS. |
| 2. Mini-Linux de pré-boot | Um Linux mínimo mostra o menu. O Windows inicia via `BootNext` e reboot, o Linux via `switch_root` ou `kexec`. |
| 3. Cadeia assinada padrão + menu temático | `shim` (Microsoft) → GRUB (Canonical) → kernel assinado, com *chainload* do `bootmgfw.efi`. Chaves do firmware intactas. |

## Decisão
Adotamos a **opção 3**.

1. O DanOS **não** se torna dono do Secure Boot. `PK`, `KEK`, `db` e `dbx` continuam sendo os do fabricante e da Microsoft.
2. Boot padrão com `shim-signed` e `grub-efi-amd64-signed`, instalados com `--uefi-secure-boot`.
3. A entrada do Windows é gerada pelo DanOS (`/etc/grub.d/40_danos_windows`) a partir de dados guardados pelo instalador, sem depender do `os-prober`.
4. O visual vem de um tema do GRUB com identidade DanOS.
5. A experiência de escolha rica fica no desktop: app "Reiniciar no Windows", baseado em `BootNext`.
6. O modo de chaves próprias com `sbctl` é opcional, desligado por padrão e **não suportado oficialmente** em dual boot.

## Motivos
- **Atualizações do Windows:** as atualizações de `db`/`dbx` são assinadas pela KEK da Microsoft. Substituir a `PK` as impede. Isso pesa durante a migração das CAs de 2011 para 2023 ([orientação da Microsoft](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/linux-distribution-guidance-handling-2023keys?view=windows-11)).
- **BitLocker e TPM:** mudar as chaves altera o PCR 7 e pode exigir a chave de recuperação.
- **Alcance:** chaves próprias exigem *Setup Mode*, o que afasta a maioria dos usuários, e alguns firmwares reagem mal.
- **Vanguard:** há relatos de comunidade de erros com chaves personalizadas. Não confirmados oficialmente, e por isso não dependemos deles.
- **Custo:** a opção 3 só mantém tema e configuração. A opção 1 exige bootloader próprio e assinatura. A opção 2 exige manter um segundo Linux assinado e atualizado, soma um reboot e o `kexec` não inicia o Windows.

## Consequências
- Positivas: funciona em PCs comuns, sem etapa manual no firmware. Windows continua se atualizando. Manutenção baixa.
- Negativas: visual do menu limitado ao que o GRUB permite (sem blur em tempo real, fundo pré-renderizado).
- Dependência: a transição das CAs Microsoft 2011/2023 afeta quais `shim` iniciam em cada firmware. Tratada em issue própria.

## Alternativas rejeitadas como ponto de partida
- **Arquitetura 1:** reconsiderável se o GRUB virar limite real. Gatilhos e opções na issue de bootloader alternativo.
- **Arquitetura 2:** o ganho (UI rica, Wi-Fi, gestão de chaves no pré-boot) já existe no desktop e na ISO live, e não compensa o segundo sistema e o reboot extra.

## Pontos a ajustar na análise original
- O `db` deve conter os certificados Microsoft de 2011 **e** de 2023, porque gerenciadores de boot e `shim` já instalados ainda usam a geração antiga.
- O `kexec` não serve para iniciar o Windows.

## Itens a validar
- Comportamento do Vanguard e do BitLocker após instalar o DanOS: validado só em hardware real (protocolo no épico).
- Quais CAs assinam o `shim` do Ubuntu na base escolhida.
