# SPDX-License-Identifier: MIT
# Configuracoes do DanOS: app proprio em Qt 6 e Kirigami (ADR 0005, CF22, #149). As paginas
# KCM sao hospedadas por KCMUtils (ADR 0006).
cmake_minimum_required(VERSION 3.20)
project(danos-settings VERSION 0.1.0 LANGUAGES CXX)

# Nome, icone e id do app (pendencia do dono, ADR 0005): definidos SO AQUI. Dai saem o
# titulo da janela, o .desktop, o texto de ajuda e o pacote (appinfo.h e danos-settings.desktop).
set(DANOS_SETTINGS_APP_NAME "Configurações do DanOS" CACHE STRING "Nome provisorio do app")
# Controles deslizantes (sliders) do tema Breeze; provisorio ate a #40.
set(DANOS_SETTINGS_APP_ICON "adjustlevels" CACHE STRING "Icone provisorio do app (nome de tema)")
set(DANOS_SETTINGS_APP_ID "danos-settings" CACHE STRING "Id do app: executavel e arquivo .desktop")
option(DANOS_SETTINGS_BUILD_TESTS "Compila os testes e o KCM de teste (nao instalar o resultado)" ON)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core DBus Gui Qml Quick QuickControls2)
find_package(KF6 REQUIRED COMPONENTS CoreAddons DBusAddons I18n KCMUtils Kirigami)

configure_file(src/appinfo.h.in ${CMAKE_CURRENT_BINARY_DIR}/appinfo.h @ONLY)
configure_file(data/danos-settings.desktop.in ${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_APP_ID}.desktop @ONLY)

# Nucleo sem QML da janela: catalogo, linha de comando, modelo da barra lateral, shell e
# hospedagem de KCM.
add_library(danos_settings_core STATIC
    src/catalog.cpp
    src/catalog.h
    src/launch.cpp
    src/launch.h
    src/modulehost.cpp
    src/modulehost.h
    src/shell.cpp
    src/shell.h
    src/sidebarmodel.cpp
    src/sidebarmodel.h
)
target_include_directories(danos_settings_core PUBLIC src ${CMAKE_CURRENT_BINARY_DIR})
target_compile_definitions(danos_settings_core PRIVATE TRANSLATION_DOMAIN="danos_settings")
target_link_libraries(danos_settings_core PUBLIC
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick
    KF6::CoreAddons KF6::I18n KF6::KCMUtils KF6::KCMUtilsQuick
)

qt_add_executable(danos-settings src/main.cpp)
set_target_properties(danos-settings PROPERTIES OUTPUT_NAME ${DANOS_SETTINGS_APP_ID})
qt_add_qml_module(danos-settings
    URI Danos.Settings
    VERSION 1.0
    # Prefixo padrao do Qt 6.5+; o motor QML procura os modulos em qrc:/qt/qml.
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        ui/Main.qml
        ui/PageMessage.qml
        ui/Sidebar.qml
)
qt_add_resources(danos-settings catalog_data
    PREFIX /danos/settings
    BASE data
    FILES data/catalog.json
)
target_compile_definitions(danos-settings PRIVATE TRANSLATION_DOMAIN="danos_settings")
target_link_libraries(danos-settings PRIVATE
    danos_settings_core Qt6::QuickControls2 KF6::DBusAddons KF6::Kirigami
)

install(TARGETS danos-settings RUNTIME DESTINATION ${KDE_INSTALL_BINDIR})
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/${DANOS_SETTINGS_APP_ID}.desktop DESTINATION ${KDE_INSTALL_APPDIR})
# Traducoes: po/<idioma>/danos_settings.po -> .mo (en-US e o texto de origem).
ki18n_install(po)

# Pacote .deb do app (sem os testes nem o KCM de teste: use -DDANOS_SETTINGS_BUILD_TESTS=OFF).
# O nome do pacote e o resumo saem das mesmas constantes do topo do arquivo.
set(CPACK_GENERATOR DEB)
set(CPACK_PACKAGE_NAME ${DANOS_SETTINGS_APP_ID})
set(CPACK_PACKAGE_VERSION ${PROJECT_VERSION})
set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
set(CPACK_PACKAGE_CONTACT "DanOS contributors <noreply@users.noreply.github.com>")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "${DANOS_SETTINGS_APP_NAME}")
set(CPACK_DEBIAN_PACKAGE_SECTION kde)
# As bibliotecas (Qt, KDE Frameworks) saem do shlibdeps. A mao entram so o que ele nao ve, os
# modulos QML que a janela importa em execucao (os das paginas hospedadas vem nos pacotes das
# proprias paginas), e o piso do KCMUtils (a hospedagem das paginas usa a API publica do KF6 6.0
# em diante). Nenhum pacote -dev (RNF02).
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS "libkf6kcmutilsquick6 (>= 6.0), qml6-module-org-kde-kirigami, qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-layouts")
set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
include(CPack)

if(DANOS_SETTINGS_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()
