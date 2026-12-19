# SPDX-License-Identifier: MIT
# Comprime IN em OUT com gzip -9n (sem nome nem data no cabecalho: saida reproduzivel).
# Uso: cmake -DGZIP=<gzip> -DIN=<arquivo> -DOUT=<arquivo.gz> -P DanosGzip.cmake
execute_process(
    COMMAND ${GZIP} -9nc "${IN}"
    OUTPUT_FILE "${OUT}"
    RESULT_VARIABLE _result)
if(NOT _result EQUAL 0)
    file(REMOVE "${OUT}")
    message(FATAL_ERROR "gzip falhou (${_result}) em ${IN}")
endif()
