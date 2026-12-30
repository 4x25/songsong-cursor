import Foundation
import simd

/// 小猫沿脚下的身体中线追赶光点，摆头、呼吸和原地动作不改变这条线。
struct CatChase {
    var target: Float = -3 * .pi / 4  // 屏幕角
    private var angularSpeed: Float = 0
    private var stanceStyle: Style?
    private var reaches: [Float] = []
    private var dragReach: Float = 0

    /// 在屏幕上沿短弧转向，再还原为骨骼的地面角，避免经过正前方时突然加速。
    mutating func turn(from heading: Float, dt: Float) -> Float {
        let axis = projectGround(cos(heading), sin(heading))
        let angle = atan2(axis.y, axis.x)
        var delta = wrapAngle(target - angle)
        // 接近掉头时延续已开始的转向，避免微小的鼠标抖动反复切换左右。
        if abs(delta) > .pi - 0.12 && delta * angularSpeed < 0 {
            delta = -delta
        }
        // 临界阻尼的解析步进。限制大角度时的目标差，持续转速约为 9 弧度/秒。
        let omega: Float = 24
        let error = max(-0.75, min(0.75, delta))
        let decay = exp(-omega * dt)
        let change = (angularSpeed - omega * error) * dt
        angularSpeed = (angularSpeed - omega * change) * decay
        return groundHeading(angle + error + (change - error) * decay)
    }

    mutating func resetMotion() { angularSpeed = 0; dragReach = 0 }

    /// 换造型时每隔 15° 测一次中性站姿。环形 Catmull-Rom 插值使前缘从爪尖切到
    /// 鼻尖、耳尖时距离和速度都连续，也省去转身时每帧再构建一套静止骨骼。
    private mutating func standingReach(_ axis: V2, style: Style) -> Float {
        let count = 24, step = 2 * Float.pi / Float(count)
        if stanceStyle != style {
            reaches = (0..<count).map { i in
                let angle = Float(i) * step
                let rig = buildRig(Pose(), style: style, heading: groundHeading(angle), eyes: .open, spinner: -1, time: 0)
                return rig.forwardReach(V2(cos(angle), sin(angle)))
            }
            stanceStyle = style
        }
        let index = atan2(axis.y, axis.x) / step
        let i = Int(floor(index)) + count, t = frac(index)
        let a = reaches[(i - 1) % count], b = reaches[i % count]
        let c = reaches[(i + 1) % count], d = reaches[(i + 2) % count]
        let slopes = mix(c - a, b - d, t)
        return mix(b, c, smooth(t)) + 0.5 * slopes * t * (1 - t)
    }

    /// 用中性站姿计算前缘，拖动、追赶和缩放只改变沿中线的距离。
    mutating func feet(behind pointer: CGPoint, tracked: CGPoint, anim: Animator, style: Style,
                       frame: RigFrame, scale: CGFloat, dt: Double) -> CGPoint {
        let heading = anim.heading
        let axis = simd_normalize(projectGround(cos(heading), sin(heading)))
        let reach = standingReach(axis, style: style)
        let crouch = anim.act == .drag ? frame.forwardReach(axis) - reach : 0
        dragReach += (crouch - dragReach) * Float(1 - exp(-15 * dt))
        let x = CGFloat(axis.x), y = CGFloat(axis.y)
        let lag = max(0, (pointer.x - tracked.x) * x + (pointer.y - tracked.y) * y)
        let limit = 72 * scale
        let distance = CGFloat(reach + dragReach) * scale + 8 + limit * tanh(lag / limit)
        // 地面基准在脚底下方 1 点，正侧面时光点仍与脚边齐平。
        return CGPoint(x: pointer.x - x * distance, y: pointer.y - y * distance + 1)
    }
}
