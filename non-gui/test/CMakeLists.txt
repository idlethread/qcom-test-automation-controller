cmake_minimum_required(VERSION 3.16)

# Allow standalone invocation (build_test/) or inclusion from root.
if(NOT TARGET qtac-core)
    project(qtac-tests LANGUAGES CXX)
    set(CMAKE_CXX_STANDARD 11)
    set(CMAKE_CXX_STANDARD_REQUIRED ON)
    add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../library ${CMAKE_CURRENT_BINARY_DIR}/library)
    enable_testing()
endif()

add_executable(test_bytearray test_bytearray.cpp)
target_include_directories(test_bytearray PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../library/include
)

add_executable(test_string test_string.cpp)
target_link_libraries(test_string PRIVATE qtac-core)

add_executable(test_containers test_containers.cpp)
target_link_libraries(test_containers PRIVATE qtac-core)

add_executable(test_stringutils test_stringutils.cpp)
target_link_libraries(test_stringutils PRIVATE qtac-core)

add_executable(test_signal test_signal.cpp)
target_link_libraries(test_signal PRIVATE qtac-core)

add_executable(test_platform_configs test_platform_configs.cpp)
target_link_libraries(test_platform_configs PRIVATE qtac-core)

add_executable(test_coders_commands test_coders_commands.cpp)
target_link_libraries(test_coders_commands PRIVATE qtac-core)

add_executable(test_hardware_ftdi test_hardware_ftdi.cpp)
target_link_libraries(test_hardware_ftdi PRIVATE qtac-core)

add_executable(test_hardware_psoc test_hardware_psoc.cpp)
target_link_libraries(test_hardware_psoc PRIVATE qtac-core)

add_executable(test_tacdev_api test_tacdev_api.cpp)
target_include_directories(test_tacdev_api PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../tacdev
)
target_link_libraries(test_tacdev_api PRIVATE TACDev)

# -----------------------------------------------------------------------
# CTest registration
#
# The executables above were never registered, so `ctest` reported "No tests
# were found" and CI instead hand-listed seven of them in a shell step -- a
# list that silently goes stale when a test is added here.
#
# The three hardware tests assert that a board is attached and fail on a bare
# machine, so they carry the "hardware" label. CI runs:
#
#   ctest --test-dir <build> --output-on-failure --label-exclude hardware
#
# and a developer with a board attached can run everything with plain `ctest`.
# -----------------------------------------------------------------------
foreach(_t
    test_bytearray
    test_string
    test_containers
    test_stringutils
    test_signal
    test_platform_configs
    test_coders_commands
)
    add_test(NAME ${_t} COMMAND ${_t})
endforeach()

foreach(_t
    test_hardware_ftdi
    test_hardware_psoc
    test_tacdev_api
)
    add_test(NAME ${_t} COMMAND ${_t})
    set_tests_properties(${_t} PROPERTIES LABELS hardware)
endforeach()
