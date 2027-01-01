#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform sampler2D uFar;
uniform sampler2D uReflection;
uniform sampler2D uGround;
uniform sampler2D uWaterTops;
uniform sampler2D uWaterPacks;

#define MEADOW_SEASONS
#include "meadow_scene.glsl"

const int kTiles = 8;
const float kGroundCell = 0.17;
const float kSnowCell = 0.13;
const vec2 kDrift = vec2(0.42, 0.11);
const vec2 kDriftDepth = vec2(400.0, 660.0);
const float kDriftNear = 0.85;
const float kDriftRise = 0.55;
const float kIceCell = 0.2;
const float kIceDepth = 0.5;
const float kHorizon = 286.0;
const float kFocal = 324.0;
const float kSpread = 700.0;
const float kIcePlate = 0.62;
const float kIceChip = 0.2;
const float kIceCrack = 0.0034;
const float kIceFaintest = 0.55;
const float kIceClose = 90.0;
const float kIceTone = 0.07;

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

vec2 icePlates(vec2 q, vec2 across, vec2 down) {
  vec2 g = floor(q);
  vec2 f = q - g;
  vec2 one = vec2(9.0);
  vec2 two = vec2(9.0);
  vec2 home = g;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 o = vec2(float(i), float(j));
      vec2 r = o + cellPoint(g + o) - f;
      float nearest = step(dot(r, r), dot(one, one));
      float next = (1.0 - nearest) * step(dot(r, r), dot(two, two));
      two = mix(mix(two, r, next), one, nearest);
      one = mix(one, r, nearest);
      home = mix(home, g + o, nearest);
    }
  }
  vec2 n = normalize(two - one);
  float rate = length(vec2(dot(n, across), dot(n, down)));
  float gap = dot(one + two, n) * 0.5 / rate;
  float thin = 0.5 * uFrame.x;
  float wide = kIceCrack / rate;
  float drawn = max(wide, thin);
  float crack = (1.0 - smoothstep(drawn - thin, drawn + thin, gap)) * clamp(wide / thin, kIceFaintest, 1.0);
  return vec2(crack, cellOrder(home));
}

vec2 lying(vec2 p) {
  float z = kFocal / max(p.y - kHorizon, 1.0);
  return vec2((p.x - kSpread) / kSpread * z, z);
}

vec3 iceSheet(vec3 rgb, vec2 p) {
  vec2 q = lying(p);
  float z = q.y;
  float x = q.x / z;
  float slope = -z * z / kFocal;
  vec2 across = vec2(z / kSpread, 0.0);
  vec2 down = vec2(x, 1.0) * slope;
  vec2 plate = icePlates(q / kIcePlate, across / kIcePlate, down / kIcePlate);
  vec2 chip = icePlates(q / kIceChip + 7.0, across / kIceChip, down / kIceChip);
  float close = clamp((p.y - uLake.y) / kIceClose, 0.0, 1.0);
  float crack = max(plate.x, chip.x * close * 0.6);
  vec3 sheet = rgb + (plate.y - 0.5) * kIceTone;
  return mix(sheet, uIceCrack.rgb, crack * uIceCrack.a);
}

float iceTurn(float order) {
  float x = clamp(order, 0.0, 1.0) * kTurnSteps;
  float sum = 0.0;
  for (int s = 0; s < kTurnSlots; s++) {
    sum += dot(turnWeights(x, s), uTurnIce[s]);
  }
  return sum;
}

float driftShade(vec2 p) {
  float near = smoothstep(kDriftDepth.x, kDriftDepth.y, p.y);
  float crest = valueNoise(lying(p) / kDrift);
  return clamp(near * kDriftNear + (crest - 0.5) * kDriftRise, 0.0, 1.0);
}

vec4 seasonGround(vec4 c, vec2 p) {
  vec3 rgb = c.rgb / max(c.a, 1e-6);
  vec3 tinted = shifted(rgb, uGroundFrom[0], uGroundFrom[1], uGroundFrom[2]);
  float snowed = 0.0;
  if (uSeason.w > 0.5) {
    tinted = mix(
        tinted,
        shifted(rgb, uGroundTo[0], uGroundTo[1], uGroundTo[2]),
        groundTurn(orderAt(lying(p), kGroundCell)));
    if (uSnow.x + uSnow.y > 0.0) {
      snowed = snowTurn(orderAt(lying(p) + vec2(31.0, 17.0), kSnowCell));
    }
  }
  float snow = mix(uSnow.x, uSnow.y, snowed);
  if (snow > 0.0) {
    tinted = mix(tinted, mix(snowOver(rgb), uSnowShade.rgb, driftShade(p)), snow);
  }
  return vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
}

vec4 seasonLake(vec4 c, vec2 p, float depth) {
  if (c.a > 0.0) {
    vec3 rgb = c.rgb / c.a;
    vec3 tinted = shifted(rgb, uLakeFrom[0], uLakeFrom[1], uLakeFrom[2]);
    float frozen = 0.0;
    if (uSeason.w > 0.5) {
      frozen = iceTurn(mix(orderAt(lying(p), kIceCell), depth, kIceDepth));
      tinted = mix(tinted, shifted(rgb, uLakeTo[0], uLakeTo[1], uLakeTo[2]), frozen);
    }
    float ice = mix(uSnowLine.z, uSnowLine.w, frozen);
    if (ice > 0.0) {
      tinted = mix(tinted, iceSheet(tinted, p), ice);
    }
    c = vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
  }
  return c;
}

vec4 reflection(vec2 p) {
  vec4 ridges = texture(uReflection, unitIn(p, uReflectionRect));
  return seasonedMountains(ridges, vec2(p.x, 2.0 * uLake.x - 3.0 - p.y), false);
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
    vec2 pixel = clamp(unitIn(p, rect) * source.zw, vec2(0.5), source.zw - vec2(0.5));
    vec2 uv = (source.xy + pixel) / uWaterInfo.yz;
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
        c = seasonLake(c, p, weights.r);
      }
      c *= shape;
    }
  }
  return c;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec4 c = water(p);
  if (c.a < 0.999 && within(p, uGroundRect) > 0.0) {
    vec4 ground = texture(uGround, unitIn(p, uGroundRect));
    if (uSeason.x > 0.5 && ground.a > 0.0) {
      ground = seasonGround(ground, p);
    }
    c = over(ground, c);
  }
  fragColor = light(c, p);
}
