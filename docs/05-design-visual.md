# DanOS: Design visual

Valores iniciais. Devem ser validados em tela real e ajustados antes da v0.1. Qualquer mudança aqui deve ser refletida no tema (`danos-theme`).

## Princípios
1. **Vidro com propósito:** blur e translucidez só em superfícies que flutuam sobre o conteúdo (painel, menus, barra de título, terminal). O conteúdo principal (editor, navegador) fica opaco para manter a leitura.
2. **Contraste primeiro:** texto sempre com contraste mínimo de 4,5:1 (WCAG AA), mesmo com o efeito ligado.
3. **Efeito é opcional:** com o vidro desligado o visual continua coerente (superfícies sólidas nas mesmas cores).
4. **Pouco ruído:** poucos tons, sem gradientes pesados nem sombras exageradas.

## Tokens

A fonte única de verdade é `design/tokens.json`. As tabelas abaixo explicam os valores, mas os artefatos (esquemas de cores, SVG, Konsole, GRUB) leem o JSON. Ao mudar um valor, altere o JSON e rode `tools/gen-colorscheme.py`; o CI reprova se os esquemas gerados divergirem.

Tokens que só existem no JSON: `on-accent` (texto sobre o destaque: `#14161C` no escuro, `#FFFFFF` no claro), `link` e `link-visited` (links nos esquemas do KDE) e as versões claras das cores de destaque alternativas (provisórias, até a validação do contraste em #43).

### Cores
| Token | Escuro | Claro |
|---|---|---|
| `surface-base` (janelas opacas) | `#14161C` | `#F4F6FA` |
| `surface-glass` (translúcida) | `#14161C` a 70% | `#F4F6FA` a 65% |
| `surface-raised` | `#1C1F27` | `#FFFFFF` |
| `text-primary` | `#E8EAF0` | `#1A1D24` |
| `text-secondary` | `#A3A9B8` | `#555B6B` |
| `border-subtle` | `#FFFFFF` a 10% | `#000000` a 10% |
| `accent` (padrão) | `#6C8EF5` | `#3F63D8` |
| `success` / `warning` / `danger` | `#4CC38A` / `#F2B84B` / `#F06A6A` | `#1E8F5C` / `#B77A12` / `#C93C3C` |

Cores de destaque alternativas (RF13): azul (padrão), violeta `#9B7BF0`, rosa `#E86BA8`, verde `#4CC38A`, laranja `#F29A4B`.

### Vidro fosco
| Parâmetro | Valor |
|---|---|
| Intensidade do blur (KWin `BlurStrength`, escala 1 a 15) | 8 |
| Ruído (`NoiseStrength`, 0 a 14) | 3 |
| Opacidade do painel e menus | 70% (escuro), 65% (claro) |
| Opacidade do Konsole | 85% |
| Sem o efeito | opacidade 100%: painel em `surface-base`, superfícies que flutuam (menus, popups, diálogos, dicas) em `surface-raised`, sem sombra |

O vidro escuro é 70% (e não 60%) por decisão do dono: medido no Plasma real, o texto `#E8EAF0` sobre o vidro a 60% sobre papel de parede branco dava 3,88:1, abaixo de 4,5:1; a 70% dá cerca de 5,6:1 (cálculo). O claro fica em 65% (6,4:1 medido sobre preto). O Konsole (85%) é outro token e não muda.

Janela de apps em geral: opaca. Só o chrome do sistema e o terminal ficam translúcidos.

### Forma e espaço
| Token | Valor |
|---|---|
| Raio de janelas e menus | 12 px |
| Raio de botões e campos | 8 px |
| Espaçamento base | 4 px (múltiplos: 8, 12, 16, 24) |
| Altura do painel | 44 px, flutuante, com margem de 8 px |
| Margens internas dos elementos do tema do Plasma (diálogos, popups, painel, dicas) | Provisório, decisão do dono: as do Breeze (4, 14, 4 e 4 px) até haver valor próprio |
| Sombra de janela | 0 8 24 px, 25% preto |

### Tipografia
| Uso | Fonte | Tamanho |
|---|---|---|
| Interface | Inter | 10 pt |
| Títulos de janela | Inter Semibold | 10 pt |
| Terminal e código | JetBrains Mono (ligaduras ligadas) | 11 pt |

### Ícones e cursor
Ícones de linha, traço de 1,5 px, cantos arredondados. Enquanto os ícones próprios não existem (v0.2), usa-se Breeze. Cursor: Breeze.

### Papel de parede
Dois padrões (claro e escuro), gradiente suave com formas em desfoque. Resolução mínima 3840x2160, em `artwork/wallpapers/`. Cada um com versão para monitores ultrawide.

## Comportamento
- Trocar claro/escuro: transição de 200 ms, sem reiniciar apps abertos.
- Desligar o vidro: aplicado na hora, sem logout.
- Hardware sem aceleração 3D: inicia com o vidro desligado (RF14).
- Animações: duração padrão de 150 ms a 250 ms. Respeita a opção "reduzir animações" do sistema.

## Verificação manual dos esquemas de cores (roteiro para o dono)

Exige uma sessão Plasma 6 real. Em uma VM ou máquina com a ISO:
1. `plasma-apply-colorscheme --list-schemes` lista `DanOSDark` e `DanOSLight`.
2. `plasma-apply-colorscheme DanOSDark` e depois `DanOSLight` terminam sem erro (código 0).
3. Em cada modo, abra Dolphin, Kate, Configurações do Sistema e Konsole. Confira texto legível, item selecionado com texto escuro (escuro) ou branco (claro) sobre o destaque, links visíveis e bordas de foco.
4. Troque entre os modos com os apps abertos: as cores mudam sem reiniciá-los.

## Acessibilidade
- Contraste AA em todos os pares de `text-*` com suas superfícies, medido com o efeito ligado sobre o pior caso de fundo (papel de parede claro no tema escuro e vice-versa).
- Escala de fonte e de interface ajustáveis.
- Modo de alto contraste via esquema de cores do Plasma.

## Entregáveis do tema (`danos-theme`)
| Item | Formato |
|---|---|
| Esquemas de cores `DanOSDark`, `DanOSLight` | `.colors` do KDE, gerados de `design/tokens.json` por `tools/gen-colorscheme.py` |
| Tema do Plasma `danos-glass` e `danos-solid` | SVG + `metadata.json` |
| Look and Feel `org.danos.dark` e `org.danos.light` | Pacote Look and Feel |
| Perfil do Konsole | `.profile` |
| Tela de login (SDDM) | Tema QML |
| Papéis de parede e logo | `artwork/` |
