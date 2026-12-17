---
key: C1
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF10, RF11
**Dependências:** nenhuma (começa já)

## Problema
Os tokens de `docs/05-design-visual.md` existem só como texto. Sem um formato legível por máquina, cada artefato (esquema de cores, SVG, Konsole, GRUB) copiaria valores à mão e eles divergiriam.

## Escopo
1. Criar a **fonte única de verdade** `design/tokens.json`.
2. Gerar os esquemas `DanOSDark.colors` e `DanOSLight.colors` a partir dela.

Fora de escopo: temas do Plasma ({{C2}}, {{C3}}) e Konsole ({{C5}}), que consomem os mesmos tokens.

## Especificação

### `design/tokens.json`
Cada token com valor para `dark` e `light`, em hexadecimal, e opacidade quando houver. Inclui cores de superfície, texto, borda, destaque (com as 5 variantes de {{C9}}), estados (sucesso, aviso, perigo), raios e espaçamentos. Os valores iniciais são os de `docs/05-design-visual.md`. O JSON passa a ser a referência, e o doc remete a ele.

### Gerador
`tools/gen-colorscheme.py` (Python 3, sem dependências externas) lê o JSON e escreve arquivos no formato `.colors` do KDE (arquivo INI com seções `[Colors:Window]`, `[Colors:View]`, `[Colors:Button]`, `[Colors:Selection]`, `[Colors:Tooltip]`, `[Colors:Complementary]`, `[Colors:Header]`, `[General]` e `[WM]`). Cores como trio decimal `R,G,B`.

### Mapeamento inicial (token para papel do KDE)
| Papel do KDE | Token |
|---|---|
| `BackgroundNormal` de Window e View | `surface-base` |
| `BackgroundNormal` de Button e Tooltip | `surface-raised` |
| `ForegroundNormal` | `text-primary` |
| `ForegroundInactive` | `text-secondary` |
| `DecorationFocus`, `BackgroundNormal` de Selection | `accent` |
| `ForegroundPositive`, `ForegroundNeutral`, `ForegroundNegative` | `success`, `warning`, `danger` |

O arquivo de referência para os papéis e chaves é o `.colors` do Breeze instalado no sistema. O gerador parte dele e substitui os valores.

### Instalação
Pacote `danos-theme` ({{A9}}), em `/usr/share/color-schemes/`. Teste: `plasma-apply-colorscheme --list-schemes` lista `DanOSDark` e `DanOSLight`.

## Tarefas
- [ ] Criar `design/tokens.json` com todos os tokens do doc
- [ ] `tools/gen-colorscheme.py` com testes (`pytest`, disponível nas duas bases)
- [ ] Gerar e instalar os dois esquemas
- [ ] Atualizar `docs/05-design-visual.md` para referenciar o JSON
- [ ] Verificar visualmente em Dolphin, Kate, Configurações e Konsole, nos dois modos

## Critérios de aceite
- [ ] `plasma-apply-colorscheme DanOSDark` e `DanOSLight` aplicam sem erro
- [ ] Gerar duas vezes produz arquivos idênticos
- [ ] Todos os pares texto/superfície passam em {{C15}}
