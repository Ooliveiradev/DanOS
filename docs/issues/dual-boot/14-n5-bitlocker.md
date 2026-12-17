---
key: N5
parent: EJ
title: Compatibilidade com BitLocker e TPM (não disparar recuperação)
labels: type: feature | area: security | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Dependências:** {{J1}}, {{N4}}

## Contexto
O BitLocker liga a chave do volume às medições do TPM (PCRs). Alterar as chaves do Secure Boot muda o PCR 7 e pode exigir a chave de recuperação. A Arquitetura 3 evita isso por não mexer em `PK`, `KEK` e `db`, mas outras ações ainda podem afetar o Windows.

## Especificação

### O que é seguro e o que não é
| Ação do DanOS | Efeito no BitLocker |
|---|---|
| Instalar `shim`/GRUB em ESP própria, sem alterar chaves | Sem efeito esperado no PCR 7. |
| Redimensionar a partição do Windows | **Bloqueado** com BitLocker ativo ({{J2}}). |
| Alterar a ordem de boot (`BootOrder`) | Pode alterar medições de boot em algumas configurações. Validar. |
| Modificar a ESP do Windows | Evitar. |
| Chaves próprias do Secure Boot ({{N8}}) | **Quebra** o PCR 7, exige a recuperação. |

### Detecção
- `blkid` mostra o tipo `BitLocker`. Também é possível ler a assinatura `-FVE-FS-` no setor de boot da partição, em modo somente leitura.
- Dispositivos com "criptografia de dispositivo" do Windows 11 usam o mesmo mecanismo.

### Comportamento do instalador
- Se houver BitLocker: **avisar** de forma destacada, pedir que o usuário confirme que tem a chave de recuperação (impressa ou na conta Microsoft), e orientar a **suspender a proteção** antes de reiniciar.
- Bloquear qualquer operação que mude partições do Windows com BitLocker ativo.
- Após a instalação, orientar a testar o boot do Windows e retomar a proteção.

### Documentação
Seção no guia ({{J4}}) com: como achar a chave de recuperação, como suspender, o que fazer se a tela de recuperação aparecer.

## Tarefas
- [ ] Detector de BitLocker (somente leitura)
- [ ] Telas de aviso e confirmação no instalador
- [ ] Teste em VM com Windows 11, swtpm e OVMF: instalar o DanOS e verificar se o BitLocker pede recuperação
- [ ] Teste do efeito de alterar a `BootOrder`
- [ ] Documentar

## Critérios de aceite
- [ ] Em VM com BitLocker e TPM emulado, o Windows inicia sem pedir a chave após a instalação do DanOS
- [ ] O instalador bloqueia redimensionar volumes com BitLocker
- [ ] Guia publicado
