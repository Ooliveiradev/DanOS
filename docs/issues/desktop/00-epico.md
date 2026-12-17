---
key: EB
---
Entregar uma sessão live e um sistema instalado com Plasma, leves, sem Snap e sem telemetria, em português e inglês, com rede, áudio e atualizações funcionando sem configuração manual.

## Definição de pronto do épico
- [ ] A ISO inicia direto no desktop live, com atalho para instalar.
- [ ] O sistema instalado não contém Snap, usuário live nem restos do instalador.
- [ ] Firefox funciona sem Snap.
- [ ] Wi-Fi, Ethernet, VPN, áudio e Bluetooth funcionam nos testes T-SYS-01 e T-SYS-02.
- [ ] Atualizações chegam pelo Discover, sem reinício forçado.
- [ ] RAM em repouso medida e dentro da meta, ou desvio documentado ({{H1}}).

## Fatos verificados que moldam este épico
Fonte: índice de pacotes dos arquivos `noble` e `resolute` do Ubuntu.
- `kde-plasma-desktop` depende de `plasma-desktop`, `plasma-workspace`, `kde-baseapps`, `udisks2` e `upower`. Recomenda `sddm` e o servidor gráfico. **Apenas sugere** `kdeconnect`. No 26.04 depende de `plasma-session-wayland` ou de outra sessão do Plasma; o DanOS instala somente a Wayland.
- `plasma-workspace-wayland` **não existe no 26.04** (existe no 24.04). A sessão Wayland vem de `plasma-session-wayland`.
- `firefox` e `thunderbird` nos dois Ubuntu são pacotes que instalam o Snap ({{B2}}).
- `baloo-kf6` não existe. O Baloo está em `baloo-kf5` nas duas bases.
- `discover` é outro pacote (detecção de hardware). O Discover do KDE é `plasma-discover`.

## Ordem sugerida
{{B1}} sessão live, {{B2}} Firefox sem Snap, {{B4}} rede e áudio, {{B5}} idiomas, {{B3}} leveza, {{B7}} zram, {{B6}} atualizações, {{B8}} limpeza pós-instalação.

## Riscos
- Dependências pesadas de `kde-baseapps` podem trazer aplicativos que não queremos. Medir antes de remover ({{B3}}).
- Suporte a Wi-Fi, Bluetooth e áudio depende de hardware real. A VM não prova esses requisitos.
