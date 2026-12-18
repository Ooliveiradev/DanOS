---
key: CF34
parent: ECF
title: Privacidade e segurança, parte 2: firewall, bloqueio de tela, permissões e criptografia
labels: type: feature | area: security | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-31 e RF26-32), RF18 (complementa), RNF06
**Dependências:** {{CF22}}, {{CF18}} (a página de Privacidade, que esta issue estende), {{F2}} (backend do firewall)

## Problema
O app do Windows reúne em Privacidade e segurança as permissões de aplicativos, o firewall e a criptografia. O {{CF18}} entrega os coletores de dados (RF18); faltam firewall, bloqueio de tela, permissões e o estado da criptografia, sem terminal.

## Dados verificados
- **[V]** `kcm_firewall` (`plasma-firewall` 4:6.6.4), `kcm_screenlocker` (`kde-config-screenlocker`), `kcm_app-permissions` (`kde-config-flatpak`) existem. A {{F2}} escolhe `ufw` com a interface `plasma-firewall` (e deixa o `firewalld` de fora); a presença na ISO é **a confirmar** (conferir a {{F2}} antes de implementar).
- **[NV]** O estado de criptografia do disco (LUKS) é lido sem privilégio pela propriedade `IdType` do UDisks2 (`crypto_LUKS`), sem abrir o dispositivo. Conferir.
- Instalador (LUKS): issue D (`docs/issues/instalador/`); esta página só **mostra** o estado.
- O firewall do DanOS é a {{F2}} (`docs/issues/seguranca/03-f2-firewall.md`); a escolha do backend é dela.

## Escopo
Seções: Firewall (ligar e desligar, perfil), Bloqueio de tela (tempo, ao despertar), Permissões de aplicativos Flatpak (revogar), Criptografia do disco (somente leitura: "Criptografado" ou "Não criptografado").

## Fora de escopo
Cifrar ou descifrar disco, gerenciamento de chaves, antivírus, regras avançadas de firewall, localizar dispositivo.

## Especificação
- **Firewall:** hospedar `kcm_firewall` se carregar; senão, própria sobre o backend escolhido pela {{F2}}. Ligar e desligar por `polkit`. Se não houver backend, "Firewall indisponível" com a razão.
- **Bloqueio de tela:** hospedar `kcm_screenlocker`.
- **Permissões:** hospedar `kcm_app-permissions`.
- **Criptografia:** só leitura; falha de leitura aparece como "Desconhecido" e **nunca** como "Criptografado" (mesma regra de estado do {{CF18}}).
- **Sem rede:** a página não faz requisição de rede.
- Sem terminal; textos em pt-BR e en-US.

## Tarefas
- [ ] Caminho por seção ({{CF21}}) e registro no grupo "Privacidade e segurança" ao lado do {{CF18}}
- [ ] Firewall (liga e desliga) com estado "indisponível"
- [ ] Bloqueio de tela e permissões
- [ ] Estado da criptografia somente leitura
- [ ] Entradas de busca, textos e teclado

## Critérios de aceite
- [ ] Com backend de firewall simulado, ligar e desligar muda o estado lido na releitura (RF26-31)
- [ ] Revogar uma permissão de um aplicativo Flatpak de teste a retira da lista de permissões lidas (RF26-32)
- [ ] Disco simulado com `IdType=crypto_LUKS` aparece "Criptografado"; sem o tipo, "Não criptografado"; falha de leitura, "Desconhecido" (testes)
- [ ] A página não executa como administrador e não gera tráfego de rede (captura em 60 s, nenhuma conexão de saída do processo)
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Disposição junto com os coletores; ícones de estado (cores de sucesso e aviso só com aprovação).

## Riscos
- Backend de firewall ausente na ISO. Mitigação: estado "indisponível" e pergunta 7 do épico.
- Falsa sensação de segurança por leitura errada. Mitigação: falha vira "Desconhecido".
