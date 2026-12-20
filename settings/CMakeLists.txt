# SPDX-License-Identifier: MIT
# Configuracoes do DanOS: app proprio em Qt 6 e Kirigami (ADR 0005, CF22, #149). As paginas
# KCM sao hospedadas por KCMUtils (ADR 0006).
cmake_minimum_required(VERSION 3.20)
project(danos-settings VERSION 0.1.0 LANGUAGES CXX)

# Nome, icone e id do app (pendencia do dono, ADR 0005): definidos SO AQUI. Dai saem o
# titulo da janela, o .desktop, o texto de ajuda e o pacote (appinfo.h e danos-settings.desktop.in).
set(DANOS_SETTINGS_APP_NAME "Configurações do DanOS" CACHE STRING "Nome provisorio do app")
# Controles deslizantes (sliders) do tema Breeze; provisorio ate a #40.
set(DANOS_SETTINGS_APP_ICON "adjustlevels" CACHE STRING "Icone provisorio do app (nome de tema)")
# Id do app em DNS reverso, no mesmo prefixo org.danos dos pacotes Look and Feel (ADR 0006,
# adendo do R12-1). Dele saem o nome no barramento (KDBusService), o arquivo .desktop, o
# desktopFileName (app_id no Wayland) e o StartupWMClass. O dominio e o nome curto abaixo
# saem dele; nao os defina a mao.
set(DANOS_SETTINGS_APP_ID "org.danos.settings" CACHE STRING "Id do app em DNS reverso: D-Bus, .desktop e desktopFileName")
# Nome do executavel e do pacote .deb (nao entra no nome do servico).
set(DANOS_SETTINGS_EXE_NAME "danos-settings" CACHE STRING "Executavel e pacote .deb")
option(DANOS_SETTINGS_BUILD_TESTS "Compila os testes e o KCM de teste (nao instalar o resultado)" ON)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core DBus Gui Qml Quick QuickControls2)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons DBusAddons I18n KCMUtils Kirigami WindowSystem)

# KDBusService (modo Unique) registra "<dominio invertido>.<nome do app>". Para o servico ser
# exatamente DANOS_SETTINGS_APP_ID, o dominio da organizacao e o id sem o ultimo componente,
# invertido (org.danos.settings -> danos.org), e o nome do app e o ultimo componente.
if(NOT DANOS_SETTINGS_APP_ID MATCHES "^([A-Za-z0-9_-]+(\\.[A-Za-z0-9_-]+)+)\\.([A-Za-z0-9_-]+)$")
    message(FATAL_ERROR "DANOS_SETTINGS_APP_ID deve ter ao menos tres componentes (org.danos.settings): ${DANOS_SETTINGS_APP_ID}")
endif()
set(DANOS_SETTINGS_SHORT_NAME "${CMAKE_MATCH_3}")
string(REPLACE "." ";" _domain_parts "${CMAKE_MATCH_1}")
list(REVERSE _domain_parts)
list(JOIN _domain_parts "." DANOS_SETTINGS_ORG_DOMAIN)

configure_file(src/appinfo.h.in ${CMAKE_CURRENT_BINARY_DIR}/appinfo.h @ONLY)
configure_file(data/danos-settings.desktop.in ${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_APP_ID}.desktop @ONLY)

# Catalogo e busca (CF23, #150): so Qt Core, de proposito. O teste tst_search confere que nenhuma
# biblioteca de rede entra no processo (RNF06).
add_library(danos_settings_search STATIC
    src/catalog.cpp
    src/catalog.h
    src/recentstore.cpp
    src/recentstore.h
    src/searchindex.cpp
    src/searchindex.h
    src/searchmodel.cpp
    src/searchmodel.h
)
target_include_directories(danos_settings_search PUBLIC src)
target_link_libraries(danos_settings_search PUBLIC Qt6::Core)

# Pagina Atualizacoes (CF35, #162): so Qt Core, de proposito (RNF06: nenhuma conexao de rede da pagina; o teste
# tst_updatesbackend confere que Qt Network nao e carregada). Abre o Discover e le o aviso de reinicio.
add_library(danos_settings_updates STATIC
    src/updatesbackend.cpp
    src/updatesbackend.h
)
target_include_directories(danos_settings_updates PUBLIC src)
target_link_libraries(danos_settings_updates PUBLIC Qt6::Core)

