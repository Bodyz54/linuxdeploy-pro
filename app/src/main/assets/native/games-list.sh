#!/system/bin/sh
# usage: games-list.sh <USER>   prints container paths of .exe files (Games folder + home, depth <= 5)
D="$(dirname "$0")"; U="${1:-root}"
. "$D/lib-root.sh"
H=/home/$U; [ "$U" = root ] && H=/root
for base in "$R$H/Games" "$R$H/Desktop" "$R$H/Downloads" "$R/opt/games"; do
  [ -d "$base" ] && find "$base" -maxdepth 5 -iname '*.exe' 2>/dev/null
done | sed "s#^$R##" | sort -u
