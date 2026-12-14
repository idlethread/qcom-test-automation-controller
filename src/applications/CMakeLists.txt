# Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause

cmake_minimum_required(VERSION 3.24)
project(applications VERSION 1.0 LANGUAGES C CXX)

set(CMAKE_INCLUDE_CURRENT_DIR ON)

find_package(QT NAMES Qt6 REQUIRED COMPONENTS Core)

qt_standard_project_setup(REQUIRES 6.9)

option(DEPLOY_APPS "Run windeployqt/macdeployqt from the install step to bundle the Qt runtime (slow)" OFF)

# Register a Qt deployment script for an application.
#
# Deployment is opt-in: windeployqt/macdeployqt are slow and only wanted when
# building a distribution package, not during routine development installs.
#
# Linux is excluded regardless. An installed Linux binary links against the
# system Qt, so running the deploy tool would copy system libraries into the
# install prefix; build.sh handles Linux bundling into the build tree instead.
macro(qtac_deploy_app target)
    if(DEPLOY_APPS AND (WIN32 OR APPLE))
        qt_generate_deploy_app_script(
            TARGET ${target}
            OUTPUT_SCRIPT deploy_script
            NO_UNSUPPORTED_PLATFORM_ERROR
        )
        install(SCRIPT ${deploy_script})
    endif()
endmacro()

add_subdirectory(devlist)
add_subdirectory(tacdump)
add_subdirectory(ftdi-check)
add_subdirectory(updatedevicelist)
add_subdirectory(device-catalog)
add_subdirectory(test-automation-controller)
add_subdirectory(tac-configuration-editor)
add_subdirectory(programmers)
