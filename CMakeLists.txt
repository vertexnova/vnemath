#==============================================================================
# Copyright (c) 2024 Ajeet Singh Yadav. All rights reserved.
# Licensed under the Apache License, Version 2.0 (the "License")
#
# Author:    Ajeet Singh Yadav
# Created:   January 2025
#
# Autodoc:   yes
#==============================================================================

# Minimum required CMake version
cmake_minimum_required(VERSION 3.16)

# Project declaration
project(vnemath VERSION 1.0.0 LANGUAGES CXX)

# Set the C++ standard
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED True)
set(CMAKE_CXX_EXTENSIONS False)

# Threading library only where we link Threads::Threads (Unix, Android); avoid hard dependency on Windows/Emscripten
if(NOT WIN32 AND NOT EMSCRIPTEN)
    find_package(Threads REQUIRED)
endif()

#==============================================================================
# Add custom CMake modules path
#==============================================================================
# VneCMake shared modules (submodule)
list(APPEND CMAKE_MODULE_PATH "${PROJECT_SOURCE_DIR}/cmake/vnecmake/modules")
# Project-specific modules
list(APPEND CMAKE_MODULE_PATH "${PROJECT_SOURCE_DIR}/cmake")

#==============================================================================
# Project Setup
#==============================================================================
include(ProjectSetup)

#==============================================================================
# Platform Detection
#==============================================================================

# Allow manual override of target platform first
if(DEFINED VNE_TARGET_PLATFORM)
    message(STATUS "Using manually specified target platform: ${VNE_TARGET_PLATFORM}")
else()
    # Detect the platform and set platform-specific macros
    if(EMSCRIPTEN)
        set(VNE_TARGET_PLATFORM "Web")
    elseif(WIN32)
        set(VNE_TARGET_PLATFORM "Windows")
    elseif(APPLE)
        if(VISIONOS OR ${CMAKE_SYSTEM_NAME} STREQUAL "visionOS")
            set(VNE_TARGET_PLATFORM "visionOS")
        elseif(IOS OR ${CMAKE_SYSTEM_NAME} STREQUAL "iOS")
            set(VNE_TARGET_PLATFORM "iOS")
        else()
            set(VNE_TARGET_PLATFORM "macOS")
        endif()
    elseif(UNIX)
        if(${CMAKE_SYSTEM_NAME} STREQUAL "Linux")
            set(VNE_TARGET_PLATFORM "Linux")
        elseif(${CMAKE_SYSTEM_NAME} STREQUAL "Android")
            set(VNE_TARGET_PLATFORM "Android")
        else()
            message(FATAL_ERROR "Unsupported UNIX platform: ${CMAKE_SYSTEM_NAME}")
        endif()
    else()
        message(FATAL_ERROR "Unsupported platform")
    endif()
endif()

# Output the detected platform
message(STATUS "Detected platform: ${VNE_TARGET_PLATFORM}")

#==============================================================================
# Platform-specific compile definitions
#==============================================================================

if(VNE_TARGET_PLATFORM STREQUAL "macOS")
    add_compile_definitions(VNE_PLATFORM_MACOS)
    message(STATUS "Defined VNE_PLATFORM_MACOS")
elseif(VNE_TARGET_PLATFORM STREQUAL "iOS")
    add_compile_definitions(VNE_PLATFORM_IOS)
    message(STATUS "Defined VNE_PLATFORM_IOS")
elseif(VNE_TARGET_PLATFORM STREQUAL "visionOS")
    add_compile_definitions(VNE_PLATFORM_VISIONOS)
    message(STATUS "Defined VNE_PLATFORM_VISIONOS")
elseif(VNE_TARGET_PLATFORM STREQUAL "Windows")
    add_compile_definitions(VNE_PLATFORM_WIN)
    message(STATUS "Defined VNE_PLATFORM_WIN")
elseif(VNE_TARGET_PLATFORM STREQUAL "Linux")
    add_compile_definitions(VNE_PLATFORM_LINUX)
    message(STATUS "Defined VNE_PLATFORM_LINUX")
