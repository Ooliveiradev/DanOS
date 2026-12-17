---
key: D2
size: L
---
**Épico:** {{ED}}
**Requisitos:** RF03, RNF06
**Dependências:** {{A11}}

## Problema
O Calamares é um motor: o comportamento vem do `settings.conf` (sequência de módulos) e dos arquivos em `modules/`. Precisamos de uma configuração própria, segura (sem senha padrão), sem partes específicas do Ubuntu que não usamos (Snap, OEM) e com licença compatível.

## Dados verificados (configuração do Kubuntu 26.04, como referência)
- Sequência de telas: `welcome`, `locale`, `keyboard`, `partition`, `users`, `summary`.
- Sequência de execução: `partition`, `mount`, `unpackfs`, `machineid`, `fstab`, `locale`, `keyboard`, `localecfg`, `luksbootkeyfile`, `users`, `displaymanager`, `networkcfg`, `hwclock`, `initramfscfg`, `initramfs`, `grubcfg`, `bootloader`, `packages`, `umount`, depois a tela `finished`.
- `unpackfs` copia de `/cdrom/casper/filesystem.squashfs`.
- `users.conf`: sem login automático, sem senha de root, grupo sudo, senha com mínimo de 8 caracteres e validação `libpwquality`.
- `displaymanager.conf`: `sddm` e sessão `plasma`.
- `partition.conf`: `efiSystemPartition: /boot/efi`, `luksGeneration: luks2`, escolhas de swap `none` e `file`, sistemas de arquivos `ext4`, `btrfs` e `xfs`.
- **Licença: GPL-3+.** Não copiar.

## Escopo
Escrever os arquivos de configuração do DanOS e empacotá-los em `danos-installer-config` ({{A9}}). Marca visual e slideshow ficam em {{D1}}. Bootloader em {{D3}}. Criptografia em {{D4}}.

## Especificação
- Sequência própria, baseada na documentação do Calamares 3.3, **sem** módulos de Snap, OEM nem os de seleção de pacotes do Ubuntu.
- Origem do sistema: `unpackfs` com o caminho definido pela ferramenta de {{A11}}.
- **Usuário:** nome completo, usuário, nome do computador, senha com requisitos mínimos (padrão da configuração de referência: 8 caracteres). Sem senha padrão (T-INS-06). Opção de login automático **desligada** por padrão. Sem senha de root.
- **Particionamento:** apagar disco (padrão), manual e "instalar ao lado" (sem redimensionar Windows na v0.1, ver {{J1}}). `ext4` como padrão e `btrfs` como opção ({{D8}}). Swap: arquivo ou nenhum, `zram` já cobre o básico ({{B7}}).
- **Resumo antes de gravar:** lista de operações em disco.
- **Pacotes pós-instalação:** módulo `packages` com `remove` da lista de {{B8}} e `try_install` dos pacotes de idioma ({{B5}}).
- **Registro:** logs em `/var/log/danos-installer/` e cópia para o usuário no fim (ver {{J1}}).
- **Rede:** não obrigatória para instalar.

## Tarefas
- [ ] Ler a documentação dos módulos do Calamares 3.3 usados e listar as chaves de cada `.conf`
- [ ] `settings.conf` próprio com a sequência acima
- [ ] `users.conf`, `partition.conf`, `unpackfs.conf`, `displaymanager.conf`, `packages.conf`, `welcome.conf` próprios
- [ ] Pacote `danos-installer-config` ({{A9}}) e instalação na ISO
- [ ] Teste de instalação completa em VM UEFI e BIOS ({{A3}}, T-INS-01, T-INS-02)
- [ ] Confirmar que nenhum arquivo foi copiado do Kubuntu (revisão de licença)

## Critérios de aceite
- [ ] T-INS-01 e T-INS-06 passam
- [ ] Nenhum módulo de Snap ou OEM na sequência
- [ ] `reuse lint` passa e `THIRD-PARTY.md` está atualizado
