"""Puts the raw pictures behind a headline, at the exact sizes App Store Connect accepts.

    python3 compose.py        writes store/screenshots/<language>/<display>/01.jpg ...
"""
import subprocess, sys, tempfile
from pathlib import Path
from urllib.parse import urlencode
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "store" / "screenshots"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

TITLES = {
    "session":  ("Your Mac, *in your hand*", "המק שלך, *בכף היד*"),
    "trackpad": ("A real *trackpad*", "משטח מגע *אמיתי*"),
    "zoom":     ("Zoom that *follows* you", "זום *שעוקב* אחריך"),
    "actions":  ("Every shortcut, *one touch*", "כל קיצור *בנגיעה*"),
    "controls": ("Or just the *keyboard*", "או רק *המקלדת*"),
    "compose":  ("Write it. *Say it.* Send it.", "כותבים, *מכתיבים*, שולחים"),
    "home":     ("Finds your Macs *by itself*", "מוצא את המקים *לבד*"),
    "laptop":   ("Fold it. *It's a laptop.*", "מקפלים. *יש לפטופ.*"),
    "book":     ("Open it *like a book*", "פותחים *כמו ספר*"),
}
PHONE = ["session", "trackpad", "actions", "zoom", "controls", "compose", "home"]
# display: (width, height, top of the device, corner radius, [(raw picture, title)])
SETS = {
    "iphone-6.9": (1320, 2868, .175, .125, [("iphone-69-" + s, s) for s in PHONE]),
    "iphone-6.3": (1206, 2622, .175, .125, [("iphone-63-" + s, s) for s in PHONE]),
    "ipad-13": (2752, 2064, .18, .03, [("ipad-13-" + s, s) for s in PHONE]),
    "iphone-duo-outer": (1398, 2034, .19, .09, [("duo-outer-" + s, s) for s in PHONE]),
    "iphone-duo-inner": (2007, 2853, .17, .05, [("duo-laptop-session", "laptop"), ("duo-laptop-trackpad", "trackpad"),
                                               ("duo-laptop-zoom", "zoom"), ("duo-laptop-controls", "controls"),
                                               ("duo-laptop-home", "home")]),
    "iphone-duo-inner-landscape": (2853, 2007, .18, .05, [("duo-book-session", "book"), ("duo-book-trackpad", "trackpad"),
                                                         ("duo-book-home", "home")]),
}


def render(url, size, path):
    with tempfile.TemporaryDirectory() as profile:
        subprocess.run([CHROME, "--headless=new", f"--user-data-dir={profile}", "--hide-scrollbars",
                        "--allow-file-access-from-files", "--virtual-time-budget=8000",
                        f"--window-size={size[0]},{size[1]}", f"--screenshot={profile}/shot.png", url],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        picture = Image.open(f"{profile}/shot.png").convert("RGB")  # Apple refuses an alpha channel
    assert picture.size == size, (path, picture.size)
    picture.save(path, quality=93, subsampling=0, optimize=True)


only = sys.argv[1:]
for display, (width, height, top, radius, shots) in SETS.items():
    if only and display not in only:
        continue
    for index, language in enumerate(["en-US", "he"]):
        folder = OUT / language / display
        folder.mkdir(parents=True, exist_ok=True)
        for number, (raw, title) in enumerate(shots, 1):
            w, h = Image.open(HERE / "raw" / f"{raw}.png").size
            query = urlencode({"shot": raw, "title": TITLES[title][index], "lang": language,
                               "ratio": w / h, "top": top, "radius": radius})
            render(f"{(HERE / 'frame.html').as_uri()}?{query}", (width, height), folder / f"{number:02d}.jpg")
        print(language, display, len(shots), flush=True)
