# SPDX-License-Identifier: MIT
# Teste QML da pagina (so com DANOS_BUILD_KCM=ON): exige Qt Quick Test, Kirigami e KI18n.
find_package(Qt6 6.4 REQUIRED COMPONENTS Quick QuickTest Qml Gui)

add_executable(tst_appearancepage tst_appearancepage.cpp)
target_compile_definitions(tst_appearancepage PRIVATE
    FAKE_CLI="${CMAKE_CURRENT_SOURCE_DIR}/../fake-danos-appearance"
    TOKENS_JSON="${CMAKE_CURRENT_SOURCE_DIR}/../../../../design/tokens.json"
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(tst_appearancepage PRIVATE
    danos_appearance_backend Qt6::Quick Qt6::QuickTest Qt6::Qml Qt6::Gui KF6::I18n)
add_test(NAME appearancepage COMMAND tst_appearancepage -platform offscreen)
set_tests_properties(appearancepage PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_IMPORT_PATH=${CMAKE_CURRENT_SOURCE_DIR}/../../ui"
    TIMEOUT 120)