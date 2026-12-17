---
key: D6
size: L
---
**Épico:** {{ED}}
**Requisitos:** RF06
**Dependências:** {{D3}}, {{D5}}

## Problema
Sem o driver proprietário da NVIDIA, a placa funciona mal (ou nada) e o Wayland pode não iniciar. O usuário não deve precisar abrir terminal para resolver isso.

## Dados verificados (arquivos `restricted` do Ubuntu)
- `ubuntu-drivers-common` existe (0.9.7 no 24.04, 0.10.9 no 26.04).
- Drivers existem nas duas bases, entre eles `nvidia-driver-580`, `-590`, `-595`, `-620` e variantes `-open`. Pacotes de módulos pré-compilados `linux-modules-nvidia-<versão>-generic` existem para 580 a 610.
- `dkms` existe, `mokutil` existe.

## Escopo
Detectar GPU NVIDIA e instalar o driver recomendado, funcionando com Secure Boot.

## Especificação
- **Detecção:** `lspci` (pacote `pciutils`) ou `ubuntu-drivers devices` na sessão live e na instalação.
- **Escolha do driver:** usar a **recomendação** do `ubuntu-drivers`, sem fixar um número na nossa configuração (o número muda entre bases e com o tempo). Aceitar variantes `-open` quando recomendadas.
- **Quando instalar:**
  - Com rede durante a instalação: instalar na etapa de pacotes.
  - Sem rede: instalar no **primeiro boot** com rede, por um serviço de primeira execução que avisa o usuário.
  - Não incluir drivers NVIDIA na ISO por padrão, por causa do tamanho ({{H4}}).
- **Secure Boot ({{D5}}):** preferir os módulos **pré-compilados e assinados** pelo Ubuntu. Se for necessário DKMS, seguir o fluxo MOK de {{D5}}.
- **Wayland:** verificar que a sessão Wayland do Plasma inicia com o driver instalado. Se algum parâmetro de kernel for necessário na versão do driver, definir e documentar.
- **Híbridas (Optimus/Prime):** definir o padrão (integrada com a NVIDIA sob demanda) e documentar o ajuste. Ver {{G4}}.
- **Sem NVIDIA:** nada é instalado e nenhum aviso aparece.

## Tarefas
- [ ] Serviço `danos-gpu-setup` de primeira execução (detecção, instalação, aviso)
- [ ] Integrar à etapa `packages` do instalador quando houver rede
- [ ] Teste de detecção com saídas gravadas de `lspci` de máquinas com NVIDIA, AMD e Intel
- [ ] Teste em hardware real com NVIDIA, com e sem Secure Boot (requer máquina de testes)
- [ ] Documentar o fluxo MOK e como trocar de driver

## Critérios de aceite
- [ ] T-INS-05: `nvidia-smi` funciona após a instalação
- [ ] Com Secure Boot ligado, o driver carrega (módulo assinado ou MOK concluído)
- [ ] Sessão Wayland inicia sem tela preta
