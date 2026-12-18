---
key: CF27
parent: ECF
title: Página Energia e bateria
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefa RF26-19), RNF01
**Dependências:** {{CF22}}

## Problema
Em notebooks, o modo de energia, o tempo para apagar a tela e suspender, e o estado da bateria estão entre as opções mais usadas. No KDE ficam no `powerdevil` e no Centro de Informações. O app precisa de uma página só, sem terminal.

## Dados verificados
- **[V]** `kcm_powerdevilprofilesconfig` (`powerdevil` 4:6.6.4, atualizado em `resolute-updates` para 6.6.7) e `kcm_energyinfo` (`kinfocenter`, em `kcms/`) existem. `kcm_mobile_power` também existe, mas é do Plasma Mobile.
- **[NV]** Perfil de energia: serviço `power-profiles-daemon` ou equivalente presente na ISO; UPower para o estado da bateria. A lista de pacotes da ISO (`desktop.list.chroot`) traz `kde-plasma-desktop` (que depende do `powerdevil`, **[NV]**); `power-profiles-daemon` e UPower: conferir no manifesto.
- **[NV]** Se `kcm_powerdevilprofilesconfig` carrega no shell ({{CF21}}).
- RNF01 (RAM em repouso abaixo de 700 MiB) e H1 (desempenho): a página não pode manter processo residente.

## Escopo
Perfil de energia (desempenho, equilibrado, economia), tempo para desligar a tela e suspender (na tomada e na bateria), ação ao fechar a tampa e ao apertar o botão de energia, nível e saúde da bateria.

## Fora de escopo
Sensores de temperatura e ventoinhas, limite de carga por fabricante, hibernação (depende de swap e do instalador).

## Especificação
- **Caminho preferido:** hospedar `kcm_powerdevilprofilesconfig` e `kcm_energyinfo` se carregarem; **plano B:** página própria com `powerdevil` (D-Bus e `KConfig`) e UPower.
- **Em desktop sem bateria**, a seção Bateria mostra "Sem bateria" e a página continua útil (perfil, suspensão).
- **Hibernar ou desligar pela página** nunca acontece sem confirmação.
- Textos por `i18n()` em pt-BR e en-US; sem terminal.

## Tarefas
- [ ] Decidir hospedar ou própria, por seção, com base no {{CF21}}
- [ ] Perfil de energia e tempos de tela e suspensão
- [ ] Tampa e botão de energia
- [ ] Bateria: nível, saúde, estado de carga, "Sem bateria"
- [ ] Entradas de busca, textos e teclado

## Critérios de aceite
- [ ] Escolher "Economia" muda o perfil ativo, confirmado por leitura independente (RF26-19)
- [ ] Mudar o tempo para suspender grava no `powerdevil` e persiste depois de reiniciar o serviço (teste)
- [ ] Em VM sem bateria, a página mostra "Sem bateria" e nenhum erro
- [ ] Com UPower simulado, nível e saúde exibidos coincidem com os valores simulados (teste)
- [ ] Nenhum processo do app fica residente depois de fechar a janela
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Aparência do indicador de bateria e dos perfis; textos de cada perfil.

## Riscos
- Comportamento de suspensão varia por hardware (não testável em VM). Mitigação: roteiro ao dono em notebook real.
- Perfil de energia exigir pacote que a ISO não tem. Mitigação: seção "indisponível" com a razão; pergunta 7 do épico.
