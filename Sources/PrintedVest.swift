/// 低领无袖背心。前后同色，右侧印花跟随肩胯转动。
let printedVestShader = """
// 布面小字按笔画距离抗锯齿，缩到鼠标大小后淡出，避免糊成一条线。
static float vestLetters(float2 p, float edge) {
    float2 q = float2((p.x + .568) / .174, (p.y + .648) / .165);
    if (q.x < 0 || q.x >= 7 || abs(q.y) > .75) return 0;
    int i = int(q.x);
    float x = fract(q.x) - .5, y = q.y;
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
static float3 vestInk(float3 base, float3 fill, float dist, float edge) {
    float stroke = max(.018, .32 * edge);
    float3 ink = float3(.105, .085, .142);
    return mix(mix(base, ink, cover(dist - stroke, edge)), fill, cover(dist + stroke, edge));
}

static float3 vestPrint(float3 cloth, float2 p, float edge) {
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
    cloth = mix(cloth, ink, cover(dotEye, edge));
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
    cloth = mix(cloth, ink, cover(min(min(ear, nose), min(eye, smile)), edge));

    // 蓝白彩蛋和下方的 PEANUTS 字样。
    float ground = cone(p, float2(-.66, -.506), float2(.694, -.51), .018, .027);
    cloth = mix(cloth, float3(.946, .64, .701), cover(ground, edge));
    float2 egg = p - float2(-.428, -.197);
    float zigzag = abs(fract(egg.x * 5.75) - .5) * .19;
    float band = abs(egg.y + .035 - zigzag);
    float3 stripe = vestInk(white, blue, band - .068, edge);
    cloth = vestInk(cloth, stripe, length(egg * float2(1 + .25 * egg.y, .855)) - .27, edge);
    float2 egg2 = p - float2(-.036, -.329);
    float rings = abs(egg2.y + .037 - 1.75 * egg2.x * egg2.x);
    float3 stripes = vestInk(white, blue, abs(rings - .109) - .043, edge);
    cloth = vestInk(cloth, stripes, length(egg2 * float2(1, .87)) - .19, edge);
    return mix(cloth, ink, vestLetters(p, edge));
}

static float3 printedVest(float3 fur, float3 lilac, GarmentFit fit) {
    float edge = fit.edge;
    float angle = atan2(-fit.lateral, fit.back);
    // 圆领在胸前下探，腹侧下摆略高，前腿开口沿两肩向内收。
    float collar = .126 + .425 * fit.side * fit.side + .59 * (1 - smoothstep(-.18, .62, fit.front)) - fit.rise;
    float hem = fit.along + .96 * fit.span + .32 * fit.back;
    hem = min(hem, fit.rise + 1.002 + .41 * fit.side + smoothstep(-.72, .18, fit.back));
    float across = mix(fit.front, fit.along, .42);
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
    float3 bare = mix(fur, fur * float3(.889, .839, .82), cover(opening, edge));
    return mix(bare * (.80 + .2 * smoothstep(.0, .085, -cloth)), fabric, cover(-cloth, edge));
}
"""
