using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows.Threading;

/// The Mac app's checks, plus a few that only make sense on Windows. A scripted mouse is used, so the real pointer never moves.
static class SelfTest
{
    static readonly StringBuilder log = new StringBuilder(); static bool ok = true;
    static void Check(string n, bool b, object note = null) { log.AppendLine((b ? "PASS " : "FAIL ") + n + "  " + note); ok &= b; }
    static MouseSample At(double x, double y) => new MouseSample { p = new P2(x, y) };
    static HashSet<Act> Go(double secs, Follower f, Func<double, int, MouseSample> g) { var s = new HashSet<Act>(); for (int i = 0; i < (int)(secs * 60); i++) { f.step(1 / 60.0, g(i / 60.0, i)); s.Add(f.anim.act); } return s; }
    static Follower Fresh() { var f = new Follower { size = 0.72 }; f.jump(new P2(500, 500)); Go(1.5, f, (t, i) => At(500, 500)); return f; }
    static List<Act> Cues(double secs, Func<double, int, MouseSample> g) { var f = Fresh(); var l = new List<Act>(); for (int i = 0; i < (int)(secs * 60); i++) { f.step(1 / 60.0, g(i / 60.0, i)); if (f.cue is Act a) l.Add(a); } return l; }

    public static bool Logic(string path)
    {
        var f = Fresh(); Check("settles to idle", f.anim.act == Act.idle, f.anim.act);
        var paw = Rig.ProjectGround(M.cos(f.anim.heading) * 33, M.sin(f.anim.heading) * 33);
        Check("paws rest on the pointer", M.hypot(f.pos.x + paw.x * 0.72 - 500, f.pos.y + paw.y * 0.72 - 501) < 2);
        foreach (var (n, x, y) in new[] { ("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100) }) { f = Fresh(); var r = Go(0.6, f, (t, i) => At(x, y)); Check("runs " + n, r.Contains(Act.run)); Check("catches up " + n, M.hypot(f.pos.x - x, f.pos.y - y) < 45, f.gap); }
        foreach (var (n, a) in new[] { ("right", 0f), ("left", M.PI), ("up", M.PI / 2), ("down", -M.PI / 2) }) foreach (var v in new[] { 60.0, 150, 400 })
            { f = Fresh(); Go(1, f, (t, i) => At(500 + Math.Cos(a) * v * t, 500 + Math.Sin(a) * v * t)); Check($"faces {n} when going {n} at {v}", M.abs(M.wrapAngle(f.anim.heading - a)) < 0.3f, f.anim.heading); }
        f = Fresh(); float worst = 0; Go(20, f, (t, i) =>
        {
            var m = At(500 + 380 * Math.Sin(t * 3.1) * Math.Cos(t * 1.7), 500 + 300 * Math.Sin(t * 2.3)); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0;
            var p = f.anim.pose; worst = new[] { worst, p.head.Length, p.hip.Length, p.chest.Length, p.fl.Length }.Max(); if (float.IsNaN(worst)) worst = 999; return m;
        }); Check("body holds together", worst < 95, worst);
        f = Fresh(); for (int i = 0; i < 40; i++) { var m = At(900, 500); m.leftClicks = 1; f.step(0.5, m); } Check("survives a slow computer", f.anim.pose.head.Length < 95);
        f = Fresh(); Check("slow move walks", Go(1, f, (t, i) => At(500 + 90 * t, 500)).Contains(Act.walk));
        MouseSample Still500(Action<int, Box> c, int i) { var b = new Box { m = At(500, 500) }; c(i, b); return b.m; }
        bool Does(double secs, Act a, Action<int, Box> c) { f = Fresh(); return Go(secs, f, (t, i) => Still500(c, i)).Contains(a); }
        Check("left click", Does(0.1, Act.leftPaw, (i, b) => b.m.leftClicks = i == 2 ? 1 : 0)); Check("right click", Does(0.1, Act.rightPaw, (i, b) => b.m.rightClicks = i == 2 ? 1 : 0)); Check("middle click", Does(0.1, Act.bothPaws, (i, b) => b.m.otherClicks = i == 2 ? 1 : 0));
        f = Fresh(); Check("drag", Go(0.5, f, (t, i) => { var m = At(500 + 100 * t, 500); m.left = true; m.leftClicks = i == 0 ? 1 : 0; return m; }).Contains(Act.drag));
        Go(1, f, (t, i) => At(550, 500)); Check("drag ends", f.anim.act == Act.idle, f.anim.act);
        Check("scroll rolls", Does(0.4, Act.roll, (i, b) => b.m.scroll = 4)); Go(1, f, (t, i) => At(500, 500)); Check("roll ends", f.anim.act == Act.idle, f.anim.act);
        Check("volume talks", Does(0.1, Act.meow, (i, b) => b.m.volume = i == 1 ? 0.5f : (float?)null)); Check("busy waits", Does(0.2, Act.loading, (i, b) => b.m.busy = true));
        f = Fresh(); var s = Go(1.6, f, (t, i) => At(500 + 35 * Math.Sin(t * 2 * Math.PI * 3), 500)); Check("gentle shake purrs", s.Contains(Act.purr) && !s.Contains(Act.fall));
        f = Fresh(); s = Go(1.6, f, (t, i) => At(500 + 150 * Math.Sin(t * 2 * Math.PI * 4), 500)); Check("hard shake falls", s.Contains(Act.fall) && !s.Contains(Act.purr));
        foreach (var (n, wide, fast, a) in new[] { ("spinning", 150.0, 4.0, Act.fall), ("purring", 35.0, 3.0, Act.purr) })
        {
            f = Fresh(); for (int i = 0; i < 200 && f.anim.act != a; i++) f.step(1 / 60.0, At(500 + wide * Math.Sin(i / 60.0 * 2 * Math.PI * fast), 500));
            int stalls = 0, busy = 0; double far = 0; for (int i = 0; i < 100; i++) { double q = i / 60.0 * 2.2; var p = f.pos; f.step(1 / 60.0, At(500 + 400 * Math.Sin(q), 900 - 400 * Math.Cos(q))); if (f.anim.act == a) busy++; if (i > 30) { far = Math.Max(far, f.gap); if (M.hypot(f.pos.x - p.x, f.pos.y - p.y) < 2) stalls++; } }
            Check("glides along while " + n, stalls == 0 && busy == 100 && far < 260, $"{stalls} stalls, {busy} frames, {far:0} away");
        }
        f = Fresh(); s = Go(60, f, (t, i) => At(500, 500)); Check("sits, then sleeps", s.Contains(Act.sit) && f.anim.act == Act.sleep); Check("wakes", Go(0.3, f, (t, i) => At(530, 500)).Contains(Act.wake));
        f = Fresh(); f.allowSleep = false; Check("no nap when off", !Go(60, f, (t, i) => At(500, 500)).Contains(Act.sleep));
        Follower Left(Plaything toy) { var q = Fresh(); q.toy = toy; return q; }
        f = Left(Plaything.yarn); Check("does not play too soon", !Go(8, f, (t, i) => At(500, 500)).Contains(Act.play)); s = Go(40, f, (t, i) => At(500, 500));
        Check("plays when left alone, with breaks", s.Contains(Act.play) && s.Contains(Act.sit) && !s.Contains(Act.sleep)); Go(40, f, (t, i) => At(500, 500)); Check("sleeps after playing", f.anim.act == Act.sleep);
        f = Left(Plaything.fish); Check("plays nothing while you type", !Go(60, f, (t, i) => { var m = At(500, 500); m.typed = i % 60 == 0; return m; }).Contains(Act.play));
        foreach (var toy in Toys.Real)
        {
            f = Left(toy); Go(11.5, f, (t, i) => At(500, 500)); Check("plays with " + toy, f.anim.act == Act.play && f.anim.toy == toy && f.anim.toyShow > 0.95f);
            float jump = 0, body = 0; var old = toy.At(0).p; for (int i = 1; i < 3000; i++) { var here = toy.At(i / 120f).p; jump = Math.Max(jump, (here - old).Length); old = here; }
            var a = new Animator { toys = toy }; a.play(Act.play); for (int i = 0; i < 1500; i++) { a.step(1 / 60f); body = new[] { body, a.pose.head.Length, a.pose.fl.Length, a.pose.hl.Length }.Max(); }
            Check(toy + " moves smoothly", jump < 5 && body < 95, jump + " " + body);
            Go(0.1, f, (t, i) => At(560, 500)); Check("drops the " + toy + " when the mouse moves", f.anim.act != Act.play); Go(0.4, f, (t, i) => At(560, 500)); Check("and it is gone", f.anim.toyShow < 0.02f);
        }
        {
            var cat = Left(Plaything.trio);
            Go(11, cat, (t, i) => At(500, 500));
            var chosen = cat.anim.toy;
            Go(1, cat, (t, i) => At(500, 500));
            Check("random trio picks one toy for the whole round", Toys.TrioToys.SequenceEqual(new[] { Plaything.yarn, Plaything.wand, Plaything.furBall }) &&
                  Toys.TrioToys.Contains(chosen) && cat.anim.toy == chosen && cat.anim.t > 1.4f);

            var hunter = Left(Plaything.furBall);
            var a = hunter.anim;
            Go(10.62, hunter, (t, i) => At(500, 500));
            var launch = Rig.Build(a.pose, Style.Builtins[0], a.heading, a.eyes, -1, a.time, furBall: a.furBall);
            float tailTop = launch.prims.Where(prim => prim.info.x == (int)Part.tail).Max(prim => prim.b.y + prim.b.w);
            var ball = launch.prims.Last();
            float gap = ball.a.y - ball.a.w - tailTop;
            Check("fur ball starts just above the tail", ball.info.x == (int)Part.furBall && gap > FurBall.Size && gap < 2 * FurBall.Size);
            Go(0.14, hunter, (t, i) => At(500, 500));
            Check("looks back at the fur ball", M.abs(a.pose.headYaw) > 1.4f && FurBall.Position(a.t).x < -50);
            Go(0.35, hunter, (t, i) => At(500, 500));
            Check("fur ball clears the ears", FurBall.Position(a.t).z > a.pose.head.z + 38);
            Go(0.6, hunter, (t, i) => At(500, 500));
            var bounce = new FurBall(FurBall.FirstBounce, 1);
            Check("fur ball compresses on impact and springs back", bounce.compression > 0.1f && a.furBall?.compression == 0);
            Check("leaps after the bouncing fur ball", a.pose.lift > 10 && a.pose.fl.x > 35 &&
                  FurBall.Position(a.t).z > FurBall.Size && bounce.center.z == FurBall.Size && bounce.center.x >= 70);
            Go(0.28, hunter, (t, i) => At(500, 500));
            var landing = FurBall.Position(FurBall.CaughtAt);
            var planted = a.pose;
            bool steady = true;
            for (int i = 0; i < 72; i++)
            {
                hunter.step(1 / 60.0, At(500, 500));
                steady = steady && a.furBall is FurBall held && held.center.Equals(landing) && a.pose.chest.x >= planted.chest.x - 0.5f &&
                    a.pose.hip.x >= planted.hip.x - 0.5f && a.pose.hl.x >= planted.hl.x - 0.5f && a.pose.hr.x >= planted.hr.x - 0.5f;
            }
            Check("holds the fur ball at the landing spot without sliding back", steady && landing.x > bounce.center.x &&
                  new[] { a.pose.fl, a.pose.fr }.All(pawPos => (pawPos + new V3(3.2f, 0, 0) - landing).Length < FurBall.Size + 6));
            Go(0.5, hunter, (t, i) => At(500, 500));
            Check("puts the fur ball away after the catch", a.act != Act.play && !a.furBall.HasValue);
        }
        {
            var cat = Left(Plaything.wand);
            var a = cat.anim;
            // 在匀速段取 40 帧（2/3 秒），避开起步和最后扑住棒尖的刹车动作。
            Go(10.85, cat, (t, i) => At(500, 500));
            var center = cat.pos;
            float start = a.spin;
            bool steady = true, leading = true, twisting = true;
            bool leaning = true, low = true;
            float widestLead = 0, closedAngle = 0, peakTilt = 0;
            int pounces = 0;
            bool airborne = false;
            for (int i = 0; i < 40; i++)
            {
                cat.step(1 / 60.0, At(500, 500));
                steady = steady && cat.pos.x == center.x && cat.pos.y == center.y;
                if (!(a.wand is Wand rod)) { leading = false; continue; }
                var toTip = rod.tip - (a.pose.fl + rod.frontAxis * 3.2f);
                float gap = M.hypot(toTip.x, toTip.y) - rod.radius - 6;
                leading = leading && rod.tip.z == rod.radius && rod.tip.y > 30 && gap > 0 && gap < 14;
                var shaft = rod.end - rod.tip;
                float forward = V3.Cross(rod.tip, shaft).z / M.hypot(rod.tip.x, rod.tip.y);
                leaning = leaning && forward > 0.3f * shaft.z;
                peakTilt = M.max(peakTilt, (float)Math.Atan2(M.hypot(shaft.x, shaft.y), shaft.z));
                low = low && a.pose.hip.z - a.pose.chest.z > 10;
                twisting = twisting && a.pose.headYaw > 1 && rod.frontAxis.y > 0.4f && rod.rearAxis.y < -0.25f;
                float lead = (float)Math.Atan2(rod.tip.y, rod.tip.x);
                widestLead = M.max(widestLead, lead);
                var fore = (a.pose.fl + a.pose.fr) * 0.5f;
                if (a.pose.lift > 5 && M.hypot(fore.x, fore.y) > 30 && M.max(a.pose.hl.x, a.pose.hr.x) < -20)
                {
                    closedAngle = M.max(closedAngle, widestLead - lead);
                    if (!airborne) pounces++;
                    airborne = true;
                }
                if (a.pose.lift < 1) airborne = false;
            }
            Check("wand skims the ground beside the leading paw", leading);
            Check("wand leans forward up to 30 degrees", leaning && M.abs(peakTilt - M.PI / 6) < 0.002f);
            Check("chest stays low as the cat closes in on the wand", low && closedAngle > 0.6f);
            Check("head and shoulders turn ahead of the hips", twisting);
            Check("pounces once per turn with both paws forward and hind legs extended", pounces == 2);
            Check("circles in place three times per second following the wand", steady && M.abs(a.spin - start - 4 * M.PI) < 0.01f);
            float before = a.spin;
            var key = At(500, 500); key.typed = true;
            cat.step(1 / 60.0, key);
            Check("typing interrupts the wand without snapping", a.act != Act.play && M.abs(M.wrapAngle(a.spin - before)) < 0.21f);
            Go(0.7, cat, (t, i) => At(500, 500));
            Check("resumes normal heading after the wand", !a.wand.HasValue && a.spin == 0);

            // 棒尖相对猫身还有领先角，按它在地面实际扫过的角度验证最后半圈。
            float lastAngle = 0, lastStep = float.PositiveInfinity;
            bool slowing = true;
            int brakeFrames = 0;
            for (int frame = 0; frame <= (int)(Wand.CaughtAt * 60); frame++)
            {
                float time = frame / 60f;
                var tip = Wand.Tip(time);
                float angle = Wand.Turn(time) + (float)Math.Atan2(tip.y, tip.x);
                if (lastAngle >= 5 * M.PI && lastAngle < 6 * M.PI - 0.00001f)
                {
                    float delta = angle - lastAngle;
                    slowing = slowing && delta >= 0 && delta < lastStep;
                    lastStep = delta;
                    brakeFrames++;
                }
                lastAngle = angle;
            }
            Check("wand slows throughout the final half turn", slowing && brakeFrames >= 28 && M.abs(lastAngle - 6 * M.PI) < 0.00001f);

            var hunter = Left(Plaything.wand);
            var h = hunter.anim;
            Go(10.5 + Wand.CaughtAt + 0.35, hunter, (t, i) => At(500, 500));
            float stopped = h.spin;
            Check("finishes three turns before holding the wand", M.abs(stopped - 6 * M.PI) < 0.01f);
            Go(0.5, hunter, (t, i) => At(500, 500));
            bool holds = h.wand is Wand caught && new[] { h.pose.fl, h.pose.fr }.All(pawPos =>
                (pawPos + new V3(3.2f, 0, 0) - caught.tip).Length < 6 + caught.radius);
            Check("stops and grips the wand with both paws", holds && h.spin == stopped && h.pose.lift < 0.1f && h.pose.fl.y > 0 && h.pose.fr.y < 0);
            Go(0.8, hunter, (t, i) => At(500, 500));
            Check("puts the wand away after catching it", h.act != Act.play && !h.wand.HasValue);
        }
        // 覆盖抓住之后的动作切换，尤其是玩具还在缩小的前几帧。
        foreach (var (toy, duration) in new[] { (Plaything.wand, Wand.Duration), (Plaything.furBall, FurBall.Duration) })
        {
            var cat = Left(toy);
            var a = cat.anim;
            Go(10.5 + duration - 0.08, cat, (t, i) => At(500, 500));
            var planted = a.pose;
            var center = cat.pos;
            bool steady = a.act == Act.play, lifted = false;
            int heldFrames = 0;
            for (int i = 0; i < 120; i++)
            {
                cat.step(1 / 60.0, At(500, 500));
                var p = a.pose;
                steady = steady && cat.pos.x == center.x && cat.pos.y == center.y && (a.act == Act.play || a.act == Act.sit) &&
                    p.chest.x >= planted.chest.x - 0.5f && p.hip.x >= planted.hip.x - 0.5f;
                if (a.act == Act.sit && a.toyShow > 0.02f)
                {
                    if ((p.fl - planted.fl).Length < 0.5f && (p.fr - planted.fr).Length < 0.5f) heldFrames++;
                    else steady = false;
                }
                else if (a.toyShow <= 0.02f && p.fl.z > planted.fl.z + 2) lifted = true;
            }
            Check($"{toy} stays pinned until it disappears", heldFrames >= 10 && a.toyShow <= 0.02f);
            Check($"sits at the {toy} landing spot without sliding back", steady && lifted && a.act == Act.sit && a.pose.chest.z > 36);
            var moves = Go(0.9, cat, (t, i) => At(760, 500));
            Check($"follows the pointer again after the {toy}", moves.Contains(Act.run) && cat.gap < 45 && M.abs(a.pose.chest.x - 11) < 1);
        }
        {
            // 已过睡眠时间，抓住黑棒时允许小猫睡觉。
            var cat = Left(Plaything.wand);
            var a = cat.anim;
            cat.allowSleep = false;
            Go(80, cat, (t, i) => { var m = At(500, 500); m.typed = true; return m; });
            for (int i = 0; i < 1200; i++)
            {
                cat.step(1 / 60.0, At(500, 500));
                if (a.act == Act.play && a.t > Wand.CaughtAt + 0.3f) break;
            }
            cat.allowSleep = true;
            float landing = a.pose.chest.x;
            var states = Go(4, cat, (t, i) => At(500, 500));
            Check("sits before napping at the wand landing spot", states.Contains(Act.play) && states.Contains(Act.sit) &&
                  a.act == Act.sleep && a.pose.chest.x >= landing - 0.5f && a.pose.chest.z < 16);
        }
        f = Left(Plaything.none); Check("no toy, no play", !Go(39, f, (t, i) => At(500, 500)).Contains(Act.play)); f = Left(Plaything.any); Go(11.5, f, (t, i) => At(500, 500)); Check("surprise picks a real toy", Toys.Real.Contains(f.anim.toy) && f.anim.act == Act.play);
        Check("one sound per click", Cues(1, (t, i) => Still500((n, b) => b.m.leftClicks = n == 2 ? 1 : 0, i)).SequenceEqual(new[] { Act.leftPaw })); Check("one sound per scroll", Cues(1, (t, i) => Still500((n, b) => b.m.scroll = 4, i)).SequenceEqual(new[] { Act.roll }));
        Check("one sound per volume change", Cues(1, (t, i) => Still500((n, b) => b.m.volume = n == 1 ? 0.5f : (float?)null, i)).SequenceEqual(new[] { Act.meow }));
        Check("hard shake sounds once", Cues(1.6, (t, i) => At(500 + 150 * Math.Sin(t * 2 * Math.PI * 4), 500)).SequenceEqual(new[] { Act.fall })); Check("moving and resting are silent", Cues(60, (t, i) => At(500 + Math.Min(400, 300 * t), 500)).Count == 0);
        var broken = Sounds.Broken(); Check("every sound is there", broken.Length == 0, string.Join(" ", broken));
        f = Fresh(); Go(0.6, f, (t, i) => At(900, 500)); Go(1.5, f, (t, i) => At(900, 500)); Check("turns back to face you", M.abs(M.wrapAngle(f.anim.heading + 0.8f)) < 0.1f, f.anim.heading);
        var js = new System.Web.Script.Serialization.JavaScriptSerializer(); int lost = 0;
        for (int i = 0; i < 200; i++) { var r = Style.Surprise(); if (Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(r.ToJson()))).Key != r.Key) lost++; } Check("styles survive saving", lost == 0, lost);
        Check("Windows only offers options it can draw", !Style.Patterns.Contains(Pattern.suit) && !Style.Patterns.Contains(Pattern.hood) && !Style.Accessories.Contains(Accessory.cape) && Style.Patterns.Contains(Pattern.blueAby) && Style.PatternLabels.Length == 8 &&
              Style.Accessories.Contains(Accessory.fleeceVest) && Style.Accessories.Contains(Accessory.floralKnit) && Style.Accessories.Contains(Accessory.colorblockJacket) &&
              Style.Accessories.Contains(Accessory.printedVest) && Style.Accessories.Contains(Accessory.stripedCami) &&
              Style.Accessories.Contains(Accessory.mintSweatshirt) && Style.Accessories.Contains(Accessory.anchorSweatshirt) && Style.AccessoryLabels.Length == 12);
        var mac = Style.FromJson(js.Deserialize<Dictionary<string, object>>("{\"id\":\"X\",\"name\":\"From a Mac\",\"animal\":\"fox\",\"pattern\":2,\"accessory\":\"bow\",\"fluff\":2.4000000953674316,\"nose\":true,\"emoji\":\"\U0001F438\"}")); Check("opens a style made on a Mac", mac.animal == Animal.fox && mac.pattern == Pattern.tuxedo && mac.accessory == Accessory.bow && mac.nose);
        Check("Songsong is the only built-in", Style.Builtins.Length == 1 && Style.Builtins[0].id == "songsong" && Style.Builtins[0].name == "Songsong" && Style.Builtins[0].pattern == Pattern.lynx && Style.Builtins[0].accessory == Accessory.jacket);
        var songsong = Style.Builtins.Single(x => x.id == "songsong").Copy(); songsong.id = "copy"; songsong.accessoryColor = "39B3A3";
        var saved = Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(songsong.ToJson())));
        Check("custom Songsong survives saving", saved.Key == songsong.Key && (int)saved.pattern == 8 && saved.accessory == Accessory.jacket);
        RigFrame Outfit() => Rig.Build(Pose.Rest, saved, -M.PI / 2, EyeMode.open, -1, 0);
        var dressed = Outfit(); songsong.accessory = Accessory.none; saved.accessory = Accessory.none; var plain = Outfit();
        Check("Songsong keeps its coat and pointer position without the jacket", dressed.u.p1.x == plain.u.p1.x && dressed.paw.Equals(plain.paw) && dressed.u.p3.w == 1 && plain.u.p3.w == 0 && dressed.prims.Any(x => x.info.x == (int)Part.button) && !plain.prims.Any(x => x.info.x == (int)Part.button));
        var vest = saved.Copy(); vest.accessory = Accessory.fleeceVest;
        var fitted = Rig.Build(Pose.Rest, vest, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Fleece vest leaves the legs bare", fitted.u.p3.w == 2 && fitted.paw.Equals(plain.paw) &&
              fitted.prims[0].info.x == (int)Part.body && fitted.prims[1].info.x == (int)Part.neck &&
              fitted.prims.Skip(2).SequenceEqual(plain.prims.Skip(2)));
        vest.WearColor = "8AB5A7";
        Check("Fleece vest starts lavender and saves its own colour", fitted.u.acc.Equals(Style.Vec("BDA9D9")) &&
              Rig.Build(Pose.Rest, vest, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("8AB5A7")) && vest.accessoryColor == saved.accessoryColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(vest.ToJson()))).Key == vest.Key);
        var knit = vest.Copy(); knit.accessory = Accessory.floralKnit;
        var sweater = Rig.Build(Pose.Rest, knit, -M.PI / 2, EyeMode.open, -1, 0);
        var sleeves = Enumerable.Range(0, sweater.prims.Count).Where(i => sweater.prims[i].info.x == (int)Part.forelow).ToArray();
        Check("Floral knit sleeves follow the forelegs", sweater.u.p3.w == 3 && sweater.paw.Equals(plain.paw) &&
              sleeves.Length == 2 && sleeves.All(i => sweater.prims[i - 1].info.x == (int)Part.foreleg && sweater.prims[i - 1].b.Equals(sweater.prims[i].a)));
        knit.WearColor = "84AEDA";
        Check("Floral knit starts blue and remembers its own colour", sweater.u.acc.Equals(Style.Vec("90BDDF")) &&
              Rig.Build(Pose.Rest, knit, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("84AEDA")) && knit.fleeceColor == vest.WearColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(knit.ToJson()))).Key == knit.Key);
        var jacket = knit.Copy(); jacket.accessory = Accessory.colorblockJacket;
        var suit = Rig.Build(Pose.Rest, jacket, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Colorblock jacket has four snaps and keeps the pointer in place", suit.u.p3.w == 4 && suit.paw.Equals(plain.paw) &&
              suit.prims.Count(x => x.info.x == (int)Part.button) == 4 && dressed.prims.Count(x => x.info.x == (int)Part.button) == 3);
        jacket.WearColor = "87A96B";
        Check("Colorblock jacket starts green and saves its own colour", suit.u.acc.Equals(Style.Vec("B2B54D")) &&
              Rig.Build(Pose.Rest, jacket, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("87A96B")) && jacket.knitColor == knit.WearColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(jacket.ToJson()))).Key == jacket.Key);
        var printed = jacket.Copy(); printed.accessory = Accessory.printedVest;
        var tank = Rig.Build(Pose.Rest, printed, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Printed vest leaves the legs and pointer in place", tank.u.p3.w == 5 && tank.paw.Equals(plain.paw) &&
              tank.prims.Last().info.x == (int)Part.neck &&
              tank.prims.Skip(2).Take(tank.prims.Count - 3).SequenceEqual(plain.prims.Skip(2)));
        printed.WearColor = "9CB6DE";
        Check("Printed vest saves its lilac colour independently", tank.u.acc.Equals(Style.Vec("B19FC9")) &&
              Rig.Build(Pose.Rest, printed, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("9CB6DE")) &&
              printed.fleeceColor == vest.WearColor && printed.colorblockColor == jacket.WearColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(printed.ToJson()))).Key == printed.Key);
        var cami = printed.Copy(); cami.accessory = Accessory.stripedCami;
        var straps = Rig.Build(Pose.Rest, cami, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Striped cami leaves the legs and pointer in place", straps.u.p3.w == 6 && straps.paw.Equals(plain.paw) &&
              straps.prims.Last().info.x == (int)Part.neck &&
              straps.prims.Skip(2).Take(straps.prims.Count - 3).SequenceEqual(plain.prims.Skip(2)));
        cami.WearColor = "8AB5A7";
        Check("Striped cami saves its pink colour independently", straps.u.acc.Equals(Style.Vec("F5B3AC")) &&
              Rig.Build(Pose.Rest, cami, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("8AB5A7")) &&
              cami.printedVestColor == printed.WearColor && cami.accessoryColor == saved.accessoryColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(cami.ToJson()))).Key == cami.Key);
        var mint = cami.Copy(); mint.accessory = Accessory.mintSweatshirt;
        var sweatshirt = Rig.Build(Pose.Rest, mint, -M.PI / 2, EyeMode.open, -1, 0);
        var cuffs = Enumerable.Range(0, sweatshirt.prims.Count).Where(i => sweatshirt.prims[i].info.x == (int)Part.forelow).ToArray();
        Check("Mint sweatshirt has two sleeves and no harness", sweatshirt.u.p3.w == 7 && sweatshirt.paw.Equals(plain.paw) &&
              sweatshirt.prims.Count == plain.prims.Count && cuffs.Length == 2 && cuffs.All(i =>
              {
                  var arm = sweatshirt.prims[i - 1]; var cuff = sweatshirt.prims[i];
                  return arm.info.x == (int)Part.foreleg && arm.b.Equals(cuff.a) &&
                         cuff.a.w > plain.prims[i].a.w && cuff.b.Equals(plain.prims[i].b);
              }));
        mint.WearColor = "EBBECD";
        Check("Mint sweatshirt saves its green colour independently", sweatshirt.u.acc.Equals(Style.Vec("D5E9C6")) &&
              Rig.Build(Pose.Rest, mint, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("EBBECD")) &&
              mint.camiColor == cami.WearColor && mint.accessoryColor == saved.accessoryColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(mint.ToJson()))).Key == mint.Key);
        var anchor = mint.Copy(); anchor.accessory = Accessory.anchorSweatshirt;
        var nautical = Rig.Build(Pose.Rest, anchor, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Anchor sweatshirt keeps the sleeves and has no neck warmer", nautical.u.p3.w == 8 && nautical.paw.Equals(plain.paw) &&
              nautical.prims.SequenceEqual(sweatshirt.prims));
        anchor.WearColor = "A4BECC";
        Check("Anchor sweatshirt saves its ivory colour independently", nautical.u.acc.Equals(Style.Vec("F6E8D4")) &&
              Rig.Build(Pose.Rest, anchor, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(Style.Vec("A4BECC")) &&
              anchor.sweatshirtColor == mint.WearColor && anchor.accessoryColor == saved.accessoryColor &&
              Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(anchor.ToJson()))).Key == anchor.Key);
        jacket.accessory = Accessory.jacket;
        Check("Switching back restores the varsity jacket", Rig.Build(Pose.Rest, jacket, -M.PI / 2, EyeMode.open, -1, 0).u.acc.Equals(dressed.u.acc));
        var blue = saved.Copy(); blue.fur = "D0A777"; blue.SelectPattern(Pattern.blueAby);
        var blueRig = Rig.Build(Pose.Rest, blue, -M.PI / 2, EyeMode.open, -1, 0);
        Check("Blue Abyssinian keeps Songsong's shape", blueRig.u.p1.x == 9 && blue.fur == "A78161" && blue.fur2 == "4C525D" && blueRig.prims.SequenceEqual(plain.prims));
        var tint = blue.Copy(); tint.fur = "000000"; tint.fur2 = "0000FF";
        Check("Blue Abyssinian mixes in 10% of the secondary colour", Rig.Build(Pose.Rest, tint, -M.PI / 2, EyeMode.open, -1, 0).u.fur2.Equals(new V4(0, 0, 0.10f, 1)));
        blue.fur2 = "464F60";
        var restored = Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(blue.ToJson())));
        restored.SelectPattern(Pattern.lynx);
        Check("switching back restores the previous coat", restored.fur == "D0A777" && restored.fur2 == saved.fur2);
        restored.SelectPattern(Pattern.blueAby);
        Check("custom Blue Abyssinian colours survive saving and switching", restored.Key == blue.Key);
        var a1 = new Model(); a1.set.sounds = false; a1.set.soundVolume = 0.3; a1.Select("songsong"); a1.Edit(x => x.fur = "3366FF"); a1.Edit(x => x.name = "Blue"); Check("editing a built-in makes one copy", a1.custom.Count == 1 && a1.Current.name == "Blue" && Style.Builtins[0].fur == "D39F6C");
        a1.Save(); var b1 = new Model(); Check("settings and styles survive a restart", b1.custom.Count == 1 && b1.Current.Key == a1.Current.Key && !b1.set.sounds && b1.set.soundVolume == 0.3); b1.Remove(b1.Current); Check("delete falls back to Songsong", b1.custom.Count == 0 && b1.Current.id == "songsong"); b1.Save();
        var en = Lang.English.texts; var ids = Lang.All.Where(l => l.file == null).Select(l => l.id).ToArray(); Check("ships five languages", new[] { "en", "zh-Hans", "fr", "ja", "es" }.All(ids.Contains), string.Join(" ", ids));
        foreach (var l in Lang.All.Where(l => l.file == null && l.id != "en")) { var gone = en.Keys.Where(k => Language.Base(k) == k && !l.texts.ContainsKey(k)).ToArray(); Check(l.code + " is complete", gone.Length == 0, string.Join(" ", gone)); }
        var need = Enum.GetNames(typeof(Act)).Select(x => "move." + x).Concat(Enum.GetNames(typeof(Plaything)).Select(x => "toy." + x)).Concat(Enum.GetNames(typeof(Animal)).Select(x => "animal." + x)).Concat(Enum.GetNames(typeof(Pattern)).Select(x => "pattern." + x)).Concat(Enum.GetNames(typeof(Accessory)).Select(x => "wear." + x)).Concat(Style.Builtins.Select(x => "style." + x.id)).Where(k => !en.ContainsKey(k)).ToArray(); Check("every move and style has a text", need.Length == 0, string.Join(" ", need));
        Lang.Use("en"); Check("English stays as it was", Style.Builtins.All(x => x.Title == x.name && x.Says == x.word) && Lang.L("menu.off") == "Turn off" && Lang.L("cursor.login") == "Open when I sign in");
        string Finds(params string[] w) => Lang.Match(w)?.id;
        Check("follows the computer", Finds("fr-CA") == "fr" && Finds("zh-CN") == "zh-Hans" && Finds("es-MX") == "es" && Finds("ja") == "ja" && Finds("xx", "ja-JP") == "ja" && Finds("en-GB", "fr") == "en" && Finds("") == null); Check("Traditional Chinese readers don't get Simplified", Finds("zh-Hant-TW") == null && Finds("zh-HK") == null);
        Lang.Use("zh-Hans"); Check("Songsong has its Chinese name", Style.Builtins[0].Title == "松松");
        Lang.Use("fr"); var own = Style.Builtins[0].Copy(); string was = own.Title; own.id = "X"; own.word = "Hello"; Check("built-in styles are translated, own names and words are not", was == "Songsong" && own.Title == "Songsong" && own.Says == "Hello" && Style.Builtins[0].Says == "MIAOU !");
        Check("a copy of a copy keeps its name", Model.CopyName("Ours") == "Ours à moi" && Model.CopyName("Ours à moi") == "Ours à moi"); Check("fills in words", Lang.L("delete.ask", "name", "{name} $1") == "Supprimer « {name} $1 » ?");
        Language Read(string t) { try { return new Language(t, "t", null, en); } catch (Language.Problem) { return null; } }
        var bits = Read("{\"language\":\"Test\",\"code\":\"xx\",\"texts\":{\"tab.style\":\"Look\",\"delete.ask\":\"Gone?\",\"nonsense\":\"x\",\"tab.cursor\":5,\"edit.nose\":\" \"}}"); Check("keeps only the good lines of a file", bits != null && bits.texts.Count == 1 && bits.texts["tab.style"] == "Look");
        Check("refuses broken files", Read("{") == null && Read("[]") == null && Read("{\"texts\":{\"tab.style\":\"x\"}}") == null && Read("{\"language\":\"A\",\"texts\":{}}") == null); Check("the file to translate opens again", Read(Lang.Template())?.texts.Count == en.Count && Lang.Template().Contains("My language"));
        string mineFile = Path.Combine(Store.Folder, "in.txt"); File.WriteAllText(mineFile, "{\"language\":\"Nederlands\",\"code\":\"nl\",\"author\":\"../../An na\",\"texts\":{\"tab.style\":\"Stijl\"}}"); var nl = Lang.Add(mineFile); int had = Lang.All.Count; Lang.Add(mineFile);
        b1.Speak(nl.id); Check("somebody's own language works", Lang.L("tab.style") == "Stijl" && Lang.L("tab.cursor") == "Cursor" && Finds("nl-BE") == nl.id, nl.id); Check("its file stays in its folder", Path.GetFullPath(Path.GetDirectoryName(nl.file)) == Path.GetFullPath(Lang.Folder)); Check("adding it again replaces it", Lang.All.Count == had);
        b1.Save(); Lang.Use("en"); var again = new Model(); Check("the language is remembered", again.set.language == nl.id && Lang.Now.id == nl.id); Lang.Remove(nl); again.Speak(""); Check("a language can be removed", Lang.All.Count == had - 1 && Lang.Now.file == null); again.Speak("en"); again.Save();
        b1.AtLogin = true; bool on = b1.AtLogin; b1.AtLogin = false; Check("opens at sign-in, and can be turned off", on && !b1.AtLogin);
        File.WriteAllText(path, log.ToString()); return ok;
    }
    sealed class Box { public MouseSample m; }

    static void Shot(string path) { var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; using (var i = new Bitmap(b.Width, b.Height)) { using (var g = Graphics.FromImage(i)) g.CopyFromScreen(b.X, b.Y, 0, 0, b.Size); i.Save(path, ImageFormat.Png); } }

    /// Puts the real overlay on the real screen, first with a scripted pointer, then with simulated mouse input.
    public static bool Screen(string dir)
    {
        var area = System.Windows.Forms.Screen.PrimaryScreen.Bounds; double cx = area.Width / 2.0, cy = -area.Height / 2.0; var seen = new HashSet<Act>(); int n = 0, frames = 0; double next = 0; var end = new ManualResetEvent(false);
        var model = new Model(); model.set.sounds = false; model.Select("songsong");
        var o = new Overlay(model) { done = () => end.Set() };
        o.script = t =>
        {
            var m = At(cx, cy);
            if (t < 1.5) m.p = new P2(cx + 300 * Math.Cos(t * 3), cy + 160 * Math.Sin(t * 3));
            else if (t < 3) m.leftClicks = t > 2.2 && !seen.Contains(Act.leftPaw) ? 1 : 0;
            else if (t < 4) m.scroll = 5;
            else if (t < 5.5) m.volume = t > 4.4 && !seen.Contains(Act.meow) ? 0.8f : (float?)null;
            else if (t < 7) m.p = new P2(cx + 160 * Math.Sin(t * 25), cy);
            else if (t > 10) return null;
            return m;
        };
        o.watch = (t, s, f) => { frames++; seen.Add(f.anim.act); if (t > next) { next = t + 0.5; s.bmp.Save(Path.Combine(dir, $"frame{++n:00}.png"), ImageFormat.Png); } };
        // 正常启动时托盘先画头像并初始化 Direct3D，单独记录这一步的耗时。
        var w = System.Diagnostics.Stopwatch.StartNew();
        using (var icon = Still.Head(model.Current, 32)) icon.Save(Path.Combine(dir, "startup.png"), ImageFormat.Png);
        log.AppendLine($"First render took {w.Elapsed.TotalSeconds:0.00} s");
        w.Restart(); o.Start(); Thread.Sleep(4800); Shot(Path.Combine(dir, "screen.png")); end.WaitOne(20000); double secs = w.Elapsed.TotalSeconds; o.Stop();
        Check("the cat runs on screen", o.failed == null && frames > 50, $"{frames} frames in {secs:0.0} s, software drawing: {Renderer.Shared.Software} {o.failed}");
        foreach (var a in new[] { Act.run, Act.leftPaw, Act.roll, Act.meow, Act.fall }) Check("shows " + a, seen.Contains(a));

        // Real input, sent through Windows itself
        long arrow = SystemPointer.Fingerprint(); seen.Clear(); o = new Overlay(model); o.watch = (t, s, f) => { lock (seen) seen.Add(f.anim.act); };
        o.Start(); Thread.Sleep(1500); long dot = SystemPointer.Fingerprint(); Check("the arrow turns into a dot", dot != arrow);
        void Send(int x, int y, int data, int flags) => Native.SendInput(1, new[] { new Native.MOUSEINPUT { dx = x, dy = y, data = data, flags = flags } }, System.Runtime.InteropServices.Marshal.SizeOf(typeof(Native.MOUSEINPUT)));
        void Move(double x, double y) => Send((int)(x * 65535), (int)(y * 65535), 0, 0x8001);
        bool Saw(Act a) { lock (seen) return seen.Contains(a); }
        for (int i = 0; i < 40; i++) { Move(0.3 + i * 0.01, 0.5); Thread.Sleep(15); } Thread.Sleep(900); Native.GetCursorPos(out var at); Check("simulated mouse moves the pointer", Math.Abs(at.x - 0.69 * area.Width) < 5, at.x); Check("follows the real pointer", Saw(Act.run) || Saw(Act.walk)); double S = Native.Scale(at);
        Check("stands at the real pointer", M.hypot(o.follower.pos.x - at.x / S, o.follower.pos.y + at.y / S) < 45, $"{o.follower.pos.x:0},{o.follower.pos.y:0} pointer {at.x},{at.y}"); Shot(Path.Combine(dir, "live.png"));
        Send(0, 0, 0, 0x8); Send(0, 0, 0, 0x10); Thread.Sleep(600); Check("hears a right click", Saw(Act.rightPaw));
        for (int i = 0; i < 6; i++) { Send(0, 0, -120, 0x800); Thread.Sleep(60); } Thread.Sleep(300); Check("hears scrolling", Saw(Act.roll));
        o.ToggleYarn(); Thread.Sleep(500); Check("throws the yarn", o.HasYarn && o.failed == null); Shot(Path.Combine(dir, "yarn.png")); o.ToggleYarn(); Thread.Sleep(300); Check("puts the yarn away", !o.HasYarn);
        model.set.hidePointer = false; Thread.Sleep(500); Check("shows the arrow when asked", SystemPointer.Fingerprint() == arrow); model.set.hidePointer = true; Thread.Sleep(500);
        // Typing hides everything, but clicks in an administrator program must not be mistaken for typing.
        void Key() { foreach (int up in new[] { 0, 2 }) Native.SendInput(1, new[] { new Native.MOUSEINPUT { type = (IntPtr)1, dx = 0x10, dy = up } }, System.Runtime.InteropServices.Marshal.SizeOf(typeof(Native.MOUSEINPUT))); }
        bool Soon(Func<bool> f) => SpinWait.SpinUntil(() => { Thread.Sleep(30); return f(); }, 3000);
        Check("asks Windows what it may hear", Reach.Now() == Hearing.all, Reach.Now());
        Key(); Check("typing hides the dot", Soon(() => SystemPointer.Fingerprint() != dot && SystemPointer.Fingerprint() != arrow));
        o.hearing = () => Hearing.administrator; Check("the dot is back in an administrator program", Soon(() => SystemPointer.Fingerprint() == dot));
        Key(); Thread.Sleep(700); Check("and stays there", SystemPointer.Fingerprint() == dot);
        o.hearing = () => Hearing.elsewhere; Check("the permission screen gets the normal arrow", Soon(() => SystemPointer.Fingerprint() == arrow));
        o.hearing = () => Hearing.all; Check("and the dot returns after it", Soon(() => SystemPointer.Fingerprint() == dot));
        o.Stop(); Check("gives the arrow back", SystemPointer.Fingerprint() == arrow); Check("no errors", o.failed == null, o.failed);
        File.WriteAllText(Path.Combine(dir, "screen.txt"), log.ToString()); return ok;
    }

    /// If a test gets stuck, writes down what every step was doing instead of just timing out.
    static string step = "start";
    static void Watch(string file, int seconds)
    {
        var main = Thread.CurrentThread;
        new Thread(() =>
        {
            Thread.Sleep(seconds * 1000);
#pragma warning disable 618
            string where; try { main.Suspend(); where = new System.Diagnostics.StackTrace(main, false).ToString(); } catch (Exception e) { where = e.Message; } finally { try { main.Resume(); } catch (ThreadStateException) { } }
#pragma warning restore 618
            File.WriteAllText(file, log + "FAIL stuck at " + step + "\n" + where); Environment.Exit(4);
        }) { IsBackground = true }.Start();
    }

    public static bool StudioTest(string dir)
    {
        Directory.CreateDirectory(dir); Watch(Path.Combine(dir, "studio.txt"), 240);
        var app = new System.Windows.Application { ShutdownMode = System.Windows.ShutdownMode.OnExplicitShutdown }; var model = new Model(); model.set.sounds = false; model.Select("songsong");
        var s = new Studio(model); s.Show(); Exception bad = null; app.DispatcherUnhandledException += (o, e) => { bad = e.Exception; e.Handled = true; };
        void Wait(double secs) { var f = new DispatcherFrame(); var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(secs) }; t.Tick += (o, e) => { t.Stop(); f.Continue = false; }; t.Start(); Dispatcher.PushFrame(f); }
        Wait(1.5); s.Snap(Path.Combine(dir, "studio-style.png")); Shot(Path.Combine(dir, "studio-screen.png")); int steps = 0;
        foreach (var now in s.ClickEverything()) { step = now; Wait(0.06); steps++; if (now == "cursor tab") { Wait(0.4); s.Snap(Path.Combine(dir, "studio-cursor.png")); } if (now.StartsWith("style ")) { Wait(0.4); s.Snap(Path.Combine(dir, "studio-songsong.png")); } if (bad != null) { Check(now, false, bad); break; } }
        Check("every button works", bad == null, steps + " presses");
        foreach (var l in Lang.All)
        {
            step = "language " + l.id; model.Speak(l.id);
            foreach (var look in new[] { "yarn", "parts" })
            {
                s.Dress(look); for (int i = 0; i < 6; i++) { if (l.id != "en" && i != 5 && (look == "yarn") != (i % 2 == 0)) continue; model.Select("songsong"); s.OpenTab(i); Wait(0.2); s.Snap(Path.Combine(dir, l.id + "-" + look + "-" + i + ".png")); }
                Studio.Snap(s.Languages(), Path.Combine(dir, l.id + "-picker-" + look + ".png"));
            }
            using (var i = Still.Image(Style.Builtins[0], Act.meow, 0.5f)) i.Save(Path.Combine(dir, l.id + "-says-songsong.png"), ImageFormat.Png);
        }
        Check("switches languages while open", bad == null && model.custom.Count == 0, bad); step = "language menu"; var menu = s.Languages(); Check("the picker lists every language", Studio.Count(menu, "language") == Lang.All.Count + 1, Studio.Count(menu, "language")); s.OpenLanguages(true); Wait(0.3); Check("the picker opens", s.LanguagesOpen); Shot(Path.Combine(dir, "picker-screen.png")); s.OpenLanguages(false); Wait(0.3); Check("the picker closes", !s.LanguagesOpen && bad == null, bad); model.Speak("en");
        step = "own styles"; model.Select("songsong"); model.Edit(x => x.fur = "3366FF"); model.Add(Style.Surprise()); Wait(0.6); s.Snap(Path.Combine(dir, "studio-own.png"));
        foreach (bool red in new[] { true, false }) { Model.Red = red; Still.AppIcon(Style.Builtins[0], 256).Save(Path.Combine(dir, red ? "icon-yarn.png" : "icon-parts.png")); }
        step = "every setting"; int pressed = 0; foreach (var look in new[] { "parts", "yarn" }) { s.Dress(look); for (int i = 0; i < 6; i++) { pressed += s.ClickForm(i); Wait(0.05); } } Check("every setting moves", pressed > 100 && bad == null, pressed + " " + bad); Check("the design is remembered", model.set.look == "yarn"); s.Snap(Path.Combine(dir, "studio-after.png")); Check("own styles appear", model.custom.Count == 2 && bad == null, bad);
        step = "closing"; s.Close(); Wait(0.2); Check("closes", bad == null, bad); File.WriteAllText(Path.Combine(dir, "studio.txt"), log.ToString()); return ok;
    }
}
