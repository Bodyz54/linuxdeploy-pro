#!/bin/bash
# Inside the chroot, as root. usage: gaming-setup.sh <user>
# Box64 (x86_64 -> aarch64 dynarec) + Wine (WoW64, runs 32- and 64-bit) + winetricks + DXVK, tuned for PanVK/Zink.
# Needs internet; first run takes a long time. Debian/Ubuntu aarch64 only.
set -e
export DEBIAN_FRONTEND=noninteractive
U="${1:-root}"; H=$(getent passwd "$U" | cut -d: -f6); [ -d "$H" ] || H=/root
[ "$(uname -m)" = aarch64 ] || { echo "aarch64 only"; exit 1; }
apt-get update
apt-get -y install curl wget ca-certificates xz-utils tar gnupg cabextract unzip p7zip-full \
  libvulkan1 vulkan-tools mesa-vulkan-drivers libgl1 libx11-6 libxext6 libfreetype6 fonts-liberation

# ---- Box64: prebuilt repo first, build from source as fallback
if ! command -v box64 >/dev/null; then
  if wget -q https://ryanfortner.github.io/box64-debs/box64.list -O /etc/apt/sources.list.d/box64.list \
     && wget -qO- https://ryanfortner.github.io/box64-debs/KEY.gpg | gpg --dearmor > /usr/share/keyrings/box64-archive-keyring.gpg \
     && apt-get update && apt-get -y install box64-generic-arm; then
    echo "box64 installed from apt repo"
  else
    echo "apt repo failed, building box64 from source (10-30 min)"
    rm -f /etc/apt/sources.list.d/box64.list
    apt-get -y install git cmake build-essential python3
    T=$(mktemp -d); git clone --depth 1 https://github.com/ptitSeb/box64 "$T/box64"
    mkdir "$T/box64/build"; cd "$T/box64/build"
    cmake .. -DARM_DYNAREC=ON -DCMAKE_BUILD_TYPE=Release && make -j"$(nproc)" && make install
    cd /; rm -rf "$T"
  fi
fi
command -v box64 >/dev/null || { echo "box64 install FAILED"; exit 1; }

# ---- Wine (Kron4ek builds, x86_64, WoW64 = 32+64 bit in one)
W=/opt/wine
if [ ! -x "$W/bin/wine" ]; then
  URL=$(curl -fsSL https://api.github.com/repos/Kron4ek/Wine-Builds/releases/latest \
        | grep -o 'https://[^"]*amd64-wow64\.tar\.xz' | grep -v staging | head -1)
  [ -n "$URL" ] || { echo "could not find a Wine build URL (GitHub API rate limit?). Try again later."; exit 1; }
  echo "downloading $URL"
  T=$(mktemp -d); curl -fL --retry 3 "$URL" -o "$T/w.tar.xz"
  mkdir -p "$W"; tar -xJf "$T/w.tar.xz" -C "$W" --strip-components=1; rm -rf "$T"
fi
curl -fsSL https://raw.githubusercontent.com/Winetricks/winetricks/master/src/winetricks -o /usr/local/bin/winetricks && chmod 755 /usr/local/bin/winetricks

# ---- launcher with conservative, stable Box64 settings
cat > /usr/local/bin/wine-game <<'EOS'
#!/bin/bash
# usage: wine-game game.exe [args]      (also: wine-game winecfg | wine-game wineboot -u)
export WINEPREFIX="${WINEPREFIX:-$HOME/.wine-ld}" WINEARCH=win64
export WINEDEBUG="${WINEDEBUG:--all}" WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-d3d11,d3d10core,d3d9,dxgi=n,b}"
export BOX64_LOG=0 BOX64_DYNAREC=1
export BOX64_DYNAREC_BIGBLOCK="${BOX64_DYNAREC_BIGBLOCK:-1}" BOX64_DYNAREC_STRONGMEM="${BOX64_DYNAREC_STRONGMEM:-1}" BOX64_DYNAREC_SAFEFLAGS="${BOX64_DYNAREC_SAFEFLAGS:-1}"
export BOX64_PATH=/opt/wine/bin BOX64_LD_LIBRARY_PATH=/opt/wine/lib:/opt/wine/lib/wine/x86_64-unix
export DISPLAY="${DISPLAY:-:0}" PULSE_SERVER="${PULSE_SERVER:-127.0.0.1}"
[ -f /etc/profile.d/gpu.sh ] && . /etc/profile.d/gpu.sh
[ -f /etc/profile.d/compat.sh ] && . /etc/profile.d/compat.sh
exec box64 /opt/wine/bin/wine "$@"
EOS
chmod 755 /usr/local/bin/wine-game
for n in winecfg wineboot regedit; do printf '#!/bin/bash\nexec /usr/local/bin/wine-game %s "$@"\n' "$n" > /usr/local/bin/ld-$n; chmod 755 /usr/local/bin/ld-$n; done

# ---- DXVK (D3D9/10/11 -> Vulkan on PanVK); installed into the prefix on first run by wine-prefix-init
cat > /usr/local/bin/wine-prefix-init <<'EOS'
#!/bin/bash
set -e
export WINEPREFIX="${WINEPREFIX:-$HOME/.wine-ld}"
wine-game wineboot -u
URL=$(curl -fsSL https://api.github.com/repos/doitsujin/dxvk/releases/latest | grep -o 'https://[^"]*dxvk-[0-9.]*\.tar\.gz' | head -1)
[ -n "$URL" ] || { echo "no DXVK url found; prefix created without DXVK"; exit 0; }
T=$(mktemp -d); curl -fL "$URL" -o "$T/d.tgz"; tar -xzf "$T/d.tgz" -C "$T"
D=$(ls -d "$T"/dxvk-*/); cp "$D"/x64/*.dll "$WINEPREFIX/drive_c/windows/system32/"; cp "$D"/x32/*.dll "$WINEPREFIX/drive_c/windows/syswow64/"
rm -rf "$T"; echo "DXVK installed in $WINEPREFIX"
EOS
chmod 755 /usr/local/bin/wine-prefix-init
mkdir -p "$H/Games"; chown "$U" "$H/Games" 2>/dev/null || true
echo "DONE. As your user run:  wine-prefix-init   then   wine-game /path/game.exe"
