import AppKit
import simd

enum Animal: String, Codable, CaseIterable, Identifiable {
    case cat, fox, bunny, bear, dog, picture
    var id: String { rawValue }
    var label: String { L("animal.\(rawValue)") }
    var word: String {
        switch self {
        case .cat: return "MEOW!"
        case .fox: return "YIP!"
        case .bunny: return "SQUEAK!"
        case .bear: return "ROAR!"
        case .dog: return "WOOF!"
        case .picture: return "HEY!"
        }
    }
}

enum Pattern: Int, Codable, CaseIterable, Identifiable {
    case solid, tabby, tuxedo, patches, points, spots, suit, hood, lynx, blueAby
    var id: Int { rawValue }
    var label: String { L("pattern.\(self)") }
    var isSuit: Bool { self == .suit || self == .hood }
}

enum Accessory: String, Codable, CaseIterable, Identifiable {
    case none, collar, bow, santa, cape, jacket, fleeceVest, floralKnit, colorblockJacket, printedVest, stripedCami, mintSweatshirt, anchorSweatshirt
    var id: String { rawValue }
    var label: String { L("wear.\(rawValue)") }
}

/// Everything that makes one character look different from another. Colours are "RRGGBB".
struct Style: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name = "Songsong"
    var animal = Animal.cat
    var pattern = Pattern.lynx
    var fur = "D39F6C"
    var fur2 = "79583C"
    var alternateFur: String?, alternateFur2: String?
    var eye = "C2AA54"
    var pupil = "2B2016"
    var pupilSize: Float = 0.64
    var eyeSize: Float = 1
    var outline = "FFF3DE"
    var outlineWidth: Float = 0.72
    var inner = "ED9C76"
    var nose = true
    var accent = "DB8050"
    var accessory = Accessory.jacket
    var accessoryColor = "C4C654"
    var fleeceColor: String?, knitColor: String?, colorblockColor: String?, printedVestColor: String?
    var camiColor: String?, sweatshirtColor: String?, anchorColor: String?
    /// 每件新衣单独记色，保留原有配饰的颜色。
    var wearColor: String {
        get {
            switch accessory {
            case .fleeceVest: return fleeceColor ?? "BDA9D9"
            case .floralKnit: return knitColor ?? "90BDDF"
            case .colorblockJacket: return colorblockColor ?? "B2B54D"
            case .printedVest: return printedVestColor ?? "B19FC9"
            case .stripedCami: return camiColor ?? "F5B3AC"
            case .mintSweatshirt: return sweatshirtColor ?? "D5E9C6"
            case .anchorSweatshirt: return anchorColor ?? "F6E8D4"
            default: return accessoryColor
            }
        }
        set {
            switch accessory {
            case .fleeceVest: fleeceColor = newValue
            case .floralKnit: knitColor = newValue
            case .colorblockJacket: colorblockColor = newValue
            case .printedVest: printedVestColor = newValue
            case .stripedCami: camiColor = newValue
            case .mintSweatshirt: sweatshirtColor = newValue
            case .anchorSweatshirt: anchorColor = newValue
            default: accessoryColor = newValue
            }
        }
    }
    var chub: Float = 1.07
    var head: Float = 0.96
    var ears: Float = 0.82
    var tail: Float = 0.87
    var fluff: Float = 2.9
    var word = "MEOW!"
    var emoji = "🐸"
    var imageFile: String? = nil
    var hero: Power? = nil          // optional, so older saved styles still open
    var power: Power { get { hero ?? .none } set { hero = newValue == .none ? nil : newValue } }

    static let builtins: [Style] = [
        Style(id: "songsong"),
    ]
    /// What people read. A style is saved with its English words, and words somebody typed are never translated.
    var title: String { let b = Style.builtins.first { $0.id == id }; return b?.name == name ? L("style.\(id)") : name }
    var says: String { Style.words[word].map { L("word.\($0)") } ?? word }
    private static let words = ["MEOW!": "meow", "YIP!": "yip", "SQUEAK!": "squeak", "ROAR!": "roar", "WOOF!": "woof", "HEY!": "hey", "RIBBIT!": "ribbit", "ZAP!": "zap", "FWOOSH!": "fwoosh", "BRRR!": "brrr", "BOOM!": "boom", "POOF!": "poof", "TA-DA!": "tada"]
    var isBuiltin: Bool { Style.builtins.contains { $0.id == id } }

    /// 蓝色阿比单独记住一组毛色，来回切换时保留两边的自定义配色。
    mutating func selectPattern(_ next: Pattern) {
        if (pattern == .blueAby) != (next == .blueAby) {
            (fur, alternateFur) = (alternateFur ?? "A78161", fur)
            (fur2, alternateFur2) = (alternateFur2 ?? "4C525D", fur2)
        }
        pattern = next
    }

    static func random() -> Style {
        func hex(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat) -> String { NSColor(hue: h.truncatingRemainder(dividingBy: 1), saturation: s, brightness: b, alpha: 1).hex }
        var s = Style()
        s.id = UUID().uuidString
        s.name = L("surprise.names").split { ",，、".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.randomElement() ?? "Biscuit"
        s.animal = [.cat, .cat, .cat, .fox, .bunny, .bear, .dog].randomElement()!
        s.word = s.animal.word
        let h = CGFloat.random(in: 0...1), dark = Bool.random()
        s.fur = hex(h, .random(in: 0.15...0.7), dark ? .random(in: 0.1...0.35) : .random(in: 0.75...1))
        s.fur2 = hex(h + .random(in: -0.08...0.08), .random(in: 0.2...0.7), dark ? .random(in: 0.6...1) : .random(in: 0.3...0.6))
        s.selectPattern(Pattern.allCases.filter { !$0.isSuit }.randomElement()!)
        s.eye = hex(h + 0.5, 0.65, 0.95)
        s.pupil = "101010"
        s.pupilSize = .random(in: 0.6...0.85)
        s.inner = hex(0.98, 0.3, 0.92)
        s.nose = Bool.random()
        s.accent = s.eye
        s.accessory = Accessory.allCases.randomElement()!
        s.accessoryColor = hex(h + 0.35, 0.75, 0.85)
        s.chub = .random(in: 0.88...1.22); s.head = .random(in: 0.9...1.15)
        s.ears = .random(in: 0.8...1.25); s.tail = .random(in: 0.7...1.2)
        s.fluff = s.animal == .fox ? 2.4 : .random(in: 0.9...1.9)
        s.outline = "FAFAF7"; s.outlineWidth = 1; s.eyeSize = 1
        return s
    }
}

extension NSColor {
    convenience init(hex: String) {
        let v = UInt32(hex, radix: 16) ?? 0
        self.init(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var hex: String {
        guard let c = usingColorSpace(.sRGB) else { return "000000" }
        let f = { (x: CGFloat) in Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "%02X%02X%02X", f(c.redComponent), f(c.greenComponent), f(c.blueComponent))
    }
    var rgba: SIMD4<Float> {
        let c = usingColorSpace(.sRGB) ?? .black
        return SIMD4(Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent), 1)
    }
}
