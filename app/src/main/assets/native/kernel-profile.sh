#!/bin/bash
# Inside the chroot, as root, on every Start. usage: kernel-profile.sh <real|6.8|6.1|5.15>
# SIMULATED kernel version: programs that ask "which kernel is this?" get the chosen answer.
# It does not change the real kernel and adds no real features (no KVM, no Windows kernel).
P="${1:-real}"
if [ "$P" = real ]; then rm -f /etc/profile.d/kernel.sh; exit 0; fi
REL="$P.0-ld-simulated"
mkdir -p /usr/local/lib
if [ ! -f /usr/local/lib/libfakeuname.so ]; then
  command -v gcc >/dev/null || { apt-get -y install gcc libc6-dev >/dev/null 2>&1; }
  cat > /tmp/fakeuname.c <<'EOC'
#define _GNU_SOURCE
#include <sys/utsname.h>
#include <dlfcn.h>
#include <string.h>
#include <stdlib.h>
int uname(struct utsname *b) {
  int (*real)(struct utsname *) = dlsym(RTLD_NEXT, "uname");
  int r = real(b);
  const char *v = getenv("LD_FAKE_RELEASE");
  if (r == 0 && v && *v) { strncpy(b->release, v, sizeof(b->release) - 1); b->release[sizeof(b->release)-1] = 0; }
  return r;
}
EOC
  gcc -shared -fPIC -o /usr/local/lib/libfakeuname.so /tmp/fakeuname.c -ldl 2>/dev/null \
    || { echo "kernel profile: no compiler, only /proc/version is simulated"; }
  rm -f /tmp/fakeuname.c
fi
{
  echo "export LD_FAKE_RELEASE=$REL"
  [ -f /usr/local/lib/libfakeuname.so ] && echo "export LD_PRELOAD=/usr/local/lib/libfakeuname.so"
} > /etc/profile.d/kernel.sh
# make already-installed launchers pick it up
if [ -f /usr/local/bin/start-desktop ] && ! grep -q kernel.sh /usr/local/bin/start-desktop; then
  sed -i 's#^\[ -f /etc/profile.d/gpu.sh \] && . /etc/profile.d/gpu.sh#&\n[ -f /etc/profile.d/kernel.sh ] \&\& . /etc/profile.d/kernel.sh#' /usr/local/bin/start-desktop
fi
echo "kernel profile: programs now see Linux $REL (simulated)"
