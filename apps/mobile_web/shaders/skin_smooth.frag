#version 460 core

// Suavizado de piel en tiempo real (filtro de la camara).
// Promedia los vecinos que se parecen al pixel (bilateral: los bordes como
// ojos, cejas, pelo y labios quedan nitidos) y solo donde el color es de
// piel. Despues una pizca de luz.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;      // lo pone el motor: tamano de la imagen
uniform float uStrength; // 0 = nada, 1 = maximo
uniform sampler2D uTexture;

out vec4 fragColor;

float skinMask(vec3 c) {
  float y = dot(c, vec3(0.299, 0.587, 0.114));
  float cb = 0.5 + dot(c, vec3(-0.168736, -0.331264, 0.5));
  float cr = 0.5 + dot(c, vec3(0.5, -0.418688, -0.081312));
  float inCb = 1.0 - smoothstep(0.07, 0.15, abs(cb - 0.42));
  float inCr = 1.0 - smoothstep(0.06, 0.14, abs(cr - 0.59));
  float lit = smoothstep(0.10, 0.22, y);
  return inCb * inCr * lit;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 center = texture(uTexture, uv);
  vec3 c = center.rgb;
  vec2 px = 1.0 / uSize;
  float radius = 2.5 + 3.5 * uStrength;

  vec3 sum = c;
  float total = 1.0;
  for (int i = 0; i < 8; i++) {
    float a = float(i) * 0.7853982 + 0.3926991;
    vec2 dir = vec2(cos(a), sin(a)) * px * radius;
    for (int r = 1; r <= 2; r++) {
      vec3 s = texture(uTexture, uv + dir * float(r)).rgb;
      vec3 d = s - c;
      float w = exp(-dot(d, d) * 55.0);
      sum += s * w;
      total += w;
    }
  }
  vec3 smoothed = sum / total;

  float k = uStrength * skinMask(c);
  vec3 outColor = mix(c, smoothed, k);
  outColor = mix(outColor, outColor * 1.035 + 0.012, k * 0.7);
  fragColor = vec4(clamp(outColor, 0.0, 1.0) * center.a, center.a);
}
