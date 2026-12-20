# Firefox sem Snap

Issue #22 (RF31, RF32), condição do [ADR 0002](decisoes/0002-ferramenta-de-build-da-iso.md). O Firefox da ISO é o `.deb` do repositório APT oficial da Mozilla. Não há Snap no sistema.

## Por quê

No Ubuntu, o pacote `firefox` do arquivo oficial é um instalador do Snap. Por isso a `iso/config/purge.list` o remove da base e o `scripts/check-packages.sh` o proíbe nas listas do Ubuntu. A escolha entre o repositório da Mozilla e o Flatpak já está feita na spec da issue (`docs/issues/desktop/02-b2-firefox-sem-snap.md`): repositório APT oficial da Mozilla como padrão, Flatpak como alternativa documentada. PPA de terceiros não entra (pior cadeia de confiança).

## O que a build faz

| Etapa | Onde | O que garante |
|---|---|---|
| Baixa a chave de `https://packages.mozilla.org/apt/repo-signing-key.gpg` e confere a impressão digital | `scripts/mozilla-key.sh`, chamado por `scripts/build-iso.sh` no host (não no chroot) | O arquivo tem **uma** chave primária e ela é `35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3`. Qualquer outra coisa derruba a build, com a esperada e a recebida na mensagem. |
| Instala a chave em `/etc/apt/keyrings/packages.mozilla.org.asc` | `scripts/build-iso.sh` | Só depois da conferência. Sem `apt-key`. |
| Fonte do apt | `iso/config/includes.chroot/etc/apt/sources.list.d/mozilla.sources` | `https://packages.mozilla.org/apt`, suíte `mozilla`, componente `main`, `Signed-By` apontando para a chave acima (vale só para esse repositório). |
| Preferência do apt | `iso/config/includes.chroot/etc/apt/preferences.d/mozilla.pref` | `firefox*` de `packages.mozilla.org` com prioridade 1000. `firefox*` com origem da base (`o=*buntu`, em glob por causa do teste de marca) com prioridade -1: o pacote de transição do Snap nunca é candidato, nem se o repositório da Mozilla estiver fora do ar. |
| Sem o snapd | `iso/config/includes.chroot/etc/apt/preferences.d/nosnap.pref` (já existia, conferido) e `purge.list` | `snapd` com prioridade -10: o apt o recusa ("no installation candidate"). A build confere isso com `apt-get install --dry-run snapd`, com os índices ainda carregados, e confere que o comando `snap` não existe. |
| Instala `firefox` e `firefox-l10n-pt-br` | hook `iso/config/hooks/normal/0105-firefox-mozilla.hook.chroot` | `apt-cache madison` mostra a versão instalada vinda de `packages.mozilla.org`; antes de instalar, o hook reprova com o motivo (rede ou chave) se o índice da Mozilla não foi carregado pelo `apt-get update`; a candidata do apt é a instalada; o `.desktop` e `/usr/bin/firefox` existem. |
| Políticas sem telemetria | `iso/config/includes.chroot/etc/firefox/policies/policies.json` | `DisableTelemetry`, `DisableFirefoxStudies` e `DisableAppUpdate` ligadas (a última desliga o atualizador interno: quem atualiza é o `apt`), e `Preferences` → `geo.enabled` desligada e travada (sem geolocalização; R23-4) e `browser.region.network.url` vazia, `browser.region.update.enabled` e `browser.region.network.scan` desligadas, todas travadas (sem detecção de país; R24-2). Ver `privacidade-rede.md`. O hook e a sonda do boot reprovam se faltarem. O Firefox lê `/etc/firefox/policies` como política do sistema ([documentação das políticas](https://mozilla.github.io/policy-templates/)); o `.deb` da Mozilla não traz `policies.json` próprio (conferido na lista de arquivos do pacote 162.0.1). |
| Navegador padrão | mesmo hook | `x-scheme-handler/http`, `x-scheme-handler/https`, `text/html` e `application/xhtml+xml` em `/etc/xdg/mimeapps.list`, e `BrowserApplication=firefox.desktop` em `/etc/xdg/kdeglobals`. No KF6, o `OpenUrlJob` do KIO abre links com o aplicativo associado a `x-scheme-handler/https` e, se não houver, ao `http`; é isso que o `preferred://browser` e os links dos aplicativos usam. É padrão do sistema: a escolha do usuário nas Configurações (em `~/.config`) vale por cima. |
| Portão de `-dev` e de portas de rede | `scripts/gate-debs-proprios.sh antes/conferir`, em volta dos hooks | O que os hooks instalam (o Firefox e as dependências dele que faltavam) não pode ser pacote `-dev` (RNF02) nem trazer unidade `.socket` com porta de rede (RF34). A lista de pacotes novos vai para o log da build. |
| Teste de boot | `scripts/boot-test.sh` e `danos-boot-session-probe` | Ver "Prova no boot" abaixo. |

## Pacotes novos na ISO

`firefox` (Installed-Size 339 852 KiB, `.deb` de cerca de 91 MiB, a Mozilla é a única fonte) e `firefox-l10n-pt-br` (557 KiB), mais as dependências do Ubuntu que a base não tiver (o `gate` as lista no log da build). Justificativa: RF31 exige navegador na instalação, e a ISO atual não tem nenhum desde que o `snapd` e os snaps saíram (ADR 0002). Só `firefox` e o idioma pt-BR; sem `Recommends`.

**Tamanho (RNF02, limite 3,5 GiB):** medido no CI. A linha "Tamanho da ISO" do `build-report.md` do artefato `danos-iso` e a linha "Firefox" ficam registradas no corpo do PR. O `build-iso.sh` já reprova a build se a ISO passar do limite.

**Portas de rede (RF34):** o `.deb` do Firefox (162.0.1) traz 96 entradas, nenhuma em `/etc`, `/lib/systemd`, `/usr/lib/systemd` ou `/usr/sbin`: sem serviço, sem `.socket`, sem daemon. O navegador só abre conexões de saída quando o usuário navega. O portão acima confere o mesmo para as dependências, na build.

## Prova no boot

A sonda `danos-boot-session-probe` escreve, depois de `DANOS-SESSION`, uma linha como:

```
DANOS-NAVEGADOR firefox=162.0.1 mantenedor=Mozilla snap=ausente snapd=ausente padrao=firefox.desktop politicas=ok abre=ok
```

O `boot-test.sh` reprova com `navegador-sem-sonda`, `snap-presente`, `firefox-ausente`, `firefox-fora-da-mozilla`, `navegador-nao-padrao`, `firefox-sem-politicas` ou `firefox-nao-abre`. `abre=ok` é o Firefox em modo headless gerando uma captura de `about:blank` com um `HOME` temporário, executado como o usuário do live (uid 1000, para exercitar o sandbox de conteúdo, que depende do perfil do AppArmor para `userns` do Ubuntu; como root isso não seria provado). A versão aparece no log (`navegador: ...`) e na linha `RESULT ... firefox=<versão>` do resumo do job.

## Atualizações

O Firefox é atualizado pelo `apt` (repositório da Mozilla, `apt upgrade`), como qualquer pacote. O `.deb` traz o marcador `is-packaged-app` (conferido na lista de arquivos do 162.0.1) e a política `DisableAppUpdate` desliga o atualizador interno de forma explícita, sem depender do marcador. **A confirmar na VM:** que o Firefox não se atualiza sozinho (`about:policies`) e que o Discover lista a atualização do Firefox (critério da issue "Atualizações do Firefox chegam pelo Discover/`apt`"). Depende de o Discover usar o backend do PackageKit, o que este PR não altera.

## Se a Mozilla mudar a chave ou a URL

O `scripts/mozilla-key.sh` falha com a mensagem do que não bateu. Para trocar a chave: confira a nova impressão digital na página oficial "Install Firefox on Linux" (`support.mozilla.org/kb/install-firefox-linux`) **e** contra o arquivo baixado (`gpg --show-keys --with-colons --fingerprint`), atualize `MOZILLA_FPR` no script, a linha em `THIRD-PARTY.md` e o teste `T-MOZKEY-07`, e registre a troca no PR.

## Alternativa documentada: Flatpak

O Flathub já vem habilitado na ISO (`danos-flathub.service`, hook `0200-flathub`, RF24; veja `flathub.md`). Quem preferir o Firefox em sandbox pode instalar `org.mozilla.firefox` pelo Discover (ou `flatpak install flathub org.mozilla.firefox`). Vantagens: sandbox e atualização independente do sistema. Desvantagens: precisa de rede no primeiro uso (ou aumenta a ISO se for pré-instalado), e o Firefox da ISO e o Flatpak ficam os dois no menu. Trocar o padrão da ISO para Flatpak é uma decisão de produto: exigiria tirar `mozilla.sources`, `mozilla.pref` e o hook `0105`, e instalar o Flatpak na primeira inicialização.

## Aviso sobre o Thunderbird

Como o `firefox`, o pacote `thunderbird` do Ubuntu é um instalador do Snap. A ISO não o inclui. Quem instalar `thunderbird` pelo `apt` receberia o Snap. Como o `snapd` está recusado pelo `nosnap.pref`, a instalação deve falhar por dependência não satisfeita em vez de trazer o Snap (a confirmar na VM). Para e-mail, use o Flatpak `org.mozilla.Thunderbird`.

## Telemetria do Firefox: o que está feito e o que é decisão do dono

Feito (política do sistema, travada para o usuário): `DisableTelemetry`, `DisableFirefoxStudies`, `DisableAppUpdate`, `geo.enabled` desligada (R23-4: o Firefox contatava `api.beacondb.net` na auditoria de rede) e as preferências `browser.region.*` travadas (R24-2: contatava `location.services.mozilla.com` para detectar o país). Ver [privacidade-rede.md](privacidade-rede.md).

**Pendência do dono** (não ligado por este PR; cada item é uma escolha de produto ou privacidade, confira o nome e o efeito na [referência das políticas](https://mozilla.github.io/policy-templates/) antes de ligar):

- Conteúdo patrocinado e sugestões na página inicial e na barra de endereços (`FirefoxHome`, `FirefoxSuggest`).
- Pocket e contas Mozilla (`DisablePocket`, `DisableFirefoxAccounts`).
- Relatório de falhas (`crashreporter` vem no pacote) e envio de dados do Normandy/Remote Settings, que as duas políticas acima não cobrem por completo.
- Mecanismos de busca e página inicial padrão (o Firefox vem com os da Mozilla), e o acordo comercial de parceiros do `distribution.ini` do pacote.
- Navegação segura (consulta à Google), detecção de portal cativo e conexões de pré-busca (`NetworkPrediction`, `CaptivePortal`).
- Verificação de atualização do próprio Firefox: desligada pela política `DisableAppUpdate` (e pelo marcador `is-packaged-app`); **a confirmar na VM** em `about:policies`.

## Roteiro de teste na VM (dono)

1. `command -v snap` vazio; `dpkg -l snapd` sem o pacote; `sudo apt install snapd` falha com "no installation candidate".
2. `apt policy firefox`: instalado e candidato iguais, origem `https://packages.mozilla.org/apt mozilla/main`, prioridade 1000. `apt policy firefox | grep -i ubuntu` sem versão candidata do Ubuntu.
3. Abrir o Firefox pelo menu: idioma Português (Brasil) quando o sistema está em pt-BR. Navegar para uma página.
4. `about:policies`: `DisableTelemetry`, `DisableFirefoxStudies` e `DisableAppUpdate` ativas, sem erro; em `about:config`, `geo.enabled` = `false`, `browser.region.network.url` vazia, `browser.region.update.enabled` e `browser.region.network.scan` = `false`, todas bloqueadas (cadeado); um site que pede a localização não a recebe; com a rede ligada, `location.services.mozilla.com` não aparece nas conexões do Firefox.
5. Configurações do Plasma, "Aplicativos padrão" (ou `xdg-settings get default-web-browser`): `firefox.desktop`. Clicar num link em outro aplicativo (por exemplo, Kate ou o Konsole) abre o Firefox.
6. Discover: o Firefox aparece em "Instalados", e, com uma versão mais nova no repositório, em "Atualizações".
7. Com a região desligada (R24-2): a busca da barra de endereços funciona e o mecanismo padrão é o esperado para pt-BR.
8. Captura de tela do Firefox aberto e de `about:policies`, para o PR (regra das evidências visuais).
