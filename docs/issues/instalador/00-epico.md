---
key: ED
---
Instalação gráfica com Calamares, em UEFI e BIOS, com criptografia opcional, Secure Boot e drivers de vídeo automáticos. Fluxo em `docs/06-instalador.md`.

## Definição de pronto do épico
- [ ] A ISO instala o DanOS apagando o disco, em UEFI e em BIOS, em VM, sem passos manuais.
- [ ] Opção de criptografia LUKS2 funciona e o sistema inicia pedindo a senha.
- [ ] Secure Boot ativo no sistema instalado ({{D5}}).
- [ ] Driver NVIDIA instalado automaticamente quando há GPU compatível ({{D6}}).
- [ ] O sistema instalado não tem usuário live, login automático nem restos do instalador ({{B8}}).
- [ ] O instalador está em pt-BR e en-US, com a marca do DanOS.

## Fatos verificados que moldam este épico
Fonte: pacote `calamares-settings-kubuntu` 26.04.12 baixado do arquivo oficial do Ubuntu e índice de pacotes.
- O Calamares do Ubuntu 26.04 é a 3.3.14 (24.04: 3.3.5). A configuração do Kubuntu usa `/etc/calamares/settings.conf`, `/etc/calamares/modules/*.conf` e `/etc/calamares/branding/<nome>/`.
- O Kubuntu copia o sistema de `/cdrom/casper/filesystem.squashfs` (módulo `unpackfs`), ou seja, parte de uma ISO baseada em `casper`.
- O Kubuntu remove o ambiente live no fim, pelo módulo `packages` (`^live-*`, `calamares` e outros).
- Esses arquivos são **GPL-3+**. Este repositório é MIT. **Não copiar** arquivos do Kubuntu: usá-los só como referência e escrever a configuração própria a partir da documentação do Calamares, ou aceitar a licença GPL nos arquivos derivados e registrá-la em `THIRD-PARTY.md`.
- `calamares-settings-ubuntu` **não existe** nas duas bases. Existem `calamares-settings-kubuntu` e `calamares-settings-ubuntu-common`, que trazem módulos do mecanismo Snap que não queremos.

## Ordem sugerida
{{D2}} módulos e usuário, {{D3}} bootloader, {{D1}} marca, {{B8}} limpeza, {{D5}} Secure Boot, {{D4}} LUKS, {{D6}} NVIDIA, {{D7}} primeiro login, {{D8}} Btrfs e snapshots.

## Riscos
- O instalador reparticiona discos. Qualquer erro aqui pode destruir dados. Testar sempre em VM e só depois em hardware sacrificável.
- Depende da ferramenta de build da ISO ({{A11}}): o caminho do `squashfs` e o mecanismo live mudam conforme a escolha.
