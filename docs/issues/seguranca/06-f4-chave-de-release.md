---
key: F4
size: M
---
**Épico:** {{EF}}
**Dependências:** {{A12}}

## Problema
Uma ISO só é confiável se o usuário puder verificar quem a publicou. Isso exige uma chave de assinatura bem guardada e um procedimento claro, **antes** da primeira release pública.

## Dados verificados
`minisign` existe (0.11 e 0.12), assim como `gnupg` (2.4) e `yubikey-manager` (5.2 e 5.8). `docs/08-releases.md` já prevê assinatura GPG de `SHA256SUMS`.

## Decisões
1. **Formato:** GPG separado (`SHA256SUMS.sig`), por ser o método que o usuário de Linux já tem à mão. `minisign` como alternativa documentada, se a simplicidade pesar mais.
2. **Onde a chave vive:** chave privada **fora do CI**, em dispositivo físico (token com suporte a OpenPGP) ou em máquina offline.
3. **Quem assina:** a assinatura é feita manualmente pelo mantenedor, depois que o CI gera e publica os hashes. O CI nunca tem acesso à chave.

## Especificação
- Chave mestra para certificação, subchave de assinatura em token. Prazo de validade de 2 anos, com rotação documentada.
- **Certificado de revogação** gerado na criação e guardado em local separado.
- **Impressão digital** publicada em `README.md`, no site ({{I6}}), em `SECURITY.md` e nos servidores de chaves.
- **Procedimento de release:** baixar o artefato do CI, conferir o hash, assinar, anexar a assinatura à Release.
- **Verificação do usuário:** `gpg --verify SHA256SUMS.sig SHA256SUMS` e `sha256sum -c`, em `docs/09-guia-usuario.md`.
- **Compromisso da chave:** plano de comunicação e revogação.
- **Separação de chaves:** a chave do repositório apt ({{A8}}) é outra.

## Tarefas
- [ ] Gerar a chave e o certificado de revogação em ambiente confiável
- [ ] Escolher e documentar o dispositivo de guarda
- [ ] Publicar a impressão digital nos locais acima
- [ ] Atualizar `docs/08-releases.md` com o procedimento final
- [ ] Teste completo: release de teste assinada e verificada por outra máquina
- [ ] Documentar rotação e revogação

## Critérios de aceite
- [ ] Release de teste verificável pelo guia do usuário
- [ ] Nenhum segredo da chave em repositório, CI ou ambiente de nuvem
- [ ] Certificado de revogação existe e foi testado em um chaveiro descartável
