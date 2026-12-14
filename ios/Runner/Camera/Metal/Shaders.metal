#include <metal_stdlib>
using namespace metal;

struct VertexOut {
  float4 position [[position]];
  float2 texCoord;
};

vertex VertexOut creatorLensQuadVertex(uint vertexId [[vertex_id]]) {
  constexpr float2 positions[4] = {
    float2(-1.0,  1.0),
    float2( 1.0,  1.0),
    float2(-1.0, -1.0),
    float2( 1.0, -1.0)
  };
  constexpr float2 uvs[4] = {
    float2(0.0, 0.0),
    float2(1.0, 0.0),
    float2(0.0, 1.0),
    float2(1.0, 1.0)
  };
  VertexOut out;
  out.position = float4(positions[vertexId], 0.0, 1.0);
  out.texCoord = uvs[vertexId];
  return out;
}

struct ColorGradeUniforms {
  float exposure;
  float contrast;
  float saturation;
  float temperature;
  float tint;
  float highlights;
  float shadows;
  float whites;
  float blacks;
  float sharpness;
  float lutIntensity;
  float splitPos;
  int hasLut;
  float texelStepX;
  float texelStepY;
};

static inline float luma(float3 c) {
  return dot(c, float3(0.2126, 0.7152, 0.0722));
}

fragment float4 creatorLensGradeFragment(
    texture2d<float, access::sample> sourceTex [[texture(0)]],
    texture3d<float, access::sample> lutTex [[texture(1)]],
    constant ColorGradeUniforms &u [[buffer(0)]],
    VertexOut in [[stage_in]]
) {
  constexpr sampler s(coord::normalized, filter::linear, address::clamp_to_edge);
  float2 texCoord = in.texCoord;
  float4 base = sourceTex.sample(s, texCoord);
  if (texCoord.x > u.splitPos) {
    return base;
  }

  float3 c = base.rgb;
  if (u.sharpness > 0.01) {
    float3 n = sourceTex.sample(s, texCoord + float2(0.0, u.texelStepY)).rgb;
    float3 sPx = sourceTex.sample(s, texCoord - float2(0.0, u.texelStepY)).rgb;
    float3 e = sourceTex.sample(s, texCoord + float2(u.texelStepX, 0.0)).rgb;
    float3 w = sourceTex.sample(s, texCoord - float2(u.texelStepX, 0.0)).rgb;
    float3 blur = 0.25 * (n + sPx + e + w);
    c = clamp(c + (c - blur) * (u.sharpness * 1.4), 0.0, 1.0);
  }

  c *= pow(2.0, u.exposure);
  c.r += (u.temperature / 100.0) * 0.14;
  c.b -= (u.temperature / 100.0) * 0.14;
  c.g -= (u.tint / 100.0) * 0.10;
  c = (c - 0.5) * (1.0 + u.contrast * 0.75) + 0.5;

  float y = luma(clamp(c, 0.0, 1.0));
  c += u.shadows * 0.22 * (1.0 - smoothstep(0.0, 0.5, y));
  c += u.highlights * 0.22 * smoothstep(0.5, 1.0, y);
  c += u.whites * 0.14 * smoothstep(0.75, 1.0, y);
  c += u.blacks * 0.14 * (1.0 - smoothstep(0.0, 0.25, y));

  float lum = luma(c);
  c = clamp(mix(float3(lum), c, 1.0 + u.saturation), 0.0, 1.0);

  if (u.hasLut == 1) {
    float3 lutColor = lutTex.sample(s, c).rgb;
    c = mix(c, lutColor, clamp(u.lutIntensity, 0.0, 1.0));
  }
  return float4(c, base.a);
}
