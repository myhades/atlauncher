.pragma library

// Shared lighting on the curved edge. Depth is measured in design pixels inwards.
var shader = [
    "highp vec2 glassNormal(highp vec2 q, highp vec2 signXY) {",
    "    if (q.x > 0.0 && q.y > 0.0) return normalize(q) * signXY;",
    "    return q.x > q.y ? vec2(signXY.x, 0.0) : vec2(0.0, signXY.y);",
    "}",
    "lowp vec3 glassRim(lowp vec3 col, highp vec2 normal, highp float depth) {",
    "    highp float light = dot(normal, vec2(-0.707107));",
    "    highp float lit = max(light, 0.0), far = max(-light, 0.0);",
    "    lowp float rim = 1.0 - smoothstep(0.5, 2.5, depth);",
    "    col += vec3(0.60 * rim * (0.10 + 0.80 * lit * lit + 0.42 * far * far));",
    "    col += vec3(0.60 * exp(-depth / 10.0) * (0.02 + 0.14 * lit));",
    "    return col * (1.0 - exp(-depth / 8.0) * 0.14 * far);",
    "}"
].join("\n");
