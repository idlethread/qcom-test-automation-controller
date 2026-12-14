# Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
#
# Downloads the FTDI D2XX driver archive and stages the import library into
# __Builds/<target>/<config>/lib/.
#
# include()d from non-gui/CMakeLists.txt, which must first set FTDI_URL,
# FTDI_ARCHIVE, DEBUG_LIB and RELEASE_LIB (plus FTDI_WIN_ARCH and the
# FTDI_ZIP_*_GLOB pair on Windows). Runs in the caller's scope.
#
# Not used on macOS: FTDI ships the Darwin driver inside a .dmg disk image
# rather than as a tarball at a stable URL, so there is nothing to download and
# the caller resolves the library with find_library() instead.

set(ARCHIVE_PATH "${CMAKE_SOURCE_DIR}/../third-party/${FTDI_ARCHIVE}")
set(TEMP_DIR     "${CMAKE_CURRENT_BINARY_DIR}/ftdi_extract")

set(DOWNLOAD_SUCCESS FALSE)
if(EXISTS "${ARCHIVE_PATH}")
    execute_process(COMMAND ${CMAKE_COMMAND} -E tar tf "${ARCHIVE_PATH}"
        RESULT_VARIABLE TAR_RESULT OUTPUT_QUIET ERROR_QUIET)
    if(TAR_RESULT EQUAL 0)
        set(DOWNLOAD_SUCCESS TRUE)
        message(STATUS "FTDI: using existing archive at ${ARCHIVE_PATH}")
    else()
        file(REMOVE "${ARCHIVE_PATH}")
    endif()
endif()

if(NOT DOWNLOAD_SUCCESS)
    set(RETRY_COUNT 0)
    while(RETRY_COUNT LESS 3)
        math(EXPR RETRY_COUNT "${RETRY_COUNT} + 1")
        file(DOWNLOAD "${FTDI_URL}" "${ARCHIVE_PATH}" SHOW_PROGRESS STATUS DOWNLOAD_STATUS TIMEOUT 300)
        list(GET DOWNLOAD_STATUS 0 DOWNLOAD_ERROR_CODE)
        if(DOWNLOAD_ERROR_CODE EQUAL 0 AND EXISTS "${ARCHIVE_PATH}")
            execute_process(COMMAND ${CMAKE_COMMAND} -E tar tf "${ARCHIVE_PATH}"
                RESULT_VARIABLE TAR_RESULT OUTPUT_QUIET ERROR_QUIET)
            if(TAR_RESULT EQUAL 0)
                set(DOWNLOAD_SUCCESS TRUE)
                break()
            endif()
        endif()
        if(RETRY_COUNT LESS 3)
            execute_process(COMMAND ${CMAKE_COMMAND} -E sleep 5)
        endif()
    endwhile()
    if(NOT DOWNLOAD_SUCCESS)
        message(FATAL_ERROR
            "Failed to download FTDI archive after ${RETRY_COUNT} attempts.\n"
            "Manually download '${FTDI_ARCHIVE}' from:\n  ${FTDI_URL}\n"
            "Place it at: ${ARCHIVE_PATH}\nThen re-run cmake.")
    endif()
endif()

file(REMOVE_RECURSE "${TEMP_DIR}")
file(MAKE_DIRECTORY "${TEMP_DIR}")
execute_process(COMMAND ${CMAKE_COMMAND} -E tar xf "${ARCHIVE_PATH}" WORKING_DIRECTORY "${TEMP_DIR}")

if(WIN32)
    file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/lib")
    file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/lib")
    file(GLOB SOURCE_LIB "${TEMP_DIR}/${FTDI_ZIP_LIB_GLOB}")
    file(GLOB SOURCE_DLL "${TEMP_DIR}/${FTDI_ZIP_DLL_GLOB}")
    if(SOURCE_DLL)
        file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/bin")
        file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/bin")
        file(COPY "${SOURCE_DLL}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/bin")
        get_filename_component(SOURCE_DLL_NAME "${SOURCE_DLL}" NAME)
        if(NOT SOURCE_DLL_NAME STREQUAL "ftd2xx.dll")
            file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/bin/${SOURCE_DLL_NAME}"
                        "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/bin/ftd2xx.dll")
        endif()
        file(COPY "${SOURCE_DLL}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/bin")
        if(NOT SOURCE_DLL_NAME STREQUAL "ftd2xx.dll")
            file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/bin/${SOURCE_DLL_NAME}"
                        "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/bin/ftd2xx.dll")
        endif()
        # Also copy into the source/ subtree output bin so qtac-app.exe can find
        # it at runtime and the installer packages it alongside the executable.
        file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/__Builds/${FTDI_WIN_ARCH}/Debug/bin")
        file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/__Builds/${FTDI_WIN_ARCH}/Release/bin")
        file(COPY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/bin/ftd2xx.dll"
             DESTINATION "${CMAKE_SOURCE_DIR}/__Builds/${FTDI_WIN_ARCH}/Debug/bin")
        file(COPY "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/bin/ftd2xx.dll"
             DESTINATION "${CMAKE_SOURCE_DIR}/__Builds/${FTDI_WIN_ARCH}/Release/bin")
    endif()
    if(NOT SOURCE_LIB AND FTDI_WIN_ARCH STREQUAL "x64")
        file(GLOB SOURCE_LIB "${TEMP_DIR}/Static/amd64/ftd2xx.lib")
    endif()
    if(NOT SOURCE_LIB)
        message(FATAL_ERROR "FTDI ${FTDI_WIN_ARCH} lib not found in the downloaded CDM package.")
    endif()
    file(COPY "${SOURCE_LIB}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/lib")
    file(COPY "${SOURCE_LIB}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/lib")
    get_filename_component(SOURCE_LIB_NAME "${SOURCE_LIB}" NAME)
    if(NOT SOURCE_LIB_NAME STREQUAL "ftd2xx.lib")
        file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/lib/${SOURCE_LIB_NAME}"   "${DEBUG_LIB}")
        file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/lib/${SOURCE_LIB_NAME}" "${RELEASE_LIB}")
    endif()
else()
    file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Debug/lib")
    file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Release/lib")
    file(GLOB SOURCE_LIB "${TEMP_DIR}/*/libftd2xx-static.a")
    if(NOT SOURCE_LIB)
        message(FATAL_ERROR
            "libftd2xx-static.a not found one directory deep in ${ARCHIVE_PATH}.")
    endif()
    file(COPY "${SOURCE_LIB}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Debug/lib")
    file(COPY "${SOURCE_LIB}" DESTINATION "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Release/lib")
    file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Debug/lib/libftd2xx-static.a"   "${DEBUG_LIB}")
    file(RENAME "${CMAKE_SOURCE_DIR}/../__Builds/${_QTAC_UNIXTARGET}/Release/lib/libftd2xx-static.a" "${RELEASE_LIB}")
endif()
file(REMOVE_RECURSE "${TEMP_DIR}")
