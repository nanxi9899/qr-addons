#!/bin/ash
#
# Copyright (C) 2022 Ing <https://github.com/wjz304>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

echo "Addon eudev - ${1}"

if [ "${1}" = "afterboot" ]; then
  echo "Extracting udevd ..."
  KVER="$(uname -r)"
  tar -zxf /addons/eudev-${KVER%%.*}.tgz -C /
  rm -f /lib/udev/rules.d/60-persistent-storage.rules
  rm -f /lib/udev/rules.d/60-persistent-storage-tape.rules
  rm -f /lib/udev/rules.d/80-net-name-slot.rules

  echo "Starting udevd ..."
  [ -e /proc/sys/kernel/hotplug ] && printf '\000\000\000\000' >/proc/sys/kernel/hotplug
  mkdir -p /run/udev
  /sbin/depmod -a
  /sbin/udevd -d
  if [ $? -ne 0 ]; then
    echo "FAIL"
  else
    udevadm trigger --type=subsystems --action=add
    udevadm trigger --type=devices --action=add
    udevadm trigger --type=devices --action=change
    udevadm settle --timeout=30 || echo "udevadm settle failed"
  fi
elif [ "${1}" = "afterfinish" ]; then
  echo "Killing udevd ..."
  /usr/bin/killall udevd
fi
