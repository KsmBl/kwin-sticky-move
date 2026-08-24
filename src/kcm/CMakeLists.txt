# System Settings module for the sticky move plugin
#
# SPDX-License-Identifier: GPL-2.0-or-later

kcmutils_add_qml_kcm(kcm_stickymove SOURCES kcm.cpp)

kconfig_add_kcfg_files(kcm_stickymove
    stickymovesettings.kcfgc
    stickymovepluginsettings.kcfgc
    GENERATE_MOC
)

target_link_libraries(kcm_stickymove PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Quick
    KF6::ConfigGui
    KF6::I18n
    KF6::KCMUtils
    KF6::KCMUtilsQuick
)
