# Glossário

| Termo | Significado |
|---|---|
| ISO | Imagem de disco usada para gravar o pendrive de instalação. |
| Live | Sessão que roda do pendrive, sem instalar. |
| Distro | Distribuição Linux: kernel, programas e configuração reunidos. |
| Base Ubuntu LTS | Versão do Ubuntu com suporte de longo prazo, sobre a qual o DanOS é montado. |
| KDE Plasma | Ambiente de desktop usado pelo DanOS. |
| KWin | Compositor e gerenciador de janelas do Plasma. Aplica o blur. |
| Compositor | Componente que desenha as janelas na tela e aplica efeitos. |
| Wayland / X11 | Protocolos gráficos. O DanOS usa **somente Wayland**: não há sessão X11. Aplicativos feitos para X11 continuam rodando dentro da sessão Wayland, via XWayland. |
| XWayland | Camada de compatibilidade que roda aplicativos X11 dentro de uma sessão Wayland. |
| Vidro fosco | Efeito de translucidez com desfoque (blur) do que está atrás da superfície. |
| `live-build` | Ferramenta que gera a ISO a partir de listas de pacotes e arquivos. |
| Calamares | Instalador gráfico do DanOS. |
| Flatpak / Flathub | Formato de apps em sandbox e seu repositório principal. |
| Snap | Formato de apps da Canonical. Não é usado no DanOS. |
| Podman / Distrobox | Ferramentas de contêiner e de ambientes de desenvolvimento isolados. |
| LUKS | Criptografia de disco no Linux. |
| Secure Boot | Recurso do UEFI que só inicia bootloaders assinados. |
| Shim | Primeiro bootloader assinado, que permite Secure Boot em distros Linux. |
| TPM | Chip de segurança exigido por alguns anticheats e pelo Windows 11. |
| SPDX / REUSE | Padrões para declarar licenças em cada arquivo. |
| DCO | Declaração de que você pode contribuir com o código (`git commit -s`). |
| RF / RNF | Requisito funcional / não funcional, em `02-requisitos.md`. |
