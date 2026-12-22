# DanOS: Hardware testado

Compatibilidade de hardware só existe quando alguém testou e anotou. Este documento reúne os relatos da comunidade e do mantenedor.

## Como contribuir
1. Instale ou rode o DanOS ao vivo na máquina.
2. Colete os dados com o comando abaixo.
3. Revise a saída (veja o aviso de privacidade) e abra uma issue com o template **Relatório de hardware**.
4. O mantenedor confere o relato e acrescenta a linha à tabela.

## Coleta de dados
O `inxi` não vem instalado na ISO. Instale antes (precisa de rede):
```sh
sudo apt install inxi
```
Depois colete:
```sh
inxi -Fxxz
```
A opção `z` oculta dados sensíveis, como números de série e endereços MAC. Ela reduz o risco, mas não o elimina: **leia a saída inteira antes de publicar**.

Para a versão e a data do firmware (BIOS/UEFI), use:
```sh
sudo dmidecode -s bios-version
sudo dmidecode -s bios-release-date
```

O `hw-probe` existe nos repositórios, mas **não é necessário** para o relato. Com a opção de upload, ele **envia** dados de hardware a um serviço público. Só use se você entender para onde os dados vão. O DanOS nunca pede esse envio.

## Aviso de privacidade
**Nunca publique:**
- números de série (da máquina, do disco, da placa);
- endereços MAC;
- UUIDs de disco ou de partição;
- chaves (Wi-Fi, SSH, BitLocker, senhas, tokens).

Se algo disso aparecer na saída, apague antes de colar na issue. Relatos com dados sensíveis são editados pelo mantenedor, e o histórico da issue pode precisar ser removido.

## Estados
| Estado | Significado |
|---|---|
| Funciona | Funciona sem ajuste. |
| Funciona com ajuste | Funciona depois de um ajuste. A coluna deve linkar o passo a passo. |
| Não funciona | Não funciona. A coluna deve linkar a issue aberta. |

## Tabela
Uma linha por máquina. Versão do DanOS e data do firmware no formato `AAAA-MM-DD`.

| Fabricante e modelo | CPU | GPU | Wi-Fi | Firmware (versão, data) | DanOS | Funciona | Não funciona ou com ajuste | Observações |
|---|---|---|---|---|---|---|---|---|
| _A preencher pelo mantenedor após o primeiro teste em hardware real_ | | | | | | | | |

Nenhuma ISO foi gerada até agora, então não há máquinas testadas. A primeira linha entra com o primeiro teste em hardware real.

Kernel, firmware e microcode que a ISO leva (e como trocar de kernel): [kernel-firmware.md](kernel-firmware.md).
