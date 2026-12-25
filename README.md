# tarn-chromeos

Run [Tarn Browser](https://github.com/Quavon-dev/tarn-browser) **natively on ChromeOS** (Wayland / Freon, no Crostini, no ARC++, no VM) with real Intel GPU acceleration, WebKitGTK sandbox wiring, and Tarn's Shield (HTTPS filter lists via GnuTLS).

This is a reproducible one-shot installer: it builds a self-contained Tarn runtime under `/usr/local/tmp/tarn` by extracting Debian packages (no Portage, no `gcc` on ChromeOS) and patches/wires the pieces Tarn needs on ChromeOS.

> Tested on ChromeOS (x86_64, Intel N100 / Alder Lake-N, render node `/dev/dri/renderD128`, Wayland socket `/run/chrome/wayland-0`). Requires developer mode + a shell (chronos). `/usr/local/tmp` is used because `/tmp` is noexec on ChromeOS.

## What it does

- **Native Tarn 0.3.0 (nightly)** on ChromeOS Wayland.
- **Real GPU** via Debian Mesa ANV Vulkan (`VK_KHR_wayland_surface`) instead of ChromeOS's Intel ICD (which lacks the Wayland surface ext) and instead of slow/striped lavapipe.
- **WebKitGTK** child processes + injected bundle wired to a relocated exec path (binary-patched) with `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1` (bwrap not usable here); Tarn's own sandbox still applies.
- **Shield / HTTPS** working (GnuTLS GIO module) so filter lists actually download.
- **Small PWA launcher** (`http://127.0.0.1:8777`) you can "Install as app" in Chrome for a launcher icon; the launch page auto-closes.
- **Idempotent, low-power-friendly installer** (nice/ionice, streamed `.deb` extraction, resumable download cache, one-time soname index).

## Install

```sh
cd /usr/local/tmp
# put this repo folder here (kept intact), then:
bash ./tarn-chromeos/tarn-install.sh
# (or: cd tarn-chromeos && bash ./tarn-install.sh)
```

Run it from the repo folder (or set `TARN_SRC_DIR=/path/to/tarn-chromeos`) as the installer copies the repo's assets (`helpers/`, `launch-tarn.sh`, `tarnd.py`, PWA icon, ICD) into the runtime, so the files in this repo are the single source of truth (no giant heredocs to maintain inside the installer).

For a true "one file" bootstrap, the installer can also fetch the repo tarball when the assets aren't next to it (`TARN_REPO_URL` overrides the source).

The installer is safe to re-run (resumable downloads, idempotent). It writes the runtime to `/usr/local/tmp/tarn` and drops a launcher at `/usr/local/tmp/launch-tarn.sh`.

## Launch

```sh
/usr/local/tmp/launch-tarn.sh
```

This sets the needed env (Wayland, `VK_ICD_FILENAMES` -> Debian ANV, `WEBKIT_EXEC_PATH`, `GIO_EXTRA_MODULES` for TLS, fontconfig/dbus) and starts the local PWA daemon.

## Launcher icon (optional)

1. With the daemon running, open `http://127.0.0.1:8777` in Chrome.
2. **⋮ → Install page as app**. Launching it hits a tokenized local endpoint that spawns Tarn and the tab auto-closes.

## Files (source of truth)

| file | purpose |
|---|---|
| `tarn-install.sh` | one-shot, idempotent installer/rebuilder (the main entry point) |
| `launch-tarn.sh` | canonical launcher (env: Wayland/Vulkan/WebKit/TLS/dbus/fonts) |
| `tarnd.py` / `tarnd.sh` | tiny local PWA launcher daemon (127.0.0.1:8777, tokenized) |
| `intel_debian_icd.json` | Vulkan ICD pointing at the bundled Debian ANV driver |
| `pwa/icon-256.png` | PWA icon |
| `helpers/` | Python helpers used by the installer (pkg index / Contents / streamed deb extract / soname links) |
| `SOURCES.txt` | rebuild manifest + gotchas |

`fonts.conf` and the desktop entry are small generated host wiring (kept generated because they depend on the install prefix).

## Credits

- [Tarn Browser](https://github.com/Quavon-dev/tarn-browser) by Quavon-dev.

## AI notice

Most of the code (excluding README, SOURCES, and some of the Python scripts) was written by me, yet AI helped me debug, and install, and so please review the code before trusting it! 

I have, and ran it a few times too, but I wouldn't trust it blindly. Be safe out there!

## License

Licensed under the MIT license.
