# SPDX-License-Identifier: MIT
find_package(Qt6 6.4 REQUIRED COMPONENTS Test)

# KCM de teste (Aplicar, Restaurar e Padroes). So dos testes: nao instalar (veja o README).
add_subdirectory(probe-kcm)

set(_offscreen "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")

add_executable(tst_catalog tst_catalog.cpp)
target_compile_definitions(tst_catalog PRIVATE
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
    PO_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../po/pt_BR/danos_settings.po"
    SOURCE_DIRS="${CMAKE_CURRENT_SOURCE_DIR}/../src|${CMAKE_CURRENT_SOURCE_DIR}/../ui|${CMAKE_CURRENT_SOURCE_DIR}/../ui/pages"
    SETTINGS_DIR="${CMAKE_CURRENT_SOURCE_DIR}/..")
target_link_libraries(tst_catalog PRIVATE danos_settings_core Qt6::Test)
add_test(NAME catalog COMMAND tst_catalog)
set_tests_properties(catalog PROPERTIES ENVIRONMENT "${_offscreen}")

# Pagina da Aparencia, so para conferir as ancoras da busca; o conteiner do CI a monta (build-settings.sh).
set(DANOS_SETTINGS_APPEARANCE_PAGE "${CMAKE_CURRENT_SOURCE_DIR}/../../kcm/appearance/ui/AppearancePage.qml" CACHE FILEPATH "AppearancePage.qml do KCM")

# Busca (CF23, #150): so a biblioteca de busca, sem Qt Gui nem rede.
add_executable(tst_search tst_search.cpp)
target_compile_definitions(tst_search PRIVATE
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
    SYNONYMS_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/synonyms.json"
    APPEARANCE_PAGE="${DANOS_SETTINGS_APPEARANCE_PAGE}"
    LEGAL_PAGE="${CMAKE_CURRENT_SOURCE_DIR}/../ui/LegalPage.qml"
    UPDATES_PAGE="${CMAKE_CURRENT_SOURCE_DIR}/../ui/UpdatesPage.qml")
