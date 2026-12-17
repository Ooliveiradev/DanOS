---
key: C8
size: S
---
**Épico:** {{EC}}
**Requisitos:** RF14
**Dependências:** {{C7}}

## Problema
Em máquinas sem aceleração 3D (VM sem GPU virtual, hardware muito antigo), o blur roda em software e deixa a interface lenta. O sistema deve perceber isso e iniciar sem o efeito, avisando o usuário.

## Dados verificados
`mesa-utils` existe nas duas bases (9.0.0). É a fonte provável da ferramenta de diagnóstico de renderizador (`glxinfo`). A forma exata de detectar renderização por software sob Wayland deve ser **testada**.

## Especificação
- **Detecção** no primeiro login (e após troca de GPU): identificar o renderizador OpenGL e classificar como "software" quando o nome contiver `llvmpipe` ou `softpipe`. Alternativas a avaliar: `eglinfo` e a inspeção de `/dev/dri/`.
- **Ação:** se for software, gravar `BLUR=off` no estado de `danos-appearance` e aplicar. Marcar `AUTO_BLUR_DISABLED=true` para saber que foi uma decisão automática.
- **Aviso:** notificação única: "O vidro fosco foi desligado porque este computador não tem aceleração gráfica. Você pode ligar em Configurações > Aparência."
- **Respeitar o usuário:** se o usuário ligar o blur depois, não desligar de novo.
- **Reavaliar:** se o renderizador mudar para hardware, sugerir ligar, sem ligar sozinho.

## Tarefas
- [ ] Função de detecção, com testes usando saídas gravadas de `glxinfo` de renderizadores real e de software
- [ ] Integrar ao autostart de `danos-appearance`
- [ ] Notificação pelo mecanismo do Plasma (`notify-send` ou D-Bus)
- [ ] Teste em VM sem GPU 3D e em VM com virtio-gpu

## Critérios de aceite
- [ ] T-APP-05: VM sem 3D inicia com blur desligado e mostra o aviso uma vez
- [ ] VM com GPU virtual inicia com blur ligado
