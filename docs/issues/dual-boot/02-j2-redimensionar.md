---
key: J2
issue: 86
parent: EJ
title: Redimensionar a partição do Windows com segurança
labels: type: feature | area: installer | priority: low
milestone: 4
size: L
---
**Épico:** {{EJ}}
**Requisitos:** RF90
**Dependências:** {{J1}}, {{N4}}, {{N5}}, {{N13}}

## Contexto
Reduzir a partição NTFS do Windows é a operação com maior risco de perda de dados de todo o projeto. A regra é: na dúvida, não fazer, e orientar o usuário a reduzir a partição pelo próprio Windows.

## Especificação

### Pré-condições (todas obrigatórias)
O instalador **recusa** redimensionar se qualquer uma falhar:
| Verificação | Como | Se falhar |
|---|---|---|
| Partição não está com BitLocker | `blkid` com tipo `BitLocker` ou assinatura `-FVE-FS-` no setor de boot ({{N5}}) | Orientar a suspender ou desativar o BitLocker no Windows e ter a chave de recuperação. |
| Windows não está hibernado nem com *Fast Startup* | Tentar montar somente leitura e checar `hiberfil.sys`, flag de hibernação do NTFS | Orientar a desligar completamente (`shutdown /s /f /t 0`) e desativar o Fast Startup ({{N13}}). |
| NTFS limpo | `ntfsresize --info --force` e `ntfsfix -n` | Orientar rodar `chkdsk /f` no Windows. |
| Espaço mínimo calculado | Saída de `ntfsresize --info` (tamanho mínimo) mais margem de 20% | Mostrar o máximo possível de redução. |
| Disco saudável | SMART (`smartctl -H`) | Avisar e pedir confirmação extra. |
| Alimentação estável | Em notebook, exigir bateria acima de 50% ou na tomada | Bloquear. |

### Execução
- Usar o módulo de particionamento do Calamares (KPMcore), que chama `ntfsresize`.
- Ordem: simular (`ntfsresize --no-action`), mostrar o resultado, confirmar, executar.
- Reduzir apenas o necessário. Alinhar a nova partição a 1 MiB.
- Reservar espaço mínimo para o DanOS (20 GiB) e, opcionalmente, um espaço de dados compartilhado.
- Registrar tabela de partições antes e depois (`sfdisk -d`) e salvar o backup em `/var/log/danos-installer/` e no pendrive live, se houver espaço.

### Alternativa recomendada na tela
Mostrar o passo a passo para reduzir o volume pelo **Gerenciamento de Disco do Windows**, que lida melhor com arquivos imóveis. O assistente só redimensiona sozinho quando o usuário insiste e todas as pré-condições passam.

### Recuperação
Se o processo for interrompido, `danos-boot-repair` ({{J5}}) e a documentação ensinam a restaurar a tabela salva com `sfdisk`, e a rodar `chkdsk` no Windows.

## Tarefas
- [ ] Biblioteca de verificações (BitLocker, hibernação, NTFS sujo, espaço, SMART)
- [ ] Integrar com o Calamares (KPMcore) com *dry-run*
- [ ] Backup da tabela de partições e do log
- [ ] Mensagens e orientação passo a passo em pt-BR
- [ ] Testes em VM com Windows 10 e 11 (swtpm e OVMF), incluindo falhas induzidas
- [ ] Teste em hardware real com disco sacrificável

## Critérios de aceite
- [ ] Nenhuma perda de dados em 20 execuções consecutivas na VM, incluindo interrupção forçada (kill do processo e queda de energia simulada)
- [ ] Recusa correta em cada pré-condição que falha
- [ ] Windows inicia normalmente e o `chkdsk` não aponta erros

## Riscos
- Interrupção durante `ntfsresize` pode corromper o volume. Mitigação: backup, bateria, aviso e a alternativa pelo Windows.
- Arquivos imóveis limitam a redução. Mitigação: mostrar o máximo possível e sugerir desfragmentar no Windows.

## Fora de escopo
Redimensionar partições com BitLocker ou Storage Spaces. Mover ou redimensionar a ESP ou a partição de recuperação do Windows.
