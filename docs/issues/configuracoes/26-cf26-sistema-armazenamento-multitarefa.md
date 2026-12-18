---
key: CF26
parent: ECF
title: Página Sistema: Armazenamento, Multitarefa, Recuperação e Desenvolvedores
labels: type: feature | area: theme | priority: low
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefa RF26-18), RF23, RF33, RNF06
**Dependências:** {{CF22}}. A seção Recuperação aponta para {{CF19}} quando ela existir; a seção Desenvolvedores usa o `danos-dev` da {{E4}}.

## Problema
O app do Windows reúne em Sistema o uso de disco, a limpeza de temporários, as áreas de trabalho e a recuperação. No DanOS isso fica espalhado por módulos do KDE, ferramentas de disco e comandos. O usuário precisa ver o espaço usado e liberar espaço sem terminal.

## Dados verificados
- **[V]** `kcm_kwin_virtualdesktops`, `kcm_kwintabbox`, `kcm_kwinscreenedges` (`kwin-common` 4:6.6.4), `kcm_disks` (`plasma-disks`, em `kinfocenter/`) e `kcm_recentFiles` (QtWidgets) existem.
- **[NV]** API de uso de disco: `statvfs` e UDisks2; a lixeira do KDE é do KIO. Presença do UDisks2 na ISO: **a confirmar**.
- `danos-dev` (RF23) instala stacks de desenvolvimento sob demanda ({{E4}}, `docs/issues/dev/04-e4-danos-dev.md`).
- **[NV]** Histórico da área de transferência (Klipper) não tem KCM próprio. Opcional nesta issue.

## Escopo
Quatro seções: Armazenamento (uso por montagem, esvaziar lixeira, limpar cache do usuário), Multitarefa (áreas de trabalho virtuais, bordas de tela, alternador de janelas), Recuperação (atalho para Snapshots, {{CF19}}, e texto sobre reinstalar pelo instalador) e Para desenvolvedores (instalar e remover stacks pelo `danos-dev`).

## Fora de escopo
Limpeza de pacotes do sistema, sensor de armazenamento automático, particionamento, redefinir o sistema.

## Especificação
- **Armazenamento:** lista as montagens com usado e livre; "Esvaziar lixeira" e "Limpar cache do usuário" mostram o tamanho antes e pedem confirmação. Só arquivos do usuário; nada do sistema (sem administrador).
- **Multitarefa:** hospedar os módulos do KWin se carregarem ({{CF21}}), ou página própria sobre a mesma configuração do KWin por D-Bus.
- **Recuperação:** se a {{CF19}} não existe, a seção mostra "Snapshots indisponíveis" e remete ao instalador. Nunca erro silencioso.
- **Desenvolvedores:** só chama o `danos-dev` (nenhuma lógica de instalação na página). Instalação com `polkit` quando necessário.
- Sem terminal; textos em pt-BR e en-US.

## Tarefas
- [ ] Seção Armazenamento com uso por montagem e limpeza do usuário
- [ ] Seção Multitarefa (hospedar ou própria, conforme {{CF21}})
- [ ] Seção Recuperação com estado vindo do {{CF19}}
- [ ] Seção Desenvolvedores sobre o `danos-dev`
- [ ] Entradas de busca, textos e teclado

## Critérios de aceite
- [ ] O uso mostrado de cada montagem difere em até 1% do `df` lido pelo teste (RF26-18)
- [ ] "Esvaziar lixeira" apaga os arquivos da lixeira do usuário de teste e o tamanho cai a zero; nada fora da lixeira é tocado (teste com diretório simulado)
- [ ] Criar uma área de trabalho virtual pela página aparece em `kcm_kwin_virtualdesktops` ou na leitura independente do KWin
- [ ] Sem {{CF19}}, a seção Recuperação mostra o estado "indisponível" com a razão em pt-BR
- [ ] Instalar uma stack pelo `danos-dev` na página chama o comando e mostra o resultado (teste com dublê); o app nunca roda como administrador
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Disposição das seções, gráfico de uso de disco (barra, anel ou lista), tom do texto de recuperação.

## Riscos
- Apagar arquivo do usuário por engano. Mitigação: confirmação com tamanho, somente lixeira e cache do usuário, teste com diretório simulado.
- `danos-dev` ainda não estar na `main`. Mitigação: seção "indisponível" até existir.
