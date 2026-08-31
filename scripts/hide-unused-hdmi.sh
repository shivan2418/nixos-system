#!/usr/bin/env bash
set -euo pipefail

WPDIR="$HOME/.config/wireplumber/wireplumber.conf.d"
CONF="$WPDIR/51-disable-unused-hdmi.conf"

mkdir -p "$WPDIR"

cat > "$CONF" << 'EOF'
monitor.alsa.rules = [
  {
    matches = [
      { node.name = "alsa_output.pci-0000_00_1f.3.pro-output-3" }
    ]
    actions = {
      update-props = {
        node.disabled = true
      }
    }
  }
  {
    matches = [
      { node.name = "alsa_output.pci-0000_00_1f.3.pro-output-7" }
    ]
    actions = {
      update-props = {
        node.disabled = true
      }
    }
  }
  {
    matches = [
      { node.name = "alsa_output.pci-0000_00_1f.3.pro-output-8" }
    ]
    actions = {
      update-props = {
        node.disabled = true
      }
    }
  }
]
EOF

echo "==> Config written, restarting WirePlumber..."
systemctl --user restart wireplumber

echo "==> Waiting for WirePlumber to come back up..."
sleep 4

echo "==> Checking sinks..."
SINKS=$(wpctl status 2>/dev/null | grep -c "Built-in Audio" || true)

if [[ "$SINKS" -ge 1 ]]; then
    echo "==> OK — $SINKS sink(s) visible."
    wpctl status | grep -A 10 "Sinks:"
else
    echo "==> ROLLBACK — no sinks found, removing config and restoring..."
    rm -f "$CONF"
    systemctl --user restart wireplumber
    sleep 3
    echo "==> Rolled back. Audio restored."
fi
