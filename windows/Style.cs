using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Reflection;

// Member names match the Mac app's styles.json, so styles can be shared between the two.
enum Animal { cat, fox, bunny, bear, dog, picture }
enum Pattern { solid, tabby, tuxedo, patches, points, spots, suit = 6, hood = 7, lynx = 8, blueAby = 9 } // 6 and 7 are suit patterns
enum Accessory { none, collar, bow, santa, cape, jacket, fleeceVest, floralKnit, colorblockJacket, printedVest, stripedCami, mintSweatshirt, anchorSweatshirt }

/// Everything that makes one character look different from another. Colours are "RRGGBB".
sealed class Style
{
    public string id = Guid.NewGuid().ToString().ToUpperInvariant(), name = "Songsong";
    public Animal animal = Animal.cat;
    public Pattern pattern = Pattern.lynx;
    public string fur = "D39F6C", fur2 = "79583C", eye = "C2AA54", pupil = "2B2016";
    public string alternateFur, alternateFur2;
    public float pupilSize = 0.64f, eyeSize = 1;
    public string outline = "FFF3DE";
    public float outlineWidth = 0.72f;
    public string inner = "ED9C76";
    public bool nose = true;
    public string accent = "DB8050";
    public Accessory accessory = Accessory.jacket;
    public string accessoryColor = "C4C654";
    public string fleeceColor, knitColor, colorblockColor, printedVestColor, camiColor, sweatshirtColor, anchorColor;
    /// 每件新衣单独记色，保留原有配饰的颜色。
    public string WearColor
    {
        get => accessory switch
        {
            Accessory.fleeceVest => fleeceColor ?? "BDA9D9",
            Accessory.floralKnit => knitColor ?? "90BDDF",
            Accessory.colorblockJacket => colorblockColor ?? "B2B54D",
            Accessory.printedVest => printedVestColor ?? "B19FC9",
            Accessory.stripedCami => camiColor ?? "F5B3AC",
            Accessory.mintSweatshirt => sweatshirtColor ?? "D5E9C6",
            Accessory.anchorSweatshirt => anchorColor ?? "F6E8D4",
            _ => accessoryColor
        };
        set
        {
            if (accessory == Accessory.fleeceVest) fleeceColor = value;
            else if (accessory == Accessory.floralKnit) knitColor = value;
            else if (accessory == Accessory.colorblockJacket) colorblockColor = value;
            else if (accessory == Accessory.printedVest) printedVestColor = value;
            else if (accessory == Accessory.stripedCami) camiColor = value;
            else if (accessory == Accessory.mintSweatshirt) sweatshirtColor = value;
            else if (accessory == Accessory.anchorSweatshirt) anchorColor = value;
            else accessoryColor = value;
        }
    }
    public float chub = 1.07f, head = 0.96f, ears = 0.82f, tail = 0.87f, fluff = 2.9f;
    public string word = "MEOW!", emoji = "\U0001F438", imageFile = null;

    public static string[] AnimalLabels => Enum.GetNames(typeof(Animal)).Select(n => Lang.L("animal." + n)).ToArray();
    public static readonly Pattern[] Patterns = { Pattern.solid, Pattern.tabby, Pattern.tuxedo, Pattern.patches, Pattern.points, Pattern.spots, Pattern.lynx, Pattern.blueAby };
    public static string[] PatternLabels => Patterns.Select(n => Lang.L("pattern." + n)).ToArray();
    public static readonly Accessory[] Accessories = { Accessory.none, Accessory.collar, Accessory.bow, Accessory.santa, Accessory.jacket, Accessory.fleeceVest, Accessory.floralKnit, Accessory.colorblockJacket, Accessory.printedVest, Accessory.stripedCami, Accessory.mintSweatshirt, Accessory.anchorSweatshirt };
    public static string[] AccessoryLabels => Accessories.Select(n => Lang.L("wear." + n)).ToArray();
    public static string Word(Animal a) => new[] { "MEOW!", "YIP!", "SQUEAK!", "ROAR!", "WOOF!", "HEY!" }[(int)a];

    public static readonly Style[] Builtins = {
        new Style { id = "songsong" },
    };
    /// What people read. A style is saved with its English words, and words somebody typed are never translated.
    public string Title { get { var b = Builtins.FirstOrDefault(x => x.id == id); return b != null && b.name == name ? Lang.L("style." + id) : name; } }
    public string Says => Words.TryGetValue(word ?? "", out var k) ? Lang.L("word." + k) : word;
    static readonly Dictionary<string, string> Words = new Dictionary<string, string> { ["MEOW!"] = "meow", ["YIP!"] = "yip", ["SQUEAK!"] = "squeak", ["ROAR!"] = "roar", ["WOOF!"] = "woof", ["HEY!"] = "hey", ["RIBBIT!"] = "ribbit", ["ZAP!"] = "zap", ["FWOOSH!"] = "fwoosh", ["BRRR!"] = "brrr", ["BOOM!"] = "boom", ["POOF!"] = "poof", ["TA-DA!"] = "tada" };
    public bool IsBuiltin => Builtins.Any(b => b.id == id);
    public Style Copy() => (Style)MemberwiseClone();

