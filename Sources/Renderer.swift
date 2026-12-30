import AppKit
import Metal
import QuartzCore

private let shaderSource = """
#include <metal_stdlib>
using namespace metal;
struct Prim { float4 a, b, sh, up, info; };
struct U { float4 view, headC, headF, headL, headU, fur, fur2, eye, pupil, outline, line, inner, acc, p1, p2, p3; };
struct V { float4 pos [[position]]; };
vertex V vs(uint i [[vertex_id]]) { float2 p = float2((i << 1) & 2, i & 2); V o; o.pos = float4(p * 2 - 1, 0, 1); return o; }

static float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
// Exact distance to a capsule whose ends have different radii.
static float cone(float2 p, float2 a, float2 b, float ra, float rb) {
    float2 ba = b - a; float l2 = dot(ba, ba), dr = ra - rb;
    if (l2 <= dr * dr + 1e-4) return min(length(p - a) - ra, length(p - b) - rb);
    float l = sqrt(l2); float2 d = ba / l, q = p - a; float2 w = float2(abs(cross2(d, q)), dot(d, q));
    float s = dr / l, c = sqrt(1 - s * s), k = dot(w, float2(-s, c));
    if (k < 0) return length(w) - ra;
    if (k > c * l) return length(w - float2(0, l)) - rb;
    return dot(w, float2(c, s)) - ra;
}
// Return the distance, position along the ear and local radius. The arc
// centred at (-cx, cy) meets both round ends tangentially in ear space.
static float3 earArc(float2 p, float4 a, float4 b) {
    float2 axis = b.xy - a.xy, q = p - a.xy;
    float len = length(axis), dr = a.w - b.w;
    if (len <= dr + .001) return float3(length(q) - a.w, 0, a.w);
    float span = 1.5 * len;
    float cy = .5 * (len - dr * (2 * span + dr) / len);
    float cx = sqrt(span * span - cy * cy);
    float x = abs(cross2(axis, q)) / len, y = dot(axis, q) / len;
    // The ray from the arc centre through p meets the ear axis at h.
    float h = clamp((cx * y + cy * x) / (cx + x), 0.0, len);
    float r = a.w + span - length(float2(cx, cy - h));
    return float3(length(float2(x, y - h)) - r, h / len, r);
}
static float smin(float a, float b, float k) { if (k < .01) return min(a, b); float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * .25; }
static float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
static float hash(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }

// The dark crown comes down in points above the eyes. Work in head space so
// the stripes, chin and whiskers stay put when the cat looks around.
static float3 lynxFur(float3 fur, float3 stripe, int part, float t, float f, float x, float y, float aa) {
    float3 cream = float3(1, .918, .786);
    if (part == 2) {
        float fringe = min(.14 + 2.45 * x, .23 + 2.65 * abs(x - .13));
        float crown = min(.61 - .55 * x * x, fringe) - .36 * (1 - smoothstep(.25, .85, f));
        float temple = smoothstep(.48, .90, x);
        float cheek = y + .35 - .65 * (x - .45) * (x - .45);
        float bands = cover(min(abs(cheek), abs(cheek - .22)) - .065, aa) * temple;
        float3 col = mix(fur, stripe, .36 * bands + .16 * temple);
        float lock = length(float2((x - .29 - .1 * y) * 2.8, y - .46)) - .20;
        col = mix(col, stripe, .85 * cover(lock, aa));
        col = mix(col, stripe, (.98 - .55 * temple) * smoothstep(-aa, aa + .045 + .10 * temple, y - crown));
        col = mix(col, stripe, smoothstep(.40, .88, y) * .75);
        return col;
    }
    if (part == 8) return mix(stripe, fur, .34 + .28 * t);
    if (part == 9) return mix(mix(stripe, fur, smoothstep(-.2, .45, t)), cream, smoothstep(.32, .77, t));
    return mix(fur, stripe, part == 7 ? .0 : .12 * (1 - t));
}

// 蓝色阿比以暖棕色为底，冷灰色从额头和背部向毛尖渐深。
static float3 blueAbyFur(float3 fur, float3 slate, int part, float t, float dorsal, float f, float x, float y) {
    float3 beige = float3(.91, .70, .50);
    if (part == 2) {
        float front = smoothstep(.02, .60, f);
        float brow = length(float2(x - .43, (y - .04) * 1.12));
        float warmth = .78 * (1 - smoothstep(.16, .50, brow));
        warmth = max(warmth, .95 * (1 - smoothstep(-.51, .22, y + .20 * x)));
        float3 col = mix(fur, beige, warmth * front);
        float fringe = min(.12 + 2.15 * x, .28 + 1.8 * abs(x - .20));
        float crown = min(.58 - .48 * x * x, fringe) - .38 * (1 - front);
        float cap = smoothstep(-.02, .14, y - crown) * (1 - .38 * smoothstep(.52, .88, x));
        float cheek = y + .19 - .46 * (x - .64);
        float bands = (1 - smoothstep(.015, .11, min(abs(cheek), abs(cheek + .18)))) * smoothstep(.55, .76, x);
        float ticking = .50 + .37 * smoothstep(.26, .97, y);
        return mix(col, slate, ticking * cap + .43 * bands * front);
    }
    if (part == 8) return mix(fur, slate, .18 + .60 * smoothstep(.32, .96, t));
    if (part == 9) return mix(fur, slate, .16 + .84 * smoothstep(.45, .96, t));
    if (part <= 1) return mix(mix(beige, fur, smoothstep(-.85, .32, dorsal)), slate, .64 * smoothstep(.10, .96, dorsal));
    return mix(fur, beige, part == 7 ? .70 : .12 + .58 * t);
}

static float3 muzzleFur(float3 col, float x, float y, float aa) {
    float3 cream = float3(1, .918, .786);
    float muzzle = length(float2(x - .15, (y + .50) * 1.08)) - .29;
    col = mix(col, cream, cover(min(muzzle, length(float2(x, y + .58)) - .29), aa));
    float w = y + .42 + .36 * (x - .55) * (x - .55);
    float hairs = min(abs(w - .12 * x), min(abs(w + .07 * x), abs(w + .30 * x)));
    return mix(col, cream, cover(hairs - .014, aa) * smoothstep(.25, .48, x));
}

\(garmentShader)
\(printedVestShader)
\(stripedCamiShader)
\(mintSweatshirtShader)
\(anchorSweatshirtShader)
\(sweatshirtShader)
\(furBallShader)

static float4 shade(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s;
    float2 p = float2(at.x, u.view.y - at.y) / s;
    int pat = int(u.p1.x);
    bool blueAby = pat == 9;
    bool lynx = (pat == 8 || blueAby) && u.p3.z == 0;
    float faceHeight = lynx ? .88 : 1.0;
    float2 hq = (p - u.headC.xy) / u.headC.w;
    float2 headP = p;
    if (lynx) {
        // Compress along the head's own vertical axis, anchored near the collar.
        // Above the crown the ears move with the head without getting shorter.
        float2 up = u.headU.xy;
        float anchor = .58;
        hq += up * min((dot(hq, up) + anchor) / faceHeight, 1.0 + anchor) * (1.0 - faceHeight);
        // Taper only the lower outline, leaving the muzzle and eyes centred as the head turns.
        float x = abs(cross2(up, hq - .24 * u.headF.xy));
        float taper = .28 * x * smoothstep(.42, .90, -dot(hq, up)) * smoothstep(.15, .85, u.headF.z);
        headP = u.headC.xy + (hq - up * taper) * u.headC.w;
    }
    int n = int(u.view.z), furBallIndex = -1;
    float D = 1e3, best = -1e4, nearest = 1e3, S = 1e3, dh = 1e3, headZ = -1e4, dl = 1e3, legZ = -1e4;
    float dEar = 1e3, dEar2 = 1e3, contact = 1e3; int win = 0, near = 0; float wt = 0, nt = 0; float3 nrm = float3(0, 0, 1);
    for (int i = 0; i < n; i++) {
        constant Prim &q = pr[i];
        int part = int(q.info.x);
        // The shadow lies on the ground, so it is as squashed as the ground is.
        float2 gy = float2(1, 2.1); float ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85);
        S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds);
        if (part == 15) { furBallIndex = i; continue; }
        float2 pt = part == 2 || part == 8 ? headP : p;
        float d, t, r;
        if (lynx && part == 8) {
            float3 ear = earArc(pt, q.a, q.b);
            d = ear.x; t = ear.y; r = ear.z;
        } else {
            d = cone(pt, q.a.xy, q.b.xy, q.a.w, q.b.w);
            float2 ba = q.b.xy - q.a.xy;
            t = clamp(dot(pt - q.a.xy, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0);
            r = mix(q.a.w, q.b.w, t);
        }
        D = smin(D, d, q.up.w);
        float z = mix(q.a.z, q.b.z, t);
        if (d < nearest) { nearest = d; near = i; nt = t; }
        if (d < 0) {
            float2 off = pt - mix(q.a.xy, q.b.xy, t); float h = sqrt(max(r * r - dot(off, off), 0.0));
            float zz = z + h;
            if (zz > best) { best = zz; win = i; wt = t; nrm = float3(off, h) / r; }
        }
        if (part == 2) { if (d < dh) { dh = d; headZ = z; } }
        if ((part == 4 || part == 6) && d > 0 && d < dl) { dl = d; legZ = z; }
        if (part == 8) { if (q.info.w > 0) dEar = min(dEar, d); else dEar2 = min(dEar2, d); }
    }
    if (best < -9e3) { win = near; wt = nt; }
    constant Prim &w = pr[win];
    int part = int(w.info.x);
    float T = mix(w.info.y, w.info.z, wt), dorsal = dot(nrm, w.up.xyz);
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz;
    float hh = 1 - dot(hq, hq);
    float3 hv = float3(hq, sqrt(max(hh, 0.0)));
    float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);
    bool isHead = part == 2 || part == 12;
    bool colorblock = u.p3.w == 4;
    bool suit = pat == 6 || pat == 7;

    float3 col = u.fur.rgb; float m = 0;
    if (part <= 9 || part == 12) {
        if (pat == 1) {
            float wv = .04 * sin(dorsal * 5);
            if (part == 0 || part == 1) { float b = abs(fract((T + (part == 1 ? .1 : 0.0) + wv) * 3.4) - .5) * 2; m = smoothstep(0.0, .12, b - mix(1.02, .60, clamp(dorsal * .75 + .55, 0.0, 1.0))); }
            else if (part == 9) { float b = abs(fract(T * 5.5) - .5) * 2; m = smoothstep(.0, .15, b - .5); }
            else if (part >= 3 && part <= 6) { float b = abs(fract(T * 4 + .2) - .5) * 2; m = smoothstep(.0, .15, b - .72) * step(.2, T); }
            else if (part == 2 && hh > 0) {
                float a = max(0.0, 1 - smoothstep(.35, .95, uu));
                for (int k = -1; k <= 1; k++) { float len = k == 0 ? .30 : .42; m = max(m, (1 - smoothstep(.03, .065, abs(l - k * .2))) * smoothstep(len, len + .08, uu)); }
                if (abs(l) > .72) m = max(m, 1 - smoothstep(.03, .06, min(abs(uu - .02), abs(uu + .24))));
                (void)a;
            }
        } else if (pat == 2) {
            if (part == 0) m = smoothstep(.12, .2, -dorsal - .1);
            if (part == 1) m = smoothstep(.0, .1, -dorsal - .15);
            if (part == 7) m = 1;
            if (part == 4 || part == 6) m = smoothstep(.72, .76, T);
            if (part == 9) m = smoothstep(.74, .76, T);
            if (part == 2 && hh > 0 && f > 0) m = max(smoothstep(.0, .06, .50 - length(float2(l * .95, uu + .52))), smoothstep(0.0, .03, .10 - abs(l) - max(0.0, uu) * .12) * step(uu, .7) * step(-.5, uu) * (u.p3.z == 1 ? 0.0 : 1.0));
            if (part == 12) m = step(dorsal, .25);
        } else if (pat == 3) {
            if (part == 0) m = step(.42, sin(T * 6.5 + 1.2) * .7 + dorsal * .75);
            if (part == 2 && hh > 0) m = step(.0, l * 1.1 + uu * .55 - .28 + .06 * sin(uu * 9));
            if (part == 8) m = w.info.w > 0 ? 1 : 0;
            if (part == 9) m = step(.35, T);
            if (part == 5) m = step(T, .3);
            if (u.p3.z == 4 && part == 8) m = 1;
        } else if (pat == 4) {
            if (part >= 7 && part <= 9) m = 1;
            if (part == 4 || part == 6) m = smoothstep(.45, 1.0, T);
            if (part == 2 && hh > 0) m = 1 - smoothstep(.45, .95, length(float2(l, uu + .22)) + (f < 0 ? 1.0 : 0.0));
            if (part == 12) m = 1;
        } else if (pat == 5) {
            float2 g = part == 2 ? float2(l, uu) * 2.6 + 7 : float2(T * 4 + part * 3.1, dorsal * 2.1 + 9);
            float2 c = floor(g), o = fract(g) - .5; float r = hash(c);
            m = r > .3 ? 1 - smoothstep(.2, .28, length(o - (r - .5) * .3)) : 0;
            if (part == 2 && f > .3 && uu < .25) m = 0;
            if (part == 7) m = 0;
        } else if (pat == 8 || blueAby) {
            if (part == 9 && best > -9e3) {                                   // project onto the tail's tangent across segment joints
                float3 axis = w.b.xyz - w.a.xyz;
                T = mix(w.info.y, w.info.z, dot(float3(p, best) - w.a.xyz, axis) / max(dot(axis, axis), .001));
            }
            col = blueAby ? blueAbyFur(col, u.fur2.rgb, part, T, dorsal, f, abs(l), uu)
                          : lynxFur(col, u.fur2.rgb, part, T, f, abs(l), uu, aa / u.headC.w);
            if (part == 2 && f > 0) col = muzzleFur(col, abs(l), uu, aa / u.headC.w);
        } else if (suit) {                                                     // hero suit
            if (part <= 1 || (part >= 3 && part <= 7)) m = 1;
            if (part == 2 && hh > 0 && f > 0) {
                float se = aa / u.headC.w;
                if (pat == 6) m = cover(max(abs(uu - .03) - .27 + .10 * abs(l) - .05 * smoothstep(.12, .0, abs(l)), abs(l) - .93), se * 1.5);   // eye mask
                else m = 1 - cover(length(float2(l * .92, uu + .62)) - .46, se * 1.5);                       // hood, open around the mouth
            } else if (part == 2 && pat == 7) m = 1;
            if (part == 2 && pat == 6 && hh > 0 && f <= 0) m = 1 - smoothstep(.08, .12, abs(uu - .03));       // the mask's band goes round
            if (part == 8 && pat == 7) m = 1;
        }
        col = mix(col, u.fur2.rgb, clamp(m, 0.0, 1.0));
        if (suit) {                                                            // boots and belt in the cape's colour
            float ac = part == 7 ? 1.0 : (part == 4 || part == 6) ? smoothstep(.70, .74, T) : part == 0 ? 1 - smoothstep(.055, .075, abs(T - .30)) : 0.0;
            col = mix(col, u.acc.rgb, ac);
        }
        if (u.p3.z == 1 && part == 7 && !suit) col = u.inner.rgb;             // fox socks
        if (u.p3.z == 3 && part == 12) col = u.fur2.rgb;                       // bear muzzle
        if (part == 8 && u.p3.z != 4) {                                        // inside of the ear
            float d = w.info.w > 0 ? dEar : dEar2, low = u.p3.z == 3 ? 1.0 : smoothstep(.12, .5, T);
            col = mix(col, u.inner.rgb, cover(d + (lynx ? 1.8 : 2.9), aa * 2) * smoothstep(.15, .4, vF.z) * low);
            if (lynx && best > -9e3) {
                float3 ear = (float3(headP, best) - u.headC.xyz) / u.headC.w;
                float x = abs(dot(ear, vL)), y = dot(ear, vU);
                float tufts = .86 - .24 * abs(fract((y - .38 * x) * 7.5) - .5);
                float tuft = cover(x - tufts, aa / u.headC.w) * smoothstep(.54, .71, y) * (1 - smoothstep(.91, 1.05, y));
                col = mix(col, float3(1, .84, .62), tuft * smoothstep(.42, .75, vF.z));
            }
        }
        if (u.p3.w == 1) {                                                     // varsity jacket
            if (part == 0 || part == 1) {
                float3 fabric = float3(1, .927, .80) * (.91 + .09 * nrm.z);
                if (part == 1 && w.info.w == 1) fabric *= .78 + .22 * smoothstep(.025, .085, abs(dorsal + .14));
                if (part == 0) fabric = mix(u.acc.rgb * .87, fabric, smoothstep(.19, .22, T));
                col = mix(col, fabric, part == 0 ? smoothstep(.07, .11, T) : 1.0);
            } else if (part == 3 || part == 4) {
                float cuff = smoothstep(.46, .50, T);
                float3 sleeve = u.acc.rgb * (.79 + .21 * nrm.z - .14 * cuff);
                sleeve *= 1 - .27 * smoothstep(.61, .65, T);
                col = mix(sleeve, col, smoothstep(.65, .69, T));
            }
        }
    } else if (part == 10) col = u.acc.rgb * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    else if (part == 11) col = float3(.985, .98, .96) * mix(.9, 1.0, clamp(nrm.y + .8, 0.0, 1.0));
    else if (part == 13 && colorblock) {
        float rim = cover(abs(nrm.z - .59) - .085, .22 + aa * .2);
        col = float3(.54, .347, .175) * (.46 + .57 * smoothstep(.35, .75, nrm.z) + nrm.y * .24);
        col += float3(.58, .43, .24) * rim * (.58 + .50 * nrm.y);
    } else if (part == 13) col = float3(.59, .36, .21) * (.56 + .44 * smoothstep(.5, .75, nrm.z) + .14 * nrm.y);

    bool clothed = (u.p3.w >= 2 && part <= 1) || (colorblock && part == 10);
    bool sweatshirt = u.p3.w == 7 || u.p3.w == 8;
    float3 pos = float3(p, best > -9e3 ? best : mix(w.a.z, w.b.z, wt));
    if (clothed) {
        GarmentFit fit = fitGarment(pos, pr[0], pr[1], aa);
        if (u.p3.w == 2) col = fleeceVest(col, u.acc.rgb, fit, aa);
        else if (u.p3.w == 3) col = floralKnit(col, u.acc.rgb, fit, aa);
        else if (colorblock) col = colorblockBody(col, u.acc.rgb, fit, aa);
        else if (u.p3.w == 5) col = printedVest(col, u.acc.rgb, fit);
        else if (u.p3.w == 6) col = stripedCami(col, u.acc.rgb, fit);
        else if (sweatshirt) {
            float neckTilt = dot(normalize(pr[1].b.xyz - pr[0].b.xyz), pr[0].up.xyz);
            col = sweatshirtBody(col, u.acc.rgb, fit, neckTilt, u.p3.w == 8);
        }
    } else if ((u.p3.w == 3 || colorblock || sweatshirt) && (part == 3 || part == 4)) {
        // 每条前腿依次存放上臂和下臂，短袖沿上臂定位，夹克和卫衣沿下臂定位。
        int upper = part == 3 ? win : win - 1;
        SleeveFit fit = fitSleeve(pos, pr[u.p3.w == 3 ? upper : upper + 1], pr[0]);
        if (u.p3.w == 3) col = knitSleeve(col, u.acc.rgb, fit, aa);
        else if (colorblock) col = colorblockSleeve(col, u.acc.rgb, fit, aa);
        else {
            col = sweatshirtSleeve(col, u.acc.rgb, fit, aa);
            // 罗纹沿袖筒受光，避免肘部接缝在袖口上投出第二道暗边。
            float cuff = smoothstep(-.10, .18, fit.along) * (1 - smoothstep(.62, .72, fit.along));
            nrm.z = mix(nrm.z, fit.normal.z, cuff);
        }
    }

    // Gently darker towards the ground, which gives light coats some volume
    col *= mix(float3(.945, .925, .90), float3(1), smoothstep(-3.0, -.6, (p.y - u.headC.y) / u.headC.w));

    // Soft crease where the head or a leg overlaps the body
    if (!isHead && part != 8 && part < 10 && headZ > best && dh > 0) col = mix(col, u.line.rgb, cover(abs(dh - .5) - .3, aa) * .85 * smoothstep(.12, .4, vF.z) * smoothstep(-.35, .75, dot(normalize(p - u.headC.xy), normalize(float2(-vF.x, -.45)))));
    if (part < 8 && !isHead && legZ + 2 > best && dl < 2) col = mix(col, u.line.rgb, cover(abs(dl - .4) - .25, aa) * .55);
    if (lynx) {
        float roundness = smoothstep(.0, .65, nrm.z);
        if (clothed) roundness = mix(roundness, smoothstep(0.0, 4.0, -D), .60);
        col *= .82 + .18 * roundness;
        if (part == 4 || part == 6 || part == 7) col *= .78 + .22 * smoothstep(.34, .77, nrm.z);
        if (isHead) col = mix(col, u.fur2.rgb * .62, cover(-dh - .85, aa) * smoothstep(.32, .75, -uu));
        col = mix(col, u.fur2.rgb * .65, cover(-D - min(1.05, u.p1.y * .5), aa));
    }

    // Face
    if (isHead && hh > 0 && f > 0) {
        float es = .245 * u.p2.w, ex = .43;
        float2 e = float2(abs(l) - ex, (uu - .03) * faceHeight) / es;
        float fw = max(aa / u.headC.w / es * 1.1 / max(.3, abs(f)), .02);
        if (abs(l) < 1) {
            int mode = int(u.p1.z); float open = u.p1.w;
            if (mode == 0 && open < .25) mode = 2;
            if (mode == 0 && lynx) {                                           // sloping lids, golden iris and oval pupil
                float2 g = float2(e.x, (e.y - .04 * e.x) / mix(.28, .85, open));
                float lid = g.y + .54 * g.x * g.x - .93;
                float rim = length(float2(g.x, .94 * abs(g.y) + .08)) - 1;
                float eye = -smin(-lid, -rim, .12);
                col = mix(col, u.pupil.rgb, cover(eye - .08, fw));
                float3 iris = u.eye.rgb * (1.08 - .40 * smoothstep(-.25, .62, g.y));
                float pupil = length(float2(g.x * 1.30, (g.y - .12) * .90)) - u.p3.y;
                iris = mix(iris, u.pupil.rgb, cover(pupil, fw));
                col = mix(col, iris, cover(max(eye + .09, lid + .18), fw));
                col = mix(col, float3(1), cover(length(g - float2(.23 * sign(l), .23)) - .16, fw));
            } else if (mode == 0) {
                float2 g = float2(e.x, e.y / mix(.4, 1.0, open)); float r = length(g);
                col = mix(col, u.eye.rgb, cover(r - 1, fw));
                col = mix(col, u.pupil.rgb, cover(r - u.p3.y, fw));
                float gl = u.p3.y > .8 ? .24 : .15;                              // a glint, on the same side in both eyes
                col = mix(col, float3(1), cover(length(g - float2(-.24, .30)) - gl, fw));
            } else {
                bool iris = mode == 3 || (dot(abs(u.eye.rgb - u.fur.rgb), float3(1)) > .5 && u.p3.y < .8);
                float3 ec = !lynx && iris ? u.eye.rgb : u.pupil.rgb;
                if (dot(abs(ec - u.fur.rgb), float3(1)) < .3) ec = u.eye.rgb;
                if (mode == 3) {
                    float r = length(e), a = atan2(e.y, e.x) / 6.28318 * (l > 0 ? 1 : -1);
                    float sp = abs(fract(r * 2.1 - a - u.view.w * 1.5) - .5) * 2;
                    col = mix(col, ec, cover(r - 1.05, fw) * smoothstep(.35, .6, sp));
                } else {
                    float sg = mode == 1 ? 1 : -1; float2 g = float2(e.x, (e.y * sg + .45));
                    float arc = max(abs(length(g) - 1) - .17, -(g.y - .25));
                    col = mix(col, ec, cover(arc, fw));
                }
            }
        }
        float fa = aa / u.headC.w * 1.2;
        if (lynx && u.p2.z > 0) {
            float nose = -smin(-uu - .25, uu + .40 - abs(l), .075);
            float lip = cone(float2(abs(l), uu), float2(0, -.50), float2(.14, -.56), .024, .012);
            if (u.p2.x <= .03) col = mix(col, u.pupil.rgb, cover(min(lip, max(abs(l) - .02, abs(uu + .43) - .08)), fa));
            col = mix(col, u.pupil.rgb, cover(nose - .014, fa));
            col = mix(col, blueAby ? float3(.73, .43, .43) : float3(.66, .34, .22), cover(nose + .025, fa));
        }
        if (u.p2.x > .03) {                                                     // open mouth
            float k = u.p2.x; float2 g = float2(l, uu + .42);
            float mth = max(length(g / float2(.20, .30 * k)) - 1, (g.y - .12 * k) / .2) * .2;
            col = mix(col, float3(.66, .13, .18), cover(mth, fa));
            col = mix(col, float3(.95, .50, .52), cover(max(mth, (length((g + float2(0, .22 * k)) / float2(.13, .12)) - 1) * .12), fa));
            float tooth = max(abs(abs(l) - .09) - .035 * clamp((g.y + .02) / (.12 * k) , 0.0, 1.0), -g.y - .02);
            col = mix(col, float3(1), cover(max(tooth, mth), fa) * step(.4, k));
        }
        if (u.p2.y >= 0) {                                                      // loading spinner on the forehead
            float2 g = float2(l, uu - .52); float r = length(g), a = atan2(g.x, g.y) / 6.28318;
            float cell = floor(a * 8 + .5), ca = cell / 8 * 6.28318; float2 c = float2(sin(ca), cos(ca)) * .155;
            float on = fract(cell / 8 - u.p2.y);
            float3 sc = dot(lynx ? u.fur2.rgb : u.fur.rgb, float3(.33)) > .5 ? float3(.1) : float3(1);
            col = mix(col, sc, cover(length(g - c) - .036, fa) * mix(.15, 1.0, on * on) * step(r, .3));
        }
    }
    if (!lynx && (u.p2.z > 0 || u.p3.z == 1 || u.p3.z == 4) && isHead && vF.z > -.25) { // nose, sits on the muzzle tip
        float reach = u.p3.z == 1 ? 1.34 : (u.p3.z == 4 ? 1.36 : (u.p3.z == 3 ? 1.12 : .97));
        float2 c = u.headC.xy + (vF.xy * reach - vU.xy * (reach > 1.05 ? .24 : .26)) * u.headC.w;
        float2 g = (p - c) / u.headC.w; float3 nc = reach > 1.05 ? float3(.1, .07, .07) : float3(.93, .50, .55);
        float w2 = (reach > 1.05 ? .15 : .085) * max(.55, abs(vF.z)), h2 = reach > 1.05 ? .11 : .06;
        col = mix(col, nc, cover((length(g / float2(w2, h2)) - 1) * h2, aa / u.headC.w));
    }

    // 黑塑料棒与身体共用深度和投影，细高光沿圆柱延伸。
    if (part == 14) {
        float shine = smoothstep(.91, 1.0, dot(nrm, float3(-.24, .32, .9165)));
        col = float3(.048, .05, .06) + .042 * nrm.z + .18 * shine;
    }
    float inside = cover(D, aa), ow = part == 14 ? min(u.p1.y, w.a.w * .45) : u.p1.y, rim = cover(D - ow, aa);
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact));
    float halo = .10 * smoothstep(ow + 3.5, ow, D);                             // keeps the white edge readable on white pages
    float4 c = float4(0, 0, 0, max(shadow, halo));
    c = c * (1 - rim) + float4(u.outline.rgb, 1) * rim;
    c = c * (1 - inside) + float4(col, 1) * inside;
    if (furBallIndex >= 0) c = drawFurBall(c, p, pr[furBallIndex], best, aa);
    return c;
}
// Coat markings have hard edges, so pixels where the colour changes are drawn from four samples.
fragment float4 fs(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = shade(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    // 保留四个采样点，避免编译器为每个点复制整套服装着色逻辑。
    const float2 offsets[] = {float2(-.125, -.375), float2(.375, -.125), float2(-.375, .125), float2(.125, .375)};
    float4 sum = float4(0);
    #pragma clang loop unroll(disable)
    for (int i = 0; i < 4; ++i) sum += shade(in.pos.xy + offsets[i], u, pr);
    return sum * .25;
}
"""

