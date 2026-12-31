#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform sampler2D uBase;
uniform sampler2D uNear;
uniform sampler2D uFar;
uniform sampler2D uFogPack;
uniform sampler2D uGround;
uniform sampler2D uWaterTops;
uniform sampler2D uWaterPacks;

#define MEADOW_MOUNTAINS
#include "meadow_scene.glsl"

const int kTiles = 8;
const float kGroundCell = 22.0;
const float kSnowCell = 17.0;
const float kIceCell = 41.0;

uniform vec4 uWaterRect[kTiles];
uniform vec4 uWaterSource[kTiles];
uniform vec4 uGroundFrom[3];
uniform vec4 uGroundTo[3];
uniform vec4 uLakeFrom[3];
uniform vec4 uLakeTo[3];
uniform vec4 uTurnIce[kTurnSlots];

out vec4 fragColor;

vec2 cellPoint(vec2 cell) {
  vec2 q = vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)));
  return fract(sin(q + uSeason.yz) * 43758.5453);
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

float iceTurn(float order) {
  float x = clamp(order, 0.0, 1.0) * kTurnSteps;
  float sum = 0.0;
  for (int s = 0; s < kTurnSlots; s++) {
    sum += dot(turnWeights(x, s), uTurnIce[s]);
  }
  return sum;
}

vec4 seasonGround(vec4 c, vec2 p) {
  vec3 rgb = c.rgb / max(c.a, 1e-6);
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

vec4 seasonLake(vec4 c, vec2 p, vec4 rect) {
  if (c.a > 0.0) {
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
    c = vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
  }
  return c;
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
  vec4 rect = vec4(0.0);
  vec4 source = vec4(0.0);
  float found = 0.0;
  for (int i = 0; i < kTiles; i++) {
    float hit = (1.0 - found) * (i < count ? 1.0 : 0.0) * within(p, vec4(uWaterRect[i].xy, max(uWaterRect[i].zw, vec2(1e-6))));
    rect = mix(rect, uWaterRect[i], hit);
    source = mix(source, uWaterSource[i], hit);
    found += hit;
  }
  vec4 c = vec4(0.0);
  if (found > 0.0) {
    vec2 uv = (source.xy + unitIn(p, rect) * source.zw) / uWaterInfo.yz;
    vec4 pack = texture(uWaterPacks, uv);
    float shape = pack.a;
    if (shape > 0.0) {
      vec3 weights = pack.rgb / shape;
      float far = uLake.x;
      float near = uLake.y;
      float t = (p.y - far) / (640.0 - far);
      c = t <= uLake.z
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
      c *= shape;
    }
  }
  return c;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec4 c = vec4(0.0);
  if (within(p, uGroundRect) > 0.0) {
    c = texture(uGround, unitIn(p, uGroundRect));
    if (uSeason.x > 0.5) {
      c = seasonGround(c, p);
    }
  }
  c = over(c, water(p));
  fragColor = light(c, p);
}
