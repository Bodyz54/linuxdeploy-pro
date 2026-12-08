#!/bin/bash
# Inside the chroot, on EVERY Start. usage: compat-fix.sh <1|0>
# Fixes black windows (GTK4/libadwaita, Chromium/Electron, Qt) under Zink/PanVK on Termux:X11
# and turns off the desktop's own compositor (a common source of black windows and glitches).
if [ "$1" != 1 ]; then rm -f /etc/profile.d/compat.sh /etc/ld-compat; exit 0; fi
cat > /etc/profile.d/compat.sh <<'E'
export GSK_RENDERER=cairo          # GTK4 / libadwaita: software scene graph, no black windows
export GDK_BACKEND=x11
export LIBGL_DRI3_DISABLE=1
export QT_XCB_GL_INTEGRATION=none  # Qt: no GLX integration
export QT_QUICK_BACKEND=software
export MOZ_X11_EGL=0 MOZ_ACCELERATED=0
export ELECTRON_OZONE_PLATFORM_HINT=x11
export CHROMIUM_FLAGS="--disable-gpu-compositing --use-gl=angle --use-angle=swiftshader"
E
touch /etc/ld-compat
if [ -f /usr/local/bin/start-desktop ] && ! grep -q compat.sh /usr/local/bin/start-desktop; then
  sed -i 's#^\[ -f /etc/profile.d/gpu.sh \] && . /etc/profile.d/gpu.sh#&\n[ -f /etc/profile.d/compat.sh ] \&\& . /etc/profile.d/compat.sh#' /usr/local/bin/start-desktop
fi
mkdir -p /etc/xdg/autostart
cat > /usr/local/bin/ld-compositor-off <<'E'
#!/bin/bash
[ -f /etc/ld-compat ] || exit 0
sleep 5
gsettings set org.mate.Marco.general compositing-manager false 2>/dev/null
xfconf-query -c xfwm4 -p /general/use_compositing -s false 2>/dev/null
gsettings set org.cinnamon.muffin experimental-features "[]" 2>/dev/null
exit 0
E
chmod 755 /usr/local/bin/ld-compositor-off
cat > /etc/xdg/autostart/ld-compositor-off.desktop <<'E'
[Desktop Entry]
Type=Application
Name=Compatibility: compositor off
Exec=/usr/local/bin/ld-compositor-off
E
echo "compat fixes active (black-window workarounds on)"
