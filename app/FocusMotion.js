.pragma library

// Poster card focus.
var enterMs = 245;
var enterCurve = [0.10, 0.04, 0.27, 1.08, 0.48, 1.07, 0.65, 1.06, 0.76, 1, 1, 1];
var leaveMs = 280;
var leaveCurve = [0.25, 0.31, 0.27, 0.94, 1, 1];

// Tile width fitted to the simulator's moving left/right edges at 1080p.
// The incoming tile overshoots once. The outgoing tile settles without bouncing.
function tileProgress(gaining, ms) {
    var t = ms / 1000;
    if (gaining) {
        if (ms >= 340) return 1;
        var decay = 19.46, frequency = 23.90;
        return 1 - Math.exp(-decay * t) * (Math.cos(frequency * t) + decay / frequency * Math.sin(frequency * t));
    }
    if (ms >= 420) return 1;
    var slow = 14.66, fast = 44.55;
    return 1 - (fast * Math.exp(-slow * t) - slow * Math.exp(-fast * t)) / (fast - slow);
}
