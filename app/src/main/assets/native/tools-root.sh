#!/system/bin/sh
# Root-side tools. usage: tools-root.sh <doctor|backup|restore FILE|battery>
D="$(dirname "$0")"
. "$D/lib-root.sh"
TP=/data/data/com.termux/files
running() { grep -q " $R/proc " /proc/mounts; }
case "$1" in
doctor)
  echo "== root";        id | cut -c1-60
  echo "== container";   echo "path: $R"; [ -d "$R/etc" ] && echo "installed: yes" || echo "installed: NO (menu > Install)"
  running && echo "running: yes" || echo "running: no (press Start)"
  echo "== desktop";     [ -x "$R/usr/local/bin/start-desktop" ] && echo "launcher: ok ($(cat $R/etc/ld-desktop 2>/dev/null))" || echo "launcher: missing (installed on first Start)"
  [ -f "$R/etc/ld-desktops" ] && echo "installed desktops: $(tr '\n' ' ' < $R/etc/ld-desktops)"
  echo "== display/audio"
  [ -S "$TP/usr/tmp/.X11-unix/X0" ] && echo "X11 socket: ok" || echo "X11 socket: missing"
  pm list packages 2>/dev/null | grep -q com.termux.x11 && echo "Termux:X11 app: installed" || echo "Termux:X11 app: NOT installed"
  [ -x "$TP/usr/bin/pulseaudio" ] && echo "Termux pulseaudio: installed" || echo "Termux pulseaudio: missing (pkg install pulseaudio)"
  [ -x "$TP/usr/bin/termux-x11" ] && echo "termux-x11 loader: installed" || echo "termux-x11 loader: missing (pkg install termux-x11-nightly)"
  echo "== gpu";         sh "$D/gpu-detect.sh"
  [ -f "$R/etc/gpu-vendor" ] && cat "$R/etc/gpu-vendor"
  ls "$R/usr/share/vulkan/icd.d" 2>/dev/null | sed 's/^/ICD: /'
  echo "== gpu kernel driver"
  for n in /dev/mali0 /dev/kgsl-3d0 /dev/dri/renderD128 /dev/dri/card0; do [ -e "$n" ] && ls -l "$n" | awk '{print "node: " $NF "  (" $1 ")"}'; done
  [ -e /dev/mali0 ] && [ ! -e /dev/dri/renderD128 ] && echo "note: Mali 'kbase' driver (no DRM render node): needs a PanVK build made for kbase"
  echo "== kernel/usb";  uname -r; [ -w /dev/kvm ] && echo "kvm: usable" || echo "kvm: not usable"
  ls /dev/input 2>/dev/null | head -5 | tr '\n' ' '; echo
  echo "== battery";     sh "$0" battery
  echo "== space";       df -h "$R" 2>/dev/null | tail -1
  ;;
battery)
  B=/sys/class/power_supply/battery
  [ -d "$B" ] || B=$(ls -d /sys/class/power_supply/*/ 2>/dev/null | head -1)
  echo "level: $(cat $B/capacity 2>/dev/null)%  status: $(cat $B/status 2>/dev/null)"
  t=$(cat $B/temp 2>/dev/null); [ -n "$t" ] && echo "temp: $((t/10)).$((t%10)) C"
  v=$(cat $B/voltage_now 2>/dev/null); [ -n "$v" ] && echo "voltage: $((v/1000)) mV"
  ;;
backup)
  running && { echo "Stop the container first (Stop button), then back up."; exit 1; }
  [ -d "$R/etc" ] || { echo "container not found at $R"; exit 1; }
  OUT=/sdcard/Download/ld-backup-$(date +%Y%m%d-%H%M).tar.gz
  echo "backing up $R -> $OUT (can take several minutes)"
  tar -czf "$OUT" -C "$R" --exclude=./proc --exclude=./sys --exclude=./dev --exclude=./run --exclude=./tmp --exclude=./mnt . \
    && echo "done: $(ls -l "$OUT" | awk '{print $5}') bytes" || echo "backup FAILED"
  ;;
restore)
  running && { echo "Stop the container first."; exit 1; }
  F="$2"; [ -f "$F" ] || { echo "usage: tools-root.sh restore /sdcard/Download/ld-backup-....tar.gz"; exit 1; }
  mkdir -p "$R" && tar -xzf "$F" -C "$R" && echo "restored into $R" || echo "restore FAILED"
  ;;
*) echo "usage: tools-root.sh doctor|battery|backup|restore FILE" ;;
esac
