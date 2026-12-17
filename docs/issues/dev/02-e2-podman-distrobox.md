---
key: E2
size: M
---
**Épico:** {{EE}}
**Requisitos:** RF21
**Dependências:** {{E1}}

## Problema
O `podman` rootless só funciona com um conjunto de pacotes e configurações que o Ubuntu marca como **recomendados**. Como o build desliga recomendações, o sistema pode instalar o `podman` e ele falhar na primeira execução, o que seria uma péssima primeira impressão para quem desenvolve.

## Risco principal: AppArmor e user namespaces
Segundo a documentação de solução de problemas do Docker rootless, o Ubuntu 24.04 e posteriores **habilitam por padrão a restrição de user namespaces sem privilégio** (`kernel.apparmor_restrict_unprivileged_userns`), e processos só podem criar user namespaces se tiverem um perfil AppArmor que o permita (regra `userns`). Podman rootless e Distrobox dependem disso. **Sem tratamento, o `podman run` de um usuário comum pode falhar com "operation not permitted" logo no primeiro uso.**

- Verificar no 26.04, em usuário novo: valor da sysctl e se o pacote do Podman já traz um perfil AppArmor que permita `userns`.
- **Não** desligar a restrição para o sistema todo (`=0`): relatos da comunidade apontam isso como um passo atrás em segurança, porque devolve a criação de user namespaces a qualquer processo.
- Solução preferida: **perfil AppArmor por binário** (`podman`, `buildah`, `crun` e quem mais precisar) com a regra `userns`, empacotado em `danos-defaults` ({{A9}}).
- Relacionado a {{F3}} (hardening): a política de user namespaces é decisão de segurança do projeto.

## Dados verificados (26.04)
- `podman` **depende** de `conmon`, `crun` ou `runc`, `netavark` e `golang-github-containers-common`.
- `podman` **recomenda** `buildah`, `containers-storage`, `criu`, `dbus-user-session`, `passt`, `slirp4netns`, `uidmap` e `catatonit` (ou `tini`, `dumb-init`).
- `distrobox` depende de `podman` ou `docker.io`, e de `uidmap`.
- Tamanhos: `podman` 80 MiB, `netavark` 18 MiB, `buildah` 122 MiB, `crun` 1,9 MiB, `passt` 0,7 MiB.
- `podman-compose` existe (1.0.6 e 1.5.0). `catatonit` e `tini` existem.

## Especificação
- **Lista explícita:** `podman`, `uidmap`, `passt`, `slirp4netns`, `dbus-user-session`, `netavark`, `aardvark-dns`, `crun`, `catatonit` (conferir o conjunto mínimo com testes), `distrobox`.
- **Sem `buildah` na ISO** (122 MiB, recomendado, não obrigatório). O `podman build` deve funcionar sem ele: **confirmar em teste**. Se não funcionar, reavaliar.
- **Subuid e subgid:** verificar que usuários criados pelo instalador recebem as faixas em `/etc/subuid` e `/etc/subgid`. Se não, adicionar um passo na criação do usuário.
- **Registries:** confirmar que `podman pull alpine` (nome sem prefixo) resolve. Se o Ubuntu não definir registries de busca, configurar `/etc/containers/registries.conf.d/` com o `docker.io` e documentar.
- **Distrobox:** imagem padrão sugerida na documentação (Ubuntu da base ou Debian), e um exemplo de criação.
- **Sessão:** `dbus-user-session` e `loginctl enable-linger` não devem ser necessários para uso interativo. Documentar o caso de serviços em segundo plano.

## Tarefas
- [ ] Lista de pacotes explícita em `dev.list.chroot`
- [ ] Verificar a restrição de user namespaces (`kernel.apparmor_restrict_unprivileged_userns`) e a existência de perfil AppArmor do Podman
- [ ] Perfil AppArmor por binário com `userns`, se necessário (sem desligar a restrição global)
- [ ] Teste: `podman run --rm alpine echo ok` sem root, em usuário recém-criado
- [ ] Teste: `podman build` de um `Containerfile` simples sem `buildah`
- [ ] Teste: `distrobox create` e `enter` em usuário novo
- [ ] Teste de rede: `podman run` com acesso à internet e resolução de nomes entre contêineres
- [ ] Documentar o que fazer se faltar `subuid`

## Critérios de aceite
- [ ] T-DEV-02 e T-DEV-03 passam em usuário criado pelo instalador
- [ ] Nenhuma edição manual de arquivos de sistema foi necessária
- [ ] A restrição de user namespaces continua **ativa** no sistema e o Podman rootless funciona por perfil AppArmor
