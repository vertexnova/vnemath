#==============================================================================
# Copyright (c) 2024 Ajeet Singh Yadav. All rights reserved.
# Licensed under the Apache License, Version 2.0 (the "License")
#
# Author:    Ajeet Singh Yadav
# Created:   January 2025
#
# Autodoc:   yes
#==============================================================================

# FindVneMath.cmake
# This module finds VneMath library

include(FindPackageHandleStandardArgs)

# Find include directory
find_path(VneMath_INCLUDE_DIR
    NAMES vertexnova/math/math.h
    PATHS
        ${CMAKE_INSTALL_PREFIX}/include
        /usr/local/include
        /usr/include
)

# Find library. This module is installed in <libdir>/cmake/VneMath, so the hint also covers lib64 and lib/<arch>.
find_library(VneMath_LIBRARY
    NAMES vnemath
    HINTS
        ${CMAKE_CURRENT_LIST_DIR}/../..
    PATHS
        ${CMAKE_INSTALL_PREFIX}/lib
        /usr/local/lib
        /usr/lib
)

# GLM headers are installed with vnemath, unless vnemath was built against a system GLM.
# Resolved before the result is reported, so the caller's QUIET and REQUIRED apply to a missing GLM.
set(VneMath_GLM "")
if(VneMath_INCLUDE_DIR)
    if(EXISTS "${VneMath_INCLUDE_DIR}/glm/glm.hpp")
        set(VneMath_GLM "${VneMath_INCLUDE_DIR}")
    else()
        find_package(glm QUIET)
        if(TARGET glm::glm)
            set(VneMath_GLM glm::glm)
        endif()
    endif()
endif()

# Handle standard arguments
find_package_handle_standard_args(VneMath
    REQUIRED_VARS VneMath_LIBRARY VneMath_INCLUDE_DIR VneMath_GLM
)

if(VneMath_FOUND AND NOT TARGET vne::math)
    # UNKNOWN: the installed library may be static or shared; CMake checks the file.
    add_library(vne::math UNKNOWN IMPORTED)
    set_target_properties(vne::math PROPERTIES
        IMPORTED_LOCATION "${VneMath_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${VneMath_INCLUDE_DIR}"
        # Same definitions as the vnemath target: its headers need them.
        INTERFACE_COMPILE_DEFINITIONS "GLM_ENABLE_EXPERIMENTAL;GLM_FORCE_DEPTH_ZERO_TO_ONE"
    )
    # Filled in at install time. A shared library's consumers need VNE_MATH_DLL (dllimport on Windows).
    if("@_VNE_MATH_LIBRARY_TYPE@" STREQUAL "SHARED_LIBRARY")
        set_property(TARGET vne::math APPEND PROPERTY INTERFACE_COMPILE_DEFINITIONS VNE_MATH_DLL)
    endif()
    if(VneMath_GLM STREQUAL "glm::glm")
        set_target_properties(vne::math PROPERTIES INTERFACE_LINK_LIBRARIES glm::glm)
    endif()
endif()

mark_as_advanced(VneMath_INCLUDE_DIR VneMath_LIBRARY)
