---
key: CF28
parent: ECF
title: Página Rede e Internet (Wi-Fi, Ethernet, VPN, proxy e modo avião)
labels: type: feature | area: theme | priority: high
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-06 a RF26-10), RF30, RNF06, RNF07
**Dependências:** {{CF22}}

## Problema
Conectar a uma rede é a primeira tarefa em um sistema novo, e o RF30 define o NetworkManager como gerenciador. O módulo do KDE para isso (`kcm_networkmanagement`) é provavelmente QtWidgets e **não** hospedável no shell. A página precisa ser própria.

## Dados verificados
- **[V]** `kcm_networkmanagement` (`plasma-nm` 4:6.6.4) instala o plugin em `systemsettings_qwidgets/`: provavelmente QtWidgets **[NV]**. `kcm_proxy` também é QtWidgets. Existem `kcm_cellular_network`, `kcm_mobile_wifi`, `kcm_mobile_wired` e `kcm_mobile_hotspot` (Plasma Mobile).
- **[V]** `libkf6networkmanagerqt-dev` e `libkf6networkmanagerqt6` 6.24.0-0ubuntu1 existem; são o motor Qt do NetworkManager.
- **[V, na `main`]** `plasma-nm` e `network-manager` estão em `iso/config/package-lists/desktop.list.chroot`.
- **[NV]** Plugins de VPN na ISO (`network-manager-openvpn`, suporte a WireGuard no NetworkManager): conferir no manifesto.
- **[NV]** Suporte a ponto de acesso (modo AP) depende do adaptador Wi-Fi.
- Segredos de rede (senhas) pertencem ao NetworkManager e ao chaveiro; a página não os grava em arquivo próprio.

## Escopo
Estado da conexão, Wi-Fi (ligar, listar, conectar, esquecer, MAC aleatório, rede limitada), Ethernet (IP automático ou fixo, DNS), VPN (importar, conectar, desconectar, remover), proxy do sistema, modo avião, ponto de acesso, "Esquecer todas as conexões".

## Fora de escopo
Redes móveis (celular), 802.1X corporativo avançado, compartilhamento de arquivos em rede, firewall (vai em {{CF34}}).

## Especificação
- **Motor:** NetworkManager por D-Bus (`NetworkManagerQt`). A página nunca edita `/etc/NetworkManager/` nem usa `nmcli` em processo filho.
- **Segredos:** senha passa direto ao NetworkManager; não aparece em log, em argumento de processo nem em arquivo da página. Registro de depuração mascara segredos.
- **Operações privilegiadas** (conexões do sistema) por `polkit` do próprio NetworkManager.
- **Estados:** sem adaptador Wi-Fi, a seção Wi-Fi diz "Nenhum adaptador sem fio"; erro de conexão mostra a razão em pt-BR.
- **Sem tráfego próprio:** a página só fala com o NetworkManager local; não abre links nem faz requisições.
- **Plano de PRs:** PR 1 estado, Wi-Fi e Ethernet; PR 2 VPN, proxy, modo avião, ponto de acesso e esquecer tudo.

## Tarefas
- [ ] Camada de acesso `NetworkBackend` sobre `NetworkManagerQt`, testável com backend simulado
- [ ] Estado, Wi-Fi e Ethernet (PR 1)
- [ ] VPN, proxy, modo avião, ponto de acesso (PR 2)
- [ ] Máscara de segredos nos registros e teste
- [ ] Entradas de busca, textos e teclado
- [ ] Roteiro com adaptador Wi-Fi real e provedor de VPN (dono)

## Critérios de aceite
- [ ] Com NetworkManager simulado (D-Bus de teste), conectar a uma rede Wi-Fi com senha cria a conexão e o estado vira "conectado" (RF26-06)
- [ ] IP fixo e DNS em uma conexão Ethernet gravados e relidos iguais (RF26-07)
- [ ] Importar um perfil de VPN de teste e conectar muda o estado da VPN (RF26-08)
- [ ] Proxy manual grava host e porta e persiste ao reabrir (RF26-09)
- [ ] Modo avião desliga o rádio Wi-Fi e Bluetooth e volta ao estado anterior ao desligar (RF26-10)
- [ ] A senha usada nos testes não aparece em nenhum registro nem na lista de argumentos de processos (teste que procura o texto)
- [ ] Sem adaptador sem fio, a seção mostra a mensagem e nenhum erro
- [ ] Nenhuma conexão de rede aberta pela página além do NetworkManager local
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Lista de redes (ordem, sinal, cadeado), tela de detalhes da conexão, texto de erros.

## Riscos
- Perder a conexão ao editar a que está em uso. Mitigação: aviso e Reverter para IP fixo.
- Sem VPN ou Wi-Fi na VM de CI. Mitigação: NetworkManager simulado e roteiro com hardware real.
- Tamanho L passar de 2000 linhas. Mitigação: dois PRs.
