<!-- SPDX-License-Identifier: MIT -->
# Roteiro manual: Sobre e Licenças e marcas (CF20, #144)

Para a **VM com 3D** (ou máquina real) com a ISO do DanOS instalada. O CI prova só o que roda em contêiner, em `offscreen` e sem Plasma real: o `kcm_about-distro` carrega no app, mostra o que o hook `0130-marca` grava no `kcm-about-distrorc`, a versão do Plasma é a do pacote `plasma-workspace` (o `plasmashell --version` cai no contêiner; o CI não o confere), o kernel é o em execução e o texto copiado não tem MAC, UUID, "serial" nem o usuário; a página "Licenças e marcas" mostra a nota e cada botão pede o arquivo certo. O resto está **a confirmar** e é o que este roteiro cobre. Nenhum passo exige terminal: abra o app pelo menu e use a barra lateral ou a busca.

| # | Passo | Resultado esperado |
|---|---|---|
| 1 | Configurações, **Sistema**, **Sobre**. | O nome é **DanOS** seguido da versão da ISO (a mesma de `DANOS_VERSION` no `os-release`; ISO de teste mostra `dev`), a linha abaixo diz "Base: Kubuntu 26.04.1 LTS" e o endereço do projeto aparece como link. Anote **qual ícone** aparece ao lado do nome (sem `LogoPath`, o módulo usa o `LOGO` do `os-release` ou o ícone do KDE): é pendência de design (#40). Nenhum "Ubuntu" aparece fora da linha da base. |
| 2 | Confira Plasma, KDE Frameworks, Qt e kernel contra o **Sobre do Plasma** (`systemsettings`/`kinfocenter`) ou o applet de informações. | Os valores batem (Plasma 6.6.6, kernel em execução). |
| 3 | Clique no endereço do projeto. | O navegador abre o site **só depois do clique**. Nada abre ao entrar na página. |
| 4 | Clique em **Copiar detalhes** e cole em um editor de texto. | O texto traz sistema, Plasma, Frameworks, Qt, kernel, plataforma gráfica, processador, memória e placa de vídeo. **Não** traz número de série, MAC, UUID nem o seu nome de usuário. |
| 5 | Na seção de hardware, se aparecer **Número de série** com botão **Mostrar**: clique, autentique (polkit) e confirme que o valor aparece só no diálogo, e que o texto copiado no passo 4 **não** o contém. | Número de série oculto por padrão e fora da cópia. Anote se a linha aparece (depende do `dmidecode` e do helper do KAuth). |
| 6 | **Sistema**, **Licenças e marcas**. | A nota "O DanOS é baseado em Ubuntu, mas não é afiliado à Canonical nem endossado por ela." e três botões. Nada abre sozinho. |
| 7 | Clique em cada botão (licença, componentes de terceiros, aviso de marcas). | Cada arquivo abre no visualizador de texto padrão (`/usr/share/doc/danos/LICENSE`, `THIRD-PARTY.md`, `TRADEMARKS.md`) com o texto do arquivo instalado. Anote qual aplicativo abriu e se o `.md` abre como texto. |
| 8 | Pela busca, procure `sobre`, `versão do danos`, `versão do kernel`, `copiar informações`, `licenças`, `marcas` e `canonical`; repita em inglês (`about`, `kernel version`, `copy details`, `licenses`, `trademarks`). | Cada resultado abre a página certa; os de Licenças e marcas levam o foco ao botão. |
| 9 | Troque o idioma do sistema para en-US e reabra as duas páginas. | Os textos do app (títulos, nota, botões) aparecem em inglês; o texto do módulo do KDE segue o idioma dele. |

Anote o que divergir (ícone ao lado do nome, linhas de hardware, aplicativo que abre o `.md`) na issue #144. Textos e ícones são provisórios; nome e posição das páginas, logo, linhas de hardware e links externos são decisões do dono.
