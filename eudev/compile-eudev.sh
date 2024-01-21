#!/usr/bin/env bash
#
# Copyright (C) 2022 Ing <https://github.com/wjz304>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

# set -x

# sudo apt update
# sudo apt install libelf-dev automake autoconf libtool pkg-config
# sudo apt install autopoint gettext bison
# sudo apt install gperf xsltproc docbook-xsl docbook-xml

function makeEnvDeploy() {
  [ -z "${WORK_PATH}" ] && WORK_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
  ARCH=${1:-"x86_64"}
  KVER=${2:-"5.10"}
  DEVICE=${3:-"TS-X89"}

  # 1. Download source code
  if [ "${KVER}" = "5.10" ]; then
    # 5.1.0
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20GPL%20Source/QTS%205.1.0/QTS_Kernel_5.1.0.20230808.tar.gz.0"
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20GPL%20Source/QTS%205.1.0/QTS_Kernel_5.1.0.20230808.tar.gz.1"
    cat "QTS_Kernel_5.1.0.20230808.tar.gz."* | tar -zxf -
    QNAP_VER="5.1.0.20230808"
  elif [ "${KVER}" = "5.10.0" ]; then
    # 5.1.0
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20GPL%20Source/QTS%205.0.0/GPL_QTS-5.0.0-20211101_Kernel.tar.gz"
    tar -zxf "GPL_QTS-5.0.0-20211101_Kernel.tar.gz"
    QNAP_VER="5.0.0.20211101"
  elif [ "${KVER}" = "4.14" ]; then
    # 4.5.4
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20GPL%20Source/QTS%204.5.4/GPL_QTS-4.5.4-20210802_Kernel.tar.gz"
    tar -zxf GPL_QTS-4.5.4-20210802_Kernel.tar.gz
    QNAP_VER="4.5.4.20210802"
  else
    echo "Unknown KVER: ${KVER}"
    exit 1
  fi
  if [ "${ARCH}" = "x86_64" ]; then
    # x86
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20Tool%20Chains/Cross%20Toolchain%20SDK%20%28x86%29%2020180115.tgz"
    tar -zxf "Cross%20Toolchain%20SDK%20%28x86%29%2020180115.tgz"
  elif [ "${ARCH}" = "aarch64" ]; then
    # arm
    curl -kLO "https://sourceforge.net/projects/qosgpl/files/QNAP%20NAS%20Tool%20Chains/Cross%20Toolchain%20SDK%20%28arm64%29.tar.gz"
    tar -zxf "Cross%20Toolchain%20SDK%20%28arm64%29.tar.gz"
  else
    echo "Unknown ARCH: ${ARCH}"
    exit 1
  fi
  echo -n "" >${WORK_PATH}/qenv
  echo "export ARCH=${ARCH}" >>${WORK_PATH}/qenv
  echo "export BUILD_ARCH=64" >>${WORK_PATH}/qenv
  echo "export HOST=${ARCH}-QNAP-linux-gnu" >>${WORK_PATH}/qenv
  echo "export PATH=${WORK_PATH}/${ARCH}-QNAP-linux-gnu/cross-tools/bin:${PATH}" >>${WORK_PATH}/qenv
  echo "export PLATFORM=${ARCH}" >>${WORK_PATH}/qenv
  echo "export SysRoot=${WORK_PATH}/${ARCH}-QNAP-linux-gnu/fs" >>${WORK_PATH}/qenv
  echo "export ConfigOpt=\"--host ${ARCH}-QNAP-linux-gnu\"" >>${WORK_PATH}/qenv

  echo "export CC=${ARCH}-QNAP-linux-gnu-gcc" >>${WORK_PATH}/qenv
  echo "export CXX=${ARCH}-QNAP-linux-gnu-g++" >>${WORK_PATH}/qenv
  for T in ar ld nm ranlib strip; do
    echo "export ${T^^}=${ARCH}-QNAP-linux-gnu-${T}" >>${WORK_PATH}/qenv
  done

  echo "export QNAP_DEVICE=\"${DEVICE}\"" >>${WORK_PATH}/qenv
  echo "export QNAP_VER=\"${QNAP_VER}\"" >>${WORK_PATH}/qenv
  echo "export KERNEL_VER=\"${KVER}\"" >>${WORK_PATH}/qenv

  KSRC="${WORK_PATH}/GPL_QTS/src/linux-${KVER}"
  echo "KSRC=\"${KSRC}\"" >>${WORK_PATH}/qenv

  QNAP_KERNEL_CONFIG_FILE="${WORK_PATH}/GPL_QTS/kernel_cfg/${DEVICE}/linux-${KVER}-x86_64.config"
  cp "${QNAP_KERNEL_CONFIG_FILE}" "${KSRC}/.config"

  if [ "${KVER}" = "4.14" ]; then
    sed -i 's/fd_set in;/fd_set in, ex;/; s/FD_ZERO(\&in);/FD_ZERO(\&in);FD_ZERO(\&ex);/; s/FD_SET(0, \&in);/FD_SET(0, \&in);FD_SET(0, \&ex);/; s/select(1, \&in, NULL, \&in, NULL);/select(1, \&in, NULL, \&ex, NULL);/' "${KSRC}/tools/lib/subcmd/pager.c"
    sed -i 's/-Wno-packed/-Wno-packed -Wno-error=deprecated-declarations/' "${KSRC}/tools/objtool/Makefile"
  fi

  . ${WORK_PATH}/qenv
  pushd ${KSRC}
  make olddefconfig
  make scripts
  make prepare
  make modules_prepare
  popd
}

