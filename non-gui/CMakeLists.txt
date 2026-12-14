# Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
#
# Entry point for the Qt-free non-gui/ subtree.
# Build from repo root:
#
#   cmake -S non-gui -B build/non-gui
#   cmake --build build/non-gui
#
# No Qt dependency required.

cmake_minimum_required(VERSION 3.22)
project(QTAC-NoGui VERSION 1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 11)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_INCLUDE_CURRENT_DIR ON)

# Name of the non-Windows __Builds/ subdirectory; Windows uses the
# architecture instead. Keep in step with QTAC_UNIXTARGET in
# library/cmake/QtacCommon.cmake.
if(APPLE)
    set(_QTAC_UNIXTARGET "macOS")
else()
    set(_QTAC_UNIXTARGET "Linux")
endif()

# ---------------------------------------------------------------------------
# FTDI D2XX bootstrap — mirrors third-party/CMakeLists.txt logic so the
# source/ subtree can be built standalone without the root project.
# ---------------------------------------------------------------------------
if(WIN32)
    if(CMAKE_SYSTEM_PROCESSOR MATCHES "ARM64|aarch64" OR CMAKE_GENERATOR_PLATFORM STREQUAL "ARM64")
        set(FTDI_URL "https://web.archive.org/web/20250821211500/https://ftdichip.com/wp-content/uploads/2025/03/CDM-v2.12.36.20-for-ARM64-WHQL-Certified.zip")
        set(FTDI_ARCHIVE "CDM-v2.12.36.20-for-ARM64-WHQL-Certified.zip")
        set(FTDI_WIN_ARCH "ARM64")
        set(FTDI_ZIP_LIB_GLOB "ARM64/Release/FTD2XXstatic.lib")
        set(FTDI_ZIP_DLL_GLOB "ARM64/Release/FTD2XX.dll")
    else()
        set(FTDI_URL "https://web.archive.org/web/20250820134143/https://ftdichip.com/wp-content/uploads/2023/09/CDM-v2.12.36.4-WHQL-Certified.zip")
        set(FTDI_ARCHIVE "CDM-v2.12.36.4-WHQL-Certified.zip")
        set(FTDI_WIN_ARCH "x64")
        set(FTDI_ZIP_LIB_GLOB "amd64/ftd2xx.lib")
        set(FTDI_ZIP_DLL_GLOB "amd64/FTD2XX64.dll")
    endif()
    set(DEBUG_LIB   "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Debug/lib/ftd2xx.lib")
    set(RELEASE_LIB "${CMAKE_SOURCE_DIR}/../__Builds/${FTDI_WIN_ARCH}/Release/lib/ftd2xx.lib")
elseif(APPLE)
    # FTDI distributes the macOS D2XX driver inside a .dmg disk image rather
    # than as a tarball at a stable URL, so there is nothing CMake can fetch.
    # Find a library the user already installed instead, and let
    # -DFTD2XX_LIBRARY=<path> override the search outright.
    find_library(FTD2XX_LIBRARY
        NAMES ftd2xx libftd2xx.dylib libftd2xx.a libftd2xx-static.a
        HINTS
            "${CMAKE_SOURCE_DIR}/../__Builds/macOS/Release/lib"
            "${CMAKE_SOURCE_DIR}/../__Builds/macOS/Debug/lib"
            "${CMAKE_SOURCE_DIR}/../third-party"
            /opt/homebrew/lib
            /usr/local/lib
    )
    if(NOT FTD2XX_LIBRARY)
        message(FATAL_ERROR
            "No FTDI D2XX library found for macOS.\n"
            "FTDI ships it inside a .dmg disk image rather than as a tarball at "
            "a stable URL, so it cannot be fetched automatically. Download "
            "D2XX1.4.36.dmg (or newer) from ftdichip.com, then:\n"
            "  hdiutil attach -nobrowse -readonly D2XX1.4.36.dmg\n"
            "  cp /Volumes/dmg/release/build/libftd2xx.dylib "
            "${CMAKE_SOURCE_DIR}/../third-party/\n"
            "  hdiutil detach /Volumes/dmg\n"
            "Alternatively point cmake straight at an existing copy with "
            "-DFTD2XX_LIBRARY=/path/to/libftd2xx.dylib. Then re-run cmake.")
    endif()
    message(STATUS "FTDI: using ${FTD2XX_LIBRARY}")
    # Same library for both configurations — there is no debug D2XX build.
    set(DEBUG_LIB   "${FTD2XX_LIBRARY}")
    set(RELEASE_LIB "${FTD2XX_LIBRARY}")
else()
    set(FTDI_URL "https://web.archive.org/web/20250822044524/https://ftdichip.com/wp-content/uploads/2025/03/libftd2xx-linux-x86_64-1.4.33.tgz")
    set(FTDI_ARCHIVE "libftd2xx-linux-x86_64-1.4.33.tgz")
    set(DEBUG_LIB   "${CMAKE_SOURCE_DIR}/../__Builds/Linux/Debug/lib/libftd2xx.a")
    set(RELEASE_LIB "${CMAKE_SOURCE_DIR}/../__Builds/Linux/Release/lib/libftd2xx.a")
endif()

# Windows and Linux fetch and stage the D2XX archive; macOS resolved the
# library with find_library() above, because FTDI ships it only inside a .dmg.
if(NOT APPLE)
    include("${CMAKE_CURRENT_LIST_DIR}/cmake/FtdiBootstrap.cmake")
endif()

