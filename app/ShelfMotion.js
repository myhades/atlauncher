.pragma library

// The original Dock mark entry. Every shelf surface uses these same timings.
var travel = 170;
var slideMs = 990;
var fadeMs = 235;
var fadeCurve = [0.333, 0, 0.667, 0.86, 1, 1];

// Translate at native scale. Reflect only the exposed edge pixels to fill the viewport.
var sampling = [
    "highp vec2 shelfUV(highp vec2 uv, highp float dx) {",
    "    highp float x = uv.x - dx;",
    "    return vec2(1.0 - abs(1.0 - abs(x)), uv.y);",
    "}"
].join("\n");
