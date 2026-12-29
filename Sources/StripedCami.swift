/// 彩条吊带。细肩带与领口、袖窿、下摆用同一圈焦糖棕包边。
let stripedCamiShader = """
// 背片横条沿脊柱排列，绕到前胸后沿胸片往下排。
static float3 camiStripes(float3 pink, GarmentFit fit) {
    float rows = 5.4 / (fit.span + .26);
    float chest = smoothstep(.26, .74, fit.front);
    float t = fract(mix((.08 - fit.along) * rows, .31 - 2.22 * fit.rise, chest));
    float blur = min(fit.edge * rows, .36);
    float3 coral = pink * float3(.96, .77, .81);
    float3 cloth = mix(pink, float3(.725, .657, .615), cover(.18 - t, blur));
    cloth = mix(cloth, float3(.822, .623, .478), cover(.34 - t, blur));
    cloth = mix(cloth, float3(1, .967, .867), cover(.50 - t, blur));
    cloth = mix(cloth, coral, cover(.67 - t, blur));
    cloth = mix(cloth, pink, cover(.82 - t, blur));

    // 细罗纹只在放大预览时可见。
    float angle = atan2(fit.side, fit.back);
    return cloth * (1 + .038 * cos(84 * angle) * (1 - smoothstep(.013, .042, fit.edge)));
}

static float3 stripedCami(float3 fur, float3 pink, GarmentFit fit) {
    float edge = fit.edge;
    // 肩带按固定斜率从胸口延伸到肩头，只在领口和背片的连接处倒圆。
    float strap = .50 * fit.side + .22 * fit.back + .035;
    float neckline = .018 - smin(.0, -strap, .096) - fit.rise;
    float collar = -smin(fit.along - .04, -neckline, .5);
    float hem = fit.along + .94 * fit.span + .41 * fit.back;
    hem = min(hem, fit.rise + 1.07 + .30 * fit.side + smoothstep(-.80, .15, fit.back));

    // 袖窿上沿与领口平行，留下细肩带。前腿间收窄，往腹部再放开。
    float across = mix(fit.front, fit.along, .55);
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
    binding = mix(binding, float3(1, .855, .677), .34 * stitches * (1 - smoothstep(.022, .057, edge)));
    fabric = mix(fabric, binding, cover(cloth - .126, edge));
    fur *= .80 + .20 * smoothstep(.0, .09, -cloth);
    return mix(fur, fabric, cover(-cloth, edge));
}
"""
