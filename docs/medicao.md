# Medição de RAM, boot e tamanho no CI

Issue #17, requisitos RNF01 (RAM), RNF02 (tamanho) e RNF03 (boot).

## O que o CI mede e o que vale

| Medida | No CI | Efeito no job | Fonte de verdade da meta |
|---|---|---|---|
| Tamanho da ISO | Absoluto | **Falha** se a ISO tiver 3,5 GiB ou mais (`iso_max_bytes`) | CI (#78, RNF02) |
| RAM em repouso | Tendência | **Falha** se subir mais de 5% sobre a última medição da `main` (`ram_regression_pct`) | Hardware real (#75, meta < 700 MiB) |
| Boot até `graphical.target` | Tendência | Só **avisa** (mais de 25% mais lento que a `main`, e só com KVM) | Hardware real (#76, meta < 20 s) |
| Fluidez com blur | Não medida | Nenhum | Hardware real (#77) |

A VM do CI não tem GPU real, o QEMU nem sempre tem KVM e o runner é compartilhado. Por isso os valores absolutos de RAM e boot **não** são comparados com as metas de 700 MiB e 20 s: o CI compara cada mudança com a `main`. As metas ficam no resumo do job só como referência.

## Como a medição roda

1. O job `build` gera a ISO de teste (a mesma ISO final, com console serial e `danos.boot-test`) e informa o tamanho da ISO final.
2. O `scripts/boot-test.sh` inicia a ISO no QEMU (BIOS e UEFI) e faz os testes de sempre. Depois da captura de tela, espera a linha `DANOS-MEDICAO` no log serial e guarda o JSON em `medicao.json`, no artefato `boot-<modo>`. Falta de medição não muda o resultado do `boot-test`; quem reprova é o job `measure`.
3. Dentro da VM, o serviço `danos-boot-measure` (só roda com `danos.boot-test`, como as outras sondas) começa depois da sonda da sessão, que abre e fecha o Firefox. Espera **2 minutos** de repouso, lê `free -m` (coluna `used`) três vezes, com 10 s entre as leituras, e usa a **mediana**. Também lê o instante em que `graphical.target` foi ativado, as 5 unidades mais lentas (`systemd-analyze blame`) e os 10 processos de maior RSS (`ps`). O `systemd-analyze time` não serve: o boot só termina quando as sondas de CI terminam.
4. O job `measure` (só depois de `build` e `boot-test`) usa a medição de **UEFI**, monta o `measure.json` com `scripts/measure.sh collect` (inclui commit, versão da base e tamanho da ISO), baixa a medição da `main` e roda `scripts/measure.sh compare`. A tabela com a variação vai para o resumo do job (`$GITHUB_STEP_SUMMARY`). O CI **não** comenta no PR, porque PRs de forks não têm permissão de escrita.
5. Em `push` na `main`, o `measure.json` fica como artefato `danos-measure-main` (90 dias). É a linha de base dos PRs seguintes. Sem linha de base (primeira execução, artefato expirado, falha da API) vale só o limite de tamanho, e o resumo diz isso.

Os limites ficam em [`tests/limits.json`](../tests/limits.json). O limite de 3,5 GiB também existe em `scripts/build-iso.sh` (`LIMITE_ISO`), que reprova a build antes; um teste (`T-MEASURE-14`) confere que os dois valores são iguais.

## Como o CI difere de hardware real

- **KVM.** Sem `/dev/kvm` o QEMU usa emulação (`tcg`), bem mais lenta. O resumo marca o boot como "indicativo (sem KVM)" e não gera aviso nesse caso. O `boot-test.sh` multiplica seus limites de espera por 4 sob `tcg`.
- **Sem GPU.** O QEMU usa `-vga std`, sem aceleração 3D, então o KWin não faz o blur de uma GPU real. A RAM de vídeo e o custo de memória do vidro fosco não aparecem.
- **Live, não instalado.** A ISO é o live: o sistema raiz é um `squashfs` e as escritas vão para um `tmpfs`, então `used` inclui parte do que uma instalação não teria, e não há LUKS nem Plymouth do instalado.
- **RAM da VM.** A VM tem 4 GiB e 2 CPUs. Alguns serviços ajustam a memória ao total disponível.
- **Boot.** O marco é `graphical.target` (`ActiveEnterTimestampMonotonic`, em ms desde o início do kernel). O tempo até a tela de login visível, definido em #76, só se mede em hardware real, e o login do live é automático.
- **Repetibilidade.** Cada execução do CI faz 3 leituras e usa a mediana, o que reduz o ruído dentro da execução. A variação entre execuções do mesmo commit (meta de 3% na RAM) deve ser conferida nas primeiras execuções reais do CI e registrada aqui.

A medição oficial de cada release continua em hardware real (#75, #76, #77), com 3 execuções para RAM e 5 para boot.

## Rodar localmente

`scripts/measure.sh` precisa de `jq`. Sem VM, dá para ver a comparação com um `medicao.json` de exemplo:

```bash
scripts/measure.sh collect medicao.json 3500000000 measure.json
scripts/measure.sh compare measure.json tests/limits.json [base.json]
```

Os testes ficam em `tests/iso/measure.bats` (`T-MEASURE-01` a `18`).

## Mudar um limite

Edite `tests/limits.json` em um PR e explique o motivo. Para uma exceção justificada de tamanho ou RAM, atualize o limite no mesmo PR que traz a mudança e registre o motivo no corpo.
