#!/usr/bin/env bash
set -euo pipefail

export HOME=/root
export XDG_CONFIG_HOME=/root/.config
export ARTIFACT_DIR=/frames

mkdir -p "$XDG_CONFIG_HOME" /frames /usr/share/backgrounds/novae

cp -a /src/packages/novae-branding/payload/usr/. /usr/
cp -a /src/packages/novae-branding/payload/etc/skel/.config/. "$XDG_CONFIG_HOME/"

if [[ -d /usr/share/novae/plasma-defaults ]]; then
    cp -a /usr/share/novae/plasma-defaults/. "$XDG_CONFIG_HOME/"
fi

/usr/lib/novae/theme-config.py "$XDG_CONFIG_HOME" plasma dark

ffmpeg -loglevel error -y \
    -i /src/branding/wallpapers/novae-wallpaper-dark.webp \
    -frames:v 1 /usr/share/backgrounds/novae/novae-wallpaper.png

DEMO=/app/tests/e2e/demo-plasma-novae.sh
cp /app/tests/e2e/demo-plasma.sh "$DEMO"

python3 - "$DEMO" <<'PY'
from pathlib import Path
import sys

p = Path(sys.argv[1])
s = p.read_text()
needle = '    plasmashell >"$XDG_RUNTIME_DIR/plasmashell.log" 2>&1 &'
addition = needle + '''
    for _ in $(seq 1 60); do
      plasma-apply-wallpaperimage /usr/share/backgrounds/novae/novae-wallpaper.png >/dev/null 2>&1 && break
      sleep 1
    done'''
if s.count(needle) != 1:
    raise SystemExit("Unexpected upstream Plasma startup; refusing patch")
s = s.replace(needle, addition, 1)

# Remove video recording and its validation entirely.
s = s.replace(
    'command -v ffprobe       >/dev/null || { echo "SKIP: ffprobe not installed";       exit 0; }\n',
    ''
)

start = s.index("# --- Record ~6s whole-desktop FFV1 clip")
end = s.index("# --- Final assertion: non-blank Plasma screenshot", start)
s = s[:start] + s[end:]

p.write_text(s)
PY

bash "$DEMO"

cp /frames/plasma.png /frames/desktop.png
if [[ -s /frames/plasma-app.png ]]; then
    cp /frames/plasma-app.png /frames/files.png
fi