target_link_libraries(tst_search PRIVATE danos_settings_search Qt6::Test)
add_test(NAME search COMMAND tst_search)
set_tests_properties(search PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

add_executable(tst_shell tst_shell.cpp)
target_compile_definitions(tst_shell PRIVATE
    UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
    FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/fixtures"
    PROBE_KCM="$<TARGET_FILE:kcm_danos_spike_probe>")
target_link_libraries(tst_shell PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
add_dependencies(tst_shell kcm_danos_spike_probe)
add_test(NAME shell COMMAND tst_shell)
set_tests_properties(shell PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

# Aparencia hospedada (CF24, #151): o plugin REAL kcm_danos_appearance, construido a parte a partir de
# kcm/appearance (o CI faz isso em build-settings.sh). Sem o caminho do .so, estes testes ficam de fora e
# o tst_instance pula o caso da Aparencia. O QML da pagina so existe em kcm/appearance/ui.
set(DANOS_SETTINGS_APPEARANCE_KCM "" CACHE FILEPATH "kcm_danos_appearance.so compilado de kcm/appearance (vazio: pula os testes da Aparencia hospedada)")
get_filename_component(_appearance_dir "${DANOS_SETTINGS_APPEARANCE_PAGE}/../.." ABSOLUTE)
set(DANOS_SETTINGS_APPEARANCE_FAKE_CLI "${_appearance_dir}/tests/fake-danos-appearance" CACHE FILEPATH "Duble do danos-appearance (testes do KCM)")
set(DANOS_SETTINGS_APPEARANCE_TOKENS "${CMAKE_CURRENT_SOURCE_DIR}/../../design/tokens.json" CACHE FILEPATH "design/tokens.json (cores de destaque)")
set(_appearance_defs
    FAKE_CLI="${DANOS_SETTINGS_APPEARANCE_FAKE_CLI}"
    KCM_PLUGIN="${DANOS_SETTINGS_APPEARANCE_KCM}"
    TOKENS_JSON="${DANOS_SETTINGS_APPEARANCE_TOKENS}")

if(DANOS_SETTINGS_APPEARANCE_KCM)
    add_executable(tst_appearancehost tst_appearancehost.cpp)
    target_compile_definitions(tst_appearancehost PRIVATE
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/fixtures"
        CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
        ${_appearance_defs})
    target_link_libraries(tst_appearancehost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME appearancehost COMMAND tst_appearancehost)
    set_tests_properties(appearancehost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
else()
    message(STATUS "DANOS_SETTINGS_APPEARANCE_KCM vazio: testes da Aparencia hospedada pulados")
endif()

# Pagina Licencas e marca (CF20, #144): pagina QML propria do app, aberta pela janela real em offscreen. Nao carrega KCM do KDE.
# O TRADEMARKS.md fica fora de settings/ (o conteiner do CI o monta a parte, build-settings.sh).
set(DANOS_SETTINGS_TRADEMARKS_FILE "${CMAKE_CURRENT_SOURCE_DIR}/../../TRADEMARKS.md" CACHE FILEPATH "TRADEMARKS.md do repositorio (confere a nota da pagina)")
add_executable(tst_legalpage tst_legalpage.cpp)
target_compile_definitions(tst_legalpage PRIVATE
    UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
    PO_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../po/pt_BR/danos_settings.po"
    TRADEMARKS_FILE="${DANOS_SETTINGS_TRADEMARKS_FILE}")
target_link_libraries(tst_legalpage PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
add_test(NAME legalpage COMMAND tst_legalpage)
set_tests_properties(legalpage PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

# Servicos de que as paginas dependem (CF25, #152): sondas do PipeWire e do KWin, `needs` do catalogo e a
# pagina indisponivel com o motivo. Nao carrega KCM do KDE. A sonda do compositor usa o barramento de
# sessao (o CI roda dentro do dbus-run-session; sem ele esse caso e pulado).
add_executable(tst_services tst_services.cpp)
target_compile_definitions(tst_services PRIVATE CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
target_link_libraries(tst_services PRIVATE danos_settings_core Qt6::Test)
add_test(NAME services COMMAND tst_services)
set_tests_properties(services PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

# Tela, Som e Notificacoes hospedadas (CF25, #152): os plugins REAIS do KDE (pacotes kscreen, plasma-pa e
# plasma-workspace), como no spike do ADR 0006. So rodam onde os tres estao instalados: o CI os instala no
# conteiner e liga a opcao; sem ela estes testes ficam de fora (o desenvolvedor sem os pacotes nao falha).
option(DANOS_SETTINGS_SYSTEM_KCMS "Testa os KCMs reais kcm_kscreen, kcm_pulseaudio e kcm_notifications (exige os pacotes instalados)" OFF)
if(DANOS_SETTINGS_SYSTEM_KCMS)
    add_executable(tst_systemhost tst_systemhost.cpp)
    target_compile_definitions(tst_systemhost PRIVATE CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui")
    target_link_libraries(tst_systemhost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami KF6::ConfigCore)
    add_test(NAME systemhost COMMAND tst_systemhost)
    set_tests_properties(systemhost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
else()
    message(STATUS "DANOS_SETTINGS_SYSTEM_KCMS desligado: testes dos KCMs reais de Tela, Som e Notificacoes pulados")
endif()

# KCMs de dispositivos (CF29, #156): so com os pacotes bluedevil, plasma-desktop e print-manager instalados
# (o conteiner do CI os instala em build-settings.sh). Fora dele, os testes ficam de fora.
option(DANOS_SETTINGS_DEVICE_KCMS "Compila os testes com os plugins reais dos KCMs de dispositivos (exige os pacotes instalados)" OFF)
if(DANOS_SETTINGS_DEVICE_KCMS)
    add_executable(tst_devicehost tst_devicehost.cpp)
    target_compile_definitions(tst_devicehost PRIVATE
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
    target_link_libraries(tst_devicehost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME devicehost COMMAND tst_devicehost)
    set_tests_properties(devicehost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

    # Hora e idioma (CF32, #159): kcm_clock e kcm_keyboard (plasma-desktop) e kcm_regionandlang (plasma-workspace), os
    # mesmos pacotes do conteiner do CI.
    add_executable(tst_timehost tst_timehost.cpp)
    target_compile_definitions(tst_timehost PRIVATE UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
    target_link_libraries(tst_timehost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME timehost COMMAND tst_timehost)
    set_tests_properties(timehost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
endif()

# KCMs de energia (CF27, #154): so com os pacotes powerdevil e kinfocenter instalados (o conteiner do CI os instala em
# build-settings.sh). Fora dele, o teste fica de fora. Usa KF6::Config para ler o powerdevilrc que o modulo grava.
option(DANOS_SETTINGS_POWER_KCMS "Compila o teste com os plugins reais dos KCMs de energia (exige os pacotes instalados)" OFF)
if(DANOS_SETTINGS_POWER_KCMS)
    find_package(KF6Config REQUIRED)
    add_executable(tst_powerhost tst_powerhost.cpp)
    target_compile_definitions(tst_powerhost PRIVATE CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui")
    target_link_libraries(tst_powerhost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami KF6::ConfigCore)
    add_test(NAME powerhost COMMAND tst_powerhost)
    set_tests_properties(powerhost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

    # Pagina Sobre (CF20, #144): kcm_about-distro tambem e do kinfocenter, entao o teste mora aqui. O kcm-about-distrorc vem do
    # hook REAL da ISO (0130-marca) rodado sobre um rootfs de mentira; os dois arquivos ficam fora de settings/ e o conteiner
    # do CI os monta a parte (build-settings.sh).
    set(DANOS_SETTINGS_MARCA_HOOK "${CMAKE_CURRENT_SOURCE_DIR}/../../iso/config/hooks/normal/0130-marca.hook.chroot" CACHE FILEPATH "Hook 0130-marca da ISO")
    set(DANOS_SETTINGS_BRANDING_CONF "${CMAKE_CURRENT_SOURCE_DIR}/../../iso/branding.conf" CACHE FILEPATH "iso/branding.conf")
    add_executable(tst_abouthost tst_abouthost.cpp)
    target_compile_definitions(tst_abouthost PRIVATE CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        MARCA_HOOK="${DANOS_SETTINGS_MARCA_HOOK}"
        BRANDING_CONF="${DANOS_SETTINGS_BRANDING_CONF}")
    target_link_libraries(tst_abouthost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME abouthost COMMAND tst_abouthost)
    set_tests_properties(abouthost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
endif()
# KCMs de Acessibilidade (CF33, #160): so com plasma-desktop, plasma-workspace e kwin-common instalados (o conteiner
# do CI os instala em build-settings.sh). Fora dele, o teste fica de fora.
option(DANOS_SETTINGS_ACCESS_KCMS "Compila os testes com os plugins reais dos KCMs de Acessibilidade (exige os pacotes instalados)" OFF)
if(DANOS_SETTINGS_ACCESS_KCMS)
    add_executable(tst_accesshost tst_accesshost.cpp)
    target_compile_definitions(tst_accesshost PRIVATE
        UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/fixtures"
        CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
    target_link_libraries(tst_accesshost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME accesshost COMMAND tst_accesshost)
    set_tests_properties(accesshost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
endif()
# KCMs de Contas (CF31, #158): kcm_users (plasma-workspace), kcm_kaccounts (kaccounts-integration) e kcm_sddm
# (kde-config-sddm). Os testes que mexem no sistema so rodam como usuario comum com DANOS_SETTINGS_ACCOUNTS_REAL=1 (o
# scripts/build-settings.sh faz isso no conteiner, com o AccountsService, o polkitd e o helper do KAuth reais).
option(DANOS_SETTINGS_ACCOUNTS_KCMS "Compila os testes com os plugins reais dos KCMs de Contas (exige os pacotes e o AccountsService)" OFF)
if(DANOS_SETTINGS_ACCOUNTS_KCMS)
    add_executable(tst_accountshost tst_accountshost.cpp)
    target_compile_definitions(tst_accountshost PRIVATE UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
        CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
    target_link_libraries(tst_accountshost PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
    add_test(NAME accountshost COMMAND tst_accountshost)
    set_tests_properties(accountshost PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)
endif()
# Pagina Privacidade (CF18, #142): o leitor de estado (tst_privacybackend: coletores falsos, sem janela), o auxiliar privilegiado
# e a acao polkit dele (tst_privacyhelper: executor falso, nada roda como root) e a pagina na janela real (tst_privacy).
add_executable(tst_privacybackend tst_privacybackend.cpp)
target_compile_definitions(tst_privacybackend PRIVATE
    COLLECTORS_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/coletores.json"
    BACKEND_SOURCE="${CMAKE_CURRENT_SOURCE_DIR}/../src/privacybackend.cpp")
target_link_libraries(tst_privacybackend PRIVATE danos_settings_privacy Qt6::Test)
add_test(NAME privacybackend COMMAND tst_privacybackend)
set_tests_properties(privacybackend PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

add_executable(tst_privacyhelper tst_privacyhelper.cpp)
target_compile_definitions(tst_privacyhelper PRIVATE
    COLLECTORS_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/coletores.json"
    POLICY_FILE="${DANOS_PRIVACY_POLICY_FILE}"
    HELPER_PATH="${DANOS_PRIVACY_HELPER_PATH}"
    HELPER_EXE="$<TARGET_FILE:${DANOS_PRIVACY_HELPER_NAME}>")
target_link_libraries(tst_privacyhelper PRIVATE danos_settings_privacy_helper danos_settings_privacy Qt6::Test)
add_dependencies(tst_privacyhelper ${DANOS_PRIVACY_HELPER_NAME})
add_test(NAME privacyhelper COMMAND tst_privacyhelper)
set_tests_properties(privacyhelper PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

add_executable(tst_privacy tst_privacy.cpp)
target_compile_definitions(tst_privacy PRIVATE
    UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
    FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/fixtures"
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
    COLLECTORS_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/coletores.json"
    MAIN_SOURCE="${CMAKE_CURRENT_SOURCE_DIR}/../src/main.cpp")
target_link_libraries(tst_privacy PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
add_test(NAME privacy COMMAND tst_privacy)
set_tests_properties(privacy PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

# Pagina Tamanho do texto (RF26-28, CF33, #160): backend (kdeglobals), contrato de pagina com backend, pagina QML em
# offscreen e Manter/Reverter. Nao carrega KCM do KDE: roda em qualquer maquina com Qt e Kirigami.
# O dialogo Manter/Reverter da pagina e copia do da Aparencia; o teste confere que sao identicos (a pasta ui da Aparencia
# vem do mesmo caminho da pagina dela, que o CI monta).
get_filename_component(_appearance_ui "${DANOS_SETTINGS_APPEARANCE_PAGE}" DIRECTORY)
add_executable(tst_textscale tst_textscale.cpp)
target_compile_definitions(tst_textscale PRIVATE
    UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
    APPEARANCE_DIALOG="${_appearance_ui}/KeepRevertDialog.qml"
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
target_link_libraries(tst_textscale PRIVATE danos_settings_core Qt6::Test Qt6::DBus Qt6::QuickControls2 KF6::Kirigami KF6::ConfigCore)
add_test(NAME textscale COMMAND tst_textscale)
set_tests_properties(textscale PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

# Pagina Atualizacoes (CF35, #162): o UpdatesBackend sozinho (so Qt Core: o teste confere que Qt Network nao e carregada).
add_executable(tst_updatesbackend tst_updatesbackend.cpp)
target_link_libraries(tst_updatesbackend PRIVATE danos_settings_updates Qt6::Test)
add_test(NAME updatesbackend COMMAND tst_updatesbackend)
set_tests_properties(updatesbackend PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 120)

# A pagina Atualizacoes na janela real (Discover de teste) e, com o pacote kde-config-updates instalado (o conteiner do CI o
# instala em build-settings.sh), o plugin real kcm_updates das opcoes de atualizacao. Fora do CI a opcao fica desligada.
option(DANOS_SETTINGS_UPDATES_KCMS "Testa o plugin real kcm_updates (exige o pacote kde-config-updates instalado)" OFF)
add_executable(tst_updates tst_updates.cpp)
target_compile_definitions(tst_updates PRIVATE
    UI_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../ui"
    CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json"
    CMAKE_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../CMakeLists.txt"
    MAIN_CPP="${CMAKE_CURRENT_SOURCE_DIR}/../src/main.cpp")
if(DANOS_SETTINGS_UPDATES_KCMS)
    target_compile_definitions(tst_updates PRIVATE UPDATES_KCM=1)
else()
    message(STATUS "DANOS_SETTINGS_UPDATES_KCMS desligado: o teste do plugin real kcm_updates fica pulado")
endif()
target_link_libraries(tst_updates PRIVATE danos_settings_core Qt6::Test Qt6::QuickControls2 KF6::Kirigami)
add_test(NAME updates COMMAND tst_updates)
set_tests_properties(updates PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

add_executable(tst_launch tst_launch.cpp)
target_compile_definitions(tst_launch PRIVATE CATALOG_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../data/catalog.json")
target_link_libraries(tst_launch PRIVATE danos_settings_core Qt6::Test)
add_test(NAME launch COMMAND tst_launch)
set_tests_properties(launch PROPERTIES ENVIRONMENT "${_offscreen}")

# Processo real: --help, --version, instancia unica e encerramento sem processo residente.
# Precisa de barramento de sessao (o CI usa dbus-run-session).
add_executable(tst_instance tst_instance.cpp)
target_compile_definitions(tst_instance PRIVATE
    APP_BINARY="$<TARGET_FILE:danos-settings>"
    APP_ID="${DANOS_SETTINGS_APP_ID}"
    EXE_NAME="${DANOS_SETTINGS_EXE_NAME}"
    APP_VERSION="${PROJECT_VERSION}")
target_link_libraries(tst_instance PRIVATE Qt6::Test Qt6::DBus)
if(DANOS_SETTINGS_APPEARANCE_KCM)
    target_compile_definitions(tst_instance PRIVATE APPEARANCE_E2E=1 ${_appearance_defs})
endif()
add_dependencies(tst_instance danos-settings)
add_test(NAME instance COMMAND tst_instance)
set_tests_properties(instance PROPERTIES ENVIRONMENT "${_offscreen}" TIMEOUT 240)

# O nome do app vem de um unico lugar: o .desktop e o appinfo.h gerados precisam te-lo.
add_test(NAME app-name
    COMMAND ${CMAKE_COMMAND}
        -DNAME=${DANOS_SETTINGS_APP_NAME}
        -DICON=${DANOS_SETTINGS_APP_ICON}
        -DAPP_ID=${DANOS_SETTINGS_APP_ID}
        -DEXE_NAME=${DANOS_SETTINGS_EXE_NAME}
        -DDESKTOP=${CMAKE_BINARY_DIR}/${DANOS_SETTINGS_APP_ID}.desktop
        -DHEADER=${CMAKE_BINARY_DIR}/appinfo.h
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check-app-name.cmake)
