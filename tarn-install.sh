#!/usr/bin/env bash

# ============================================================================
#  Usage:   /usr/local/tmp/tarn-install.sh
#  (Re-runnable as downloads are cached in /usr/local/tmp/tarn-dl and reused)
#  Politeness: runs at nice 19 + idle I/O because Chromebooks are a pain.
#             Set TARN_NICE=0 to disable.
# ============================================================================

set -u

PREFIX=/usr/local/tmp/tarn
STAGE=/usr/local/tmp/tarn-dl
MIRROR=https://deb.debian.org/debian

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" && pwd -P)"
SRC_DIR="${TARN_SRC_DIR:-$SCRIPT_DIR}"
bootstrap_repo_assets() {
  [ -f "$SRC_DIR/tarnd.py" ] && [ -d "$SRC_DIR/helpers" ] && return 0
  local url="${TARN_REPO_URL:-https://github.com/Quavon-dev/tarn-chromeos/archive/refs/heads/main.tar.gz}"
  echo "Repo assets not found next to installer; fetching $url"
  mkdir -p "$STAGE"
  local boot="$STAGE/repo-src"
  rm -rf "$boot" && mkdir -p "$boot"
  curl -fL --retry 3 -A "tarn-installer/1.0" "$url" -o "$STAGE/tarn-chromeos-src.tar.gz"
  tar -xzf "$STAGE/tarn-chromeos-src.tar.gz" -C "$boot" --strip-components=1
  SRC_DIR="$boot"
}

if [ "${TARN_NICE:-1}" = "1" ] && [ "$(id -u)" != "0" ]; then
  if [ -z "${TARN_RENICE_DONE:-}" ]; then
    export TARN_RENICE_DONE=1
    if command -v ionice >/dev/null 2>&1; then
      exec nice -n 19 ionice -c 3 "$0" "$@"
    fi
    exec nice -n 19 "$0" "$@"
  fi
fi

echo "=============================================="
echo " Tarn for ChromeOS"
echo "=============================================="

for bin in curl zstd python3 dbus-daemon xz; do
  command -v "$bin" >/dev/null || { echo "FATAL: $bin not found"; exit 1; }
done
[ -S /run/chrome/wayland-0 ] || echo "NOTE: wayland-0 not present yet - continuing"

# stop old instances
pkill -TERM -f "/usr/local/tmp/t6/webkitgtk-6.0/" 2>/dev/null
pkill -TERM -f "/usr/local/tmp/tarn/tarn" 2>/dev/null
pkill -TERM -f "tarn/tarnd.py" 2>/dev/null
sleep 2
pkill -KILL -f "/usr/local/tmp/t6/webkitgtk-6.0/" 2>/dev/null
pkill -KILL -f "/usr/local/tmp/tarn/tarn" 2>/dev/null
pkill -KILL -f "tarn/tarnd.py" 2>/dev/null

echo "Wiping $PREFIX ..."
rm -rf "$PREFIX"
mkdir -p "$PREFIX" "$STAGE" \
         "$PREFIX/lib/gio/modules" \
         "$PREFIX/libexec/webkitgtk-6.0/injected-bundle" \
         "$PREFIX/share/icons/hicolor/scalable/apps" \
         "$PREFIX/share/applications" \
         "$PREFIX/pwa" \
         /usr/local/tmp/fontconfig-etc /usr/local/tmp/fontconfig-cache \
         /usr/local/tmp/dbus

bootstrap_repo_assets

PY="$PREFIX/.py"; mkdir -p "$PY"

for f in pkgindex.py contents.py extractdeb.py sonamelinks.py; do
  cp -f "$SRC_DIR/helpers/$f" "$PY/$f"
done

get_deb () {  # get_deb <url>
  url="$1"
  [ -z "$url" ] && return 0
  name=$(basename "$url")
  echo "--- $name"
  python3 "$PY/extractdeb.py" "$PREFIX" "$url" "$STAGE/$name" 2>&1 \
    | grep -E "^\s+(\+|!!)" | tail -2 || true
  sleep 0.15
}

