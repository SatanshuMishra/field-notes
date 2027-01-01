const float kRaysInner = 120.0;
const float kRaysOuter = 547.2;
const float kRaysGlow = 294.0;

#define uFrame uValues[0]
#define uSkyTop uValues[1]
#define uSkyMiddle uValues[2]
#define uSkyHorizon uValues[3]
#define uWarm uValues[4]
#define uWarmGeometry uValues[5]
#define uMilky uValues[6]
#define uStarsRect uValues[7]
#define uStarGrid uValues[8]
#define uShooting uValues[9]
#define uSun uValues[10]
#define uSunColour uValues[11]
#define uMoon uValues[12]
#define uMoonGlow uValues[13]
#define uMoonShade uValues[14]
#define uCloudInfo uValues[15]
#define uCloudTop uValues[16]
#define uCloudBottom uValues[17]
#define uMountainRect uValues[18]
#define uFogRect uValues[19]
#define uFog uValues[20]
#define uFogOpacity uValues[21]
#define uFogBand uValues[22]
#define uFogStops uValues[23]
#define uFogAlphas uValues[24]
#define uLit uValues[25]
#define uShade uValues[26]
#define uSides uValues[27]
#define uHighFade uValues[28]
#define uMassifFade uValues[29]
#define uLightInfo uValues[30]
#define uNight uValues[31]
#define uNightColour uValues[32]
#define uRays uValues[33]
#define uVignette uValues[34]
#define uVignetteShade uValues[35]
#define uVignetteGap uValues[36]
#define uGroundRect uValues[37]
#define uWaterInfo uValues[38]
#define uLake uValues[39]
#define uLk1 uValues[40]
#define uLk2 uValues[41]
#define uSt2 uValues[42]
#define uWDeep uValues[43]
#define uWSh uValues[44]
#define uLkHi uValues[45]
#define uSeason uValues[46]
#define uSnow uValues[47]
#define uSnowLine uValues[48]
#define uSnowLight uValues[49]
#define uSnowShade uValues[50]
#define uForest uValues[51]
#define uIceCrack uValues[52]
#define uReflectionRect uValues[53]

uniform vec4 uValues[54];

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

float within(vec2 p, vec4 rect) {
  vec2 q = (p - rect.xy) / rect.zw;
  return step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
}

vec2 unitIn(vec2 p, vec4 rect) {
  return (p - rect.xy) / rect.zw;
}

vec4 premul(vec4 c) {
  return vec4(c.rgb * c.a, c.a);
}

vec4 ramp2(vec4 a, vec4 b, float t) {
  return premul(mix(a, b, clamp(t, 0.0, 1.0)));
}

#ifdef MEADOW_RIDGES

vec4 facet(float mask, vec4 colour, float opacity, float top, float bottom, float y) {
  float fade = 1.0 - clamp((y - top) / (bottom - top), 0.0, 1.0);
  return premul(vec4(colour.rgb, colour.a * fade * mask * max(opacity, 0.0)));
}

vec4 bareMountains(vec2 p) {
  vec4 c = vec4(0.0);
  if (within(p, uMountainRect) > 0.0) {
    vec2 uv = unitIn(p, uMountainRect);
    vec4 base = texture(uBase, uv);
    vec4 near = texture(uNear, uv);
    vec4 far = texture(uFar, uv);
    vec3 lit = min(base.rgb + uSkyHorizon.rgb * near.r * base.a, vec3(base.a));
    c = vec4(lit, base.a);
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
  }
  return c;
}

#endif

#ifdef MEADOW_SEASONS

const int kTurnSlots = 5;
const float kTurnSteps = 16.0;
const vec3 kLuma = vec3(0.299, 0.587, 0.114);
const float kRockCell = 24.0;
const float kRockSnowShare = 0.86;
const float kOrderStretch = 2.4;
const float kFineScale = 2.3;
const float kFineShare = 0.35;
const float kRockFall = 0.74;
const vec4 kTeeth = vec4(36.0, 150.0, 11.0, 60.0);
const vec3 kFarShares = vec3(0.2, 0.09, 0.0);
const vec3 kNearShares = vec3(0.07, 0.03, 0.24);
const float kRidgeColumns = 1440.0;
const vec2 kRidgeBytes = vec2(65280.0, 255.0) / 65535.0;
const float kRidgeSoft = 0.7;
const float kTreeLevel = 0.5;
const float kTreeRim = 1.5;
const vec2 kLedge = vec2(105.0, 9.0);
const vec2 kLedgeLean = vec2(0.9703, -0.2419);
const vec2 kSnowEdge = vec2(0.48, 0.52);
const vec3 kNightSnow = vec3(0.5, 0.55, 0.78);
const vec3 kNearNightSnow = vec3(0.79, 0.76, 0.94);
const float kRockDim = 0.48;
const float kRockRange = 0.42;
const float kForestLit = 0.75;
const float kForestRim = 1.5;
const float kFacetFoot = 4.0;
const float kMirrorGold = 0.22;
const float kMirrorGreen = 0.12;
const float kForestSnowShare = 0.9;
const vec3 kForestGold = vec3(0.886, 0.643, 0.227);
const float kNightGold = 0.62;

