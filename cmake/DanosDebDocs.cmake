# SPDX-License-Identifier: MIT
# Documentacao minima dos pacotes .deb gerados por CPack (R13-2): copyright em DEP-5 e
# changelog.Debian.gz, os dois arquivos que o lintian cobra (no-copyright-file e no-changelog).
# Compartilhado por settings/ e kcm/appearance/.
#
#   danos_deb_docs(PACKAGE <nome> VERSION <x.y.z> REVISION <n> CONTACT "<Nome <email>>")
#
# O changelog sai da versao do CMake, com uma entrada so. A data vem de SOURCE_DATE_EPOCH quando
# existir; sem ela, e a epoch 0 (1970-01-01), nunca a data do build, para o pacote ser
# reproduzivel. O gzip usa -9n (maxima compressao, sem nome nem data no cabecalho), como o
# lintian exige.
include_guard(GLOBAL)

find_program(DANOS_GZIP gzip REQUIRED)
set(_DANOS_DEBDOCS_DIR "${CMAKE_CURRENT_LIST_DIR}")

# Data no formato do cabecalho do changelog Debian (RFC 2822), sem depender da localidade.
function(_danos_changelog_date out)
    if(DEFINED ENV{SOURCE_DATE_EPOCH})
        set(_restore "$ENV{SOURCE_DATE_EPOCH}")
    else()
        set(ENV{SOURCE_DATE_EPOCH} 0)
    endif()
    string(TIMESTAMP _wday "%w" UTC)
    string(TIMESTAMP _day "%d" UTC)
    string(TIMESTAMP _month "%m" UTC)
    string(REGEX REPLACE "^0" "" _month "${_month}")
    string(TIMESTAMP _rest "%Y %H:%M:%S +0000" UTC)
    if(DEFINED _restore)
        set(ENV{SOURCE_DATE_EPOCH} "${_restore}")
    else()
        unset(ENV{SOURCE_DATE_EPOCH})
    endif()
    set(_wdays Sun Mon Tue Wed Thu Fri Sat)
    set(_months Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)
    math(EXPR _month_index "${_month} - 1")
    list(GET _wdays ${_wday} _wname)
    list(GET _months ${_month_index} _mname)
    set(${out} "${_wname}, ${_day} ${_mname} ${_rest}" PARENT_SCOPE)
endfunction()

function(danos_deb_docs)
    cmake_parse_arguments(ARG "" "PACKAGE;VERSION;REVISION;CONTACT" "" ${ARGN})
    foreach(_arg PACKAGE VERSION REVISION CONTACT)
        if(NOT ARG_${_arg})
            message(FATAL_ERROR "danos_deb_docs: falta ${_arg}")
        endif()
    endforeach()

    _danos_changelog_date(_date)
    set(_plain "${CMAKE_CURRENT_BINARY_DIR}/changelog.Debian")
    set(_gz "${_plain}.gz")
    file(WRITE "${_plain}"
"${ARG_PACKAGE} (${ARG_VERSION}-${ARG_REVISION}) unstable; urgency=low

  * Pacote gerado pelo CMake e pelo CPack a partir da versão ${ARG_VERSION}.
    O histórico de mudanças do projeto está no CHANGELOG.md do repositório.

 -- ${ARG_CONTACT}  ${_date}
")
    add_custom_command(
        OUTPUT "${_gz}"
        COMMAND ${CMAKE_COMMAND} -DGZIP=${DANOS_GZIP} -DIN=${_plain} -DOUT=${_gz} -P ${_DANOS_DEBDOCS_DIR}/DanosGzip.cmake
        DEPENDS "${_plain}" "${_DANOS_DEBDOCS_DIR}/DanosGzip.cmake"
        VERBATIM)
    add_custom_target(${ARG_PACKAGE}_changelog ALL DEPENDS "${_gz}")

    install(FILES "${_gz}" DESTINATION share/doc/${ARG_PACKAGE})
    install(FILES "${_DANOS_DEBDOCS_DIR}/danos-copyright"
        DESTINATION share/doc/${ARG_PACKAGE} RENAME copyright)
endfunction()

# Comprime um arquivo como o lintian espera (gzip -9n) e instala em <destino>.
function(danos_install_gzipped file destination)
    get_filename_component(_name "${file}" NAME)
    set(_gz "${CMAKE_CURRENT_BINARY_DIR}/${_name}.gz")
    add_custom_command(
        OUTPUT "${_gz}"
        COMMAND ${CMAKE_COMMAND} -DGZIP=${DANOS_GZIP} -DIN=${file} -DOUT=${_gz} -P ${_DANOS_DEBDOCS_DIR}/DanosGzip.cmake
        DEPENDS "${file}" "${_DANOS_DEBDOCS_DIR}/DanosGzip.cmake"
        VERBATIM)
    add_custom_target(${_name}_gzip ALL DEPENDS "${_gz}")
    install(FILES "${_gz}" DESTINATION "${destination}")
endfunction()
