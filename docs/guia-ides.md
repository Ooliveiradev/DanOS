# Guia: instalar uma IDE ou editor (sem Snap)

Issue #58 (RF24). O DanOS **não distribui nem empacota** IDEs. Este guia mostra o caminho de cada ferramenta pelo canal oficial do projeto (ou pelo Flathub, que já vem ligado), sem Snap. Nada aqui é instalado na ISO e nenhum repositório de terceiros vem ligado: cada passo é uma escolha sua, no seu sistema.

**Última verificação dos canais: 2026-12-21** (páginas oficiais, API do Flathub e chaves baixadas nesse dia, com a impressão digital conferida por `gpg --show-keys`). Canais mudam: se um passo falhar, confira a página oficial indicada.

## Resumo

| Ferramenta | Caminho recomendado | Atualização | Licença |
|---|---|---|---|
| Visual Studio Code | Flathub `com.visualstudio.code` (compilação não oficial dos `.deb` da Microsoft) ou repositório APT da Microsoft | Discover (Flatpak) ou `apt` | Proprietária (Microsoft); vem com telemetria ligada |
| VSCodium | Flathub `com.vscodium.codium` (verificado pelo projeto) | Discover | MIT; sem telemetria |
| IntelliJ IDEA, PyCharm e outras da JetBrains | Flathub `com.jetbrains.*` (mantido pela comunidade do Flathub) ou JetBrains Toolbox (oficial) | Discover (Flatpak) ou o próprio Toolbox | Edições OSS: Apache-2.0. Edições pagas: proprietária (JetBrains) |
| Kate | Já vem na ISO (`kate`) | `apt`, pelo Discover | LGPL-2.1+ |
| Neovim | Já vem na ISO (`neovim`) | `apt`, pelo Discover | Apache-2.0 |
| Zed | Flathub `dev.zed.Zed` ou o instalador oficial em zed.dev | Discover (Flatpak) | AGPL-3.0, GPL-3.0 e Apache-2.0 (por componente) |
| Sublime Text | Repositório APT oficial (ver a ressalva abaixo) | `apt` | Proprietária (licença paga, uso de avaliação livre) |

Nenhum item exige Snap. O Discover do DanOS nem tem a loja do Snap (RF32).

## Atalho no menu

O menu de aplicativos traz **Instalar uma IDE** (categoria Desenvolvimento). Ele abre o Discover na categoria **Desenvolvimento** (a lista junta os apps do Flathub e os pacotes do `apt`). Se o Discover abrir sem filtrar, escolha **Desenvolvimento** na barra lateral ou busque pelo nome da ferramenta. É só um atalho: não instala nada sozinho.

## Antes de começar: o Flathub

O Flathub já está registrado (`flatpak remotes --system` lista `flathub`; ver [flathub.md](flathub.md)). Os pacotes do Flathub têm donos diferentes. O selo "verificado" do Flathub (aparece na página do app e no Discover) significa que o próprio projeto controla a publicação. No dia da verificação, entre as ferramentas deste guia, tinham o selo o VSCodium e o Kate. O VS Code, as IDEs da JetBrains, o Zed e o Sublime Text **não** tinham: são mantidos por voluntários do Flathub. Se você exige binário publicado pelo próprio fabricante, use o repositório oficial ou o instalador oficial indicado abaixo.

Apps Flatpak rodam em sandbox. Um editor em sandbox não enxerga compiladores, `git` e Podman do sistema: veja "IDE em Flatpak e o terminal" no fim.

## Visual Studio Code

**Caminho 1: Flathub (Discover ou terminal).**

```sh
flatpak install flathub com.visualstudio.code
```

