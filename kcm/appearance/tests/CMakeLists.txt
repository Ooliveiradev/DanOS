# SPDX-License-Identifier: MIT
add_executable(tst_appearancebackend tst_appearancebackend.cpp)
target_compile_definitions(tst_appearancebackend PRIVATE
    FAKE_CLI="${CMAKE_CURRENT_SOURCE_DIR}/fake-danos-appearance"
    # Fonte das cores e dos nomes de destaque; no repositorio fica em design/.
    TOKENS_JSON="${CMAKE_CURRENT_SOURCE_DIR}/../../../design/tokens.json")
target_link_libraries(tst_appearancebackend PRIVATE danos_appearance_backend Qt6::Test)
add_test(NAME appearancebackend COMMAND tst_appearancebackend)
