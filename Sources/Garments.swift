/// 用肩部半径归一化，转身或改变体型时，领口、提花和下摆都跟随身体。
let garmentShader = """
struct GarmentFit {
    float lateral, side, back, rise, front, along, span, edge;
};

static GarmentFit fitGarment(float3 pos, Prim body, Prim neck, float aa) {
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

static float3 fleeceVest(float3 fur, float3 tint, GarmentFit fit, float aa) {
    float side = fit.side, back = fit.back, front = fit.front, rise = fit.rise, edge = fit.edge;

    // 半高领只在正面开 V，下摆沿脊柱定位。各距离在布料内为正。
    float collar = .56 + .31 * side + .78 * (1 - smoothstep(-.24, .46, front)) - rise;
    float hem = fit.along + .965 * fit.span + .20 * back;
    // 大开口绕过两条前腿，坐下时与下摆之间仍留出一圈布料。
    float chest = rise + .40 - .55 * front - .29 * side * side;
    float arm = mix(front, fit.along, .44) + .63;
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
    fabric = mix(fabric, cream, cover(trim - 1, edge * 8));
    fur *= .80 + .20 * smoothstep(0.0, .10, -cloth);
    return mix(fur, fabric, cover(-cloth, edge));
}

// 针目随衣身铺开，在小尺寸鼠标上淡出细纹，保留清楚的提花。
static float knitStitch(float u, float v, float aa) {
    float rib = abs(fract(u * 18) - .5);
    return 1 + (.020 * cos(6.283 * rib) + .039 * sin(87 * v - 6.0 * rib)) * (1 - smoothstep(.25, .83, aa));
}

static float3 floralKnit(float3 fur, float3 blue, GarmentFit fit, float aa) {
    float3 ivory = float3(1, .953, .838), mint = float3(.62, .848, .817), pink = float3(1, .675, .755);
    float edge = fit.edge;
    float collar = .425 + .21 * fit.side * fit.side + .93 * (1 - smoothstep(-.35, .66, fit.front)) - fit.rise;
    float hem = fit.along + .98 * fit.span + .20 * fit.back;
    float cloth = min(collar, hem);
    float angle = atan2(fit.side, .62 * (fit.front - fit.back));
    float around = angle * (5 / 3.14159);
    float across = fract(around + .5) - .5;
    float drop = mix(.31 - fit.along, collar, smoothstep(-.40, .65, fit.front));

    // 肩部的薄荷绿人字纹，接一圈奶白花瓣和粉色花芯。
    float stripe = abs(fract(drop * 4.0 - .84 * abs(across)) - .5);
    float3 yoke = mix(ivory, mint, cover(stripe - .265, 4 * edge));
    float flowerRow = .47 + .47 * (1 - smoothstep(.05, .9, fit.front));
    float3 fabric = mix(yoke, blue, smoothstep(flowerRow - .45, flowerRow - .30, drop));
    float dots = cover(abs(drop - flowerRow + .35) - .042, edge) * smoothstep(.05, .42, abs(across));
    fabric = mix(fabric, pink, dots * smoothstep(.59, .79, flowerRow));
    float2 petal = float2(across, (drop - flowerRow) * 1.35);
    float r = length(petal);
    float flower = r - .354 - .082 * cos(5 * atan2(petal.x, petal.y));
    fabric = mix(fabric, ivory, cover(flower, 1.9 * edge));
    fabric = mix(fabric, pink, cover(r - .133, 1.50 * edge));

    // 后背正中同色麻花，腰部收针，圆领和下摆用米白罗纹。
    float cable = fit.side - .090 * abs(sin(hem * 8));
    float braid = (.13 * (1 - smoothstep(.02, .12, abs(cable))) - .055 * (1 - smoothstep(.1, .23, fit.side))) * smoothstep(.65, .93, fit.back);
    float folds = (1 - smoothstep(.20, 1.35, hem)) * sin(hem * 13 - fit.back * 2);
    fabric *= (.94 + .07 * fit.back + .08 * folds + braid) * knitStitch(angle, drop, aa);
    float betweenLegs = smoothstep(.22, .68, fit.front) * (1 - smoothstep(.0, .43, fit.side));
    fabric *= 1 - .35 * betweenLegs * (1 - smoothstep(-1.10, -.44, fit.rise));
    float rib = min(collar / .145, hem / .115);
    float3 trim = ivory * (.88 + .08 * sin(3.14 * rib) + .043 * cos(angle * 60));
    fabric = mix(fabric, trim, cover(rib - 1, edge * 8));
    return mix(fur * (.80 + .20 * smoothstep(.0, .09, -cloth)), fabric, cover(-cloth, edge));
}

// 前腿上下两段共用一套坐标，肘部弯曲时花纹不在接缝处拉长。
struct SleeveFit {
    float along, angle;
    float3 normal;
};

static SleeveFit fitSleeve(float3 pos, Prim arm, Prim body) {
    float3 axis = arm.b.xyz - arm.a.xyz, offset = pos - arm.a.xyz;
    float3 left = normalize(cross(body.up.xyz, body.b.xyz - body.a.xyz));
    float3 forward = normalize(cross(axis, left));
    SleeveFit fit;
    fit.along = dot(offset, axis) / max(dot(axis, axis), .001);
    fit.normal = normalize(offset - axis * fit.along);
    fit.angle = atan2(dot(fit.normal, left), dot(fit.normal, forward));
    return fit;
}

static float3 knitSleeve(float3 fur, float3 blue, SleeveFit fit, float aa) {
    float3 ivory = float3(1, .953, .838), mint = float3(.64, .849, .823);
    float t = fit.along, u = fit.angle * (3 / 3.14159);
    float chevron = abs(fract(t * 2.70 - abs(fract(u) - .5) * .87) - .5);
    float3 yarn = mix(ivory, mint, cover(chevron - .205, aa * .22) * smoothstep(-.47, -.25, t));
    float3 cuff = mix(blue, float3(1, .726, .786), smoothstep(.22, .4, abs(fract(u * 2) - .5)));
    yarn = mix(yarn, cuff, cover(abs(t - .77) - .065, aa * .07));
    yarn = mix(yarn, ivory * (.94 + .05 * cos(u * 55)), smoothstep(.83, .86, t));
    yarn *= (.79 + .21 * fit.normal.z) * knitStitch(u * .56, t, aa);
    float end = t - 1.04;
    float shadow = 1 - smoothstep(.0, .10, abs(end));
    return mix(fur, yarn, cover(end, aa * .08)) * (1 - .15 * shadow);
}

// 背后的绒布小恐龙。横向沿背部圆弧展开，纵向从腰往肩，脚朝下摆。
static float3 dinoPatch(float3 cloth, float3 green, float2 p, float edge) {
    float3 ink = float3(.18, .115, .092), ivory = float3(1, .979, .893);
    float3 yellow = float3(1, .799, .18);
    float2 bud = p - float2(-1.325, .013);
    float flower = length(bud) - .14 - .028 * cos(5 * atan2(bud.x, bud.y));
    cloth = mix(cloth, float3(1, .375, .115), cover(flower, edge));
    cloth = mix(cloth, yellow, cover(length(bud) - .06, edge));
    float vine = abs(bud.y - .36 - .067 * sin(22 * bud.x)) - .029;
    cloth = mix(cloth, yellow, cover(max(vine, abs(bud.x - .13) - .39), edge));
    if (abs(p.x) > 1 || abs(p.y) > .93) return cloth;

    // 圆头的黄色背刺和外翻的小尾巴。
    float spines = cone(p, float2(.46,.39), float2(.70,.48), .129, .068);
    spines = min(spines, cone(p, float2(.57,.22), float2(.79,.19), .142, .085));
    spines = min(spines, cone(p, float2(.55,.02), float2(.723,-.102), .136, .074));
    cloth = mix(cloth, yellow * (.90 + .14 * smoothstep(.0, .09, -spines)), cover(spines, edge));
    float head = length((p - float2(.062,.22)) * float2(.78, 1)) - .453;
    float snout = length(p - float2(-.365,.178)) - .302;
    float body = length((p - float2(-.036,-.242)) * float2(.71, 1)) - .389;
    float tail = cone(p, float2(.346,-.38), float2(.692,-.45), .161, .097);
    float shape = smin(smin(head, snout, .119), smin(body, tail, .103), .195);
    float seam = max(.018, edge * .33);
    float relief = smoothstep(.0, .112, -shape);
    float3 plush = green * (.79 + .197 * relief + .066 * p.y);
    float belly = length((p - float2(-.16,-.296)) * float2(.86, 1)) - .198;
    plush = mix(plush, ivory * (.853 + .153 * smoothstep(.0, .062, -belly)), cover(belly, edge));

    // 一对小眼睛、弯眉、粉色的嘴和一颗白色乳牙。
    float2 face = float2(p.x + .116, p.y - .265 + .076 * p.x);
    float2 eyes = float2(abs(face.x) - .146, face.y);
    float eye = length(eyes * float2(1, .69)) - .038;
    float brow = cone(eyes, float2(-.048,.123), float2(.052,.145), .013, .019);
    plush = mix(plush, ink, cover(min(eye, brow), edge));
    float mouth = length(float2(max(abs(face.x) - .161, .0), face.y + .184 + .84 * face.x * face.x)) - .096;
    plush = mix(plush, ink, cover(mouth - seam, edge));
    plush = mix(plush, float3(1, .555, .559), cover(mouth + seam, edge));
    float tooth = length((face - float2(.113,-.11)) * float2(1.05, .82)) - .046;
    plush = mix(plush, ivory, cover(max(tooth, mouth + seam), edge));
    float highlight = length((p - float2(.36,.185)) * float2(.42, 1)) - .032;
    plush = mix(plush, ivory, .62 * cover(highlight, edge));
    cloth *= .78 + .22 * smoothstep(.0, .089, shape);
    cloth = mix(cloth, ink, cover(shape - seam, edge));
    cloth = mix(cloth, plush, cover(shape + seam, edge));

    // 小手和脚垫压在黑色包边上，内沿留一点绒布投影。
    float hands = cone(p, float2(.341,-.081), float2(.29,-.275), .132, .121);
    hands = min(hands, cone(p, float2(-.557,-.049), float2(-.683,-.235), .098, .103));
    float feet = cone(p, float2(-.368,-.502), float2(-.465,-.657), .123, .115);
    feet = min(feet, cone(p, float2(.134,-.546), float2(.16,-.713), .145, .121));
    float pads = min(hands, feet);
    cloth *= 1 - .54 * (1 - smoothstep(.014, .037 + edge, abs(pads)));
    float3 pad = green * (.84 + .19 * smoothstep(.0, .098, -pads));
    return mix(cloth, pad, cover(pads + .009, edge));
}

// 领口和门襟共用脖子的坐标，避免立领转到侧面时被胸片截断。
static float3 colorblockBody(float3 fur, float3 green, GarmentFit fit, float aa) {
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
    cloth = mix(cloth, ribbing, cover(hem - .16, edge));

    float neck = fit.rise - .208 - .04 * fit.side;
    float collar = mix(neck, fit.along - .025, smoothstep(.05, .84, fit.back));
    float roll = .057 * sin(15 * collar) - .097 * (1 - smoothstep(.0, .043, abs(collar - .28)));
    cloth *= .83 + .17 * smoothstep(.0, .085, abs(collar));
    cloth = mix(cloth, green * (.943 + roll + .031 * fit.back), cover(-collar, edge));
    float seam = fit.lateral + .147;
    float crease = .245 * (1 - smoothstep(.0, .043 + edge, abs(seam)));
    float stitches = .075 * cover(abs(fit.side - .19) - .012, edge) * smoothstep(-.5, .3, sin(83 * fit.rise));
    float front = smoothstep(.38, .79, fit.front);
    cloth *= 1 + front * (.048 * cover(fit.side - .13, edge) - crease - stitches);
    return mix(fur * (.80 + .20 * smoothstep(.0, .09, -hem)), cloth, cover(-hem, edge));
}

static float3 colorblockSleeve(float3 fur, float3 green, SleeveFit fit, float aa) {
    float t = .485 + .50 * fit.along;
    float cuff = t - .488;
    float ribs = cos(36 * fit.angle) * (1 - smoothstep(.40, 1.0, aa));
    float fold = sin(29 * t + fit.normal.x * 1.8) * smoothstep(.14, .45, t);
    float3 sleeve = green * (.88 + .13 * fit.normal.z + .073 * fold);
    float3 knit = green * (.85 + .054 * ribs + .097 * sin(23 * cuff));
    sleeve = mix(sleeve, knit, smoothstep(-.015, .008, cuff));
    sleeve *= 1 - .14 * (1 - smoothstep(.0, .035, abs(cuff))) - .20 * smoothstep(.582, .629, t);
    return mix(sleeve, fur, cover(.625 - t, aa * .047));
}
"""