# Pagina Privacidade (CF18, #142, RNF06): leitor de estado dos coletores de dados e "Desligar tudo". So Qt Core (o teste
# tst_privacybackend confere que Qt Network nao e carregada). O desligamento de quem exige administrador passa pela acao polkit
# org.danos.settings.privacy.disable-collectors: o pkexec executa o auxiliar privilegiado abaixo, sem argumentos.
set(DANOS_PRIVACY_HELPER_NAME danos-privacy-disable)
set(DANOS_PRIVACY_HELPER_PATH "${CMAKE_INSTALL_PREFIX}/libexec/${DANOS_SETTINGS_EXE_NAME}/${DANOS_PRIVACY_HELPER_NAME}")
# Lista de coletores que o auxiliar le: a copia INSTALADA (pasta de root), nunca a do usuario.
set(DANOS_PRIVACY_COLLECTORS_FILE "${CMAKE_INSTALL_PREFIX}/share/${DANOS_SETTINGS_EXE_NAME}/coletores.json")
set(DANOS_PRIVACY_POLICY_FILE "${CMAKE_CURRENT_BINARY_DIR}/org.danos.settings.privacy.disable-collectors.policy")
configure_file(data/org.danos.settings.privacy.disable-collectors.policy.in ${DANOS_PRIVACY_POLICY_FILE} @ONLY)

add_library(danos_settings_privacy STATIC
    src/dpkgstatus.h
    src/privacybackend.cpp
    src/privacybackend.h
)
target_include_directories(danos_settings_privacy PUBLIC src)
target_compile_definitions(danos_settings_privacy PRIVATE DANOS_PRIVACY_HELPER_PATH="${DANOS_PRIVACY_HELPER_PATH}")
target_link_libraries(danos_settings_privacy PUBLIC Qt6::Core)

add_library(danos_settings_privacy_helper STATIC
    src/dpkgstatus.h
    src/privacyhelper.cpp
    src/privacyhelper.h
)
target_include_directories(danos_settings_privacy_helper PUBLIC src)
target_link_libraries(danos_settings_privacy_helper PUBLIC Qt6::Core)

add_executable(${DANOS_PRIVACY_HELPER_NAME} src/privacyhelper_main.cpp)
target_compile_definitions(${DANOS_PRIVACY_HELPER_NAME} PRIVATE DANOS_PRIVACY_COLLECTORS_FILE="${DANOS_PRIVACY_COLLECTORS_FILE}")
target_link_libraries(${DANOS_PRIVACY_HELPER_NAME} PRIVATE danos_settings_privacy_helper)

# Nucleo sem QML da janela: linha de comando, modelo da barra lateral, shell e hospedagem de KCM.
add_library(danos_settings_core STATIC
    src/findshortcut.cpp
    src/findshortcut.h
    src/launch.cpp
    src/launch.h
    src/modulehost.cpp
    src/modulehost.h
    src/pagebackend.cpp
    src/pagebackend.h
    src/servicecheck.cpp
    src/servicecheck.h
    src/shell.cpp
    src/shell.h
    src/sidebarmodel.cpp
    src/sidebarmodel.h
    src/textscalebackend.cpp
    src/textscalebackend.h
)
target_include_directories(danos_settings_core PUBLIC src ${CMAKE_CURRENT_BINARY_DIR})
target_compile_definitions(danos_settings_core PRIVATE TRANSLATION_DOMAIN="danos_settings")
target_link_libraries(danos_settings_core PUBLIC
    danos_settings_search
    danos_settings_updates
    danos_settings_privacy
    Qt6::Core Qt6::DBus Qt6::Gui Qt6::Qml Qt6::Quick
    KF6::ConfigCore KF6::CoreAddons KF6::I18n KF6::KCMUtils KF6::KCMUtilsQuick KF6::WindowSystem
)

