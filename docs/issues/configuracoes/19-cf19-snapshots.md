---
key: CF19
parent: ECF
title: Página Snapshots do sistema (Btrfs com Timeshift ou Snapper)
labels: type: feature | area: theme | priority: low
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF33
**Requisitos adicionais:** RF26 (tarefa RF26-34).
**Dependências:** {{CF22}}, {{CF02}}, {{D8}}

> **Ajuste R8-1 (ADR 0005):** a página é do app de Configurações ({{CF22}}), na seção Recuperação do grupo Sistema (que a {{CF26}} liga a esta página). O texto "página de KCM" abaixo vale como "página do app".

## Problema
O RF33 pede snapshots do sistema antes de atualizações, com rollback. A {{D8}} entrega o instalador e a ferramenta. Falta uma página nas Configurações em que o usuário veja os snapshots, crie um, restaure e ajuste a retenção sem terminal.

## Dados verificados
- Pacotes existem no 26.04 (`docs/issues/instalador/` {{D8}}): `snapper` 0.10.6, `timeshift` 25.12.4, `btrfs-assistant` 2.2 (**só no 26.04**) e `btrfs-progs`. No índice `universe` do `resolute` consultado em 2026-12-17: `timeshift` 25.12.4-1 e `snapper` 0.10.6-1.3.
- `grub-btrfs` **não existe** em nenhuma das bases ({{D8}}), então "reverter pelo menu de boot" não vem pronto.
- A escolha entre Snapper e Timeshift é da {{D8}} e **não é decidida aqui**. A página usa uma camada de acesso (adaptador) para não depender da escolha.
- O KDE tem `kcm_kup` (backup Kup, pacote `kup-backup`); isto não é snapshot de sistema.
- **A confirmar:** se o sistema do usuário está em Btrfs (a instalação em Btrfs é opcional, {{D8}}). Em ext4 a página mostra um estado explicativo e nada mais.
- **A confirmar:** como a ferramenta escolhida expõe a lista de snapshots de forma estável (formato de saída, D-Bus) e se pode rodar sem administrador (provável que a restauração exija `polkit`).

## Escopo
Página do app que lista snapshots, cria, apaga e restaura, usando o adaptador da ferramenta escolhida na {{D8}}.

## Fora de escopo
Escolher e instalar a ferramenta, o particionamento Btrfs e os ganchos de `apt` ({{D8}}). Backup em outro disco (snapshots não substituem backup). Entrada de rollback no GRUB.

## Especificação
- **Adaptador:** interface `SnapshotBackend` (listar, criar, apagar, restaurar, ler retenção) com uma implementação por ferramenta. Só a escolhida pela {{D8}} entra. O restante do código não conhece a ferramenta.
- **Estados da página:** "Sem Btrfs" (explica e aponta para a documentação), "Ferramenta ausente", "Pronto". Nunca erro silencioso.
- **Ações destrutivas** (apagar, restaurar): confirmação com resumo do que muda. Restaurar avisa que **exige reinício** e que os dados modificados desde o snapshot serão desfeitos, **a confirmar com o comportamento real da ferramenta**.
- **Privilégios:** via `polkit`, sem executar a interface como administrador. Ação pedida e aprovada no momento. A página nunca guarda senha.
- **Retenção:** mostra e ajusta o número máximo de snapshots e o espaço usado.
- **Aviso permanente:** "Snapshots não substituem backup" (ficam no mesmo disco), em pt-BR e en-US.
- Roteiro de teste em VM com Btrfs (sem hardware real).

## Tarefas
- [ ] Aguardar a decisão de ferramenta da {{D8}} e registrar aqui qual
- [ ] Interface `SnapshotBackend` e a implementação da ferramenta escolhida, com testes de backend simulado
- [ ] Página com os três estados e a lista de snapshots
- [ ] Criar, apagar e restaurar com confirmação e `polkit`
- [ ] Retenção e aviso de backup
- [ ] Teste em VM com Btrfs ({{CF04}}): criar, listar, restaurar, reiniciar

## Critérios de aceite
- [ ] Em VM com Btrfs, a lista mostra os snapshots reais (mesmos nomes e datas da ferramenta)
- [ ] Criar um snapshot pela página aparece na ferramenta, e restaurar, seguido de reinício, devolve o arquivo de teste ao estado anterior
- [ ] Em VM com ext4, a página mostra "Sem Btrfs" e nenhum botão de ação
- [ ] A interface não roda como administrador (verificação por UID do processo)
- [ ] O aviso "Snapshots não substituem backup" está visível
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
- Ferramenta (Snapper ou Timeshift): da {{D8}}, mas bloqueia esta issue.
- Aparência da lista (colunas, datas), rótulos dos estados e ícones. Provisório até a decisão.
- Se a página fica em "Sistema e Sobre" (nome provisório) e se apps como Kup entram na mesma categoria (pergunta 11).

## Riscos
- Restaurar snapshot é operação de risco: mitigação em confirmação, teste em VM e documentação do que acontece.
- A issue depende da {{D8}} (XL) e pode atrasar. Mitigação: marco v0.3 e adaptador isolado.
- Tamanho L pode ultrapassar 2000 linhas de diff. Mitigação: PRs sequenciais (backend e depois página).
