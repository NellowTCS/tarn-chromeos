# Tarn on ChromeOS Sources

## Binary

- Tarn nightly: https://github.com/Quavon-dev/tarn-browser/releases/nightly/

## Runtime libs

- (Debian sid/bookworm/trixie .deb extraction into /usr/local/tmp/tarn)
- GTK4: `libgtk-4-1 4.24.1+ds-1` (sid)  (+ deps: `cairo` 1.18.6, `pango`, `gdk-pixbuf`, `graphene`, `epoxy`, etc.)
- WebKitGTK: `libwebkitgtk-6.0-4 2.54.5-1` + `libjavascriptcoregtk-6.0-1` (trixie/sid)
- GStreamer (matching 2.54.5 ABI) + `orc`
- TLS for Shield filters (GIO GnuTLS module): `libglib2.0-0t64` 2.90.2 (sid) + glib-networking + gnutls/nettle/hogweed/gmp/tasn1/p11-kit/libunistring/libidn2
- Vulkan: `libvulkan1` 1.4.363 + Debian Mesa ANV (libvulkan_intel_debian.so) + intel_debian_icd.json
  * ChromeOS Intel ICD (/usr/share/vulkan/icd.d/intel_icd.x86_64.json) lacks VK_KHR_wayland_surface -> use Debian ANV.
  * ANV runtime deps needed: libxcb-dri3, libxcb-dri2, libxshmfence, libdrm_intel, libdisplay-info, etc.
- Fonts: fontconfig + freetype (sid) required by sid pangoft2 (ChromeOS fontconfig lacks FcConfigSetDefaultSubstitute).

## Patches / wiring

- Binary-patch libwebkitgtk-6.0.so: /usr/lib/x86_64-linux-gnu/webkitgtk-6.0\0 -> /usr/local/tmp/t6/webkitgtk-6.0\0
  and symlink /usr/local/tmp/t6/webkitgtk-6.0 -> /usr/local/tmp/tarn/libexec/webkitgtk-6.0
- Export WEBKIT_EXEC_PATH=/usr/local/tmp/tarn/libexec/webkitgtk-6.0
- WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 (bwrap not usable here) + Tarn's own sandbox still applies.
- GIO_EXTRA_MODULES=/usr/local/tmp/tarn/lib/gio/modules (TLS/HTTPS for filter downloads).
- Custom fontconfig config pointing cache to /usr/local/tmp/fontconfig-cache.
