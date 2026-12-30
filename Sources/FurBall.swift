import Foundation

/// 兔毛球和前爪共用落点和抓住时刻。坐标相对小猫起跳前的位置，x 向前，z 向上。
struct FurBall {
    static let size: Float = 11.5
    static let firstBounce: Float = 1.04, caughtAt: Float = 1.38
    static let duration = caughtAt + 1.45
    private static let launchHeight: Float = 88, bounceX: Float = 72, landing: Float = 86
    let center: V3
    let radius: Float
    let compression: Float

    init(time: Float, show: Float) {
        center = Self.position(at: time)
        radius = Self.size * show
        // 落地瞬间绒毛压紧、回弹，抓住后保留一点受压的形变。
        let bounce = 1 - smooth(abs(time - Self.firstBounce) / 0.085)
        let grip = smooth((time - Self.caughtAt + 0.035) / 0.09)
        compression = 0.19 * bounce + grip * (0.18 - 0.1 * smooth((time - Self.caughtAt - 0.06) / 0.2))
    }

    /// 从身后越过头顶，在前方弹一下，抓住后停在落点。
    static func position(at t: Float) -> V3 {
        if t < firstBounce {
            let u = clamp01((t - 0.12) / (firstBounce - 0.12))
            return V3(mix(-95, bounceX, u), 0, mix(launchHeight, size, u) + 260 * u * (1 - u))
        }
        let u = clamp01((t - firstBounce) / (caughtAt - firstBounce))
        return V3(mix(bounceX, landing, u), 0, size + 35 * u * (1 - u))
    }

    /// 先扭头看向身后，再抬头追球、伏低蓄力。前爪先落地，后脚随后跟上。
    static func pose(_ p: inout Pose, _ t: Float, side: Float) {
        let glance = side * (1 - smooth((t - 0.24) / 0.46))
        let up = 0.45 * abs(glance) + 0.88 * sin(.pi * smooth((t - 0.14) / 0.7))
        let load = smooth((t - 0.63) / 0.32) * (1 - smooth((t - 0.95) / 0.16))
        let jump = clamp01((t - 0.95) / (caughtAt - 0.95))
        let air = 4 * jump * (1 - jump), drive = smooth(jump)
        let peek = smooth((t - caughtAt - 0.52) / 0.32)
        let settle = sin(.pi * smooth((t - caughtAt + 0.04) / 0.25))

        // 用抓球点定位肩、胯与后爪，调远落点时整只猫一起向前扑。
        p.lift = 15 * air
        p.hip = V3(-16 - 6 * load + (landing - 44) * drive, 0, 31 - 8 * load + 4 * air - 5 * drive)
        p.chest = V3(11 - 7 * load + (landing - 39) * drive, 5 * glance, 32 - 14 * load - 14 * drive - 3 * settle)
        p.head = p.chest + V3(12 - 17 * abs(glance) - 5 * drive, 9 * glance, 24 + 4 * up - 6 * load - 6 * drive + 6 * peek)
        p.headYaw = 1.95 * glance
        p.headPitch = 0.08 + 0.78 * up - 0.5 * smooth((t - 0.65) / 0.35) + 0.44 * peek
        p.headRoll = -0.13 * glance + 0.09 * peek
        p.earBack = 0.18 * load + 0.38 * air

        let reach = smooth(jump / 0.94)
        // 前伸量随落地收敛，爪尖不越过球再回拉。
        let pawX = mix(14 + 7 * air, landing - 3.2, reach)
        let spread = 8 + 7 * air + 4 * drive
        p.fl = V3(pawX, spread, 5 + 13 * air + 3 * drive)
        p.fr = V3(pawX - 4 * air, -spread, p.fl.z)
        let legs = smooth((t - 1.14) / 0.32)
        p.hl = V3(-19 - 10 * air + (landing - 45) * legs, 9, 5 + 10 * air)
        p.hr = V3(p.hl.x - 4 * air, -9, p.hl.z)
        p.tailUp = 0.65 + 0.52 * load - 0.52 * air + 0.25 * drive
        p.tailSide = side * (0.4 + 0.18 * sin(t * 8))
        p.tailCurl = 0.1
    }
}

let furBallShader = """
// 在球体局部坐标插值，飞行时绒毛不会逐帧闪烁。
static float furNoise(float2 p) {
    float2 q = floor(p), t = fract(p);
    t = t * t * (3 - 2 * t);
    float a = mix(hash(q), hash(q + float2(1, 0)), t.x);
    float b = mix(hash(q + float2(0, 1)), hash(q + float2(1, 1)), t.x);
    return mix(a, b, t.y) - .5;
}

// 绒毛单独混合透明度，保留前爪遮挡，压扁时下缘仍贴地。
static float4 drawFurBall(float4 base, float2 p, Prim ball, float depth, float aa) {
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
    float3 brown = mix(float3(.30, .155, .10), float3(.88, .65, .46), clamp(light, 0.0, 1.0));
    brown += (.16 * tufts + .21 * hairs + .16 * down * detail) * (.66 + .34 * smoothstep(.12, .65, r));
    brown += float3(.11, .12, .13) * smoothstep(.68, 1.17, r);
    return mix(base, float4(brown, 1), visible * opacity);
}
"""
