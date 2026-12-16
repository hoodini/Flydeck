# Pictures

Every picture in this repository and in the App Store is the real app, connected to an invented Mac.

| File | What it does |
|---|---|
| `demo_mac.py` | A small Screen Sharing server on this computer that shows one still picture. Good for trying the app without a second Mac. |
| `demo.html` | The invented Mac desktop. |
| `capture.sh <simulator UDID> <prefix> [portrait\|landscape] [home]` | Runs the `Screenshots` scheme and saves the scenes to `raw` (not in git). |
| `compose.py [display ...]` | Writes `store/screenshots` at the exact sizes App Store Connect accepts. |
| `docs.sh` | Writes `docs/images`. |

Needs Xcode, XcodeGen, Google Chrome and Python with Pillow. Prefixes: `iphone-69`, `iphone-63`,
`ipad-13` (landscape), `duo-outer`, `duo-book`, `duo-laptop`. Fold the simulated iPhone Duo before capturing its poses.
