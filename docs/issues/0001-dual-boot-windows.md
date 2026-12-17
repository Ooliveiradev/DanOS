# 0001: Dual boot nativo com Windows (opcional)

**Status:** futuro, sem data. **Requisito:** RF90.

## Motivação
Programas como o Valorant não rodam no Linux, nem em VM. O anticheat Vanguard roda no kernel do Windows e exige TPM 2.0 e Secure Boot. Quem quiser jogar precisa de Windows instalado em disco, ao lado do DanOS.

## Escopo proposto
1. Assistente opcional no instalador que:
   - detecta se já existe Windows no disco e o preserva;
   - se não existir, reparticiona o disco (reduzindo uma partição, com backup e confirmação) e reserva espaço para o Windows.
2. Bootloader (GRUB com shim assinado) que lista DanOS e Windows e mantém Secure Boot válido.
3. Guia para obter a ISO oficial da Microsoft e ativar com a licença do próprio usuário.
4. Opção de montar a partição do Windows como somente leitura no DanOS.

## Fora de escopo
- Distribuir ou ativar o Windows.
- Qualquer contorno do Vanguard.

## Riscos
- Reparticionamento pode causar perda de dados. Exige confirmação explícita e testes em VM e hardware real.
- Secure Boot e TPM variam por fabricante.
- Windows Update pode sobrescrever o bootloader. Mitigar com entrada UEFI própria e ferramenta de reparo.

## Pré-requisitos
RF03 (instalador), RF05 (Secure Boot), RF04 (LUKS compatível com dual boot).
