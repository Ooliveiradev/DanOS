---
key: EJ
issue: 10
title: [Épico] Dual boot opcional com Windows
labels: type: epic | area: installer | priority: low
milestone: 4
---
Permitir que o DanOS conviva com o Windows no mesmo computador, sem abrir mão do Secure Boot nem do TPM. O motivo principal é o Valorant: o anticheat Vanguard roda no kernel do Windows e exige UEFI com Secure Boot ativo, e não roda em Linux nem em VM.

## Decisão de arquitetura (ADR 0001)
Registro completo em `docs/decisoes/0001-dual-boot-boot-e-secure-boot.md`.

**Escolhida: Arquitetura 3.** Cadeia assinada padrão do Ubuntu (`shim` assinado pela Microsoft, depois GRUB assinado pelo Ubuntu), com *chainload* direto do `bootmgfw.efi` do Windows. O DanOS **não** se torna dono do Secure Boot. As chaves `PK`, `KEK` e `db` continuam as do fabricante e da Microsoft.

**Descartadas como ponto de partida:**
- **Arquitetura 1 (app `.efi` próprio):** exige chaves próprias para ser carregado sob Secure Boot, ou um caminho de assinatura que ainda não existe. Alto custo de manutenção para o mesmo resultado do GRUB.
- **Arquitetura 2 (Mini-Linux pré-boot com `BootNext`/`kexec`):** adiciona um reboot e um segundo Linux para assinar e atualizar. O `kexec` não inicia o Windows. A UI rica que ela entregaria já existe no desktop (ver {{N3}}).

**Por que não assumir as chaves do Secure Boot:**
- Atualizações de `db`/`dbx` do Windows são assinadas por uma KEK da Microsoft. Trocar a `PK` impede essas atualizações, e a Microsoft está migrando as assinaturas da CA 2011 para a CA 2023 em 2026.
- Alterar as chaves muda as medições do TPM e pode disparar a recuperação do BitLocker.
- Entrar em *Setup Mode* afasta a maioria dos usuários e alguns firmwares reagem mal a chaves próprias.
- Há relatos de comunidade de erros do Vanguard (`VAN STATUS_SB_POLICY`) em máquinas com chaves personalizadas. Não são confirmados, e por isso não apostamos o produto nisso.

## Princípios
1. Nunca apagar nem reformatar dados do Windows sem confirmação explícita e resumo claro.
2. Nunca modificar a ESP do Windows além do necessário, e preferir ESP própria quando houver espaço.
3. Secure Boot e TPM continuam válidos para o Windows depois da instalação do DanOS.
4. Opcional: nada disso aparece para quem instala só o DanOS.
5. O que não pudermos testar em hardware real é documentado como não validado.

## Fora de escopo
- Distribuir, ativar ou modificar o Windows.
- Qualquer contorno ou ocultação do Vanguard ou de outro anticheat.
- Suporte a Windows em máquinas BIOS/MBR (Vanguard exige UEFI/GPT).

## Ordem sugerida
1. {{J1}} especificação e fluxos, {{N4}} detecção de discos.
2. {{N7}} certificados 2011/2023 e {{D5}} Secure Boot (v0.2), {{N2}} tema do GRUB (v0.2).
3. {{J3}} entrada do Windows no GRUB, {{N10}} testes automatizados em OVMF.
4. {{J2}} redimensionamento, {{N5}} BitLocker, {{N13}} acesso somente leitura.
5. {{N3}} Reiniciar no Windows, {{J5}} reparo, {{J4}} e {{N12}} documentação.
6. {{N6}} validação com Windows e Vanguard em hardware real.
7. Opcionais: {{N8}} chaves próprias, {{N9}} bootloader alternativo.
