# SPDX-License-Identifier: MIT
# Prototipo do shell das Configuracoes (spike CF21, #148, ADR 0006). Hospeda KCMs QML
# por KCMUtils (alternativa L). Codigo de prototipo: o #149 reaproveita o que servir.
cmake_minimum_required(VERSION 3.20)
project(danos-settings-spike VERSION 0.0.1 LANGUAGES CXX)

# Nome do app (pendencia do dono, ADR 0005): definido so aqui.
set(DANOS_SETTINGS_APP_NAME "Configuracoes do DanOS" CACHE STRING "Nome provisorio do app")

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2)
find_package(KF6 REQUIRED COMPONENTS CoreAddons I18n KCMUtils Kirigami)

qt_add_executable(danos-settings-spike
    src/main.cpp
    src/modulehost.cpp
    src/modulehost.h
)
qt_add_qml_module(danos-settings-spike
    URI Danos.SettingsSpike
    VERSION 1.0
    # Prefixo padrao do Qt 6.5+; o motor QML procura os modulos em qrc:/qt/qml.
    RESOURCE_PREFIX /qt/qml
    QML_FILES qml/Main.qml
)
target_compile_definitions(danos-settings-spike PRIVATE
    DANOS_SETTINGS_APP_NAME="${DANOS_SETTINGS_APP_NAME}")
target_link_libraries(danos-settings-spike PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    KF6::CoreAddons KF6::I18n KF6::KCMUtils KF6::KCMUtilsQuick KF6::Kirigami
)
install(TARGETS danos-settings-spike RUNTIME DESTINATION ${KDE_INSTALL_BINDIR})

# KCM de teste (so do spike): usa Aplicar, Restaurar e Padroes, que a Aparencia nao usa.
add_subdirectory(probe-kcm)
