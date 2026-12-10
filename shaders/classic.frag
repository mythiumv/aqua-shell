#version 440
// Classic Macintosh: 1-bit black & white with 4x4 Bayer dithering.
// Dark UI is inverted to "paper" (white) so text becomes black ink.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 texSize;
    float invert;
};
layout(binding = 1) uniform sampler2D source;

float bayer4(vec2 p) {
    int x = int(mod(p.x, 4.0));
    int y = int(mod(p.y, 4.0));
    int i = x + y * 4;
    float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
    return (m[i] + 0.5) / 16.0;
}

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    if (c.a < 0.5) { fragColor = vec4(0.0); return; }
    vec3 rgb = c.rgb / max(c.a, 0.001);
    float l = dot(rgb, vec3(0.299, 0.587, 0.114));
    if (invert > 0.5) l = 1.0 - l;
    l = smoothstep(0.3, 0.7, l);             // crisp: near-white → paper, near-black → ink
    vec2 px = floor(qt_TexCoord0 * texSize);
    float v = l > bayer4(px) ? 1.0 : 0.0;
    fragColor = vec4(vec3(v), 1.0) * qt_Opacity;
}
