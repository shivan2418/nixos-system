{ lib, stdenv, fetchFromGitHub, kernel, python3 }:
stdenv.mkDerivation {
  name = "snd-hda-codec-cs8409-apple-${kernel.version}";
  version = kernel.version;
  src = fetchFromGitHub {
    owner = "egorenar";
    repo = "snd_hda_macbookpro";
    rev = "master";
    sha256 = "0q6q8p2qnz3w129s338h9l80yiyvkclw5g0a9y4cicpwispxq28g";
  };
  hardeningDisable = [ "pic" "format" ];
  nativeBuildInputs = kernel.moduleBuildDependencies ++ [ python3 ];
  buildPhase = ''
    python3 << 'PYEOF'
import tarfile, os, re

src = "${kernel.src}"
prefix = "linux-${kernel.version}/sound/pci/hda/"
dest = os.path.abspath("patch_cirrus")

# Extract all non-patch_* headers + the tables .c file from kernel source.
# Do NOT overwrite patch_*.h files already provided by egorenar.
extracted = {}
with tarfile.open(src, "r:xz") as tf:
    for m in tf.getmembers():
        if m.name.startswith(prefix) and not m.isdir():
            fname = os.path.basename(m.name)
            want = (fname.endswith(".h") and not fname.startswith("patch_"))                    or fname == "patch_cs8409-tables.c"
            if want:
                fsrc = tf.extractfile(m)
                if fsrc:
                    data = fsrc.read()
                    extracted[fname] = data
                    with open(os.path.join(dest, fname), "wb") as fdst:
                        fdst.write(data)
                    print("extracted", fname)

# Patch the tables file:
# 1. Remove 'static' linkage from arrays that egorenar's .h declares extern.
# 2. Remove quirk entries that reference enum values undefined in egorenar's enum.
tbl = extracted.get("patch_cs8409-tables.c", b"").decode()
if tbl:
    # Add missing cs42l42 include (register defs not pulled in by egorenar's patch_cs8409.h)
    tbl = '#include <sound/cs42l42.h>\n' + tbl
    # Fix static/extern conflict for pincfg arrays
    tbl = re.sub(r'\bstatic\s+(const\s+struct\s+hda_pintbl\s+(?:cs8409_cs42l42|dolphin)_pincfgs\b)',
                 r'\1', tbl)
    # Drop SND_PCI_QUIRK lines that reference quirk IDs not in egorenar enum.
    # Egorenar defines: MBP131, MBP141, MBP143, MBP152, DOLPHIN, WARLOCK, BULLSEYE.
    # Newer kernels added WARLOCK_MLK, ODIN, etc. — strip those lines.
    tbl = re.sub(r'[^\n]*SND_PCI_QUIRK[^\n]*CS8409_(?!MBP|DOLPHIN|WARLOCK\b|BULLSEYE)[^\n]*\n', "", tbl)
    # Drop fixup table entries for the same unknown IDs using brace-depth tracking.
    unknown_ids = {'CS8409_WARLOCK_MLK', 'CS8409_WARLOCK_MLK_DUAL_MIC', 'CS8409_ODIN'}
    lines = tbl.split('\n')
    result = []
    skip_depth = 0
    for line in lines:
        if skip_depth > 0:
            skip_depth += line.count('{') - line.count('}')
            if skip_depth <= 0:
                skip_depth = 0
            continue
        if any(uid in line for uid in unknown_ids):
            skip_depth = line.count('{') - line.count('}')
            if skip_depth < 0:
                skip_depth = 0
            continue
        result.append(line)
    tbl = '\n'.join(result)
    with open(os.path.join(dest, "patch_cs8409-tables.c"), "w") as f:
        f.write(tbl)
    print("patched patch_cs8409-tables.c")
PYEOF
    cd patch_cirrus
    cat > Kbuild << 'KEOF'
snd-hda-codec-cs8409-objs := patch_cs8409.o patch_cs8409-tables.o
obj-m := snd-hda-codec-cs8409.o
KEOF
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      CFLAGS_MODULE="-DAPPLE_PINSENSE_FIXUP -DAPPLE_CODECS -DCONFIG_SND_HDA_RECONFIG=1 -Wno-unused-variable -Wno-unused-function" \
      M=$(pwd) modules
  '';
  installPhase = ''
    install -D snd-hda-codec-cs8409.ko \
      "$out/lib/modules/${kernel.modDirVersion}/kernel/sound/pci/hda/snd-hda-codec-cs8409.ko"
  '';
  meta = with lib; {
    description = "CS8409 HDA codec with Apple MacBook Pro support";
    license = licenses.gpl2Only;
  };
}
