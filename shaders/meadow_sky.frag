#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform sampler2D uStars;
uniform sampler2D uClouds;
uniform sampler2D uBase;
uniform sampler2D uNear;
uniform sampler2D uFar;
uniform sampler2D uFogPack;
uniform sampler2D uRidgeLine;

#define MEADOW_RIDGES
#define MEADOW_SEASONS
#include "meadow_scene.glsl"

const int kClouds = 8;
const int kStarLayers = 4;
const float kStarRadiusMost = 2.0;
const vec3 kStarLight = vec3(1.0, 0.9843137, 0.9176471);
const float kSkyMiddle = 130.0;
const float kSkyHorizon = 292.0;
const float kSunReach = 77.78174593052023;
const float kSunRadius = 55.0;
const vec4 kSunCore = vec4(1.0, 0.9490196, 0.8, 0.96);
const float kMoonRadius = 17.0;
const float kMoonGlowReach = 66.0;
const float kMoonShadeRadius = 17.68;
const float kMoonShadeEdge = 0.5;
const vec2 kMoonLightCentre = vec2(-4.08, -4.76);
const float kMoonLightReach = 30.3;
const vec3 kMoonLight0 = vec3(1.0, 0.9921569, 0.9529412);
const vec3 kMoonLight1 = vec3(0.9215686, 0.9058824, 0.8392157);
const vec3 kMoonLight2 = vec3(0.8470588, 0.8235294, 0.7411765);
const vec2 kMilkyCentre = vec2(700.0, 0.0);
const vec2 kMilkyBox = vec2(1800.0, 480.0);
const vec2 kMilkyRadii = vec2(828.0, 124.8);
const vec3 kMilkyLight = vec3(0.8862745, 0.8705882, 1.0);
const vec4 kShootingLight = vec4(1.0, 0.9882353, 0.9215686, 0.95);

uniform vec4 uCloudRect[kClouds];
uniform vec4 uCloudSource[kClouds];
uniform vec4 uCloudFade[kClouds];

out vec4 fragColor;

float cover(float inside) {
  return clamp(inside / uFrame.x + 0.5, 0.0, 1.0);
}

float erfNormal(float x) {
  float t = 1.0 / (1.0 + 0.3275911 * abs(x) / 1.4142135623730951);
  float poly = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 +
      t * (-1.453152027 + t * 1.061405429))));
  float erf = 1.0 - poly * exp(-x * x / 2.0);
  return x >= 0.0 ? (1.0 + erf) / 2.0 : (1.0 - erf) / 2.0;
}

float moonGlowAlpha(float r) {
  float lo = kMoonRadius;
  float hi = 20.0;
  if (r >= 20.0) {
    lo = 20.0 + 4.0 * floor((r - 20.0) / 4.0);
    hi = lo + 4.0;
    if (lo >= 64.0) {
      lo = 64.0;
      hi = kMoonGlowReach;
    }
  }
  float t = clamp((r - lo) / (hi - lo), 0.0, 1.0);
  float a = erfNormal((27.0 - lo) / 15.5);
  float b = erfNormal((27.0 - hi) / 15.5);
  return r < kMoonRadius ? 0.0 : mix(a, b, t);
}

vec4 starsAt(vec2 p) {
  vec2 cell = (p - uStarsRect.xy) / uStarGrid.w;
  vec2 first = floor(cell - 0.5);
  vec2 size = vec2(uStarGrid.x, uStarGrid.y * uStarGrid.z);
  vec4 acc = vec4(0.0);
  for (int layer = 0; layer < kStarLayers; layer++) {
    if (float(layer) >= uStarGrid.z) {
      break;
    }
    for (int j = 0; j < 2; j++) {
      for (int i = 0; i < 2; i++) {
        vec2 at = first + vec2(float(i), float(j));
        if (at.x < 0.0 || at.y < 0.0 || at.x >= uStarGrid.x || at.y >= uStarGrid.y) {
          continue;
        }
        vec4 t = texture(uStars, (at + vec2(0.5, float(layer) * uStarGrid.y + 0.5)) / size);
        if (t.a <= 0.0) {
          continue;
        }
        vec3 v = t.rgb / t.a;
        vec2 centre = uStarsRect.xy + (at + v.xy) * uStarGrid.w;
        float a = t.a * cover(v.z * kStarRadiusMost - length(p - centre));
        acc = over(acc, vec4(kStarLight * a, a));
      }
    }
  }
  return acc;
}

