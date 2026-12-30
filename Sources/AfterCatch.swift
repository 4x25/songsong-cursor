import Foundation
import simd

/// 抓住玩具后，以落地时的肩膀定位坐姿，鼠标跟随的原点保持不变。
struct AfterCatch {
    static let duration: Float = 1.2
    let landing: Pose

    /// 玩具缩小期间仍按住它，再让后腿跟上、前爪交替收拢。
    func rest(_ p: inout Pose, time: Float, sleeping: Bool) {
        let t = time - 0.25
        if !sleeping && t <= 0 { p = landing; return }

        // 后腿跟上时肩膀略向前移，坐下和入睡共用同一个落点。
        let offset = landing.chest.x + 2
        p.chest.x += offset; p.head.x += offset; p.hip.x += offset
        p.fl.x += offset; p.fr.x += offset; p.hl.x += offset; p.hr.x += offset
        if sleeping || time >= Self.duration { return }

        let rise = smooth(t / 0.62)
        func lift(_ from: V3, _ to: V3, _ delay: Float) -> V3 {
            let step = clamp01((t - delay) / 0.28)
            return simd_mix(from, to, V3(repeating: smooth(step))) + V3(0, 0, 9 * sin(.pi * step))
        }
        p.chest = simd_mix(landing.chest, p.chest, V3(repeating: rise))
        p.hip = simd_mix(landing.hip, p.hip, V3(repeating: rise))
        p.head = simd_mix(landing.head, p.head, V3(repeating: rise))
        p.headYaw = mix(landing.headYaw, p.headYaw, rise)
        p.headPitch = mix(landing.headPitch, p.headPitch, rise)
        p.headRoll = mix(landing.headRoll, p.headRoll, rise)
        p.tailBase = simd_mix(landing.tailBase, p.tailBase, V3(repeating: rise))
        p.tailUp = mix(landing.tailUp, p.tailUp, rise)
        p.fl = lift(landing.fl, p.fl, 0.14); p.fr = lift(landing.fr, p.fr, 0.4)
        p.hr = lift(landing.hr, p.hr, 0); p.hl = lift(landing.hl, p.hl, 0.26)
    }
}
