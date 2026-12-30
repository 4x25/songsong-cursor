import AppKit
import QuartzCore
import SwiftUI
import simd

/// Tests that use a scripted mouse, so the real pointer is never moved.
enum SelfTest {
    /// Runs the follower without any window and checks each reaction.
    static func logic() -> Bool {
        var ok = true
        func check(_ n: String, _ b: Bool, _ note: String = "") { print(b ? "PASS" : "FAIL", n, note); ok = ok && b }
        func run(_ secs: Double, _ f: Follower, _ g: (Double, Int) -> MouseSample) -> Set<Act> { var s = Set<Act>(); for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); s.insert(f.anim.act) }; return s }
        func at(_ x: CGFloat, _ y: CGFloat) -> MouseSample { var m = MouseSample(); m.p = CGPoint(x: x, y: y); return m }
        func fresh() -> Follower { let f = Follower(); f.size = 0.72; f.jump(to: CGPoint(x: 500, y: 500)); _ = run(1.5, f) { _, _ in at(500, 500) }; return f }

        var f = fresh(); check("settles to idle", f.anim.act == .idle, f.anim.act.rawValue)
        let paw = projectGround(cos(f.anim.heading) * 33, sin(f.anim.heading) * 33)
        check("paws rest on the pointer", hypot(f.pos.x + CGFloat(paw.x) * 0.72 - 500, f.pos.y + CGFloat(paw.y) * 0.72 - 501) < 2)
        for (n, x, y) in [("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100)] {
            f = fresh(); let s = run(0.6, f) { _, _ in at(x, y) }
            check("runs \(n)", s.contains(.run)); check("catches up \(n)", hypot(f.pos.x - x, f.pos.y - y) < 45, "gap \(Int(f.gap))")
        }
        for (n, a) in [("right", Float(0)), ("left", .pi), ("up", .pi / 2), ("down", -.pi / 2)] { for v in [60.0, 150, 400] {
            f = fresh(); _ = run(1, f) { t, _ in at(500 + CGFloat(cos(a)) * v * t, 500 + CGFloat(sin(a)) * v * t) }
            check("faces \(n) when going \(n) at \(Int(v))", abs(wrapAngle(f.anim.heading - a)) < 0.3, "\(f.anim.heading)")
        } }
        f = fresh(); var worst: Float = 0; _ = run(20, f) { t, i in   // frantic use: the springs must never fly apart
            var m = at(500 + 380 * CGFloat(sin(t * 3.1) * cos(t * 1.7)), 500 + 300 * CGFloat(sin(t * 2.3))); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0
            let p = f.anim.pose; worst = max(worst, simd_length(p.head), simd_length(p.hip), simd_length(p.chest), simd_length(p.fl)); if worst.isNaN { worst = 999 }; return m }
        check("body holds together", worst < 95, "\(worst)")
        f = fresh(); for _ in 0..<40 { var m = at(900, 500); m.leftClicks = 1; f.step(0.5, m) }
        check("survives a slow computer", simd_length(f.anim.pose.head) < 95)
        f = fresh(); check("slow move walks", run(1, f) { t, _ in at(500 + 90 * t, 500) }.contains(.walk))
        f = fresh(); check("left click", run(0.1, f) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }.contains(.leftPaw))
        f = fresh(); check("right click", run(0.1, f) { _, i in var m = at(500, 500); m.rightClicks = i == 2 ? 1 : 0; return m }.contains(.rightPaw))
        f = fresh(); check("middle click", run(0.1, f) { _, i in var m = at(500, 500); m.otherClicks = i == 2 ? 1 : 0; return m }.contains(.bothPaws))
        f = fresh(); check("drag", run(0.5, f) { t, i in var m = at(500 + 100 * t, 500); m.left = true; m.leftClicks = i == 0 ? 1 : 0; return m }.contains(.drag))
        _ = run(1, f) { _, _ in at(550, 500) }; check("drag ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("scroll rolls", run(0.4, f) { _, _ in var m = at(500, 500); m.scroll = 4; return m }.contains(.roll))
        _ = run(1, f) { _, _ in at(500, 500) }; check("roll ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("volume talks", run(0.1, f) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m }.contains(.meow))
        f = fresh(); check("busy waits", run(0.2, f) { _, _ in var m = at(500, 500); m.busy = true; return m }.contains(.loading))
        f = fresh(); var s = run(1.6, f) { t, _ in at(500 + 35 * CGFloat(sin(t * 2 * .pi * 3)), 500) }; check("gentle shake purrs", s.contains(.purr) && !s.contains(.fall))
        f = fresh(); s = run(1.6, f) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) }; check("hard shake falls", s.contains(.fall) && !s.contains(.purr))
        for (n, wide, fast, a) in [("spinning", 150.0, 4.0, Act.fall), ("purring", 35.0, 3.0, Act.purr)] {
            f = fresh()
            for i in 0..<200 where f.anim.act != a { f.step(1 / 60.0, at(500 + CGFloat(wide * sin(Double(i) / 60 * 2 * .pi * fast)), 500)) }
            var stalls = 0, busy = 0, far: CGFloat = 0
            for i in 0..<100 {
                let q = Double(i) / 60 * 2.2, p = f.pos
                f.step(1 / 60.0, at(500 + CGFloat(400 * sin(q)), 900 - CGFloat(400 * cos(q))))
                if f.anim.act == a { busy += 1 }
                if i > 30 { far = max(far, f.gap); if hypot(f.pos.x - p.x, f.pos.y - p.y) < 2 { stalls += 1 } }
            }
            check("glides along while \(n)", stalls == 0 && busy == 100 && far < 260)
        }
        f = fresh(); s = run(60, f) { _, _ in at(500, 500) }; check("sits, then sleeps", s.contains(.sit) && f.anim.act == .sleep)
        check("wakes", run(0.3, f) { _, _ in at(530, 500) }.contains(.wake))
        f = fresh(); f.allowSleep = false; check("no nap when off", !run(60, f) { _, _ in at(500, 500) }.contains(.sleep))
        func left(_ toy: Plaything) -> Follower { let f = fresh(); f.toy = toy; return f }
        f = left(.yarn); check("does not play too soon", !run(8, f) { _, _ in at(500, 500) }.contains(.play)); s = run(40, f) { _, _ in at(500, 500) }
        check("plays when left alone, with breaks", s.contains(.play) && s.contains(.sit) && !s.contains(.sleep)); _ = run(40, f) { _, _ in at(500, 500) }; check("sleeps after playing", f.anim.act == .sleep)
        f = left(.fish); check("plays nothing while you type", !run(60, f) { _, i in var m = at(500, 500); m.typed = i % 60 == 0; return m }.contains(.play))
        for toy in Plaything.real {
            f = left(toy); _ = run(11.5, f) { _, _ in at(500, 500) }; check("plays with \(toy.rawValue)", f.anim.act == .play && f.anim.toy == toy && f.anim.toyShow > 0.95)
            var jump: Float = 0, body: Float = 0, was = toy.spot(0).p; for i in 1..<3000 { let p = toy.spot(Float(i) / 120).p; jump = max(jump, simd_length(p - was)); was = p }
            let a = Animator(); a.toys = toy; a.play(.play); for _ in 0..<1500 { a.step(1 / 60); body = max(body, simd_length(a.pose.head), simd_length(a.pose.fl), simd_length(a.pose.hl)) }
            check("\(toy.rawValue) moves smoothly", jump < 5 && body < 95, "\(jump) \(body)")
            _ = run(0.1, f) { _, _ in at(560, 500) }; check("drops the \(toy.rawValue) when the mouse moves", f.anim.act != .play); _ = run(0.4, f) { _, _ in at(560, 500) }; check("and it is gone", f.anim.toyShow < 0.02)
        }
        do {
            let cat = left(.trio)
            _ = run(11, cat) { _, _ in at(500, 500) }
            let chosen = cat.anim.toy
            _ = run(1, cat) { _, _ in at(500, 500) }
            check("random trio picks one toy for the whole round", Plaything.trioToys == [.yarn, .wand, .furBall] &&
                  Plaything.trioToys.contains(chosen) && cat.anim.toy == chosen && cat.anim.t > 1.4)

            let hunter = left(.furBall), a = hunter.anim
            _ = run(10.62, hunter) { _, _ in at(500, 500) }
            let launch = buildRig(a.pose, style: Style.builtins[0], heading: a.heading, eyes: a.eyes, spinner: -1, time: a.time, furBall: a.furBall)
            let tailTop = launch.prims.filter { $0.info.x == Part.tail.rawValue }.map { $0.b.y + $0.b.w }.max()!
            let ball = launch.prims.last!
            let gap = ball.a.y - ball.a.w - tailTop
            check("fur ball starts just above the tail", ball.info.x == Part.furBall.rawValue && gap > FurBall.size && gap < 2 * FurBall.size)
            _ = run(0.14, hunter) { _, _ in at(500, 500) }
            check("looks back at the fur ball", abs(a.pose.headYaw) > 1.4 && FurBall.position(at: a.t).x < -50)
            _ = run(0.35, hunter) { _, _ in at(500, 500) }
            check("fur ball clears the ears", FurBall.position(at: a.t).z > a.pose.head.z + 38)
            _ = run(0.6, hunter) { _, _ in at(500, 500) }
            let bounce = FurBall(time: FurBall.firstBounce, show: 1)
            check("fur ball compresses on impact and springs back", bounce.compression > 0.1 && a.furBall?.compression == 0)
            check("leaps after the bouncing fur ball", a.pose.lift > 10 && a.pose.fl.x > 35 &&
                  FurBall.position(at: a.t).z > FurBall.size && bounce.center.z == FurBall.size && bounce.center.x >= 70)
            _ = run(0.28, hunter) { _, _ in at(500, 500) }
            let landing = FurBall.position(at: FurBall.caughtAt), planted = a.pose
            var steady = true
            for _ in 0..<72 {
                hunter.step(1 / 60, at(500, 500))
                steady = steady && a.furBall?.center == landing && a.pose.chest.x >= planted.chest.x - 0.5 &&
                    a.pose.hip.x >= planted.hip.x - 0.5 && a.pose.hl.x >= planted.hl.x - 0.5 && a.pose.hr.x >= planted.hr.x - 0.5
            }
            check("holds the fur ball at the landing spot without sliding back", steady && landing.x > bounce.center.x &&
                  [a.pose.fl, a.pose.fr].allSatisfy { simd_distance($0 + V3(3.2, 0, 0), landing) < FurBall.size + 6 })
            _ = run(0.5, hunter) { _, _ in at(500, 500) }
            check("puts the fur ball away after the catch", a.act != .play && a.furBall == nil)
        }
        do {
            let cat = left(.wand), a = cat.anim
            // 在匀速段取 40 帧（2/3 秒），避开起步和最后扑住棒尖的刹车动作。
            _ = run(10.85, cat) { _, _ in at(500, 500) }
            let center = cat.pos, start = a.spin
            var steady = true, leading = true, twisting = true
            var leaning = true, low = true
            var widestLead: Float = 0, closedAngle: Float = 0, peakTilt: Float = 0
            var pounces = 0, airborne = false
            for _ in 0..<40 {
                cat.step(1 / 60, at(500, 500))
                steady = steady && cat.pos == center
                guard let rod = a.wand else { leading = false; continue }
                let toTip = rod.tip - (a.pose.fl + rod.frontAxis * 3.2)
                let gap = hypot(toTip.x, toTip.y) - rod.radius - 6
                leading = leading && rod.tip.z == rod.radius && rod.tip.y > 30 && gap > 0 && gap < 14
                let shaft = rod.end - rod.tip
                let forward = simd_cross(rod.tip, shaft).z / hypot(rod.tip.x, rod.tip.y)
                leaning = leaning && forward > 0.3 * shaft.z
                peakTilt = max(peakTilt, atan2(hypot(shaft.x, shaft.y), shaft.z))
                low = low && a.pose.hip.z - a.pose.chest.z > 10
                twisting = twisting && a.pose.headYaw > 1 && rod.frontAxis.y > 0.4 && rod.rearAxis.y < -0.25
                let lead = atan2(rod.tip.y, rod.tip.x)
                widestLead = max(widestLead, lead)
                let fore = (a.pose.fl + a.pose.fr) * 0.5
                if a.pose.lift > 5 && hypot(fore.x, fore.y) > 30 && max(a.pose.hl.x, a.pose.hr.x) < -20 {
                    closedAngle = max(closedAngle, widestLead - lead)
                    if !airborne { pounces += 1 }
                    airborne = true
                }
                if a.pose.lift < 1 { airborne = false }
            }
            check("wand skims the ground beside the leading paw", leading)
            check("wand leans forward up to 30 degrees", leaning && abs(peakTilt - .pi / 6) < 0.002)
            check("chest stays low as the cat closes in on the wand", low && closedAngle > 0.6)
            check("head and shoulders turn ahead of the hips", twisting)
            check("pounces once per turn with both paws forward and hind legs extended", pounces == 2)
            check("circles in place three times per second following the wand", steady && abs(a.spin - start - 4 * .pi) < 0.01)
            let before = a.spin
            var key = at(500, 500); key.typed = true
            cat.step(1 / 60, key)
            check("typing interrupts the wand without snapping", a.act != .play && abs(wrapAngle(a.spin - before)) < 0.21)
            _ = run(0.7, cat) { _, _ in at(500, 500) }
            check("resumes normal heading after the wand", a.wand == nil && a.spin == 0)

            // 棒尖相对猫身还有领先角，按它在地面实际扫过的角度验证最后半圈。
            var lastAngle: Float = 0, lastStep: Float = .infinity
            var slowing = true, brakeFrames = 0
            for frame in 0...Int(Wand.caughtAt * 60) {
                let t = Float(frame) / 60, tip = Wand.tip(at: t)
                let angle = Wand.turn(t) + atan2(tip.y, tip.x)
                if lastAngle >= 5 * .pi && lastAngle < 6 * .pi - 0.00001 {
                    let step = angle - lastAngle
                    slowing = slowing && step >= 0 && step < lastStep
                    lastStep = step
                    brakeFrames += 1
                }
                lastAngle = angle
            }
            check("wand slows throughout the final half turn", slowing && brakeFrames >= 28 && abs(lastAngle - 6 * .pi) < 0.00001)

            let hunter = left(.wand), h = hunter.anim
            _ = run(10.5 + Double(Wand.caughtAt) + 0.35, hunter) { _, _ in at(500, 500) }
            let stopped = h.spin
            check("finishes three turns before holding the wand", abs(stopped - 6 * .pi) < 0.01)
            _ = run(0.5, hunter) { _, _ in at(500, 500) }
            let holds = [h.pose.fl, h.pose.fr].allSatisfy { paw in
                guard let rod = h.wand else { return false }
                return simd_distance(paw + V3(3.2, 0, 0), rod.tip) < 6 + rod.radius
            }
            check("stops and grips the wand with both paws", holds && h.spin == stopped && h.pose.lift < 0.1 && h.pose.fl.y > 0 && h.pose.fr.y < 0)
            _ = run(0.8, hunter) { _, _ in at(500, 500) }
            check("puts the wand away after catching it", h.act != .play && h.wand == nil)
        }
        // 覆盖抓住之后的动作切换，尤其是玩具还在缩小的前几帧。
        for (toy, duration) in [(Plaything.wand, Wand.duration), (.furBall, FurBall.duration)] {
            let cat = left(toy), a = cat.anim
            _ = run(10.5 + Double(duration) - 0.08, cat) { _, _ in at(500, 500) }
            let planted = a.pose, center = cat.pos
            var steady = a.act == .play, heldFrames = 0, lifted = false
            for _ in 0..<120 {
                cat.step(1 / 60, at(500, 500))
                let p = a.pose
                steady = steady && cat.pos == center && (a.act == .play || a.act == .sit) &&
                    p.chest.x >= planted.chest.x - 0.5 && p.hip.x >= planted.hip.x - 0.5
                if a.act == .sit && a.toyShow > 0.02 {
                    if simd_distance(p.fl, planted.fl) < 0.5 && simd_distance(p.fr, planted.fr) < 0.5 { heldFrames += 1 }
                    else { steady = false }
                } else if a.toyShow <= 0.02 && p.fl.z > planted.fl.z + 2 { lifted = true }
            }
            check("\(toy.rawValue) stays pinned until it disappears", heldFrames >= 10 && a.toyShow <= 0.02)
            check("sits at the \(toy.rawValue) landing spot without sliding back", steady && lifted && a.act == .sit && a.pose.chest.z > 36)
            let moves = run(0.9, cat) { _, _ in at(760, 500) }
            check("follows the pointer again after the \(toy.rawValue)", moves.contains(.run) && cat.gap < 45 && abs(a.pose.chest.x - 11) < 1)
        }
        do {
            // 已过睡眠时间，抓住黑棒时允许小猫睡觉。
            let cat = left(.wand), a = cat.anim
            cat.allowSleep = false
            _ = run(80, cat) { _, _ in var m = at(500, 500); m.typed = true; return m }
            for _ in 0..<1200 {
                cat.step(1 / 60, at(500, 500))
                if a.act == .play && a.t > Wand.caughtAt + 0.3 { break }
            }
            cat.allowSleep = true
            let landing = a.pose.chest.x
            let states = run(4, cat) { _, _ in at(500, 500) }
            check("sits before napping at the wand landing spot", states.contains(.play) && states.contains(.sit) &&
                  a.act == .sleep && a.pose.chest.x >= landing - 0.5 && a.pose.chest.z < 16)
        }
        f = left(.none); check("no toy, no play", !run(39, f) { _, _ in at(500, 500) }.contains(.play)); f = left(.any); _ = run(11.5, f) { _, _ in at(500, 500) }; check("surprise picks a real toy", Plaything.real.contains(f.anim.toy) && f.anim.act == .play)
        func cues(_ secs: Double, _ g: (Double, Int) -> MouseSample) -> [Act] { let f = fresh(); var l: [Act] = []; for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); if let c = f.cue { l.append(c) } }; return l }
        check("one sound per click", cues(1) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m } == [.leftPaw])
        check("one sound per scroll", cues(1) { _, _ in var m = at(500, 500); m.scroll = 4; return m } == [.roll])
        check("one sound per volume change", cues(1) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m } == [.meow])
        check("hard shake sounds once", cues(1.6) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) } == [.fall])
        check("moving and resting are silent", cues(60) { t, _ in at(500 + min(400, 300 * t), 500) }.isEmpty)
        let broken = Sounds.shared.broken(); check("every sound file plays", broken.isEmpty, broken.joined(separator: " "))
        for _ in 0..<200 { let r = Style.random(); if (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(r))) != r { check("style round trip", false) } }
        check("Songsong is the only built-in", Style.builtins.count == 1 && Style.builtins[0].id == "songsong" && Style.builtins[0].name == "Songsong" && Style.builtins[0].pattern == .lynx && Style.builtins[0].accessory == .jacket)
        if let songsong = Style.builtins.first(where: { $0.id == "songsong" }) {
            var copy = songsong; copy.id = "copy"; copy.accessoryColor = "39B3A3"
            check("custom Songsong survives saving", (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(copy))) == copy)
            func rig(_ s: Style) -> RigFrame { buildRig(Pose(), style: s, heading: -.pi / 2, eyes: .open, spinner: -1, time: 0) }
            let dressed = rig(copy); copy.accessory = .none; let plain = rig(copy)
            check("Songsong keeps its coat and pointer position without the jacket", dressed.u.p1.x == 8 && plain.u.p1.x == 8 && dressed.paw == plain.paw && dressed.u.p3.w == 1 && plain.u.p3.w == 0 && dressed.prims.contains { $0.info.x == Part.button.rawValue } && !plain.prims.contains { $0.info.x == Part.button.rawValue })
            var vest = copy; vest.accessory = .fleeceVest
            let fitted = rig(vest)
            check("Fleece vest leaves the legs bare", fitted.u.p3.w == 2 && fitted.paw == plain.paw &&
                  fitted.prims[0].info.x == Part.body.rawValue && fitted.prims[1].info.x == Part.neck.rawValue &&
                  fitted.prims.dropFirst(2).elementsEqual(plain.prims.dropFirst(2)) { $0.a == $1.a && $0.b == $1.b && $0.info == $1.info })
            vest.wearColor = "8AB5A7"
            check("Fleece vest starts lavender and saves its own colour", fitted.u.acc == NSColorCache.rgba("BDA9D9") &&
                  rig(vest).u.acc == NSColorCache.rgba("8AB5A7") && vest.accessoryColor == copy.accessoryColor &&
                  (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(vest))) == vest)
            var knit = vest; knit.accessory = .floralKnit
            let sweater = rig(knit)
            let sleeves = sweater.prims.indices.filter { sweater.prims[$0].info.x == Part.forelow.rawValue }
            check("Floral knit sleeves follow the forelegs", sweater.u.p3.w == 3 && sweater.paw == plain.paw &&
                  sleeves.count == 2 && sleeves.allSatisfy { sweater.prims[$0 - 1].info.x == Part.foreleg.rawValue && sweater.prims[$0 - 1].b == sweater.prims[$0].a })
            knit.wearColor = "84AEDA"
            check("Floral knit starts blue and remembers its own colour", sweater.u.acc == NSColorCache.rgba("90BDDF") &&
                  rig(knit).u.acc == NSColorCache.rgba("84AEDA") && knit.fleeceColor == vest.wearColor &&
                  (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(knit))) == knit)
            var jacket = knit; jacket.accessory = .colorblockJacket
            let suit = rig(jacket)
            check("Colorblock jacket has four snaps and keeps the pointer in place", suit.u.p3.w == 4 && suit.paw == plain.paw &&
                  suit.prims.filter { $0.info.x == Part.button.rawValue }.count == 4 &&
                  dressed.prims.filter { $0.info.x == Part.button.rawValue }.count == 3)
            jacket.wearColor = "87A96B"
            check("Colorblock jacket starts green and saves its own colour", suit.u.acc == NSColorCache.rgba("B2B54D") &&
                  rig(jacket).u.acc == NSColorCache.rgba("87A96B") && jacket.knitColor == knit.wearColor &&
                  (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(jacket))) == jacket)
            var printed = jacket; printed.accessory = .printedVest
            let tank = rig(printed)
            check("Printed vest leaves the legs and pointer in place", tank.u.p3.w == 5 && tank.paw == plain.paw &&
                  tank.prims.last?.info.x == Part.neck.rawValue &&
                  tank.prims.dropFirst(2).dropLast().elementsEqual(plain.prims.dropFirst(2)) { $0.a == $1.a && $0.b == $1.b && $0.info == $1.info })
            printed.wearColor = "9CB6DE"
            check("Printed vest saves its lilac colour independently", tank.u.acc == NSColorCache.rgba("B19FC9") &&
                  rig(printed).u.acc == NSColorCache.rgba("9CB6DE") && printed.fleeceColor == vest.wearColor &&
                  printed.colorblockColor == jacket.wearColor && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(printed))) == printed)
            var cami = printed; cami.accessory = .stripedCami
            let straps = rig(cami)
            check("Striped cami leaves the legs and pointer in place", straps.u.p3.w == 6 && straps.paw == plain.paw &&
                  straps.prims.last?.info.x == Part.neck.rawValue &&
                  straps.prims.dropFirst(2).dropLast().elementsEqual(plain.prims.dropFirst(2)) { $0.a == $1.a && $0.b == $1.b && $0.info == $1.info })
            cami.wearColor = "8AB5A7"
            check("Striped cami saves its pink colour independently", straps.u.acc == NSColorCache.rgba("F5B3AC") &&
                  rig(cami).u.acc == NSColorCache.rgba("8AB5A7") && cami.printedVestColor == printed.wearColor &&
                  cami.accessoryColor == copy.accessoryColor && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(cami))) == cami)
            var mint = cami; mint.accessory = .mintSweatshirt
            let sweatshirt = rig(mint)
            let cuffs = sweatshirt.prims.indices.filter { sweatshirt.prims[$0].info.x == Part.forelow.rawValue }
            check("Mint sweatshirt has two sleeves and no harness", sweatshirt.u.p3.w == 7 && sweatshirt.paw == plain.paw &&
                  sweatshirt.prims.count == plain.prims.count && cuffs.count == 2 && cuffs.allSatisfy {
                      let arm = sweatshirt.prims[$0 - 1], cuff = sweatshirt.prims[$0]
                      return arm.info.x == Part.foreleg.rawValue && arm.b == cuff.a &&
                             cuff.a.w > plain.prims[$0].a.w && cuff.b == plain.prims[$0].b
                  })
            mint.wearColor = "EBBECD"
            check("Mint sweatshirt saves its green colour independently", sweatshirt.u.acc == NSColorCache.rgba("D5E9C6") &&
                  rig(mint).u.acc == NSColorCache.rgba("EBBECD") && mint.camiColor == cami.wearColor &&
                  mint.accessoryColor == copy.accessoryColor && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(mint))) == mint)
            var anchor = mint; anchor.accessory = .anchorSweatshirt
            let nautical = rig(anchor)
            check("Anchor sweatshirt keeps the sleeves and has no neck warmer", nautical.u.p3.w == 8 && nautical.paw == plain.paw &&
                  nautical.prims.elementsEqual(sweatshirt.prims) { $0.a == $1.a && $0.b == $1.b && $0.info == $1.info })
            anchor.wearColor = "A4BECC"
            check("Anchor sweatshirt saves its ivory colour independently", nautical.u.acc == NSColorCache.rgba("F6E8D4") &&
                  rig(anchor).u.acc == NSColorCache.rgba("A4BECC") && anchor.sweatshirtColor == mint.wearColor &&
                  anchor.accessoryColor == copy.accessoryColor && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(anchor))) == anchor)
            jacket.accessory = .jacket
            check("Switching back restores the varsity jacket", rig(jacket).u.acc == dressed.u.acc)
            var blue = copy; blue.fur = "D0A777"; blue.selectPattern(.blueAby)
            let blueRig = rig(blue)
            check("Blue Abyssinian keeps Songsong's shape", blueRig.u.p1.x == 9 && blue.fur == "A78161" && blue.fur2 == "4C525D" &&
                  blueRig.prims.elementsEqual(plain.prims) { $0.a == $1.a && $0.b == $1.b && $0.info == $1.info })
            var tint = blue; tint.fur = "000000"; tint.fur2 = "0000FF"
            check("Blue Abyssinian mixes in 10% of the secondary colour", rig(tint).u.fur2 == SIMD4(0, 0, 0.10, 1))
            blue.fur2 = "464F60"
            if var saved = try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(blue)) {
                saved.selectPattern(.lynx)
                check("switching back restores the previous coat", saved.fur == "D0A777" && saved.fur2 == copy.fur2)
                saved.selectPattern(.blueAby)
                check("custom Blue Abyssinian colours survive saving and switching", saved == blue)
            } else { check("Blue Abyssinian survives saving", false) }
        } else { check("Songsong is in Styles", false) }
        f = fresh(); _ = run(0.6, f) { _, _ in at(900, 500) }; _ = run(1.5, f) { _, _ in at(900, 500) }
        check("turns back to face you", abs(wrapAngle(f.anim.heading + 0.8)) < 0.1, "\(f.anim.heading)")
        if ProcessInfo.processInfo.environment["SONGSONG_CURSOR_DIR"] != nil {
            let q = Model(), was = (q.sounds, q.soundVolume); q.sounds = false; q.soundVolume = 0.3
            check("sound settings are remembered", { let r = Model(); return !r.sounds && r.soundVolume == 0.3 }()); (q.sounds, q.soundVolume) = was
            let a = Model(); a.selected = "songsong"; a.edit { $0.fur = "3366FF" }; a.edit { $0.name = "Blue" }
            check("editing a built-in makes one copy", a.custom.count == 1 && a.current.name == "Blue" && Style.builtins[0].fur == "D39F6C")
            a.save(); let b = Model(); check("custom style survives a restart", b.custom == a.custom && b.current == a.current)
            b.remove(b.current); check("delete falls back to Songsong", b.custom.isEmpty && b.current.id == "songsong")
        }
        if let en = Lang.english {     // only inside the finished app, where the language files are
            let ids = Lang.all.filter { $0.file == nil }.map(\.id); check("ships five languages", Set(ids).isSuperset(of: ["en", "zh-Hans", "fr", "ja", "es"]), "\(ids)")
            for l in Lang.all where l.file == nil && l.id != "en" { let gone = en.texts.keys.filter { Language.base($0) == $0 && l.texts[$0] == nil }; check("\(l.name) is complete", gone.isEmpty, gone.joined(separator: " ")) }
            var missing: [String] = []; func need(_ k: String) { if en.texts[k] == nil { missing.append(k) } }
            Act.allCases.forEach { need("move.\($0.rawValue)") }; Plaything.allCases.forEach { need("toy.\($0.rawValue)") }; Animal.allCases.forEach { need("animal.\($0.rawValue)") }; Pattern.allCases.forEach { need("pattern.\($0)") }; Accessory.allCases.forEach { need("wear.\($0.rawValue)") }; Power.allCases.forEach { need("power.\($0.rawValue)") }; Style.builtins.forEach { need("style.\($0.id)") }
            check("every move and style has a text", missing.isEmpty, missing.joined(separator: " "))
            Lang.use("en"); check("English stays as it was", Style.builtins.allSatisfy { $0.title == $0.name && $0.says == $0.word } && Animal.cat.label == "Cat" && L("menu.off") == "Turn Off" && L("cursor.login") == "Open when I log in")
            func finds(_ w: [String]) -> String? { Lang.match(w)?.id }
            check("follows the computer", finds(["fr-CA"]) == "fr" && finds(["zh-CN"]) == "zh-Hans" && finds(["zh-Hans-SG"]) == "zh-Hans" && finds(["es_MX"]) == "es" && finds(["ja"]) == "ja" && finds(["xx", "ja-JP"]) == "ja" && finds(["en-GB", "fr"]) == "en")
            check("Traditional Chinese readers don't get Simplified", finds(["zh-Hant-TW"]) == nil && finds(["zh-HK"]) == nil)
            Lang.use("zh-Hans"); check("Songsong has its Chinese name", Style.builtins[0].title == "松松")
            Lang.use("fr"); var mine = Style.builtins[0]; let shown = mine.title; mine.id = "X"; mine.name = "Bear"; mine.word = "Hello"
            check("built-in styles are translated, own names and words are not", shown == "Songsong" && mine.title == "Bear" && mine.says == "Hello" && Style.builtins[0].says == "MIAOU !")
            check("a copy of a copy keeps its name", Model.copyName("Ours") == "Ours à moi" && Model.copyName("Ours à moi") == "Ours à moi")
            check("fills in words", L("delete.ask", ["name": "{name} $1"]) == "Supprimer « {name} $1 » ?")
            func read(_ s: String) -> Language? { try? Language(Data(s.utf8), id: "t", english: en.texts) }
            let bits = read(#"{"language":"Test","code":"xx","texts":{"tab.style":"Look","delete.ask":"Gone?","nonsense":"x","tab.cursor":5,"edit.nose":" ","menu.off.mac":"Uit"}}"#)
            check("keeps only the good lines of a file", bits?.texts == ["tab.style": "Look", "menu.off.mac": "Uit"], "\(bits?.texts ?? [:])")
            check("refuses broken files", read("{") == nil && read("[]") == nil && read(#"{"texts":{"tab.style":"x"}}"#) == nil && read(#"{"language":"A","texts":{}}"#) == nil)
            check("the file to translate opens again", read(Lang.template())?.texts.count == en.texts.count && Lang.template().contains("My language"))
            if ProcessInfo.processInfo.environment["SONGSONG_CURSOR_DIR"] != nil {
                let u = Store.folder.appendingPathComponent("in.json"); try? #"{"language":"Nederlands","code":"nl","author":"../../An na","texts":{"tab.style":"Stijl"}}"#.write(to: u, atomically: true, encoding: .utf8)
                let l = try? Lang.add(u), m = Model(); m.language = l?.id ?? ""
                check("somebody's own language works", L("tab.style") == "Stijl" && L("tab.cursor") == "Cursor" && finds(["nl-BE"]) == l?.id, l?.id ?? "")
                check("its file stays in its folder", l?.file?.deletingLastPathComponent().resolvingSymlinksInPath().path == Lang.folder.resolvingSymlinksInPath().path)
                check("the language is remembered", { _ = Model(); return Lang.now?.id == l?.id }()); let had = Lang.all.count; _ = try? Lang.add(u); check("adding it again replaces it", Lang.all.count == had)
                try? FileManager.default.removeItem(at: Lang.folder); m.language = ""
                check("yarn is the first design", m.look == .yarn); m.look = .parts; check("the chosen design is remembered", Model().look == .parts); m.look = .yarn
                // --logictest 在应用启动前运行，创建状态栏图标前需要先初始化 AppKit。
                _ = NSApplication.shared
                var gone = 0; let bar = NSStatusBar.system.statusItem(withLength: 24); var p: MenuPanel? = bar.button.map { MenuPanel(CatMenu(model: m, yarnOut: false, throwYarn: {}, customize: {}, quit: {}), under: $0) { gone += 1 } }
                let z = p?.frame.size ?? .zero; check("the menu has a size and can take keys", z.width == 336 && z.height > 400 && z.height < 620 && p?.canBecomeKey == true, "\(z)")
                p?.close(); p?.close(); check("the menu closes once", gone == 1, "\(gone)"); p = nil; NSStatusBar.system.removeStatusItem(bar)
            }
            Lang.use("en")
        }
        // Songsong
        let old = #"{"pattern":1,"name":"Old","accent":"E5B437","accessory":"collar","fluff":1,"outline":"FAFAF7","ears":1,"word":"MEOW!","head":1,"emoji":"🐸","pupil":"15181C","eye":"F2D24B","accessoryColor":"D8392F","animal":"cat","eyeSize":1,"outlineWidth":1,"fur2":"59626F","pupilSize":0.8,"inner":"C8A3A6","nose":true,"chub":1,"tail":1,"id":"OLD","fur":"8E97A3"}"#
        check("older saved styles still open", (try? JSONDecoder().decode(Style.self, from: Data(old.utf8)))?.power == Power.none)
        for s in Style.builtins {
            let p = Powers(), hero = s.power != .none; f = fresh(); var most = 0, slow = 0.0
            func go(_ secs: Double, _ g: (Double, Int) -> MouseSample) { for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); let t = CACurrentMediaTime(); p.step(1 / 60, s.power, style: s, feet: f.pos, k: 0.72, act: f.anim.act, cue: f.cue, paw: f.pos); most = max(most, p.sparks(s, k: 0.72).count); slow = max(slow, CACurrentMediaTime() - t) } }
            go(3) { t, _ in at(500 + 700 * sin(t * 4), 500 + 300 * cos(t * 5)) }; let trail = most
            most = 0; go(3) { _, _ in at(500, 500) }; most = 0; go(0.4) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }
            check("\(s.name): trail and tap", hero ? trail > 15 && most > 3 : trail == 0 && most == 0, "trail \(trail), tap \(most), slowest \(String(format: "%.2f", slow * 1000)) ms")
            go(45) { _, _ in at(500, 500) }; check("\(s.name): nothing left while asleep", p.empty)
            _ = trail
        }
        return ok
    }

    /// Plays every reaction on screen with a scripted pointer, saving pictures of the overlay window only.
    static func run(_ o: Overlay, _ m: Model) {
        let s = NSScreen.main!.frame, c = CGPoint(x: s.midX, y: s.midY)
        o.script = { t in
            var x = MouseSample(); x.p = c
            switch t {
            case ..<1.5: x.p = CGPoint(x: c.x + 300 * cos(t * 3), y: c.y + 160 * sin(t * 3))
            case ..<3: x.leftClicks = 0; if abs(t - 2.2) < 0.009 { x.leftClicks = 1 }
            case ..<4: x.scroll = 5
            case ..<5.5: if abs(t - 4.4) < 0.009 { x.volume = 0.8 }
            case ..<7: x.p = CGPoint(x: c.x + 160 * sin(t * 25), y: c.y)
            case ..<(CommandLine.arguments.contains("--long") ? 25 : 10): break       // "--long" also waits for the toy
            default: return nil
            }
            return x
        }
        o.start()
        guard let i = CommandLine.arguments.firstIndex(of: "--selftest"), CommandLine.arguments.count > i + 1 else { return }
        let dir = CommandLine.arguments[i + 1]; var n = 0
        Timer.scheduledTimer(withTimeInterval: 0.31, repeats: true) { _ in n += 1; snap(o.windowNumber, "\(dir)/f\(n).png"); if o.power.showing { snap(o.power.windowNumber, "\(dir)/p\(n).png") } }
    }

    /// Films the real window for the promo while styles are picked in it: 30 pictures a second, 8 seconds.
    static func film(_ a: App, _ dir: String) {
        a.model.selected = "songsong"; a.model.sounds = false
        var todo: [(Double, () -> Void)] = [(1.55, { Stage.shown?.play(.run) }), (2.8, { Stage.shown?.play(.sit) }), (4.4, { Stage.shown?.play(.meow) }), (6.0, { Stage.shown?.play(.play) })]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
            let f = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Fn.self), id = UInt32(a.window!.windowNumber), t0 = CACurrentMediaTime(); var shots: [CGImage] = []
            Timer.scheduledTimer(withTimeInterval: 1 / 120, repeats: true) { tm in
                let t = CACurrentMediaTime() - t0
                while let n = todo.first, t >= n.0 { n.1(); todo.removeFirst() }
                while Double(shots.count) / 30 <= t, shots.count < 240 { if let i = f(.null, CGWindowListOption.optionIncludingWindow.rawValue, id, CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { shots.append(i) } else { break } }
                if shots.count >= 240 { tm.invalidate(); a.window?.orderOut(nil); DispatchQueue.concurrentPerform(iterations: shots.count) { n in autoreleasepool { try? NSBitmapImageRep(cgImage: shots[n]).representation(using: .png, properties: [.compressionFactor: 0.2])?.write(to: URL(fileURLWithPath: String(format: "%@/ui%03d.png", dir, n))) } }; NSApp.terminate(nil) }
            }
        }
    }

    /// Pictures of the settings, the language picker and the menu in every language, drawn without showing a window. "--quick" does English only.
    static func langSheet(_ dir: String) {
        let m = Model(), was = (m.language, m.selected, m.look), quick = CommandLine.arguments.contains("--quick")
        func shot<V: View>(_ v: V, _ name: String, _ size: CGSize? = nil, then: () -> Void = {}) {
            let h = NSHostingView(rootView: v), z = size ?? h.fittingSize, w = NSWindow(contentRect: CGRect(origin: .zero, size: z), styleMask: size == nil ? [.borderless] : [.titled, .fullSizeContentView], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false; w.contentView = h; h.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date() + 0.12); then(); RunLoop.main.run(until: Date() + 0.3)
            if let r = h.bitmapImageRepForCachingDisplay(in: h.bounds) { h.cacheDisplay(in: h.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(name).png")) }
            w.contentView = nil
        }
        for l in Lang.all where !quick || l.id == "en" {
            for k in Look.allCases { for tab in 0..<6 where l.id == "en" || (k == .yarn) == (tab % 2 == 0) || tab == 5 {
                m.look = k; m.selected = "songsong"; m.language = l.id == "en" ? "fr" : "en"
                shot(Studio(model: m, tab: tab), "\(l.id)-\(k.rawValue)-\(tab)", CGSize(width: 940, height: 730)) { m.language = l.id }       // switched while open
            } }
            for (k, id) in [(Look.yarn, "songsong"), (.parts, "songsong")] { m.look = k; m.selected = id; shot(LanguagePicker(model: m) {}, "\(l.id)-picker-\(k.rawValue)"); shot(CatMenu(model: m, yarnOut: false, throwYarn: {}, customize: {}, quit: {}), "\(l.id)-menu-\(k.rawValue)") }
            for s in Style.builtins { if let i = Still.image(s, act: .meow, t: 0.5, scale: 2) { Still.png(i, "\(dir)/\(l.id)-says-\(s.id).png") } }
        }
        (m.language, m.selected, m.look) = was
    }

    /// Picture of one of this app's own windows (needs no Screen Recording permission).
    static func snap(_ id: Int, _ path: String) {
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let f = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return }
        if let i = unsafeBitCast(f, to: Fn.self)(.null, CGWindowListOption.optionIncludingWindow.rawValue, UInt32(id), CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { Still.png(i, path) }
    }
}
