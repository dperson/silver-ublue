#!/usr/bin/env -S bash

echo "::group:: ===$(basename "$0")==="
set -euxo pipefail

# If this file is not on the image bazaar will automatically be removed from
# users systems :( See:
# https://docs.flatpak.org/en/latest/flatpak-command-reference.html#flatpak-preinstall
test -f /usr/share/flatpak/preinstall.d/bazaar.preinstall

# Make sure this garbage never makes it to an image
test -f /usr/lib/systemd/system/flatpak-add-fedora-repos.service && false

IMPORTANT_PACKAGES=(
  distrobox
  flatpak
  gdm
  gnome-shell
  mutter
  neovim
  pipewire
  ptyxis
  systemd
  tailscale
  wireplumber
  zsh
)

for package in "${IMPORTANT_PACKAGES[@]}"; do
  rpm -q "${package}" >/dev/null ||
        { echo "Missing package: ${package}... Exiting"; exit 1; }
done

# these packages are supposed to be removed
# and are considered footguns
UNWANTED_PACKAGES=(
  firefox
  gnome-software
  gnome-software-rpm-ostree
  gnome-system-monitor
  gtk2
  perl
)

for package in "${UNWANTED_PACKAGES[@]}"; do
  if rpm -q "${package}" >/dev/null 2>&1; then
    echo "Unwanted package found: ${package}... Exiting"
    exit 1
  fi
done

if [[ "${IMAGE_NAME}" =~ nvidia ]]; then
  NV_PACKAGES=(
    libnvidia-container-tools
    kmod-nvidia
    nvidia-driver-cuda
  )
  for package in "${NV_PACKAGES[@]}"; do
    rpm -q "${package}" >/dev/null ||
          { echo "Missing NVIDIA package: ${package}... Exiting"; exit 1; }
  done
fi

IMPORTANT_UNITS=(
  brew-update.timer
  brew-upgrade.timer
  flatpark-filter-copy.path
  flatpak-system-update.timer
  rpm-ostreed-automatic.timer
  rpm-ostree-countme.timer
  tailscaled.service
  ublue-system-setup.service
)

for unit in "${IMPORTANT_UNITS[@]}"; do
  if ! systemctl is-enabled "$unit" 2>/dev/null | grep -q "^enabled$"; then
    echo "${unit} is not enabled"
    exit 1
  fi
done

# flatpark-filter-copy.path starts this to copy the FlatPark filter where
# sandboxed app stores (Bazaar) can read it
test -f /usr/lib/systemd/system/flatpark-filter-copy.service
grep -qx 'Filter=/usr/share/flatpak/flatpark.filter' \
      /usr/share/flatpak/remotes.d/flatpark.flatpakrepo
test -f /usr/share/flatpak/flatpark.filter

# mcelog.service must be skipped, not failed, on CPUs mcelog does not support
# (AMD family 0x10 and newer, Hygon). The drop-in asks "mcelog
# --is-cpu-supported"; an unknown option also exits 1 and would skip it on
# every CPU, so make sure the shipped mcelog still has that flag.
test -f /usr/lib/systemd/system/mcelog.service.d/skip-unsupported-cpu.conf
if rpm -q mcelog >/dev/null; then
  mcelog --help 2>&1 | grep -q -- '--is-cpu-supported' >/dev/null
fi

# Dirty Wrap (CVE-2026-145930) stopgap: modprobe must refuse the tls module
# until the image ships a kernel with the fix. modprobe -c shows the rules in
# effect, so a same-name dirtywrap.conf that masks this one fails here too.
test -f /usr/lib/modprobe.d/dirtywrap.conf
modprobe -c | grep -x 'install tls /bin/false' >/dev/null
# The rule must also be in every initramfs in the image (19-initramfs.sh
# builds them): a NIC driver the initramfs loads would otherwise bring tls in
# before it applies. Every one found must have it, and there must be one.
initramfs_found=0
for img in /usr/lib/modules/*/initramfs.img; do
    [[ -e "$img" ]] || continue
    initramfs_found=1
    lsinitrd -f usr/lib/modprobe.d/dirtywrap.conf "$img" |
          grep -x 'install tls /bin/false' >/dev/null
done
test "$initramfs_found" -eq 1
echo "::endgroup::"