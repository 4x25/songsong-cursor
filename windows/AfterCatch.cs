using static M;

/// 抓住玩具后，以落地时的肩膀定位坐姿，鼠标跟随的原点保持不变。
readonly struct AfterCatch
{
    public const float Duration = 1.2f;
    readonly Pose landing;

    public AfterCatch(Pose pose) { landing = pose; }

    /// 玩具缩小期间仍按住它，再让后腿跟上、前爪交替收拢。
    public void Rest(ref Pose p, float time, bool sleeping)
    {
        float t = time - 0.25f;
        if (!sleeping && t <= 0) { p = landing; return; }

        // 后腿跟上时肩膀略向前移，坐下和入睡共用同一个落点。
        float offset = landing.chest.x + 2;
        p.chest.x += offset; p.head.x += offset; p.hip.x += offset;
        p.fl.x += offset; p.fr.x += offset; p.hl.x += offset; p.hr.x += offset;
        if (sleeping || time >= Duration) return;

        float rise = smooth(t / 0.62f);
        V3 Lift(V3 from, V3 to, float delay)
        {
            float step = clamp01((t - delay) / 0.28f);
            return V3.Mix(from, to, smooth(step)) + new V3(0, 0, 9 * sin(PI * step));
        }
        p.chest = V3.Mix(landing.chest, p.chest, rise);
        p.hip = V3.Mix(landing.hip, p.hip, rise);
        p.head = V3.Mix(landing.head, p.head, rise);
        p.headYaw = landing.headYaw + (p.headYaw - landing.headYaw) * rise;
        p.headPitch = landing.headPitch + (p.headPitch - landing.headPitch) * rise;
        p.headRoll = landing.headRoll + (p.headRoll - landing.headRoll) * rise;
        p.tailBase = V3.Mix(landing.tailBase, p.tailBase, rise);
        p.tailUp = landing.tailUp + (p.tailUp - landing.tailUp) * rise;
        p.fl = Lift(landing.fl, p.fl, 0.14f); p.fr = Lift(landing.fr, p.fr, 0.4f);
        p.hr = Lift(landing.hr, p.hr, 0); p.hl = Lift(landing.hl, p.hl, 0.26f);
    }
}