elseif(VNE_TARGET_PLATFORM STREQUAL "Android")
    add_compile_definitions(VNE_PLATFORM_ANDROID)
    message(STATUS "Defined VNE_PLATFORM_ANDROID")
elseif(VNE_TARGET_PLATFORM STREQUAL "Web")
    add_compile_definitions(VNE_PLATFORM_WEB)
    message(STATUS "Defined VNE_PLATFORM_WEB")
endif()

#==============================================================================
# Library type  -  static or shared (one per build directory)
#==============================================================================
# Parent projects should align: set(VNE_MATH_LIB_TYPE "${PARENT_LIB_TYPE}" CACHE STRING "" FORCE)
# before add_subdirectory(vnemath). Embedded VneLogging uses the same kind (see vne_use_dep below).

set(VNE_MATH_LIB_TYPE "shared" CACHE STRING "VneMath library type: static or shared (one per build)")
set_property(CACHE VNE_MATH_LIB_TYPE PROPERTY STRINGS static shared)
if(NOT VNE_MATH_LIB_TYPE STREQUAL "static" AND NOT VNE_MATH_LIB_TYPE STREQUAL "shared")
    message(FATAL_ERROR "VNE_MATH_LIB_TYPE must be 'static' or 'shared'. Got: ${VNE_MATH_LIB_TYPE}")
endif()

# Web builds are always static. Since Emscripten 6.0, -shared makes real side modules (.so) that only a
# MAIN_MODULE program can load, and linking them fails when emcc cannot find their dependencies
# (libvnelogging.so). Before 6.0 the Emscripten toolchain built SHARED targets as static archives anyway.
if(EMSCRIPTEN AND VNE_MATH_LIB_TYPE STREQUAL "shared")
    message(STATUS "VneMath: Emscripten builds static libraries; using VNE_MATH_LIB_TYPE=static")
    set(VNE_MATH_LIB_TYPE "static" CACHE STRING "VneMath library type: static or shared (one per build)" FORCE)
    # Also the normal variable: with policy CMP0126 NEW a parent's set(VNE_MATH_LIB_TYPE shared) would hide the cache.
    set(VNE_MATH_LIB_TYPE "static")
endif()

if(VNE_MATH_LIB_TYPE STREQUAL "shared")
    set(CMAKE_POSITION_INDEPENDENT_CODE ON)
    set(_VNE_MATH_LIB_KIND SHARED)
else()
    set(_VNE_MATH_LIB_KIND STATIC)
endif()

message(STATUS "VneMath: VNE_MATH_LIB_TYPE=${VNE_MATH_LIB_TYPE}")

# Export compile_commands.json for clang-tidy / IDE (matches vneevents).
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

function(vnemath_apply_shared_export target_name)
    get_target_property(_vnm_kind "${target_name}" TYPE)
    if(NOT _vnm_kind STREQUAL "SHARED_LIBRARY")
        return()
    endif()
    target_compile_definitions(${target_name}
        PRIVATE VNE_MATH_BUILDING_DLL
        INTERFACE VNE_MATH_DLL
    )
    if(MSVC)
        target_compile_options(${target_name} PRIVATE /wd4251 /wd4275)
    else()
        set_target_properties(${target_name} PROPERTIES
            CXX_VISIBILITY_PRESET hidden
            VISIBILITY_INLINES_HIDDEN ON
        )
    endif()
endfunction()

#==============================================================================
# Build Options
#==============================================================================
# Build presets: DEV (local repo) and CI (pipelines). Default DEV when top-level project.
# Use CMake's built-in top-level detection; fallback for CMake < 3.21.
if(DEFINED PROJECT_IS_TOP_LEVEL AND PROJECT_IS_TOP_LEVEL)
    set(VNE_MATH_DEV_DEFAULT ON)
elseif(NOT DEFINED PROJECT_IS_TOP_LEVEL AND CMAKE_SOURCE_DIR STREQUAL PROJECT_SOURCE_DIR)
    set(VNE_MATH_DEV_DEFAULT ON)
else()
    set(VNE_MATH_DEV_DEFAULT OFF)
endif()
option(VNE_MATH_DEV "Dev build: enable examples and tests (local development)" ${VNE_MATH_DEV_DEFAULT})
option(VNE_MATH_CI "CI build: enable tests, disable examples (e.g. -DVNE_MATH_CI=ON in pipelines)" OFF)

