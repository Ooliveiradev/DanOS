# DanOS: Roadmap

| Versão | Foco | Requisitos |
|---|---|---|
| v0.1 | ISO live com KDE Plasma, instalador, tema vidro fosco claro/escuro, ferramentas de dev básicas. | RF01-03, RF10-12, RF20-22, RF24, RF30-32, RF34-35 |
| v0.2 | App de Aparência, papéis de parede e ícones próprios, Secure Boot, LUKS, drivers NVIDIA automáticos, `danos-dev`. App próprio de Configurações (shell e página Aparência) com as páginas Privacidade (RF18) e Sobre o DanOS (RF19). | RF04-06, RF13-15, RF18, RF19, RF23, RF26 (parcial: shell, Aparência, Privacidade e Sobre) |
| v0.3 | Snapshots Btrfs, meta de desempenho (RAM, boot, fps), instalação ARM64 experimental. Página Painel e Dock (RF17) e demais páginas do app de Configurações. | RF17, RF33, RNF03-04, RF91, RF26 (parcial: páginas que entram nesta versão) |
| v1.0 | Estável, site, documentação, releases assinadas. Cobertura total do RF26: todas as tarefas da lista fixa feitas só pelo app, sem terminal. | RF26 (cobertura total) |
| Futuro | Dual boot com Windows. | RF90 |

Marcos dos requisitos das Configurações decididos pelo dono em 2026-12-17 (ADR 0005, adendo): RF17 na v0.3, RF18 e RF19 na v0.2, RF26 com cobertura total na v1.0. Os marcos das demais páginas do app (CF25 a CF35 e CF37 a CF40) seguem provisórios no épico.

## Issues
- [0001: Dual boot nativo com Windows](issues/0001-dual-boot-windows.md)
