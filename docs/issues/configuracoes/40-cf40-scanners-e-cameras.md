---
key: CF40
parent: ECF
title: Scanners e câmeras: página de dispositivos e privacidade da câmera
labels: type: feature | area: theme | priority: low
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas propostas RF26-39 e RF26-40; RF26-32 como vizinha), RF18 (relacionado: a Privacidade mostra os coletores; esta página não os substitui), RNF02, RNF06, RNF07
**Dependências:** {{CF22}}, {{CF29}} (PR #179 deixou "scanners" e "câmeras" fora da entrega). Relaciona-se com {{CF34}} (permissões de aplicativos Flatpak) e {{CF18}} (Privacidade). **Marco:** v0.3 (`docs/04-roadmap.md`).

## Problema
O Windows junta "Impressoras e scanners" e "Câmeras" em Bluetooth e dispositivos. O mapa do DanOS (`docs/configuracoes-paginas.md`) lista as Câmeras como "a confirmar" e o CF29 não entregou scanners nem câmeras. Hoje a pessoa que liga um scanner não tem onde ver se ele foi reconhecido, e quem se preocupa com privacidade não tem onde ver nem revogar o acesso de um aplicativo à câmera. Esta issue define o que o `resolute` oferece e o que a página cobre, sem prometer o que o sistema não consegue fazer.

## Dados verificados
Fonte, salvo indicação: `Packages.gz` e `Contents-amd64` do arquivo Ubuntu `resolute` e `resolute-updates`, consultados em 2026-12-19.
- **[V]** Scanners (SANE): `libsane1` e `sane-utils` 1.4.0-1ubuntu1 (`main`), `sane-airscan` 0.99.36-2ubuntu1 (`main`, instala `etc/sane.d/dll.d/airscan`; scanners de rede e USB por eSCL), `ipp-usb` 0.9.31-1 (`main`), `libsane-hpaio` do `hplip` 3.24.4 (`main`, `etc/sane.d/dll.d/hplip`).
- **[V]** Aplicativos de digitalização: `skanpage` e `skanlite` 25.12.3-0ubuntu1 (`universe`; `usr/bin/skanpage`, `usr/bin/skanlite`, com `.desktop`), `simple-scan` 48.1-0ubuntu3 (`main`, aplicativo GNOME).
- **[V]** Câmeras: `kamoso` 25.12.3-0ubuntu1 (`universe`, `usr/bin/kamoso`, `org.kde.kamoso.desktop`); `kamera` 4:25.12.3-0ubuntu1 (`universe`) traz `kcm_kamera.so` em `systemsettings_qwidgets/` (descrição do pacote: "digital camera support for KDE applications"; módulo em `systemsettings_qwidgets/`, ou seja, provável QtWidgets e **não** hospedável, como o `kcm_solid_actions`; que trate de câmeras PTP é **[NV]**) e `kcm_kamera.desktop`.
- **[V]** Câmera por portal: a documentação do `xdg-desktop-portal` define `org.freedesktop.portal.Camera` com a propriedade `IsCameraPresent` e os métodos `AccessCamera` e `OpenPipeWireRemote` (flatpak.github.io/xdg-desktop-portal, lido em 2026-12-19). `xdg-desktop-portal-kde` 6.6.4 (`resolute`) e 6.6.7 (`resolute-updates`). `wireplumber` 0.5.13-1ubuntu1 (`main`). **[V, na `main`]** `pipewire` está em `iso/config/package-lists/desktop.list.chroot`; `wireplumber` também (`desktop.list.chroot`).
- **[V]** `kcm_app-permissions` (pacote `kde-config-flatpak`, `universe`) existe e é um módulo `systemsettings/` (provável QML **[NV]**).
- **[V, na `main`]** Nenhum dos pacotes `skanpage`, `skanlite`, `kamoso`, `kamera`, `sane-utils`, `sane-airscan`, `simple-scan` nem `kde-config-flatpak` aparece nas listas `iso/config/package-lists/*`; a presença na ISO pelas dependências do Kubuntu é **[NV]** (conferir no manifesto do artefato `danos-iso`).
- **[NV]** Como o portal guarda a permissão de câmera por aplicativo (tabela do `PermissionStore`, nome e chave) e se o `kcm_app-permissions` a mostra e permite revogar. Decide o caminho da seção de privacidade.
- **[NV]** Aplicativos que **não** são Flatpak (instalados por `.deb`) não passam pelo portal e abrem `/dev/video*` ou o PipeWire direto: a revogação por aplicativo só alcança os que usam o portal. A confirmar na ISO.
- **[NV]** Como listar scanners sem processo externo (API `libsane` ou `scanimage -L`, que é um programa de terminal e não pode ser pedido ao usuário, mas pode ser chamado pelo motor) e câmeras (PipeWire por `libpipewire`, ou `Solid`/V4L).
- **[V]** O `sane-airscan` procura scanners de rede sozinho: no `airscan.conf` de referência, `discovery = enable` é o padrão e cobre DNS-SD (mDNS, pelo `avahi`) e WS-Discovery, desligável com `discovery = disable` (github.com/alexpevzner/sane-airscan, `airscan.conf`, ramo `master`, lido em 2026-12-19; que a versão 0.99.36 do `resolute` mantenha o mesmo padrão é **[NV]**). Como o pacote traz `etc/sane.d/dll.d/airscan` **[V]**, instalá-lo na ISO basta para que listar scanners (o que o `SaneBackend` faz) envie consultas multicast na rede local. Isso toca a decisão do dono sobre descoberta de rede (hoje o `cups-browsed` está mascarado, RNF06; ver o mapa). Que o `sane-airscan` já entre na ISO por dependência do Kubuntu é **[NV]**.

## Escopo
Uma página própria `scanners-cameras` (`source: {"type": "qml"}`) no grupo Conectividade, ao lado de Impressoras (**disposição: pendência do dono**), com:
- **Scanners:** lista dos scanners que o SANE reconhece (nome, conexão USB ou rede), com "Abrir o aplicativo de digitalização" (RF26-39) e a mensagem "Nenhum scanner encontrado" com o que verificar (cabo, ligar o aparelho), sem comando para copiar.
- **Câmeras:** lista das câmeras vistas pelo PipeWire, com "Abrir o aplicativo de câmera" (**opcional**, depende da decisão do app, abaixo).
- **Privacidade da câmera:** lista dos aplicativos com permissão de câmera concedida pelo portal e "Revogar" por aplicativo (RF26-40), nas condições do dado **[NV]** acima. Se a leitura do `PermissionStore` não for viável, a seção abre o módulo `kcm_app-permissions` hospedado (**plano B**).
- O que a página **não** faz e diz: "Aplicativos fora do sandbox podem usar a câmera sem passar por aqui", em pt-BR e en-US.

## Fora de escopo
- Impressoras (já em {{CF29}}).
- Adicionar scanner de rede por IP ou configurar `sane.d` (exige `root` e arquivo do sistema; só depois de decisão do dono sobre descoberta de rede).
- Bloquear a câmera para todos os aplicativos (interruptor de hardware, regra `udev` ou módulo do kernel): é mudança de segurança com efeito no sistema inteiro, **decisão do dono**; a página não finge fazê-lo.
- Câmeras digitais de fotografia (`kcm_kamera`) e a importação de fotos: ligadas às ações de {{CF38}}.
- Escolha final do aplicativo de digitalização (decisão do dono, abaixo).

## Especificação
- **Motores:** `SaneBackend` (lista scanners) e `CameraBackend` (lista câmeras e lê e revoga permissões do portal), classes C++ em `settings/src` (nomes provisórios). Nenhum comando de terminal é mostrado; o motor pode chamar a biblioteca (preferido) ou um programa do sistema com tempo limite, sem `shell`. A página QML só chama os motores.
- **Privilégios:** nenhuma ação de administrador. Revogar a permissão é do usuário; o app nunca roda como administrador.
- **Estados:** sem o pacote SANE, "Suporte a scanners não instalado" e nenhum erro; sem câmera, "Nenhuma câmera encontrada"; sem o portal, a seção de privacidade fica indisponível com o motivo.
- **Pacotes na ISO:** hoje nenhum aplicativo de digitalização é declarado na `main`. Escolher um e declarar na lista de pacotes é **decisão do dono** (opções e recomendação abaixo). O custo em MiB da escolha é medido no artefato `danos-iso` do PR, contra o da `main` (limite do tamanho da ISO: 3,5 GiB; RNF02), e vai no corpo do PR.
- **Busca:** opções `scanners-cameras/scanner-list` e `scanners-cameras/camera-permissions` (ids reservados no mapa), com `anchor` e palavras-chave pt-BR e en-US ("scanner", "digitalizar", "câmera", "webcam", "permissão").
- **Plano de PRs:** PR 1 página com Scanners e Câmeras (somente leitura); PR 2 permissões da câmera por aplicativo.

## Tarefas
- [ ] Decisão do dono: aplicativo de digitalização e de câmera (ver pendências)
- [ ] Spike: conferir no `resolute` real (VM) a tabela de permissão da câmera no portal e o que o `kcm_app-permissions` mostra; conferir como listar scanners e câmeras sem terminal
- [ ] Motores `SaneBackend` e `CameraBackend`
- [ ] Página QML, entrada no catálogo e opções de busca
- [ ] Seção de privacidade da câmera (ou plano B com o `kcm_app-permissions`)
- [ ] Declarar o pacote escolhido na ISO e medir o custo (se o dono decidir)
- [ ] Atualizar o mapa `docs/configuracoes-paginas.md` com a página entregue (RF26-39 e RF26-40 são **propostas**: só viram tarefas do RF26 se o dono alterar o requisito)
- [ ] Roteiro com scanner e câmera reais (dono)

## Critérios de aceite
- [ ] Com o SANE simulado (dispositivo `test` do backend `test` do `sane-backends`, **a confirmar**), o scanner de teste aparece na lista e a página mostra "Nenhum scanner encontrado" quando a lista está vazia (RF26-39)
- [ ] "Abrir o aplicativo de digitalização" executa o `.desktop` do aplicativo escolhido; teste com `.desktop` falso confere o comando, sem terminal
- [ ] Com o `PermissionStore` simulado, o aplicativo de teste com permissão de câmera aparece na lista e "Revogar" a retira, confirmado por leitura independente do armazenamento (RF26-40)
- [ ] Sem câmera, sem scanner, sem SANE e sem portal, cada seção mostra a mensagem e nenhum erro
- [ ] A página diz, na seção da câmera, que aplicativos fora do sandbox não passam pelo portal
- [ ] Nenhum pacote da ISO além do decidido pelo dono; custo em MiB e tamanho da ISO (limite 3,5 GiB) no corpo do PR
- [ ] Nenhum dado enviado (RNF06). A página não liga nem desliga a descoberta de rede; o tráfego que a listagem de scanners gera na rede (mDNS e WS-Discovery do `sane-airscan`) é medido numa captura de pacotes na VM, registrado no PR e segue a decisão 3 do dono
- [ ] Textos em pt-BR e en-US; teclado completo
- [ ] Itens que exigem scanner ou câmera reais constam "não executado" com o roteiro, nunca como aprovados

## Decisões de design pendentes do dono
Decisões de produto (com opções e recomendação, sem decidir aqui):
1. **Aplicativo de digitalização:** (a) `skanpage` (Qt 6, KDE, `universe`; recomendado por combinar com o Plasma); (b) `skanlite` (KDE, mais antigo); (c) `simple-scan` (GTK, `main`); (d) nenhum, só listar. O custo em MiB de cada um é **a medir**.
2. **Aplicativo de câmera:** `kamoso` ou nenhum (a página só lista e gerencia a permissão).
3. **Descoberta de scanners de rede (`sane-airscan`, mDNS e WS-Discovery):** ligada por padrão ou não (inclui listar só scanners locais), coerente com a decisão pendente sobre `cups-browsed` no mapa.
4. **Onde fica a permissão de câmera por aplicativo:** nesta página, na de Privacidade e segurança ({{CF34}}, onde o RF26-32 cobre a revogação de permissões Flatpak) ou na Privacidade ({{CF18}}); a sobreposição não foi decidida.
5. **Bloqueio global da câmera** (fora desta issue): se o dono o quer, vira issue própria.
Design: ícones (Breeze, provisórios), disposição ao lado das Impressoras, textos finais.

## Riscos
- Dar falsa sensação de privacidade: aplicativos fora do sandbox ignoram o portal. Mitigação: aviso explícito na página e critério de aceite que o confere.
- Formato do `PermissionStore` diferente do suposto. Mitigação: spike antes do código e plano B com o `kcm_app-permissions`.
- Hardware real: scanner e câmera não existem em VM de CI. Mitigação: SANE e portal simulados e roteiro ao dono.
- Custo na ISO (limite 3,5 GiB). Mitigação: decisão do dono antes de declarar pacote e medição no PR.
- Descoberta de rede sem consentimento: listar scanners com o `sane-airscan` instalado já gera tráfego multicast, mesmo que a página não ligue nada. Mitigação: decisão 3 acima antes de declarar o pacote; medição no PR.