# Ensure CI preset takes precedence over DEV when both are specified.
if(VNE_MATH_CI)
    set(VNE_MATH_DEV OFF CACHE BOOL "Dev build: enable examples and tests (local development)" FORCE)
endif()

# CMake Options and Presets:
# | Option / Preset   | Default        | Description                                                      |
# |-------------------|----------------|------------------------------------------------------------------|
# | VNE_MATH_DEV      | ON (top-level) | Dev preset: BUILD_TESTS=ON, BUILD_EXAMPLES=ON                     |
# | VNE_MATH_CI       | OFF            | CI preset: BUILD_TESTS=ON, BUILD_EXAMPLES=OFF                     |
# | BUILD_TESTS       | ON             | Build the test suite                                              |
# | VNE_MATH_TESTS    | ON             | Build vnemath test suite (can be set to OFF by parent projects)   |
# | BUILD_EXAMPLES    | OFF            | Build example programs                                            |
# | ENABLE_COVERAGE   | OFF            | Enable code coverage reporting                                    |
# | VNE_MATH_LIB_TYPE | shared         | Library artifact: static or shared (always static on Emscripten)  |
option(BUILD_TESTS "Build the test suite" ON)
option(VNE_MATH_TESTS "Build vnemath test suite (turn OFF when used as submodule with only parent tests)" ON)
option(BUILD_EXAMPLES "Build example programs" OFF)
option(ENABLE_COVERAGE "Enable code coverage reporting" OFF)

# Skip install() when embedded as a subproject (parent/superbuild owns packaging), same idea as VNEVENTS_SKIP_INSTALL.
option(VNE_MATH_SKIP_INSTALL
    "Skip VneMath install() when this project is used as a subproject; parent handles install."
    OFF)

# For a parent that links vnemath into its own library: no vnemath library or find module, but the public headers.
option(VNE_MATH_INSTALL_HEADERS
    "Install the public headers (vnemath, vnecommon, GLM) even when VNE_MATH_SKIP_INSTALL is ON"
    OFF)

# Apply CI or DEV preset (CI takes precedence; DEV is ignored when CI is active)
if(VNE_MATH_CI)
    set(BUILD_TESTS ON CACHE BOOL "Build the test suite" FORCE)
    set(VNE_MATH_TESTS ON CACHE BOOL "Build vnemath test suite (turn OFF when used as submodule with only parent tests)" FORCE)
    set(BUILD_EXAMPLES OFF CACHE BOOL "Build example programs" FORCE)
    set(VNE_MATH_DEV OFF CACHE BOOL "Disable DEV preset when CI preset is active" FORCE)
    message(STATUS "VneMath: CI build -> BUILD_TESTS=ON, VNE_MATH_TESTS=ON, BUILD_EXAMPLES=OFF")
elseif(VNE_MATH_DEV)
    set(BUILD_TESTS ON CACHE BOOL "Build the test suite" FORCE)
    set(VNE_MATH_TESTS ON CACHE BOOL "Build vnemath test suite (turn OFF when used as submodule with only parent tests)" FORCE)
    set(BUILD_EXAMPLES ON CACHE BOOL "Build example programs" FORCE)
    message(STATUS "VneMath: DEV build -> BUILD_TESTS=ON, VNE_MATH_TESTS=ON, BUILD_EXAMPLES=ON")
endif()

# Enable cache system
option(ENABLE_CACHE "Enable compiler cache if available" OFF)
include(CCache)

# Enable static code analysis tools options
option(ENABLE_CPPCHECK "Enable static analysis with cppcheck" OFF)
include(CppCheck)
option(ENABLE_CLANG_TIDY "Enable static analysis with clang-tidy" OFF)
include(ClangTidy)

#==============================================================================
# Coverage Support
#==============================================================================

if(ENABLE_COVERAGE)
    include(FindCoverage)
endif()

