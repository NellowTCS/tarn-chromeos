#!/usr/bin/env bash

mkdir -p /usr/local/tmp/dbus /usr/local/tmp/fontconfig-cache
[ -S /usr/local/tmp/dbus/session_socket ] || \
  dbus-daemon --session --fork --address="unix:path=/usr/local/tmp/dbus/session_socket" 2>/dev/null
/usr/local/tmp/tarn/tarnd.sh 2>/dev/null &
exec env \
  FONTCONFIG_FILE=/usr/local/tmp/fontconfig-etc/fonts.conf \
  DBUS_SESSION_BUS_ADDRESS="unix:path=/usr/local/tmp/dbus/session_socket" \
  GTK_A11Y=none \
  WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 \
  GSK_RENDERER=vulkan \
  VK_DRIVER_FILES=/usr/local/tmp/tarn/intel_debian_icd.json \
  GIO_EXTRA_MODULES=/usr/local/tmp/tarn/lib/gio/modules \
  XDG_DATA_DIRS=/usr/local/tmp/tarn/share:/usr/share \
  WAYLAND_DISPLAY=wayland-0 \
  XDG_RUNTIME_DIR=/run/chrome \
  XDG_CACHE_HOME=/usr/local/tmp \
  TMPDIR=/usr/local/tmp \
  LD_LIBRARY_PATH="/usr/local/tmp/tarn:/usr/lib64:/usr/lib:/usr/lib/x86_64-linux-gnu:/lib64:/lib" \
  /usr/local/tmp/tarn/tarn "$@"
