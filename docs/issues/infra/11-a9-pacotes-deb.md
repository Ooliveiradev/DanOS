---
key: A9
title: Empacotar os componentes próprios do DanOS como .deb
size: M
---
**Épico:** {{EA}}
**Requisitos:** RF11, RF12, RNF08
**Dependências:** {{A11}}

## Problema
Hoje o conteúdo próprio do DanOS entra na imagem por cópia direta (`includes.chroot`). Pacotes `.deb` permitem versionar, atualizar e remover com `apt`, e são pré-requisito do repositório ({{A8}}).

## Escopo
Empacotar o que já existe e definir a convenção para o que vem depois.

## Pacotes iniciais
| Pacote | Conteúdo | Origem |
|---|---|---|
| `danos-appearance` | `/usr/bin/danos-appearance`, autostart em `/etc/xdg/autostart/` | `iso/config/includes.chroot/usr/bin/danos-appearance` |
| `danos-defaults` | `kwinrc` padrão em `/etc/skel`, preferência contra Snap, sysctl e ajustes | `iso/config/includes.chroot/etc/` |
| `danos-theme` | tema, esquemas de cores, Look and Feel | criado em {{C1}} a {{C4}} |
| `danos-grub-theme` | tema do GRUB | {{N2}} |
| `danos-keyring` | chave do repositório apt | {{A8}} |

## Especificação
- Um diretório `packages/<nome>/` com `debian/` (`control`, `changelog`, `rules`, `install`, `copyright` em formato DEP-5 com SPDX).
- `debhelper-compat` na versão disponível na base escolhida. **Verificado:** `debhelper` (13.14 no 24.04, 13.31 no 26.04), `lintian`, `dh-make` e `devscripts` existem nas duas bases.
- Versão: igual à do DanOS (`0.1.0`), com revisão `-1`.
- Build em contêiner da base: `dpkg-buildpackage -us -uc -b`, validado com `lintian`.
- `Depends:` mínimo e correto. **Verificado no 26.04:** `kwriteconfig6` vem de `libkf6config-bin` e `plasma-apply-colorscheme` vem de `plasma-workspace`. No 24.04 o equivalente é a série 5 (`kwriteconfig5`). Sem `Recommends` que engordem a ISO.
- Scripts de manutenção (`postinst`) devem ser idempotentes e não pedir entrada do usuário.

## Tarefas
- [ ] Estrutura `packages/` e script `scripts/build-debs.sh`
- [ ] Empacotar `danos-appearance` e `danos-defaults`
- [ ] `lintian` limpo (ou exceções justificadas) no CI
- [ ] ISO instala os pacotes via repositório local do build ou `packages.chroot`, conforme {{A11}}
- [ ] Cabeçalhos SPDX/REUSE nos arquivos novos

## Critérios de aceite
- [ ] `dpkg -i` e `apt remove` funcionam sem deixar resíduos
- [ ] Atualizar o pacote atualiza o script no sistema
- [ ] `reuse lint` passa