if(WIN32)
    add_library(ftd2xx_debug   STATIC IMPORTED GLOBAL)
    add_library(ftd2xx_release STATIC IMPORTED GLOBAL)
    set_target_properties(ftd2xx_debug   PROPERTIES IMPORTED_LOCATION "${DEBUG_LIB}")
    set_target_properties(ftd2xx_release PROPERTIES IMPORTED_LOCATION "${RELEASE_LIB}")
elseif(APPLE)
    # The .dmg ships libftd2xx.dylib, and a hand-supplied copy may be either a
    # dylib or a static archive, so declare the type UNKNOWN and let CMake work
    # it out from the file. There is no separate debug build to point at.
    add_library(ftd2xx UNKNOWN IMPORTED GLOBAL)
    set_target_properties(ftd2xx PROPERTIES IMPORTED_LOCATION "${RELEASE_LIB}")
else()
    add_library(ftd2xx STATIC IMPORTED GLOBAL)
    set_target_properties(ftd2xx PROPERTIES
        IMPORTED_LOCATION_DEBUG   "${DEBUG_LIB}"
        IMPORTED_LOCATION_RELEASE "${RELEASE_LIB}"
        IMPORTED_LOCATION         "${RELEASE_LIB}")
endif()

function(link_ftd2xx target_name)
    if(WIN32)
        target_link_libraries(${target_name} PRIVATE
            $<$<CONFIG:Debug>:ftd2xx_debug>
            $<$<CONFIG:Release>:ftd2xx_release>)
    elseif(APPLE)
        # dlopen/dlsym live in libSystem; there is no separate libdl.
        target_link_libraries(${target_name} PRIVATE ftd2xx pthread)
    else()
        target_link_libraries(${target_name} PRIVATE ftd2xx pthread dl)
    endif()
endfunction()

# ---------------------------------------------------------------------------
# hidapi — fetched here (mirrors third-party/CMakeLists.txt)
# ---------------------------------------------------------------------------
include(FetchContent)
set(HIDAPI_BUILD_HIDTEST OFF CACHE BOOL "" FORCE)
set(HIDAPI_BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS    OFF CACHE BOOL "Build dependencies as static libraries" FORCE)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(HIDAPI_WITH_HIDRAW ON  CACHE BOOL "" FORCE)
    set(HIDAPI_WITH_LIBUSB OFF CACHE BOOL "" FORCE)
endif()
FetchContent_Declare(
    hidapi
    GIT_REPOSITORY https://github.com/libusb/hidapi.git
    GIT_TAG        hidapi-0.15.0
    GIT_SHALLOW    TRUE
)
FetchContent_MakeAvailable(hidapi)

# ---------------------------------------------------------------------------
# Boost — download the full 1.78.0 headers-only tarball via FetchContent.
# We use the complete tarball rather than individual per-module repos because
# boost::json has an extensive transitive dependency tree within the
# superproject; fetching them individually requires resolving every
# subdependency manually. The tarball download is cached after the first run.
# BOOST_ALL_NO_LIB disables Windows auto-link pragmas for any precompiled lib.
# ---------------------------------------------------------------------------
cmake_policy(PUSH)
if(POLICY CMP0169)
    cmake_policy(SET CMP0169 OLD)
endif()
FetchContent_Declare(
    boost
    URL      https://archives.boost.io/release/1.78.0/source/boost_1_78_0.tar.gz
    URL_HASH SHA256=94ced8b72956591c4775ae2207a9763d3600b30d9d7446562c552f0a14a63be7
)
FetchContent_GetProperties(boost)
if(NOT boost_POPULATED)
    FetchContent_Populate(boost)
endif()
cmake_policy(POP)

add_library(boost_headers INTERFACE)
target_include_directories(boost_headers INTERFACE "${boost_SOURCE_DIR}")

# ---------------------------------------------------------------------------
# Output directories — must be set at this scope so all subdirectories
# (library, app, tacdev, test) inherit the same output paths.
# This mirrors the logic in library/cmake/QtacCommon.cmake (QTAC_WINTARGET).
# ---------------------------------------------------------------------------
if(WIN32)
    if(CMAKE_SIZEOF_VOID_P EQUAL 4)
        set(_QTAC_WINTARGET "Win32")
    elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "ARM64|aarch64" OR CMAKE_GENERATOR_PLATFORM STREQUAL "ARM64")
        set(_QTAC_WINTARGET "ARM64")
    else()
        set(_QTAC_WINTARGET "x64")
    endif()
    if(CMAKE_BUILD_TYPE STREQUAL "Debug")
        set(_QTAC_OUTDIR "${CMAKE_SOURCE_DIR}/__Builds/${_QTAC_WINTARGET}/Debug")
    else()
        set(_QTAC_OUTDIR "${CMAKE_SOURCE_DIR}/__Builds/${_QTAC_WINTARGET}/Release")
    endif()
else()
    if(CMAKE_BUILD_TYPE STREQUAL "Debug")
        set(_QTAC_OUTDIR "${CMAKE_SOURCE_DIR}/__Builds/${_QTAC_UNIXTARGET}/Debug")
    else()
        set(_QTAC_OUTDIR "${CMAKE_SOURCE_DIR}/__Builds/${_QTAC_UNIXTARGET}/Release")
    endif()
endif()
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${_QTAC_OUTDIR}/bin")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${_QTAC_OUTDIR}/lib")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${_QTAC_OUTDIR}/lib")

# ---------------------------------------------------------------------------
# Subtargets
# ---------------------------------------------------------------------------
add_subdirectory(library)
add_subdirectory(tacdev)
add_subdirectory(tools/taccl)
add_subdirectory(tools/update-device-list)
add_subdirectory(test)

if(WIN32)
    add_subdirectory(tools/ftdi-check)
endif()