vec4 sky(vec2 p) {
  float y = p.y;
  vec4 colour;
  if (y <= kSkyMiddle) {
    colour = mix(uSkyTop, uSkyMiddle, y / kSkyMiddle);
  } else if (y <= kSkyHorizon) {
    colour = mix(uSkyMiddle, uSkyHorizon, (y - kSkyMiddle) / (kSkyHorizon - kSkyMiddle));
  } else {
    colour = uSkyHorizon;
  }
  vec4 c = stored(dithered(premul(colour)));
  if (uWarm.a > 0.0) {
    float t = length((p - uWarmGeometry.xy) / uWarmGeometry.zw);
    c = layer(c, premul(vec4(uWarm.rgb, uWarm.a * (1.0 - clamp(t, 0.0, 1.0)))));
  }
  if (uMilky.y > 0.0) {
    vec2 d = p - kMilkyCentre;
    float cs = cos(uMilky.x);
    float sn = sin(uMilky.x);
    vec2 local = vec2(cs * d.x + sn * d.y, -sn * d.x + cs * d.y);
    if (abs(local.x) <= kMilkyBox.x / 2.0 && abs(local.y) <= kMilkyBox.y / 2.0) {
      float t = length(local / kMilkyRadii);
      float a = t <= 0.5 ? mix(0.22, 0.06, t / 0.5) : mix(0.06, 0.0, clamp((t - 0.5) / 0.5, 0.0, 1.0));
      c = layer(c, premul(vec4(kMilkyLight, a * uMilky.y)));
    }
  }
  if (uMilky.z > 0.0) {
    if (within(p, uStarsRect) > 0.0) {
      c = stored(over(c, starsAt(p) * uMilky.z));
    }
    if (uShooting.w > 0.0) {
      vec2 d = p - uShooting.xy;
      float cs = cos(-0.41887902047863906);
      float sn = sin(-0.41887902047863906);
      vec2 local = vec2(cs * d.x + sn * d.y, -sn * d.x + cs * d.y) - vec2(uShooting.z, 0.0);
      float inside = min(45.0 - abs(local.x), 1.0 - abs(local.y));
      float t = clamp((local.x + 45.0) / 90.0, 0.0, 1.0);
      vec4 trail = premul(vec4(kShootingLight.rgb, kShootingLight.a * (1.0 - t)));
      c = over(c, trail * uShooting.w * cover(inside));
    }
  }
  float sunDistance = length(p - uSun.xy);
  if (sunDistance < kSunRadius + uFrame.x) {
    float t = sunDistance / kSunReach;
    vec4 sunEdge = vec4(uSunColour.rgb, 0.62);
    vec4 sunClear = vec4(uSunColour.rgb, 0.0);
    vec4 s;
    if (t <= 0.11) {
      s = premul(kSunCore);
    } else if (t <= 0.22) {
      s = ramp2(kSunCore, sunEdge, (t - 0.11) / 0.11);
    } else {
      s = ramp2(sunEdge, sunClear, (t - 0.22) / 0.48);
    }
    c = layer(c, s * cover(kSunRadius - sunDistance));
  }
  if (uMoon.z > 0.0) {
    vec2 d = p - uMoon.xy;
    float r = length(d);
    if (r < kMoonGlowReach + uFrame.x) {
      vec4 glow = premul(vec4(uMoonGlow.rgb, uMoonGlow.a * moonGlowAlpha(r)));
      c = layer(c, glow * uMoon.z * cover(kMoonGlowReach - r));
      float edge = cover(kMoonRadius - r);
      if (edge > 0.0) {
        float t = length(d - kMoonLightCentre) / kMoonLightReach;
        vec3 disc = t <= 0.62 ? mix(kMoonLight0, kMoonLight1, t / 0.62) : mix(kMoonLight1, kMoonLight2, clamp((t - 0.62) / 0.38, 0.0, 1.0));
        c = layer(c, vec4(disc, 1.0) * uMoon.z * edge);
        float shadeT = length(d - vec2(uMoon.w, 0.0)) / kMoonShadeRadius;
        float plateau = 1.0 - kMoonShadeEdge / kMoonShadeRadius;
        float shadeA = shadeT <= plateau ? 1.0 : 1.0 - clamp((shadeT - plateau) / (1.0 - plateau), 0.0, 1.0);
        c = layer(c, premul(vec4(uMoonShade.rgb, uMoonShade.a * shadeA)) * uMoon.z * edge);
      }
    }
  }
  return c;
}

vec4 clouds(vec4 c, vec2 p) {
  int count = int(uCloudInfo.x + 0.5);
  for (int i = 0; i < kClouds; i++) {
    if (i >= count) {
      break;
    }
    vec4 rect = uCloudRect[i];
    if (within(p, rect) > 0.0) {
      vec4 source = uCloudSource[i];
      vec2 pixel = source.xy + unitIn(p, rect) * source.zw;
      vec4 texel = texture(uClouds, pixel / uCloudInfo.yz);
      float mask = texel.a;
      float shade = mask > 0.0 ? texel.r / mask : 1.0;
      vec4 fade = uCloudFade[i];
      vec4 tint = ramp2(uCloudTop, uCloudBottom, (p.y - fade.x) / (fade.y - fade.x));
      c = stored(over(c, vec4(tint.rgb * shade, tint.a) * mask));
    }
  }
  return c;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec4 c = seasonedMountains(bareMountains(p), p, true);
  if (c.a < 0.999) {
    c = over(clouds(sky(p), p), c);
  }
  fragColor = light(c, p);
}
