![Flydeck by YUV.AI](docs/images/hero.jpg)

# Flydeck

**The flight deck for your Mac.** By [YUV.AI](https://yuv.ai).

![iOS 17+](https://img.shields.io/badge/iOS_%26_iPadOS-17%2B-17BCCF?style=flat-square&labelColor=14141B)
![iPhone Duo](https://img.shields.io/badge/iPhone_Duo-every_pose-7A6BFF?style=flat-square&labelColor=14141B)
![SwiftUI](https://img.shields.io/badge/SwiftUI-native-4645AA?style=flat-square&labelColor=14141B)
![Tracking](https://img.shields.io/badge/tracking-none-17BCCF?style=flat-square&labelColor=14141B)
[![License](https://img.shields.io/badge/license-FSL--1.1--ALv2-7A6BFF?style=flat-square&labelColor=14141B)](LICENSE.md)

Your Mac's screen, trackpad and keyboard on your iPhone, iPad or iPhone Duo.
No account, no servers, no analytics, and **nothing to install on the Mac**: it uses the
Screen Sharing that macOS already has.

![Every pose](docs/images/poses.jpg)

| Trackpad | Shortcuts | Zoom | Keyboard only | Dictation |
|---|---|---|---|---|
| ![](docs/images/trackpad.jpg) | ![](docs/images/actions.jpg) | ![](docs/images/zoom.jpg) | ![](docs/images/controls.jpg) | ![](docs/images/compose.jpg) |

The Mac in these pictures is invented. The app screens are real.

## What it does

- **A real trackpad:** scrolling that coasts, dragging, right click, and Mac gestures with three and four fingers.
- **A Mac keyboard:** Command, Option, Control, arrows, and one key each for copy, paste, language and tabs.
- **Text in any language:** type, paste or dictate whole sentences.
- **Zoom that follows the pointer,** so small text stays readable.
- **Keyboard only:** hide the picture when you already see the Mac's screen.
- **Quick and careful:** connect with Siri, lock the app with Face ID, lock the Mac when you leave.

![Flydeck on iPad](docs/images/ipad.jpg)

## Start in two minutes

1. On the Mac: System Settings > General > Sharing > turn on **Screen Sharing**.
2. Open Flydeck on the same Wi-Fi. Your Mac appears by itself; tap **Add**.
3. Enter your Mac user name and password, then tap **Connect**.

The [full guide](docs/GUIDE.md) covers gestures, languages, the iPhone Duo and use away from home.

## Safety

Screen Sharing protects your sign-in, but the picture and the keys travel **without encryption**.
Use a Wi-Fi you trust, use a VPN such as [Tailscale](https://tailscale.com) away from home, and never
open port 5900 to the internet. See [PRIVACY.md](PRIVACY.md).

## Build it

Needs Xcode 27.1 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
open Flydeck.xcodeproj
```

Choose your team under Signing and press Run. [Tools/Screenshots](Tools/Screenshots) holds an invented
Mac to test against, and the scripts that take every picture here.

## What is next

See [ROADMAP.md](ROADMAP.md).

## License

[FSL-1.1-ALv2](LICENSE.md): the source is open to read, use, change and share, but not to sell as a
competing product. Each version becomes Apache 2.0 two years after its release. The name and the icon
are not part of the license. By sending a change you agree that Yuval Avidani (YUV.AI) may use and
relicense it, also in paid versions.

Uses [RoyalVNCKit](https://github.com/royalapplications/royalvnc) (MIT); all notices are in
[ThirdPartyNotices.txt](Flydeck/ThirdPartyNotices.txt). Not affiliated with Apple.
