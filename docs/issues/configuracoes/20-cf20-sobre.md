---
key: CF20
parent: ECF
title: Página Sobre o DanOS (versão, base, licenças e marca)
labels: type: feature | area: theme | priority: low
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RF19, RNF08, RNF07, RF26 (tarefa RF26-35).
**Dependências:** {{CF22}}, {{CF02}}

> **Ajuste R8-1 (ADR 0005):** a página é do app de Configurações ({{CF22}}); onde o texto abaixo diz "pacote do KCM", leia "pacote do app". A dúvida de substituir ou somar com o `kcm_about-distro` do KDE deixa de depender da antiga Fase 2: a página do DanOS é a do app, e o módulo do KDE segue instalado no `systemsettings`.

## Problema
O módulo "Sobre o sistema" do KDE (`kcm_about-distro`, pacote `kinfocenter`) mostra as informações da distribuição, e **não foi verificado** como ele exibe o nome e o logo do DanOS. O DanOS precisa de uma página que diga o que ele é: versão, base, Plasma, licença e informações de marca, sem afirmar nada que não seja verdade.

## Dados verificados
- `kcm_about-distro` existe em `usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/` no pacote `kinfocenter` (lista de `Contents-amd64` do `resolute`, 2026-12-17).
- Base: Kubuntu 26.04.1 com Plasma 6.6.6, somente Wayland (`docs/decisoes/0003-base-ubuntu-e-plasma.md`).
- Licença do código: MIT com REUSE/SPDX (RNF08); arte própria em CC BY-SA 4.0 (`docs/issues/tema/00-epico.md`).
- Marca: `TRADEMARKS.md` existe na raiz do repositório (`docs/README.md`).
- **A confirmar:** de onde ler a versão do DanOS em tempo de execução (`/etc/os-release`, campo `VERSION_ID`, e `/etc/danos-release`, se existir). Conferir o que a ISO grava hoje.
- **A confirmar:** versão do Plasma e do KDE Frameworks por `plasmashell --version` e pacotes, sem chamar rede.

## Escopo
Uma página somente leitura: versão do DanOS, base (Kubuntu e Plasma), kernel, licenças, avisos de marca e links para o repositório e a documentação.

## Fora de escopo
Informações de hardware (já cobertas pelo `kinfocenter`). Registro, atualização ou qualquer botão de envio de dados.

## Especificação
- Dados lidos localmente: `/etc/os-release` (nome, versão), `uname -r`, versão do Plasma, e licenças do repositório. Nada vindo da rede.
- Texto de licença e marca copiado de `LICENSE`, `THIRD-PARTY.md` e `TRADEMARKS.md` empacotados (cópias instaladas em `/usr/share/doc/<pacote do app>/`), não duplicado à mão.
- Botão "Copiar informações" para relatos de problema, **sem** número de série, MAC, UUID de disco ou identificador único da máquina (mesma regra de `docs/hardware.md`).
- Links abrem só por ação do usuário (clique).
- Textos por `i18n()` em pt-BR e en-US.

## Tarefas
- [ ] Definir de onde vem a versão (conferir `/etc/os-release` e o que a ISO grava)
- [ ] Página somente leitura com os dados locais
- [ ] "Copiar informações" sem identificadores únicos, com teste
- [ ] Empacotar os textos de licença e marca no `.deb`
- [ ] Textos pt-BR e en-US e teclado

## Critérios de aceite
- [ ] A página mostra a versão do DanOS igual à de `/etc/os-release`, e a versão do Plasma igual à de `plasmashell --version` (teste automático com valores simulados)
- [ ] "Copiar informações" não contém MAC, UUID, número de série nem nome de usuário (teste automatizado com expressões regulares)
- [ ] A página não faz requisição de rede (RNF06)
- [ ] O texto de licença exibido é o do arquivo empacotado
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
- Logo e identidade na página (a {{C12}} define a marca; até lá, sem logo).
- Disposição da página e nome final da categoria (pergunta 2).
- Quais links externos aparecem.

## Riscos
- Afirmar na página algo sobre a marca que ainda não foi definido. Mitigação: só texto vindo de `TRADEMARKS.md`.
- Duplicação com o `kcm_about-distro`. Mitigação: a página do DanOS é a do app; o módulo do KDE segue instalado e o dono decide se o esconde (épico, item 10).