    /// 蓝色阿比单独记住一组毛色，来回切换时保留两边的自定义配色。
    public void SelectPattern(Pattern next)
    {
        if ((pattern == Pattern.blueAby) != (next == Pattern.blueAby))
        {
            (fur, alternateFur) = (alternateFur ?? "A78161", fur);
            (fur2, alternateFur2) = (alternateFur2 ?? "4C525D", fur2);
        }
        pattern = next;
    }

    static readonly FieldInfo[] Fields = typeof(Style).GetFields(BindingFlags.Public | BindingFlags.Instance);
    /// Every setting in one string: used to compare styles and to name cached pictures.
    public string Key => string.Join("|", Fields.Select(f => Convert.ToString(f.GetValue(this), System.Globalization.CultureInfo.InvariantCulture)));

    public Dictionary<string, object> ToJson()
    {
        var d = new Dictionary<string, object>();
        foreach (var f in Fields)
        {
            var v = f.GetValue(this);
            if (v == null) continue;
            d[f.Name] = v is Pattern p ? (int)p : v is Enum ? v.ToString() : v;
        }
        return d;
    }
    public static Style FromJson(IDictionary<string, object> d)
    {
        var s = new Style();
        foreach (var f in Fields)
        {
            if (!d.TryGetValue(f.Name, out var v) || v == null) continue;
            if (f.FieldType.IsEnum) { var e = Enum.Parse(f.FieldType, Convert.ToString(v)); if (Enum.IsDefined(f.FieldType, e)) f.SetValue(s, e); }
            else if (f.FieldType == typeof(float)) { var x = Convert.ToSingle(v); if (!float.IsNaN(x) && !float.IsInfinity(x)) f.SetValue(s, x); }
            else f.SetValue(s, Convert.ChangeType(v, f.FieldType));
        }
        return s;
    }

    static readonly Random R = new Random();
    static double In(double a, double b) => a + (b - a) * R.NextDouble();
    static T Pick<T>(params T[] l) => l[R.Next(l.Length)];
    public static Style Surprise()
    {
        var s = new Style { name = Pick(Lang.L("surprise.names").Split(',', '，', '、').Select(x => x.Trim()).Where(x => x != "").DefaultIfEmpty("Biscuit").ToArray()), animal = Pick(Animal.cat, Animal.cat, Animal.cat, Animal.fox, Animal.bunny, Animal.bear, Animal.dog) };
        s.word = Word(s.animal);
        double h = In(0, 1); bool dark = R.Next(2) == 0;
        s.fur = Hsb(h, In(0.15, 0.7), dark ? In(0.1, 0.35) : In(0.75, 1));
        s.fur2 = Hsb(h + In(-0.08, 0.08), In(0.2, 0.7), dark ? In(0.6, 1) : In(0.3, 0.6));
        s.SelectPattern(Pick(Patterns));
        s.eye = Hsb(h + 0.5, 0.65, 0.95); s.pupil = "101010"; s.pupilSize = (float)In(0.6, 0.85);
        s.inner = Hsb(0.98, 0.3, 0.92); s.nose = R.Next(2) == 0; s.accent = s.eye;
        s.accessory = Pick(Accessories); s.accessoryColor = Hsb(h + 0.35, 0.75, 0.85);
        s.chub = (float)In(0.88, 1.22); s.head = (float)In(0.9, 1.15); s.ears = (float)In(0.8, 1.25); s.tail = (float)In(0.7, 1.2);
        s.fluff = s.animal == Animal.fox ? 2.4f : (float)In(0.9, 1.9);
        s.outline = "FAFAF7"; s.outlineWidth = 1; s.eyeSize = 1;
        return s;
    }
    static string Hsb(double h, double s, double b)
    {
        h = (h - Math.Floor(h)) * 6;
        double F(double n) { double k = (n + h) % 6; return b - b * s * Math.Max(0, Math.Min(Math.Min(k, 4 - k), 1)); }
        return Hex((int)Math.Round(F(5) * 255), (int)Math.Round(F(3) * 255), (int)Math.Round(F(1) * 255));
    }
    public static string Hex(int r, int g, int b) => $"{r:X2}{g:X2}{b:X2}";
    public static Color Rgb(string hex, double alpha = 1)
    {
        int.TryParse(hex, System.Globalization.NumberStyles.HexNumber, null, out var v);
        return Color.FromArgb((int)(Math.Max(0, Math.Min(1, alpha)) * 255), v >> 16 & 255, v >> 8 & 255, v & 255);
    }
    public static V4 Vec(string hex) { var c = Rgb(hex); return new V4(c.R / 255f, c.G / 255f, c.B / 255f, 1); }
}
