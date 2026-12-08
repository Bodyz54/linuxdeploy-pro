#!/bin/bash
# Inside the chroot, as root. usage: browser-setup.sh <user>
# Chromium + Firefox with flags that work in a chroot on Termux:X11 (no sandbox, software compositing),
# each with its own profile folder so they stay separate from the rest of the system.
export DEBIAN_FRONTEND=noninteractive
U="${1:-root}"
. /etc/os-release
apt-get update
apt-get -y install curl ca-certificates gnupg software-properties-common >/dev/null 2>&1
if [ "$ID" = ubuntu ]; then
  # Ubuntu's chromium/firefox are snaps (do not work in a chroot): use deb builds from PPAs
  add-apt-repository -y ppa:mozillateam/ppa >/dev/null 2>&1
  printf 'Package: *\nPin: release o=LP-PPA-mozillateam\nPin-Priority: 1001\n' > /etc/apt/preferences.d/mozilla-firefox
  add-apt-repository -y ppa:xtradeb/apps >/dev/null 2>&1
  apt-get update
  apt-get -y install firefox chromium 2>&1 | tail -2
else
  apt-get -y install chromium firefox-esr 2>&1 | tail -2
fi
CH=$(command -v chromium || command -v chromium-browser); FF=$(command -v firefox || command -v firefox-esr)
cat > /usr/local/bin/chromium-ld <<E
#!/bin/bash
[ -f /etc/profile.d/compat.sh ] && . /etc/profile.d/compat.sh
exec $CH --no-sandbox --disable-dev-shm-usage --ozone-platform=x11 --disable-gpu-compositing \\
  --use-gl=angle --use-angle=swiftshader --user-data-dir="\$HOME/.ld-browsers/chromium" "\$@"
E
cat > /usr/local/bin/firefox-ld <<E
#!/bin/bash
[ -f /etc/profile.d/compat.sh ] && . /etc/profile.d/compat.sh
export MOZ_X11_EGL=0 MOZ_DISABLE_CONTENT_SANDBOX=1 MOZ_ACCELERATED=0
mkdir -p "\$HOME/.ld-browsers/firefox"
exec $FF --no-remote --profile "\$HOME/.ld-browsers/firefox" "\$@"
E
chmod 755 /usr/local/bin/chromium-ld /usr/local/bin/firefox-ld
for n in chromium firefox; do
  b=$([ $n = chromium ] && echo Chromium || echo Firefox)
  printf '[Desktop Entry]\nType=Application\nName=%s (LD safe)\nExec=/usr/local/bin/%s-ld %%U\nIcon=%s\nCategories=Network;WebBrowser;\n' "$b" "$n" "$n" > /usr/share/applications/$n-ld.desktop
done
mkdir -p "/home/$U/.ld-browsers" 2>/dev/null; chown -R "$U" "/home/$U/.ld-browsers" 2>/dev/null
echo "browsers ready: chromium-ld, firefox-ld (menu: 'Chromium (LD safe)', 'Firefox (LD safe)')"