#==============================================================================
# Documentation Support
#==============================================================================
# Use a vnemath-specific target so ENABLE_DOXYGEN does not clash with
# vnelogging's doc_doxygen when both are enabled in the same build.
option(ENABLE_DOXYGEN "Enable vnemath Doxygen documentation build (target: vnemath_doc)" OFF)
if(ENABLE_DOXYGEN)
    find_package(Doxygen REQUIRED COMPONENTS dot OPTIONAL_COMPONENTS mscgen dia)
    set(PLANT_UML_PATH "")
    if(DEFINED DOXYGEN_DOT_EXECUTABLE)
        set(DOXYGEN_DOT_PATH "${DOXYGEN_DOT_EXECUTABLE}")
    else()
        set(DOXYGEN_DOT_PATH "")
    endif()
    set(_VNEMATH_DOXY_IN "${PROJECT_SOURCE_DIR}/docs/doxyfile.in")
    set(_VNEMATH_DOXY_OUT "${CMAKE_BINARY_DIR}/vnemath-doxyfile")
    configure_file("${_VNEMATH_DOXY_IN}" "${_VNEMATH_DOXY_OUT}" @ONLY)
    add_custom_target(vnemath_doc
        COMMAND ${CMAKE_COMMAND} -E make_directory "${CMAKE_BINARY_DIR}/vnemath_doxygen"
        COMMAND ${DOXYGEN_EXECUTABLE} "${_VNEMATH_DOXY_OUT}"
        WORKING_DIRECTORY ${CMAKE_BINARY_DIR}
        COMMENT "Generating vnemath API documentation (Doxygen)"
        VERBATIM)
    message(STATUS "VneMath: ENABLE_DOXYGEN=ON -> build with: cmake --build . --target vnemath_doc")
endif()

#==============================================================================
# Compiler Warnings
#==============================================================================

add_library(MathWarnings INTERFACE)
include(ProjectWarnings)
set_project_warnings(MathWarnings)
add_library(vne::math::Warnings ALIAS MathWarnings)

#==============================================================================
# Build Settings Interface Library
#==============================================================================

add_library(MathBuildSettings INTERFACE)
add_library(vne::math::BuildSettings ALIAS MathBuildSettings)

# Set compile definitions for the interface library based on the build type
if(CMAKE_BUILD_TYPE MATCHES Debug)
    target_compile_definitions(MathBuildSettings INTERFACE VNE_BUILD_TYPE_DEBUG VNE_DEVELOPER_BUILD)
elseif(CMAKE_BUILD_TYPE MATCHES Release)
    target_compile_definitions(MathBuildSettings INTERFACE VNE_BUILD_TYPE_RELEASE)
elseif(CMAKE_BUILD_TYPE MATCHES RelWithDebInfo)
    target_compile_definitions(MathBuildSettings INTERFACE VNE_BUILD_TYPE_RELWITHDEBINFO)
elseif(CMAKE_BUILD_TYPE MATCHES MinSizeRel)
    target_compile_definitions(MathBuildSettings INTERFACE VNE_BUILD_TYPE_MINSIZEREL)
endif()

# Define platform-specific compile definitions
if(${VNE_TARGET_PLATFORM} STREQUAL "Windows")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_WIN)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "Linux")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_LINUX)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "macOS")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_MACOS)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "iOS")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_IOS)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "visionOS")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_VISIONOS)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "Android")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_ANDROID)
elseif(${VNE_TARGET_PLATFORM} STREQUAL "Web")
    target_compile_definitions(MathBuildSettings INTERFACE VNE_PLATFORM_WEB)
endif()

#==============================================================================
# Include Directories
#==============================================================================

set(VNE_INCLUDE_DIR ${PROJECT_SOURCE_DIR}/include)
set(VNE_SRC_DIR ${PROJECT_SOURCE_DIR}/src)
set(VNE_BUILD_DIR ${CMAKE_BINARY_DIR})
set(VNE_DEPS_DIR ${PROJECT_SOURCE_DIR}/deps)

#==============================================================================
# Configure config.h
#==============================================================================

configure_file(configs/config.h.in ${CMAKE_BINARY_DIR}/config.h)
include_directories("${CMAKE_BINARY_DIR}")

#==============================================================================
# External Dependencies (deps/external/) - third-party libraries
#==============================================================================
set(VNE_DEPS_EXTERNAL_DIR ${VNE_DEPS_DIR}/external)

