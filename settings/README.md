<!-- SPDX-License-Identifier: MIT -->
# Configurações do DanOS (protótipo do spike CF21)

Protótipo do shell do app próprio de Configurações (ADR 0005), feito para o spike #148 (CF21). Prova que uma janela Kirigami do DanOS hospeda KCMs QML por KCMUtils. **Não é o app final**: o shell de verdade é o #149 (CF22), que reaproveita o que servir daqui. O nome do app e do diretório é provisório (pendência do dono); o nome mostrado fica só em `DANOS_SETTINGS_APP_NAME`, no `CMakeLists.txt`.

## Decisão
Recomendação do spike: **carregar os KCMs por KCMUtils (alternativa L)**, sem extrair o QML da Aparência. Critério, números e tabela por página em [`docs/decisoes/0006-shell-configuracoes-hospedagem-de-paginas.md`](../docs/decisoes/0006-shell-configuracoes-hospedagem-de-paginas.md).

| Módulo | Resultado no CI | Caminho |
|---|---|---|
| `kcm_danos_appearance` | carrega e funciona | KCM hospedado |
| `kcm_pulseaudio`, `kcm_bluetooth`, `kcm_kscreen`, `kcm_access`, `kcm_powerdevilprofilesconfig`, `kcm_notifications` | carregam (funcionamento a confirmar em Plasma real) | KCM hospedado |
| `kcm_users` | carrega com defeito sem o barramento do sistema | a confirmar |
| `kcm_networkmanagement`, `kcm_clock` | não carregam (QtWidgets) | página própria |

## Estrutura
| Caminho | O que é |
|---|---|
| `src/modulehost.*` | Carrega um KCM QML com `KQuickConfigModuleLoader::loadModule` no motor QML do app e expõe `mainUi`, `needsSave`, `representsDefaults` e os botões Aplicar, Restaurar e Padrões. |
| `src/main.cpp` | Janela e o modo de medição `--probe`. |
| `qml/Main.qml` | Janela com barra lateral de 3 itens e os botões. Só componentes padrão do Kirigami. |
| `probe-kcm/` | KCM de teste com Aplicar e Padrões (a Aparência não usa). Só do spike; não vai para a ISO. |
| `spike/run-spike.sh` | Roda no contêiner: compila, instala os KCMs do KDE e mede. |

## Uso
```sh
danos-settings-spike                      # janela; Aparência pela barra lateral
danos-settings-spike --extra kcm_kscreen  # terceiro item da barra lateral
danos-settings-spike --probe kcm_kscreen [--exercise]  # mede e imprime SPIKE_RESULT {json}
```

## CI
`scripts/build-settings-spike.sh` (workflow `settings-spike`) roda tudo no contêiner `ubuntu:26.04` do `scripts/build-kcm.sh`, com `QT_QPA_PLATFORM=offscreen` e sem Plasma. O resumo vai para a página do job; os brutos (`modulos.jsonl`, `medicoes.jsonl`, logs) ficam no artefato `settings-spike-resultados`. Leva cerca de 10 minutos, porque instala os pacotes do Plasma dos módulos testados. Não rode na máquina do dono.