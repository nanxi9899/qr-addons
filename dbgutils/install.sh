#!/bin/ash
#
# Copyright (C) 2022 Ing <https://github.com/wjz304>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

echo "Addon dbgutils - ${1}"

if [ "${1}" = "afterboot" ]; then
  echo "Starting ttyd ..."
  if /usr/sbin/lsof -Pi :7681 -sTCP:LISTEN -t >/dev/null; then
    echo "Port 7681 is already in use. Terminating the existing process..."
    /usr/sbin/lsof -i :7681
  fi
  /sbin/ttyd /usr/bin/ash -l &
  echo "Starting dufs ..."
  if /usr/sbin/lsof -Pi :7304 -sTCP:LISTEN -t >/dev/null; then
    echo "Port 7304 is already in use. Terminating the existing process..."
    /usr/sbin/lsof -i :7304
  fi
  /sbin/dufs -A -p 7304 / &
elif [ "${1}" = "afterfinish" ]; then
  echo "Killing ttyd ..."
  /usr/bin/killall ttyd
  echo "Killing dufs ..."
  /usr/bin/killall dufs
else
  echo "Installing addon dbgutils - ${1}"
fi
