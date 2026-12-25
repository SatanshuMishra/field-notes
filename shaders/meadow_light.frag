#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

const float kRaysInner = 120.0;
const float kRaysOuter = 547.2;
const float kRaysGlow = 294.0;

uniform vec4 uGlow;
uniform vec4 uColour;
uniform vec4 uStrength;
uniform vec4 uMountainRect;
uniform vec4 uLightInfo;
uniform vec4 uNight;
uniform vec4 uNightColour;
uniform vec4 uRays;
uniform vec4 uSunColour;
uniform vec4 uVignette;
uniform vec4 uVignetteShade;
uniform vec4 uVignetteGap;

uniform sampler2D uFar;

out vec4 fragColor;

float bitOf(float v, float k) {
  return mod(floor(v / k), 2.0);
}

float ditherAt() {
  float x = mod(floor(gl_FragCoord.x), 8.0);
  float y = mod(floor(gl_FragCoord.y), 8.0);
  float y0 = mod(bitOf(y, 1.0) + bitOf(x, 1.0), 2.0);
  float y1 = mod(bitOf(y, 2.0) + bitOf(x, 2.0), 2.0);
  float y2 = mod(bitOf(y, 4.0) + bitOf(x, 4.0), 2.0);
  float m = y0 * 32.0 + bitOf(x, 1.0) * 16.0 + y1 * 8.0 + bitOf(x, 2.0) * 4.0 +
      y2 * 2.0 + bitOf(x, 4.0);
  return (m * (2.0 / 128.0) - (63.0 / 128.0)) / 64.0;
}

vec4 dithered(vec4 src) {
  return vec4(clamp(src.rgb + vec3(ditherAt()), 0.0, 1.0), src.a);
}

vec4 shadeOver(vec4 c, vec3 colour, float alpha) {
  return vec4(c.rgb * (1.0 - alpha) + colour * alpha * c.a, c.a);
}

float conic(float degrees, float from, vec4 at, vec4 alpha) {
  float local = mod(degrees - from, at.w);
  if (local <= at.y) {
    return mix(alpha.x, alpha.y, (local - at.x) / (at.y - at.x));
  }
  if (local <= at.z) {
    return mix(alpha.y, alpha.z, (local - at.y) / (at.z - at.y));
  }
  return mix(alpha.z, alpha.w, (local - at.z) / (at.w - at.z));
}

float raysMask(float r) {
  return r <= kRaysInner ? r / kRaysInner : max(0.0, (kRaysOuter - r) / (kRaysOuter - kRaysInner));
}

vec4 light(vec4 c, vec2 p) {
  if (uStrength.z > 0.0) {
    if (uLightInfo.z > 0.0 && p.y >= uMountainRect.y) {
      float t = clamp(length((p - uNight.xy) / uNight.zw), 0.0, 1.0);
      float a = mix(uLightInfo.x, uLightInfo.y, t);
      vec2 q = (p - uMountainRect.xy) / uMountainRect.zw;
      if (q.x >= 0.0 && q.x <= 1.0 && q.y >= 0.0 && q.y <= 1.0) {
        a *= texture(uFar, q).b;
      }
      c = shadeOver(c, uNightColour.rgb, a);
    }
    if (uRays.z > 0.0) {
      vec2 d = p - uRays.xy;
      if (abs(d.x) <= kRaysOuter && abs(d.y) <= kRaysOuter) {
        float r = length(d);
        float degrees = mod(degrees(atan(d.y, d.x)) + 90.0, 360.0);
        float wide = conic(degrees, 3.0, vec4(0.0, 3.0, 6.5, 17.0), vec4(0.0, 0.16, 0.0, 0.0));
        float fine = conic(degrees, 0.0, vec4(0.0, 4.0, 9.0, 23.0), vec4(0.0, 0.12, 0.0, 0.0));
        float beam = (1.0 - (1.0 - wide) * (1.0 - fine)) * raysMask(r) * uSunColour.a;
        float glow = r < kRaysGlow ? (1.0 - r / kRaysGlow) * raysMask(r) * uSunColour.a * uRays.w : 0.0;
        float a = glow + beam * (1.0 - glow);
        c = shadeOver(c, uSunColour.rgb, a * uRays.z);
      }
    }
  }
  vec2 g = (p - uVignetteGap.xy) / max(uVignetteGap.zw, vec2(1e-6));
  if (g.x >= 0.0 && g.x <= 1.0 && g.y >= 0.0 && g.y <= 1.0) {
    return c;
  }
  float v = length((p - uVignette.xy) / uVignette.zw);
  float shade = v <= uLightInfo.w ? 0.0 : uVignetteShade.a * clamp((v - uLightInfo.w) / (1.0 - uLightInfo.w), 0.0, 1.0);
  return shadeOver(c, uVignetteShade.rgb, shade);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float t = length((p - uGlow.xy) / uGlow.zw);
  float a = uColour.a * (1.0 - clamp(t / uStrength.x, 0.0, 1.0)) * uStrength.y;
  fragColor = light(dithered(vec4(uColour.rgb * a, a)), p);
}
