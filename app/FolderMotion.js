.pragma library

// Elapsed milliseconds and normalized travel, measured from stationary app edges.
var opening = [[0,0],[25,.03],[43,.10],[77,.25],[132,.50],[196,.75],[256,.90],[347,.97],[425,1]];
var closing = [[0,0],[25,.03],[56,.10],[98,.25],[148,.50],[206,.75],[267,.90],[321,.97],[420,1]];
var titleGain = [[0,0],[8,.03],[12,.10],[19,.25],[31,.5],[45,.75],[68,.9],[89,.97],[133,1]];
var titleLoss = [[0,0],[18,.03],[57,.10],[104,.25],[173,.5],[265,.75],[348,.9],[415,.97],[475,1]];
var paging = [[0,0],[45,.025],[80,.08],[124,.21],[177,.39],[210,.51],[260,.65],
              [343,.80],[433,.895],[575,.973],[690,.993],[780,1]];

function secant(a, b) { return (b[1] - a[1]) / (b[0] - a[0]); }
function tangent(points, i) {
    if (i === 0 || i === points.length - 1) return 0;
    var a = secant(points[i - 1], points[i]), b = secant(points[i], points[i + 1]);
    return 2 * a * b / (a + b);
}
function progress(points, ms) {
    if (ms <= 0) return 0;
    for (var i = 1; i < points.length; i++) {
        var a = points[i - 1], b = points[i];
        if (ms > b[0]) continue;
        var dt = b[0] - a[0], t = (ms - a[0]) / dt, inv = 1 - t;
        return a[1] * (1 + 2*t) * inv*inv + b[1] * (3 - 2*t) * t*t +
               dt * t * inv * (inv * tangent(points, i - 1) - t * tangent(points, i));
    }
    return 1;
}