# _VNE_MATH_GLM_ROOT is the GLM source tree whose headers are installed with vnemath; empty for a system GLM,
# which FindVneMath.cmake looks up with find_package(glm) instead.
set(_VNE_MATH_GLM_ROOT "")
function(_vnemath_configure_glm_dep)
    if(EXISTS "${VNE_DEPS_EXTERNAL_DIR}/glm/CMakeLists.txt")
        message(STATUS "Using GLM from deps/external/glm (v1.0.1)")
        add_subdirectory(${VNE_DEPS_EXTERNAL_DIR}/glm ${CMAKE_BINARY_DIR}/deps/external/glm)
        set(_VNE_MATH_GLM_ROOT "${VNE_DEPS_EXTERNAL_DIR}/glm" PARENT_SCOPE)
    else()
        find_package(glm QUIET)
        if(NOT glm_FOUND)
            message(STATUS "GLM not found, using FetchContent")
            include(FetchContent)
            FetchContent_Declare(
                glm
                GIT_REPOSITORY https://github.com/g-truc/glm.git
                GIT_TAG 1.0.1
            )
            FetchContent_MakeAvailable(glm)
            set(_VNE_MATH_GLM_ROOT "${glm_SOURCE_DIR}" PARENT_SCOPE)
        else()
            message(STATUS "Using system GLM")
        endif()
    endif()
endfunction()

_vnemath_configure_glm_dep()

#==============================================================================
# Internal Libraries (deps/internal/) - use if already in build, else add
#==============================================================================
set(VNE_DEPS_INTERNAL_DIR ${VNE_DEPS_DIR}/internal)
include(VneUseDep)

function(_vnemath_configure_vnecommon_dep)
    set(_vnemath_vnecommon_examples_saved "${BUILD_EXAMPLES}")
    vne_use_dep(TARGET vne::common
        SUBDIR "${VNE_DEPS_INTERNAL_DIR}/vnecommon"
        BINARY_DIR "${CMAKE_BINARY_DIR}/deps/internal/vnecommon"
        CACHE_VARS BUILD_EXAMPLES OFF VNE_COMMON_SKIP_INSTALL ON)
    set(BUILD_EXAMPLES "${_vnemath_vnecommon_examples_saved}" CACHE BOOL "" FORCE)
    set(BUILD_EXAMPLES "${_vnemath_vnecommon_examples_saved}")
endfunction()

function(_vnemath_configure_vnelogging_dep)
    set(_vnemath_build_tests_saved "${BUILD_TESTS}")
    set(_vnemath_build_examples_saved "${BUILD_EXAMPLES}")
    vne_use_dep(TARGET vne::logging
        SUBDIR "${VNE_DEPS_INTERNAL_DIR}/vnelogging"
        BINARY_DIR "${CMAKE_BINARY_DIR}/deps/internal/vnelogging"
        CACHE_VARS BUILD_TESTS OFF BUILD_EXAMPLES OFF VNE_LOGGING_LIB_TYPE "${VNE_MATH_LIB_TYPE}" VNE_LOGGING_SKIP_INSTALL ON)
    # Restore BUILD_TESTS in both cache and normal variable
    set(BUILD_TESTS "${_vnemath_build_tests_saved}" CACHE BOOL "" FORCE)
    set(BUILD_TESTS "${_vnemath_build_tests_saved}")
    # Restore BUILD_EXAMPLES in both cache and normal variable
    set(BUILD_EXAMPLES "${_vnemath_build_examples_saved}" CACHE BOOL "" FORCE)
    set(BUILD_EXAMPLES "${_vnemath_build_examples_saved}")
endfunction()

_vnemath_configure_vnecommon_dep()
_vnemath_configure_vnelogging_dep()

#==============================================================================
# Add Library
#==============================================================================

add_subdirectory(src)

#==============================================================================
# Tests (only when BUILD_TESTS and VNE_MATH_TESTS; parent can set VNE_MATH_TESTS=OFF)
#==============================================================================

