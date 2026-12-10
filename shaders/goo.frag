#version 440
// Liquid island: pill + stretching tail + droplet drawn as ONE signed-distance field,
// blended with smooth-min so they merge and pinch like a liquid instead of overlapping shapes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // item size in px
    vec4 box;       // pill: centre x, centre y, half width, half height
    float rad;      // pill corner radius
    vec4 cap;       // tail: start x, start y, tip x, tip y
    vec2 capR;      // tail radii: at start, at tip (0 = no tail)
    vec3 drop;      // droplet: x, y, radius (0 = none)
    float reach;    // smooth-min reach between droplet and body, px
};

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
float cro(vec2 a, vec2 b) { return a.x * b.y - a.y * b.x; }
// iq's uneven capsule: a cone-ish segment with round ends of radius ra (at pa) and rb (at pb)
float sdUnevenCapsule(vec2 p, vec2 pa, vec2 pb, float ra, float rb) {
    p -= pa; pb -= pa;
    float h = dot(pb, pb);
    float b = ra - rb;
    if (h <= b * b + 0.25) return length(p) - max(ra, rb);
    vec2 q = vec2(dot(p, vec2(pb.y, -pb.x)), dot(p, pb)) / h;
    q.x = abs(q.x);
    vec2 c = vec2(sqrt(h - b * b), b);
    float k = cro(c, q);
    float m = dot(c, q);
    float n = dot(q, q);
    if (k < 0.0) return sqrt(h * n) - ra;
    else if (k > c.x) return sqrt(h * (n + 1.0 - 2.0 * q.y)) - rb;
    return m - ra;
}
float smin(float a, float b, float k) {
    if (k <= 0.0) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = sdRoundBox(p - box.xy, box.zw, rad);
    if (capR.x > 0.0)
        d = smin(d, sdUnevenCapsule(p, cap.xy, cap.zw, capR.x, capR.y), 10.0);
    if (drop.z > 0.5)
        d = smin(d, length(p - drop.xy) - drop.z, reach);

    float a = clamp(0.5 - d, 0.0, 1.0);                       // 1px antialiased edge
    float rim = clamp(1.0 - abs(d + 0.75) / 0.75, 0.0, 1.0);  // hairline rim, like the plain pill's border
    vec3 col = vec3(1.0) * 0.11 * rim;
    fragColor = vec4(col * a, a) * qt_Opacity;
}
