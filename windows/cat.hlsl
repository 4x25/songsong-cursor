// The Mac shader, in HLSL.
struct Prim { float4 a, b, sh, up, info; };
struct U { float4 view, headC, headF, headL, headU, fur, fur2, eye, pupil, outline, lineC, inner, acc, p1, p2, p3; };
cbuffer C0 : register(b0) { U u; };
cbuffer C1 : register(b1) { Prim pr[100]; };
float4 vs(uint i : SV_VertexID) : SV_Position { float2 p = float2(i & 2, (i << 1) & 2); return float4(p * 2 - 1, 0, 1); }

float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
// Exact distance to a capsule whose ends have different radii.
float cone(float2 p, float2 a, float2 b, float ra, float rb) {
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
float3 earArc(float2 p, float4 a, float4 b) {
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
float smin(float a, float b, float k) { if (k < .01) return min(a, b); float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * .25; }
float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
float hash(float2 p) { return frac(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }

// The dark crown comes down in points above the eyes. Work in head space so
// the stripes, chin and whiskers stay put when the cat looks around.
float3 lynxFur(float3 fur, float3 stripe, int part, float t, float f, float x, float y, float aa) {
    float3 cream = float3(1, .918, .786);
    if (part == 2) {
        float fringe = min(.14 + 2.45 * x, .23 + 2.65 * abs(x - .13));
        float crown = min(.61 - .55 * x * x, fringe) - .36 * (1 - smoothstep(.25, .85, f));
        float temple = smoothstep(.48, .90, x);
        float cheek = y + .35 - .65 * (x - .45) * (x - .45);
        float bands = cover(min(abs(cheek), abs(cheek - .22)) - .065, aa) * temple;
        float3 col = lerp(fur, stripe, .36 * bands + .16 * temple);
        float lock = length(float2((x - .29 - .1 * y) * 2.8, y - .46)) - .20;
        col = lerp(col, stripe, .85 * cover(lock, aa));
        col = lerp(col, stripe, (.98 - .55 * temple) * smoothstep(-aa, aa + .045 + .10 * temple, y - crown));
        col = lerp(col, stripe, smoothstep(.40, .88, y) * .75);
        return col;
    }
    if (part == 8) return lerp(stripe, fur, .34 + .28 * t);
    if (part == 9) return lerp(lerp(stripe, fur, smoothstep(-.2, .45, t)), cream, smoothstep(.32, .77, t));
    return lerp(fur, stripe, part == 7 ? .0 : .12 * (1 - t));
}

// 蓝色阿比以暖棕色为底，冷灰色从额头和背部向毛尖渐深。
float3 blueAbyFur(float3 fur, float3 slate, int part, float t, float dorsal, float f, float x, float y) {
    float3 beige = float3(.91, .70, .50);
    if (part == 2) {
        float front = smoothstep(.02, .60, f);
        float brow = length(float2(x - .43, (y - .04) * 1.12));
        float warmth = .78 * (1 - smoothstep(.16, .50, brow));
        warmth = max(warmth, .95 * (1 - smoothstep(-.51, .22, y + .20 * x)));
        float3 col = lerp(fur, beige, warmth * front);
        float fringe = min(.12 + 2.15 * x, .28 + 1.8 * abs(x - .20));
        float crown = min(.58 - .48 * x * x, fringe) - .38 * (1 - front);
        float cap = smoothstep(-.02, .14, y - crown) * (1 - .38 * smoothstep(.52, .88, x));
        float cheek = y + .19 - .46 * (x - .64);
        float bands = (1 - smoothstep(.015, .11, min(abs(cheek), abs(cheek + .18)))) * smoothstep(.55, .76, x);
        float ticking = .50 + .37 * smoothstep(.26, .97, y);
        return lerp(col, slate, ticking * cap + .43 * bands * front);
    }
    if (part == 8) return lerp(fur, slate, .18 + .60 * smoothstep(.32, .96, t));
    if (part == 9) return lerp(fur, slate, .16 + .84 * smoothstep(.45, .96, t));
    if (part <= 1) return lerp(lerp(beige, fur, smoothstep(-.85, .32, dorsal)), slate, .64 * smoothstep(.10, .96, dorsal));
    return lerp(fur, beige, part == 7 ? .70 : .12 + .58 * t);
}

float3 muzzleFur(float3 col, float x, float y, float aa) {
    float3 cream = float3(1, .918, .786);
    float muzzle = length(float2(x - .15, (y + .50) * 1.08)) - .29;
    col = lerp(col, cream, cover(min(muzzle, length(float2(x, y + .58)) - .29), aa));
    float w = y + .42 + .36 * (x - .55) * (x - .55);
    float hairs = min(abs(w - .12 * x), min(abs(w + .07 * x), abs(w + .30 * x)));
    return lerp(col, cream, cover(hairs - .014, aa) * smoothstep(.25, .48, x));
}

struct GarmentFit {
    float lateral, side, back, rise, front, along, span, edge;
};

GarmentFit fitGarment(float3 pos, Prim body, Prim neck, float aa) {
    float radius = body.b.w;
    float3 p = (pos - body.b.xyz) / radius;
    float3 spine = body.b.xyz - body.a.xyz;
    float3 along = normalize(spine), up = body.up.xyz;
    float3 left = normalize(cross(up, along));
    float3 lift = normalize(neck.b.xyz - body.b.xyz);
    GarmentFit fit;
    fit.lateral = dot(p, left); fit.side = abs(fit.lateral); fit.back = dot(p, up);
    fit.rise = dot(p, lift); fit.front = dot(p, cross(left, lift));
    fit.along = dot(p, along); fit.span = length(spine) / radius;
    fit.edge = aa / radius;
    return fit;
}

float3 fleeceVest(float3 fur, float3 tint, GarmentFit fit, float aa) {
    float side = fit.side, back = fit.back, front = fit.front, rise = fit.rise, edge = fit.edge;

    // 半高领只在正面开 V，下摆沿脊柱定位。各距离在布料内为正。
    float collar = .56 + .31 * side + .78 * (1 - smoothstep(-.24, .46, front)) - rise;
    float hem = fit.along + .965 * fit.span + .20 * back;
    // 大开口绕过两条前腿，坐下时与下摆之间仍留出一圈布料。
    float chest = rise + .40 - .55 * front - .29 * side * side;
    float arm = lerp(front, fit.along, .44) + .63;
    float opening = -smin(-chest, smin(arm, hem - .52, .62), .68);
    float border = min(opening, hem);
    float cloth = min(collar, border);

    // 腰侧衣褶延伸到后背。短绒纹理跟随布料，缩小时淡出。
    float fold = hem * (15.0 - 2.2 * back) + .90 * sin(back * 3.2 + hem);
    float gathers = (1 - smoothstep(.20, 1.48, hem)) * smoothstep(.13, .28, hem);
    float shade = .94 + .08 * back + gathers * (.076 * sin(fold) - .038 * cos(fold * 2));
    float seam = (1 - smoothstep(.0, .028 + edge, side)) * smoothstep(.40, .82, front);
    shade -= .11 * seam;
    shade -= .058 * (1 - smoothstep(.0, .064, abs(collar - .17)));
    float nap = hash(floor(float2(hem, rise + back - side) * 54)) - .5;
    shade += .042 * nap * (1 - smoothstep(.24, .69, aa));

    // 奶白色滚边沿领口、前胸开口和整个下摆内侧缝合。
    float trim = min(collar / .09, border / .16);
    float3 fabric = tint * (shade - .10 * (1 - smoothstep(1.0, 1.55, trim)));
    float3 cream = float3(1, .952, .863) * (.89 + .11 * sin(trim * 3.14));
    cream *= 1 - .08 * (1 - smoothstep(.0, .09 + edge, abs(trim - .78)));
    fabric = lerp(fabric, cream, cover(trim - 1, edge * 8));
    fur *= .80 + .20 * smoothstep(0.0, .10, -cloth);
    return lerp(fur, fabric, cover(-cloth, edge));
}

// 针目随衣身铺开，在小尺寸鼠标上淡出细纹，保留清楚的提花。
float knitStitch(float u, float v, float aa) {
    float rib = abs(frac(u * 18) - .5);
    return 1 + (.020 * cos(6.283 * rib) + .039 * sin(87 * v - 6.0 * rib)) * (1 - smoothstep(.25, .83, aa));
}

float3 floralKnit(float3 fur, float3 blue, GarmentFit fit, float aa) {
    float3 ivory = float3(1, .953, .838), mint = float3(.62, .848, .817), pink = float3(1, .675, .755);
    float edge = fit.edge;
    float collar = .425 + .21 * fit.side * fit.side + .93 * (1 - smoothstep(-.35, .66, fit.front)) - fit.rise;
    float hem = fit.along + .98 * fit.span + .20 * fit.back;
    float cloth = min(collar, hem);
    float angle = atan2(fit.side, .62 * (fit.front - fit.back));
    float around = angle * (5 / 3.14159);
    float across = frac(around + .5) - .5;
    float drop = lerp(.31 - fit.along, collar, smoothstep(-.40, .65, fit.front));

    // 肩部的薄荷绿人字纹，接一圈奶白花瓣和粉色花芯。
    float stripe = abs(frac(drop * 4.0 - .84 * abs(across)) - .5);
    float3 yoke = lerp(ivory, mint, cover(stripe - .265, 4 * edge));
    float flowerRow = .47 + .47 * (1 - smoothstep(.05, .9, fit.front));
    float3 fabric = lerp(yoke, blue, smoothstep(flowerRow - .45, flowerRow - .30, drop));
    float dots = cover(abs(drop - flowerRow + .35) - .042, edge) * smoothstep(.05, .42, abs(across));
    fabric = lerp(fabric, pink, dots * smoothstep(.59, .79, flowerRow));
    float2 petal = float2(across, (drop - flowerRow) * 1.35);
    float r = length(petal);
    float flower = r - .354 - .082 * cos(5 * atan2(petal.x, petal.y));
    fabric = lerp(fabric, ivory, cover(flower, 1.9 * edge));
    fabric = lerp(fabric, pink, cover(r - .133, 1.50 * edge));

    // 后背正中同色麻花，腰部收针，圆领和下摆用米白罗纹。
    float cable = fit.side - .090 * abs(sin(hem * 8));
    float braid = (.13 * (1 - smoothstep(.02, .12, abs(cable))) - .055 * (1 - smoothstep(.1, .23, fit.side))) * smoothstep(.65, .93, fit.back);
    float folds = (1 - smoothstep(.20, 1.35, hem)) * sin(hem * 13 - fit.back * 2);
    fabric *= (.94 + .07 * fit.back + .08 * folds + braid) * knitStitch(angle, drop, aa);
    float betweenLegs = smoothstep(.22, .68, fit.front) * (1 - smoothstep(.0, .43, fit.side));
    fabric *= 1 - .35 * betweenLegs * (1 - smoothstep(-1.10, -.44, fit.rise));
    float rib = min(collar / .145, hem / .115);
    float3 trim = ivory * (.88 + .08 * sin(3.14 * rib) + .043 * cos(angle * 60));
    fabric = lerp(fabric, trim, cover(rib - 1, edge * 8));
    return lerp(fur * (.80 + .20 * smoothstep(.0, .09, -cloth)), fabric, cover(-cloth, edge));
}

// 前腿上下两段共用一套坐标，肘部弯曲时花纹不在接缝处拉长。
struct SleeveFit {
    float along, angle;
    float3 normal;
};

SleeveFit fitSleeve(float3 pos, Prim arm, Prim body) {
    float3 axis = arm.b.xyz - arm.a.xyz, offset = pos - arm.a.xyz;
    float3 left = normalize(cross(body.up.xyz, body.b.xyz - body.a.xyz));
    float3 forward = normalize(cross(axis, left));
    SleeveFit fit;
    fit.along = dot(offset, axis) / max(dot(axis, axis), .001);
    fit.normal = normalize(offset - axis * fit.along);
    fit.angle = atan2(dot(fit.normal, left), dot(fit.normal, forward));
    return fit;
}

float3 knitSleeve(float3 fur, float3 blue, SleeveFit fit, float aa) {
    float3 ivory = float3(1, .953, .838), mint = float3(.64, .849, .823);
    float t = fit.along, u = fit.angle * (3 / 3.14159);
    float chevron = abs(frac(t * 2.70 - abs(frac(u) - .5) * .87) - .5);
    float3 yarn = lerp(ivory, mint, cover(chevron - .205, aa * .22) * smoothstep(-.47, -.25, t));
    float3 cuff = lerp(blue, float3(1, .726, .786), smoothstep(.22, .4, abs(frac(u * 2) - .5)));
    yarn = lerp(yarn, cuff, cover(abs(t - .77) - .065, aa * .07));
    yarn = lerp(yarn, ivory * (.94 + .05 * cos(u * 55)), smoothstep(.83, .86, t));
    yarn *= (.79 + .21 * fit.normal.z) * knitStitch(u * .56, t, aa);
    float end = t - 1.04;
    float shadow = 1 - smoothstep(.0, .10, abs(end));
    return lerp(fur, yarn, cover(end, aa * .08)) * (1 - .15 * shadow);
}

// 背后的绒布小恐龙。横向沿背部圆弧展开，纵向从腰往肩，脚朝下摆。
float3 dinoPatch(float3 cloth, float3 green, float2 p, float edge) {
    float3 ink = float3(.18, .115, .092), ivory = float3(1, .979, .893);
    float3 yellow = float3(1, .799, .18);
    float2 bud = p - float2(-1.325, .013);
    float flower = length(bud) - .14 - .028 * cos(5 * atan2(bud.x, bud.y));
    cloth = lerp(cloth, float3(1, .375, .115), cover(flower, edge));
    cloth = lerp(cloth, yellow, cover(length(bud) - .06, edge));
    float vine = abs(bud.y - .36 - .067 * sin(22 * bud.x)) - .029;
    cloth = lerp(cloth, yellow, cover(max(vine, abs(bud.x - .13) - .39), edge));
    if (abs(p.x) > 1 || abs(p.y) > .93) return cloth;

    // 圆头的黄色背刺和外翻的小尾巴。
    float spines = cone(p, float2(.46,.39), float2(.70,.48), .129, .068);
    spines = min(spines, cone(p, float2(.57,.22), float2(.79,.19), .142, .085));
    spines = min(spines, cone(p, float2(.55,.02), float2(.723,-.102), .136, .074));
    cloth = lerp(cloth, yellow * (.90 + .14 * smoothstep(.0, .09, -spines)), cover(spines, edge));
    float head = length((p - float2(.062,.22)) * float2(.78, 1)) - .453;
    float snout = length(p - float2(-.365,.178)) - .302;
    float body = length((p - float2(-.036,-.242)) * float2(.71, 1)) - .389;
    float tail = cone(p, float2(.346,-.38), float2(.692,-.45), .161, .097);
    float shape = smin(smin(head, snout, .119), smin(body, tail, .103), .195);
    float seam = max(.018, edge * .33);
    float relief = smoothstep(.0, .112, -shape);
    float3 plush = green * (.79 + .197 * relief + .066 * p.y);
    float belly = length((p - float2(-.16,-.296)) * float2(.86, 1)) - .198;
    plush = lerp(plush, ivory * (.853 + .153 * smoothstep(.0, .062, -belly)), cover(belly, edge));

    // 一对小眼睛、弯眉、粉色的嘴和一颗白色乳牙。
    float2 face = float2(p.x + .116, p.y - .265 + .076 * p.x);
    float2 eyes = float2(abs(face.x) - .146, face.y);
    float eye = length(eyes * float2(1, .69)) - .038;
    float brow = cone(eyes, float2(-.048,.123), float2(.052,.145), .013, .019);
    plush = lerp(plush, ink, cover(min(eye, brow), edge));
    float mouth = length(float2(max(abs(face.x) - .161, .0), face.y + .184 + .84 * face.x * face.x)) - .096;
    plush = lerp(plush, ink, cover(mouth - seam, edge));
    plush = lerp(plush, float3(1, .555, .559), cover(mouth + seam, edge));
    float tooth = length((face - float2(.113,-.11)) * float2(1.05, .82)) - .046;
    plush = lerp(plush, ivory, cover(max(tooth, mouth + seam), edge));
    float highlight = length((p - float2(.36,.185)) * float2(.42, 1)) - .032;
    plush = lerp(plush, ivory, .62 * cover(highlight, edge));
    cloth *= .78 + .22 * smoothstep(.0, .089, shape);
    cloth = lerp(cloth, ink, cover(shape - seam, edge));
    cloth = lerp(cloth, plush, cover(shape + seam, edge));

    // 小手和脚垫压在黑色包边上，内沿留一点绒布投影。
    float hands = cone(p, float2(.341,-.081), float2(.29,-.275), .132, .121);
    hands = min(hands, cone(p, float2(-.557,-.049), float2(-.683,-.235), .098, .103));
    float feet = cone(p, float2(-.368,-.502), float2(-.465,-.657), .123, .115);
    feet = min(feet, cone(p, float2(.134,-.546), float2(.16,-.713), .145, .121));
    float pads = min(hands, feet);
    cloth *= 1 - .54 * (1 - smoothstep(.014, .037 + edge, abs(pads)));
    float3 pad = green * (.84 + .19 * smoothstep(.0, .098, -pads));
    return lerp(cloth, pad, cover(pads + .009, edge));
}

// 领口和门襟共用脖子的坐标，避免立领转到侧面时被胸片截断。
float3 colorblockBody(float3 fur, float3 green, GarmentFit fit, float aa) {
    float hem = fit.along + .96 * fit.span + .21 * fit.back;
    float angle = atan2(-fit.lateral, fit.back);
    float edge = fit.edge;
    float gathers = sin(hem * 16 + 1.5 * sin(angle * 4)) * (1 - smoothstep(.15, 1.18, hem));
    float3 cloth = float3(1, .951, .835) * (.966 + .042 * fit.back + .059 * gathers);
    float nap = hash(floor(float2(angle, hem) * 53)) - .5;
    cloth *= 1 + .036 * nap * (1 - smoothstep(.24, .72, aa));
    if (fit.back > -.26) {
        float2 mark = float2(angle - .52, (fit.along / fit.span + .512) * 1.87);
        cloth = dinoPatch(cloth, green, mark, 1.18 * edge);
    }
    float rib = hem / .16;
    float3 ribbing = green * (.88 + .08 * sin(3.14 * rib) + .046 * cos(78 * angle));
    cloth *= .80 + .20 * smoothstep(.16, .26, hem);
    cloth = lerp(cloth, ribbing, cover(hem - .16, edge));

    float neck = fit.rise - .208 - .04 * fit.side;
    float collar = lerp(neck, fit.along - .025, smoothstep(.05, .84, fit.back));
    float roll = .057 * sin(15 * collar) - .097 * (1 - smoothstep(.0, .043, abs(collar - .28)));
    cloth *= .83 + .17 * smoothstep(.0, .085, abs(collar));
    cloth = lerp(cloth, green * (.943 + roll + .031 * fit.back), cover(-collar, edge));
    float seam = fit.lateral + .147;
    float crease = .245 * (1 - smoothstep(.0, .043 + edge, abs(seam)));
    float stitches = .075 * cover(abs(fit.side - .19) - .012, edge) * smoothstep(-.5, .3, sin(83 * fit.rise));
    float front = smoothstep(.38, .79, fit.front);
    cloth *= 1 + front * (.048 * cover(fit.side - .13, edge) - crease - stitches);
    return lerp(fur * (.80 + .20 * smoothstep(.0, .09, -hem)), cloth, cover(-hem, edge));
}

float3 colorblockSleeve(float3 fur, float3 green, SleeveFit fit, float aa) {
    float t = .485 + .50 * fit.along;
    float cuff = t - .488;
    float ribs = cos(36 * fit.angle) * (1 - smoothstep(.40, 1.0, aa));
    float fold = sin(29 * t + fit.normal.x * 1.8) * smoothstep(.14, .45, t);
    float3 sleeve = green * (.88 + .13 * fit.normal.z + .073 * fold);
    float3 knit = green * (.85 + .054 * ribs + .097 * sin(23 * cuff));
    sleeve = lerp(sleeve, knit, smoothstep(-.015, .008, cuff));
    sleeve *= 1 - .14 * (1 - smoothstep(.0, .035, abs(cuff))) - .20 * smoothstep(.582, .629, t);
    return lerp(sleeve, fur, cover(.625 - t, aa * .047));
}

// 布面小字按笔画距离抗锯齿，缩到鼠标大小后淡出，避免糊成一条线。
float vestLetters(float2 p, float edge) {
    float2 q = float2((p.x + .568) / .174, (p.y + .648) / .165);
    if (q.x < 0 || q.x >= 7 || abs(q.y) > .75) return 0;
    int i = int(q.x);
    float x = frac(q.x) - .5, y = q.y;
    float d;
    if (i == 0) { // P
        float bowl = abs(length(float2(max(x - .012, .0), y - .197)) - .23);
        d = min(bowl, abs(x + .25));
    } else if (i == 1) { // E
        d = min(abs(x + .25), min(abs(abs(y) - .427), abs(y)));
    } else if (i == 2) { // A
        d = min(abs(abs(x) - .314 * (.5 - y)), max(abs(y + .115), abs(x) - .18));
    } else if (i == 3) { // N
        d = min(abs(abs(x) - .265), abs(x + .608 * y));
    } else if (i == 4) { // U
        d = abs(length(float2(x, min(y + .16, .0))) - .264);
    } else if (i == 5) { // T
        d = min(abs(x), abs(y - .427));
    } else { // S
        float2 arc = y > 0 ? float2(x, y) : -float2(x, y);
        d = abs(length((arc - float2(.0, .216)) * float2(.84, 1)) - .216);
        if (arc.x > .01 && arc.y < .19) d = 1;
    }
    d = max(d - .078, max(abs(x) - .33, abs(y) - .5));
    return cover(d, edge / .165) * (1 - smoothstep(.04, .085, edge));
}

// 参考右侧的平面印花，黑线轮廓和色块共用同一条边界。
float3 vestInk(float3 base, float3 fill, float dist, float edge) {
    float stroke = max(.018, .32 * edge);
    float3 ink = float3(.105, .085, .142);
    return lerp(lerp(base, ink, cover(dist - stroke, edge)), fill, cover(dist + stroke, edge));
}

float3 vestPrint(float3 cloth, float2 p, float edge) {
    float3 white = float3(1, .99, .983), ink = float3(.105, .085, .142);
    float3 yellow = float3(1, .932, .612), blue = float3(.655, .829, .929);

    // 小黄鸟的羽冠、尖喙和收起的翅膀。
    float2 b = (p - float2(-.431, .385)) * .924;
    float bird = length(b * float2(.93, 1)) - .159;
    bird = min(bird, cone(b, float2(.069, .014), float2(.245, .082), .090, .018));
    bird = min(bird, cone(b, float2(-.037, .08), float2(-.066, .302), .083, .014));
    bird = min(bird, cone(b, float2(-.108, .055), float2(-.224, .245), .075, .012));
    bird = min(bird, cone(b, float2(-.132, .027), float2(-.295, .138), .068, .009));
    bird = smin(bird, cone(b, float2(-.125, -.241), float2(-.083, -.063), .13, .038), .045);
    cloth = vestInk(cloth, yellow, bird, edge);
    float dotEye = length((b - float2(.048, .045)) * float2(1, .62)) - .024;
    float wing = cone(b, float2(-.154, -.232), float2(-.27, -.165), .055, .016);
    cloth = lerp(cloth, ink, cover(dotEye, edge));
    cloth = vestInk(cloth, yellow, wing, edge);

    // 白色小狗，垂耳和黑鼻贴着浅紫底色。
    float2 h = p - float2(.296, .510);
    float head = length(h * float2(1, .93)) - .241;
    float snout = length((h + float2(.204, .089)) * float2(.755, 1)) - .159;
    float body = cone(h, float2(.04, -.233), float2(.104, -.700), .107, .270);
    cloth = vestInk(cloth, white, body, edge);
    float scarf = cone(h, float2(-.05, -.28), float2(.218, -.255), .047, .051);
    cloth = vestInk(cloth, blue, scarf, edge);
    float knot = cone(h, float2(-.058, -.288), float2(-.20, -.232), .024, .057);
    knot = min(knot, cone(h, float2(-.071, -.31), float2(-.179, -.4), .021, .048));
    cloth = vestInk(cloth, blue, knot, edge);
    float paw = cone(h, float2(.116, -.544), float2(.011, -.664), .073, .083);
    cloth = vestInk(cloth, white, paw, edge);
    cloth = vestInk(cloth, white, smin(head, snout, .062), edge);
    float ear = cone(h, float2(.171, .088), float2(.265, -.158), .072, .104);
    float nose = length((h + float2(.412, .019)) * float2(.86, 1)) - .06;
    float eye = length((h + float2(.11, -.016)) * float2(1, .52)) - .026;
    float smile = max(abs(length(h + float2(.217, .035)) - .139) - .013, max(-h.x - .221, h.y + .082));
    cloth = lerp(cloth, ink, cover(min(min(ear, nose), min(eye, smile)), edge));

    // 蓝白彩蛋和下方的 PEANUTS 字样。
    float ground = cone(p, float2(-.66, -.506), float2(.694, -.51), .018, .027);
    cloth = lerp(cloth, float3(.946, .64, .701), cover(ground, edge));
    float2 egg = p - float2(-.428, -.197);
    float zigzag = abs(frac(egg.x * 5.75) - .5) * .19;
    float band = abs(egg.y + .035 - zigzag);
    float3 stripe = vestInk(white, blue, band - .068, edge);
    cloth = vestInk(cloth, stripe, length(egg * float2(1 + .25 * egg.y, .855)) - .27, edge);
    float2 egg2 = p - float2(-.036, -.329);
    float rings = abs(egg2.y + .037 - 1.75 * egg2.x * egg2.x);
    float3 stripes = vestInk(white, blue, abs(rings - .109) - .043, edge);
    cloth = vestInk(cloth, stripes, length(egg2 * float2(1, .87)) - .19, edge);
    return lerp(cloth, ink, vestLetters(p, edge));
}

float3 printedVest(float3 fur, float3 lilac, GarmentFit fit) {
    float edge = fit.edge;
    float angle = atan2(-fit.lateral, fit.back);
    // 圆领在胸前下探，腹侧下摆略高，前腿开口沿两肩向内收。
    float collar = .126 + .425 * fit.side * fit.side + .59 * (1 - smoothstep(-.18, .62, fit.front)) - fit.rise;
    float hem = fit.along + .96 * fit.span + .32 * fit.back;
    hem = min(hem, fit.rise + 1.002 + .41 * fit.side + smoothstep(-.72, .18, fit.back));
    float across = lerp(fit.front, fit.along, .42);
    float arm = length(float2(across - .082, .80 * (fit.rise + .742))) - .507;
    float opening = -smin(-arm, fit.side - .41, .39);
    float cloth = min(collar, min(hem, opening));
    float3 fabric = lilac;
    // 从背中线向小猫右侧量角度，沿脊柱长度缩放印花。
    if (angle > .08 && angle < 2.04 && cloth > -edge) {
        float2 printPos = float2(angle - 1.06, (fit.along / fit.span + .445) * 1.84);
        fabric = vestPrint(fabric, printPos, edge);
    }

    // 保持衣身平整，只在领口、袖窿和下摆做同色收边。
    fabric *= .86 + .14 * smoothstep(.0, .08, cloth);
    fabric *= 1 - .10 * cover(abs(cloth - .084) - .012, edge);
    float3 bare = lerp(fur, fur * float3(.889, .839, .82), cover(opening, edge));
    return lerp(bare * (.80 + .2 * smoothstep(.0, .085, -cloth)), fabric, cover(-cloth, edge));
}

// 背片横条沿脊柱排列，绕到前胸后沿胸片往下排。
float3 camiStripes(float3 pink, GarmentFit fit) {
    float rows = 5.4 / (fit.span + .26);
    float chest = smoothstep(.26, .74, fit.front);
    float t = frac(lerp((.08 - fit.along) * rows, .31 - 2.22 * fit.rise, chest));
    float blur = min(fit.edge * rows, .36);
    float3 coral = pink * float3(.96, .77, .81);
    float3 cloth = lerp(pink, float3(.725, .657, .615), cover(.18 - t, blur));
    cloth = lerp(cloth, float3(.822, .623, .478), cover(.34 - t, blur));
    cloth = lerp(cloth, float3(1, .967, .867), cover(.50 - t, blur));
    cloth = lerp(cloth, coral, cover(.67 - t, blur));
    cloth = lerp(cloth, pink, cover(.82 - t, blur));

    // 细罗纹只在放大预览时可见。
    float angle = atan2(fit.side, fit.back);
    return cloth * (1 + .038 * cos(84 * angle) * (1 - smoothstep(.013, .042, fit.edge)));
}

float3 stripedCami(float3 fur, float3 pink, GarmentFit fit) {
    float edge = fit.edge;
    // 肩带按固定斜率从胸口延伸到肩头，只在领口和背片的连接处倒圆。
    float strap = .50 * fit.side + .22 * fit.back + .035;
    float neckline = .018 - smin(.0, -strap, .096) - fit.rise;
    float collar = -smin(fit.along - .04, -neckline, .5);
    float hem = fit.along + .94 * fit.span + .41 * fit.back;
    hem = min(hem, fit.rise + 1.07 + .30 * fit.side + smoothstep(-.80, .15, fit.back));

    // 袖窿上沿与领口平行，留下细肩带。前腿间收窄，往腹部再放开。
    float across = lerp(fit.front, fit.along, .55);
    float underarm = smin(across + .51, fit.rise + 1.10, .80);
    underarm = smin(underarm, hem - .43 * fit.side * fit.side, .37);
    float arm = smin(collar - .208, fit.side - .32, .345);
    float opening = -smin(arm, underarm, .54);
    float cloth = min(collar, min(hem, opening));
    if (cloth < -max(.09, edge)) return fur;

    float3 fabric = camiStripes(pink, fit);
    float3 binding = float3(.715, .404, .183) * (.86 + .14 * smoothstep(.0, .055, cloth));
    // 沿包边压两道浅色细线，缩小时淡出。
    float stitches = cover(abs(abs(cloth - .074) - .017) - .004, edge);
    binding = lerp(binding, float3(1, .855, .677), .34 * stitches * (1 - smoothstep(.022, .057, edge)));
    fabric = lerp(fabric, binding, cover(cloth - .126, edge));
    fur *= .80 + .20 * smoothstep(.0, .09, -cloth);
    return lerp(fur, fabric, cover(-cloth, edge));
}

// 印花共用暖棕描边。缩到鼠标大小时保留轮廓。
float3 sweatshirtInk(float3 base, float3 paint, float d, float edge) {
    float stroke = max(.016, .31 * edge);
    float3 ink = float3(.218, .131, .135);
    base = lerp(base, ink, cover(d - stroke, edge));
    return lerp(base, paint, cover(d + stroke, edge));
}

// 左右各一根辫子，发束交叠着向外收细，末端系珊瑚红蝴蝶结。
float3 sweatshirtBraid(float3 cloth, float2 p, float edge) {
    float3 brown = float3(.411, .242, .197), ribbon = float3(.946, .352, .315);
    float tip = cone(p, float2(.775, -.284), float2(.904, -.374), .039, .081);
    cloth = sweatshirtInk(cloth, brown, tip, edge);
    for (int i = 0; i < 4; i++) {
        float2 q = p - float2(.725 - .064 * i, -.208 + .112 * i);
        float twist = (i == 0 || i == 2) ? .052 : -.052;
        float r = .088 + .008 * i;
        float lock = cone(q, float2(-twist, -.034), float2(twist, .055), r - .022, r);
        cloth = sweatshirtInk(cloth, brown * (1 + twist * 2), lock, edge);
    }
    float2 tie = p - float2(.768, -.273);
    float bow = cone(tie, float2(-.039, -.102), float2(.0, .0), .067, .029);
    bow = min(bow, cone(tie, float2(.0, .0), float2(.064, .092), .029, .07));
    cloth = sweatshirtInk(cloth, ribbon, bow, edge);
    return lerp(cloth, float3(1, .773, .462), cover(length(tie) - .036, edge));
}

float3 sweatshirtGirl(float3 cloth, float2 p, float edge) {
    float3 ink = float3(.218, .131, .135), hair = float3(.384, .218, .183);
    float3 peach = float3(1, .846, .689), ivory = float3(1, .967, .84);
    float3 yellow = float3(1, .828, .403), blue = float3(.247, .348, .63);
    float2 q = float2(abs(p.x), p.y);
    cloth = sweatshirtBraid(cloth, q, edge);

    // 淡黄泡泡袖、蓝裙和两颗小纽扣。半身像底边收成缓弧。
    float bottom = -.703 + .20 * q.x * q.x - q.y;
    float blouse = cone(q, float2(.0, -.335), float2(.31, -.594), .147, .215);
    cloth = sweatshirtInk(cloth, yellow, max(blouse, bottom), edge);
    float dress = max(q.x - .327 + .12 * (q.y + .6), q.y + .471);
    float strap = cone(q, float2(.24, -.33), float2(.237, -.522), .064, .075);
    cloth = sweatshirtInk(cloth, blue, max(min(dress, strap), bottom), edge);
    float button = length(q - float2(.233, -.506)) - .038;
    cloth = lerp(cloth, yellow, cover(button, edge));
    float collar = length((q - float2(.084, -.294)) * float2(.83, 1)) - .102;
    cloth = sweatshirtInk(cloth, ivory, collar, edge);

    // 脸颊、刘海和眉眼随头部微微侧倾。
    float2 h = float2(p.x - .065 * (p.y - .16), p.y + .065 * p.x);
    float2 face = float2(abs(h.x), h.y);
    float cap = length((h - float2(0, .227)) * float2(.89, 1)) - .492;
    cloth = sweatshirtInk(cloth, hair, cap, edge);
    float ears = length(face - float2(.462, .064)) - .084;
    cloth = sweatshirtInk(cloth, peach, ears, edge);
    float cheeks = length((h - float2(.0, .103)) * float2(.829, 1)) - .39;
    cloth = sweatshirtInk(cloth, peach, cheeks, edge);
    float fringe = .225 + 1.3 * (h.x - .18) * (h.x - .18);
    fringe = min(fringe, .246 + 2.28 * (h.x + .285) * (h.x + .285)) - h.y;
    cloth = lerp(cloth, ink, cover(fringe - .012, edge) * cover(cheeks - .018, edge));
    cloth = lerp(cloth, hair, cover(fringe + .005, edge) * cover(cheeks - .042, edge));
    float shine = cone(h, float2(-.317, .46), float2(-.191, .534), .022, .031);
    shine = min(shine, length(h - float2(-.109, .566)) - .024);
    cloth = lerp(cloth, float3(.718, .428, .303), .76 * cover(shine, edge));
    float blush = length((face - float2(.303, -.012)) * float2(.65, 1)) - .065;
    cloth = lerp(cloth, float3(1, .51, .479), .84 * cover(blush, edge + .04));
    float2 eye = face - float2(.189, .084);
    float eyes = length(eye * float2(1, .724)) - .05;
    float smile = max(abs(length(h - float2(.0, .008)) - .104) - .016, h.y + .046);
    cloth = lerp(cloth, ink, cover(min(eyes, smile), edge));
    float glint = length(eye - float2(.011, .026)) - .015;
    return lerp(cloth, ivory, cover(glint, edge) * (1 - smoothstep(.022, .066, edge)));
}

// 顶部拱形 PACIFIC，放大时每个字母中间露出一条细线。
float pacificTitle(float2 p, float edge) {
    float u = p.x / .30 + 3.5;
    float x = frac(u) - .5, y = (p.y - .701 + .159 * p.x * p.x) / .30;
    if (u < 0 || u >= 7 || abs(y) > 1) return 0;
    int i = int(u);
    float d;
    if (i == 0) { // P
        float bowl = length(float2(max(x, .0), (y - .37) * .838)) - .272;
        d = min(abs(x + .272), abs(bowl));
    } else if (i == 1) { // A
        d = min(abs(abs(x) - .211 * (.709 - y)), max(abs(y + .22), abs(x) - .136));
    } else if (i == 2 || i == 6) { // C
        d = abs(length(float2(x, max(.0, abs(y) - .416))) - .266);
        d = max(d, min(x, .27 - abs(y)));
    } else if (i == 4) { // F
        d = min(abs(x + .262), max(-x - .262, min(abs(y - .691), max(abs(y - .048), x - .128))));
    } else { // I
        d = abs(x);
    }
    float outline = max(d - .123, max(abs(x) - .403, abs(y) - .811));
    float inset = max(d - .023, max(abs(x) - .313, abs(y) - .722));
    float fine = 1 - smoothstep(.022, .051, edge);
    return cover(outline, edge / .30) * (1 - fine * .86 * cover(inset, edge / .30));
}

// 19 和 61 分列两侧。以背中线为对称轴，左边数字再上下翻转，9 和 6 共用字形。
float anchorYear(float2 p, float edge) {
    float x = abs(p.x) - .822, y = p.y + .055;
    if (abs(x) > .27 || abs(y) > .236) return 0;
    if (x > 0) {
        x = p.x < 0 ? .25 - x : x;
        float stem = abs(x - .125) - .052;
        float flag = max(abs(y - .12 - .44 * (x - .073)) - .04, abs(x - .065) - .05);
        return cover(max(min(stem, flag), abs(y) - .177), edge);
    }
    float2 q = float2(x + .136, p.x < 0 ? -y : y);
    float outer = length(max(abs(q) - float2(.048, .112), .0)) - .066;
    float hole = length(float2(q.x, max(abs(q.y + .068) - .015, .0))) - .037;
    float cut = max(.037 - q.y, max(q.y - .109, -.038 - q.x));
    return cover(max(outer, -min(hole, cut)), edge);
}

// 两行窄体字共用笔画，字形编号取自「OCEAN JOURNEYLB」的字符下标。
float anchorLetter(float2 p, int i, float edge) {
    float x = p.x, y = p.y;
    float oval = abs(length(float2(x, max(.0, abs(y) - .256))) - .291);
    float stem = abs(x + .292), d;
    if (i == 0 || i == 7) d = oval; // O
    else if (i == 1) d = max(oval, min(x, .205 - abs(y))); // C
    else if (i == 2 || i == 11) d = min(stem, min(abs(abs(y) - .54), abs(y))); // E
    else if (i == 3) d = min(abs(abs(x) - .292 * (.533 - y)), max(abs(y + .164), abs(x) - .21)); // A
    else if (i == 4 || i == 10) d = min(abs(abs(x) - .29), abs(x + .556 * y)); // N
    else if (i == 8) d = abs(length(float2(x, min(.0, y + .255))) - .29); // U
    else if (i == 12) d = y < 0 ? abs(x) : abs(abs(x) - .585 * y); // Y
    else if (i == 13) d = min(stem, abs(y + .54)); // L
    else if (i == 14) d = min(stem, abs(length(float2(max(x, .0), abs(y) - .27)) - .27)); // B
    else if (i == 6) { // J
        d = abs(length(float2(x, min(.0, y + .255))) - .29);
        d = max(d, min(-x, y + .22));
    } else { // R
        float bowl = abs(length(float2(max(x, .0), y - .268)) - .278);
        d = min(stem, min(bowl, max(abs(x + .69 * y + .068), y)));
    }
    float stroke = max(.096, edge * .29);
    return cover(max(d - stroke, max(abs(x) - .396, abs(y) - .632)), edge);
}

float3 anchorPrint(float3 cloth, float angle, GarmentFit fit, float neckTilt) {
    float top = .68 - .85 * neckTilt;
    float height = clamp(top + .97 * fit.span - .20, 1.05, 2.24);
    float2 p = float2(angle * 1.045, 1 + (fit.along - top) * 2 / height);
    if (abs(p.x) > 1.14 || abs(p.y) > 1.07) return cloth;
    float edge = fit.edge * 1.10;
    float x = abs(p.x), y = p.y;
    float ink = max(pacificTitle(p, edge), anchorYear(p, edge));

    // 锚环、横杆、弧形锚爪和两颗四角星。
    float ring = abs(length(p - float2(.0, .291)) - .091) - .035;
    float stock = length(float2(max(.0, x - .287), y - .113)) - .036;
    stock = min(stock, length(float2(x - .283, y - .113)) - .055);
    float shank = max(x - .047, abs(y + .183) - .369);
    float arc = max(abs(length(p - float2(.0, .015)) - .523) - .043, y + .279);
    float fluke = max(abs(x - .463 + .42 * (y + .277)) - .787 * (-y - .175), -y - .342);
    float anchor = min(min(ring, stock), min(shank, min(arc, fluke)));
    float star = abs(x - .842) + abs(y - .217) - .084;
    float waves = abs(y + .436 + .024 * sin(19 * p.x));
    waves = max(min(waves, abs(waves - .118)) - .024, x - .974);
    // 下两道波浪在锚底两侧收住，避免留下零碎线段。
    waves = max(waves, min(.226 - x, -.38 - y));
    float water = cover(waves, edge) * (1 - cover(anchor - .041, edge));
    ink = max(ink, max(water, cover(min(star, anchor), edge)));

    // 两行小字随缩放淡出，鼠标尺寸保留锚和年份。
    float fine = 1 - smoothstep(.052, .112, edge);
    if (abs(y + .07) < .126 && x < .368) {
        float u = p.x / .184 + 2;
        int n = int(u);
        int glyph = n == 0 ? 1 : n == 1 ? 13 : n == 2 ? 8 : 14;
        float mark = anchorLetter(float2(frac(u) - .5, (y + .07) / .167), glyph, edge / .17);
        ink = lerp(ink, mark, fine);
    }
    float baseline = y + .823 - .134 * x * x;
    if (abs(baseline) < .135 && x < .9685) {
        float u = p.x / .149 + 6.5;
        int i = int(u);
        if (i != 5) {
            float mark = anchorLetter(float2(frac(u) - .5, baseline / .14), i, edge / .14);
            ink = max(ink, mark * fine);
        }
    }
    return lerp(cloth, float3(.055, .12, .236), ink);
}

// 同色罗纹横向围一圈，中心略亮，接缝处收紧。小尺寸时淡出细针纹。
float sweatshirtRib(float t, float grooves, float detail) {
    float roundness = sin(3.14159 * clamp(t, .0, 1.0));
    return .855 + .096 * roundness + .042 * cos(grooves) * detail;
}

float3 sweatshirtBody(float3 fur, float3 tint, GarmentFit fit, float neckTilt, bool nautical) {
    float edge = fit.edge;
    float neck = (nautical ? .39 : .48) + .16 * fit.side * fit.side + .70 * (1 - smoothstep(-.27, .5, fit.front)) - fit.rise;
    float hem = fit.along + .97 * fit.span + .21 * fit.back;
    float cloth = min(hem, neck);
    float angle = atan2(-fit.lateral, fit.back);
    float3 fabric = tint * (.985 + .014 * fit.back);
    float chest = smoothstep(.32, .71, fit.front) * (1 - smoothstep(-.98, -.32, fit.rise));
    fabric *= 1 - .12 * chest * (1 - smoothstep(.0, .35, fit.side));
    if (nautical && abs(angle) < 1.38 && cloth > -edge) {
        fabric = anchorPrint(fabric, angle, fit, neckTilt);
    } else if (!nautical && abs(angle) < 1.14 && cloth > -edge) {
        // 头顶跟随后领下缘，低头和坐起时保持间距。蜷身时缩短印花以避开腰边。
        float top = .78 - .87 * neckTilt;
        float height = clamp(.97 * fit.span + top - .27, .78, 1.30);
        float2 p = float2(1.046 * angle, .72 + (fit.along - top) * 1.425 / height);
        if (abs(p.y) < .82) fabric = sweatshirtGirl(fabric, p, edge * 1.1);
    }

    float detail = 1 - smoothstep(.024, .069, edge);
    float hemWidth = nautical ? .212 : .26;
    float waist = hem / hemWidth, collar = neck / (nautical ? .134 : .16);
    float rib = min(waist, collar);
    float turn = waist < collar ? angle : atan2(fit.side, fit.front);
    float3 binding = tint * sweatshirtRib(rib, turn * 84, detail);
    fabric *= .80 + .20 * smoothstep(1.0, 1.37, rib);
    fabric += tint * .049 * cover(abs(hem - (hemWidth + .073)) - .042, edge * 2);
    fabric = lerp(fabric, binding, cover(rib - 1, 5 * edge));
    return lerp(fur * (.81 + .19 * smoothstep(.0, .084, -cloth)), fabric, cover(-cloth, edge));
}

float3 sweatshirtSleeve(float3 fur, float3 tint, SleeveFit fit, float aa) {
    float t = fit.along;
    float shade = .806 + .19 * fit.normal.z;
    float3 fabric = tint * lerp(.965, shade, smoothstep(-.92, -.15, t));
    float cuff = t - .263;
    float detail = 1 - smoothstep(.37, .95, aa);
    float3 binding = tint * sweatshirtRib(cuff / .36, 41 * fit.angle, detail);
    fabric *= .81 + .19 * smoothstep(.0, .134, abs(cuff));
    fabric = lerp(fabric, binding, cover(-cuff, aa * .078));
    float end = cuff - .36;
    fur *= .85 + .15 * smoothstep(.0, .09, end);
    return lerp(fur, fabric, cover(end, aa * .078));
}

// 在球体局部坐标插值，飞行时绒毛不会逐帧闪烁。
float furNoise(float2 p) {
    float2 q = floor(p), t = frac(p);
    t = t * t * (3 - 2 * t);
    float a = lerp(hash(q), hash(q + float2(1, 0)), t.x);
    float b = lerp(hash(q + float2(0, 1)), hash(q + float2(1, 1)), t.x);
    return lerp(a, b, t.y) - .5;
}

// 绒毛单独混合透明度，保留前爪遮挡，压扁时下缘仍贴地。
float4 drawFurBall(float4 base, float2 p, Prim ball, float depth, float aa) {
    float compress = ball.info.z;
    float2 v = (p - ball.a.xy) / ball.a.w;
    v = (v + float2(0, compress)) / float2(1 + .6 * compress, 1 - compress);
    float r = length(v);
    if (r > 1.45) return base;
    float z = sqrt(max(0.0, 1 - r * r));
    float visible = smoothstep(-aa, aa, ball.a.z + ball.a.w * z - depth);
    if (visible == 0) return base;

    // 外层毛丝沿球面向外舒展，细毛和成束的底绒长短、走向略有差异。
    float a = ball.info.y;
    float2 q = v * cos(a) + float2(-v.y, v.x) * sin(a);
    q += float2(.12, -.16) * z * z + .045 * sin(q.yx * 5 + q);
    float2 flow = q * rsqrt(.16 + dot(q, q));
    float tufts = furNoise(flow * 7 + q);
    float hairs = furNoise(flow * 25 + 1.7 * q + tufts * .7);
    float down = furNoise(flow * 48 + 3 * q + hairs);
    float detail = 1 - smoothstep(.8, 2.2, aa);
    float nap = .17 * tufts + .25 * hairs + .16 * down * detail;
    float fade = .22 + .45 * aa / ball.a.w;
    float opacity = 1 - smoothstep(1 - fade, 1 + fade, r - nap);

    float light = .42 + dot(v, float2(-.19, .36)) + .11 * z;
    float3 brown = lerp(float3(.30, .155, .10), float3(.88, .65, .46), clamp(light, 0.0, 1.0));
    brown += (.16 * tufts + .21 * hairs + .16 * down * detail) * (.66 + .34 * smoothstep(.12, .65, r));
    brown += float3(.11, .12, .13) * smoothstep(.68, 1.17, r);
    return lerp(base, float4(brown, 1), visible * opacity);
}

float4 shade(float2 at) {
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
    [loop] for (int i = 0; i < n; i++) {
        Prim q = pr[i];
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
            r = lerp(q.a.w, q.b.w, t);
        }
        D = smin(D, d, q.up.w);
        float z = lerp(q.a.z, q.b.z, t);
        if (d < nearest) { nearest = d; near = i; nt = t; }
        if (d < 0) {
            float2 off = pt - lerp(q.a.xy, q.b.xy, t); float h = sqrt(max(r * r - dot(off, off), 0.0));
            float zz = z + h;
            if (zz > best) { best = zz; win = i; wt = t; nrm = float3(off, h) / r; }
        }
        if (part == 2) { if (d < dh) { dh = d; headZ = z; } }
        if ((part == 4 || part == 6) && d > 0 && d < dl) { dl = d; legZ = z; }
        if (part == 8) { if (q.info.w > 0) dEar = min(dEar, d); else dEar2 = min(dEar2, d); }
    }
    if (best < -9e3) { win = near; wt = nt; }
    Prim w = pr[win];
    int part = int(w.info.x);
    float T = lerp(w.info.y, w.info.z, wt), dorsal = dot(nrm, w.up.xyz);
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz;
    float hh = 1 - dot(hq, hq);
    float3 hv = float3(hq, sqrt(max(hh, 0.0)));
    float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);
    bool isHead = part == 2 || part == 12;
    bool colorblock = u.p3.w == 4;

    float3 col = u.fur.rgb; float m = 0;
    if (part <= 9 || part == 12) {
        if (pat == 1) {
            float wv = .04 * sin(dorsal * 5);
            if (part == 0 || part == 1) { float b = abs(frac((T + (part == 1 ? .1 : 0.0) + wv) * 3.4) - .5) * 2; m = smoothstep(0.0, .12, b - lerp(1.02, .60, clamp(dorsal * .75 + .55, 0.0, 1.0))); }
            else if (part == 9) { float b = abs(frac(T * 5.5) - .5) * 2; m = smoothstep(.0, .15, b - .5); }
            else if (part >= 3 && part <= 6) { float b = abs(frac(T * 4 + .2) - .5) * 2; m = smoothstep(.0, .15, b - .72) * step(.2, T); }
            else if (part == 2 && hh > 0) {
                float a = max(0.0, 1 - smoothstep(.35, .95, uu));
                [unroll] for (int k = -1; k <= 1; k++) { float len = k == 0 ? .30 : .42; m = max(m, (1 - smoothstep(.03, .065, abs(l - k * .2))) * smoothstep(len, len + .08, uu)); }
                if (abs(l) > .72) m = max(m, 1 - smoothstep(.03, .06, min(abs(uu - .02), abs(uu + .24))));
                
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
            float2 c = floor(g), o = frac(g) - .5; float r = hash(c);
            m = r > .3 ? 1 - smoothstep(.2, .28, length(o - (r - .5) * .3)) : 0;
            if (part == 2 && f > .3 && uu < .25) m = 0;
            if (part == 7) m = 0;
        } else if (pat == 8 || blueAby) {
            if (part == 9 && best > -9e3) {                                   // project onto the tail's tangent across segment joints
                float3 axis = w.b.xyz - w.a.xyz;
                T = lerp(w.info.y, w.info.z, dot(float3(p, best) - w.a.xyz, axis) / max(dot(axis, axis), .001));
            }
            col = blueAby ? blueAbyFur(col, u.fur2.rgb, part, T, dorsal, f, abs(l), uu)
                          : lynxFur(col, u.fur2.rgb, part, T, f, abs(l), uu, aa / u.headC.w);
            if (part == 2 && f > 0) col = muzzleFur(col, abs(l), uu, aa / u.headC.w);
        }
        col = lerp(col, u.fur2.rgb, clamp(m, 0.0, 1.0));
        if (u.p3.z == 1 && part == 7) col = u.inner.rgb;                       // fox socks
        if (u.p3.z == 3 && part == 12) col = u.fur2.rgb;                       // bear muzzle
        if (part == 8 && u.p3.z != 4) {                                        // inside of the ear
            float d = w.info.w > 0 ? dEar : dEar2, low = u.p3.z == 3 ? 1.0 : smoothstep(.12, .5, T);
            col = lerp(col, u.inner.rgb, cover(d + (lynx ? 1.8 : 2.9), aa * 2) * smoothstep(.15, .4, vF.z) * low);
            if (lynx && best > -9e3) {
                float3 ear = (float3(headP, best) - u.headC.xyz) / u.headC.w;
                float x = abs(dot(ear, vL)), y = dot(ear, vU);
                float tufts = .86 - .24 * abs(frac((y - .38 * x) * 7.5) - .5);
                float tuft = cover(x - tufts, aa / u.headC.w) * smoothstep(.54, .71, y) * (1 - smoothstep(.91, 1.05, y));
                col = lerp(col, float3(1, .84, .62), tuft * smoothstep(.42, .75, vF.z));
            }
        }
        if (u.p3.w == 1) {                                                     // varsity jacket
            if (part == 0 || part == 1) {
                float3 fabric = float3(1, .927, .80) * (.91 + .09 * nrm.z);
                if (part == 1 && w.info.w == 1) fabric *= .78 + .22 * smoothstep(.025, .085, abs(dorsal + .14));
                if (part == 0) fabric = lerp(u.acc.rgb * .87, fabric, smoothstep(.19, .22, T));
                col = lerp(col, fabric, part == 0 ? smoothstep(.07, .11, T) : 1.0);
            } else if (part == 3 || part == 4) {
                float cuff = smoothstep(.46, .50, T);
                float3 sleeve = u.acc.rgb * (.79 + .21 * nrm.z - .14 * cuff);
                sleeve *= 1 - .27 * smoothstep(.61, .65, T);
                col = lerp(sleeve, col, smoothstep(.65, .69, T));
            }
        }
    } else if (part == 10) col = u.acc.rgb * lerp(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    else if (part == 11) col = float3(.985, .98, .96) * lerp(.9, 1.0, clamp(nrm.y + .8, 0.0, 1.0));
    else if (part == 13 && colorblock) {
        float rim = cover(abs(nrm.z - .59) - .085, .22 + aa * .2);
        col = float3(.54, .347, .175) * (.46 + .57 * smoothstep(.35, .75, nrm.z) + nrm.y * .24);
        col += float3(.58, .43, .24) * rim * (.58 + .50 * nrm.y);
    } else if (part == 13) col = float3(.59, .36, .21) * (.56 + .44 * smoothstep(.5, .75, nrm.z) + .14 * nrm.y);

    bool clothed = (u.p3.w >= 2 && part <= 1) || (colorblock && part == 10);
    bool sweatshirt = u.p3.w == 7 || u.p3.w == 8;
    float3 pos = float3(p, best > -9e3 ? best : lerp(w.a.z, w.b.z, wt));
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
            nrm.z = lerp(nrm.z, fit.normal.z, cuff);
        }
    }

    // Gently darker towards the ground, which gives light coats some volume
    col *= lerp(float3(.945, .925, .90), ((float3)(1)), smoothstep(-3.0, -.6, (p.y - u.headC.y) / u.headC.w));

    // Soft crease where the head or a leg overlaps the body
    if (!isHead && part != 8 && part < 10 && headZ > best && dh > 0) col = lerp(col, u.lineC.rgb, cover(abs(dh - .5) - .3, aa) * .85 * smoothstep(.12, .4, vF.z) * smoothstep(-.35, .75, dot(normalize(p - u.headC.xy), normalize(float2(-vF.x, -.45)))));
    if (part < 8 && !isHead && legZ + 2 > best && dl < 2) col = lerp(col, u.lineC.rgb, cover(abs(dl - .4) - .25, aa) * .55);
    if (lynx) {
        float roundness = smoothstep(.0, .65, nrm.z);
        if (clothed) roundness = lerp(roundness, smoothstep(0.0, 4.0, -D), .60);
        col *= .82 + .18 * roundness;
        if (part == 4 || part == 6 || part == 7) col *= .78 + .22 * smoothstep(.34, .77, nrm.z);
        if (isHead) col = lerp(col, u.fur2.rgb * .62, cover(-dh - .85, aa) * smoothstep(.32, .75, -uu));
        col = lerp(col, u.fur2.rgb * .65, cover(-D - min(1.05, u.p1.y * .5), aa));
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
                float2 g = float2(e.x, (e.y - .04 * e.x) / lerp(.28, .85, open));
                float lid = g.y + .54 * g.x * g.x - .93;
                float rim = length(float2(g.x, .94 * abs(g.y) + .08)) - 1;
                float eye = -smin(-lid, -rim, .12);
                col = lerp(col, u.pupil.rgb, cover(eye - .08, fw));
                float3 iris = u.eye.rgb * (1.08 - .40 * smoothstep(-.25, .62, g.y));
                float pupil = length(float2(g.x * 1.30, (g.y - .12) * .90)) - u.p3.y;
                iris = lerp(iris, u.pupil.rgb, cover(pupil, fw));
                col = lerp(col, iris, cover(max(eye + .09, lid + .18), fw));
                col = lerp(col, ((float3)(1)), cover(length(g - float2(.23 * sign(l), .23)) - .16, fw));
            } else if (mode == 0) {
                float2 g = float2(e.x, e.y / lerp(.4, 1.0, open)); float r = length(g);
                col = lerp(col, u.eye.rgb, cover(r - 1, fw));
                col = lerp(col, u.pupil.rgb, cover(r - u.p3.y, fw));
                float gl = u.p3.y > .8 ? .24 : .15;                              // a glint, on the same side in both eyes
                col = lerp(col, ((float3)(1)), cover(length(g - float2(-.24, .30)) - gl, fw));
            } else {
                bool iris = mode == 3 || (dot(abs(u.eye.rgb - u.fur.rgb), ((float3)(1))) > .5 && u.p3.y < .8);
                float3 ec = !lynx && iris ? u.eye.rgb : u.pupil.rgb;
                if (dot(abs(ec - u.fur.rgb), ((float3)(1))) < .3) ec = u.eye.rgb;
                if (mode == 3) {
                    float r = length(e), a = atan2(e.y, e.x) / 6.28318 * (l > 0 ? 1 : -1);
                    float sp = abs(frac(r * 2.1 - a - u.view.w * 1.5) - .5) * 2;
                    col = lerp(col, ec, cover(r - 1.05, fw) * smoothstep(.35, .6, sp));
                } else {
                    float sg = mode == 1 ? 1 : -1; float2 g = float2(e.x, (e.y * sg + .45));
                    float arc = max(abs(length(g) - 1) - .17, -(g.y - .25));
                    col = lerp(col, ec, cover(arc, fw));
                }
            }
        }
        float fa = aa / u.headC.w * 1.2;
        if (lynx && u.p2.z > 0) {
            float nose = -smin(-uu - .25, uu + .40 - abs(l), .075);
            float lip = cone(float2(abs(l), uu), float2(0, -.50), float2(.14, -.56), .024, .012);
            if (u.p2.x <= .03) col = lerp(col, u.pupil.rgb, cover(min(lip, max(abs(l) - .02, abs(uu + .43) - .08)), fa));
            col = lerp(col, u.pupil.rgb, cover(nose - .014, fa));
            col = lerp(col, blueAby ? float3(.73, .43, .43) : float3(.66, .34, .22), cover(nose + .025, fa));
        }
        if (u.p2.x > .03) {                                                     // open mouth
            float k = u.p2.x; float2 g = float2(l, uu + .42);
            float mth = max(length(g / float2(.20, .30 * k)) - 1, (g.y - .12 * k) / .2) * .2;
            col = lerp(col, float3(.66, .13, .18), cover(mth, fa));
            col = lerp(col, float3(.95, .50, .52), cover(max(mth, (length((g + float2(0, .22 * k)) / float2(.13, .12)) - 1) * .12), fa));
            float tooth = max(abs(abs(l) - .09) - .035 * clamp((g.y + .02) / (.12 * k) , 0.0, 1.0), -g.y - .02);
            col = lerp(col, ((float3)(1)), cover(max(tooth, mth), fa) * step(.4, k));
        }
        if (u.p2.y >= 0) {                                                      // loading spinner on the forehead
            float2 g = float2(l, uu - .52); float r = length(g), a = atan2(g.x, g.y) / 6.28318;
            float cell = floor(a * 8 + .5), ca = cell / 8 * 6.28318; float2 c = float2(sin(ca), cos(ca)) * .155;
            float on = frac(cell / 8 - u.p2.y);
            float3 sc = dot(lynx ? u.fur2.rgb : u.fur.rgb, ((float3)(.33))) > .5 ? ((float3)(.1)) : ((float3)(1));
            col = lerp(col, sc, cover(length(g - c) - .036, fa) * lerp(.15, 1.0, on * on) * step(r, .3));
        }
    }
    if (!lynx && (u.p2.z > 0 || u.p3.z == 1 || u.p3.z == 4) && isHead && vF.z > -.25) { // nose, sits on the muzzle tip
        float reach = u.p3.z == 1 ? 1.34 : (u.p3.z == 4 ? 1.36 : (u.p3.z == 3 ? 1.12 : .97));
        float2 c = u.headC.xy + (vF.xy * reach - vU.xy * (reach > 1.05 ? .24 : .26)) * u.headC.w;
        float2 g = (p - c) / u.headC.w; float3 nc = reach > 1.05 ? float3(.1, .07, .07) : float3(.93, .50, .55);
        float w2 = (reach > 1.05 ? .15 : .085) * max(.55, abs(vF.z)), h2 = reach > 1.05 ? .11 : .06;
        col = lerp(col, nc, cover((length(g / float2(w2, h2)) - 1) * h2, aa / u.headC.w));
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
float4 fs(float4 pos : SV_Position) : SV_Target {
    float4 c = shade(pos.xy); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    // 保留四个采样点，避免编译器为每个点复制整套服装着色逻辑。
    const float2 offsets[4] = {float2(-.125, -.375), float2(.375, -.125), float2(-.375, .125), float2(.125, .375)};
    float4 sum = 0;
    [loop] for (int i = 0; i < 4; ++i) sum += shade(pos.xy + offsets[i]);
    return sum * .25;
}
