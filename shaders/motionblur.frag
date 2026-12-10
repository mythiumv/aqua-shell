#version 440
// Velocity motion blur: averages the layer along its motion during one "shutter".
//   dir    - linear smear in uv units (velocity × shutter time)
//   zoom   - radial smear per axis (scale velocity × shutter time), about `center` (uv)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 dir;
    vec2 zoom;
    vec2 center;
    vec2 edge;      // fade width at the layer border, in uv (avoids a hard cut where the smear leaves the window)
};
layout(binding = 1) uniform sampler2D source;

const int TAPS = 18;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 rel = uv - center;
    vec4 acc = vec4(0.0);
    float wsum = 0.0;
    for (int i = 0; i < TAPS; i++) {
        float t = float(i) / float(TAPS - 1) - 0.5;          // centred shutter
        float w = 1.0 - abs(t) * 1.2;                         // soft (triangle-ish) falloff, no hard ghost edges
        vec2 p = center + rel * (1.0 - zoom * t) - dir * t;
        vec4 c = (p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0) ? vec4(0.0) : texture(source, p);
        acc += c * w;
        wsum += w;
    }
    vec2 e = min(uv, 1.0 - uv) / max(edge, vec2(1e-4));
    float fade = clamp(min(e.x, e.y), 0.0, 1.0);
    fragColor = acc / wsum * qt_Opacity * fade;               // premultiplied in, premultiplied out
}
