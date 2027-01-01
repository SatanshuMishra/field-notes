#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

const float kRaysInner = 120.0;
const float kRaysOuter = 547.2;
const float kRaysGlow = 294.0;
const float kVignetteClear = 0.62;

uniform vec4 uSun;
uniform vec4 uSunColour;
uniform vec4 uVignette;
uniform vec4 uVignetteShade;

out vec4 fragColor;

float conic(float degrees, float from, vec4 at, vec4 alpha) {
  float local = mod(degrees - from, at.w);
  return local <= at.y
      ? mix(alpha.x, alpha.y, (local - at.x) / (at.y - at.x))
      : local <= at.z
      ? mix(alpha.y, alpha.z, (local - at.y) / (at.z - at.y))
      : mix(alpha.z, alpha.w, (local - at.z) / (at.w - at.z));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 d = p - uSun.xy;
  float r = length(d);
  float mask = r <= kRaysInner ? r / kRaysInner : max(0.0, (kRaysOuter - r) / (kRaysOuter - kRaysInner));
  float turned = mod(degrees(atan(d.y, d.x)) + 90.0, 360.0);
  float wide = conic(turned, 3.0, vec4(0.0, 3.0, 6.5, 17.0), vec4(0.0, 0.16, 0.0, 0.0));
  float fine = conic(turned, 0.0, vec4(0.0, 4.0, 9.0, 23.0), vec4(0.0, 0.12, 0.0, 0.0));
  float beam = (1.0 - (1.0 - wide) * (1.0 - fine)) * mask * uSunColour.a;
  float glow = max(0.0, 1.0 - r / kRaysGlow) * mask * uSunColour.a * uSun.w;
  float a = (glow + beam * (1.0 - glow)) * uSun.z;
  float v = length((p - uVignette.xy) / uVignette.zw);
  float dim = uVignetteShade.a * clamp((v - kVignetteClear) / (1.0 - kVignetteClear), 0.0, 1.0);
  fragColor = vec4(mix(uSunColour.rgb, uVignetteShade.rgb, dim) * a, a);
}