echo ""
echo "== Resolving Debian sid package set =="
SEED="libgtk-4-1 libglib2.0-0t64 libwebkitgtk-6.0-4 libjavascriptcoregtk-6.0-1
libvulkan1 mesa-vulkan-drivers glib-networking libgnutls30t64 libnettle8t64
libhogweed6t64 libgmp10 libtasn1-6 libp11-kit0 libunistring5 libidn2-0
libicu78 libstdc++6 libgcc-s1 libcairo2 libpng16-16t64 libxml2-16 libjxl0.13
libhwy1t64 libavif16 libyuv0 libdav1d7 libgav1-2 librav1e0.8 libsvtav1enc4
libabsl20260817 libmanette-0.2-0 libhidapi-hidraw0 libusb-1.0-0 libllvm22
libz3-4 libxshmfence1 libdisplay-info3 libxcb1 libxcb-dri2-0 libdrm-intel1 libxcb-dri3-0 libxcb-present0 libxcb-xfixes0 libxcb-render0
libxcb-shm0 libxcb-sync1 libxcb-xkb1 libxcb-randr0 libxcb-shape0
libxcb-glx0 libxkbcommon-x11-0 libxcb-cursor0 libpango-1.0-0
libpangocairo-1.0-0 libpangoft2-1.0-0 libharfbuzz0b libharfbuzz-subset0
libgdk-pixbuf-2.0-0 libgraphene-1.0-0 libwayland-client0 libwayland-cursor0
libsoup-3.0-0 libgstreamer-1.0-0 libgstreamer-plugins-base-1.0-0 libepoxy0
libatspi2.0-0t64 libfontconfig1 libfreetype6 libwebp7 libwebpdemux2 libwebpmux3 libxslt1.1 libhyphen0
libenchant-2-2 libsecret-1-0 libcolord2 libcloudproviders0 libseccomp2
libsystemd0 libthai0 libdatrie1 libthai-data libaom3 libatomic1
libX11-6 libxau6 libxcursor1 libxdamage1 libxdmcp6 libxext6 libxfixes3
libxi6 libxinerama1 libxrandr2 libxrender1 libx11-xcb1 libxcb-render0
libxcb-shm0 libgl1 libglx0 libglycin-2-0"
URLS=$(python3 "$PY/pkgindex.py" $SEED 2>/dev/null)
echo "$URLS" | grep "^$MIRROR" > "$STAGE/urls.txt" || true
echo "$(wc -l < "$STAGE/urls.txt") seed packages resolved"

echo "== Downloading + extracting (streamed, cached) =="
while read -r url; do get_deb "$url"; done < "$STAGE/urls.txt"
python3 "$PY/sonamelinks.py" "$PREFIX"

WKURL=$(grep -m1 "libwebkitgtk-6.0-4_" "$STAGE/urls.txt" || true)
if [ -n "$WKURL" ]; then
  echo "--- WebKit child processes"
  (cd "$PREFIX/libexec/webkitgtk-6.0" && \
   python3 "$PY/extractdeb.py" EXEC "$WKURL" "$STAGE/$(basename "$WKURL")" 2>&1 \
     | grep -E "^\s+(\+|!!)" | tail -4 || true)
fi

# Tarn nightly
echo ""
echo "== Fetching Tarn nightly =="
ASSET=$(curl -sL "https://api.github.com/repos/Quavon-dev/tarn-browser/releases/tags/nightly" \
        | grep -oE '"name": "tarn-[0-9.]+-1-x86_64\.pkg\.tar\.zst"' | head -1 | cut -d'"' -f4)
[ -n "$ASSET" ] || { echo "FATAL: no nightly asset found"; exit 1; }
echo "package: $ASSET"
curl -sL -o "$STAGE/tarn.pkg.tar.zst" \
  "https://github.com/Quavon-dev/tarn-browser/releases/download/nightly/$ASSET"
rm -rf "$STAGE/tarn-nightly" && mkdir -p "$STAGE/tarn-nightly"
(cd "$STAGE/tarn-nightly" && zstd -dc ../tarn.pkg.tar.zst | tar -x)
cp "$STAGE/tarn-nightly/usr/bin/tarn" "$PREFIX/tarn"
cp "$STAGE/tarn-nightly/usr/bin/tarn-cli-bridge" "$PREFIX/tarn-cli-bridge" 2>/dev/null || true
chmod +x "$PREFIX/tarn" "$PREFIX/tarn-cli-bridge"
cp "$STAGE/tarn-nightly/usr/share/icons/hicolor/scalable/apps/"*.svg \
   "$PREFIX/share/icons/hicolor/scalable/apps/" 2>/dev/null || true
if [ ! -f "$PREFIX/pwa/icon-256.png" ]; then
  cp -f "$SRC_DIR/pwa/icon-256.png" "$PREFIX/pwa/icon-256.png" 2>/dev/null \
    || curl -sL -o "$PREFIX/pwa/icon-256.png" "https://raw.githubusercontent.com/Quavon-dev/tarn-browser/main/docs/media/icon.png" 2>/dev/null \
    || true
fi

