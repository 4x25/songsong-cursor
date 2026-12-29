/// 浅绿卫衣的双麻花辫小姑娘印花。
let mintSweatshirtShader = """
// 印花共用暖棕描边。缩到鼠标大小时保留轮廓。
static float3 sweatshirtInk(float3 base, float3 paint, float d, float edge) {
    float stroke = max(.016, .31 * edge);
    float3 ink = float3(.218, .131, .135);
    base = mix(base, ink, cover(d - stroke, edge));
    return mix(base, paint, cover(d + stroke, edge));
}

// 左右各一根辫子，发束交叠着向外收细，末端系珊瑚红蝴蝶结。
static float3 sweatshirtBraid(float3 cloth, float2 p, float edge) {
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
    return mix(cloth, float3(1, .773, .462), cover(length(tie) - .036, edge));
}

static float3 sweatshirtGirl(float3 cloth, float2 p, float edge) {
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
    cloth = mix(cloth, yellow, cover(button, edge));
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
    cloth = mix(cloth, ink, cover(fringe - .012, edge) * cover(cheeks - .018, edge));
    cloth = mix(cloth, hair, cover(fringe + .005, edge) * cover(cheeks - .042, edge));
    float shine = cone(h, float2(-.317, .46), float2(-.191, .534), .022, .031);
    shine = min(shine, length(h - float2(-.109, .566)) - .024);
    cloth = mix(cloth, float3(.718, .428, .303), .76 * cover(shine, edge));
    float blush = length((face - float2(.303, -.012)) * float2(.65, 1)) - .065;
    cloth = mix(cloth, float3(1, .51, .479), .84 * cover(blush, edge + .04));
    float2 eye = face - float2(.189, .084);
    float eyes = length(eye * float2(1, .724)) - .05;
    float smile = max(abs(length(h - float2(.0, .008)) - .104) - .016, h.y + .046);
    cloth = mix(cloth, ink, cover(min(eyes, smile), edge));
    float glint = length(eye - float2(.011, .026)) - .015;
    return mix(cloth, ivory, cover(glint, edge) * (1 - smoothstep(.022, .066, edge)));
}
"""
