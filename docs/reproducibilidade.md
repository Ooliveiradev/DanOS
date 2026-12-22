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
| Ordem do manifesto | `LC_ALL=C sort` | Independente do locale |
| `md5sum.txt` | ordenado com `sort -z` | Já era estável |

Efeito colateral: todos os arquivos da imagem ficam com a data do commit. O teste de boot (BIOS e UEFI) confirma que o sistema sobe assim. Os `.pyc` do Python gravam o mtime do fonte e deixam de combinar: o Python os recompila na memória a cada execução de um programa em Python do sistema que não grava em `/usr` (usuário comum), e os grava quando roda como root. O custo é uma pequena lentidão ao iniciar essas ferramentas; não foi medido.

## Camada 4: comparação de duas builds

O workflow `build-iso` tem a opção `reprodutibilidade` no disparo manual (`workflow_dispatch`). Com ela ligada, o job `reprodutibilidade` gera a ISO **duas vezes** (mesmo commit, mesmos `.deb`, versão `repro`) e roda `scripts/repro.sh comparar`: se as ISOs forem idênticas, o relatório diz isso; senão, o `diffoscope` lista o que difere. O workflow `reprodutibilidade-semanal` dispara isso toda segunda-feira na `main`. O job **não reprova por diferença**: o relatório vai no resumo do job e no artefato `danos-reprodutibilidade` (30 dias). As builds pesadas ficam só no CI (cada uma leva cerca de 20 minutos e usa cerca de 25 GiB).

Para rodar à mão: Actions, `build-iso`, *Run workflow*, marcar *reprodutibilidade*.

### Diferenças conhecidas
Primeira medição (run 50981890787 do `build-iso`, dois builds do mesmo commit): as duas ISOs têm o **mesmo tamanho** (3.635.732.480 bytes) e **os mesmos 2315 pacotes e versões** (`manifestos.diff` vazio). A ISO fora do `squashfs` é idêntica (`xorriso`, `boot.catalog`, GRUB, EFI): só diferem `casper/filesystem.squashfs` e o `md5sum.txt`, que depende dele. Dentro do `squashfs` diferem **10 arquivos**, todos gerados na personalização com a hora de agora:

| Arquivo | Causa | Como fechar |
|---|---|---|
| `/var/log/apt/history.log`, `/var/log/apt/term.log`, `/var/log/dpkg.log`, `/var/log/alternatives.log` | Registros do `apt`, `dpkg` e `update-alternatives` da própria build, com data e hora | Apagar os registros no fim da build (decisão do coordenador): eles registram a instalação feita pela build, não a do usuário, então o histórico do sistema instalado começa vazio. A página de Atualizações das Configurações lê `/var/log/apt/history.log` (`docs/configuracoes-paginas.md`): no PR que apagar, confira que ela trata o arquivo ausente |
| `/var/cache/fontconfig/*-le64.cache-9` (4 arquivos) | O cache grava o mtime dos diretórios de fontes no instante em que é gerado, antes de o `mksquashfs -all-time` fixar as datas | Apagar o cache (o `fontconfig` o recria no primeiro uso, a um custo de poucos segundos) ou gerá-lo com datas fixas |
| `/var/cache/ldconfig/aux-cache` | Cache do `ldconfig` com mtimes | Apagar (o `ldconfig` o recria) |
| `/var/lib/command-not-found/commands.db.metadata` | Hora da atualização do banco do `command-not-found` | Fixar a hora ou apagar o metadado |

A ISO de uma build tem a data de criação do `squashfs` igual à do commit (`Creation or last append time`), o que confirma que `-mkfs-time` e `-all-time` valem. A lista acima é o que falta para a igualdade bit a bit; fechá-la é o próximo PR: apagar no fim da build os registros do `apt`, do `dpkg` e do `update-alternatives` e remover (ou gerar de forma determinística) os caches do `fontconfig`, do `ldconfig` e o metadado do `command-not-found`. O relatório completo do `diffoscope` está no artefato `danos-reprodutibilidade` da execução e foi anexado à issue #20.

## Reproduzir uma release antiga
1. Do `danos-<versão>-fontes.txt` da release, anote `versao`, `commit`, `snapshot_ubuntu`, `firefox_mozilla` e `source_date_epoch`.
2. Faça o checkout do `commit` (no CI de PR, o `commit` é o da PR, não o de merge). `iso/base.conf` desse commit já traz o instantâneo e o Firefox.
3. Rode a build a partir dele. Para comparar o **conjunto de pacotes**, basta o workflow `build-iso` (a versão dele é `ci-<n>` e o `SOURCE_DATE_EPOCH` sai do commit). Para comparar a ISO, a `DANOS_VERSION` e o `SOURCE_DATE_EPOCH` precisam ser os do `fontes.txt`, o que o workflow não faz: use um runner com `CI=true DANOS_VERSION=<versao> SOURCE_DATE_EPOCH=<valor> scripts/build-iso.sh` (build pesada: veja o cabeçalho do script). Os `.deb` próprios são reconstruídos do commit.
4. Compare o `danos-<versão>-manifest.txt` novo com o da release: `scripts/repro.sh conferir <manifesto novo> <manifesto da release>`. O conjunto de pacotes deve ser igual.
5. Compare os SHA-256 das ISOs (`iso_sha256` no `fontes.txt`). Hoje a igualdade bit a bit não é garantida (10 arquivos gerados na personalização, mais os `.deb` próprios; veja *Diferenças conhecidas*): o que a release garante é o mesmo conjunto de pacotes e versões.

## O que não é reprodutível (hoje)
- Os `.deb` próprios (`danos-*`) são construídos a cada execução e podem diferir em carimbos internos (fora do escopo da #20; o conjunto de pacotes e as versões são os mesmos).
- A imagem do runner e as ferramentas (`xorriso`, `squashfs-tools`) são registradas, não fixadas: uma versão nova delas pode mudar o resultado bit a bit sem mudar o conjunto de pacotes.
- Os 10 arquivos gerados na personalização listados em *Diferenças conhecidas*.
- `scripts/check-packages.sh` confere os nomes das listas contra o arquivo atual do Ubuntu, não contra o instantâneo. Uma lista que passa nele pode falhar na build se o pacote tiver saído do instantâneo, e a build é quem decide.
