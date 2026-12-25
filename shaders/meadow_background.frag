#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

const int kClouds = 8;
const int kStarLayers = 4;
const float kStarRadiusMost = 2.0;
const vec3 kStarLight = vec3(1.0, 0.9843137, 0.9176471);
const int kTiles = 8;
const float kWorldHeight = 640.0;
const float kSkyMiddle = 130.0;
const float kSkyHorizon = 292.0;
const float kSunReach = 77.78174593052023;
const float kSunRadius = 55.0;
const float kMoonRadius = 17.0;
const float kMoonGlowReach = 66.0;
const float kMoonShadeRadius = 17.68;
const float kMoonShadeEdge = 0.5;
const float kMoonShadeLift = 0.68;
const vec2 kMoonLightCentre = vec2(-4.08, -4.76);
const float kMoonLightReach = 30.3;
const vec2 kMilkyCentre = vec2(700.0, 0.0);
const vec2 kMilkyBox = vec2(1800.0, 480.0);
const vec2 kMilkyRadii = vec2(828.0, 124.8);
const vec4 kSunCore = vec4(1.0, 0.9490196, 0.8, 0.96);
const vec3 kMilkyLight = vec3(0.8862745, 0.8705882, 1.0);
const vec4 kShootingLight = vec4(1.0, 0.9882353, 0.9215686, 0.95);
const vec3 kMoonLight0 = vec3(1.0, 0.9921569, 0.9529412);
const vec3 kMoonLight1 = vec3(0.9215686, 0.9058824, 0.8392157);
const vec3 kMoonLight2 = vec3(0.8470588, 0.8235294, 0.7411765);
const float kRaysInner = 120.0;
const float kRaysOuter = 547.2;
const float kRaysGlow = 294.0;
const int kTurnSlots = 5;
const float kTurnSteps = 16.0;
const vec3 kLuma = vec3(0.299, 0.587, 0.114);
const float kGroundCell = 22.0;
const float kSnowCell = 17.0;
const float kRockCell = 34.0;
const float kIceCell = 41.0;
const float kRockSnowShare = 0.86;
const float kOrderStretch = 2.4;
const float kFineScale = 2.3;
const float kFineShare = 0.35;
const float kRockFall = 0.55;

uniform vec4 uFrame;
uniform vec4 uSkyTop;
uniform vec4 uSkyMiddle;
uniform vec4 uSkyHorizon;
uniform vec4 uWarm;
uniform vec4 uWarmGeometry;
uniform vec4 uMilky;
uniform vec4 uStarsRect;
uniform vec4 uStarGrid;
uniform vec4 uShooting;
uniform vec4 uSun;
uniform vec4 uSunColour;
uniform vec4 uMoon;
uniform vec4 uMoonGlow;
uniform vec4 uMoonShade;
uniform vec4 uCloudInfo;
uniform vec4 uCloudTop;
uniform vec4 uCloudBottom;
uniform vec4 uCloudRect[kClouds];
uniform vec4 uCloudSource[kClouds];
uniform vec4 uCloudFade[kClouds];
uniform vec4 uMountainRect;
uniform vec4 uFogRect;
uniform vec4 uFog;
uniform vec4 uFogOpacity;
uniform vec4 uFogBand;
uniform vec4 uFogStops;
uniform vec4 uFogAlphas;
uniform vec4 uLit;
uniform vec4 uShade;
uniform vec4 uSides;
uniform vec4 uHighFade;
uniform vec4 uMassifFade;
uniform vec4 uLightInfo;
uniform vec4 uNight;
uniform vec4 uNightColour;
uniform vec4 uRays;
uniform vec4 uVignette;
uniform vec4 uVignetteShade;
uniform vec4 uVignetteGap;
uniform vec4 uGroundRect;
uniform vec4 uWaterInfo;
uniform vec4 uWaterRect[kTiles];
uniform vec4 uWaterSource[kTiles];
uniform vec4 uLake;
uniform vec4 uLk1;
uniform vec4 uLk2;
uniform vec4 uSt2;
uniform vec4 uWDeep;
uniform vec4 uWSh;
uniform vec4 uLkHi;
uniform vec4 uSeason;
uniform vec4 uGroundFrom[3];
uniform vec4 uGroundTo[3];
uniform vec4 uRockFrom[3];
uniform vec4 uRockTo[3];
uniform vec4 uLakeFrom[3];
uniform vec4 uLakeTo[3];
uniform vec4 uSnow;
uniform vec4 uSnowLine;
uniform vec4 uSnowLight;
uniform vec4 uSnowShade;
uniform vec4 uIce;
uniform vec4 uIceCrack;
uniform vec4 uTurnGround[kTurnSlots];
uniform vec4 uTurnSnow[kTurnSlots];
uniform vec4 uTurnIce[kTurnSlots];