qt_add_executable(danos-settings src/main.cpp)
set_target_properties(danos-settings PROPERTIES OUTPUT_NAME ${DANOS_SETTINGS_EXE_NAME})
qt_add_qml_module(danos-settings
    URI Danos.Settings
    VERSION 1.0
    # Prefixo padrao do Qt 6.5+; o motor QML procura os modulos em qrc:/qt/qml.
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        ui/KeepRevertDialog.qml
        ui/LegalPage.qml
        ui/Main.qml
        ui/PageMessage.qml
        ui/SearchBox.qml
        ui/Sidebar.qml
        ui/TextSizePage.qml
        ui/UpdatesPage.qml
        # Paginas QML proprias (backend so pelo contrato do ADR 0006). Privacidade (CF18, #142): o backend C++ le a lista de
        # coletores do recurso do modulo (data/coletores.json, abaixo), sem XMLHttpRequest.
        ui/pages/PrivacyPage.qml
    RESOURCES
        data/coletores.json
)
qt_add_resources(danos-settings catalog_data
    PREFIX /danos/settings
    BASE data
    FILES data/catalog.json data/synonyms.json
)
target_compile_definitions(danos-settings PRIVATE TRANSLATION_DOMAIN="danos_settings")
target_link_libraries(danos-settings PRIVATE
    danos_settings_core Qt6::QuickControls2 KF6::DBusAddons KF6::Kirigami
)

install(TARGETS danos-settings RUNTIME DESTINATION ${KDE_INSTALL_BINDIR})
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_APP_ID}.desktop DESTINATION ${KDE_INSTALL_APPDIR})
# Desligar tudo (CF18, #142): o auxiliar privilegiado, a copia da lista que so ele le e a acao polkit que o autoriza.
install(TARGETS ${DANOS_PRIVACY_HELPER_NAME} RUNTIME DESTINATION libexec/${DANOS_SETTINGS_EXE_NAME})
install(FILES data/coletores.json DESTINATION share/${DANOS_SETTINGS_EXE_NAME})
install(FILES ${DANOS_PRIVACY_POLICY_FILE} DESTINATION share/polkit-1/actions)
# Traducoes: po/<idioma>/danos_settings.po -> .mo (en-US e o texto de origem).
ki18n_install(po)

# Documentacao do pacote (R13-2): copyright DEP-5 e changelog.Debian.gz (cmake/DanosDebDocs.cmake,
# compartilhado com o KCM) e a pagina de manual em pt-BR, gzipada em man1.
set(DANOS_DEB_REVISION 1)
include(${CMAKE_CURRENT_SOURCE_DIR}/../cmake/DanosDebDocs.cmake)
danos_deb_docs(PACKAGE ${DANOS_SETTINGS_EXE_NAME} VERSION ${PROJECT_VERSION} REVISION ${DANOS_DEB_REVISION}
    CONTACT "DanOS contributors <noreply@users.noreply.github.com>")
string(TOUPPER "${DANOS_SETTINGS_EXE_NAME}" DANOS_SETTINGS_MAN_TITLE)
configure_file(data/danos-settings.1.in ${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_EXE_NAME}.1 @ONLY)
danos_install_gzipped(${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_EXE_NAME}.1 ${KDE_INSTALL_MANDIR}/man1)

