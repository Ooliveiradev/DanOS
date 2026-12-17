---
key: C14
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF15
**Dependências:** {{C12}}, {{D4}}

## Problema
Durante o boot aparece a animação do Plymouth. Se o disco for criptografado, é também a tela em que o usuário digita a senha. Ela precisa ser bonita, mas principalmente confiável.

## Dados verificados
`plymouth` (24.004.60), `plymouth-theme-spinner` e `plymouth-theme-breeze` existem nas duas bases.

## Especificação
- **Tema:** `/usr/share/plymouth/themes/danos/` com `danos.plymouth` e script. Partir do tema `spinner` ou `breeze`, com registro de licença.
- **Elementos:** logo, indicador de progresso discreto, fundo na cor `surface-base`. Sem efeitos que atrasem o boot.
- **Senha do LUKS:** o campo de senha deve funcionar e ser legível. Sem o tema funcionando, o prompt cai em texto. Testar com {{D4}}.
- **Seleção do tema:** mecanismo do Ubuntu para tema padrão do Plymouth (`update-alternatives` para `default.plymouth`) e regeneração do `initramfs`. Confirmar o procedimento na base escolhida.
- **Resoluções:** testar 1080p, 1440p e 4K.
- **Desempenho:** o tema não deve aumentar o tempo de boot de forma mensurável ({{H2}}).

## Tarefas
- [ ] Tema a partir de `spinner` ou `breeze`
- [ ] Integração com a instalação e `initramfs`
- [ ] Teste com e sem LUKS, em UEFI e BIOS
- [ ] Teste em 3 resoluções
- [ ] Medir o tempo de boot com e sem o tema

## Critérios de aceite
- [ ] Boot mostra o tema do DanOS
- [ ] Senha do LUKS pode ser digitada e aparece corretamente
- [ ] Sem regressão mensurável de boot
