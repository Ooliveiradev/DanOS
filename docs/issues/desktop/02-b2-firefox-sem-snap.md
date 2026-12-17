---
key: B2
size: M
---
**Épico:** {{EB}}
**Requisitos:** RF31, RF32
**Dependências:** {{A1}}

## Problema
No Ubuntu, `apt install firefox` instala um pacote que **instala o Snap** (verificado: `firefox` 1:1snap1-… no 24.04 e no 26.04 é um pacote de transição ou instalador do Snap). O mesmo vale para `thunderbird`. Isso quebra o requisito de não ter Snap (RF32). Ao mesmo tempo, o usuário espera um navegador funcional logo na instalação.

## Alternativas
| Alternativa | Prós | Contras |
|---|---|---|
| **Repositório APT oficial da Mozilla** | `.deb` mantido pela Mozilla, atualizações pelo `apt` | Fonte externa durante o build ({{A10}}) e no sistema instalado. |
| Flatpak (Flathub) | Sandbox, atualizações independentes | Aumenta a ISO se pré-instalado, ou exige rede no primeiro uso. |
| PPA de terceiros | Simples | Terceiros mantêm o pacote: pior cadeia de confiança. **Não adotar.** |

## Recomendação
Repositório APT oficial da Mozilla, como padrão. Flatpak do Firefox como alternativa documentada.

## Especificação (Mozilla APT)
Segundo a página oficial de instalação da Mozilla:
- Chave de assinatura baixada de `https://packages.mozilla.org/apt/repo-signing-key.gpg` e guardada em `/etc/apt/keyrings/packages.mozilla.org.asc`. **Verificar a impressão digital** publicada pela Mozilla antes de aceitar a chave, e registrar o valor esperado no script de build.
- Fonte `sources` com `Signed-By:` apontando para essa chave. Sem `apt-key`.
- Preferência `apt` que dê prioridade ao repositório da Mozilla sobre o pacote do Ubuntu (a regra de `Pin: origin packages.mozilla.org` com prioridade alta, conforme a página da Mozilla; **conferir o texto atual** na implementação).
- Manter a regra que impede o `snapd` (`iso/config/includes.chroot/etc/apt/preferences.d/nosnap.pref`).
- Pacotes de idioma: confirmar o nome do pacote de pt-BR no repositório da Mozilla.

## Tarefas
- [ ] Script de build que adiciona a chave com verificação de impressão digital
- [ ] `sources` e `preferences.d` para a Mozilla, empacotados em `danos-defaults` ({{A9}})
- [ ] Firefox como navegador padrão do Plasma
- [ ] Verificar que `apt policy firefox` mostra a origem da Mozilla
- [ ] Verificar que `snap` e `snapd` não estão instalados e que `apt install snapd` é recusado
- [ ] Documentar a alternativa Flatpak e o aviso sobre `thunderbird`
- [ ] Registrar a dependência externa em `THIRD-PARTY.md`

## Critérios de aceite
- [ ] T-BLD-04: `command -v snap` vazio
- [ ] Firefox abre e navega, com idioma correto
- [ ] Atualizações do Firefox chegam pelo Discover/`apt`

## Riscos
- A Mozilla pode mudar a URL da chave ou do repositório. O script deve falhar de forma clara, e a verificação de impressão digital evita aceitar uma chave trocada.
