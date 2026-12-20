# SPDX-License-Identifier: MIT
# Confere que o recurso do app (qt_add_qml_module) leva as paginas QML proprias e os dados que elas leem, nos caminhos
# que o catalogo e a pagina usam: o catalogo aponta para qrc:/qt/qml/Danos/Settings/ui/pages/<Pagina>.qml e a pagina
# Privacidade le ../../data/coletores.json (CF18, #142). Uso: cmake -DBUILD_DIR=... -P este-arquivo
if(NOT DEFINED BUILD_DIR OR "${BUILD_DIR}" STREQUAL "")
    message(FATAL_ERROR "Falta -DBUILD_DIR")
endif()

file(GLOB_RECURSE qrcs "${BUILD_DIR}/*.qrc")
set(module_qrc "")
foreach(qrc ${qrcs})
    file(READ "${qrc}" content)
    if(content MATCHES "prefix=\"/qt/qml/Danos/Settings\"")
        string(APPEND module_qrc "${content}")
    endif()
endforeach()
if(module_qrc STREQUAL "")
    message(FATAL_ERROR "Nenhum .qrc do modulo Danos.Settings em ${BUILD_DIR}")
endif()

foreach(alias "ui/Main.qml" "ui/pages/PrivacyPage.qml" "data/coletores.json")
    string(FIND "${module_qrc}" "alias=\"${alias}\"" pos)
    if(pos EQUAL -1)
        message(FATAL_ERROR "O recurso do modulo nao tem \"${alias}\"")
    endif()
endforeach()