#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform sampler2D uBase;
uniform sampler2D uNear;
uniform sampler2D uFar;
uniform sampler2D uFogPack;

#define MEADOW_RIDGES
#include "meadow_scene.glsl"

out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 mirrored = vec2(p.x, 2.0 * uLake.x - 3.0 - p.y);
  vec2 stride = vec2(1.35, 0.6);
  vec4 sum = vec4(0.0);
  float total = 0.0;
  for (int i = -3; i <= 3; i++) {
    for (int j = -2; j <= 2; j++) {
      vec2 at = vec2(float(i), float(j));
      float w = exp(-0.28125 * dot(at, at));
      sum += bareMountains(mirrored + at * stride) * w;
      total += w;
    }
  }
  fragColor = sum / total;
}
