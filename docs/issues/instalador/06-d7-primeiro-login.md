---
key: D7
size: M
---
**Épico:** {{ED}}
**Requisitos:** RF13, RF23
**Dependências:** {{C7}}, {{B8}}

## Problema
O primeiro login é o momento em que o usuário decide se gosta do sistema. Uma tela curta de boas-vindas pode deixar o vidro fosco, o tema e as ferramentas de desenvolvimento do jeito dele, em menos de um minuto.

## Dados verificados
`plasma-welcome` existe nas duas bases (5.27 e 6.6). É o assistente de boas-vindas do próprio Plasma. A viabilidade de **personalizá-lo** sem fork não foi verificada.

## Escopo
Decidir entre adaptar o `plasma-welcome` ou criar um assistente próprio, e implementar um fluxo curto, ignorável e executado só uma vez.

## Especificação
Telas (máximo de 4, todas com "Pular"):
1. **Boas-vindas** e nome do sistema.
2. **Aparência:** claro ou escuro, vidro fosco ligado ou desligado, cor de destaque, com prévia ao vivo (reaproveita {{C9}} e `danos-appearance`).
3. **Desenvolvimento (opcional):** atalho para instalar linguagens e ferramentas ({{E4}}), sem instalar nada sem confirmação.
4. **Privacidade e atualizações:** declaração de que não há telemetria ({{F1}}) e opção de atualizações automáticas de segurança ({{B6}}).

Comportamento:
- Disparo por autostart (`/etc/xdg/autostart/`) com marcador em `~/.config/danos/first-login-done` para rodar uma vez.
- Pode ser reaberto pelo menu ("Boas-vindas do DanOS").
- Não depende de rede.
- Padrão do plasma-welcome desativado se um assistente próprio for usado, para não aparecerem dois.
- Textos pt-BR e en-US, acessível por teclado.

## Tarefas
- [ ] Teste: o `plasma-welcome` pode ser configurado ou estendido sem fork? Registrar a resposta
- [ ] Escolher e documentar a alternativa
- [ ] Implementar as 4 telas com as integrações acima
- [ ] Marcador de primeira execução e atalho no menu
- [ ] Teste: usuário novo vê o assistente uma vez; segundo login não

## Critérios de aceite
- [ ] Concluir ou pular leva o usuário ao desktop em menos de 60 segundos
- [ ] As escolhas de aparência persistem no `danos-appearance`
- [ ] O assistente aparece uma única vez por usuário
