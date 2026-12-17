---
key: C6
size: S
---
**Épico:** {{EC}}
**Requisitos:** RF22, RF15
**Dependências:** {{A1}}

## Problema
A interface usa Inter e o terminal usa JetBrains Mono. É preciso instalar, definir como padrão no KDE e garantir cobertura de acentos, emoji e outros alfabetos.

## Dados verificados
`fonts-inter` (4.0 no 24.04, 4.1 no 26.04) e `fonts-jetbrains-mono` (2.304) existem nas duas bases. As duas são licenciadas OFL (ver `THIRD-PARTY.md`).

## Especificação
- Fonte do sistema: Inter 10 pt. Fixa: JetBrains Mono 11 pt. Títulos de janela: Inter Semibold.
- A string de fonte do Qt/KDE (`kdeglobals`, chaves `font`, `fixed`, `menuFont`, `toolBarFont`, `smallestReadableFont`) **deve ser gerada pelo próprio KDE** (Configurações, Fontes) e copiada para `/etc/skel`, porque o formato muda entre versões do Qt.
- Cobertura: `fonts-noto-color-emoji` (10,5 MiB instalados no 26.04) entra por padrão. **`fonts-noto-cjk` pesa 89 MiB e não entra na ISO por padrão**: fica como pacote opcional para quem escrever em japonês, chinês ou coreano (instalável pelo Discover). A instalação em um idioma CJK pode puxá-lo pelo `try_install` de pacotes de idioma ({{B5}}). Observação: `fonts-inter` já ocupa 20,8 MiB e `fonts-jetbrains-mono` 7,3 MiB. Confirmar os nomes na base escolhida.
- GTK: `fontconfig` deve apontar `sans-serif` para Inter e `monospace` para JetBrains Mono para apps GTK e Electron.
- Renderização: antialiasing e *hinting* leve por padrão, conforme o DPI ({{G5}}).

## Tarefas
- [ ] Configurar `kdeglobals` e `fontconfig` em `danos-defaults` ({{A9}})
- [ ] Verificar os pacotes de emoji e CJK na base e o impacto no tamanho
- [ ] Testar Qt, GTK, Electron e Firefox
- [ ] Incluir amostra visual (capturas) no guia

## Critérios de aceite
- [ ] Apps Qt, GTK e Firefox usam Inter e JetBrains Mono conforme o definido
- [ ] Acentos, `ç` e emoji renderizam sem quadrados; um texto em japonês renderiza corretamente **depois** de instalar o pacote CJK opcional
