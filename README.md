# 📸 Framewise

![iOS 17+](https://img.shields.io/badge/iOS-17%2B-black?logo=apple) ![Free](https://img.shields.io/badge/price-free-brightgreen) ![License: MIT](https://img.shields.io/github/license/OmDesai1221/framewise) ![Tests](https://github.com/OmDesai1221/framewise/actions/workflows/tests.yml/badge.svg) ![Release](https://img.shields.io/github/v/release/OmDesai1221/framewise?include_prereleases) ![Stars](https://img.shields.io/github/stars/OmDesai1221/framewise?style=social)

**Point your camera. Get told how to frame the shot.**

Framewise is an iPhone camera that coaches you while you compose. It watches the live view, finds your subject and gives you one clear instruction at a time: *Turn the phone clockwise. Point the camera left. Good framing. Hold this.*

It's free and works entirely on your iPhone. No account, no internet, no uploads.

![Framewise: a camera screen with one live framing instruction](docs/hero.png)

⭐ If Framewise helps you take a better photo, a star helps others find it.

> **Early version.** 0.1 covers the camera and live framing advice. Pose coaching, scene discovery, lighting, photo reports and editing are planned, not built. [STATUS.md](docs/STATUS.md) shows exactly what works and what has been tested.

## Why Framewise

- **One instruction at a time.** It picks the most important fix, waits until it's sure, and goes quiet if you ignore it.
- **It tells you why.** Each instruction comes with what it saw, and matters of taste are marked *Suggestion*.
- **What you see is what you save.** The preview shows the whole photo, with no hidden cropping.
- **Works sideways too.** Advice and overlays follow the way you hold the phone.
- **Private.** Frames are analysed in memory and discarded. There is no networking code in the app.

| It checks | It might say | Based on |
| --- | --- | --- |
| 📐 Level | Turn the phone clockwise | Motion sensors |
| ✂️ Cut-off subjects | Point further left | Detected position |
| 🙂 Headroom | Tilt the camera slightly down | Detected face and body |
| ↔️ Placement | Point the camera slightly right | Rule of thirds or centre |
| 🔍 Distance | Move closer | Subject size |
| 👀 Camera height | Lower the phone to eye level | Motion sensors |

![Examples of Framewise instructions](docs/coaching.png)

*The images are illustrations of the interface, not screenshots.*

## Install

Framewise isn't on the App Store. You build it with Xcode and a **free** Apple Account, on your own iPhone.

You need a Mac with Xcode 16 or newer (one that supports your iPhone's iOS version) and an iPhone on iOS 17 or later.

```bash
git clone https://github.com/OmDesai1221/framewise.git
cd framewise
open Framewise.xcodeproj
```

1. In Xcode, select the **Framewise** target, open **Signing & Capabilities** and choose your **Personal Team**.
2. Change the bundle identifier to something of your own, such as `com.yourname.framewise`.
3. Connect your iPhone, select it at the top and press **⌘R**.

The [step-by-step guide](docs/INSTALL.md) covers Developer Mode, installing over Wi-Fi and trusting the app.

**Good to know:** apps signed with a free account stop opening after 7 days. Press **⌘R** again to refresh. Your photos stay, as long as you don't delete the app.

## Use it

1. Open Framewise and allow the camera.
2. Point it at a person, a cat or dog, or an object.
3. Follow the instruction under the preview.
4. When it says **Good framing** and the shutter ring turns green, take the photo.

You can take a photo at any time, whatever the coach says. The **pause** button turns guidance off.

## How it works

Framewise uses Apple's built-in Vision models to find faces, people, cats, dogs and prominent objects, and the motion sensors to measure tilt. Plain, readable rules turn those measurements into advice. There is no chatbot and no hidden score, and it doesn't know what an object is.

It does **not** judge light, focus, blur, expressions or backgrounds yet.

[ARCHITECTURE.md](docs/ARCHITECTURE.md) explains the design, the limits and the plan.

## Contributing

Ideas, bug reports and photos of where the advice goes wrong are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
