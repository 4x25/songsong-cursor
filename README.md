# Songsong Cursor

Your mouse pointer, replaced by Songsong, a little cat that runs after your mouse.

**[Download for Mac](https://github.com/4x25/songsong-cursor/releases/latest/download/Songsong-Cursor.zip)** · macOS 14 or later, Apple Silicon and Intel

**[Download for Windows](https://github.com/4x25/songsong-cursor/releases/latest/download/Songsong-Cursor-Windows.zip)** · Windows 10 or 11, new and a little less tested

## Install on a Mac

1. Download and open the zip, then drag **Songsong Cursor** to your Applications folder.
2. Open it. macOS blocks it the first time, because the app isn't registered with Apple (that needs a paid developer account).
3. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**. You only do this once.

## Install on Windows

1. Download the zip, right-click it and choose **Extract All**.
2. Open **Songsong Cursor.exe**. Windows shows a blue warning, because the app isn't signed (that needs a paid certificate). Click **More info > Run anyway**.

There is nothing else to install. The cat's icon sits next to the clock, and Control-Alt-Shift-C turns it on or off. To remove the app, quit it from that icon and delete the file.

## Turning it off

The app asks for no permissions and never goes online. On a Mac, to turn the cat off, press Control-Option-Command-C or use its menu bar icon. Quitting brings your normal arrow back.

## What it does

![Every reaction](docs/reactions.png)

Clicks, scrolling, purring and dizzy falls have soft sound effects, and each animal has its own voice. Turn them on or off in the app's icon menu, or set the volume in the **Cursor** tab.

It also has a ball of yarn you can throw around the screen (in the same menu).

## Toys

![Batting yarn, stalking a wind-up mouse, swatting a feather, hugging a plush fish](docs/toys.png)

After about 12 seconds without mouse or keyboard input, your cat starts to play. By default, **Random trio** picks one toy per round with equal odds. Songsong bats a ball of yarn, chases a black wand in circles, or pounces on a brown fur pom-pom tossed from behind.

In the **Cursor** tab, choose a single toy, turn play off, or select **Any toy** to include the wind-up mouse, feather, and plush fish in the draw.

## Songsong

![Songsong sitting, running and playing with yarn](docs/songsong.png)

Songsong comes with a **Lynx tabby** coat and a **Varsity jacket**. You can change the coat, face, shape and outfit in the **Style** tab. Your first edit makes a copy, so you can always go back to the original.

## Outfits

![Front and back views of Songsong in a varsity jacket, fleece vest, floral knit, colorblock jacket, purple print vest, striped cami, mint sweatshirt and ivory anchor sweatshirt](docs/outfits.png)

Each of the eight outfits keeps the colour you choose for it.

## Your language

![The language picker, where every language has its own meow](docs/languages.png)

English, 简体中文, Français, 日本語 and Español. The app follows your computer, and the speech bubble at the top of its window changes it.

Yours isn't there? Click the speech bubble, then **Create a language…**. You get a small text file to translate, and **Add a language…** puts it in the app right away. To share it with everyone, see [how to translate](Languages/README.md).

## Make your own

Change the colours, pattern, eyes, ears, tail and accessories, use any emoji or your own picture, or press **Surprise me**. The app's icons change to match.

The settings come in two designs, red yarn and golden cat parts. Switch between them at the top of the window.

![The settings in both designs](docs/make-your-own.png)

## Build it yourself

`./build.sh` builds the app, zips it and installs it in `~/Applications`. It needs Xcode's command line tools and nothing else.

| File | What's in it |
|---|---|
| `Pose.swift` | The moves |
| `Rig.swift` | The bones |
| `Renderer.swift` | The GPU drawing |
| `Follower.swift` | Reactions to the mouse |
| `Style.swift` | Songsong, the built-in character |
| `Powers.swift` | The optional powers |
| `Toys.swift` | The toys, and how they are played with |
| `Play.swift` | The two designs of the settings, and the Mac menu |
| `Lang.swift` | Languages, with one file each in `Languages/` |

The Windows version is in `windows/` (C#, no extra packages). `dotnet build windows` makes it on a Windows PC, and GitHub builds and tests every change.

On a Mac, your own styles are saved in `~/Library/Application Support/Songsong Cursor/styles.json`. `SONGSONG_CURSOR_DIR=$(mktemp -d) "build/Songsong Cursor.app/Contents/MacOS/SongsongCursor" --logictest` runs the checks without moving your pointer. `promo/` draws the video and pictures, and `promo/sound.py` makes every sound and the music.

## Releases

Push a new tag to GitHub to build and test both apps. Once both pass, GitHub Actions publishes `Songsong-Cursor.zip` (macOS) and `Songsong-Cursor-Windows.zip` to the tag's release. If the release already exists, the workflow updates the two downloads and keeps the release notes. Matching drafts go public after both uploads succeed.

---

Inspired by the "Cat cursor" concept by [bitan paul (@bitan_builds)](https://x.com/bitan_builds/status/2136065279038029899). All code and drawings here were made from scratch.
