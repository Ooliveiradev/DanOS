---
key: B3
size: M
---
**Épico:** {{EB}}
**Requisitos:** RNF01
**Dependências:** {{B1}}, {{A7}}

## Problema
O Plasma indexa arquivos, sincroniza contatos e roda serviços que o usuário médio nunca pediu. Cada serviço é memória e disco gastos. A meta é menos de 700 MiB em repouso (RNF01), e não sabemos hoje quanto cada peça custa.

## Dados verificados
- `kde-plasma-desktop` apenas **sugere** o `kdeconnect` (não é instalado com `--apt-recommends false`).
- `baloo-kf5` existe nas duas bases (5.115 e 5.116). `baloo-kf6` não existe.
- `akonadi-server`, `kmail`, `korganizer` e `kaddressbook` existem nos arquivos, mas **não aparecem** nas dependências diretas de `kde-plasma-desktop`. Se entram por `kde-baseapps` ou por outro pacote, precisa ser medido.

## Escopo
Medir, decidir e remover o que não faz parte do uso padrão, sem tirar funções que o usuário espera.

## Especificação
1. **Inventário:** no ambiente de build, listar o fecho de dependências instaladas (`apt-get install --dry-run` e `dpkg-query -W -f='${Installed-Size}\t${Package}\n'`) e gerar um relatório dos 40 maiores pacotes e de todos os serviços de usuário ativos após o login.
2. **Baloo:** indexação desativada por padrão em `/etc/skel/.config/baloofilerc` (`[Basic Settings]`, `Indexing-Enabled=false`). Confirmar a chave com `balooctl` em um sistema real. Oferecer opção para reativar nas Configurações.
3. **Akonadi, KDE Connect e e-mail/calendário do KDE:** não instalados por padrão. Ficam disponíveis no Discover.
4. **Serviços a verificar** pelo que sobra ativo no login: `baloo_file`, `akonadi*`, `kdeconnectd`, `plasma-discover-notifier`, `kded6`/`kded5` módulos. Documentar cada um (manter, desativar, remover).
5. **Medição:** comparar a RAM em repouso com e sem cada mudança, usando {{A7}} e uma máquina real.

## Tarefas
- [ ] Script `scripts/inventory.sh` que gera o relatório de pacotes e serviços
- [ ] Configuração do Baloo e verificação em sistema real
- [ ] Lista de pacotes excluídos, com justificativa, em `docs/03-arquitetura.md`
- [ ] Antes e depois da RAM em repouso registrados na issue
- [ ] Opção para reativar a indexação (documentada)

## Critérios de aceite
- [ ] Após o login, nenhum dos processos `baloo_file`, `akonadi*` e `kdeconnectd` está rodando
- [ ] Ganho de RAM medido e registrado
- [ ] Nenhum recurso anunciado no guia do usuário deixou de funcionar
