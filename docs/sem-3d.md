# Detecção de aceleração 3D (RF14)

`danos-detect-3d` roda no login e decide se o vidro fosco (blur) começa ligado. Ele roda antes do `danos-appearance apply`, na mesma entrada de autostart (`danos-appearance.desktop`, fase 2). Entradas separadas na mesma fase iniciam em paralelo, e o `apply` poderia ler o estado antigo e religar o blur depois do detector.

## Como decide
1. `glxinfo -B`, depois `eglinfo -B` (ambos vêm no pacote `mesa-utils`): o renderizador que contém `llvmpipe`, `softpipe` ou `software rasterizer` é classificado como **software**; qualquer outro, como **hardware**.
2. Sem as ferramentas ou sem display: se `/dev/dri` não tem nenhum `card*` nem `renderD*`, é **software**. Se tem, o resultado é **desconhecido** e nada muda.

## O que faz
Só age quando a classe muda em relação à última guardada em `~/.config/danos/graphics.state` (arquivo lido sem `source`).

| Mudança | Ação |
| --- | --- |
| nada → software, blur ligado | `danos-appearance blur off`, grava `AUTO_BLUR_DISABLED=true` em `appearance.conf`, avisa uma vez |
| nada → software, blur já desligado | nada (a escolha é do usuário) |
| software → hardware, blur desligado por esta detecção | notificação sugerindo ligar; nunca liga sozinho |
| qualquer → mesma classe | nada (o usuário que religar o blur não é desfeito) |

## Testes
- Automáticos: `bats tests/sem3d/` (saídas de `glxinfo` gravadas em `tests/sem3d/fixtures/`, com llvmpipe, softpipe, Intel e virgl).
- Manuais (T-APP-05, precisam de VM; roteiro para o dono):
  1. VM Plasma 6 **sem** GPU 3D: no primeiro login o blur está desligado e aparece um aviso. Reiniciar a sessão: sem novo aviso.
  2. Ligar o blur em Aparência, sair e entrar: continua ligado.
  3. VM com virtio-gpu e 3D ligado: o blur começa ligado e sem aviso.
  4. Conferir `glxinfo -B` e `eglinfo -B` sob **Wayland** (a issue pede teste; o `glxinfo` depende do Xwayland).
  5. Para repetir: apagar `~/.config/danos/graphics.state`.
