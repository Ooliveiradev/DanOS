# SPDX-License-Identifier: MIT
# Confere que o nome e o icone do app (definidos so no CMakeLists.txt) chegaram ao .desktop e
# ao appinfo.h gerados. Uso: cmake -DNAME=... -DICON=... -DDESKTOP=... -DHEADER=... -P este-arquivo
foreach(var NAME ICON APP_ID EXE_NAME DESKTOP HEADER)
    if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "Falta -D${var}")
    endif()
endforeach()

file(READ "${DESKTOP}" desktop)
file(READ "${HEADER}" header)
foreach(needle "Name=${NAME}" "Icon=${ICON}" "Exec=${EXE_NAME}" "StartupWMClass=${APP_ID}")
    string(FIND "${desktop}" "${needle}" pos)
    if(pos EQUAL -1)
        message(FATAL_ERROR "O .desktop nao tem \"${needle}\"")
    endif()
endforeach()
foreach(needle "DANOS_SETTINGS_APP_NAME \"${NAME}\"" "DANOS_SETTINGS_APP_ICON \"${ICON}\"" "DANOS_SETTINGS_APP_ID \"${APP_ID}\"" "DANOS_SETTINGS_EXE_NAME \"${EXE_NAME}\"")
    string(FIND "${header}" "${needle}" pos)
    if(pos EQUAL -1)
        message(FATAL_ERROR "O appinfo.h nao tem ${needle}")
    endif()
endforeach()
