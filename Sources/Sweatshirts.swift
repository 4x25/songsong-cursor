/// 两款圆领卫衣共用衣身、罗纹和长袖，背面图案分别绘制。
let sweatshirtShader = """
// 同色罗纹横向围一圈，中心略亮，接缝处收紧。小尺寸时淡出细针纹。
static float sweatshirtRib(float t, float grooves, float detail) {
    float roundness = sin(3.14159 * clamp(t, .0, 1.0));
    return .855 + .096 * roundness + .042 * cos(grooves) * detail;
}

static float3 sweatshirtBody(float3 fur, float3 tint, GarmentFit fit, float neckTilt, bool nautical) {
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
    fabric = mix(fabric, binding, cover(rib - 1, 5 * edge));
    return mix(fur * (.81 + .19 * smoothstep(.0, .084, -cloth)), fabric, cover(-cloth, edge));
}

static float3 sweatshirtSleeve(float3 fur, float3 tint, SleeveFit fit, float aa) {
    float t = fit.along;
    float shade = .806 + .19 * fit.normal.z;
    float3 fabric = tint * mix(.965, shade, smoothstep(-.92, -.15, t));
    float cuff = t - .263;
    float detail = 1 - smoothstep(.37, .95, aa);
    float3 binding = tint * sweatshirtRib(cuff / .36, 41 * fit.angle, detail);
    fabric *= .81 + .19 * smoothstep(.0, .134, abs(cuff));
    fabric = mix(fabric, binding, cover(-cuff, aa * .078));
    float end = cuff - .36;
    fur *= .85 + .15 * smoothstep(.0, .09, end);
    return mix(fur, fabric, cover(end, aa * .078));
}
"""
