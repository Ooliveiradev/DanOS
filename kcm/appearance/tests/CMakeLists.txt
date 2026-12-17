# SPDX-License-Identifier: MIT
add_executable(tst_appearancebackend tst_appearancebackend.cpp)
target_compile_definitions(tst_appearancebackend PRIVATE
    FAKE_CLI="${CMAKE_CURRENT_SOURCE_DIR}/fake-danos-appearance")
target_link_libraries(tst_appearancebackend PRIVATE danos_appearance_backend Qt6::Test)
add_test(NAME appearancebackend COMMAND tst_appearancebackend)
