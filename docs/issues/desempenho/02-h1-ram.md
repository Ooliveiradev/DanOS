---
key: H1
size: L
---
**Épico:** {{EH}}
**Requisitos:** RNF01
**Dependências:** {{A7}}, {{B3}}

## Problema
A meta de 700 MiB de RAM em repouso só vale se for medida da mesma forma toda vez e em hardware real. A promessa de "leve" é um dos pilares do produto.

## Dados verificados
`smem` existe nas duas bases (1.5), e mede memória proporcional (PSS) por processo, o que é mais justo que RSS para bibliotecas compartilhadas. `htop`, `free` e `systemd-cgls` já fazem parte do sistema. `earlyoom` e `systemd-oomd` existem, mas **não** reduzem uso em repouso.

## Método de medição (a validar na primeira execução)
1. Máquina de referência registrada (CPU, RAM, GPU, tela). Base: instalação limpa, 1080p, Plasma Wayland, vidro fosco ligado, zram ativo ({{B7}}).
2. Logar, esperar **2 minutos** sem abrir aplicativos.
3. Coletar `free -m` (coluna `used`) e `smem -t -k` agregando por processo.
4. Repetir **3 vezes** e usar a mediana. Registrar também com vidro desligado.

## Escopo
Medir, produzir um **orçamento de RAM por componente** e reduzir onde houver ganho sem perder função.

## Especificação
- **Orçamento:** tabela com PSS por componente (KWin, plasmashell, SDDM, NetworkManager, PipeWire, Discover notifier, kded, etc.).
- **Candidatos a redução:** serviços opcionais ({{B3}}), widgets do painel, módulos do `kded`, plugins de efeito do KWin que não usamos.
- **Comparação:** vidro ligado e desligado, 1080p e 4K. O custo de VRAM e RAM do blur precisa estar registrado.
- **Regressão:** o CI de {{A7}} acompanha a tendência. A medição oficial por release é em hardware real.
- **Desvio:** se não atingir 700 MiB, documentar o valor real e o motivo, e revisar a meta em `docs/02-requisitos.md`, em vez de esconder.

## Tarefas
- [ ] Documentar e validar o método com uma instalação real
- [ ] Linha de base e orçamento por componente
- [ ] Lista de reduções com ganho medido
- [ ] Repetir em hardware real (Intel, AMD) e registrar em {{G1}}

## Critérios de aceite
- [ ] Mediana de 3 execuções registrada
- [ ] Orçamento por componente publicado
- [ ] Meta atingida, ou desvio documentado e meta revisada
