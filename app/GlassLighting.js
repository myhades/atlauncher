.pragma library

// Shared lighting on the curved edge. Depth is measured in design pixels inwards.
var shader = [
    "const highp float glassLipDepth = 7.0;",
    "const highp float panelRimTrim = 1.0;",
    "highp vec2 glassNormal(highp vec2 q, highp vec2 signXY) {",
    "    if (q.x > 0.0 && q.y > 0.0) return normalize(q) * signXY;",
    "    return q.x > q.y ? vec2(signXY.x, 0.0) : vec2(0.0, signXY.y);",
    "}",
    "highp float glassBend(highp float depth, highp float band, highp float bend) {",
    "    highp float t = clamp(depth / max(band, 0.01), 0.0, 1.0);",
    "    return bend * (1.0 - t) * (1.0 - t) / (1.0 + 1.4 * t);",
    "}",
    // A thin clear lip carries the local transmitted colour through the frosted body.
    // Change its exposure with the surface normal; compress highlights per channel.
    "mediump vec3 glassRim(mediump vec3 body, mediump vec3 transmitted, highp vec2 normal, highp float depth, highp float trim) {",
    "    highp float facing = dot(normal, vec2(-0.48, -0.87727));",
    "    mediump float direction = 0.24 + 0.72 * max(facing, 0.0) + 0.14 * max(-facing, 0.0);",
    "    mediump float lip = 1.0 - smoothstep(0.1, 3.8 - trim, depth);",
    "    mediump float shoulder = 1.0 - smoothstep(0.0, glassLipDepth - trim, depth);",
    "    mediump vec3 tint = mix(body, transmitted, 0.90);",
    "    mediump vec3 exposed = tint * 2.9 / (1.0 + 1.9 * tint);",
    "    exposed += 0.18 * (1.0 - exposed);",
    "    mediump vec3 edge = mix(body, exposed, direction * (0.78 * lip + 0.22 * shoulder));",
    // Soft reflected light spans the bevel beyond the clear, brighter outer lip.
    "    mediump vec3 bounce = 0.07 + 0.32 * sqrt(max(tint, vec3(0.0)));",
    "    edge += (1.0 - edge) * bounce * shoulder * direction;",
    // Channel-wise exposure alone washes chroma out of warm and cool reflections.
    "    mediump float luma = dot(tint, vec3(0.2126, 0.7152, 0.0722));",
    "    mediump vec3 radiance = 2.3 * (tint - vec3(luma)) + 0.13 * smoothstep(0.28, 0.65, luma);",
    "    return clamp(edge + direction * lip * radiance, 0.0, 1.0);",
    "}",
    // Tint the result in the caller so that reflected light passes through the smoked glass too.
    "mediump vec3 panelGlass(mediump vec3 ground, sampler2D sharp, highp vec2 uv, highp vec2 normal, highp float depth) {",
    "    if (depth >= glassLipDepth - panelRimTrim) return ground;",
    "    return glassRim(ground, texture2D(sharp, uv).rgb, normal, depth, panelRimTrim);",
    "}"
].join("\n");
