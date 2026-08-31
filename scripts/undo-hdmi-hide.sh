#!/usr/bin/env bash
set -euo pipefail

rm -f "$HOME/.config/wireplumber/wireplumber.conf.d/51-disable-unused-hdmi.conf"
echo "==> Config removed"

systemctl --user restart wireplumber
echo "==> WirePlumber restarted — audio should be back"
