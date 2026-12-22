# DanOS: Guia do usuário

> **Status:** descreve o comportamento planejado da v0.1. O sistema ainda não foi compilado nem testado. Este guia será validado e corrigido junto com a primeira ISO.

## 1. Requisitos de hardware
| | Mínimo | Recomendado |
|---|---|---|
| CPU | x86_64 de 2 núcleos | 4 núcleos ou mais |
| RAM | 2 GiB | 8 GiB |
| Disco | 20 GiB | 64 GiB SSD |
| GPU | Qualquer (vidro fosco desligado se não houver aceleração 3D) | Intel, AMD ou NVIDIA com aceleração 3D |
| Firmware | UEFI ou BIOS | UEFI |

## 2. Instalação
1. Baixe a ISO na página de Releases. Verifique os hashes (ver `08-releases.md`).
2. Grave em um pendrive de pelo menos 8 GiB com [balenaEtcher](https://etcher.balena.io/), Ventoy ou `dd`:
   ```sh
   sudo dd if=danos-X.Y.Z-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync
   ```
   Confira o dispositivo `/dev/sdX` com `lsblk`. Errar o alvo apaga outro disco.
3. Inicie o computador pelo pendrive (tecla de boot: F12, F10, Esc ou F2, conforme o fabricante).
4. Teste o sistema na sessão live, ou clique em **Instalar DanOS**.
5. Siga o instalador (ver `06-instalador.md`). Na etapa de disco, **leia o resumo antes de confirmar**. Apagar o disco remove tudo o que está nele.
6. Reinicie e remova o pendrive.

> Dual boot com Windows ainda não é suportado pelo instalador (issue 0001). Instalar ao lado de outro sistema exige que você já tenha espaço livre e saiba particionar.

## 3. Aparência
Pelo terminal:
```sh
danos-appearance dark         # tema escuro
danos-appearance light        # tema claro
danos-appearance blur off     # desliga o vidro fosco
danos-appearance blur on      # liga o vidro fosco
danos-appearance status
danos-appearance status --json   # uma linha JSON, para programas (a interface gráfica usa esta)
danos-appearance accent violet   # cor de destaque: blue, violet, pink, green ou orange
danos-appearance blur-strength soft   # intensidade do blur: soft (4), default (8), intense (12) ou 1 a 15
```
A interface gráfica é o módulo **DanOS Appearance** em Configurações do Sistema, categoria Aparência: alterna claro e escuro, mostra o tema em 2 cartões com prévia, a intensidade do blur (Suave, Padrão, Intenso) e 5 cores de destaque, e liga e desliga o vidro fosco. Depois de cada mudança abre o diálogo **Manter/Reverter**: sem escolha em 10 segundos, as configurações anteriores voltam. Ele chama o `danos-appearance`, então o resultado é o mesmo do terminal. A cor de destaque e a intensidade do blur ainda NÃO foram verificadas no Plasma real. O módulo ainda não vem na ISO (#19).

`status --json` imprime, por exemplo, `{"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":8,"auto_blur_disabled":false}`. As chaves e a ordem são fixas; `version` sobe só se o formato mudar de forma incompatível. Valor inválido em `accent` ou `blur-strength` mostra o erro, sai com código 2 e não altera nada. As cores de destaque vêm de `design/tokens.json` (na ISO, `/usr/share/danos/tokens.json`).

**Quando desligar o vidro fosco:** em hardware antigo, em notebook com bateria fraca, ou se notar lentidão ao arrastar janelas.

## 4. Desenvolvimento
Já vêm instalados: `git`, `build-essential`, `cmake`, Python 3 (`pip`, `venv`, `pipx`), `curl`, `wget`, `jq`, `ripgrep` (`rg`), `fd`, `bat`, `fzf`, `zoxide`, `tmux`, `neovim` (`nvim`), `zsh`, `htop`, o cliente SSH e o GPG, Podman, Distrobox, Flatpak. Os comandos `fd` e `bat` já funcionam (no Ubuntu os programas se chamam `fdfind` e `batcat`; o DanOS cria os atalhos). Compiladores e linguagens pesadas (`gdb`, `clang`, `valgrind`, `nodejs`, Go, Rust, Java) não vêm na base: instale com `sudo apt install` ou dentro de um Distrobox. Lista e tamanhos: [dev-base.md](dev-base.md).

### Contêineres
```sh
podman run --rm -it docker.io/library/alpine sh
distrobox create --name dev --image docker.io/library/ubuntu:24.04
distrobox enter dev
```
Instale linguagens e bibliotecas dentro do Distrobox para manter o sistema base limpo. Detalhes (nomes curtos, subuid, serviços em segundo plano): [containers.md](containers.md).

### Aplicativos
Use o **Discover** para apps do Ubuntu e do Flathub, ou:
```sh
sudo apt install <pacote>
flatpak install flathub <app>
```
O DanOS não usa Snap. O Flathub já vem registrado (`flatpak remotes`); para adicionar outros remotos, veja docs/flathub.md.

### Linguagens e ferramentas (danos-dev)
O DanOS não vem com Node, Go, Java, Rust nem Clang: você instala o que usa, na hora, e remove quando não precisar mais.
```sh
danos-dev list                # o que existe: python, node, go, rust, java, cpp
danos-dev info node           # pacotes, tamanho estimado e avisos
danos-dev install node        # pede a senha de administrador uma vez
danos-dev status              # o que está instalado
danos-dev remove node         # desfaz o que o install fez e diz o espaço liberado
```
Os pacotes vêm do arquivo do Ubuntu (a versão é a do Ubuntu). O Rust instala o `rustup` e baixa o toolchain para a sua pasta (`danos-dev install rust --versao 1.80.0` escolhe outra versão). Só pacotes do catálogo do sistema são instalados; nada é baixado e executado sem verificação. Se o `install` parar no meio (por exemplo, sem internet), rode-o de novo. Docker e outras versões em contêiner (Distrobox) ainda não passam pelo `danos-dev`. Detalhes e segurança em [danos-dev.md](danos-dev.md).

### IDEs e editores
O Kate e o Neovim já vêm. Para VS Code, VSCodium, IntelliJ, PyCharm e outros, abra **Instalar uma IDE** no menu (leva ao Discover, na categoria Desenvolvimento). Canais oficiais, chaves, atualização e telemetria de cada um: [guia-ides.md](guia-ides.md). O DanOS não inclui esses programas e não usa Snap.

### Git, SSH e GPG
Na primeira vez, rode o assistente:
```sh
danos-git-setup
```
Ele configura nome e e-mail do Git, cria uma chave SSH **com senha** e, se você quiser, uma chave GPG para assinar commits. A senha da chave SSH é pedida uma vez por sessão (e pode ficar no KWallet). Detalhes, segurança e credenciais HTTPS em [git-ssh-gpg.md](git-ssh-gpg.md).

### Terminal
O Konsole usa JetBrains Mono, com transparência. Os atalhos do KDE podem ser editados em Configurações do Sistema.

## 5. Atualizações
O Discover avisa quando há atualizações (no máximo uma vez por dia) e as aplica com o sistema em uso: não pede reinício nem reinicia sozinho. Se uma atualização recomendar reiniciar, o Discover avisa e você escolhe a hora. Atualizações de firmware (`fwupd`) e de Flatpak aparecem no mesmo lugar.

**Correções de segurança automáticas (opcional, desligadas de fábrica).** Quando ligadas, o sistema instala sozinho só as correções do canal de segurança do Ubuntu, sem reiniciar. No terminal:
```sh
danos-auto-seguranca estado          # ligado ou desligado
sudo danos-auto-seguranca ligar
sudo danos-auto-seguranca desligar
```
(O interruptor nas Configurações ainda não existe.) Detalhes: [atualizações](atualizacoes.md).

Pelo terminal, as atualizações de todos os repositórios:
```sh
sudo apt update && sudo apt upgrade
```

## 6. Privacidade
O DanOS não envia telemetria. O sistema só se comunica com os repositórios de pacotes e com os serviços que você usar.

## 7. Problemas comuns
| Sintoma | O que fazer |
|---|---|
| Tela preta ao iniciar a ISO | Escolha o modo seguro no menu de boot, ou teste outra porta USB. |
| Janelas lentas | `danos-appearance blur off`. |
| Wi-Fi não aparece | Verifique se há driver proprietário (Configurações > Drivers) e use cabo para atualizar. |
| NVIDIA sem aceleração | O DanOS instala o driver sozinho (na instalação ou no primeiro boot com rede). Veja o aviso na área de notificações e [nvidia.md](nvidia.md). Para forçar: `sudo ubuntu-drivers install`. |
| Perdi o boot do outro sistema | Use a ISO live e rode `sudo update-grub` em um chroot. |

## 8. Ajuda
Abra uma issue no repositório (template **Bug**) com a versão, o hardware e os passos para reproduzir.

## 9. Hardware testado
A lista de máquinas testadas e o guia para relatar a sua (com `inxi -Fxxz`, sem dados sensíveis) estão em [hardware.md](hardware.md). Use o template **Relatório de hardware**.
