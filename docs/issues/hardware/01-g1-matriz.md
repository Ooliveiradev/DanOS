---
key: G1
size: S
---
**Épico:** {{EG}}
**Dependências:** nenhuma

## Problema
Compatibilidade de hardware só existe quando alguém testou e anotou. Sem um lugar público para isso, cada relato se perde em issue ou chat.

## Dados verificados
`inxi` (3.3.34 e 3.3.40), `hw-probe` (1.6.5), `dmidecode`, `pciutils`, `usbutils` e `lshw` existem nas duas bases. O `hw-probe` **envia** dados de hardware a um serviço público quando executado com a opção de upload.

## Escopo
Um documento e um modelo de relato para a comunidade e para o mantenedor.

## Especificação
- **`docs/hardware.md`:** tabela por máquina com: fabricante e modelo, CPU, GPU, Wi-Fi, versão e data do firmware (BIOS/UEFI), versão do DanOS, o que funciona e o que não, observações.
- **Template de issue "Relatório de hardware"** (`.github/ISSUE_TEMPLATE/hardware.md`).
- **Coleta de dados:** instruir o usuário a rodar `inxi -Fxxz` (a opção `z` oculta dados sensíveis como números de série e endereços MAC). Alertar para revisar a saída antes de publicar. **Não** pedir `hw-probe` com upload: é opcional e só deve ser usado se o usuário entender para onde os dados vão.
- **Privacidade:** nunca publicar números de série, endereços MAC, UUIDs de disco ou chaves.
- **Estados:** funciona, funciona com ajuste (link para o ajuste), não funciona (link para issue).

## Tarefas
- [ ] Criar `docs/hardware.md` com a tabela e o aviso de privacidade
- [ ] Template de issue de hardware
- [ ] Preencher com as máquinas do mantenedor
- [ ] Citar o documento no README e no guia do usuário

## Critérios de aceite
- [ ] Documento publicado com pelo menos uma máquina
- [ ] Modelo de relato disponível
- [ ] O guia de coleta usa `inxi -Fxxz` e avisa sobre dados sensíveis
