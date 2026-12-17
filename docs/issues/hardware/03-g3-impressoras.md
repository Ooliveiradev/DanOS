---
key: G3
size: S
---
**Épico:** {{EG}}
**Dependências:** {{F2}}

## Problema
Impressão ainda é um requisito do dia a dia. A maioria das impressoras modernas funciona sem driver (IPP Everywhere), mas o conjunto de serviços de descoberta tem um histórico de segurança que exige cuidado.

## Dados verificados (24.04 e 26.04)
Existem: `cups` (2.4.7 e 2.4.16), `cups-filters`, `cups-browsed` (2.0.0 e 2.1.1), `print-manager` (módulo do KDE), `skanpage` e `sane-utils`, `sane-airscan` e `ipp-usb` (impressão e digitalização USB sem driver), `simple-scan`.

## Observação de segurança
`cups-browsed` foi o ponto de partida de uma cadeia de vulnerabilidades divulgada em 2024 que permitia execução remota de código quando exposto à rede. Verificar o estado atual da versão da base antes de ativá-lo, e **manter desativado por padrão**. A descoberta de impressoras na rede pode ser feita por outros meios (por exemplo, `avahi` com mDNS, sob demanda).

## Especificação
- **Incluir:** `cups`, `cups-filters`, `print-manager`, `ipp-usb`. Digitalização: `skanpage` e `sane-airscan`.
- **`cups-browsed`:** não habilitar. Se algum fluxo comum exigir, documentar o risco e como ativar.
- **Firewall ({{F2}}):** não abrir portas de entrada para impressão. Descoberta por mDNS exige a porta correspondente aberta apenas na rede local, sob decisão do usuário.
- **Driverless:** IPP Everywhere como padrão. Para modelos que precisem de driver, orientar a busca (HPLIP, etc.) sem instalar por padrão.
- **Interface:** "Impressoras" nas Configurações do Sistema (`print-manager`).

## Tarefas
- [ ] Confirmar o estado de `cups-browsed` e o que depende dele (`apt rdepends`)
- [ ] Lista de pacotes e configuração
- [ ] Teste com pelo menos 2 impressoras reais (uma de rede, uma USB) e um scanner
- [ ] Documentar adição de impressora, o aviso e o que fazer se a descoberta falhar

## Critérios de aceite
- [ ] Imprimir uma página de teste em impressora de rede e em USB
- [ ] `cups-browsed` não está ativo por padrão
- [ ] Nenhuma porta aberta para entrada por causa da impressão
