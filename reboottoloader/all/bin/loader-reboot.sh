#!/bin/bash

function use() {
  echo "Use: ${0} junior|config"
  exit 1
}

# Sanity checks
if [ ! ${USER} = "admin" ]; then
  exec sudo $0 $@
fi
[ -z "${1}" ] && use
[ ! "${1}" = "junior" -a ! "${1}" = "config" ] && use
echo "Rebooting to ${1} mode"

LOADER_DISK="$(blkid | grep FATBOOT | grep QTS_BOOT | cut -d: -f1)"
[ -z "${LOADER_DISK}" ] && echo "No loader disk found" && exit 1

sudo mkdir -p /mnt/loader
sudo mount "${LOADER_DISK}" /mnt/loader
GRUBPATH="$(dirname $(find /mnt/loader -name grub.cfg | head -1))"
ENVFILE="${GRUBPATH}/grubenv"
[ ! -f "${ENVFILE}" ] && sudo grub-editenv ${ENVFILE} create

sudo grub-editenv ${ENVFILE} set next_entry="${1}"
sudo umount "${LOADER_DISK}"
reboot
