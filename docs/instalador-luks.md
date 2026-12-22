# Instalador: criptografia de disco (LUKS2)

Issue #48 (RF04, T-INS-03). Opção "Criptografar o disco" nas partições automáticas do Calamares, com LUKS2 e **uma senha só** na inicialização. A configuração está em `iso/config/includes.chroot/etc/calamares/modules/partition.conf` (ver `docs/instalador-calamares.md` para o resto da sequência).

## O que o instalador faz

| Parte | Como fica |
|---|---|
| Tela de partições | Com "Apagar o disco" (ou "Substituir"), aparece a caixa de criptografia com senha e confirmação. Vem **desmarcada** (`preCheckEncryption: false`). **Pendência do dono:** marcada ou desmarcada por padrão. |
| Formato | LUKS2 (`luksGeneration: luks2`), PBKDF argon2id do `cryptsetup` 2.8 (padrão). |
| Layout (GPT, UEFI) | ESP (300 MiB, `/boot/efi`), `/boot` ext4 **sem cifra** (2 GiB), raiz em LUKS2 (ext4 ou btrfs dentro do volume). |
| Layout (BIOS) | Tabela msdos (padrão do Calamares em BIOS): `/boot` ext4 sem cifra e raiz em LUKS2. O GRUB vai para o MBR do disco. |
| Swap | Nenhuma por padrão (zram). Se a pessoa escolher "arquivo de swap", o arquivo fica **dentro** da raiz cifrada (no btrfs, no subvolume `@swap`). Partição de swap não é oferecida. |
| Sistema de arquivos | O `/boot` é sempre ext4, também com a raiz em btrfs (o GRUB lê ext4 em UEFI e BIOS). |
| Pacotes | `cryptsetup` e `cryptsetup-initramfs` no sistema instalado: o `initramfs` do sistema novo inclui o desbloqueio ao gerar o initramfs. O hook `0300` reprova a build se faltarem na imagem. |
| `/etc/crypttab` | Gravado pelo módulo `fstab` (`crypttabOptions: luks`). |

### Por que um `/boot` separado e sem cifra, e uma senha só

O GRUB não abre LUKS2 com argon2id (só PBKDF2). Se o `/boot` ficasse dentro do volume cifrado, o GRUB não leria o kernel; a saída seria LUKS1 (mais fraco, não é o que a spec pede) ou argon2id trocado por PBKDF2 (mais fraco contra força bruta) e uma **segunda** senha, pedida pelo initramfs, evitada só com uma chave embutida no initramfs (`/crypto_keyfile.bin`).

Com o `/boot` fora do volume, o GRUB só lê o kernel e o initramfs; a senha é pedida **uma vez**, pelo initramfs (Plymouth ou texto). O módulo `luksbootkeyfile` continua na sequência de execução (a spec o cita e a base do Kubuntu o usa), mas o Calamares 3.3.14 o **pula** quando há `/boot` separado e não cifrado (`hasUnencryptedSeparateBoot`): não há segunda senha a evitar, então nenhuma chave fica gravada no initramfs. É o mesmo desenho do Kubuntu 26.04.

Custos:

