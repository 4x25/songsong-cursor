import Foundation
import simd

/// 棒尖、前肩和后胯沿同一条圆弧先后转动，光标跟随的中心保持不动。
struct Wand {
    private static let lap: Float = 1 / 3, laps: Float = 3
    private static let start: Float = 0.1, ramp: Float = 0.2
    private static let brakeAt = start + ramp / 2 + (laps - 0.5) * lap
    private static let braking = 1.5 * lap
    static let caughtAt = brakeAt + braking
    static let duration = caughtAt + 1.25
    private static let thickness: Float = 2.3
    private static let leadTime = lap * 0.135, hipDelay = lap * 0.062
    private static let surge: Float = 0.22
    private static let maxTilt: Float = .pi / 6

    let tip: V3
    let end: V3
    let radius: Float
    let frontAxis: V3
    let rearAxis: V3

    init(time: Float, show: Float) {
        radius = Self.thickness * show
        let chase = Chase(time)
        tip = Self.rotate(V3(chase.distance, 0, radius), by: chase.lead)
        // 棒尖贴地，棒身沿圆的正切方向前倾，停下时回正。
        let axis = V3(0, sin(chase.tilt), cos(chase.tilt))
        end = tip + Self.rotate(axis, by: chase.lead) * (74 * show)
        frontAxis = Self.rotate(V3(1, 0, 0), by: chase.shoulder * show)
        rearAxis = Self.rotate(V3(1, 0, 0), by: chase.hip * show)
    }

    /// 最后半圈用半秒收速。剩余角度按时间的三次方减小，转速连续降到零。
    private static func motion(_ t: Float) -> (angle: Float, speed: Float) {
        if t >= brakeAt {
            let left = clamp01((caughtAt - t) / braking)
            return (2 * .pi * laps - .pi * left * left * left, left * left)
        }
        let u = max(0, t - start), up = min(u, ramp)
        return ((u - up + up * up / (2 * ramp)) * (2 * .pi / lap), up / ramp)
    }

    /// 每圈前半段猫稍慢、棒稍快，后半段猫蹬地赶上。每圈的总转角保持不变。
    static func turn(_ t: Float) -> Float {
        let angle = motion(t).angle
        return angle - surge * (1 - cos(angle))
    }

    private static func rotate(_ p: V3, by angle: Float) -> V3 {
        let c = cos(angle), s = sin(angle)
        return V3(p.x * c - p.y * s, p.x * s + p.y * c, p.z)
    }

    static func tip(at t: Float) -> V3 { Wand(time: t, show: 1).tip }

    /// 用同一组角度定位棒尖和肩胯。每圈扑一次，最后一扑停在双爪落地的姿势。
    private struct Chase {
        let angle: Float, lead: Float, hip: Float, tilt: Float
        let phase: Float, reach: Float
        var shoulder: Float { lead * 0.56 }
        var distance: Float { 40 + 13 * reach }

        init(_ time: Float) {
            angle = turn(time)
            let (rodAngle, speed) = motion(time + leadTime)
            lead = rodAngle + surge * (1 - cos(rodAngle)) - angle
            hip = turn(time - hipDelay) - angle
            // 按峰值转速归一化，最快时棒身相对竖直方向前倾 30°。
            tilt = maxTilt * speed * (1 + surge * sin(rodAngle)) / (1 + surge)
            let turns = angle / (2 * .pi)
            phase = frac(min(max(0, turns - 0.25), laps - 1 + 0.68))
            reach = smooth((phase - 0.14) / 0.3) * (1 - smooth((phase - 0.68) / 0.32))
        }
    }

    /// 两次前扑之间用小步换脚，着地的爪子逆向抵消身体旋转。
    private static let strideAngle = Float.pi / 2

    private static func paw(_ x: Float, _ y: Float, _ phase: Float) -> V3 {
        let q = frac(phase), swing = max(0, 2 * q - 1)
        let a = (0.25 - q + smooth(swing)) * strideAngle
        let lift = sin(.pi * swing)
        return V3(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a), 5 + 7 * lift)
    }

    static func pose(_ p: inout Pose, _ t: Float) {
        let chase = Chase(t), lead = chase.lead
        let shoulder = chase.shoulder, hip = chase.hip
        let frontStep = (chase.angle + shoulder) / strideAngle, rearStep = (chase.angle + hip) / strideAngle
        let q = chase.phase, reach = chase.reach
        let target = rotate(V3(chase.distance, 0, thickness), by: lead)
        let hold = smooth((t - caughtAt + 0.2) / 0.17), peek = smooth((t - caughtAt - 0.12) / 0.32)
        let run = 1 - hold
        // 追逐时一直保持前低后高，蹬地时后胯先起，前胸继续向下探。
        let crouch = sin(.pi * clamp01(q / 0.29))
        let air = sin(.pi * clamp01((q - 0.19) / 0.46))
        let kick = sin(.pi * clamp01((q - 0.23) / 0.6)) * run
        let land = smooth((q - 0.51) / 0.17) * (1 - smooth((q - 0.68) / 0.22))
        p.lift = 8 * air
        p.hip = rotate(V3(-15 - 3 * crouch + 5 * reach, 0, 31 - 3 * crouch + 3 * kick), by: hip)
        p.chest = rotate(V3(11 - 2 * crouch, 0, 19 - 3 * crouch - 2 * air - 3 * land), by: shoulder)
        p.chest += rotate(V3(11 * reach + 3 * hold, 0, 0), by: lead)
        let neck = rotate(V3(10 - 3 * reach - 2 * peek, 0, 0), by: lead * 0.9)
        p.head = p.chest + neck
        p.head.z = p.chest.z + 18 + 6 * peek + sin(t * 8) * hold
        p.headYaw = atan2(target.y - p.head.y, target.x - p.head.x)
        p.headPitch = -0.42 + 0.11 * run + 0.1 * crouch + 0.36 * peek
        p.headRoll = -0.12 * run + 0.06 * sin(t * 6)
        p.earBack = 0.24 * run + 0.24 * air
        func grab(_ side: Float, _ step: Float) -> V3 {
            let stride = rotate(paw(20, side * 11.5, step), by: shoulder)
            let stretch = rotate(V3(39, side * 7.5, 5 + 6 * air), by: lead - 0.19)
            let grip = rotate(V3(chase.distance, side * 6, 5), by: lead) - rotate(V3(3.2, 0, 0), by: shoulder)
            // 爪子比棒尖稍晚伸出、稍早收回，最后一次才扑中。
            let extended = simd_mix(stride, stretch, V3(repeating: reach * reach))
            return simd_mix(extended, grip, V3(repeating: hold))
        }
        func pushOff(_ side: Float, _ step: Float) -> V3 {
            let stride = paw(-16, side * 10, step)
            let thrust = V3(-31, side * 8, 5 + 8 * kick)
            let extended = simd_mix(stride, thrust, V3(repeating: kick))
            return simd_mix(rotate(extended, by: hip), V3(-15, side * 9, 5), V3(repeating: hold))
        }
        p.fl = grab(1, frontStep); p.fr = grab(-1, frontStep + 0.5)
        p.hl = pushOff(1, rearStep + 0.55); p.hr = pushOff(-1, rearStep + 0.05)
        p.tailBase = rotate(p.tailBase, by: hip)
        p.tailUp = 0.44 + 0.56 * hold - 0.28 * kick + 0.13 * sin(t * 8)
        p.tailSide = 0.72 * run + 0.24 * sin(t * 7)
        p.tailCurl = 0.11; p.tailSideCurl = 0.1
    }
}
