---
key: CF31
parent: ECF
title: Página Contas (usuários, senha, login automático e contas online)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-23 e RF26-24), RNF06
**Dependências:** {{CF22}}

## Problema
Criar um usuário, trocar a senha e configurar o login automático são tarefas comuns e envolvem privilégios. Sem terminal, precisam passar por `polkit` e por um serviço, sem gravar senha na página.

## Dados verificados
- **[V]** `kcm_users` e `kcm_screenlocker` (`plasma-workspace`, `kde-config-screenlocker` 6.6.4 e 6.6.5 em `-updates`), `kcm_sddm` (`kde-config-sddm` 6.6.4 e 6.6.7), `kcm_kaccounts` (`kaccounts-integration` 25.12.3) existem em `systemsettings/` (QML provável **[NV]**).
- **[NV]** AccountsService como motor de usuários e `kcm_users` como interface; presença na ISO conferir.
- **[NV]** Login automático do SDDM exige escrever configuração em `/etc/sddm.conf.d/` com privilégio: o `kcm_sddm` faz isso por helper do KAuth.
- Calamares (D2) cria o primeiro usuário na instalação (`docs/issues/instalador/01-d2-modulos-e-usuario.md`).

## Escopo
Seções: Suas informações (nome de exibição, foto), Opções de entrada (trocar senha, login automático), Outros usuários (adicionar, remover, tipo de conta) e Contas online.

## Fora de escopo
Biometria, chaves de segurança, controle parental, sincronização com serviços de terceiros além do que o KAccounts já oferece.

## Especificação
- **Caminho preferido:** hospedar `kcm_users`, `kcm_sddm` e `kcm_kaccounts` se carregarem; **plano B:** página própria sobre AccountsService (D-Bus) e o helper do SDDM.
- **Segurança:** a página nunca vê nem guarda a senha em claro além do envio ao serviço; sem registro com senha; a conta atual **não pode ser removida** pela página; o **último administrador não pode perder o tipo de conta**.
- **Privilégios:** `polkit` para criar, remover e mudar tipo de conta.
- **Login automático:** mostra o aviso de segurança em pt-BR antes de ligar (qualquer pessoa com acesso ao computador entra).
- Textos pt-BR e en-US; teclado completo; sem terminal.

## Tarefas
- [ ] Decisão de caminho por seção ({{CF21}})
- [ ] Informações do usuário e troca de senha
- [ ] Criar, remover e mudar tipo de conta, com regras de proteção
- [ ] Login automático com aviso
- [ ] Contas online
- [ ] Entradas de busca e textos

## Critérios de aceite
- [ ] Com AccountsService simulado, criar um usuário de teste o lista e trocar a senha chama o serviço sem registrar a senha (teste que procura o texto da senha nos registros) (RF26-23)
- [ ] Remover o usuário atual e rebaixar o último administrador são recusados com mensagem em pt-BR (testes)
- [ ] Ligar o login automático grava a configuração do SDDM para o usuário e desligar a remove, lidos por leitura independente (RF26-24)
- [ ] A página não executa como administrador (UID do processo)
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Foto de perfil (origem, recorte), disposição das seções, texto do aviso do login automático.

## Riscos
- Trancar o usuário fora do sistema. Mitigação: regras de proteção e confirmação.
- Dependência de helper do SDDM. Mitigação: seção "indisponível" se o helper faltar.
- Hardware e sessão reais para login automático: roteiro ao dono.
