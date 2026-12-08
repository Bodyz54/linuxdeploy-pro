#!/bin/bash
# Inside the chroot, as root (Debian/Ubuntu). Installs QEMU + UEFI + TPM and the `winvm` launcher
# for a Windows 11 ARM64 VM shown on Termux:X11. Needs a Windows 11 ARM64 ISO that YOU provide.
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y install qemu-system-arm qemu-utils qemu-efi-aarch64 swtpm swtpm-tools curl ca-certificates
cat > /usr/local/bin/winvm <<'EOS'
#!/bin/bash
# winvm create [GB] | install <win11-arm64.iso> | start | bg | drivers | info
# env: WINVM_RAM=4G  WINVM_CPUS=<n>  WINVM_GPU=ramfb|virtio  WINVM_NET=e1000e|virtio  WINVM_USB="vid:pid"
D="${WINVM_DIR:-$HOME/winvm}"; mkdir -p "$D/tpm"
RAM="${WINVM_RAM:-4G}"; CPUS="${WINVM_CPUS:-$(( $(nproc) > 4 ? 4 : $(nproc) ))}"
DISK="$D/win11.qcow2"; VARS="$D/efivars.fd"; CODE=/usr/share/AAVMF/AAVMF_CODE.fd
export DISPLAY="${DISPLAY:-:0}"
if [ -w /dev/kvm ]; then
  ACCEL="-accel kvm"; CPU="host"; MACH="virt,gic-version=host"; MODE="KVM (hardware virtualization, fast)"
else
  ACCEL="-accel tcg,thread=multi,tb-size=1024"; CPU="max,pauth-impdef=on"; MACH="virt,gic-version=3"
  MODE="TCG (software emulation: works but is SLOW; this phone/kernel exposes no usable /dev/kvm)"
fi
build_args() {
  ARGS=(-M "$MACH" $ACCEL -cpu "$CPU" -smp "$CPUS" -m "$RAM"
    -drive if=pflash,format=raw,readonly=on,file="$CODE" -drive if=pflash,format=raw,file="$VARS"
    -drive if=none,id=hd0,file="$DISK",format=qcow2,cache=writeback,aio=threads,discard=unmap
    -device nvme,drive=hd0,serial=winvm,bootindex=1
    -device qemu-xhci -device usb-kbd -device usb-tablet
    -chardev socket,id=chrtpm,path="$D/tpm/sock" -tpmdev emulator,id=tpm0,chardev=chrtpm
    -device tpm-tis-device,tpmdev=tpm0
    -audiodev pa,id=snd0,server=127.0.0.1 -device intel-hda -device hda-output,audiodev=snd0
    -rtc base=localtime -display gtk,zoom-to-fit=on)
  [ "${WINVM_GPU:-ramfb}" = virtio ] && ARGS+=(-device virtio-gpu-pci) || ARGS+=(-device ramfb)
  if [ "${WINVM_NET:-e1000e}" = virtio ]; then ARGS+=(-netdev user,id=n0 -device virtio-net-pci,netdev=n0)
  else ARGS+=(-netdev user,id=n0 -device e1000e,netdev=n0); fi
  [ -n "$WINVM_USB" ] && ARGS+=(-device usb-host,vendorid=0x${WINVM_USB%%:*},productid=0x${WINVM_USB##*:})
  [ -f "$D/virtio-win.iso" ] && ARGS+=(-drive if=none,id=vio,file="$D/virtio-win.iso",media=cdrom,readonly=on -device usb-storage,drive=vio)
}
tpm_up() { pgrep -f "swtpm socket.*$D/tpm" >/dev/null || \
  swtpm socket --tpm2 --tpmstate dir="$D/tpm" --ctrl type=unixio,path="$D/tpm/sock" --daemon; sleep 1; }
case "$1" in
  create) qemu-img create -f qcow2 "$DISK" "${2:-64}G"; cp /usr/share/AAVMF/AAVMF_VARS.fd "$VARS"; chmod 644 "$VARS"
          echo "created $DISK" ;;
  drivers) curl -fL --retry 3 -o "$D/virtio-win.iso" \
          https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso && echo saved ;;
  info)   echo "mode: $MODE"; echo "ram=$RAM cpus=$CPUS gpu=${WINVM_GPU:-ramfb} net=${WINVM_NET:-e1000e}"
          ls -l /dev/kvm 2>&1 | head -1 ;;
  install) [ -f "$2" ] || { echo "usage: winvm install /path/Win11_ARM64.iso"; exit 1; }
          [ -f "$DISK" ] || "$0" create
          echo "mode: $MODE"; tpm_up; build_args
          exec qemu-system-aarch64 "${ARGS[@]}" -drive if=none,id=cd0,file="$2",media=cdrom,readonly=on \
            -device usb-storage,drive=cd0,bootindex=0 ;;
  start)  [ -f "$DISK" ] || { echo "run: winvm create"; exit 1; }
          echo "mode: $MODE"; tpm_up; build_args; exec qemu-system-aarch64 "${ARGS[@]}" ;;
  bg)     nohup "$0" start >"$D/winvm.log" 2>&1 & echo "started in background, log: $D/winvm.log" ;;
  *)      echo "winvm create [GB] | install <iso> | start | bg | drivers | info"; exit 1 ;;
esac
EOS
chmod 755 /usr/local/bin/winvm
echo "winvm installed. Next: winvm info ; winvm create 64 ; winvm install /path/to/Win11_ARM64.iso"
