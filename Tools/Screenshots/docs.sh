#!/bin/zsh
# Renders the pictures of the README and the guide into docs/images.
set -e
here=${0:A:h}; out=$here/../../docs/images; profile=$(mktemp -d)
render() {
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=$profile --hide-scrollbars \
    --allow-file-access-from-files --virtual-time-budget=8000 --force-device-scale-factor=2 --window-size=$2 \
    --screenshot=$profile/$1.png "file://$here/$1.html" 2>/dev/null
  sips -s format jpeg -s formatOptions 88 $profile/$1.png --out $out/$1.jpg >/dev/null
}
render hero 1280,640
render poses 1280,560
for scene in session trackpad actions zoom controls compose home; do
  sips -Z 1100 -s format jpeg -s formatOptions 86 $here/raw/iphone-63-$scene.png --out $out/$scene.jpg >/dev/null
done
sips -Z 1500 -s format jpeg -s formatOptions 86 $here/raw/ipad-13-session.png --out $out/ipad.jpg >/dev/null
