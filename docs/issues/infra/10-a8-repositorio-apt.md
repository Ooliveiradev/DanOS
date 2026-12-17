---
key: A8
size: L
---
**Épico:** {{EA}}
**Requisitos:** RF35
**Dependências:** {{A9}}

## Problema
O DanOS precisa entregar atualizações dos pacotes próprios (`danos-*`) sem lançar uma nova ISO. Isso exige um repositório apt.

## Escopo
Publicar um repositório apt assinado com os pacotes de {{A9}} e configurá-lo na ISO.

## Especificação
- Gerenciamento do índice com `reprepro` ou `aptly`. **Verificado:** ambos existem no arquivo do 24.04 (`reprepro` 5.3.1, `aptly` 1.5.0) e do 26.04 (`reprepro` 5.4.6, `aptly` 1.6.2).
- Estrutura: `dists/<codinome>/main/binary-amd64/` com `Release`, `InRelease` e `Packages`.
- **Assinatura:** chave GPG **dedicada** ao repositório, separada da chave de release das ISOs ({{F4}}). Chave pública instalada em `/usr/share/keyrings/danos-archive-keyring.gpg` e referenciada com `signed-by=` na entrada `sources`. Não usar `apt-key`.
- Fonte `sources` em formato deb822: `/etc/apt/sources.list.d/danos.sources`.
- **Hospedagem:** GitHub Pages é uma opção simples para arquivos pequenos. Conferir os limites vigentes de tamanho e banda no site do GitHub antes de adotar. Alternativa: o mesmo destino escolhido em {{A12}}.
- Prioridade (`apt preferences`): pacotes `danos-*` vêm só do nosso repositório. Nenhum pacote do Ubuntu é substituído.
- Retenção: manter as últimas versões de cada pacote e um instantâneo por release.

## Tarefas
- [ ] Escolher a ferramenta de repositório e a hospedagem
- [ ] Gerar a chave do repositório e definir o armazenamento seguro (nunca em segredo acessível a PRs)
- [ ] Job de publicação que roda só em `main` e tags
- [ ] Incluir chave e `danos.sources` na ISO
- [ ] Teste em contêiner: `apt update && apt install danos-appearance` a partir do repositório

## Critérios de aceite
- [ ] `apt update` sem avisos de assinatura
- [ ] Atualização de um pacote próprio chega a um sistema instalado
- [ ] A chave privada não está em nenhum workflow acessível a forks

## Riscos
- Perder ou vazar a chave obriga a trocar o keyring em todos os sistemas instalados. Documentar o procedimento de rotação antes do primeiro uso.
