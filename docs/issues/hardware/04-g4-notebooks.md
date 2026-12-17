---
key: G4
size: M
---
**Épico:** {{EG}}
**Dependências:** {{A1}}

## Problema
Boa parte de quem desenvolve usa notebook. Bateria, temperatura, touchpad, brilho e portas Thunderbolt definem a experiência. E uma escolha errada de gerenciador de energia pode piorar tudo sem aviso.

## Dados verificados (24.04 e 26.04)
- `power-profiles-daemon` (0.21 e 0.30) e `tlp` (1.6.1 e 1.8.0) **conflitam**: só um pode estar instalado.
- Existem: `thermald` (Intel), `powertop`, `iio-sensor-proxy` (sensor de rotação e luz ambiente), `libinput-tools`, `bolt` e `plasma-thunderbolt`, `fwupd`.
- `touchegg` existe no 24.04 e **não** no 26.04.

## Decisões a tomar
1. **Gerenciador de energia:** `power-profiles-daemon`, que oferece perfis de energia simples. O Plasma costuma ter integração com esse serviço (**confirmar** no 26.04). `tlp` fica como alternativa documentada, trocando um pelo outro, porque conflitam.
2. **`thermald`:** habilitar em CPUs Intel que se beneficiem. Medir temperatura e desempenho com e sem.
3. **Gestos de touchpad:** não depender do `touchegg` (não existe no 26.04). Verificar o que o Plasma Wayland já oferece e documentar o resultado.
4. **Limite de carga da bateria:** disponibilidade depende do modelo e do kernel. Verificar se o Plasma oferece a opção e em quais máquinas funciona.

## Escopo
Experiência padrão correta em notebooks, sem configuração manual, e medições para comprovar.

## Tarefas
- [ ] Definir e instalar o gerenciador de energia padrão, e documentar a troca
- [ ] Medir consumo ocioso (`powertop`) e temperatura em 2 notebooks, com e sem as otimizações
- [ ] Verificar brilho, teclas de função, suspensão e retomada, tampa e docas
- [ ] Verificar touchpad (cliques, rolagem, gestos) no Plasma Wayland
- [ ] Verificar Thunderbolt (`bolt`, `plasma-thunderbolt`) e USB-C
- [ ] Registrar os resultados em {{G1}}

## Critérios de aceite
- [ ] Mudar o perfil de energia pelo painel altera de fato o comportamento
- [ ] Suspender e retomar funciona nos 2 notebooks de teste
- [ ] Medições de bateria registradas
