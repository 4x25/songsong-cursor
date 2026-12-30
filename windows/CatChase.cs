using System;
using static M;

/// 小猫沿脚下的身体中线追赶光点，摆头、呼吸和原地动作不改变这条线。
sealed class CatChase
{
    public float target = -3 * PI / 4;  // 屏幕角
    float angularSpeed, dragReach;
    Style stanceStyle;
    readonly float[] reaches = new float[24];

    /// 在屏幕上沿短弧转向，再还原为骨骼的地面角，避免经过正前方时突然加速。
    public float Turn(float heading, float dt)
    {
        var axis = Rig.ProjectGround(cos(heading), sin(heading));
        float angle = (float)Math.Atan2(axis.y, axis.x);
        float delta = wrapAngle(target - angle);
        // 接近掉头时延续已开始的转向，避免微小的鼠标抖动反复切换左右。
        if (abs(delta) > PI - 0.12f && delta * angularSpeed < 0) delta = -delta;
        // 临界阻尼的解析步进。限制大角度时的目标差，持续转速约为 9 弧度/秒。
        const float omega = 24;
        float error = clamp(delta, -0.75f, 0.75f);
        float decay = (float)Math.Exp(-omega * dt);
        float change = (angularSpeed - omega * error) * dt;
        angularSpeed = (angularSpeed - omega * change) * decay;
        return Rig.GroundHeading(angle + error + (change - error) * decay);
    }

    public void ResetMotion() { angularSpeed = 0; dragReach = 0; }

    /// 换造型时每隔 15° 测一次中性站姿。环形 Catmull-Rom 插值使前缘从爪尖切到
    /// 鼻尖、耳尖时距离和速度都连续，也省去转身时每帧再构建一套静止骨骼。
    float StandingReach(V2 axis, Style style)
    {
        int count = reaches.Length;
        float step = 2 * PI / count;
        if (stanceStyle != style)
        {
            for (int j = 0; j < count; j++)
            {
                float angle = j * step;
                var rig = Rig.Build(Pose.Rest, style, Rig.GroundHeading(angle), EyeMode.open, -1, 0);
                reaches[j] = rig.ForwardReach(new V2(cos(angle), sin(angle)));
            }
            stanceStyle = style;
        }
        float index = (float)Math.Atan2(axis.y, axis.x) / step, t = frac(index);
        int i = (int)Math.Floor(index) + count;
        float a = reaches[(i - 1) % count], b = reaches[i % count];
        float c = reaches[(i + 1) % count], d = reaches[(i + 2) % count];
        float slopes = (c - a) * (1 - t) + (b - d) * t;
        return b + (c - b) * smooth(t) + 0.5f * slopes * t * (1 - t);
    }

    /// 用中性站姿计算前缘，拖动、追赶和缩放只改变沿中线的距离。
    public P2 Feet(P2 pointer, P2 tracked, Animator anim, Style style, RigFrame frame, double scale, double dt)
    {
        var axis = Rig.ProjectGround(cos(anim.heading), sin(anim.heading));
        float length = hypot(axis.x, axis.y);
        axis.x /= length; axis.y /= length;
        float reach = StandingReach(axis, style);
        float crouch = anim.act == Act.drag ? frame.ForwardReach(axis) - reach : 0;
        dragReach += (crouch - dragReach) * (float)(1 - Math.Exp(-15 * dt));
        double lag = Math.Max(0, (pointer.x - tracked.x) * axis.x + (pointer.y - tracked.y) * axis.y);
        double limit = 72 * scale;
        double distance = (reach + dragReach) * scale + 8 + limit * Math.Tanh(lag / limit);
        // 地面基准在脚底下方 1 点，正侧面时光点仍与脚边齐平。
        return new P2(pointer.x - axis.x * distance, pointer.y - axis.y * distance + 1);
    }
}
