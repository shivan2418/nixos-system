#!/usr/bin/env bash
set -euo pipefail

KEEP=3  # number of most-recent generations to keep

echo "==> Current system generations:"
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system

echo ""
echo "==> Deleting all but the $KEEP most recent generations..."
sudo nix-env --delete-generations "+$KEEP" --profile /nix/var/nix/profiles/system

echo ""
echo "==> Running garbage collection..."
sudo nix-collect-garbage

echo ""
echo "==> Updating bootloader entries..."
sudo /run/current-system/bin/switch-to-configuration boot

echo ""
echo "==> Remaining generations:"
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
