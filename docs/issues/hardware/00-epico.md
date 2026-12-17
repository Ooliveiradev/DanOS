---
key: EG
---
Funcionar bem no máximo de máquinas: drivers e firmware recentes, notebooks com boa bateria, telas de alta densidade, vários monitores e impressoras, com resultados medidos e registrados.

## Definição de pronto do épico
- [ ] Matriz pública de hardware testado, com pelo menos 3 máquinas diferentes (Intel, AMD e NVIDIA).
- [ ] Kernel e firmware escolhidos com critério e documentados.
- [ ] Notebook: perfis de energia, touchpad, brilho e Thunderbolt validados em 2 modelos.
- [ ] HiDPI, vários monitores e impressão verificados.
- [ ] Relatos de problemas de hardware têm um canal e um modelo.

## Fatos verificados que moldam este épico
Fonte: índice de pacotes do Ubuntu 24.04 e 26.04.
- O kernel `linux-generic` do 26.04 e o `linux-generic-hwe` do 24.04 estão na série 7.0 (7.0.0-48 e 7.0.0-44).
- O pacote `linux-firmware` do 24.04 é de março de 2024, e o do 26.04 é de março de 2026. Isso favorece a base 26.04 para hardware recente ({{A2}}).
- `power-profiles-daemon` **conflita** com `tlp`: só um pode estar instalado.
- `cups-browsed` existe (2.0.0 e 2.1.1). Ele foi o centro de uma cadeia de vulnerabilidades divulgada em 2024, e por isso **não deve estar ativo por padrão** sem avaliação ({{G3}}).
- `touchegg` existe no 24.04 e **não** no 26.04.
- Não é possível validar hardware em VM. Tudo neste épico exige máquinas reais, e as issues dependem de voluntários e de equipamento ({{G1}}).

## Ordem sugerida
{{G1}} matriz, {{G2}} kernel e firmware, {{G4}} notebooks, {{G5}} HiDPI, {{G6}} monitores, {{G3}} impressoras, {{G7}} ARM64.

## Riscos
- Sem hardware de teste, o épico não avança. Registrar cedo quais máquinas existem e quais faltam.
