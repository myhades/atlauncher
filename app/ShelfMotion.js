.pragma library

// Both the screen and the glass sample the moving picture in the same coordinate system.
var sampling = [
    "highp vec2 shelfUV(highp vec2 uv, highp float dx) {",
    "    return vec2(0.5) + (uv - vec2(0.5) - vec2(dx, 0.0)) / (1.0 + 2.0 * abs(dx));",
    "}",
    "lowp float shelfAlpha(lowp float progress, highp float x, highp float direction) {",
    "    return progress + direction * (x - 0.5) * 0.8 * progress * (1.0 - progress);",
    "}"
].join("\n");
