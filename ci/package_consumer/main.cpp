/* ---------------------------------------------------------------------
 * Copyright (c) 2026 Ajeet Singh Yadav. All rights reserved.
 * Licensed under the Apache License, Version 2.0 (the "License")
 *
 * Author:    Ajeet Singh Yadav
 * Created:   December 2026
 *
 * Autodoc:   yes
 * ---------------------------------------------------------------------- */

/**
 * @file main.cpp
 * @brief find_package(VneMath) smoke test: header-only math, compiled geometry code and GLM conversion.
 */

#include <vertexnova/math/geometry/geometry.h>
#include <vertexnova/math/math.h>

#include <glm/glm.hpp>

#include <cmath>
#include <iostream>

#ifndef GLM_FORCE_DEPTH_ZERO_TO_ONE
#error "vne::math must export GLM_FORCE_DEPTH_ZERO_TO_ONE to its consumers"
#endif

int main() {
    using namespace vne::math;

    // GLM headers and definitions reach the consumer through vne::math.
    const Mat4f translation = Mat4f::translate(Vec3f(1.0f, 2.0f, 3.0f));
    const glm::mat4 glm_translation = translation;
    const bool glm_ok = glm_translation[3][1] == 2.0f;

    // Depth range [0, 1]: a point on the near plane maps to 0.
    const Mat4f projection = Mat4f::perspective(1.0f, 1.0f, 0.5f, 100.0f, GraphicsApi::eVulkan);
    const Vec4f near_point = projection * Vec4f(0.0f, 0.0f, -0.5f, 1.0f);
    const bool depth_ok = std::abs(near_point.z()) < 1e-5f;

    // Compiled code: links against the vnemath library.
    const Ray ray(Vec3f(0.0f, 0.0f, 5.0f), Vec3f(0.0f, 0.0f, -1.0f));
    const Vec3f hit = ray.getPoint(5.0f);
    const bool library_ok = hit.length() < 1e-5f;

    std::cout << "glm " << glm_ok << ", depth " << depth_ok << ", library " << library_ok << "\n";
    return (glm_ok && depth_ok && library_ok) ? 0 : 1;
}
