# SPDX-License-Identifier: MIT
kcmutils_add_qml_kcm(kcm_danos_spike_probe SOURCES probekcm.cpp)
target_compile_definitions(kcm_danos_spike_probe PRIVATE TRANSLATION_DOMAIN="kcm_danos_spike_probe")
target_link_libraries(kcm_danos_spike_probe PRIVATE
    Qt6::Quick Qt6::Qml KF6::CoreAddons KF6::I18n KF6::KCMUtils KF6::KCMUtilsQuick)