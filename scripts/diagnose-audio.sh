#!/usr/bin/env nix-shell
#!nix-shell -i bash -p alsa-utils pulseaudio

set -euo pipefail

echo "==> ALSA cards and devices:"
aplay -l

echo ""
echo "==> PipeWire sinks:"
pactl list sinks short

echo ""
echo "==> Codec info:"
for f in /proc/asound/card*/codec#*; do
    echo "--- $f ---"
    grep -E "Codec|Vendor|Subsystem|Model|QUIRK" "$f" 2>/dev/null | head -20
done

echo ""
echo "==> Loaded audio modules:"
lsmod | grep -E "^snd|^cs8409" | awk '{print $1}'
