.pragma library

// The original Dock mark entry. Every shelf surface uses these same timings.
var travel = 170;
var slideMs = 990;
var fadeMs = 235;
var fadeCurve = [0.333, 0, 0.667, 0.86, 1, 1];

// Drawer travel measured at a fixed icon. Use elapsed time for both directions.
var drawer = { duration: 1160, curve: [0.0158, 0.01264, 0.03161, 0.05595, 0.04741, 0.102,
        0.07385, 0.17903, 0.10029, 0.40573, 0.12672, 0.5,
        0.15718, 0.60862, 0.18764, 0.69878, 0.2181, 0.75,
        0.26063, 0.82152, 0.30316, 0.87916, 0.34569, 0.9,
        0.45489, 0.9535, 0.56408, 0.98399, 0.67328, 0.99,
        0.78218, 0.996, 0.89109, 1.0, 1.0, 1.0] };

function drawerShadeAt(travel) {
    var t = Math.min(1, Math.max(0, travel));
    return (1 - Math.exp(-3 * t)) / (1 - Math.exp(-3));
}

// The first movement leaves fine detail visible. Reach about 90% of the final
// radius at three quarters of the travel, with a continuous tail in both directions.
var drawerRadius = timingForSamples([0, 0.10, 0.20, 0.36, 0.50, 0.75, 0.90, 1],
                                   [0, 0.005, 0.11, 0.29, 0.48, 0.90, 0.974, 1]);
function drawerFrostAt(travel) {
    return progressAt(drawerRadius, travel);
}

// Within one carousel the boundary crosses the screen while each picture travels about one fifth of it.
var pageTravel = 0.196;
var fractions = [0, 0.01, 0.10, 0.25, 0.50, 0.75, 0.90, 0.95, 0.99, 1];

// Interpolate the measured crossing times with a monotone cubic. Both end speeds are zero.
function timingForSamples(times, values) {
    var end = times.length - 1, duration = times[end], slopes = [0], curve = [];
    for (var i = 1; i < end; i++) {
        var before = (values[i] - values[i - 1]) / (times[i] - times[i - 1]);
        var after = (values[i + 1] - values[i]) / (times[i + 1] - times[i]);
        slopes.push(2 * before * after / (before + after));
    }
    slopes.push(0);
    for (var j = 0; j < end; j++) {
        var third = (times[j + 1] - times[j]) / 3;
        curve.push((times[j] + third) / duration, values[j] + third * slopes[j],
                   (times[j + 1] - third) / duration, values[j + 1] - third * slopes[j + 1],
                   times[j + 1] / duration, values[j + 1]);
    }
    return { duration: duration, curve: curve };
}
function pageTiming(times) {
    return timingForSamples(times, fractions);
}
// Each segment has evenly spaced time controls, so its x coordinate is linear.
function progressAt(timing, time) {
    if (time <= 0) return 0;
    if (time >= 1) return 1;
    var curve = timing.curve, start = 0, value = 0;
    for (var i = 0; i < curve.length; i += 6) {
        var end = curve[i + 4];
        if (time <= end) {
            var u = (time - start) / (end - start), v = 1 - u;
            return v*v*v*value + 3*v*v*u*curve[i+1] + 3*v*u*u*curve[i+3] + u*u*u*curve[i+5];
        }
        start = end;
        value = curve[i + 5];
    }
    return 1;
}
var manualPage = pageTiming([0, 36, 104, 164, 237, 346, 492, 601, 850, 1180]);
// Finish the last strip before reusing its image layer for another manual turn.
var manualPageTail = { duration: 85, curve: [1/3, 0.20, 2/3, 1, 1, 1] };
var automaticPage = pageTiming([0, 60, 176, 276, 414, 602, 778, 900, 1157, 1370]);
var wrapPage = pageTiming([0, 18, 54, 96, 167, 286, 405, 491, 684, 940]);
// In a longer rewind the last poster leaves at full width. The second poster
// crosses briefly before the first one settles with the usual parallax.
var bridgePage = pageTiming([0, 5, 17, 30, 67, 99, 122, 132, 151, 161]);
var landingPage = pageTiming([0, 6, 23, 47, 69, 165, 278, 360, 545, 910]);

// Translate at native scale. Reflect only the exposed edge pixels to fill the viewport.
var sampling = [
    "highp vec2 shelfUV(highp vec2 uv, highp float dx) {",
    "    highp float x = uv.x - dx;",
    "    return vec2(1.0 - abs(1.0 - abs(x)), uv.y);",
    "}",
    "lowp float shelfBlend(highp float x, lowp float fade, highp float edge, highp float dir) {",
    "    return dir == 0.0 ? fade : clamp((x - edge) * dir * 1920.0 + 0.5, 0.0, 1.0);",
    "}"
].join("\n");
