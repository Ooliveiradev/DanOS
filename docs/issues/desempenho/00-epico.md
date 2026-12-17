---
key: EH
---
Cumprir, com medição repetível, as metas de leveza: RAM em repouso, tempo de boot, fluidez com blur e tamanho da ISO (RNF01 a RNF04). Sem números não há "leve", só impressão.

## Definição de pronto do épico
- [ ] Cada meta tem um **método de medição** escrito, repetível e validado.
- [ ] As quatro metas medidas em hardware real e registradas por release.
- [ ] Onde a meta não for atingida, há um desvio **documentado** com motivo e plano.

## Metas (de `docs/02-requisitos.md`)
| ID | Meta | Issue |
|---|---|---|
| RNF01 | Menos de 700 MiB de RAM em repouso após o login | {{H1}} |
| RNF03 | Boot até a tela de login em menos de 20 s em SSD SATA | {{H2}} |
| RNF04 | 60 fps com blur em GPU integrada Intel de 10ª geração | {{H3}} |
| RNF02 | ISO menor que 3,5 GiB | {{H4}} |

## Fatos verificados que moldam este épico
Tamanhos instalados no Ubuntu 26.04 (somente o pacote, sem dependências), fonte: índice de pacotes.
- `mesa-vulkan-drivers` 133 MiB e `libllvm21` 132 MiB (necessários para renderização por software e drivers de vídeo).
- `linux-modules-7.0.0-48-generic` 160 MiB. `fonts-noto-cjk` 89 MiB. `intel-microcode` 20,5 MiB. `fonts-inter` 20,8 MiB.
- `plasma-workspace` 25 MiB, `plasma-desktop` 13 MiB, `qt6-base-dev` 21,5 MiB.
- Os valores medidos em VM em CI servem como **tendência**. O valor oficial de cada meta vem de hardware real ({{A7}}).

## Ordem sugerida
{{H4}} tamanho (começa na primeira ISO), {{H1}} RAM, {{H2}} boot, {{H3}} fluidez.

## Riscos
- As metas podem entrar em conflito (vidro fosco consome GPU e RAM). Priorizar a experiência padrão e oferecer o interruptor ({{C8}}).
