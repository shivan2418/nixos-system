#!/usr/bin/env bash
set -euo pipefail

echo "==> WirePlumber share dirs:"
find /run/current-system /nix/store -maxdepth 6 -name "wireplumber.conf" 2>/dev/null | head -5

echo ""
echo "==> Existing wireplumber.conf.d files (system):"
find /run/current-system /nix/store -maxdepth 8 -path "*/wireplumber/wireplumber.conf.d/*.conf" 2>/dev/null | head -20

echo ""
echo "==> Existing wireplumber.conf.d files (user):"
ls -la "$HOME/.config/wireplumber/wireplumber.conf.d/" 2>/dev/null || echo "(none)"

echo ""
echo "==> Node names for our sinks:"
wpctl inspect 65 2>/dev/null | grep -E "node.name|node.nick|object.path" || true
wpctl inspect 97 2>/dev/null | grep -E "node.name|node.nick|object.path" || true
