# nixos-config — MacBook Pro 14,1 on NixOS 25.11

Everything needed to reproduce this NixOS install on a MacBook Pro 14,1 (Intel, CS8409 audio, Broadcom `wl` wifi). Two hardware quirks dominate: audio needs an out-of-tree kernel module, and wifi drops after suspend. Both are hard-won — read this before touching either.

## Layout

```
etc-nixos/                     copy → /etc/nixos/
  configuration.nix
  hardware-configuration.nix   machine-specific — regenerate on new HW
  snd-hda-cs8409-apple.nix     out-of-tree CS8409 module derivation
scripts/                       one-shot fixers, meant to live in ~/
  setup-audio.sh               idempotent: fetch, patch, rebuild, reboot prompt
  fix-audio-config.sh          remediation only
  fix-wifi-resume.sh           inject powerManagement.resumeCommands for wl
  hide-unused-hdmi.sh          write wireplumber conf (over-hides — see below)
  undo-hdmi-hide.sh
  diagnose-audio.sh            aplay/pactl/codec dump (nix-shell wrapped)
  check-wireplumber.sh
  find-wp-config.sh
  inspect-generations.sh       list boot generations
  cleanup-generations.sh
home-config/                   copy → ~/.config/
  wireplumber.conf.d/51-disable-unused-hdmi.conf   canonical (hides -7/-8 only)
```

## Fresh-install recipe

1. Boot the NixOS 25.11 installer, partition, `nixos-install` with a minimal `configuration.nix`.
2. Reboot into the installed system.
3. `sudo cp etc-nixos/configuration.nix etc-nixos/snd-hda-cs8409-apple.nix /etc/nixos/` (leave the *generated* `hardware-configuration.nix` — the one here is a reference, not a template).
4. `cp scripts/*.sh ~/ && chmod +x ~/*.sh`.
5. `sudo bash ~/setup-audio.sh` — this prefetches the egorenar sha256, wires up the module, rebuilds, and prompts to reboot. **Reboot when prompted.**
6. After reboot: `mkdir -p ~/.config/wireplumber/wireplumber.conf.d && cp home-config/wireplumber.conf.d/51-disable-unused-hdmi.conf ~/.config/wireplumber/wireplumber.conf.d/ && systemctl --user restart wireplumber`.
7. If wifi drops after first suspend: `bash ~/fix-wifi-resume.sh && sudo nixos-rebuild switch`.
8. Verify: `bash ~/diagnose-audio.sh` should show codec `Cirrus Logic CS8409/CS42L83`, subsystem `0x106b3300`, and `snd_hda_codec_cs8409` in `lsmod`.

## Audio — why this is annoying and what breaks

The in-tree `snd_hda_codec_cs8409` only supports Dell/HP variants. Apple MBP quirks (MBP131/141/143/152) do not exist upstream. `model=mbp143` in modprobe options is a red herring — the fixup is not compiled in.

The working fix is the **egorenar/snd_hda_macbookpro** fork built as an out-of-tree module. But egorenar's tree is incomplete: `patch_cs8409-tables.c` and several HDA headers must be extracted from the kernel source at build time, and the tables file must be patched. `snd-hda-cs8409-apple.nix` contains a Python block that does this.

### Load-bearing gotchas

- **Kernel is pinned to `pkgs.linuxPackages_6_1` (6.1.173).** Newer kernels break the egorenar sources. Do not casually bump.
- **egorenar sha256 pin**: `0q6q8p2qnz3w129s338h9l80yiyvkclw5g0a9y4cicpwispxq28g`. If the fork drifts, `setup-audio.sh` refetches with `nix-prefetch-url`.
- **Enum mismatch** — newer kernel `patch_cs8409-tables.c` references quirk IDs `CS8409_WARLOCK_MLK`, `CS8409_WARLOCK_MLK_DUAL_MIC`, `CS8409_ODIN` that egorenar's enum does NOT define. The Python patcher strips both the `SND_PCI_QUIRK` lines and their multi-line fixup array entries via brace-depth tracking. A naive regex is not enough.
- **Static/extern conflict** — egorenar's `.h` declares pincfg arrays `extern`, kernel `.c` declares them `static`. Patcher strips `static`.
- **Missing include** — prepends `#include <sound/cs42l42.h>` to the tables file.
- **Do NOT blacklist `snd_hda_codec_cs8409`.** The OOT `.ko` installs at the same path, so blacklisting kills our own module. Add it to `boot.kernelModules` instead.
- **Reboot required** after `nixos-rebuild switch` — `rmmod`/`modprobe` alone is unreliable once the codec is bound.
- **Compile flags** — `-DAPPLE_PINSENSE_FIXUP -DAPPLE_CODECS -DCONFIG_SND_HDA_RECONFIG=1`.
- **Kernel params** — `pcie_ports=compat pcie_aspm=off`.
- **HDMI dummy sinks**: after fix, `wpctl` shows `pro-output-3` (real DELL HDMI, keep), plus `pro-output-7` and `-8` (dummies, hide). The `hide-unused-hdmi.sh` script over-hides (includes -3). The canonical `51-disable-unused-hdmi.conf` in `home-config/` only hides -7 and -8 — trust the conf file over the script.
- **Default sink** — KDE/wireplumber sometimes picks a dummy HDMI as default after first activation. Reboot usually resolves it; otherwise `wpctl set-default <id>`.

## Wifi — Broadcom `wl` after suspend

Symptom: wifi shows connected in NetworkManager, no traffic flows, until the module is reloaded.

Fix (already in `configuration.nix`):

```nix
powerManagement.resumeCommands = ''
  ${pkgs.kmod}/bin/rmmod wl || true
  ${pkgs.kmod}/bin/modprobe wl
'';
networking.networkmanager.wifi.powersave = false;
boot.kernelModules = [ ... "wl" ];
```

`fix-wifi-resume.sh` is an idempotent Python patcher that installs this block. Do not try to replace `wl` with `brcmfmac` — this specific MacBook needs `wl`.

## Updating

```
sudo nix-channel --update
sudo nixos-rebuild switch --upgrade
```

Before bumping the kernel: expect to also update the egorenar sha256 in `snd-hda-cs8409-apple.nix` and possibly extend the enum patcher for new quirk IDs.