- O `/boot` fica sem cifra: guarda kernel e initramfs (sem dados do usuário e sem a chave do disco). Quem tem o disco em mãos pode trocar o kernel (ataque de "evil maid"); só Secure Boot com o kernel assinado (#49) e a medição por TPM (fora do escopo) fecham isso.
- O layout do Calamares **não é condicional**: o `/boot` de 2 GiB existe em **toda** instalação automática, cifrada ou não, e fica fora dos snapshots do btrfs (#52). **Pendência do dono:** o tamanho (2 GiB provisório; o Kubuntu usa 4 GiB). Com a raiz de 100%, a pessoa que não cifra perde 2 GiB para uma partição a mais.
- O Calamares exibiria um aviso de "partição de boot não cifrada" ao marcar a criptografia; ele fica desligado (`showNotEncryptedBootMessage: false`), e o texto deste documento explica a escolha.

### Aviso de senha esquecida

A spec pede, na tela, o aviso "Se esquecer esta senha, os dados não poderão ser recuperados". O Calamares não tem chave de configuração para esse texto na caixa de criptografia; mostrá-lo na tela de partição exige um módulo QML próprio (não testável nesta etapa, sem Qt no CI). Por ora o aviso está **só nesta documentação** e no roteiro de teste, e o PR registra a pendência. A senha de disco **não** pode ser recuperada: guarde-a, e considere uma segunda chave (abaixo).

### Plymouth

O prompt de senha usa o Plymouth do initramfs: o tema que estiver instalado (hoje o da base; o do DanOS vem na #42/#40). O texto da senha é do `cryptsetup-initramfs` (`Please unlock disk ...`, em inglês: o initramfs não traduz). Sem Plymouth (`nosplash` ou falha), o prompt cai no console de texto, na mesma tela.

### Dual boot

A criptografia do DanOS só toca as partições do DanOS. O Windows não é alterado. Notas sobre BitLocker e a opção "instalar ao lado" estão na issue 0001 e na #98.

### Fora do escopo

TPM, FIDO2 e LUKS1 (decisão do dono). O desbloqueio é só por senha.

## Recuperação

Em todos os casos abaixo, `<disco>` é a partição raiz cifrada (por exemplo `/dev/nvme0n1p3` ou `/dev/sda3`; `lsblk -f` mostra `crypto_LUKS`).

**Abrir o volume pela ISO live (para copiar dados ou reparar o sistema):**

```sh
sudo cryptsetup luksOpen /dev/<disco> danos-raiz     # pede a senha
sudo mkdir -p /mnt/danos && sudo mount /dev/mapper/danos-raiz /mnt/danos
# btrfs: sudo mount -o subvol=@ /dev/mapper/danos-raiz /mnt/danos ; /home em -o subvol=@home
sudo umount /mnt/danos && sudo cryptsetup luksClose danos-raiz
```

**Adicionar uma segunda chave (outra senha), por exemplo a de recuperação guardada em lugar seguro:**

```sh
sudo cryptsetup luksAddKey /dev/<disco>             # pede uma senha existente e a nova
sudo cryptsetup luksDump /dev/<disco>                # deve listar os dois keyslots (0 e 1)
```

**Trocar a senha:** `sudo cryptsetup luksChangeKey /dev/<disco>`. **Remover uma chave:** `sudo cryptsetup luksRemoveKey /dev/<disco>` (nunca remova a última). **Backup do cabeçalho** (um cabeçalho corrompido perde tudo): `sudo cryptsetup luksHeaderBackup /dev/<disco> --header-backup-file ~/luks-cabecalho.img`, guardado **fora** do disco.

**Senha errada no boot:** o initramfs pede a senha de novo (até 3 tentativas) e depois cai no shell do `initramfs` (`(initramfs)`); `reboot` tenta de novo. Não há contagem que apague os dados.

## Como é conferido

- **CI (tests):** `tests/iso/instalador-calamares.bats` (T-CAL-16, 31 a 36): reprova se a criptografia nas partições automáticas sumir, se o `luksGeneration` deixar de ser LUKS2, se o `/boot` separado faltar, estiver cifrado, não for ext4 ou não tiver tamanho fixo, se a raiz tiver `noEncrypt`, se faltar `cryptsetup`/`cryptsetup-initramfs` na imagem, se o `luksbootkeyfile` sair da sequência ou o `crypttabOptions` mudar, ou se este documento perder as seções de recuperação.
- **CI (build da ISO):** o hook `0300` aplica as mesmas conferências ao `/etc/calamares` e ao `dpkg` reais da imagem.
- **Roteiro na VM (T-INS-03; fora do CI, para o worker de VM):** repetir em **UEFI** e em **BIOS**, uma vez com ext4 e outra com **btrfs**.
  1. Instalar com "Apagar o disco" e a caixa "Criptografar o disco" marcada, senha de disco diferente da de usuário. Conferir no Resumo: ESP (só UEFI), `/boot` ext4 de 2 GiB e a raiz como volume LUKS (`luks2`).
  2. Primeiro boot: o GRUB abre **sem** pedir senha; o initramfs pede a senha **uma só vez** (no Plymouth ou no texto); depois o SDDM aparece e o login pede só a senha de usuário (**duas senhas = reprova**; o login automático segue desligado).
  3. No instalado: `lsblk -f` (`crypto_LUKS` na raiz, `/boot` ext4), `sudo cryptsetup luksDump /dev/<disco>` (`Version: 2`, PBKDF `argon2id`), `cat /etc/crypttab` (uma linha `luks-<uuid> UUID=... none luks`), `dpkg -l cryptsetup-initramfs`, `ls /crypto_keyfile.bin` (**não existe**: sem chave embutida), `findmnt /` (`/dev/mapper/luks-...`), `swapon --show` (só zram; com "arquivo de swap" escolhido, o arquivo está em `/`, dentro do volume).
  4. Senha errada no boot: errar uma vez (pede de novo) e acertar na segunda; errar três vezes cai no `(initramfs)` e o `reboot` volta ao prompt.
  5. Recuperação pela ISO live: `luksOpen` e montar a raiz (btrfs: `subvol=@`), ler um arquivo; `luksAddKey` com uma segunda senha e reiniciar usando **a segunda** senha; `luksClose`.
  6. Instalar sem marcar a caixa (ext4 e btrfs): o sistema sobe sem pedir senha, com `/boot` separado e raiz sem `crypto_LUKS`.
  7. Guardar o `ls -la` do `/boot` e `df -h /boot` (o espaço usado ajuda a decidir os 2 GiB).

## Tamanho e rede

Nenhum pacote novo na ISO (o `cryptsetup` e o `cryptsetup-initramfs` já vêm no Kubuntu; o hook `0300` reprova a build se não vierem, e então entram em `iso/config/package-lists`). Nenhuma porta de rede nova. A ISO não muda de tamanho de forma mensurável (alguns KB de configuração).
