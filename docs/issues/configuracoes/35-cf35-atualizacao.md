---
key: CF35
parent: ECF
title: Página Atualização (verificar, instalar, histórico e opções)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefa RF26-33), RF35, RF33, RNF06
**Dependências:** {{CF22}}; {{D8}} para o snapshot antes de atualizar (opcional na primeira entrega)

## Problema
O RF35 pede atualizações pelo Discover, com aviso e sem reinício forçado. No app do Windows a página Windows Update é uma das mais usadas. O DanOS precisa de uma página só no app que verifique, instale e mostre o histórico de `.deb` e Flatpak, sem terminal.

## Dados verificados
- **[V]** `kcm_updates` (`kde-config-updates` 6.6.4, `resolute-updates` 6.6.7) existe; `plasma-discover` e `plasma-discover-backend-flatpak` estão em `iso/config/package-lists/desktop.list.chroot`.
- **[NV]** PackageKit como motor das atualizações do sistema; o arquivo de reinício necessário (`/var/run/reboot-required`) existe no Ubuntu **[NV]**, conferir.
- O arquivo `/var/log/apt/history.log` lista as operações do `apt` (somente leitura) **[NV]** quanto ao formato.
- RF33 e D8: snapshots Btrfs antes de atualizar dependem da ferramenta escolhida na {{D8}} e da {{CF19}}.

## Escopo
Verificar atualizações, instalar (sistema e Flatpak), estado e "reinício necessário", histórico, opções (instalar automaticamente ou avisar).

## Fora de escopo
Atualização de versão do sistema (de 26.04 para a seguinte), kernel mainline, repositórios de terceiros, canais de pré-lançamento.

## Especificação
- **Motor:** PackageKit para `.deb` e `flatpak` para Flatpak; a página não executa `apt` e não escreve `sources.list`.
- **Reinício:** nunca forçado (RF35). Se for necessário, mostra "Reinício necessário" e um botão "Reiniciar agora" com confirmação; o usuário decide quando.
- **Rede:** só o motor consulta os repositórios; a página não faz requisição própria nem abre link sozinha (RNF06).
- **Snapshot antes:** quando a {{CF19}} e a {{D8}} existirem, mostra "Snapshot antes de atualizar: ligado" e permite desligar; antes disso, a linha não aparece.
- **Privilégios:** `polkit`; o app nunca roda como administrador.
- **Histórico:** lê do PackageKit ou do registro do `apt` (somente leitura).
- Textos pt-BR e en-US; teclado completo; sem terminal.

## Tarefas
- [ ] Camada `UpdateBackend` sobre PackageKit e Flatpak, com simulação
- [ ] Verificar e instalar, com progresso
- [ ] Estado de reinício necessário
- [ ] Histórico e opções
- [ ] Snapshot antes (quando {{CF19}} e {{D8}} existirem)
- [ ] Entradas de busca e textos

## Critérios de aceite
- [ ] Com PackageKit simulado, "Verificar" lista as atualizações simuladas e "Instalar" as aplica, com progresso e resultado (RF26-33)
- [ ] Com `reboot-required` simulado, a página mostra "Reinício necessário" e **não** reinicia sozinha (teste)
- [ ] O histórico lista as atualizações aplicadas com data e nome
- [ ] A página não gera conexão de rede própria (captura em 60 s, só o motor)
- [ ] A página não executa como administrador (UID do processo)
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Disposição, texto dos avisos de reinício e das opções automáticas; se esta página substitui o Discover como atalho (pergunta 11 do épico).

## Riscos
- Atualização interrompida (bateria, rede). Mitigação: o PackageKit trata a transação; aviso de bateria baixa em notebook.
- Dependência da {{D8}}. Mitigação: a linha de snapshot só aparece quando existir.
- Dois lugares para atualizar (Discover e o app). Mitigação: a página usa o mesmo motor.
