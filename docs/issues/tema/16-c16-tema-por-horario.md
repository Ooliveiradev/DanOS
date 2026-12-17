---
key: C16
size: S
---
**Épico:** {{EC}}
**Requisitos:** RF16
**Dependências:** {{C7}}

## Problema
Alguns usuários querem claro de dia e escuro à noite. Antes de construir isso, é preciso saber se o próprio Plasma já faz.

## Escopo
**Primeiro verificar** se o Plasma 6.6 (versão do 26.04) oferece alternância automática por horário ou por nascer e pôr do sol nas Configurações. Se oferecer, **integrar** com o `danos-appearance` e não duplicar. Se não oferecer, implementar uma versão mínima.

## Especificação (se implementar)
- Timer de usuário do `systemd` (`~/.config/systemd/user/`) que chama `danos-appearance dark|light` em horários fixos configuráveis.
- Padrão: desligado. Horários padrão: claro às 07:00 e escuro às 19:00.
- Opção "nascer e pôr do sol" só se houver forma confiável de obter a localização sem depender de serviços externos. Caso contrário, deixar apenas horários fixos.
- Respeitar o desejo do usuário: trocar manualmente suspende a automação até o próximo ciclo.

## Tarefas
- [ ] Pesquisar e documentar o suporte nativo do Plasma 6.6 (teste em VM)
- [ ] Decidir: integrar ou implementar
- [ ] Se implementar, timers e testes automatizados com relógio simulado

## Critérios de aceite
- [ ] Decisão registrada na issue com o resultado do teste
- [ ] Alternância automática funciona nos horários definidos, quando ligada
