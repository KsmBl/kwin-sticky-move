# kwin-sticky-move
#
# Builds a KWin binary plugin against the installed KWin headers and libkwin.
# KWin plugins are ABI-tied to the compositor: the plugin IID carries KWin's
# version, so after a KWin update this must be rebuilt (an outdated plugin is
# simply not loaded, it cannot break the session).
#
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.20)

project(kwin-sticky-move VERSION 1.0.0)

set(QT_MIN_VERSION 6.7.0)
set(KF6_MIN_VERSION 6.0.0)

find_package(ECM ${KF6_MIN_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

# KWin is built as C++20; its headers require it.
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# KWin's headers pull in QApplication, so Widgets is needed to compile against them.
find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Core DBus Gui Qml Quick Widgets)
find_package(KF6 ${KF6_MIN_VERSION} REQUIRED COMPONENTS CoreAddons Config I18n KCMUtils WindowSystem)

find_path(KWIN_INCLUDE_DIR
    NAMES plugin.h
    PATH_SUFFIXES kwin
    DOC "KWin development headers"
    REQUIRED
)
find_library(KWIN_LIBRARY
    NAMES kwin
    DOC "libkwin"
    REQUIRED
)

message(STATUS "KWin headers: ${KWIN_INCLUDE_DIR}")
message(STATUS "KWin library: ${KWIN_LIBRARY}")

kcoreaddons_add_plugin(stickymove
    INSTALL_NAMESPACE "kwin/plugins"
    SOURCES
        src/main.cpp
        src/stickymove.cpp
)

target_include_directories(stickymove PRIVATE ${KWIN_INCLUDE_DIR})

target_link_libraries(stickymove PRIVATE
    ${KWIN_LIBRARY}
    Qt6::Core
    Qt6::DBus
    Qt6::Gui
    Qt6::Widgets
    KF6::ConfigCore
    KF6::WindowSystem
)

# System Settings module: Window Management -> Sticky Window Move
add_subdirectory(src/kcm)