uniform sampler2D uStars;
uniform sampler2D uClouds;
uniform sampler2D uBase;
uniform sampler2D uNear;
uniform sampler2D uFar;
uniform sampler2D uFogPack;
uniform sampler2D uGround;
uniform sampler2D uWaterTops;
uniform sampler2D uWaterPacks;

out vec4 fragColor;

vec4 premul(vec4 c) {
  return vec4(c.rgb * c.a, c.a);
}

vec4 over(vec4 dst, vec4 src) {
  return src + dst * (1.0 - src.a);
}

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

vec4 stored(vec4 c) {
  return floor(c * 255.0 + 0.5) / 255.0;
}

vec4 layer(vec4 dst, vec4 src) {
  return stored(over(dst, dithered(src)));
}

vec4 ramp2(vec4 a, vec4 b, float t) {
  return premul(mix(a, b, clamp(t, 0.0, 1.0)));
}

float within(vec2 p, vec4 rect) {
  vec2 q = (p - rect.xy) / rect.zw;
  return step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
}

vec2 unitIn(vec2 p, vec4 rect) {
  return (p - rect.xy) / rect.zw;
}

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
  if (r < kMoonRadius) {
    return 0.0;
  }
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
  return mix(a, b, t);
}

vec2 cellPoint(vec2 cell) {
  vec2 q = vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)));
  return fract(sin(q + uSeason.yz) * 43758.5453);
}

float cellOrder(vec2 cell) {
  return fract(sin(dot(cell, vec2(41.3, 289.1)) + uSeason.y * 1.7 + uSeason.z) * 24634.6345);
}

vec3 patchAt(vec2 p, float size) {
  vec2 g = floor(p / size);
  vec2 f = p / size - g;
  float first = 9.0;
  float second = 9.0;
  vec2 nearest = g;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 o = vec2(float(i), float(j));
      vec2 r = o + cellPoint(g + o) - f;
      float d = dot(r, r);
      if (d < first) {
        second = first;
        first = d;
        nearest = g + o;
      } else if (d < second) {
        second = d;
      }
    }
  }
  return vec3(cellOrder(nearest), sqrt(second) - sqrt(first), 0.0);
}

vec4 turnWeights(float x, int slot) {
  float k = float(slot) * 4.0;
  return max(vec4(0.0), vec4(1.0) - abs(vec4(x) - vec4(k, k + 1.0, k + 2.0, k + 3.0)));
}

