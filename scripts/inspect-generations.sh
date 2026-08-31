#!/usr/bin/env bash
set -euo pipefail

PROFILE=/nix/var/nix/profiles/system

echo "==> All generations:"
sudo nix-env --list-generations --profile "$PROFILE"
echo ""

echo "==> Key audio-related config per generation:"
for gen in $(sudo nix-env --list-generations --profile "$PROFILE" | awk '{print $1}'); do
    link="$PROFILE-${gen}-link"
    cfg="$link/etc/nixos"
    echo "--- Generation $gen ---"
    # Show the audio-relevant lines from the activated config if accessible
    if [ -f "$link/kernel-modules/lib/modules" ] 2>/dev/null; then
        echo "  (kernel modules present)"
    fi
    # Check which modules are listed for this generation
    sudo grep -hE "kernelModules|blacklist|extraModule|cs8409" \
        "$link/etc/static/nixos/configuration.nix" 2>/dev/null \
        || echo "  (config not readable from this generation link)"
    # Check if our .ko is in this generation's module tree
    if sudo find "$link" -name "snd-hda-codec-cs8409.ko" 2>/dev/null | grep -q .; then
        echo "  [has snd-hda-codec-cs8409.ko]"
    else
        echo "  [no snd-hda-codec-cs8409.ko]"
    fi
done
