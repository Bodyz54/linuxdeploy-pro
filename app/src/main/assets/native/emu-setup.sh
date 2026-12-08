#!/bin/bash
# Inside the chroot, as root. usage: emu-setup.sh <user>   (Debian/Ubuntu)
# One-tap emulator pack: RetroArch + common cores, PPSSPP, Dolphin. Works with the gamepad setup.
export DEBIAN_FRONTEND=noninteractive
U="${1:-root}"; H=$(getent passwd "$U" | cut -d: -f6); [ -d "$H" ] || H=/root
apt-get update
ok=""; miss=""
for pkg in retroarch retroarch-assets libretro-snes9x libretro-mgba libretro-genesisplusgx libretro-nestopia \
           libretro-beetle-pce libretro-gambatte libretro-mupen64plus-next libretro-pcsx-rearmed libretro-core-info \
           ppsspp dolphin-emu mednafen; do
  if apt-get -y install "$pkg" >/dev/null 2>&1; then ok="$ok $pkg"; else miss="$miss $pkg"; fi
done
mkdir -p "$H/ROMs"/{nes,snes,gba,gb,genesis,n64,psx,psp,gamecube,wii} "$H/.config/retroarch"
cat > "$H/.config/retroarch/retroarch.cfg" <<'E'
video_driver = "gl"
input_joypad_driver = "udev"
input_autodetect_enable = "true"
audio_driver = "pulse"
menu_driver = "ozone"
video_fullscreen = "true"
video_vsync = "true"
E
chown -R "$U" "$H/ROMs" "$H/.config" 2>/dev/null
cat > /usr/share/applications/ld-retroarch.desktop <<'E'
[Desktop Entry]
Type=Application
Name=RetroArch (gamepad)
Exec=retroarch
Icon=retroarch
Categories=Game;
E
echo "installed:$ok"
[ -n "$miss" ] && echo "not available on this distro (skipped):$miss"
echo "Put ROMs in ~/ROMs/<system>. Gamepad: padmouse switches mouse/game mode (Select+Start)."