if(BUILD_TESTS AND VNE_MATH_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()

#==============================================================================
# Examples
#==============================================================================

if(BUILD_EXAMPLES)
    add_subdirectory(examples)
endif()

#==============================================================================
# Installation
#==============================================================================

# iOS install prefix: only when this project owns install() (not VNE_MATH_SKIP_INSTALL).
# Single place of truth  -  avoids duplicating vnelogging/vneevents-style logic at project() scope.
function(_vnemath_apply_ios_install_prefix_if_owned_install)
    if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS")
        return()
    endif()
    if(DEFINED ENV{CI} AND DEFINED ENV{GITHUB_WORKSPACE})
        file(TO_CMAKE_PATH "$ENV{GITHUB_WORKSPACE}" _vnm_github_ws)
        set(_vnm_ios_ci_prefix "${_vnm_github_ws}/install")
        if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT
                OR CMAKE_INSTALL_PREFIX STREQUAL "${CMAKE_BINARY_DIR}/install")
            set(CMAKE_INSTALL_PREFIX "${_vnm_ios_ci_prefix}"
                CACHE PATH "Install prefix for iOS on CI (workspace/install)" FORCE)
        endif()
    elseif(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
        set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/install"
            CACHE PATH "Install prefix for iOS builds (override with -DCMAKE_INSTALL_PREFIX)" FORCE)
    endif()
endfunction()

if(NOT VNE_MATH_SKIP_INSTALL OR VNE_MATH_INSTALL_HEADERS)
    include(GNUInstallDirs)
    if(NOT CMAKE_INSTALL_INCLUDEDIR)
        set(CMAKE_INSTALL_INCLUDEDIR "include")
    endif()

    # Install public headers from include/
    install(DIRECTORY include/vertexnova/
        DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/vertexnova
        FILES_MATCHING PATTERN "*.h"
    )

    # Install internal headers from src/ (needed for implementation)
    install(DIRECTORY src/vertexnova/
        DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/vertexnova
        FILES_MATCHING PATTERN "*.h"
    )

    # Bundled header-only vnecommon (VNE_COMMON_SKIP_INSTALL when embedded above).
    if(EXISTS "${VNE_DEPS_INTERNAL_DIR}/vnecommon/include/vertexnova/common")
        install(DIRECTORY "${VNE_DEPS_INTERNAL_DIR}/vnecommon/include/vertexnova/common"
            DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/vertexnova
            FILES_MATCHING PATTERN "*.h"
        )
    endif()

    # vnemath's public headers include GLM, so its headers and licence ship with them.
    if(_VNE_MATH_GLM_ROOT)
        install(DIRECTORY "${_VNE_MATH_GLM_ROOT}/glm"
            DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
            FILES_MATCHING PATTERN "*.hpp" PATTERN "*.inl" PATTERN "*.h"
        )
        install(FILES "${_VNE_MATH_GLM_ROOT}/copying.txt"
            DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/glm
        )
    endif()
endif()

if(NOT VNE_MATH_SKIP_INSTALL)
    _vnemath_apply_ios_install_prefix_if_owned_install()

    # Install the library
    install(TARGETS vnemath
        LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
        ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        FRAMEWORK DESTINATION ${CMAKE_INSTALL_LIBDIR}
        INCLUDES DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
    )

    # Install config.h
    install(FILES ${CMAKE_BINARY_DIR}/config.h
        DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/vertexnova/math
    )

    # Install CMake module
    get_target_property(_VNE_MATH_LIBRARY_TYPE vnemath TYPE)
    configure_file(cmake/FindVneMath.cmake "${CMAKE_CURRENT_BINARY_DIR}/FindVneMath.cmake" @ONLY)
    install(FILES "${CMAKE_CURRENT_BINARY_DIR}/FindVneMath.cmake"
        DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/VneMath
    )

    if(EXISTS "${PROJECT_SOURCE_DIR}/LICENSE")
        install(FILES "${PROJECT_SOURCE_DIR}/LICENSE" DESTINATION .)
    endif()
    if(EXISTS "${PROJECT_SOURCE_DIR}/CHANGELOG.md")
        install(FILES "${PROJECT_SOURCE_DIR}/CHANGELOG.md" DESTINATION .)
    endif()
endif()