function makemodules() {
  [ -z "${WORK_PATH}" ] && WORK_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

  [ ! -f "${WORK_PATH}/qenv" ] && makeEnvDeploy "x86_64" "5.10" "TS-X89"
  . ${WORK_PATH}/qenv

  INPUT=$(realpath "${1}")

  OUTPUT="${2:-"${WORK_PATH}/output"}"
  [ ! -d ${OUTPUT} ] && mkdir -p "${OUTPUT}"
  OUTPUT=$(realpath "${OUTPUT}")

  pushd ${INPUT}
  PARMS=" $(cat "defines" | xargs)"
  env ARCH=$ARCH CC=$CC CXX=$CXX AR=$AR LD=$LD NM=$NM RANLIB=$RANLIB STRIP=$STRIP OBJCXX=$CXX OBJDUMP=$OBJDUMP \
    make -C ${KSRC} M=${PWD} ${PARMS} modules
  popd

  mkdir -p "${OUTPUT}"
  while read F; do
    strip -g "${F}"
    echo "Copying $(basename ${F})"
    cp "${F}" "${OUTPUT}"
  done < <(find ${INPUT} -name \*.ko)
}

function makeeudev() {
  [ -z "${WORK_PATH}" ] && WORK_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

  [ ! -f "${WORK_PATH}/qenv" ] && makeEnvDeploy "x86_64" "5.10" "TS-X89"
  . ${WORK_PATH}/qenv

  INPUT=$(realpath "${1:-"${WORK_PATH}"}")
  OUTPUT=$(realpath "${2:-"${WORK_PATH}/output"}")
  [ ! -d ${OUTPUT} ] && mkdir -p "${OUTPUT}"

  # build kmod
  git clone -b v30 https://github.com/kmod-project/kmod.git
  pushd kmod
  ./autogen.sh
  ./configure CC=${CC} --host=${HOST} --prefix= --sysconfdir=/etc --libdir=/lib --enable-tools --disable-manpages --disable-python --without-zstd --without-xz --without-zlib --without-openssl
  make all
  make DESTDIR=${OUTPUT} install
  popd

  # build blkid
  git clone -b v2.39.3 https://github.com/karelzak/util-linux.git
  pushd util-linux
  ./autogen.sh
  ./configure CC=${CC} --host=${HOST} --prefix= --sysconfdir=/etc --libdir=/lib --disable-all-programs --enable-blkid=y --enable-mount=y --enable-libblkid=y --enable-libmount=y --disable-makeinstall-chown
  sed -i 's/explicit_bzero/\/\/explicit_bzero/g' lib/sha1.c
  make all
  make DESTDIR=${OUTPUT} install
  popd

  # build eudev
  git clone https://github.com/systemd/systemd.git
  git clone -b v3.2.14 https://github.com/eudev-project/eudev.git
  cp -vf ./systemd/hwdb.d/*.ids ./systemd/hwdb.d/*.hwdb ./eudev/hwdb/
  pushd eudev
  export PKG_CONFIG_PATH=${OUTPUT}/lib/pkgconfig
  export PKG_CONFIG_LIBDIR=${OUTPUT}/lib
  sed -i "s|/lib/libblkid.la|${OUTPUT}/lib/libblkid.la|g" ${OUTPUT}/lib/libmount.la
  ./autogen.sh
  env CFLAGS="-I${OUTPUT}/include -L${OUTPUT}/lib -lkmod -lmount -lblkid" \
    ./configure CC=${CC} --host=${HOST} --prefix= --sysconfdir=/etc --libdir=/lib --disable-manpages --disable-selinux --disable-mtd_probe --enable-kmod
  env CFLAGS="-I${OUTPUT}/include -L${OUTPUT}/lib -lkmod -lmount -lblkid" \
    make all
  env CFLAGS="-I${OUTPUT}/include -L${OUTPUT}/lib -lkmod -lmount -lblkid" \
    make DESTDIR=${OUTPUT} install
  popd

  rm -Rf ${OUTPUT}/usr ${OUTPUT}/share ${OUTPUT}/include ${OUTPUT}/lib/pkgconfig ${OUTPUT}/lib/*.a ${OUTPUT}/lib/*.la
  ln -sf /bin/kmod ${OUTPUT}/sbin/depmod
  cp -f ${INPUT}/*.rules ${OUTPUT}/lib/udev/rules.d/ || true
}
