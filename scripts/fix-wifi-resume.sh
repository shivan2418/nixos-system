#!/usr/bin/env bash
set -euo pipefail

sudo python3 - /etc/nixos/configuration.nix << 'PYEOF'
import sys

path = sys.argv[1]
with open(path) as f:
    c = f.read()

if 'powerManagement' in c:
    print("powerManagement already present, skipping")
    sys.exit(0)

snippet = """
  powerManagement.resumeCommands = ''
    ${pkgs.kmod}/bin/rmmod wl || true
    ${pkgs.kmod}/bin/modprobe wl
  '';
"""

last = c.rfind('\n}')
c = c[:last] + snippet + c[last:]

with open(path, 'w') as f:
    f.write(c)
print("Added powerManagement.resumeCommands")
PYEOF

echo ""
echo "==> Running nixos-rebuild switch..."
sudo nixos-rebuild switch

echo ""
echo "==> Done. WiFi will now reload automatically after sleep."