# Pacote .deb do app (sem os testes nem o KCM de teste: use -DDANOS_SETTINGS_BUILD_TESTS=OFF).
# O nome do pacote e o resumo saem das mesmas constantes do topo do arquivo.
set(CPACK_GENERATOR DEB)
set(CPACK_PACKAGE_NAME ${DANOS_SETTINGS_EXE_NAME})
set(CPACK_PACKAGE_VERSION ${PROJECT_VERSION})
# Com revisao (0.1.0-1) o pacote deixa de ser nativo do Debian e o changelog certo e o
# changelog.Debian.gz (o lintian aponta wrong-name-for-changelog-of-native-package sem ela).
set(CPACK_DEBIAN_PACKAGE_RELEASE ${DANOS_DEB_REVISION})
set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
set(CPACK_PACKAGE_CONTACT "DanOS contributors <noreply@users.noreply.github.com>")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "${DANOS_SETTINGS_APP_NAME}")
set(CPACK_DEBIAN_PACKAGE_SECTION kde)
# As bibliotecas (Qt, KDE Frameworks, com o piso de versao) saem do shlibdeps. A mao entram so
# os modulos QML que a janela importa em execucao (os das paginas hospedadas vem nos pacotes das
# proprias paginas). Nenhum pacote -dev (RNF02).
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_STRIP_FILES ON)
set(CPACK_PACKAGE_DESCRIPTION "App de Configuracoes do sistema DanOS, em Qt 6 e Kirigami: barra lateral agrupada, paginas hospedadas dos modulos KDE e abertura direta por --page.")
set(CPACK_DEBIAN_PACKAGE_DEPENDS "qml6-module-org-kde-kirigami, qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-layouts")
# A pagina Aparencia (CF24, #151) e o KCM kcm_danos_appearance, que vem no pacote proprio dele. Sem o
# pacote o app abre normalmente e a pagina mostra "nao disponivel". Recomenda, nao exige: o pacote do
# KCM puxa o systemsettings, e a ISO ja instala os dois (#138). As paginas Tela, Som e Notificacoes (CF25, #152)
# sao modulos do KDE dos pacotes kscreen (kcm_kscreen), plasma-pa (kcm_pulseaudio) e plasma-workspace
# (kcm_notifications): tambem so recomendados, pela mesma razao (sem o modulo a pagina fica indisponivel).
# As paginas de dispositivos (CF29, #156) vem de bluedevil (Bluetooth, com o bluez como motor), print-manager
# (impressoras, com o cups como motor) e plasma-desktop (mouse, teclado, atalhos, tablet, toque, controles de jogo
# e acoes de dispositivos): tambem so recomendados, pela mesma razao.
# As paginas Energia e Bateria (CF27, #154) vem de powerdevil (kcm_powerdevilprofilesconfig) e kinfocenter
# (kcm_energyinfo); o upower e o motor da pagina Bateria. O power-profiles-daemon entra por Recommends do proprio
# powerdevil. Os quatro ja vem na ISO base; so recomendados, pela mesma razao.
# As paginas de Acessibilidade (CF33, #160) vem de plasma-desktop (kcm_access), plasma-workspace (fontes, cursor, cores) e
# kwin-common (animacoes e teclado de tela); o orca e o leitor de tela que o kcm_access liga (sem ele a secao Leitor de
# tela mostra "Orca nao instalado"). Todos so recomendados.
# As paginas de Contas (CF31, #158) vem de plasma-workspace (kcm_users, com o accountsservice como motor de usuarios),
# kde-config-sddm (kcm_sddm: login automatico, grava por um helper do KAuth) e kaccounts-integration (kcm_kaccounts):
# tambem so recomendados, pela mesma razao. O kaccounts-providers (provedores como Nextcloud e Google, que puxa o Qt
# WebEngine) NAO entra: decisao do dono, pendente (docs/configuracoes-paginas.md).
# A pagina Sobre (CF20, #144) hospeda o kcm_about-distro, do kinfocenter (ja recomendado acima); a Licencas e marcas e QML
# propria do app e abre os textos de /usr/share/doc/danos, que a ISO instala.
# As paginas Atualizacoes e Opcoes de atualizacao (CF35, #162) vem de plasma-discover (a pagina o abre na secao de
# atualizacoes) e kde-config-updates (kcm_updates); o packagekit e o motor de ambos (o Discover o usa). So recomendados.
# A pagina Privacidade (CF18, #142) usa o pkexec (polkit) so para o Desligar tudo dos coletores que exigem administrador; sem ele
# o botao avisa que falta o programa e a leitura do estado segue funcionando.
set(CPACK_DEBIAN_PACKAGE_RECOMMENDS "danos-appearance-kcm, kscreen, plasma-pa, plasma-workspace, bluedevil, bluez, print-manager, cups, plasma-desktop, powerdevil, upower, kinfocenter, kwin-common, orca, accountsservice, kde-config-sddm, kaccounts-integration, plasma-discover, kde-config-updates, packagekit, pkexec")
set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
include(CPack)

if(DANOS_SETTINGS_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()
