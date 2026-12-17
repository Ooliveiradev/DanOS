---
key: C4
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF11
**Dependências:** {{C1}}, {{C2}}

## Problema
Trocar o tema inteiro exige alterar esquema de cores, Plasma Style, ícones, cursor, estilo de widgets e fonte. Um pacote **Look and Feel** reúne tudo e permite alternar com um comando.

## Dados verificados (Ubuntu 26.04)
`plasma-apply-lookandfeel` e `lookandfeeltool` existem e vêm de `plasma-workspace`.

## Especificação
- Dois pacotes Look and Feel: `org.danos.dark` e `org.danos.light`, em `/usr/share/plasma/look-and-feel/<id>/`, cada um com `metadata.json` e `contents/defaults`.
- `defaults` define: esquema de cores (`DanOSDark` ou `DanOSLight`), Plasma Style, tema de ícones, cursor, estilo de widgets, fonte do sistema e do terminal.
- O formato exato das chaves de `defaults` deve ser **copiado do Look and Feel do Breeze** instalado e adaptado.
- Padrão para novos usuários: `/etc/skel/.config/kdeglobals` e `plasmarc` com o `org.danos.dark`.
- Comando de aplicação: `plasma-apply-lookandfeel -a org.danos.dark` (confirmar a sintaxe com `--help` no 26.04).
- A troca não deve reiniciar a sessão. Se algum componente exigir (por exemplo, o cursor), registrar o limite.

## Tarefas
- [ ] Criar os dois pacotes a partir do Look and Feel do Breeze
- [ ] Definir o tema padrão em `/etc/skel` (via `danos-defaults`)
- [ ] Integrar com `danos-appearance` ({{C7}})
- [ ] Testar a alternância com apps abertos (Dolphin, Kate, Firefox, Konsole)

## Critérios de aceite
- [ ] `plasma-apply-lookandfeel -a org.danos.light` altera cores, ícones e Plasma Style de uma vez
- [ ] Um usuário novo inicia com o tema escuro e vidro fosco ligado
- [ ] Voltar ao `org.danos.dark` restaura exatamente o estado anterior
