---
key: B8
size: M
---
**Épico:** {{EB}}
**Requisitos:** RF03, RNF06
**Dependências:** {{D2}}, {{A11}}

## Problema
O sistema instalado herda coisas do ambiente live: usuário sem senha, login automático, atalho do instalador, pacotes do Calamares e do mecanismo de live. Deixar isso para trás é um risco de segurança (login sem senha) e deixa o sistema mais pesado.

## Dados verificados
`casper` existe nas duas bases (1.498 e 26.04.2). A configuração de referência do Kubuntu 26.04 (arquivo `packages.conf`, GPL-3+, **só como referência**) remove no fim da instalação os pacotes `^live-*`, `calamares-settings-kubuntu`, `calamares-settings-ubuntu-common`, `calamares`, `calamares-data`, `libcalamaresui3.3`, `cifs-utils` e `kubuntu-installer-prompt`, usando o módulo `packages` com backend `apt`. A lista de módulos do Calamares e seus nomes na versão 3.3.x deve ser **confirmada** na documentação (`calamares` 3.3.5 no 24.04, 3.3.14 no 26.04). Se o usuário live existe dentro do `squashfs` ou é criado só na inicialização do live depende da ferramenta escolhida em {{A11}} e precisa ser verificado.

## Escopo
Executar, durante a instalação, a limpeza do que só pertence ao live.

## O que remover ou desfazer
| Item | Ação |
|---|---|
| Usuário live | Remover (módulo de remoção de usuário do Calamares) |
| Login automático do SDDM | Remover o arquivo da sessão live ({{B1}}) e configurar o login normal |
| Atalho "Instalar DanOS" | Remover do desktop e do painel |
| Pacotes do instalador e do mecanismo de live (`calamares`, `casper` e dependências próprias do live) | Remover com o módulo de pacotes, depois de testar que nada essencial depende deles |
| Ajustes de energia e bloqueio do live | Remover os arquivos específicos ({{B1}} os mantém em um local único) |
| Histórico, logs e arquivos temporários do live | Limpar |

## Tarefas
- [ ] Mapear exatamente quais arquivos e pacotes pertencem só ao live
- [ ] Configurar os módulos do Calamares para a limpeza (`settings.conf` em {{D2}})
- [ ] Teste: após instalar em VM, não existe usuário live e o login pede senha
- [ ] Teste: `dpkg -l | grep -E 'calamares|casper'` não lista pacotes do live
- [ ] Teste de segurança: nenhuma conta sem senha com shell em `/etc/shadow`

## Critérios de aceite
- [ ] T-INS-06 (sem senha padrão) passa
- [ ] O sistema instalado não tem login automático nem usuário live
- [ ] O sistema continua iniciando e atualizando normalmente depois da remoção dos pacotes
