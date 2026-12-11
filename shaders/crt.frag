#version 440
// CRT overlay: scanlines, a soft vignette and a faint flicker, drawn as black with alpha
// (nothing is sampled, so it costs one cheap full-screen pass).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    float time;
};

void main() {
    vec2 uv = qt_TexCoord0;
    float y = uv.y * res.y;
    float scan = 0.20 * (0.5 + 0.5 * cos(y * 3.14159265 * 2.0 / 3.0));   // a dark line every 3 px
    vec2 c = uv - 0.5;
    c.x *= res.x / res.y;
    float vig = smoothstep(0.35, 1.05, length(c)) * 0.6;
    float flick = 0.015 * (0.5 + 0.5 * sin(time * 50.0));
    float roll = 0.04 * smoothstep(0.0, 0.02, abs(fract(uv.y - time * 0.08) - 0.5) - 0.48);  // a slow rolling band
    float a = clamp(scan + vig + flick + roll, 0.0, 0.9);
    fragColor = vec4(0.0, 0.0, 0.0, a) * qt_Opacity;
}
