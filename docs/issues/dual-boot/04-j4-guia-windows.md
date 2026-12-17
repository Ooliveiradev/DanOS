---
key: J4
issue: 88
parent: EJ
title: Guia para obter a ISO oficial do Windows e ativar
labels: type: docs | area: installer | priority: low
milestone: 4
size: S
---
**Épico:** {{EJ}}
**Dependências:** {{J1}}

## Contexto
O DanOS não distribui nem ativa o Windows. O usuário baixa a ISO oficial da Microsoft e usa a própria licença. O guia precisa deixar o Windows pronto para o Valorant, com Secure Boot e TPM.

## Conteúdo do guia
1. **Antes de começar:** backup, chave de recuperação do BitLocker, carregador do notebook na tomada.
2. **Ordem de instalação:** Windows primeiro e DanOS depois é o caminho mais simples. Se o DanOS já estiver instalado, instalar o Windows em disco separado, **desconectando os outros discos** para que o instalador do Windows não use a ESP do DanOS.
3. **Obter a ISO:** pela página oficial de download da Microsoft e pelo Media Creation Tool, que roda no Windows. Em Linux, a página oficial permite baixar a ISO.
4. **Requisitos do Windows 11:** TPM 2.0, Secure Boot, UEFI/GPT. Como ativar no firmware (nomes comuns: *fTPM*, *PTT*, *Secure Boot*).
5. **Verificar:** `msinfo32` mostra "Estado da Inicialização Segura: Ativado", "Modo BIOS: UEFI". `tpm.msc` mostra versão 2.0.
6. **Valorant:** requisitos de Secure Boot e TPM conforme a política vigente da Riot. Conferir o [guia oficial da Riot](https://support.riotgames.com/en-us/riot/client/secure-boot-guide) no momento da escrita, porque as exigências por região e rank mudam.
7. **Após instalar o Windows:** reconfigurar a ordem de boot com `danos-boot-repair` ({{J5}}) se o Windows tiver passado na frente.
8. **Fast Startup:** desligar, para que o DanOS possa ler a partição do Windows com segurança ({{N13}}).

## Tarefas
- [ ] Escrever `docs/guia-dual-boot.md` em pt-BR
- [ ] Capturas de tela dos passos do firmware (modelos comuns)
- [ ] Revisão técnica e teste do guia em VM e em hardware real
- [ ] Versão em en-US

## Critérios de aceite
- [ ] Alguém sem experiência segue o guia e chega a um dual boot funcional em VM
- [ ] Nenhum trecho sugere pirataria nem contorno de ativação
- [ ] Links oficiais verificados na data da revisão

## Fora de escopo
Fornecer chaves, ativadores ou ISOs modificadas.
