.pragma library

// Returns the coverage of the rounded tile and the amount of white light to composite on it.
// The poster pool uses local pixels. The softer app highlight follows normalized icon coordinates.
var shader = [
    "highp vec2 tileLighting(highp vec2 p, highp vec2 size, highp float radius, lowp float focus, bool poster) {",
    "    highp vec2 centre = size * 0.5;",
    "    highp vec2 q = abs(p - centre) - (centre - vec2(radius));",
    "    highp float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;",
    "    highp vec2 signXY = sign(p - centre);",
    "    highp vec2 normal = (q.x > 0.0 && q.y > 0.0) ? normalize(q) * signXY :",
    "        (q.x > q.y ? vec2(signXY.x, 0.0) : vec2(0.0, signXY.y));",
    "    highp float depth = max(0.0, -dist);",
    "    highp float x = p.x / size.x;",
    "    highp float across = abs(x - (normal.y < 0.0 ? 0.47 : 0.50));",
    "    highp float ends = 1.0 - 0.70 * smoothstep(0.18, 0.50, across);",
    "    lowp float side = mix(0.018, 0.035, focus);",
    "    lowp float band = normal.y < 0.0 ? mix(0.19, 0.33, focus) : mix(0.10, 0.20, focus);",
    "    lowp float rim = mix(side, band * ends, normal.y * normal.y);",
    "    lowp float light = rim * (1.0 - smoothstep(0.70, mix(2.35, 2.70, focus), depth));",
    "    if (focus > 0.0) {",
    "        lowp float pool;",
    "        if (poster) {",
    "            highp vec2 delta = (p - vec2(centre.x, -0.02 * size.y)) / (0.48 * size.x);",
    "            highp float r2 = dot(delta, delta);",
    "            pool = 0.18 * (1.0 - smoothstep(0.0, 1.0, r2 * r2)) *",
    "                   (1.0 - 0.12 * smoothstep(0.0, 0.55, r2));",
    "        } else {",
    "            highp vec2 delta = (p / size - vec2(0.37, -0.11)) / vec2(0.30, 0.31);",
    "            pool = 0.158 * exp(-0.5 * (dot(delta, delta) + 0.27 * delta.x * delta.y));",
    "        }",
    "        light += (1.0 - light) * focus * pool;",
    "    }",
    "    return vec2(clamp(0.5 - dist, 0.0, 1.0), clamp(light, 0.0, 1.0));",
    "}"
].join("\n");
