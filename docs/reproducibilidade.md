# Build reproduzível

Requisito: RNF05. Issue: #20. Objetivo: duas builds do mesmo commit instalam o **mesmo conjunto de pacotes** e, na medida do possível, geram a **mesma ISO bit a bit**. Isso permite reproduzir um defeito e auditar uma release.

A ISO do DanOS é a ISO oficial do Kubuntu remasterizada (ADR 0002). O que muda de uma build para outra é o que o `apt` instala no chroot e o que a própria build grava (datas, ordem). Por isso as entradas ficam fixas em quatro camadas.

## Camada 1: entradas fixas

| Entrada | Onde fica | Como é fixada |
|---|---|---|
| ISO base do Kubuntu | `iso/base.conf` (`BASE_URL`, `BASE_SHA256`) | SHA-256 conferido antes de usar (ADR 0002, #108) |
| Arquivo do Ubuntu | `iso/base.conf` (`SNAPSHOT_ID`) | Instantâneo de [snapshot.ubuntu.com](https://snapshot.ubuntu.com/) |
| Firefox da Mozilla | `iso/base.conf` (`MOZILLA_FIREFOX_VERSION`) | Versão exata (`firefox=VERSÃO`) |
| Pacotes próprios (`danos-*`) | construídos no mesmo commit | `.deb` do job `debs`, versão do próprio pacote |
| Ferramentas da build | `danos-<versão>-fontes.txt` | Versões do `xorriso`, `squashfs-tools`, `apt` e da imagem do runner são **registradas** (não fixadas) |

**Instantâneo do Ubuntu.** O serviço guarda o arquivo como ele estava em qualquer instante UTC desde 2023-03-01 e promete ao menos 2 anos de histórico. O ID tem o formato `AAAAMMDDTHHMMSSZ` (ex.: `20261221T000000Z`). O `build-iso.sh` grava `APT::Snapshot "<ID>";` em `/etc/apt/apt.conf.d/50danos-snapshot` **dentro do chroot, só durante a build**, e confere que o índice veio de `snapshot.ubuntu.com`. O arquivo é removido no fim: o sistema instalado usa o arquivo atual e recebe as atualizações de segurança normalmente. O `Release` do arquivo e do `security` têm `Snapshots:`, então o `apt` do 26.04 usa o instantâneo nos dois.

**Firefox.** O repositório da Mozilla não tem instantâneo, então a versão é fixada em `MOZILLA_FIREFOX_VERSION`. O hook `0105-firefox-mozilla` instala `firefox=VERSÃO` e `firefox-l10n-pt-br=VERSÃO` e confere a origem. O pin **não** vai para `preferences.d`, para não travar as atualizações do Firefox no sistema instalado.

**Sem contêiner (imagem base por digest).** A spec previa uma imagem de contêiner fixada por digest (`ubuntu@sha256:...`). A build roda direto no runner `ubuntu-24.04` (usa `mount` e `chroot`), sem contêiner. A imagem do runner (`ImageOS` e `ImageVersion`) e as versões das ferramentas vão para o `fontes.txt`.

## Camada 2: manifesto, fontes e lockfile

Cada build gera, ao lado da ISO (artefato `danos-iso`):

| Arquivo | Conteúdo |
|---|---|
| `danos-<versão>-manifest.txt` | Um pacote e uma versão por linha, em ordem `LC_ALL=C` |
| `danos-<versão>-fontes.txt` | Commit, `SOURCE_DATE_EPOCH`, instantâneo, Firefox, SHA-256 da ISO base e da ISO final, SHA-256 do manifesto, versões das ferramentas |
| `danos-<versão>-amd64.iso.sha256` | Hash da ISO |

`iso/packages.lock` é o manifesto **fixado** no repositório. O job `build` do `build-iso` roda `scripts/repro.sh conferir` e reprova se o manifesto da build for diferente: pacote a mais, a menos ou com outra versão. Isso pega mudança de conjunto de pacotes que não veio de uma decisão (por exemplo um `SNAPSHOT_ID` trocado sem querer ou uma dependência nova).

### Quando alterar o lockfile
Quando uma PR muda as listas de pacotes (`iso/config/package-lists/`, `purge.list`), os `.deb` próprios, o `SNAPSHOT_ID` ou o `MOZILLA_FIREFOX_VERSION`:

1. Abra a PR. O job `build` falha em "Conferir o manifesto contra o lockfile" e mostra a diferença (`<` fixado, `>` desta build).
2. Revise a diferença: só devem aparecer as mudanças esperadas.
3. Baixe o artefato `danos-iso` da execução, extraia `danos-ci-<n>-manifest.txt` e rode `scripts/repro.sh atualizar danos-ci-<n>-manifest.txt`.
4. Faça o commit de `iso/packages.lock` na mesma PR.

### Atualizar o instantâneo ou o Firefox
- **Instantâneo:** o instantâneo também congela as correções de segurança do Ubuntu até a próxima troca; antes de cada release troque o `SNAPSHOT_ID` por um instante recente. Escolha um instante UTC passado (de preferência o do dia), troque `SNAPSHOT_ID` e siga os passos acima. Meça o tamanho da ISO (limite 3,5 GiB) e confira se algum pacote novo abre porta de rede (o `gate-debs-proprios.sh` já reprova).
- **Firefox:** a Mozilla publica uma versão nova a cada 4 semanas, e antes em correção de segurança. Ao subir, liste as versões com `apt-cache madison firefox` (ou veja o índice em `packages.mozilla.org/apt/dists/mozilla/main/binary-amd64/Packages`), troque `MOZILLA_FIREFOX_VERSION` e atualize o lockfile. O job semanal escreve no resumo se há Firefox mais novo que o fixado; ele não reprova.

### Quando uma versão fixada some
- **Do repositório da Mozilla** (a Mozilla guarda só as versões recentes): o hook `0105` reprova a build com a mensagem "o firefox X fixado em iso/base.conf não está mais em packages.mozilla.org". Escolha uma versão listada e atualize o pin e o lockfile.
- **Do instantâneo do Ubuntu** (fora da janela de retenção ou ID inexistente): a build reprova com "o apt não leu o instantâneo". Para reconstruir uma release antiga depois disso, use um instantâneo mais novo e aceite que o conjunto de pacotes muda, ou use os `.deb` guardados da release, se houver. A build **não** cai sozinha para a versão atual: reprodutibilidade vale mais que build verde.

## Camada 3: saída determinística

| Medida | Onde | O que faz |
|---|---|---|
| `SOURCE_DATE_EPOCH` | `build-iso.sh` | Data do commit (`git log -1 --format=%ct`). No CI, a data do commit da PR (não a do commit de merge, que muda a cada execução) |
| Tempos do squashfs | `mksquashfs -mkfs-time -all-time -reproducible` | Data de criação do sistema de arquivos e de todos os arquivos fixa. Exige `squashfs-tools` 4.6 ou mais novo; a build confere as opções |
| Datas da árvore da ISO | `touch -h -d @SOURCE_DATE_EPOCH` antes do `xorriso` | `brand-tree.sh`, `locale-tree.sh` e o `grub.cfg` de teste reescrevem arquivos com a data de agora |
| Datas do volume ISO | `xorriso` | Lê `SOURCE_DATE_EPOCH` do ambiente |
| Rastros da própria build | `scripts/limpar-rastros-build.sh`, último passo do chroot | Esvazia os registros do `apt`, `dpkg` e `update-alternatives`, apaga o `aux-cache` do `ldconfig` e o metadado do `command-not-found` e refaz o cache do `fontconfig` com a data do commit (veja *Diferenças conhecidas*) |
| Ordem do manifesto | `LC_ALL=C sort` | Independente do locale |
| `md5sum.txt` | ordenado com `sort -z` | Já era estável |

Efeito colateral: todos os arquivos da imagem ficam com a data do commit. O teste de boot (BIOS e UEFI) confirma que o sistema sobe assim. Os `.pyc` do Python gravam o mtime do fonte e deixam de combinar: o Python os recompila na memória a cada execução de um programa em Python do sistema que não grava em `/usr` (usuário comum), e os grava quando roda como root. O custo é uma pequena lentidão ao iniciar essas ferramentas; não foi medido.

## Camada 4: comparação de duas builds

O workflow `build-iso` tem a opção `reprodutibilidade` no disparo manual (`workflow_dispatch`). Com ela ligada, o job `reprodutibilidade` gera a ISO **duas vezes** (mesmo commit, mesmos `.deb`, versão `repro`) e roda `scripts/repro.sh comparar`: se as ISOs forem idênticas, o relatório diz isso; senão, o `diffoscope` lista o que difere. O workflow `reprodutibilidade-semanal` dispara isso toda segunda-feira na `main`. O job **não reprova por diferença**: o relatório vai no resumo do job e no artefato `danos-reprodutibilidade` (30 dias). As builds pesadas ficam só no CI (cada uma leva cerca de 20 minutos e usa cerca de 25 GiB).

Para rodar à mão: Actions, `build-iso`, *Run workflow*, marcar *reprodutibilidade*.

### Diferenças conhecidas
**Nenhuma entre duas builds do mesmo commit** (R30-1). Na medição de antes (run 50981890787 do `build-iso`, issue #20), as duas ISOs tinham o mesmo tamanho e os mesmos 2315 pacotes, e só diferiam `casper/filesystem.squashfs` e o `md5sum.txt`, por 10 arquivos gerados na personalização com a hora de agora. O `scripts/limpar-rastros-build.sh` roda como **último passo** do chroot (depois de qualquer `apt` ou `dpkg`) e fecha os 10:

| Arquivo | Causa | O que a build faz |
|---|---|---|
| `/var/log/apt/history.log`, `/var/log/apt/term.log`, `/var/log/dpkg.log`, `/var/log/alternatives.log` | Registros do `apt`, `dpkg` e `update-alternatives` da própria build, com data e hora | **Esvaziados no lugar**: o arquivo continua, com o mesmo dono e modo (`history.log`, `dpkg.log` e `alternatives.log` root:root 0644; `term.log` root:adm 0640). Registram a instalação feita pela build, não a do usuário; o histórico do sistema instalado começa vazio. Quem lê (a página de Atualizações) vê um histórico vazio, não um erro. Cópias rotacionadas (`*.log.1`, `*.gz`) são apagadas |
| `/var/cache/fontconfig/*-le64.cache-9` (4 arquivos) | O cache grava a data, com nanossegundos, dos diretórios de fontes no instante em que é gerado | **Refeitos de forma determinística**: os diretórios de fontes (e subdiretórios) recebem a data do commit com `touch -h -d @SOURCE_DATE_EPOCH` e o cache é refeito com `fc-cache -f -s`. O `mksquashfs -all-time` põe a mesma data nos diretórios, então o cache deve continuar **válido** no sistema, sem custo de regerar no primeiro uso nem a cada boot do live (conclusão a partir das datas iguais e dos boots BIOS e UEFI verdes; o tempo de boot do desktop não foi medido à parte) |
| `/var/cache/ldconfig/aux-cache` | Cache auxiliar do `ldconfig` com mtimes | **Apagado**. O `ldconfig` o recria na próxima execução; o `ld.so.cache`, que o sistema lê no boot, não muda. Sem custo no boot |
| `/var/lib/command-not-found/commands.db.metadata` | Hora da atualização do banco do `command-not-found` | **Apagado**. O gancho do `apt update` o recria; o banco `commands.db` fica e a sugestão de pacote continua funcionando |

**Prova:** execução 51018416483 do `build-iso` (`workflow_dispatch` com *reprodutibilidade*, neste PR): duas ISOs de 3.635.556.352 bytes com o **mesmo SHA-256** (`4e65cf7fd869…d784979`); o relatório diz "as duas ISOs são idênticas bit a bit" e o `diffoscope` não é chamado. Os testes de boot (BIOS e UEFI) e o job `measure` passaram na mesma execução. O `scripts/build-iso.sh` falha se um registro não ficar vazio ou se o `fc-cache` não gerar cache.

**Página de Atualizações.** O app de Configurações ainda não lê o `/var/log/apt/history.log` (o histórico está previsto em issue seguinte; `docs/configuracoes-paginas.md`). Quando ler, deve tratar arquivo vazio, e também ausente, como "sem histórico": a imagem sempre traz o arquivo vazio, e o usuário o vê crescer a partir da primeira atualização.

O que continua variando entre builds está em *O que não é reprodutível (hoje)*: os `.deb` próprios e a versão do runner e das ferramentas. Hoje isso não aparece na ISO, porque o job `reprodutibilidade` reaproveita os mesmos `.deb` nas duas builds. Um `diffoscope` fora de zero é um defeito novo: abra uma issue com o relatório.

## Reproduzir uma release antiga
1. Do `danos-<versão>-fontes.txt` da release, anote `versao`, `commit`, `snapshot_ubuntu`, `firefox_mozilla` e `source_date_epoch`.
2. Faça o checkout do `commit` (no CI de PR, o `commit` é o da PR, não o de merge). `iso/base.conf` desse commit já traz o instantâneo e o Firefox.
3. Rode a build a partir dele. Para comparar o **conjunto de pacotes**, basta o workflow `build-iso` (a versão dele é `ci-<n>` e o `SOURCE_DATE_EPOCH` sai do commit). Para comparar a ISO, a `DANOS_VERSION` e o `SOURCE_DATE_EPOCH` precisam ser os do `fontes.txt`, o que o workflow não faz: use um runner com `CI=true DANOS_VERSION=<versao> SOURCE_DATE_EPOCH=<valor> scripts/build-iso.sh` (build pesada: veja o cabeçalho do script). Os `.deb` próprios são reconstruídos do commit.
4. Compare o `danos-<versão>-manifest.txt` novo com o da release: `scripts/repro.sh conferir <manifesto novo> <manifesto da release>`. O conjunto de pacotes deve ser igual.
5. Compare os SHA-256 das ISOs (`iso_sha256` no `fontes.txt`). Duas builds do mesmo commit com os mesmos `.deb` dão a mesma ISO (veja *Diferenças conhecidas*); reconstruir os `.deb` próprios pode mudar os bytes, então o que a release garante é o mesmo conjunto de pacotes e versões.

## O que não é reprodutível (hoje)
- Os `.deb` próprios (`danos-*`) são construídos a cada execução e podem diferir em carimbos internos (fora do escopo da #20; o conjunto de pacotes e as versões são os mesmos).
- A imagem do runner e as ferramentas (`xorriso`, `squashfs-tools`) são registradas, não fixadas: uma versão nova delas pode mudar o resultado bit a bit sem mudar o conjunto de pacotes.
- `scripts/check-packages.sh` confere os nomes das listas contra o arquivo atual do Ubuntu, não contra o instantâneo. Uma lista que passa nele pode falhar na build se o pacote tiver saído do instantâneo, e a build é quem decide.
