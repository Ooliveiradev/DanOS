# 0001: Dual boot nativo com Windows (opcional)

**Status:** especificado, sem data. **Requisito:** RF90. **Épico:** #10.

## Motivação
Programas como o Valorant não rodam no Linux, nem em VM. O anticheat Vanguard roda no kernel do Windows e exige UEFI com Secure Boot ativo. Quem quiser jogar precisa de Windows instalado em disco, ao lado do DanOS.

## Decisão
Cadeia assinada padrão do Ubuntu (`shim` → GRUB), com *chainload* do `bootmgfw.efi` do Windows, **sem** alterar as chaves do Secure Boot. Detalhes, motivos e alternativas rejeitadas em [`../decisoes/0001-dual-boot-boot-e-secure-boot.md`](../decisoes/0001-dual-boot-boot-e-secure-boot.md).

## Especificações
Cada item abaixo é uma issue, com o texto completo em [`dual-boot/`](dual-boot/):

| Tema | Issue |
|---|---|
| Fluxos e decisão | #85 |
| Redimensionar a partição do Windows | #86 |
| GRUB com `shim` listando o Windows | #87 |
| Guia para obter o Windows | #88 |
| Reparo do bootloader | #89 |
| Secure Boot do DanOS | #49 |
| Matriz de hardware | #94 |
| Tema do GRUB | #95 |
| "Reiniciar no Windows" | #96 |
| Detecção do Windows e da ESP | #97 |
| BitLocker e TPM | #98 |
| Validação com Vanguard em hardware real | #99 |
| CAs Microsoft 2011 e 2023 | #100 |
| Chaves próprias (opcional) | #101 |
| Bootloader alternativo | #102 |
| Testes de boot em OVMF | #103 |
| Partição de dados compartilhada | #104 |
| Solução de problemas | #105 |
| Acesso seguro aos arquivos do Windows | #106 |

## Fora de escopo
- Distribuir ou ativar o Windows.
- Qualquer contorno do Vanguard ou de outro anticheat.
- Dual boot em máquinas BIOS/MBR.

## Riscos
- Reparticionamento pode causar perda de dados. Exige confirmação explícita e testes em VM e hardware real.
- Secure Boot, TPM e as CAs Microsoft 2011/2023 variam por fabricante e versão de firmware.
- O Windows Update pode reordenar o boot. Mitigado por `danos-boot-repair` (#89).
