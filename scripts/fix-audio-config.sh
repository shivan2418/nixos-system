#!/usr/bin/env bash
set -euo pipefail

sudo python3 - /etc/nixos/configuration.nix << 'PYEOF'
import sys, re
path = sys.argv[1]
with open(path) as f:
    c = f.read()

original = c

# Remove blacklist (it blocks our replacement module from auto-loading)
c = re.sub(r'\n[ \t]*boot\.blacklistedKernelModules\s*=\s*\[[^\]]*\];', '', c)

# Add snd_hda_codec_cs8409 to kernelModules if not already there
has_in_km = bool(re.search(r'boot\.kernelModules\s*=\s*\[[^\]]*snd_hda_codec_cs8409', c))
if not has_in_km:
    if 'boot.kernelModules' in c:
        c = re.sub(r'(boot\.kernelModules\s*=\s*\[)', r'\1 "snd_hda_codec_cs8409"', c, count=1)
        print("Added snd_hda_codec_cs8409 to boot.kernelModules")
    else:
        c = re.sub(r'\n}(\s*)$', '\n  boot.kernelModules = [ "snd_hda_codec_cs8409" ];\n}\1', c)
        print("Created boot.kernelModules with snd_hda_codec_cs8409")
else:
    print("snd_hda_codec_cs8409 already in kernelModules")

if c != original:
    with open(path, 'w') as f:
        f.write(c)
    print("configuration.nix updated")
PYEOF

echo ""
echo "==> Running nixos-rebuild switch..."
sudo nixos-rebuild switch

echo ""
read -rp "Reboot now? [y/N] " REBOOT
if [[ "${REBOOT,,}" == "y" ]]; then
  sudo reboot
fi
