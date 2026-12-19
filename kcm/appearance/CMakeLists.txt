# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.20)
project(danos-appearance-kcm VERSION 0.1.0 LANGUAGES CXX)

# DANOS_BUILD_KCM=OFF compila so o motor (Qt Core) e os testes, sem KDE Frameworks.
option(DANOS_BUILD_KCM "Compila o modulo das Configuracoes do Sistema (exige KDE Frameworks 6)" ON)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Test)

# Motor: chama o CLI danos-appearance. Sem dependencia do Plasma.
add_library(danos_appearance_backend STATIC src/appearancebackend.cpp)
target_include_directories(danos_appearance_backend PUBLIC src)
target_link_libraries(danos_appearance_backend PUBLIC Qt6::Core Qt6::Gui)

enable_testing()
add_subdirectory(tests)

if(DANOS_BUILD_KCM)
    find_package(ECM 6.0 REQUIRED NO_MODULE)
    set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
    include(KDEInstallDirs)
    include(KDECMakeSettings)

    find_package(Qt6 6.4 REQUIRED COMPONENTS Quick Qml)
    find_package(KF6 REQUIRED COMPONENTS CoreAddons I18n KCMUtils Kirigami)

    add_compile_definitions(TRANSLATION_DOMAIN="kcm_danos_appearance")

    # Plugin das Configuracoes do Sistema; a pagina QML fica em ui/main.qml e o
    # metadado em kcm_danos_appearance.json (instalado tambem como .desktop).
    kcmutils_add_qml_kcm(kcm_danos_appearance SOURCES src/danosappearancekcm.cpp)
    target_include_directories(kcm_danos_appearance PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
    target_link_libraries(kcm_danos_appearance PRIVATE
        danos_appearance_backend
        Qt6::Quick
        Qt6::Qml
        KF6::CoreAddons
        KF6::I18n
        KF6::KCMUtils
        KF6::KCMUtilsQuick
    )

    # Teste QML da pagina (offscreen); precisa de Kirigami e KI18n.
    add_subdirectory(tests/qml)

    # Traducoes: po/<idioma>/kcm_danos_appearance.po -> .mo (en-US e o texto de origem).
    ki18n_install(po)

    # Pacote .deb do modulo (sem o CLI, que vem na ISO; veja README.md). Copyright DEP-5 e
    # changelog.Debian.gz vem do cmake/DanosDebDocs.cmake (R13-2). O modulo nao tem executavel,
    # entao nao leva pagina de manual (o lintian so cobra man de binario em /usr/bin).
    set(DANOS_DEB_REVISION 1)
    include(${CMAKE_CURRENT_SOURCE_DIR}/../../cmake/DanosDebDocs.cmake)
    danos_deb_docs(PACKAGE danos-appearance-kcm VERSION ${PROJECT_VERSION} REVISION ${DANOS_DEB_REVISION}
        CONTACT "DanOS contributors <noreply@users.noreply.github.com>")
    set(CPACK_GENERATOR DEB)
    set(CPACK_PACKAGE_NAME danos-appearance-kcm)
    set(CPACK_PACKAGE_VERSION ${PROJECT_VERSION})
    # Com revisao (0.1.0-1) o pacote deixa de ser nativo e o changelog.Debian.gz e o nome certo.
    set(CPACK_DEBIAN_PACKAGE_RELEASE ${DANOS_DEB_REVISION})
    set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
    set(CPACK_PACKAGE_CONTACT "DanOS contributors <noreply@users.noreply.github.com>")
    set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Modulo de Aparencia do DanOS para as Configuracoes do Sistema")
    set(CPACK_DEBIAN_PACKAGE_SECTION kde)
    set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
    set(CPACK_DEBIAN_PACKAGE_DEPENDS "systemsettings, qml6-module-org-kde-kirigami, qml6-module-org-kde-kcmutils")
    set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
    include(CPack)
endif()
