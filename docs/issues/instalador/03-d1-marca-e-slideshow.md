---
key: D1
size: M
---
**Épico:** {{ED}}
**Requisitos:** RF03
**Dependências:** {{D2}}, {{C12}}

## Problema
O instalador é o primeiro contato do usuário com o DanOS. Precisa ter a identidade visual do produto, textos claros e um slideshow que explique o que o sistema oferece enquanto instala.

## Dados verificados
O Kubuntu estrutura a marca em `/etc/calamares/branding/<nome>/` com `branding.desc`, `show.qml`, `logo.png`, `icon.png`, `welcome.png` e uma sequência de imagens numeradas para o slideshow (9 no Kubuntu). Esses arquivos são **GPL-3+**: usar apenas como referência de estrutura.

## Especificação
- Diretório `/etc/calamares/branding/danos/` com `branding.desc`, `show.qml`, `logo.png`, `icon.png`, `welcome.png`.
- **Cores e fontes** dos tokens de {{C1}} (Inter, `accent`, fundo `surface-base`).
- **Slideshow** (6 a 8 imagens, 1920x1080, texto traduzível):
  1. Boas-vindas ao DanOS
  2. Feito para quem desenvolve (ferramentas incluídas)
  3. Vidro fosco e temas (claro, escuro, sem efeito)
  4. Leve e rápido
  5. Privacidade: sem telemetria, sem Snap
  6. Atualizações sob seu controle
  7. Comunidade e como ajudar
- **Textos:** pt-BR e en-US (strings no `branding.desc` e em arquivos de tradução do Calamares).
- **Acessibilidade:** contraste AA, sem informação só por cor, slideshow não essencial para concluir a instalação.
- **Logo:** definido em {{C12}}. Até lá, marcador textual simples.
- Arte do slideshow em `artwork/installer/` sob CC BY-SA 4.0.

## Tarefas
- [ ] Estrutura do diretório de marca a partir da documentação do Calamares
- [ ] Criar as imagens do slideshow e `show.qml`
- [ ] Textos pt-BR e en-US
- [ ] Teste visual em 1366x768, 1920x1080 e 4K
- [ ] Revisão de licença (nada copiado do Kubuntu)

## Critérios de aceite
- [ ] Instalador exibe a marca e o slideshow do DanOS
- [ ] Textos corretos nos dois idiomas
- [ ] Sem referências a Ubuntu ou Kubuntu na interface do instalador
