---
key: EF
---
Padrões seguros, nenhuma telemetria sem consentimento e uma cadeia de suprimentos em que o usuário possa confiar, do código ao `.iso`.

## Definição de pronto do épico
- [ ] Lista pública e verificada dos destinos de rede que o sistema contata sozinho.
- [ ] Nenhuma porta de rede aberta para fora por padrão.
- [ ] Releases assinadas, com chave de release controlada e procedimento de rotação.
- [ ] CI com actions fixadas por SHA, dependências verificadas e SBOM por release.
- [ ] Política de user namespaces decidida e documentada (impacta Podman rootless, {{E2}}).

## Fatos verificados que moldam este épico
Fonte: índice de pacotes do Ubuntu 24.04 e 26.04 e documentação pública.
- Existem na base padrão pacotes que contatam serviços externos: `ubuntu-report`, `apport`, `whoopsie`, `popularity-contest`, `motd-news-config`, `ubuntu-pro-client` (e o antigo `ubuntu-advantage-tools`) e `network-manager-config-connectivity-ubuntu`. O que cada um envia **precisa ser confirmado por captura de tráfego** ({{F1}}).
- O Ubuntu 24.04 e posteriores restringem user namespaces sem privilégio via AppArmor por padrão. Isso quebra Podman e Docker rootless sem perfil específico.
- `syft`, `trivy`, `cyclonedx-python`, `spdx-tools` e `actionlint` **não existem** nos arquivos do 24.04 e do 26.04. Existem `gitleaks`, `lynis`, `reuse`, `minisign`, `debsums` e `diffoscope`.
- Já feito no PR #90: permissões mínimas nos workflows, actions fixadas por SHA, `CODEOWNERS`, DCO, secret scanning com *push protection*, relato privado de vulnerabilidades.

## Ordem sugerida
{{F5}} cadeia de suprimentos (inclui os PRs do Dependabot), {{F1}} auditoria de telemetria, {{F2}} firewall, {{F3}} hardening, {{F6}} SBOM, {{F4}} chave de release.

## Riscos
- Segurança sem medição vira discurso. Cada afirmação do guia do usuário sobre segurança ou privacidade deve apontar para um teste.
