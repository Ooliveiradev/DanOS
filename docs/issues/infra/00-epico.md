---
key: EA
---
Fazer a ISO compilar de forma reprodutível, ser verificada automaticamente a cada mudança e ter um caminho de publicação confiável.

## Definição de pronto do épico
- [ ] `scripts/build-iso.sh` gera uma ISO que inicia em **UEFI e BIOS** no QEMU.
- [ ] O CI compila a ISO, inicia no QEMU e falha se o boot não chegar ao desktop.
- [ ] Há builds noturnas publicadas com hash, em um local que aceita arquivos de 3 GiB ou mais.
- [ ] Tamanho, RAM em repouso e tempo de boot são medidos a cada PR e comparados com os limites de RNF01 a RNF03.
- [ ] Duas builds do mesmo commit geram conteúdo equivalente, e as diferenças são conhecidas.

## Fatos verificados que moldam este épico
- O `live-build` do Ubuntu 24.04 e do 26.04 é a série **3.0~a57** (fork da Canonical). O CI falhou com `--bootloaders` e `--updates` em `lb config`. A escolha da ferramenta virou uma issue própria ({{A11}}).
- O Ubuntu 26.04.1 LTS ("resolute", lançado em 23/04/2026) traz Plasma 6.6. O 24.04 traz 5.27 ({{A2}}).
- Arquivos anexados a uma Release do GitHub têm limite de **2 GiB** cada, e nossa ISO pode chegar a 3,5 GiB ({{A12}}).

## Ordem sugerida
1. {{A11}} ferramenta de build, {{A2}} base e versão do Plasma.
2. {{A1}} primeira ISO no CI.
3. {{A4}} workflows robustos, {{A3}} teste de boot, {{A6}} testes do `danos-appearance`.
4. {{A12}} hospedagem, {{A5}} builds noturnas.
5. {{A9}} pacotes `.deb`, {{A8}} repositório apt, {{A7}} medições, {{A10}} reprodutibilidade.

## Riscos
- O tempo de build pode ultrapassar o limite de um job (6 horas em runners hospedados) se a ferramenta escolhida for lenta. Medir cedo.
- Espaço em disco do runner pode ser insuficiente para uma ISO de 3 GiB e seu chroot. Medir com `df -h` na primeira execução ({{A4}}).
