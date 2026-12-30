using System;
using static M;

/// 棒尖、前肩和后胯沿同一条圆弧先后转动，光标跟随的中心保持不动。
readonly struct Wand
{
    const float Lap = 1f / 3, Laps = 3;
    const float Start = 0.1f, Ramp = 0.2f;
    const float BrakeAt = Start + Ramp / 2 + (Laps - 0.5f) * Lap;
    const float Braking = 1.5f * Lap;
    public const float CaughtAt = BrakeAt + Braking;
    public const float Duration = CaughtAt + 1.25f;
    const float Thickness = 2.3f;
    const float LeadTime = Lap * 0.135f, HipDelay = Lap * 0.062f;
    const float Surge = 0.22f;
    const float MaxTilt = PI / 6;

    public readonly V3 tip, end;
    public readonly float radius;
    public readonly V3 frontAxis, rearAxis;

    public Wand(float time, float show)
    {
        radius = Thickness * show;
        var chase = new Chase(time);
        tip = Rotate(new V3(chase.distance, 0, radius), chase.lead);
        // 棒尖贴地，棒身沿圆的正切方向前倾，停下时回正。
        var axis = new V3(0, sin(chase.tilt), cos(chase.tilt));
        end = tip + Rotate(axis, chase.lead) * (74 * show);
        frontAxis = Rotate(new V3(1, 0, 0), chase.shoulder * show);
        rearAxis = Rotate(new V3(1, 0, 0), chase.hip * show);
    }

    /// 最后半圈用半秒收速。剩余角度按时间的三次方减小，转速连续降到零。
    static (float angle, float speed) Motion(float t)
    {
        if (t >= BrakeAt)
        {
            float left = clamp01((CaughtAt - t) / Braking);
            return (2 * PI * Laps - PI * left * left * left, left * left);
        }
        float u = max(0, t - Start), up = min(u, Ramp);
        return ((u - up + up * up / (2 * Ramp)) * (2 * PI / Lap), up / Ramp);
    }

    /// 每圈前半段猫稍慢、棒稍快，后半段猫蹬地赶上。每圈的总转角保持不变。
    public static float Turn(float t)
    {
        float angle = Motion(t).angle;
        return angle - Surge * (1 - cos(angle));
    }

    static V3 Rotate(V3 p, float angle)
    {
        float c = cos(angle), s = sin(angle);
        return new V3(p.x * c - p.y * s, p.x * s + p.y * c, p.z);
    }

    public static V3 Tip(float t) => new Wand(t, 1).tip;

    /// 用同一组角度定位棒尖和肩胯。每圈扑一次，最后一扑停在双爪落地的姿势。
    readonly struct Chase
    {
        public readonly float angle, lead, hip, tilt;
        public readonly float phase, reach;
        public float shoulder => lead * 0.56f;
        public float distance => 40 + 13 * reach;

        public Chase(float time)
        {
            angle = Turn(time);
            var (rodAngle, speed) = Motion(time + LeadTime);
            lead = rodAngle + Surge * (1 - cos(rodAngle)) - angle;
            hip = Turn(time - HipDelay) - angle;
            // 按峰值转速归一化，最快时棒身相对竖直方向前倾 30°。
            tilt = MaxTilt * speed * (1 + Surge * sin(rodAngle)) / (1 + Surge);
            float turns = angle / (2 * PI);
            phase = frac(clamp(turns - 0.25f, 0, Laps - 1 + 0.68f));
            reach = smooth((phase - 0.14f) / 0.3f) * (1 - smooth((phase - 0.68f) / 0.32f));
        }
    }

    /// 两次前扑之间用小步换脚，着地的爪子逆向抵消身体旋转。
    const float StrideAngle = PI / 2;

    static V3 Paw(float x, float y, float phase)
    {
        float q = frac(phase), swing = max(0, 2 * q - 1);
        float a = (0.25f - q + smooth(swing)) * StrideAngle;
        float lift = sin(PI * swing);
        return new V3(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a), 5 + 7 * lift);
    }

    public static void Pose(ref Pose p, float t)
    {
        var chase = new Chase(t);
        float lead = chase.lead, shoulder = chase.shoulder, hip = chase.hip;
        float frontStep = (chase.angle + shoulder) / StrideAngle, rearStep = (chase.angle + hip) / StrideAngle;
        float q = chase.phase, reach = chase.reach;
        var target = Rotate(new V3(chase.distance, 0, Thickness), lead);
        float hold = smooth((t - CaughtAt + 0.2f) / 0.17f), peek = smooth((t - CaughtAt - 0.12f) / 0.32f);
        float run = 1 - hold;
        // 追逐时一直保持前低后高，蹬地时后胯先起，前胸继续向下探。
        float crouch = sin(PI * clamp01(q / 0.29f));
        float air = sin(PI * clamp01((q - 0.19f) / 0.46f));
        float kick = sin(PI * clamp01((q - 0.23f) / 0.6f)) * run;
        float land = smooth((q - 0.51f) / 0.17f) * (1 - smooth((q - 0.68f) / 0.22f));
        p.lift = 8 * air;
        p.hip = Rotate(new V3(-15 - 3 * crouch + 5 * reach, 0, 31 - 3 * crouch + 3 * kick), hip);
        p.chest = Rotate(new V3(11 - 2 * crouch, 0, 19 - 3 * crouch - 2 * air - 3 * land), shoulder);
        p.chest += Rotate(new V3(11 * reach + 3 * hold, 0, 0), lead);
        var neck = Rotate(new V3(10 - 3 * reach - 2 * peek, 0, 0), lead * 0.9f);
        p.head = p.chest + neck;
        p.head.z = p.chest.z + 18 + 6 * peek + sin(t * 8) * hold;
        p.headYaw = (float)Math.Atan2(target.y - p.head.y, target.x - p.head.x);
        p.headPitch = -0.42f + 0.11f * run + 0.1f * crouch + 0.36f * peek;
        p.headRoll = -0.12f * run + 0.06f * sin(t * 6);
        p.earBack = 0.24f * run + 0.24f * air;
        V3 Grab(float side, float step)
        {
            var stride = Rotate(Paw(20, side * 11.5f, step), shoulder);
            var stretch = Rotate(new V3(39, side * 7.5f, 5 + 6 * air), lead - 0.19f);
            var grip = Rotate(new V3(chase.distance, side * 6, 5), lead) - Rotate(new V3(3.2f, 0, 0), shoulder);
            // 爪子比棒尖稍晚伸出、稍早收回，最后一次才扑中。
            var extended = V3.Mix(stride, stretch, reach * reach);
            return V3.Mix(extended, grip, hold);
        }
        V3 PushOff(float side, float step)
        {
            var stride = Paw(-16, side * 10, step);
            var thrust = new V3(-31, side * 8, 5 + 8 * kick);
            var extended = V3.Mix(stride, thrust, kick);
            return V3.Mix(Rotate(extended, hip), new V3(-15, side * 9, 5), hold);
        }
        p.fl = Grab(1, frontStep); p.fr = Grab(-1, frontStep + 0.5f);
        p.hl = PushOff(1, rearStep + 0.55f); p.hr = PushOff(-1, rearStep + 0.05f);
        p.tailBase = Rotate(p.tailBase, hip);
        p.tailUp = 0.44f + 0.56f * hold - 0.28f * kick + 0.13f * sin(t * 8);
        p.tailSide = 0.72f * run + 0.24f * sin(t * 7);
        p.tailCurl = 0.11f; p.tailSideCurl = 0.1f;
    }
}
