#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Compila e testa o app de Configuracoes (settings/, CF22, #149) dentro de um conteiner
# Ubuntu 26.04, a base do DanOS (ADR 0003). Requer Docker ou Podman. Os resultados saem em
# .build/settings/ (metricas, capturas de tela e log dos testes). Pensado para o CI; evite rodar
# na maquina de desenvolvimento.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman || true)"
if [ -z "$ENGINE" ]; then
  echo "build-settings.sh: instale Docker ou Podman." >&2
  exit 1
fi
# Mesma imagem do scripts/build-kcm.sh, fixada por digest (RNF05, docs/seguranca-ci.md).
BASE_IMAGE="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"

mkdir -p "$ROOT/.build/settings"

# As variaveis abaixo expandem dentro do conteiner, de proposito.
# shellcheck disable=SC2016
"$ENGINE" run --rm \
  -e "DANOS_SETTINGS_SHOT_ACCESS=${DANOS_SETTINGS_SHOT_ACCESS:-}" \
  -v "$ROOT/cmake:/cmake:ro" -v "$ROOT/TRADEMARKS.md:/trademarks/TRADEMARKS.md:ro" \
  -v "$ROOT/iso/config/hooks/normal/0130-marca.hook.chroot:/iso/0130-marca.hook.chroot:ro" -v "$ROOT/iso/branding.conf:/iso/branding.conf:ro" \
  -v "$ROOT/settings:/src:ro" -v "$ROOT/kcm/appearance:/kcm-appearance:ro" -v "$ROOT/design:/design:ro" -v "$ROOT/.build/settings:/out" \
  -v "$ROOT/scripts/check-settings-installed.sh:/check-installed.sh:ro" \
  -v "$ROOT/scripts/gate-debs-proprios.sh:/gate-debs.sh:ro" \
  "$BASE_IMAGE" bash -euxc '
    set -o pipefail
    export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
    # O conteiner roda como root: o upload-artifact do runner (outro usuario) precisa ler tudo.
    trap "chmod -R a+rX /out" EXIT
    apt-get update
    apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build extra-cmake-modules gettext dpkg-dev file dbus procps locales \
      desktop-file-utils qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools \
      libkf6config-dev libkf6coreaddons-dev libkf6dbusaddons-dev libkf6i18n-dev libkf6kcmutils-dev libkirigami-dev libkf6windowsystem-dev \
      qml6-module-org-kde-kirigami qml6-module-org-kde-kcmutils \
      qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
      qml6-module-qtquick-window qml6-module-qtquick-templates qml6-module-qtqml-workerscript
    # Estilo dos controles (opcional): sem ele o Kirigami cai no estilo basico do Qt.
    apt-get install -y --no-install-recommends qml6-module-org-kde-qqc2-desktop-style || true
    # Paginas Tela, Som e Notificacoes (CF25, #152): os tres KCMs reais do KDE que o app hospeda, nos mesmos
    # pacotes que o .deb recomenda (kscreen, plasma-pa, plasma-workspace). Sem Recommends, como no spike do
    # ADR 0006: so o que o modulo exige. O conteiner nao tem PipeWire nem compositor (funcionamento a confirmar).
    apt-get install -y --no-install-recommends kscreen plasma-pa plasma-workspace
    # Coletores de dados (CF18, #142): quais modulos de coleta o conteiner tem (os mesmos pacotes da ISO) e de que tipo.
    # O kcm_feedback (KUserFeedback) vem no plasma-workspace, na pasta dos modulos QML. O kcm_whoopsie e um modulo Qt 5 do
    # pacote kde-config-whoopsie (a imagem nem o traz): nenhuma pasta de plugins do Qt 6 o tem, entao a pagina dele nao existe.
    find /usr/lib -name "kcm_*.so" 2> /dev/null | { grep -Ei "feedback|whoopsie|privacy|telemetry|crash|report|notificationhelper" || true; } | sort | tee /out/kcms-coleta.txt
    test -f /usr/lib/*/qt6/plugins/plasma/kcms/systemsettings/kcm_feedback.so
    if ls /usr/lib/*/qt*/plugins/plasma/kcms/*/kcm_whoopsie.so 2> /dev/null; then
      echo "kcm_whoopsie apareceu no conteiner: rever a pagina do whoopsie (docs/privacidade-coletores.md)" >&2
      exit 1
    fi
    # Plugins reais dos KCMs de dispositivos (CF29, #156): o teste devicehost os carrega pelo ModuleHost.
    apt-get install -y --no-install-recommends bluedevil plasma-desktop print-manager
      # Plugins reais dos KCMs de energia (CF27, #154): kcm_powerdevilprofilesconfig (powerdevil) e kcm_energyinfo
      # (kinfocenter). O power-profiles-daemon e o python3-dbusmock ficam de fora: nenhum teste os usa.
      apt-get install -y --no-install-recommends powerdevil kinfocenter upower
      # Plugins reais dos KCMs de Acessibilidade (CF33, #160): kcm_access (plasma-desktop, acima), kcm_fonts, kcm_cursortheme
      # e kcm_colors (plasma-workspace, acima), kcm_animations e kcm_virtualkeyboard (kwin-common). O Orca NAO e instalado:
      # o teste usa um orca falso no PATH.
      apt-get install -y --no-install-recommends kwin-common
    # Plugins reais dos KCMs de Contas (CF31, #158): kcm_users (plasma-workspace, acima, com o AccountsService como motor),
    # kcm_sddm (kde-config-sddm, com o helper do KAuth e a acao do polkit) e kcm_kaccounts (kaccounts-integration). O polkitd
    # autoriza o helper. Os provedores de contas online (kaccounts-providers, Qt WebEngine) ficam de fora.
    # O portao da ISO (scripts/gate-debs-proprios.sh) em volta da instalacao: reprova pacote -dev novo (RNF02) ou unidade de
    # sistema nova com porta de rede (RF34) entre TUDO o que os tres pacotes puxam, nao so entre os tres.
    bash /gate-debs.sh antes /tmp/antes-contas.txt
    apt-get install -y --no-install-recommends accountsservice kaccounts-integration kde-config-sddm polkitd
    bash /gate-debs.sh conferir /tmp/antes-contas.txt
    # RF34: nenhum dos pacotes das Contas (nem o signond) traz unidade systemd, de sistema ou de usuario, que escute porta.
    unidades=$(dpkg -L accountsservice kaccounts-integration kde-config-sddm signond 2> /dev/null | grep -E "/systemd/(system|user)/[^/]+\.(service|socket)$" || true)
    echo "unidades das Contas: ${unidades:-nenhuma}"
    for unidade in $unidades; do
      if [ -f "$unidade" ] && grep -Eq "^[[:space:]]*Listen(Stream|Datagram|SequentialPacket)[[:space:]]*=[[:space:]]*(\[[0-9a-fA-F:.]*\]:|[0-9.*]*:)?[0-9]+[[:space:]]*$" "$unidade"; then
        echo "a unidade $unidade abre porta de rede" >&2
        exit 1
      fi
    done
      # Plugin real do KCM de opcoes de atualizacao (CF35, #162): kcm_updates, do kde-config-updates (84 kB; puxa o
      # systemsettings, que o kcm_danos_appearance ja traz). O plasma-discover e o PackageKit NAO sao instalados: o teste usa um
      # Discover falso e a sonda do PackageKit usa um nome de teste no barramento.
      apt-get install -y --no-install-recommends kde-config-updates
    rm -rf /work && mkdir /work && cp -a /src/. /work/ && cd /work

    # Plugin REAL da Aparencia (CF24, #151): o mesmo codigo do .deb do KCM (kcm/appearance), so o alvo do
    # plugin. Os testes o carregam pelo ModuleHost; o QML da pagina nao e copiado para settings/.
    cmake -S /kcm-appearance -B /tmp/kcm-build -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
    cmake --build /tmp/kcm-build --target kcm_danos_appearance
    kcm_so=$(find /tmp/kcm-build -name kcm_danos_appearance.so -print -quit)
    test -n "$kcm_so"

    # A pagina da Aparencia (so leitura): o teste da busca confere que as ancoras existem nela.
    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON \
      -DDANOS_SETTINGS_APPEARANCE_PAGE=/kcm-appearance/ui/AppearancePage.qml \
      -DDANOS_SETTINGS_APPEARANCE_KCM="$kcm_so" -DDANOS_SETTINGS_APPEARANCE_TOKENS=/design/tokens.json \
      -DDANOS_SETTINGS_TRADEMARKS_FILE=/trademarks/TRADEMARKS.md \
      -DDANOS_SETTINGS_MARCA_HOOK=/iso/0130-marca.hook.chroot -DDANOS_SETTINGS_BRANDING_CONF=/iso/branding.conf \
        -DDANOS_SETTINGS_SYSTEM_KCMS=ON -DDANOS_SETTINGS_DEVICE_KCMS=ON -DDANOS_SETTINGS_POWER_KCMS=ON -DDANOS_SETTINGS_ACCESS_KCMS=ON -DDANOS_SETTINGS_ACCOUNTS_KCMS=ON -DDANOS_SETTINGS_UPDATES_KCMS=ON
    cmake --build build
    # Id do app (servico D-Bus, .desktop) e executavel: vem do CMake, um lugar so.
    app_id=$(sed -n "s/^#define DANOS_SETTINGS_APP_ID \"\(.*\)\"$/\1/p" build/appinfo.h)
    exe_name=$(sed -n "s/^#define DANOS_SETTINGS_EXE_NAME \"\(.*\)\"$/\1/p" build/appinfo.h)
    test "$app_id" = org.danos.settings
    test -n "$exe_name"

    # Ambiente de execucao: sem Plasma, sem tela.
    mkdir -p /tmp/xdg /tmp/home /out/capturas
    chmod 700 /tmp/xdg
    export HOME=/tmp/home XDG_RUNTIME_DIR=/tmp/xdg QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    export DANOS_SETTINGS_METRICS_FILE=/out/metricas.txt DANOS_SETTINGS_SHOT_DIR=/out/capturas
    : > /out/metricas.txt
    # Barramento do SISTEMA e AccountsService reais no conteiner, e um usuario comum (`alice`) para rodar os testes de Contas:
    # o kcm_users lista o usuario do processo, que nao pode ser o root (o spike do ADR 0006 viu os TypeError por isso).
    # Espera o nome no barramento (ate 30 s) em vez de dormir um tempo fixo: runner lento nao derruba o teste.
    espera_nome() {
      for _ in $(seq 60); do
        if dbus-send --system --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner "string:$1" 2> /dev/null | grep -q "boolean true"; then return 0; fi
        sleep 0.5
      done
      echo "o nome $1 nao apareceu no barramento do sistema" >&2
      return 1
    }
    mkdir -p /run/dbus; dbus-daemon --system --fork; useradd -m -u 1001 alice; /usr/libexec/accounts-daemon > /tmp/accounts-daemon.log 2>&1 &
    espera_nome org.freedesktop.Accounts
    /usr/lib/polkit-1/polkitd --no-debug &
    espera_nome org.freedesktop.PolicyKit1
    mkdir -p /etc/polkit-1/rules.d
    cat > /etc/polkit-1/rules.d/49-teste.rules <<EOF
polkit.addRule(function(a, s) { if (s.user == "alice" && (a.id.indexOf("org.kde.kcontrol.kcmsddm.") == 0 || a.id.indexOf("org.freedesktop.accounts.") == 0)) { return polkit.Result.YES; } });
EOF
    sleep 1
    mkdir -p /tmp/xdg-alice; chown alice /tmp/xdg-alice; chmod 700 /tmp/xdg-alice
    chmod 1777 /out/capturas
    senha_teste="Sen-ha-de-Teste-7Xq91-$$"
    runuser -u alice -- env DANOS_TEST_PASSWORD="$senha_teste" HOME=/home/alice XDG_RUNTIME_DIR=/tmp/xdg-alice QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DANOS_SETTINGS_ACCOUNTS_REAL=1 \
      DANOS_SETTINGS_SHOT_ACCESS="${DANOS_SETTINGS_SHOT_ACCESS:-}" DANOS_SETTINGS_SHOT_DIR=/out/capturas \
      timeout 300 dbus-run-session -- /work/build/bin/tst_accountshost > /out/accounts-alice.log 2>&1 || contas=$?
    # Saida em arquivo, nao em pipe: um servico de sessao ativado pelo modulo (e que sobrevive ao teste) herdaria o pipe e
    # o `tee` esperaria para sempre.
    cat /out/accounts-alice.log
    if [ -n "${contas:-}" ]; then echo "teste de Contas como usuario comum falhou (saida ${contas})" >&2; exit 1; fi
    # Como usuario comum nada pode ser pulado: o teste do sistema real e o que prova as Contas.
    if grep -v "capturesThePagesWhenAskedTo" /out/accounts-alice.log | grep -q "^SKIP"; then echo "teste de Contas pulado como usuario comum" >&2; exit 1; fi
    # RF26-23: a senha trocada pelo teste nao aparece em registro nenhum (log do teste e do accounts-daemon).
    cp /tmp/accounts-daemon.log /out/accounts-daemon.log
    if grep -qF -- "$senha_teste" /out/accounts-alice.log /out/accounts-daemon.log; then echo "a senha apareceu em um registro" >&2; exit 1; fi
    # Saida em arquivo, nao em pipe (como no teste de Contas acima): o kcm_nightlight (#152) ativa pelo D-Bus um servico de
    # sessao que sobrevive ao dbus-run-session, herdaria o pipe e o `tee` esperaria ate estourar o tempo do job.
    ctest_saida=0
    dbus-run-session -- ctest --test-dir build --output-on-failure -V > /out/ctest.log 2>&1 || ctest_saida=$?
    cat /out/ctest.log
    if [ "$ctest_saida" -ne 0 ]; then echo "ctest falhou (saida ${ctest_saida})" >&2; exit 1; fi

    # Lint do QML e do lancador (o resultado do ctest acima ja cobre --page, a instancia unica
    # e o encerramento sem processo residente: testes launch, shell e instance).
    /usr/lib/qt6/bin/qmllint ui/*.qml ui/pages/*.qml
    desktop-file-validate "build/${app_id}.desktop"

    # Instalacao em area de teste: o app, o lancador e o catalogo pt-BR precisam existir.
    rm -rf /tmp/stage && DESTDIR=/tmp/stage cmake --install build
    test -x "/tmp/stage/usr/bin/${exe_name}"
    test -f "/tmp/stage/usr/share/applications/${app_id}.desktop"
    test -f /tmp/stage/usr/share/locale/pt_BR/LC_MESSAGES/danos_settings.mo
    # Desligar tudo (CF18, #142): o auxiliar privilegiado, a copia da lista que so ele le e a acao polkit que aponta para ele.
    test -x "/tmp/stage/usr/libexec/${exe_name}/danos-privacy-disable"
    test -f "/tmp/stage/usr/share/${exe_name}/coletores.json"
    policy=/tmp/stage/usr/share/polkit-1/actions/org.danos.settings.privacy.disable-collectors.policy
    test -f "$policy"
    grep -q "exec.path\">/usr/libexec/${exe_name}/danos-privacy-disable<" "$policy"
    grep -q "<allow_active>auth_admin_keep</allow_active>" "$policy"
    grep -q "<allow_any>no</allow_any>" "$policy"
    grep -q "<allow_inactive>no</allow_inactive>" "$policy"

    # O nome do app vem de um so lugar: trocar a constante muda janela, .desktop, cabecalho e
    # pacote (nome e resumo do .deb saem do mesmo CMakeLists.txt).
    cmake -S . -B build-nome -G Ninja -DDANOS_SETTINGS_BUILD_TESTS=OFF \
      -DDANOS_SETTINGS_APP_NAME="Nome de Teste XYZ" -DDANOS_SETTINGS_APP_ID=org.exemplo.teste \
      -DDANOS_SETTINGS_EXE_NAME=nome-de-teste
    grep -q "^Name=Nome de Teste XYZ$" build-nome/org.exemplo.teste.desktop
    grep -q "^Exec=nome-de-teste$" build-nome/org.exemplo.teste.desktop
    grep -q "^StartupWMClass=org.exemplo.teste$" build-nome/org.exemplo.teste.desktop
    grep -q "DANOS_SETTINGS_ORG_DOMAIN \"exemplo.org\"" build-nome/appinfo.h
    grep -q "DANOS_SETTINGS_SHORT_NAME \"teste\"" build-nome/appinfo.h
    # Data do changelog Debian: sem SOURCE_DATE_EPOCH e a epoch 0 (nunca a data do build); com ela,
    # a data dela (1700000000 = terca-feira, 14 nov 2023, 22:13:20 UTC).
    grep -q "^ -- .*  Thu, 01 Jan 1970 00:00:00 +0000$" build-nome/changelog.Debian
    SOURCE_DATE_EPOCH=1700000000 cmake -S . -B build-sde -G Ninja -DDANOS_SETTINGS_BUILD_TESTS=OFF
    grep -q "^ -- .*  Tue, 14 Nov 2023 22:13:20 +0000$" build-sde/changelog.Debian
    # Id fora do formato DNS reverso e recusado na configuracao.
    if cmake -S . -B build-ruim -G Ninja -DDANOS_SETTINGS_BUILD_TESTS=OFF -DDANOS_SETTINGS_APP_ID=sem-pontos; then
      echo "o CMake aceitou um id sem DNS reverso" >&2
      exit 1
    fi
    grep -q "DANOS_SETTINGS_APP_NAME \"Nome de Teste XYZ\"" build-nome/appinfo.h
    grep -q "CPACK_PACKAGE_NAME \"nome-de-teste\"" build-nome/CPackConfig.cmake
    grep -q "CPACK_PACKAGE_DESCRIPTION_SUMMARY \"Nome de Teste XYZ\"" build-nome/CPackConfig.cmake

    # Pacote .deb: sem os testes nem o KCM de teste.
    cmake -S . -B build-pkg -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON -DDANOS_SETTINGS_BUILD_TESTS=OFF
    cmake --build build-pkg
    (cd build-pkg && cpack -G DEB)
    deb=$(ls build-pkg/*.deb)
    dpkg-deb --info "$deb"
    listing=$(dpkg-deb --contents "$deb")
    echo "$listing"
    grep -q "usr/bin/${exe_name}$" <<<"$listing"
    grep -q "usr/share/applications/${app_id}.desktop$" <<<"$listing"
    grep -q "pt_BR/LC_MESSAGES/danos_settings.mo$" <<<"$listing"
    grep -q "usr/share/doc/${exe_name}/copyright$" <<<"$listing"
    grep -q "usr/share/doc/${exe_name}/changelog.Debian.gz$" <<<"$listing"
    grep -q "usr/share/man/man1/${exe_name}.1.gz$" <<<"$listing"
    grep -q "usr/libexec/${exe_name}/danos-privacy-disable$" <<<"$listing"
    grep -q "usr/share/polkit-1/actions/org.danos.settings.privacy.disable-collectors.policy$" <<<"$listing"
    if grep -q "spike_probe" <<<"$listing"; then
      echo "o KCM de teste entrou no pacote" >&2
      exit 1
    fi
    test "$(dpkg-deb -f "$deb" Package)" = "$exe_name"
    depends=$(dpkg-deb -f "$deb" Depends)
    echo "Depends: $depends"
    grep -q "libkf6kcmutilsquick6 (>= 6.0" <<<"$depends"
    # D5 (R17-2): a ativacao por token usa o KWindowSystem; o dpkg-shlibdeps tem de pedir a biblioteca.
    grep -q "libkf6windowsystem6 (>= 6.0" <<<"$depends"
    grep -q "qml6-module-org-kde-kirigami" <<<"$depends"
    # As paginas hospedadas vem dos pacotes dos KCMs: Aparencia (CF24, #151), Tela, Som e Notificacoes (CF25,
    # #152), dispositivos (CF29, #156: bluedevil, print-manager e plasma-desktop, com bluez e cups como motores)
    # e Energia e Bateria (CF27, #154: powerdevil e kinfocenter, com o upower como motor da Bateria).
    # Recomendados, nunca exigidos: sem o modulo a pagina fica indisponivel.
    recommends=$(dpkg-deb -f "$deb" Recommends)
    echo "Recommends: $recommends"
      test "$recommends" = "danos-appearance-kcm, kscreen, plasma-pa, plasma-workspace, bluedevil, bluez, print-manager, cups, plasma-desktop, powerdevil, upower, kinfocenter, kwin-common, orca, accountsservice, kde-config-sddm, kaccounts-integration, plasma-discover, kde-config-updates, packagekit, pkexec"
      for pkg in kscreen plasma-pa plasma-workspace bluedevil bluez print-manager cups plasma-desktop powerdevil upower kinfocenter kwin-common orca accountsservice kde-config-sddm kaccounts-integration plasma-discover kde-config-updates packagekit pkexec; do
      if grep -Eq "(^|, )${pkg}( |,|$)" <<<"$depends"; then
        echo "${pkg} nao deve estar em Depends (so Recommends): $depends" >&2
        exit 1
      fi
    done
    # RNF02: nenhum pacote -dev entre as dependencias.
    if grep -Eq "(^|, )[^,]*-dev( |,|$)" <<<"$depends"; then
      echo "Depends com pacote -dev: $depends" >&2
      exit 1
    fi
    cp "$deb" /out/
    # O .deb e instalado e conferido em um conteiner limpo (abaixo), sem os pacotes de build.
    echo "${app_id} ${exe_name}" > /out/ids.txt

    {
      echo "### Configuracoes do DanOS (CF22): medicoes do CI"
      echo
      echo "Metas provisorias: primeiro quadro em ate 1000 ms e RSS de ate 153600 KiB."
      echo
      echo "\`\`\`"
      cat /out/metricas.txt
      echo "\`\`\`"
    } > /out/resultados.md
  '

# Instala o .deb em um conteiner NOVO, so com as ferramentas do teste (dbus, procps, locales,
# lintian): se o Depends estiver incompleto, o app nao abre aqui. O conteiner de build tem os
# pacotes -dev e todos os modulos QML, entao nao serviria para provar o Depends.
read -r APP_ID EXE_NAME < "$ROOT/.build/settings/ids.txt"
DEB_FILE="$(find "$ROOT/.build/settings" -maxdepth 1 -name "*.deb" -printf "%f\n" | head -n 1)"
test -n "$DEB_FILE"
# As variaveis abaixo expandem dentro do conteiner, de proposito.
# shellcheck disable=SC2016
"$ENGINE" run --rm \
  -e "APP_ID=$APP_ID" -e "EXE_NAME=$EXE_NAME" -e "DEB_FILE=$DEB_FILE" \
  -v "$ROOT/.build/settings:/out" \
  -v "$ROOT/scripts/check-settings-installed.sh:/check-installed.sh:ro" \
  -v "$ROOT/scripts/check-package-docs.sh:/check-package-docs.sh:ro" \
  -v "$ROOT/scripts/lintian-gate.sh:/lintian-gate.sh:ro" \
  "$BASE_IMAGE" bash -euxc '
    set -o pipefail
    export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
    trap "chmod -R a+rX /out" EXIT
    apt-get update
    apt-get install -y --no-install-recommends dbus procps locales
    # A imagem do Ubuntu exclui traducoes (.mo), documentacao e paginas de manual na instalacao:
    # sem isso o .deb chegaria sem o catalogo pt-BR (o --help sairia em ingles) e sem o
    # copyright, o changelog e o manual que o teste confere.
    sed -i "/path-exclude=.*\(locale\|share\/doc\|share\/man\)/d" /etc/dpkg/dpkg.cfg.d/* 2>/dev/null || true
    apt-get install -y --no-install-recommends "/out/${DEB_FILE}"
    dpkg -s "$EXE_NAME" | grep -q "^Status: install ok installed"
    # O pacote traz o catalogo pt-BR e nenhuma biblioteca de desenvolvimento por dependencia.
    test -f /usr/share/locale/pt_BR/LC_MESSAGES/danos_settings.mo
    if dpkg -l | awk "/^ii/ {print \$2}" | grep -E -- "-dev(:|$)"; then
      echo "a instalacao do .deb puxou um pacote -dev" >&2
      exit 1
    fi
    # O auxiliar instalado (CF18, #142): de root, 755, recusa argumento sem sair nada; sem argumento (aqui somos root, no conteiner
    # limpo) trata os seis coletores de administrador e imprime uma linha por coletor. O dpkg do conteiner e o de verdade.
    helper="/usr/libexec/${EXE_NAME}/danos-privacy-disable"
    test "$(stat -c "%U:%a" "$helper")" = "root:755"
    test "$(stat -c "%U:%a" "/usr/share/${EXE_NAME}/coletores.json")" = "root:644"
    grep -q "exec.path\">${helper}<" /usr/share/polkit-1/actions/org.danos.settings.privacy.disable-collectors.policy
    rc=0; "$helper" --qualquer-coisa > /tmp/helper.out 2> /tmp/helper.err || rc=$?
    test "$rc" = 2
    test ! -s /tmp/helper.out
    rc=0; "$helper" > /tmp/helper.out 2> /tmp/helper.err || rc=$?
    cat /tmp/helper.out /tmp/helper.err
    test "$rc" -le 1
    test "$(wc -l < /tmp/helper.out)" = 6
    grep -Eq "^apport=(ok|absent|failed)$" /tmp/helper.out
    cp /tmp/helper.out /out/auxiliar-privacidade.txt
    locale-gen pt_BR.UTF-8
    dbus-run-session -- bash /check-installed.sh "/usr/bin/${EXE_NAME}" "$APP_ID"
    # Documentacao instalada: copyright DEP-5, changelog.Debian.gz e a pagina de manual.
    bash /check-package-docs.sh / "$EXE_NAME" "$EXE_NAME"
    # Lintian (instalado depois, para nao poluir a conferencia acima): reprova o job so por
    # no-copyright-file, no-changelog e no-manual-page; os demais avisos ficam no relatorio
    # (artefato lintian.txt) e sao informativos.
    apt-get install -y --no-install-recommends lintian
    bash /lintian-gate.sh "/out/${DEB_FILE}" /out/lintian.txt
  '
