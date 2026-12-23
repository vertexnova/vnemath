#==============================================================================
# Copyright (c) 2026 Ajeet Singh Yadav. All rights reserved.
# Licensed under the Apache License, Version 2.0 (the "License")
#
# Author:    Ajeet Singh Yadav
# Created:   December 2026
#
# Autodoc:   yes
#==============================================================================

# Clean-tree smoke test: only an installed VneMath prefix + this directory (no VneMath source tree).
#   cmake -S ci/package_consumer -B <dir> -DCMAKE_PREFIX_PATH=<install-prefix>

cmake_minimum_required(VERSION 3.16)
project(vnemath_package_consumer LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

foreach(_prefix IN LISTS CMAKE_PREFIX_PATH)
    # CMAKE_INSTALL_LIBDIR of the install: lib, lib64 or lib/<arch>.
    foreach(_libdir IN ITEMS lib lib64 "lib/${CMAKE_LIBRARY_ARCHITECTURE}")
        list(APPEND CMAKE_MODULE_PATH "${_prefix}/${_libdir}/cmake/VneMath")
    endforeach()
endforeach()
find_package(VneMath REQUIRED)

add_executable(vnemath_consumer main.cpp)
target_link_libraries(vnemath_consumer PRIVATE vne::math)

enable_testing()
add_test(NAME vnemath_consumer COMMAND vnemath_consumer)
