# DanOS: Arquitetura

## Escolha do desktop: KDE Plasma 6

### Por que Plasma e não GNOME, XFCE ou Cinnamon
| Critério | KDE Plasma 6 | GNOME | XFCE | Cinnamon |
|---|---|---|---|---|
| Blur de fundo nativo no compositor | Sim (KWin) | Não. Só por extensão (Blur my Shell), que quebra a cada versão. | Não | Não |
| Translucidez por janela/app | Sim, por regra de janela e por tema | Parcial | Limitada | Limitada |
| Alternar claro/escuro em tempo de execução | Sim (`plasma-apply-colorscheme`, `lookandfeeltool`) | Sim | Parcial | Parcial |
| Configurável sem fork | Muito (temas SVG, KWin scripts, regras) | Pouco | Médio | Médio |
| RAM em repouso (ordem de grandeza) | ~500-700 MiB | ~800-1100 MiB | ~350-500 MiB | ~600-800 MiB |
| Wayland | Padrão, maduro | Padrão | Experimental | Experimental |

Valores de RAM são estimativas e devem ser medidos na nossa imagem (RNF01).

### Razões técnicas
1. **Blur é um efeito do KWin (compositor).** O compositor aplica blur às regiões que o tema ou o app marcam como "blur behind" via o protocolo Wayland `org_kde_kwin_blur`. Painéis, menus e plasmoids do Plasma já pedem blur quando o tema SVG define máscara de translucidez. Desligar o efeito é desativar um plugin do KWin (`blurEnabled=false` em `kwinrc`), sem reiniciar a sessão. Isso atende RF10 e RF12 sem código gráfico próprio.
2. **Tema e esquema de cores são separados.** O Plasma separa Plasma Theme (SVG do shell), esquema de cores, tema de ícones e estilo de widgets. Dá para entregar claro e escuro como dois *Look and Feel* e trocar em tempo real, sem logout (RF11).
3. **Menor custo de manutenção.** Todo o ajuste fica em arquivos de configuração e temas, empacotados em `.deb`. Sem fork nem extensões frágeis.
4. **Peso controlável.** O Plasma 6 é mais leve que o GNOME em RAM e permite desligar serviços (Baloo, Akonadi, KDE Connect) por padrão, o que ajuda no RNF01.
5. **Para quem desenvolve:** Konsole com perfis e transparência, Kate, Dolphin com terminal embutido e atalhos configuráveis. Funciona bem com monitores múltiplos e escala fracionária no Wayland.

### Pontos de atenção
- O Kubuntu 24.04 LTS traz Plasma 5.27. O Plasma 6 exige o Ubuntu mais novo que o traga de série (26.04 LTS) ou os backports do Kubuntu em 24.04. A versão da base será fixada no `build-iso.sh` (RNF05). Verificar antes da v0.1.
- Blur custa GPU. Por isso RF14: desligado por padrão sem aceleração 3D.
- Apps GTK não ganham blur próprio, só o chrome do sistema e apps Qt/KDE. O terminal (Konsole) tem blur nativo.

## Camadas
```
Aparência  danos-appearance, danos-theme (Plasma LnF, cores, ícones)
Desktop    KDE Plasma 6, KWin (Wayland), SDDM
Dev        git, toolchains, Podman, Distrobox, Flatpak, danos-dev
Sistema    Ubuntu LTS, systemd, PipeWire, NetworkManager, apt
Kernel     Linux (HWE do Ubuntu), drivers NVIDIA via ubuntu-drivers
```

## Geração da ISO
`scripts/build-iso.sh` remasteriza a ISO oficial do Kubuntu (ADR 0002, O3) e roda no CI (workflow `build-iso`):
1. Baixa a ISO base de `iso/base.conf` e confere o SHA-256 fixado.
2. Extrai o `filesystem.squashfs` e entra em `chroot`.
3. Copia `iso/config/includes.chroot/` para dentro do sistema (temas, `skel`, scripts).
4. Remove os pacotes de `iso/config/purge.list` (Snap, LibreOffice, a tela de boas-vindas do Kubuntu) e instala os de `iso/config/package-lists/*.list.chroot`. `scripts/check-packages.sh` confere antes que todos existem na base.
5. Executa os hooks de `iso/config/hooks/normal/` (remover Snap, habilitar Flathub, etc.). O hook `0130-marca` troca a marca Ubuntu/Kubuntu pelo nome do DanOS em texto simples (`os-release`, `lsb-release`, `/etc/issue`, nome de máquina, sessão live, motd, "Sobre" do Plasma, textos do Calamares e dos atalhos `.desktop`), mantendo `ID_LIKE` com `ubuntu` e as licenças. O nome vem só de `iso/branding.conf`; logo e arte ficam na #40.
6. Recomprime o squashfs e monta a ISO híbrida (BIOS + UEFI) com as opções de boot da base (`XORRISO_BOOT_OPTS`). Antes, `scripts/brand-tree.sh` troca a marca no menu do GRUB e do isolinux, em `.disk/` e no rótulo do volume (`DanOS <versão> amd64`), e acrescenta `hostname=` e `username=` do casper. `scripts/check-brand.sh` reprova a build se sobrar Ubuntu/Kubuntu em texto fora das licenças e do aviso de marcas (`TRADEMARKS.md`, copiado para a ISO e para `/usr/share/doc/danos/`).
7. `scripts/boot-test.sh` inicia a ISO no QEMU em BIOS e em UEFI, exige `Welcome to DanOS` e a sonda `DANOS-SESSION` (Plasma no ar, sem a tela Try/Install do Kubuntu) no log serial e guarda captura de tela e log serial.

## Estrutura do repositório
```
DanOS/
├── docs/                    # especificações, roadmap e issues
├── iso/                     # configuração da remasterização
│   ├── base.conf            # ISO base (versão, SHA-256) e opções de boot
│   ├── branding.conf        # nome do DanOS em texto (fonte única da marca da ISO)
│   └── config/
│       ├── purge.list
│       ├── package-lists/
│       ├── includes.chroot/ # arquivos que vão para o sistema
│       └── hooks/
└── scripts/                 # build-iso.sh, check-packages.sh, boot-test.sh, brand-tree.sh, check-brand.sh
```

## Aparência: como funciona `danos-appearance`
- `dark` / `light`: `plasma-apply-colorscheme` (cores) e `plasma-apply-desktoptheme` (shell). Usa variantes `DanOSDark` e `DanOSLight` do tema.
- `blur on` / `blur off`: grava `blurEnabled` em `kwinrc`, `kwriteconfig6`, e chama `org.kde.KWin /KWin reconfigure` por D-Bus. Também alterna o tema do Plasma entre a variante translúcida e a opaca.
- O estado fica em `~/.config/danos/appearance.conf`.

### Módulo de Aparência (KCM)
`kcm/appearance/` é um módulo das Configurações do Sistema (Plasma 6, C++/QML com Kirigami, decisão do dono em #37). Ele é só a interface: o motor C++ (`AppearanceBackend`, só Qt Core) chama `danos-appearance dark|light`, `blur on|off` e `status` por `QProcess` e nunca repete a lógica do CLI. Desfazer guarda o estado de antes da primeira mudança e, em até 10 s, chama o CLI de novo para restaurá-lo. Veja `kcm/appearance/README.md`.