uniform vec4 uRockFrom[3];
uniform vec4 uRockTo[3];
uniform vec4 uTurnGround[kTurnSlots];
uniform vec4 uTurnSnow[kTurnSlots];

float cellOrder(vec2 cell) {
  return fract(sin(dot(cell, vec2(41.3, 289.1)) + uSeason.y * 1.7 + uSeason.z) * 24634.6345);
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

vec4 turnWeights(float x, int slot) {
  float k = float(slot) * 4.0;
  return max(vec4(0.0), vec4(1.0) - abs(vec4(x) - vec4(k, k + 1.0, k + 2.0, k + 3.0)));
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

vec3 shifted(vec3 c, vec4 r0, vec4 r1, vec4 r2) {
  return vec3(dot(r0.xyz, c) + r0.w, dot(r1.xyz, c) + r1.w, dot(r2.xyz, c) + r2.w);
}

vec3 snowOver(vec3 rgb) {
  float luma = dot(rgb, kLuma);
  return mix(uSnowShade.rgb, uSnowLight.rgb, clamp(luma * 1.5 + 0.1, 0.0, 1.0));
}

float jagged(vec2 q) {
  vec2 i = floor(q);
  vec2 f = q - i;
  float a = mix(cellOrder(i), cellOrder(i + vec2(1.0, 0.0)), f.x);
  float b = mix(cellOrder(i + vec2(0.0, 1.0)), cellOrder(i + vec2(1.0, 1.0)), f.x);
  return mix(a, b, f.y * f.y * (3.0 - 2.0 * f.y));
}

float nearRange(vec2 p) {
#ifdef MEADOW_RIDGES
  float at = clamp(unitIn(p, uMountainRect).x, 0.0, 1.0) * kRidgeColumns - 0.5;
  float column = floor(at);
  float left = dot(texture(uRidgeLine, vec2((column + 0.5) / kRidgeColumns, 0.5)).rg, kRidgeBytes);
  float right = dot(texture(uRidgeLine, vec2((column + 1.5) / kRidgeColumns, 0.5)).rg, kRidgeBytes);
  float ridge = uMountainRect.y + mix(left, right, at - column) * uMountainRect.w;
  return clamp((p.y - ridge) / kRidgeSoft + 0.5, 0.0, 1.0);
#else
  return 0.0;
#endif
}

float slopeOrder(vec2 p, float height, float near) {
  vec2 q = p + vec2(near * 517.0, 0.0);
  vec2 along = vec2(dot(p, kLedgeLean), dot(p, vec2(-kLedgeLean.y, kLedgeLean.x)));
  vec3 shares = mix(kFarShares, kNearShares, near);
  vec3 ragged = vec3(
      jagged(q / kTeeth.xy), jagged(q / kTeeth.zw + vec2(0.0, 40.0)), jagged(along / kLedge));
  return height * (1.0 - dot(shares, vec3(1.0))) + dot(shares, ragged);
}

vec3 forestAt(vec2 p, vec3 rgb) {
#ifdef MEADOW_RIDGES
  float low = step(uHighFade.w + kFacetFoot, p.y);
  vec2 here = texture(uNear, unitIn(p, uMountainRect)).gb * low;
  vec2 above = texture(uNear, unitIn(p - vec2(0.0, kForestRim), uMountainRect)).gb * low;
  vec2 top = clamp(here - above, 0.0, 1.0);
  float golden = clamp((here.y - kTreeLevel) / (1.0 - kTreeLevel), 0.0, 1.0);
  return vec3(here.x, golden, clamp(max(top.x, top.y * kTreeRim), 0.0, 1.0));
#else
  float green = smoothstep(0.0, kMirrorGreen, 1.0 - max(rgb.r, rgb.b) / max(rgb.g, 1e-3));
  return vec3(green, green * kMirrorGold, 0.0);
#endif
}

vec4 seasonRock(vec4 c, vec2 p, bool patches) {
  vec3 rgb = c.rgb / max(c.a, 1e-6);
  float height = clamp((p.y - uMountainRect.y) / uMountainRect.w, 0.0, 1.0);
  vec3 tinted = shifted(rgb, uRockFrom[0], uRockFrom[1], uRockFrom[2]);
  vec3 forest = forestAt(p, rgb);
  float near = nearRange(p) * (1.0 - forest.x);
  float golden = 0.0;
  float snowed = 0.0;
  if (uSeason.w > 0.5) {
    float order = patches ? slopeOrder(p, height, step(0.5, near)) : height;
    float grove = height;
    if (patches && forest.y * (uForest.x + uForest.y) > 0.0) {
      grove = mix(orderAt(p, kRockCell), height, kRockFall);
    }
    float melting = step(uSnow.w * uSnowLine.y + 0.001, uSnow.z * uSnowLine.x);
    tinted = mix(tinted, shifted(rgb, uRockTo[0], uRockTo[1], uRockTo[2]), groundTurn(order));
    golden = groundTurn(grove);
    snowed = smoothstep(kSnowEdge.x, kSnowEdge.y, snowTurn(mix(order, 1.0 - order, melting)));
  }
  float line = mix(uSnowLine.x, uSnowLine.y, snowed);
  float under = 1.0 - smoothstep(line - 0.18, line, height);
  float topped = smoothstep(0.5, 1.0, line) * forest.z * kForestSnowShare;
  float gold = mix(uForest.x, uForest.y, golden) * forest.y;
  tinted = mix(tinted, kForestGold * mix(1.0, kNightGold, uForest.z), gold);
  float snow = mix(uSnow.z, uSnow.w, snowed) * mix(under * kRockSnowShare, topped, forest.x);
  float lit = mix(clamp((dot(rgb, kLuma) - kRockDim) / kRockRange, 0.0, 1.0), kForestLit, forest.x);
  vec3 cover = mix(uSnowShade.rgb, uSnowLight.rgb, lit) * mix(vec3(1.0), mix(kNightSnow, kNearNightSnow, near), uForest.z);
  tinted = mix(tinted, cover, snow);
  return vec4(clamp(tinted, 0.0, 1.0) * c.a, c.a);
}

vec4 fogBand(vec2 p) {
  float t = (p.y - uFogBand.x) / (uFogBand.y - uFogBand.x);
  float a = t <= uFogStops.y
      ? mix(uFogAlphas.x, uFogAlphas.y, t / uFogStops.y)
      : mix(uFogAlphas.y, uFogAlphas.z, clamp((t - uFogStops.y) / (uFogStops.z - uFogStops.y), 0.0, 1.0));
  float inside = step(uFogBand.x, p.y) * step(p.y, uFogBand.y) * step(uFogBand.z, p.x) * step(p.x, uFogBand.w);
  return premul(vec4(uFog.rgb, uFog.a * a * max(uFogOpacity.z, 0.0) * inside));
}

vec4 seasonedMountains(vec4 bare, vec2 p, bool patches) {
  vec4 c = bare;
  if (within(p, uMountainRect) > 0.0) {
    if (uSeason.x > 0.5 && c.a > 0.0) {
      c = seasonRock(c, p, patches);
    }
    c = over(c, fogBand(p));
  }
  return c;
}

#endif

vec4 shadeOver(vec4 c, vec3 colour, float alpha) {
  return vec4(c.rgb * (1.0 - alpha) + colour * alpha * c.a, c.a);
}

float conic(float degrees, float from, vec4 at, vec4 alpha) {
  float local = mod(degrees - from, at.w);
  return local <= at.y
      ? mix(alpha.x, alpha.y, (local - at.x) / (at.y - at.x))
      : local <= at.z
      ? mix(alpha.y, alpha.z, (local - at.y) / (at.z - at.y))
      : mix(alpha.z, alpha.w, (local - at.z) / (at.w - at.z));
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
  if (within(p, uVignetteGap) <= 0.0) {
    c = c.a < 0.999
        ? shadeOver(c, uVignetteShade.rgb, shade)
        : layer(c, vec4(uVignetteShade.rgb * shade, shade));
  }
  return c;
}
