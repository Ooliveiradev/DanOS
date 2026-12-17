---
key: J1
issue: 85
parent: EJ
title: Especificar o assistente de dual boot e registrar a decisão de arquitetura
labels: type: docs | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF90, RF05

## Contexto
O assistente é a parte do instalador que decide como o DanOS e o Windows dividem o disco e o bootloader. Antes de qualquer código é preciso fixar fluxos, telas e casos de erro. A decisão de usar a cadeia `shim` + GRUB (Arquitetura 3) está no ADR 0001.

## Especificação

### Cenários de instalação
| ID | Cenário | Ação do instalador |
|---|---|---|
| C1 | Windows já instalado no mesmo disco, com espaço livre | Instalar o DanOS no espaço livre e adicionar a entrada do Windows. |
| C2 | Windows já instalado e sem espaço livre | Oferecer redimensionar ({{J2}}), com todas as proteções. |
| C3 | Windows em **outro disco** (o "Disco X") | Instalar o DanOS no disco escolhido e apontar para a ESP do disco do Windows ({{N4}}). |
| C4 | Sem Windows, usuário quer instalar depois | Deixar espaço reservado e a entrada do Windows para ser criada depois ({{J5}}). |
| C5 | Disco em BIOS/MBR | Não oferecer dual boot com Windows. Explicar que Vanguard exige UEFI/GPT. |

### Fluxo do assistente (telas)
1. **Detecção:** lista discos e partições, marca sistemas Windows encontrados e o estado do Secure Boot (`mokutil --sb-state`).
2. **Escolha do cenário** entre C1 a C4, com explicação curta de cada.
3. **Verificações de segurança** (BitLocker, hibernação, integridade do NTFS), ver {{J2}} e {{N5}}.
4. **Resumo** com cada operação em disco, em ordem, e o espaço que cada sistema terá.
5. **Confirmação explícita**, digitando o nome do disco quando houver redimensionamento.
6. **Instalação** com log em `/var/log/danos-installer/`.
7. **Tela final:** orienta a testar os dois sistemas e como usar {{N3}}.

### Casos de erro
Disco com BitLocker ativo, Windows hibernado ou com *Fast Startup*, NTFS sujo, ESP cheia, disco removível, queda de energia durante o redimensionamento. Cada caso tem mensagem em pt-BR, ação sugerida e a opção de cancelar sem alterar nada.

## Tarefas
- [ ] Escrever o ADR `docs/decisoes/0001-dual-boot-boot-e-secure-boot.md`
- [ ] Desenhar o fluxo de telas e os textos (pt-BR e en-US)
- [ ] Definir o formato do log e o que fica registrado
- [ ] Mapear cada cenário a um caso de teste em `docs/07-testes.md`
- [ ] Revisão por alguém que já teve problema de boot com dual boot

## Critérios de aceite
- [ ] ADR aprovado e mesclado
- [ ] Cinco cenários e os casos de erro documentados
- [ ] Cada tarefa dos filhos do épico referencia um cenário
