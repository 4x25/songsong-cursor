using static M;

/// 兔毛球和前爪共用落点和抓住时刻。坐标相对小猫起跳前的位置，x 向前，z 向上。
readonly struct FurBall
{
    public const float Size = 11.5f;
    public const float FirstBounce = 1.04f, CaughtAt = 1.38f;
    public const float Duration = CaughtAt + 1.45f;
    const float LaunchHeight = 88, BounceX = 72, Landing = 86;
    public readonly V3 center;
    public readonly float radius, compression;

    public FurBall(float time, float show)
    {
        center = Position(time);
        radius = Size * show;
        // 落地瞬间绒毛压紧、回弹，抓住后保留一点受压的形变。
        float bounce = 1 - smooth(abs(time - FirstBounce) / 0.085f);
        float grip = smooth((time - CaughtAt + 0.035f) / 0.09f);
        compression = 0.19f * bounce + grip * (0.18f - 0.1f * smooth((time - CaughtAt - 0.06f) / 0.2f));
    }

    /// 从身后越过头顶，在前方弹一下，抓住后停在落点。
    public static V3 Position(float t)
    {
        if (t < FirstBounce)
        {
            float flight = clamp01((t - 0.12f) / (FirstBounce - 0.12f));
            return new V3(-95 + (BounceX + 95) * flight, 0, LaunchHeight + (Size - LaunchHeight) * flight + 260 * flight * (1 - flight));
        }
        float u = clamp01((t - FirstBounce) / (CaughtAt - FirstBounce));
        return new V3(BounceX + (Landing - BounceX) * u, 0, Size + 35 * u * (1 - u));
    }

    /// 先扭头看向身后，再抬头追球、伏低蓄力。前爪先落地，后脚随后跟上。
    public static void Pose(ref Pose p, float t, float side)
    {
        float glance = side * (1 - smooth((t - 0.24f) / 0.46f));
        float up = 0.45f * abs(glance) + 0.88f * sin(PI * smooth((t - 0.14f) / 0.7f));
        float load = smooth((t - 0.63f) / 0.32f) * (1 - smooth((t - 0.95f) / 0.16f));
        float jump = clamp01((t - 0.95f) / (CaughtAt - 0.95f));
        float air = 4 * jump * (1 - jump), drive = smooth(jump);
        float peek = smooth((t - CaughtAt - 0.52f) / 0.32f);
        float settle = sin(PI * smooth((t - CaughtAt + 0.04f) / 0.25f));

        // 用抓球点定位肩、胯与后爪，调远落点时整只猫一起向前扑。
        p.lift = 15 * air;
        p.hip = new V3(-16 - 6 * load + (Landing - 44) * drive, 0, 31 - 8 * load + 4 * air - 5 * drive);
        p.chest = new V3(11 - 7 * load + (Landing - 39) * drive, 5 * glance, 32 - 14 * load - 14 * drive - 3 * settle);
        p.head = p.chest + new V3(12 - 17 * abs(glance) - 5 * drive, 9 * glance, 24 + 4 * up - 6 * load - 6 * drive + 6 * peek);
        p.headYaw = 1.95f * glance;
        p.headPitch = 0.08f + 0.78f * up - 0.5f * smooth((t - 0.65f) / 0.35f) + 0.44f * peek;
        p.headRoll = -0.13f * glance + 0.09f * peek;
        p.earBack = 0.18f * load + 0.38f * air;

        float reach = smooth(jump / 0.94f);
        // 前伸量随落地收敛，爪尖不越过球再回拉。
        float startX = 14 + 7 * air;
        float pawX = startX + (Landing - 3.2f - startX) * reach;
        float spread = 8 + 7 * air + 4 * drive;
        p.fl = new V3(pawX, spread, 5 + 13 * air + 3 * drive);
        p.fr = new V3(pawX - 4 * air, -spread, p.fl.z);
        float legs = smooth((t - 1.14f) / 0.32f);
        p.hl = new V3(-19 - 10 * air + (Landing - 45) * legs, 9, 5 + 10 * air);
        p.hr = new V3(p.hl.x - 4 * air, -9, p.hl.z);
        p.tailUp = 0.65f + 0.52f * load - 0.52f * air + 0.25f * drive;
        p.tailSide = side * (0.4f + 0.18f * sin(t * 8));
        p.tailCurl = 0.1f;
    }
}
