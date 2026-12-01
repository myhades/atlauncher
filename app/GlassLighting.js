.pragma library

// Shared lighting on the curved edge. Depth is measured in design pixels inwards.
var shader = [
    "const highp float glassLipDepth = 7.0;",
    "highp vec2 glassNormal(highp vec2 q, highp vec2 signXY) {",
    "    if (q.x > 0.0 && q.y > 0.0) return normalize(q) * signXY;",
    "    return q.x > q.y ? vec2(signXY.x, 0.0) : vec2(0.0, signXY.y);",
    "}",
    "highp float glassBend(highp float depth, highp float band, highp float bend) {",
    "    highp float slope = clamp(1.0 - depth / max(band, 0.01), 0.0, 1.0);",
    "    return bend * slope * slope;",
    "}",
    // A thin clear lip carries the local transmitted colour through the frosted body.
    // Change its exposure with the surface normal; compress highlights per channel.
    "mediump vec3 glassRim(mediump vec3 body, mediump vec3 transmitted, highp vec2 normal, highp float depth) {",
    "    highp float facing = dot(normal, vec2(-0.707107));",
    "    mediump float direction = 0.22 + (facing > 0.0 ? 0.78 : 0.36) * facing * facing;",
    "    mediump float lip = 1.0 - smoothstep(0.35, 2.65, depth);",
    "    mediump float shoulder = 1.0 - smoothstep(0.0, glassLipDepth, depth);",
    "    mediump vec3 tint = mix(body, transmitted, 0.78);",
    "    mediump vec3 exposed = tint * 1.55 / (1.0 + 0.55 * tint);",
    "    exposed += 0.025 * (1.0 - exposed);",
    "    return mix(body, exposed, direction * (0.84 * lip + 0.16 * shoulder));",
    "}"
].join("\n");
