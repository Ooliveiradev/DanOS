---
key: D4
size: L
---
**Épico:** {{ED}}
**Requisitos:** RF04
**Dependências:** {{D3}}

## Problema
Notebooks de quem desenvolve guardam código, chaves e credenciais. A criptografia de disco deve ser uma opção simples no instalador, sem deixar o boot confuso (duas senhas) nem quebrar o dual boot.

## Dados verificados
- Existem `cryptsetup` e `cryptsetup-initramfs` (2.7.0 no 24.04 e 2.8.4 no 26.04).
- A configuração de partição do Kubuntu 26.04 habilita `enableLuksAutomatedPartitioning: true` com `luksGeneration: luks2`, mantém um `/boot` **separado e não cifrado** de 4 GiB quando há cifragem, e usa o módulo `luksbootkeyfile` na sequência de execução.

## Escopo
Oferecer "Criptografar o disco" no particionamento automático, com LUKS2 e senha única na inicialização.

## Especificação
- Opção marcada na tela de particionamento, com campo de senha e aviso: "Se esquecer esta senha, os dados não poderão ser recuperados".
- **Layout:** ESP (UEFI), `/boot` não cifrado e a partição raiz em LUKS2. O tamanho de `/boot` deve ser avaliado (o Kubuntu usa 4 GiB; confirmar o motivo na documentação e se menos basta).
- **Uma senha só:** usar o módulo `luksbootkeyfile` para que o initramfs não peça a senha duas vezes.
- **Swap:** arquivo de swap dentro do volume cifrado, nunca em partição aberta.
- **Plymouth:** o prompt de senha deve aparecer no tema do DanOS ({{C14}}).
- **Dual boot:** a cifragem do DanOS não afeta o Windows. Detalhes de BitLocker em {{N5}}.
- **Pacotes:** `cryptsetup-initramfs` no sistema instalado.
- **Recuperação:** documentar como abrir o volume pela ISO live e como adicionar uma segunda chave (`cryptsetup luksAddKey`).
- Fora de escopo: desbloqueio por TPM e FIDO2.

## Tarefas
- [ ] Habilitar e configurar a cifragem no `partition.conf` próprio ({{D2}})
- [ ] Verificar o `initramfs` com `cryptsetup-initramfs` e a chave embutida
- [ ] Teste em VM UEFI e BIOS: senha no boot, uma vez só
- [ ] Teste com senha errada, e de recuperação pela ISO live
- [ ] Texto de aviso e documentação de recuperação

## Critérios de aceite
- [ ] T-INS-03 passa
- [ ] Apenas uma senha é pedida no boot
- [ ] Recuperação pela ISO live funciona em VM
