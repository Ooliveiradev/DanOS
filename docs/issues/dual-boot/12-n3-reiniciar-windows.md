---
key: N3
parent: EJ
title: App e atalho "Reiniciar no Windows" (BootNext)
labels: type: feature | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF90
**Dependências:** {{J3}}, {{N4}}

## Contexto
É a parte "rica" que a Arquitetura 2 prometia, mas feita dentro do desktop em vez de um Linux de pré-boot. O usuário escolhe reiniciar no Windows pela interface do Plasma, e o firmware inicia o Windows diretamente, sem passar pelo menu do GRUB.

## Especificação

### Mecanismo
A variável UEFI `BootNext` vale para **um único boot**. O firmware a consome e depois volta à `BootOrder` normal.
1. Localizar a entrada do Windows: `efibootmgr` com descrição "Windows Boot Manager" (número `Boot####`).
2. Gravar `BootNext` com `efibootmgr --bootnext ####`.
3. Reiniciar com `systemctl reboot`.
Se `efibootmgr` não encontrar a entrada, cair para `grub-reboot` com a entrada `danos-windows` ({{J3}}), com `GRUB_DEFAULT=saved`.

### Privilégios
Escrever em `efivarfs` exige root. Usar um *helper* privilegiado e uma ação do **polkit**:
- `/usr/libexec/danos-reboot-to` aceita apenas `windows` ou `firmware`, valida a entrada e executa os dois comandos.
- Ação `org.danos.reboot-to` com `allow_active=yes` para o usuário local logado, sem pedir senha.
- Nenhum argumento livre chega ao `efibootmgr`.

### Interface
- Entrada **"Reiniciar no Windows"** no menu de desligar do Plasma (ação de lançador) e no KRunner.
- Diálogo: "Salve seu trabalho. O computador vai reiniciar agora no Windows." com Cancelar e Reiniciar.
- Opção "Reiniciar no firmware (UEFI)" via `systemctl reboot --firmware-setup`.
- Aparece **somente** quando uma entrada do Windows existe.

### Dentro do Windows (opcional, documentado)
Mostrar como criar um atalho no Windows que muda a próxima inicialização para o DanOS (`bcdedit /set {fwbootmgr} bootsequence {GUID}`). Apenas documentação, não instalamos nada no Windows.

## Tarefas
- [ ] Helper `danos-reboot-to` e ação polkit com testes
- [ ] Entrada no menu do Plasma e no KRunner
- [ ] Ocultar quando não há Windows
- [ ] Testes em VM com OVMF ({{N10}}) e em hardware real
- [ ] Documentar em `docs/09-guia-usuario.md`

## Critérios de aceite
- [ ] Um clique reinicia direto no Windows, uma única vez
- [ ] O boot seguinte volta ao menu normal do DanOS
- [ ] Sem Windows instalado, a opção não aparece
- [ ] O helper rejeita qualquer argumento fora da lista

## Segurança
O helper é a parte privilegiada. Deve ter lista fechada de ações, sem *shell*, sem interpolação de entrada, e `shellcheck` limpo.
