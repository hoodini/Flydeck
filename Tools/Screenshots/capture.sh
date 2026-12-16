#!/bin/zsh
# capture.sh <simulator UDID> <file prefix> [portrait|landscape] [home]
# With "home" as the last word, only the home screen is photographed.
# Photographs every scene of the app on one simulator, into Tools/Screenshots/raw.
set -e
here=${0:A:h}; root=$here/../..; work=${WORK:-$root/build/screenshots}
mkdir -p $here/raw $work
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=$work/chrome \
  --hide-scrollbars --force-device-scale-factor=2 --window-size=1440,932 \
  --screenshot=$work/desktop.png "file://$here/demo.html" 2>/dev/null
python3 $here/demo_mac.py $work/desktop.png 5999 & mac=$!
trap "kill $mac" EXIT
xcrun simctl bootstatus $1 -b >/dev/null
xcrun simctl status_bar $1 override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
cd $root && xcodegen generate >/dev/null
TEST_RUNNER_SHOTS=$here/raw TEST_RUNNER_SHOT_ONLY=$4 TEST_RUNNER_SHOT_PREFIX=$2 TEST_RUNNER_SHOT_LANDSCAPE=$([[ $3 == landscape ]] && echo 1 || echo 0) \
  xcodebuild -scheme Screenshots -destination "id=$1" -derivedDataPath $work/dd test > $work/$2.log 2>&1 || true
grep -E "error:|\*\* TEST" $work/$2.log | sort -u | head
# The simulator notes how the device was held in a hidden tag. Turn the pixels and drop the tag,
# or browsers and App Store Connect may each show the picture differently.
python3 - $here/raw/$2-*.png <<'PY'
import sys
from PIL import Image, ImageOps
for path in sys.argv[1:]:
    upright = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    clean = Image.new("RGB", upright.size)
    clean.paste(upright)
    clean.save(path)
PY