O README do pacote avisa que é uma compilação **não oficial**, gerada a partir dos `.deb` da Microsoft ([github.com/flathub/com.visualstudio.code](https://github.com/flathub/com.visualstudio.code)). Atualiza pelo Discover ou por `flatpak update`.

**Caminho 2: repositório APT oficial da Microsoft (passo manual, nada vem ligado).** Fonte: [code.visualstudio.com/docs/setup/linux](https://code.visualstudio.com/docs/setup/linux). A chave só é aceita com a impressão digital conferida, e fica em `/etc/apt/keyrings/` com `Signed-By`:

```sh
sudo install -d -m 0755 /etc/apt/keyrings
wget -qO /tmp/microsoft.asc https://packages.microsoft.com/keys/microsoft.asc
# Tem de imprimir exatamente: BC528686B50D79E339D3721CEB3E94ADBE1229CF
gpg --show-keys --with-colons /tmp/microsoft.asc | awk -F: '$1=="fpr"{print $10; exit}'
```

Só continue se a impressão digital for essa. Ela foi lida da chave baixada de packages.microsoft.com em 2026-12-21 (Microsoft (Release signing) <gpgsecurity@microsoft.com>). A página da Microsoft não publica a impressão digital em texto; por isso a conferência prova que a chave não mudou desde essa data, não que ela é a da Microsoft por outro canal. Se a impressão digital for outra, não instale e abra uma issue.

```sh
sudo install -m 0644 /tmp/microsoft.asc /etc/apt/keyrings/microsoft.asc
sudo tee /etc/apt/sources.list.d/vscode.sources > /dev/null <<'EOF'
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64
Signed-By: /etc/apt/keyrings/microsoft.asc
EOF
# O pacote 'code' tenta criar o próprio repositório ao instalar; isto o impede de duplicar o seu:
echo "code code/add-microsoft-repo boolean false" | sudo debconf-set-selections
sudo apt update && sudo apt install code
```

A atualização passa a vir pelo `apt` (e pelo Discover). Para remover tudo: `sudo apt remove code && sudo rm /etc/apt/sources.list.d/vscode.sources /etc/apt/keyrings/microsoft.asc`.

**Telemetria (as duas formas).** O VS Code da Microsoft envia telemetria por padrão. O DanOS não ativa nem desativa nada por você. Para desligar: Configurações do VS Code, busque `telemetry.telemetryLevel` e escolha `off` (ou, no `settings.json`: `"telemetry.telemetryLevel": "off"`). Se quiser o mesmo editor sem telemetria de fábrica, use o VSCodium.

## VSCodium

```sh
flatpak install flathub com.vscodium.codium
```

O pacote do Flathub tem o selo verificado (site `vscodium.com`). Licença MIT, sem telemetria de fábrica. Como o VSCodium usa um mercado de extensões diferente do da Microsoft (Open VSX), nem toda extensão do VS Code existe nele. A página oficial lista também um repositório APT, mas hospedado no GitLab de um mantenedor (`paulcarroty`), com a chave no mesmo lugar e sem impressão digital publicada; por isso este guia não o descreve. O Flathub verificado atende ao pedido sem repositório novo.

## IDEs da JetBrains

**Caminho 1: Flathub (mantido pela comunidade).** Verificados no dia: `com.jetbrains.IntelliJ-IDEA-Community` (IntelliJ IDEA OSS, Apache-2.0), `com.jetbrains.PyCharm-Community` (PyCharm OSS, Apache-2.0), `com.jetbrains.IntelliJ-IDEA-Ultimate` e `com.jetbrains.PyCharm-Professional` (licença proprietária da JetBrains). Para as outras (CLion, GoLand, WebStorm, RustRover, etc.): `flatpak search jetbrains`.

```sh
flatpak install flathub com.jetbrains.IntelliJ-IDEA-Community
```

**Caminho 2: JetBrains Toolbox (instalador oficial).** Baixe em [jetbrains.com/toolbox-app](https://www.jetbrains.com/toolbox-app/), extraia o `.tar.gz` e rode o `jetbrains-toolbox`. O Toolbox instala e atualiza as IDEs no seu usuário (`~/.local/share/JetBrains`), fora do `apt` e do Flatpak, e se atualiza sozinho. Ele é proprietário e a licença de cada IDE paga segue o contrato da JetBrains. **Telemetria:** o Toolbox e as IDEs da JetBrains pedem consentimento para enviar estatísticas de uso; leia o pedido na primeira execução e recuse se não quiser (política: [jetbrains.com/legal/docs/privacy](https://www.jetbrains.com/legal/docs/privacy/privacy/)). O DanOS não decide isso por você. Não testado no DanOS: se a AppImage do Toolbox pedir a biblioteca FUSE, siga a mensagem do próprio Toolbox.

## Kate e Neovim

Já vêm na ISO. Atualizam com o sistema (Discover ou `sudo apt upgrade`). Nada a instalar.

## Zed

O Zed publica o pacote no Flathub (`dev.zed.Zed`, desenvolvedor Zed Industries no metadado, sem selo de verificado) e um instalador próprio em [zed.dev/download](https://zed.dev/download).

```sh
flatpak install flathub dev.zed.Zed
```

O DanOS não descreve o instalador por script do site: ele baixa e executa código sem uma assinatura que você confira antes.

## Sublime Text

O projeto mantém um repositório APT oficial ([sublimetext.com/docs/linux_repositories.html](https://www.sublimetext.com/docs/linux_repositories.html)). A chave (`https://download.sublimetext.com/sublimehq-pub.gpg`) tem **três chaves primárias** e o projeto **não publica as impressões digitais** em texto. Como a regra do DanOS é aceitar fonte externa de `apt` só com chave conferida por impressão digital, este guia **não dá os comandos do `apt`** para o Sublime Text. Opções: o pacote `com.sublimetext.three` do Flathub (sem selo de verificado; licença proprietária) ou seguir a página oficial por sua conta e risco.

## IDE em Flatpak e o terminal

Um editor Flatpak vê só o sandbox dele. Para compilar com as ferramentas do sistema (`gcc`, `git`, `podman`), há três saídas:

1. **Rodar comandos no sistema a partir do sandbox:** `flatpak-spawn --host <comando>` (ou `host-spawn`, que a maioria dos usuários do pacote do VS Code prefere). Dá ao editor, na prática, acesso ao sistema; use só se você confia no app.
2. **Extensões de SDK do Flatpak** para linguagens (`flatpak install flathub org.freedesktop.Sdk.Extension.golang`, por exemplo; a ramificação deve combinar com o runtime do app, veja o README do pacote).
3. **Usar a versão `.deb`** (repositório da Microsoft, no caso do VS Code) ou trabalhar em um contêiner: o Distrobox ([containers.md](containers.md)) roda ferramentas de desenvolvimento num Ubuntu isolado e exporta aplicativos para o menu (`distrobox-export`).

Cada app Flatpak declara as permissões que pede (veja com `flatpak info --show-permissions <app>`). Confira se o editor enxerga `~/.ssh` antes de usar as chaves do `danos-git-setup` ([git-ssh-gpg.md](git-ssh-gpg.md)); se não enxergar, use o terminal do sistema para `git` por SSH e não amplie a permissão sem entender o que ela libera.

## O que o DanOS faz e não faz

| Faz | Não faz |
|---|---|
| Traz o Flatpak, o Flathub e o Discover (#57) | Não inclui IDEs na ISO |
| Traz o atalho "Instalar uma IDE" (abre o Discover) | Não liga repositório de terceiros por padrão |
| Documenta o canal oficial, a chave e a atualização | Não usa Snap |
| Mantém `THIRD-PARTY.md` dizendo que o software é de terceiros | Não decide por você a política de telemetria de cada IDE |

## Roteiro de teste na VM

Não faz parte do CI (precisa de rede e de sessão real). Rode no DanOS instalado, em máquina limpa, e marque cada linha:

1. Menu de aplicativos: **Instalar uma IDE** abre o Discover na categoria Desenvolvimento. Se abrir sem filtro, registre. Pelo código do Discover 6.6.6, `--category` aceita o nome não traduzido `Development` (vale em qualquer idioma); falta só confirmar na VM.
2. Para cada linha da tabela do resumo (VS Code por Flathub e pelo APT, VSCodium, IntelliJ IDEA OSS, PyCharm OSS, Zed): instalar, iniciar, abrir uma pasta, fechar.
3. VS Code por APT: o `gpg --show-keys` imprime a impressão digital acima; `apt policy code` mostra `packages.microsoft.com`; `ls /etc/apt/sources.list.d/` não tem arquivo duplicado (`vscode.sources` único; se o pacote criar outro, registre: a pré-configuração do `debconf` não foi testada).
4. Atualização: `flatpak update` e `sudo apt update && apt list --upgradable` sem erro.
5. Confirmar que nada puxou o `snapd`: `snap` ausente e `apt policy snapd` com candidato `(nenhum)` ou recusado.
6. Terminal em sandbox: no VS Code Flatpak, `flatpak-spawn --host git --version` imprime a versão do sistema.

Enquanto o roteiro não rodar, o critério "cada IDE do guia instalada e iniciada em VM" fica pendente na lista única de testes em hardware real.
