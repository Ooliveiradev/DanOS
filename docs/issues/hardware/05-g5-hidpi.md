---
key: G5
size: M
---
**Épico:** {{EG}}
**Dependências:** {{B1}}

## Problema
Telas de alta densidade (4K em 14", 13" de 2,8K) são comuns em notebooks de desenvolvedores. Escala fracionária mal feita deixa texto borrado, e cada família de aplicativos (Qt, GTK, Electron, Java, XWayland) trata escala de um jeito.

## Escopo
Experiência nítida e proporcional por padrão, e uma matriz de testes de aplicativos.

## Especificação
- **Escala padrão:** definida pelo Plasma conforme o tamanho e a resolução da tela, sem configuração do usuário. Confirmar o comportamento padrão no Plasma 6.6.
- **Wayland:** é o caminho principal. Aplicativos X11 rodam via XWayland. Verificar a opção do Plasma para escala de apps X11 (aplicar escala no próprio app ou deixar o sistema escalar, que borra) e escolher o padrão.
- **Electron e Chromium:** habilitar o modo Wayland nativo quando suportado (variável de ambiente `ELECTRON_OZONE_PLATFORM_HINT=auto` é a indicada pelo projeto Electron; **confirmar** na documentação atual) e testar.
- **Java e apps antigos:** testar IntelliJ ou outro app Java, e documentar o ajuste, se preciso.
- **Fontes:** *hinting* e antialiasing adequados ({{C6}}).
- **Cursor e ícones:** tamanhos coerentes com a escala.
- **Matriz de teste:** Dolphin, Kate, Konsole, Firefox, VS Code (Flatpak ou deb), um app Java, um app GTK, um app X11 via XWayland.

## Tarefas
- [ ] Definir a escala padrão por tamanho e resolução e testar em 3 telas (1080p, 1440p, 4K)
- [ ] Configuração padrão para Electron e Chromium
- [ ] Executar a matriz de testes e registrar capturas
- [ ] Documentar problemas conhecidos e como contornar

## Critérios de aceite
- [ ] Texto nítido em 150% e 200% nos aplicativos da matriz
- [ ] Nenhum app incluído aparece com tamanho de interface diferente dos demais, sem justificativa
