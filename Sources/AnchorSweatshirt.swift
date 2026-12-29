/// 米白卫衣的航海印花。通过笔画距离绘制，换色时留白透出衣料本色。
let anchorSweatshirtShader = """
// 顶部拱形 PACIFIC，放大时每个字母中间露出一条细线。
static float pacificTitle(float2 p, float edge) {
    float u = p.x / .30 + 3.5;
    float x = fract(u) - .5, y = (p.y - .701 + .159 * p.x * p.x) / .30;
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
static float anchorYear(float2 p, float edge) {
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
static float anchorLetter(float2 p, int i, float edge) {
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

static float3 anchorPrint(float3 cloth, float angle, GarmentFit fit, float neckTilt) {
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
        float mark = anchorLetter(float2(fract(u) - .5, (y + .07) / .167), glyph, edge / .17);
        ink = mix(ink, mark, fine);
    }
    float baseline = y + .823 - .134 * x * x;
    if (abs(baseline) < .135 && x < .9685) {
        float u = p.x / .149 + 6.5;
        int i = int(u);
        if (i != 5) {
            float mark = anchorLetter(float2(fract(u) - .5, baseline / .14), i, edge / .14);
            ink = max(ink, mark * fine);
        }
    }
    return mix(cloth, float3(.055, .12, .236), ink);
}
"""