float valueNoise(vec2 q) {
  vec2 i = floor(q);
  vec2 f = q - i;
  vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  float a = cellOrder(i);
  float b = cellOrder(i + vec2(1.0, 0.0));
  float c = cellOrder(i + vec2(0.0, 1.0));
  float d = cellOrder(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float orderAt(vec2 p, float size) {
  vec2 q = mat2(0.8253, 0.5646, -0.5646, 0.8253) * p / size;
  vec2 fine = mat2(0.3624, -0.9320, 0.9320, 0.3624) * q * kFineScale;
  float n = mix(valueNoise(q), valueNoise(fine + vec2(17.0, 5.0)), kFineShare);
  return clamp((n - 0.5) * kOrderStretch + 0.5, 0.0, 1.0);
}

float groundTurn(float order) {
  float x = clamp(order, 0.0, 1.0) * kTurnSteps;
  float sum = 0.0;
  for (int s = 0; s < kTurnSlots; s++) {
    sum += dot(turnWeights(x, s), uTurnGround[s]);
  }
  return sum;
}

float snowTurn(float order) {
  float x = clamp(order, 0.0, 1.0) * kTurnSteps;
  float sum = 0.0;
  for (int s = 0; s < kTurnSlots; s++) {
    sum += dot(turnWeights(x, s), uTurnSnow[s]);
  }
  return sum;
}

float iceTurn(float order) {
  float x = clamp(order, 0.0, 1.0) * kTurnSteps;
  float sum = 0.0;
  for (int s = 0; s < kTurnSlots; s++) {
    sum += dot(turnWeights(x, s), uTurnIce[s]);
  }
  return sum;
}

vec3 shifted(vec3 c, vec4 r0, vec4 r1, vec4 r2) {
  return vec3(dot(r0.xyz, c) + r0.w, dot(r1.xyz, c) + r1.w, dot(r2.xyz, c) + r2.w);
}

vec3 snowOver(vec3 rgb) {
  float luma = dot(rgb, kLuma);
  return mix(uSnowShade.rgb, uSnowLight.rgb, clamp(luma * 1.5 + 0.1, 0.0, 1.0));
}

vec4 seasonGround(vec4 c, vec2 p) {
  if (c.a <= 0.0) {
    return c;
  }
  vec3 rgb = c.rgb / c.a;
  float turned = groundTurn(orderAt(p, kGroundCell));
  vec3 tinted = mix(
      shifted(rgb, uGroundFrom[0], uGroundFrom[1], uGroundFrom[2]),
      shifted(rgb, uGroundTo[0], uGroundTo[1], uGroundTo[2]),
      turned);
  float snowed = snowTurn(orderAt(p + vec2(31.0, 17.0), kSnowCell));
  float snow = mix(uSnow.x, uSnow.y, snowed);
  tinted = mix(tinted, snowOver(rgb), snow);
  return vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
}

vec4 seasonRock(vec4 c, vec2 p, bool patches) {
  if (c.a <= 0.0) {
    return c;
  }
  vec3 rgb = c.rgb / c.a;
  float height = clamp((p.y - uMountainRect.y) / uMountainRect.w, 0.0, 1.0);
  float order = patches ? mix(orderAt(p, kRockCell), height, kRockFall) : height;
  float turned = groundTurn(order);
  vec3 tinted = mix(
      shifted(rgb, uRockFrom[0], uRockFrom[1], uRockFrom[2]),
      shifted(rgb, uRockTo[0], uRockTo[1], uRockTo[2]),
      turned);
  float snowOrder = patches ? mix(orderAt(p + vec2(53.0, 11.0), kRockCell), height, kRockFall) : height;
  float snowed = snowTurn(snowOrder);
  float line = mix(uSnowLine.x, uSnowLine.y, snowed);
  float under = 1.0 - smoothstep(line - 0.18, line, height);
  float snow = mix(uSnow.z, uSnow.w, snowed) * under * kRockSnowShare;
  tinted = mix(tinted, snowOver(rgb), snow);
  return vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
}

vec4 seasonLake(vec4 c, vec2 p, vec4 rect) {
  if (c.a <= 0.0) {
    return c;
  }
  vec3 rgb = c.rgb / c.a;
  vec2 halves = rect.zw * 0.5;
  float inward = 1.0 - clamp(length((p - rect.xy - halves) / halves), 0.0, 1.0);
  vec3 cells = patchAt(p, kIceCell);
  float order = clamp(inward + (orderAt(p, kIceCell) - 0.5) * 0.3, 0.0, 1.0);
  float frozen = iceTurn(order);
  vec3 tinted = mix(
      shifted(rgb, uLakeFrom[0], uLakeFrom[1], uLakeFrom[2]),
      shifted(rgb, uLakeTo[0], uLakeTo[1], uLakeTo[2]),
      frozen);
  float ice = mix(uSnowLine.z, uSnowLine.w, frozen);
  float crack = 1.0 - smoothstep(0.0, 0.05, cells.y);
  vec3 sheet = mix(uIce.rgb, uIceCrack.rgb, crack * 0.8);
  tinted = mix(tinted, sheet, ice * 0.92);
  return vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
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

vec4 fogBand(vec2 p) {
  if (uFogOpacity.z <= 0.0 || p.y < uFogBand.x || p.y > uFogBand.y || p.x < uFogBand.z || p.x > uFogBand.w) {
    return vec4(0.0);
  }
  float t = (p.y - uFogBand.x) / (uFogBand.y - uFogBand.x);
  float a = t <= uFogStops.y
      ? mix(uFogAlphas.x, uFogAlphas.y, t / uFogStops.y)
      : mix(uFogAlphas.y, uFogAlphas.z, clamp((t - uFogStops.y) / (uFogStops.z - uFogStops.y), 0.0, 1.0));
  return premul(vec4(uFog.rgb, uFog.a * a * uFogOpacity.z));
}

vec4 facet(float mask, vec4 colour, float opacity, float top, float bottom, float y) {
  if (opacity <= 0.0) {
    return vec4(0.0);
  }
  float fade = 1.0 - clamp((y - top) / (bottom - top), 0.0, 1.0);
  return premul(vec4(colour.rgb, colour.a * fade * mask * opacity));
}

vec4 mountains(vec2 p, bool patches) {
  if (within(p, uMountainRect) <= 0.0) {
    return vec4(0.0);
  }
  vec2 uv = unitIn(p, uMountainRect);
  vec4 base = texture(uBase, uv);
  vec4 near = texture(uNear, uv);
  vec4 far = texture(uFar, uv);
  vec3 lit = min(base.rgb + uSkyHorizon.rgb * near.r * base.a, vec3(base.a));
  vec4 c = vec4(lit, base.a);
  vec4 fogMask = vec4(0.0);
  if (within(p, uFogRect) > 0.0) {
    fogMask = texture(uFogPack, unitIn(p, uFogRect));
  }
  c = over(c, premul(vec4(uFog.rgb, uFogOpacity.x * fogMask.r)));
  c = over(c, facet(near.g, uLit, uSides.x, uHighFade.x, uHighFade.y, p.y));
  c = over(c, facet(near.g, uShade, uSides.z, uHighFade.z, uHighFade.w, p.y));
  c = over(c, facet(near.b, uLit, uSides.y, uHighFade.x, uHighFade.y, p.y));
  c = over(c, facet(near.b, uShade, uSides.w, uHighFade.z, uHighFade.w, p.y));
  c = over(c, premul(vec4(uFog.rgb, uFogOpacity.y * fogMask.g)));
  c = over(c, facet(far.r, uLit, uSides.x, uMassifFade.x, uMassifFade.y, p.y));
  c = over(c, facet(far.r, uShade, uSides.z, uMassifFade.z, uMassifFade.w, p.y));
  c = over(c, facet(far.g, uLit, uSides.y, uMassifFade.x, uMassifFade.y, p.y));
  c = over(c, facet(far.g, uShade, uSides.w, uMassifFade.z, uMassifFade.w, p.y));
  if (uSeason.x > 0.5) {
    c = seasonRock(c, p, patches);
  }
  return over(c, fogBand(p));
}

vec4 reflection(vec2 p) {
  float mirrored = 2.0 * uLake.x - 3.0 - p.y;
  vec2 sigma = vec2(1.8, 0.8);
  vec4 sum = vec4(0.0);
  float total = 0.0;
  for (int i = -3; i <= 3; i++) {
    for (int j = -2; j <= 2; j++) {
      vec2 offset = vec2(float(i), float(j)) * sigma * 0.75;
      float w = exp(-0.5 * (pow(offset.x / sigma.x, 2.0) + pow(offset.y / sigma.y, 2.0)));
      sum += mountains(vec2(p.x, mirrored) + offset, false) * w;
      total += w;
    }
  }
  return sum / total;
}

vec4 water(vec2 p) {
  int count = int(uWaterInfo.x + 0.5);
  for (int i = 0; i < kTiles; i++) {
    if (i >= count) {
      break;
    }
    vec4 rect = uWaterRect[i];
    if (within(p, rect) <= 0.0) {
      continue;
    }
    vec4 source = uWaterSource[i];
    vec2 uv = (source.xy + unitIn(p, rect) * source.zw) / uWaterInfo.yz;
    vec4 pack = texture(uWaterPacks, uv);
    float shape = pack.a;
    if (shape <= 0.0) {
      return vec4(0.0);
    }
    vec3 weights = pack.rgb / shape;
    float far = uLake.x;
    float near = uLake.y;
    float t = (p.y - far) / (640.0 - far);
    vec4 c = t <= uLake.z
        ? ramp2(uLk1, uLk2, t / uLake.z)
        : ramp2(uLk2, uSt2, (t - uLake.z) / (1.0 - uLake.z));
    if (rect.y < near + 80.0) {
      float r = clamp((p.y - far) / (near + 80.0 - far), 0.0, 1.0);
      float fade = r <= 0.6 ? mix(1.0, 0.7, r / 0.6) : mix(0.7, 0.0, (r - 0.6) / 0.4);
      c = over(c, reflection(p) * 0.72 * fade);
    }
    float f = clamp((p.y - far) / (near + 70.0 - far), 0.0, 1.0);
    float fresnel = f <= 0.55 ? mix(0.12, 0.5, f / 0.55) : mix(0.5, 0.9, (f - 0.55) / 0.45);
    c = over(c, premul(vec4(uLk2.rgb, uLk2.a * fresnel)));
    vec4 deep = vec4(uWDeep.rgb, 1.0) * 0.32 * weights.r;
    vec4 shallow = vec4(uWSh.rgb, 1.0) * 0.42 * weights.g;
    c = over(c, min(deep + shallow, vec4(1.0)));
    c = over(c, vec4(uLkHi.rgb, 1.0) * weights.b);
    c = over(c, texture(uWaterTops, uv));
    if (uSeason.x > 0.5) {
      c = seasonLake(c, p, rect);
    }
    return c * shape;
  }
  return vec4(0.0);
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
  if (uLightInfo.z > 0.0 && p.y >= uMountainRect.y) {
    float t = clamp(length((p - uNight.xy) / uNight.zw), 0.0, 1.0);
    float a = mix(uLightInfo.x, uLightInfo.y, t);
    if (within(p, uMountainRect) > 0.0) {
      a *= texture(uFar, unitIn(p, uMountainRect)).b;
      c = shadeOver(c, uNightColour.rgb, a);
    } else {
      c = c.a < 0.999 ? shadeOver(c, uNightColour.rgb, a) : layer(c, vec4(uNightColour.rgb * a, a));
    }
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
  float v = length((p - uVignette.xy) / uVignette.zw);
  float shade = v <= uLightInfo.w ? 0.0 : uVignetteShade.a * clamp((v - uLightInfo.w) / (1.0 - uLightInfo.w), 0.0, 1.0);
  if (within(p, uVignetteGap) > 0.0) {
    return c;
  }
  if (c.a < 0.999) {
    return shadeOver(c, uVignetteShade.rgb, shade);
  }
  return layer(c, vec4(uVignetteShade.rgb * shade, shade));
}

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
  vec4 c;
  if (uFrame.y > 1.5) {
    c = fallBody(p);
  } else if (uFrame.y < 0.5) {
    c = sky(p);
    c = clouds(c, p);
    c = over(c, mountains(p, true));
  } else {
    c = vec4(0.0);
    if (within(p, uGroundRect) > 0.0) {
      c = texture(uGround, unitIn(p, uGroundRect));
      if (uSeason.x > 0.5) {
        c = seasonGround(c, p);
      }
    }
    c = over(c, water(p));
  }
  fragColor = light(c, p);
}
