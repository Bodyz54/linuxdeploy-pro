#!/bin/bash
# Inside the chroot, as root. GNOME apps that run on any desktop (MATE, Xfce, ...), black-window safe.
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y install nautilus gnome-terminal gnome-text-editor gnome-calculator gnome-system-monitor \
  eog evince file-roller gnome-disk-utility gnome-font-viewer gnome-logs gnome-characters \
  adwaita-icon-theme gnome-themes-extra dconf-gsettings-backend gvfs-backends yelp 2>&1 | tail -3 || true
apt-get -y install loupe gnome-software 2>/dev/null || true
echo "GNOME apps installed"
