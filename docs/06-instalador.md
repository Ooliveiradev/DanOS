# DanOS: Instalador

Baseado em Calamares (RF03). Este documento define o fluxo e a configuração.

## Fluxo de telas
1. **Boas-vindas:** idioma (pt-BR e en-US). O Calamares deve partir do idioma e do teclado escolhidos no menu de boot do live (a confirmar na VM, `docs/idiomas-teclados.md` e issue #212).
2. **Localização:** fuso horário e formatos.
3. **Teclado:** layout, com campo de teste.
4. **Particionamento:**
   - Apagar o disco e instalar (padrão).
   - Instalar ao lado de outro sistema (sem redimensionar o Windows na v0.1, ver issue 0001).
   - Manual.
   - Opção de **criptografar o disco** com LUKS (RF04, v0.2).
5. **Usuário:** nome, usuário, senha, nome do computador. Sem senha padrão. Opção de login automático.
6. **Resumo:** lista exata do que será feito no disco, com confirmação.
7. **Instalação:** barra de progresso e slideshow com os recursos do DanOS.
8. **Concluído:** reiniciar agora ou continuar na sessão live.

## Decisões
| Tema | Decisão |
|---|---|
| Sistema de arquivos | ext4 por padrão. Btrfs opcional a partir da v0.3 (snapshots, RF33). |
| Swap | zram por padrão (`docs/zram.md`), sem swap em disco. Hibernação só se o usuário escolher swap em partição. |
| Bootloader | GRUB, UEFI e BIOS. Secure Boot com shim assinado a partir da v0.2 (RF05). |
| Pacotes extras | Driver da NVIDIA baixado e instalado automaticamente se a GPU for detectada (RF06, `docs/nvidia.md`): etapa `shellprocess@danos-gpu` do Calamares quando há rede; no primeiro boot com rede quando não há. Fora da ISO. |
| Pós-instalação | Remove o Calamares, o `casper` e o atalho do instalador, sem login automático do live (módulo `shellprocess@danos-limpeza`, `docs/instalador-limpeza.md`, #28). O usuário live não existe no sistema instalado (o `casper` o cria só no boot do live). Habilita `danos-appearance` no primeiro login. |
| Telemetria | Nenhuma. |

## Primeiro login
Tela curta de boas-vindas com:
- escolha de tema claro ou escuro e do vidro fosco (liga ou desliga), com prévia ao vivo;
- cor de destaque;
- atalho para instalar stacks de desenvolvimento (RF23, v0.2).

## Arquivos de configuração (a criar)
```
iso/config/includes.chroot/etc/calamares/
├── settings.conf          # sequência de módulos
├── branding/danos/        # branding.desc, slideshow, logo
└── modules/               # partition.conf, users.conf, bootloader.conf
```

## Testes
Ver `07-testes.md`, casos T-INS-*.
