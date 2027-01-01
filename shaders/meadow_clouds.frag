#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

const float kVignetteClear = 0.62;

uniform vec4 uRect;
uniform vec4 uSource;
uniform vec4 uSheet;
uniform vec4 uTop;
uniform vec4 uBottom;
uniform vec4 uMountainRect;
uniform vec4 uVignette;
uniform vec4 uVignetteShade;
uniform vec4 uVignetteGap;

uniform sampler2D uClouds;
uniform sampler2D uBase;

out vec4 fragColor;

float within(vec2 q) {
  return step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 q = (p - uRect.xy) / uRect.zw;
  vec4 texel = texture(uClouds, (uSource.xy + q * uSource.zw) / uSheet.xy) * within(q);
  float mask = texel.a;
  float shade = mask > 0.0 ? texel.r / mask : 1.0;
  vec4 tint = mix(uTop, uBottom, clamp((p.y - uSheet.z) / (uSheet.w - uSheet.z), 0.0, 1.0));
  vec4 c = vec4(tint.rgb * tint.a * shade, tint.a) * mask;
  vec2 m = (p - uMountainRect.xy) / uMountainRect.zw;
  c *= 1.0 - texture(uBase, m).a * within(m);
  vec2 g = (p - uVignetteGap.xy) / max(uVignetteGap.zw, vec2(1e-6));
  float v = length((p - uVignette.xy) / uVignette.zw);
  float dim = uVignetteShade.a * clamp((v - kVignetteClear) / (1.0 - kVignetteClear), 0.0, 1.0) * (1.0 - within(g));
  fragColor = vec4(c.rgb * (1.0 - dim) + uVignetteShade.rgb * dim * c.a, c.a);
}
