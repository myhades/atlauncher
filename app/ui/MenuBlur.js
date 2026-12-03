.pragma library

// A separable Gaussian. Each filtered lookup combines two adjacent texels using bilinear interpolation.
function buildKernel(radius, sigma) {
    var weights = [], sum = 0, i;
    for (i = 0; i <= radius; ++i) {
        var w = Math.exp(-0.5 * i * i / (sigma * sigma));
        weights.push(w);
        sum += i === 0 ? w : 2 * w;
    }
    var lines = ["lowp vec3 blurMenu(highp vec2 uv, highp vec2 axis) {",
                 "    mediump vec3 c = texture2D(source, uv).rgb * " + (weights[0] / sum).toFixed(8) + ";"];
    for (i = 1; i < radius; i += 2) {
        var pair = weights[i] + weights[i + 1];
        var offset = (i + weights[i + 1] / pair).toFixed(6);
        lines.push("    c += (texture2D(source, uv + axis * " + offset + ").rgb +" +
                   " texture2D(source, uv - axis * " + offset + ").rgb) * " + (pair / sum).toFixed(8) + ";");
    }
    lines.push("    return c;", "}");
    return lines.join("\n");
}
var shader = buildKernel(14, 5.8);
var dialogShader = buildKernel(34, 13.5);