final class Renderer {
    static let shared = Renderer()
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipe: MTLRenderPipelineState

    private init() {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else { fatalError("Metal is not available on this Mac") }
        device = d; queue = q
        do {
            let lib = try d.makeLibrary(source: shaderSource, options: nil)
            let pd = MTLRenderPipelineDescriptor()
            pd.vertexFunction = lib.makeFunction(name: "vs"); pd.fragmentFunction = lib.makeFunction(name: "fs")
            pd.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipe = try d.makeRenderPipelineState(descriptor: pd)
        } catch { fatalError("Shader: \(error)") }
    }

    private func encode(_ f: RigFrame, to tex: MTLTexture, scale: Float, offset: V2 = V2()) -> MTLCommandBuffer? {
        guard let cb = queue.makeCommandBuffer() else { return nil }
        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = tex; rp.colorAttachments[0].loadAction = .clear; rp.colorAttachments[0].storeAction = .store
        guard let e = cb.makeRenderCommandEncoder(descriptor: rp) else { return nil }
        var u = f.u, prims = f.prims
        u.view.x = scale; u.view.y = Float(tex.height)
        if offset != V2() {
            for i in prims.indices {
                prims[i].a.x -= offset.x; prims[i].a.y -= offset.y; prims[i].b.x -= offset.x; prims[i].b.y -= offset.y
                prims[i].sh -= SIMD4(offset.x, offset.y, offset.x, offset.y)
            }
            u.headC.x -= offset.x; u.headC.y -= offset.y
        }
        e.setRenderPipelineState(pipe)
        e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        let buf = device.makeBuffer(bytes: prims, length: MemoryLayout<Prim>.stride * prims.count, options: .storageModeShared)
        e.setFragmentBuffer(buf, offset: 0, index: 1)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        e.endEncoding()
        return cb
    }

    func draw(_ f: RigFrame, in layer: CAMetalLayer) {
        guard layer.drawableSize.width > 1, let dr = layer.nextDrawable(),
              let cb = encode(f, to: dr.texture, scale: Float(layer.drawableSize.width) / canvasW) else { return }
        cb.present(dr); cb.commit()
    }

    /// Still picture. `crop` is in canvas units (origin bottom left).
    func image(_ f: RigFrame, crop: CGRect, scale: CGFloat) -> CGImage? {
        let w = Int(crop.width * scale), h = Int(crop.height * scale)
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        td.usage = [.renderTarget, .shaderRead]
        td.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let tex = device.makeTexture(descriptor: td), let cb = encode(f, to: tex, scale: Float(scale), offset: V2(Float(crop.minX), Float(crop.minY))) else { return nil }
        if td.storageMode == .managed, let b = cb.makeBlitCommandEncoder() { b.synchronize(resource: tex); b.endEncoding() }
        cb.commit(); cb.waitUntilCompleted()
        var data = [UInt8](repeating: 0, count: w * h * 4)
        tex.getBytes(&data, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        guard let p = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
