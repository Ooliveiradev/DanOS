---
key: E5
size: S
---
**Épico:** {{EE}}
**Requisitos:** RF24
**Dependências:** {{A1}}

## Problema
Flatpak e Flathub dão acesso a milhares de apps sem Snap. O hook atual tenta `flatpak remote-add` dentro do chroot do build, o que pode falhar por falta de rede ou de serviços, e a falha é silenciada por `|| true`.

## Dados verificados
`flatpak` (1.14.6 no 24.04 e 1.16.6 no 26.04) e `plasma-discover-backend-flatpak` existem. `xdg-desktop-portal-kde` existe (portais para apps em sandbox).

## Especificação
- **Quando adicionar o remote:** o método mais robusto é um arquivo de remote instalado pelo pacote (`/etc/flatpak/remotes.d/flathub.flatpakrepo`) em vez de rodar `flatpak remote-add` no build. **Confirmar** o suporte e o formato do diretório `remotes.d` na versão da base.
- **Alternativa:** unit de primeira execução (`danos-flathub.service`) que adiciona o remote quando houver rede, de forma idempotente.
- **Sem `|| true`:** falhas no hook devem aparecer no build.
- **Escopo:** `--system` (todo o sistema), para o Discover enxergar.
- **Segurança:** o `.flatpakrepo` oficial do Flathub traz a chave GPG. Registrar a origem e o hash esperado.
- **Apps sem Snap:** nada no sistema deve redirecionar para Snap.
- **Integração:** apps Flatpak devem seguir o tema claro/escuro via portal ({{C7}}).

## Tarefas
- [ ] Escolher entre `remotes.d` e serviço de primeira execução, com teste
- [ ] Remover o `|| true` do hook e tratar falhas
- [ ] Teste T-DEV-04 e instalação de um app de exemplo pelo Discover
- [ ] Documentar como adicionar outros remotes

## Critérios de aceite
- [ ] `flatpak remotes` lista `flathub` no primeiro boot
- [ ] Discover instala e atualiza um app do Flathub
- [ ] O app instalado respeita o tema claro e escuro
