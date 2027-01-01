#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform sampler2D uFar;
uniform sampler2D uGround;

#include "meadow_scene.glsl"

out vec4 fragColor;

vec4 fallBody(vec2 p) {
  vec2 reach = vec2(uFrame.x * 0.25) / uGroundRect.zw;
  vec2 uv = unitIn(p, uGroundRect);
  vec4 pack = (texture(uGround, uv + vec2(-reach.x, -reach.y)) +
      texture(uGround, uv + vec2(reach.x, -reach.y)) +
      texture(uGround, uv + vec2(-reach.x, reach.y)) +
      texture(uGround, uv + vec2(reach.x, reach.y))) * 0.25;
  vec4 sheet = vec4(uLk1.rgb, 1.0) * pack.r;
  vec4 gloss = vec4(uLk2.rgb, 1.0) * pack.g;
  return min(sheet + gloss, vec4(1.0));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  fragColor = light(fallBody(p), p);
}