# iterative dependency resolution (ldd loop)
echo ""
echo "== Resolving transitive dependencies =="
LDDENV="LD_LIBRARY_PATH=$PREFIX:/usr/lib64:/usr/lib:/usr/lib/x86_64-linux-gnu:/lib64:/lib"
probe () {  # probe <file>
  env $LDDENV LD_TRACE_LOADED_OBJECTS=1 "$1" 2>/dev/null \
    | grep "not found" | awk '{print $1}'
}
for round in 1 2 3 4 5 6 7 8; do
  MISSING=$(
    cd "$PREFIX" || exit 0
    for f in *.so* tarn tarn-cli-bridge libexec/webkitgtk-6.0/WebKit* \
             libexec/webkitgtk-6.0/injected-bundle/*.so lib/gio/modules/*.so; do
      [ -f "$f" ] || continue
      probe "./$f"
    done | sort -u)
  REALMISS=""
  for s in $MISSING; do
    env $LDDENV python3 -c "import ctypes; ctypes.CDLL('$s')" 2>/dev/null \
      || REALMISS="$REALMISS $s"
  done
  [ -z "${REALMISS// }" ] && { echo "round $round: all dependencies satisfied"; break; }
  echo "round $round: missing:${REALMISS}"
  MAP=$(python3 "$PY/contents.py" $REALMISS 2>/dev/null || true)
  NEWURLS=""
  for s in $REALMISS; do
    pkg=$(echo "$MAP" | awk -v s="$s" '$1==s {print $2}')
    if [ -z "$pkg" ]; then
      echo "  !! no package provides $s (skipping)"
      continue
    fi
    u=$(python3 "$PY/pkgindex.py" "$pkg" 2>/dev/null | head -1)
    [ -n "$u" ] && NEWURLS="$NEWURLS$u
"
  done
  [ -z "$NEWURLS" ] && { echo "no more resolvable packages"; break; }
  printf "%s" "$NEWURLS" | while IFS= read -r u; do get_deb "$u"; done
  python3 "$PY/sonamelinks.py" "$PREFIX"
done

# WebKit exec-path binary patch
patch_webkit () {
  mkdir -p /usr/local/tmp/t6
  ln -sfn "$PREFIX/libexec/webkitgtk-6.0" /usr/local/tmp/t6/webkitgtk-6.0
  python3 << 'PYEOF'
import os, glob
os.chdir('/usr/local/tmp/tarn')
OLD = b'/usr/lib/x86_64-linux-gnu/webkitgtk-6.0\x00'
NEW = b'/usr/local/tmp/t6/webkitgtk-6.0\x00'
assert len(NEW) <= len(OLD), "patched path longer than original!"
targets = set(glob.glob('libwebkitgtk-6.0.so.4.*'))
for extra in ['libexec/webkitgtk-6.0/WebKitWebProcess',
              'libexec/webkitgtk-6.0/WebKitNetworkProcess',
              'libexec/webkitgtk-6.0/WebKitGPUProcess',
              'libexec/webkitgtk-6.0/MiniBrowser',
              'libexec/webkitgtk-6.0/libwebkitgtkinjectedbundle.so']:
    if os.path.exists(extra):
        targets.add(extra)
for f in sorted(t for t in targets if t and os.path.isfile(t) and not os.path.islink(t)):
    with open(f, 'rb') as fh:
        d = fh.read()
    if OLD not in d:
        continue
    while True:
        i = d.find(OLD)
        if i < 0: break
        d = d[:i] + NEW + b'\x00' * (len(OLD) - len(NEW)) + d[i + len(OLD):]
    with open(f, 'wb') as fh:
        fh.write(d)
    ok = OLD not in d and NEW in d
    print(f'  patched {f}: {"verified" if ok else "VERIFY FAILED"}')
PYEOF
}
echo ""
echo "== Patching WebKit hardcoded paths =="
patch_webkit

# Vulkan ICD (Debian ANV -> real Intel GPU)
echo ""
echo "== Vulkan ICD =="
python3 << 'PYEOF'
import json, os, shutil, sys
prefix = '/usr/local/tmp/tarn'
intel = [f for f in os.listdir(prefix) if f.startswith('libvulkan_intel.so') and not f.endswith('_debian.so')]
if not intel:
    print('  WARNING: Debian libvulkan_intel.so missing (mesa-vulkan-drivers not extracted?)')
    sys.exit(0)
src = os.path.join(prefix, intel[0])
dst = prefix + '/libvulkan_intel_debian.so'
if os.path.islink(src):
    real = os.path.realpath(src)
    shutil.copyfile(real, dst)
else:
    shutil.copyfile(src, dst)   # copy, not rename - keep the original for re-runs
# api_version: read from the ICD json the mesa deb shipped, if present
api = "1.4.363"
for cand in ('usr/share/vulkan/icd.d/intel_icd.json',
             'usr/share/vulkan/icd.d/intel_icd.x86_64.json'):
    p = os.path.join(prefix, cand)
    if os.path.exists(p):
        try:
            api = json.load(open(p))["ICD"].get("api_version", api)
        except Exception:
            pass
with open(prefix + '/intel_debian_icd.json', 'w') as f:
    json.dump({"file_format_version": "1.0.1",
               "ICD": {"library_path": dst, "api_version": api}}, f, indent=2)
print(f'  intel_debian_icd.json ready (api {api})')
PYEOF


# Intel Vulkan ICD (Debian ANV)
# ChromeOS Intel ICD lacks VK_KHR_wayland_surface; Debian ANV works on /dev/dri/renderD128.
ICD="$PREFIX/intel_debian_icd.json"
if [ -f "$PREFIX/libvulkan_intel_debian.so" ]; then
  if [ -f "$SRC_DIR/intel_debian_icd.json" ]; then
    cp -f "$SRC_DIR/intel_debian_icd.json" "$ICD"
  else
    cat > "$ICD" <<JSON
{
  "file_format_version": "1.0.1",
  "ICD": {
    "library_path": "$PREFIX/libvulkan_intel_debian.so",
    "api_version": "1.4.363"
  }
}
JSON
  fi
  echo "ANV ICD: $ICD"
else
  echo "WARN: $PREFIX/libvulkan_intel_debian.so missing (GPU accel unavailable until provided)"
fi
# TLS module + fontconfig
mkdir -p "$PREFIX/lib/gio/modules"
[ -f "$PREFIX/libgiognutls.so" ] && cp "$PREFIX/libgiognutls.so" "$PREFIX/lib/gio/modules/"
cat > /usr/local/tmp/fontconfig-etc/fonts.conf << 'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <dir>/usr/share/fonts</dir>
  <dir>/usr/local/share/fonts</dir>
  <dir>/home/chronos/user/.fonts</dir>
  <cachedir>/usr/local/tmp/fontconfig-cache</cachedir>
  <include ignore_missing="yes">/etc/fonts/conf.d</include>
</fontconfig>
EOF

# PWA daemon + launcher
python3 -c "import secrets; print(secrets.token_hex(16))" > "$PREFIX/pwa/.token"
chmod 600 "$PREFIX/pwa/.token"

cp -f "$SRC_DIR/tarnd.py" "$PREFIX/tarnd.py"
cp -f "$SRC_DIR/tarnd.sh" "$PREFIX/tarnd.sh"
chmod +x "$PREFIX/tarnd.sh"

install -m 0755 "$SRC_DIR/launch-tarn.sh" /usr/local/tmp/launch-tarn.sh

cat > "$PREFIX/share/applications/de.quavon.tarn.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Tarn
GenericName=Web Browser
Comment=Private web browser on ChromeOS
Exec=/usr/local/tmp/launch-tarn.sh %U
Icon=de.quavon.tarn
Terminal=false
Categories=Network;WebBrowser;
MimeType=text/html;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupWMClass=de.quavon.tarn
EOF

# checks
patch_webkit >/dev/null 2>&1
echo ""
echo "== Final dependency verdict =="
FINAL=$(
  cd "$PREFIX" || exit 0
  for f in *.so* tarn tarn-cli-bridge libexec/webkitgtk-6.0/WebKit* \
           libexec/webkitgtk-6.0/injected-bundle/*.so lib/gio/modules/*.so; do
    [ -f "$f" ] || continue
    probe "./$f"
  done | sort -u)
REALFINAL=""
for s in $FINAL; do
  env $LDDENV python3 -c "import ctypes; ctypes.CDLL('$s')" 2>/dev/null \
    || REALFINAL="$REALFINAL $s"
done

echo "=============================================="
if [ -z "${REALFINAL// }" ]; then
  echo " INSTALL COMPLETE - all dependencies resolved"
else
  echo " INSTALLED, but unresolved sonames remain:"
  echo "${REALFINAL// /$'\n'}"
  echo "(lazy-bound libs may still let Tarn run - try launching)"
fi
echo "=============================================="
echo " Launch now:      /usr/local/tmp/launch-tarn.sh   (or: tarn, after polish.sh)"
echo " Launcher icon:   open http://127.0.0.1:8777 in Chrome -> Install page as app"
echo " After reboot:    /usr/local/tmp/boot.sh (root, once)"
echo " Re-run anytime:  this script is idempotent and resumable"
echo "=============================================="

/usr/local/tmp/launch-tarn.sh > /tmp/tarn-install-launch.log 2>&1 &
sleep 3
if ps aux | grep "[t]arn/tarn" | grep -v "grep\|sh -c" >/dev/null; then
  echo "Tarn is running - check your screen!"
else
  echo "launch issue - log tail:"
  grep -av "no version" /tmp/tarn-install-launch.log | tail -5
fi
