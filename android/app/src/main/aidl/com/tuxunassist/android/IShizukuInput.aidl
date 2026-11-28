package com.tuxunassist.android;

// Input injection service that runs inside Shizuku (shell/root uid).
// Coordinates are absolute pixels, same convention as the accessibility
// dispatch path.
interface IShizukuInput {
    boolean tap(float x, float y);
    boolean swipe(float x1, float y1, float x2, float y2, long durationMs);
    void destroy() = 16777114;
}
