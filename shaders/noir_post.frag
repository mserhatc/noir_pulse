#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uBass;      // 0..1 (0-150 Hz Bass / Kick energy)
uniform float uMid;       // 0..1 (300 Hz-3 kHz Vocal / Melody energy)
uniform float uBeatFlash; // 0..1 beat impact pulse
uniform sampler2D uTexture;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / max(uSize, vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif

  // 1. Subtle Raindrop Refraction Distortion (driven by vocal/mid energy)
  float rainCol = floor(uv.x * 42.0);
  float rainSpeed = 0.35 + hash12(vec2(rainCol, 1.7)) * 0.55;
  float rainY = fract(uv.y * 2.4 - uTime * rainSpeed + hash12(vec2(rainCol, 9.1)));
  float dropMask = smoothstep(0.14, 0.0, abs(rainY - 0.5)) *
                   smoothstep(0.45, 0.0, abs(fract(uv.x * 42.0) - 0.5));
  vec2 refractedUv = uv + vec2(0.0, dropMask * (0.002 + uMid * 0.005));

  // 2. Subtle Chromatic Aberration (expands on bass hits)
  float caOffset = (0.0012 + uBass * 0.0038 + uBeatFlash * 0.0045);
  vec4 sampleR = texture(uTexture, clamp(refractedUv + vec2(caOffset, 0.0), 0.0, 1.0));
  vec4 sampleG = texture(uTexture, clamp(refractedUv, 0.0, 1.0));
  vec4 sampleB = texture(uTexture, clamp(refractedUv - vec2(caOffset, 0.0), 0.0, 1.0));

  // 3. Film Noir Luminance & Vocal-Driven Contrast Threshold
  float lumR = dot(sampleR.rgb, vec3(0.299, 0.587, 0.114));
  float lumG = dot(sampleG.rgb, vec3(0.299, 0.587, 0.114));
  float lumB = dot(sampleB.rgb, vec3(0.299, 0.587, 0.114));

  // Sharpen black/white contrast S-curve as vocal/mid band rises
  float contrast = 1.12 + uMid * 0.55 + uBeatFlash * 0.35;
  float luma = (lumR * 0.25 + lumG * 0.5 + lumB * 0.25);
  luma = clamp((luma - 0.45) * contrast + 0.45, 0.0, 1.0);
  luma = smoothstep(0.04, 0.96, luma);

  // Subtle monochrome silver/cyan-crimson fringe on strong bass chromatic aberration
  vec3 noir = vec3(
    mix(luma, clamp((lumR - 0.45) * contrast + 0.45, 0.0, 1.0), 0.22),
    luma,
    mix(luma, clamp((lumB - 0.45) * contrast + 0.45, 0.0, 1.0), 0.22)
  );

  // 4. Bass-Driven Animated Film Grain
  float grainStrength = 0.035 + uBass * 0.095 + uBeatFlash * 0.04;
  float grain = (hash12(fragCoord + fract(uTime * 37.0) * 100.0) - 0.5) * grainStrength;
  noir += vec3(grain);

  // 5. Bass-Driven Film Noir Vignette
  vec2 centered = uv - 0.5;
  float dist = length(centered * vec2(1.0, uSize.y / max(uSize.x, 1.0)));
  float vignetteIntensity = 0.42 + uBass * 0.32;
  float vignette = smoothstep(0.88, 0.22, dist + vignetteIntensity * 0.22);
  noir *= mix(0.28, 1.0, vignette);

  // 6. Subtle Beat Flash Lift
  noir += vec3(uBeatFlash * 0.07);

  fragColor = vec4(clamp(noir, 0.0, 1.0), sampleG.a);
}
