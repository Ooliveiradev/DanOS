---
key: N11
parent: EJ
title: Partição de dados compartilhada entre DanOS e Windows (opcional)
labels: type: feature | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Dependências:** {{J1}}, {{N13}}

## Contexto
Quem usa dual boot costuma querer uma pasta comum (jogos, downloads, projetos). Ler NTFS do Windows direto tem riscos (hibernação, *Fast Startup*). Uma partição dedicada é mais segura.

## Especificação
- Opção "Criar partição de dados compartilhada" no assistente, com tamanho escolhido pelo usuário.
- Sistema de arquivos: **exFAT** (leitura e escrita nativas em Windows e Linux, sem *journaling*) ou **NTFS**. Padrão: NTFS com o driver `ntfs3` do kernel, caso o Windows nunca o deixe hibernado, ou exFAT por simplicidade. Decidir em teste.
- Aviso: sem permissões POSIX no exFAT/NTFS. Não guardar projetos de desenvolvimento com `chmod`, `git` com *symlinks* ou `node_modules` pesados nessa partição.
- Montagem em `/mnt/dados` com `uid`/`gid` do usuário, `nofail`, `x-gvfs-show`.
- Nunca colocar `/home` nessa partição.

## Tarefas
- [ ] Decidir o sistema de arquivos com testes de compatibilidade e desempenho
- [ ] Opção no instalador e entrada no `/etc/fstab`
- [ ] Documentar as limitações

## Critérios de aceite
- [ ] Arquivo criado no DanOS aparece no Windows e vice-versa
- [ ] A montagem falha sem travar o boot (`nofail`)
