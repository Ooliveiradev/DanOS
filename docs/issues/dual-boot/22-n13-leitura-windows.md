---
key: N13
parent: EJ
title: Acesso seguro aos arquivos do Windows (somente leitura e Fast Startup)
labels: type: feature | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF90
**Dependências:** {{N4}}

## Contexto
Com o *Fast Startup* (hibernação híbrida) o Windows deixa o NTFS em estado sujo ao "desligar". Montar essa partição em modo leitura e escrita a partir do Linux pode corromper dados. O Windows também pode ser hibernado de verdade.

## Especificação
- **Padrão: montar a partição do Windows somente leitura**, sob demanda, pelo gerenciador de arquivos (udisks2), com `ro,nosuid,nodev,noexec`.
- Detectar Fast Startup ou hibernação (`hiberfil.sys` presente e *flag* de NTFS sujo/hibernado). Quando detectar:
  - manter somente leitura;
  - mostrar um aviso curto: "O Windows não foi desligado por completo. Para editar arquivos aqui, desligue o Windows com Shift + Desligar ou desative o Fast Startup".
- Driver: `ntfs3` do kernel, com `ntfs-3g` como alternativa.
- Opcional e explícito: botão "Montar com escrita", que só aparece se o NTFS estiver limpo e mostra o risco.
- Nunca montar partições com BitLocker. Oferecer o fluxo `dislocker` só como opção avançada, documentada.

## Tarefas
- [ ] Regra udisks2/polkit para somente leitura por padrão
- [ ] Detector de hibernação e de NTFS sujo
- [ ] Mensagens no Dolphin e documentação
- [ ] Testes com NTFS limpo, sujo e hibernado (imagens preparadas)

## Critérios de aceite
- [ ] Partição hibernada nunca é montada com escrita
- [ ] Arquivos do Windows legíveis no Dolphin sem acesso root
- [ ] Verificado por `chkdsk` no Windows depois dos testes
