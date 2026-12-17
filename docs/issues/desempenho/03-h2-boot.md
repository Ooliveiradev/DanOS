---
key: H2
size: M
---
**Épico:** {{EH}}
**Requisitos:** RNF03
**Dependências:** {{A7}}

## Problema
Boot lento é a primeira impressão negativa de uma distro. A meta é chegar à tela de login em menos de 20 segundos em SSD SATA, medida com um método claro.

## Dados verificados
`systemd-analyze` faz parte do `systemd` e oferece `time`, `blame`, `critical-chain` e `plot`. O `plymouth` e o `sddm` existem nas bases.

## Método de medição
- **Máquina de referência** registrada, com SSD SATA.
- **Marcos:** tempo até `graphical.target` (via `systemd-analyze`) e tempo até a tela de login visível (anotado por vídeo ou cronômetro, **definir qual**).
- **Sem e com** o Plymouth ({{C14}}) e com e sem LUKS ({{D4}}). Tempo de digitar a senha é excluído.
- **Repetição:** 5 boots, mediana. Primeiro boot após instalar (inclui configurações de primeira execução) tratado separadamente.

## Escopo
Medir, achar os maiores atrasos e eliminar o que for desnecessário.

## Especificação
- `systemd-analyze blame` e `critical-chain` para listar os culpados. Candidatos usuais a investigar, **sem assumir**: espera por rede online, serviços de atualização no boot, firmware e GPU.
- **Rede:** garantir que nenhum serviço bloqueia o boot esperando rede (`wait-online`) sem necessidade.
- **Serviços de primeira execução:** `danos-flathub` ({{E5}}), `danos-gpu-setup` ({{D6}}) e outros não devem atrasar o login.
- **initramfs:** tamanho e compressão afetam o boot. Medir.
- **Meta:** menos de 20 s até a tela de login em SSD SATA.

## Tarefas
- [ ] Definir e documentar o método de medição
- [ ] Linha de base em hardware real
- [ ] Lista de atrasos com ganho estimado e medido
- [ ] Ajustes aplicados em `danos-defaults` ({{A9}})
- [ ] Repetir e registrar

## Critérios de aceite
- [ ] Mediana de 5 boots abaixo de 20 s, ou desvio documentado
- [ ] Nenhum serviço de primeira execução aparece nos 5 maiores atrasos
