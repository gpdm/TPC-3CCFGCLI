#!/usr/bin/env bash
#
# Create HWC Floppy Images
#
# Copyright (C) 2026 Gianpaolo Del Matto (The Phintage Collector)
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# This program is free software, distributed under the terms of
# the GNU General Public License version 3 or any later version.
#
# This program is distributed WITHOUT ANY WARRANTY.
# See the LICENSE file for details.

set -euo pipefail

die()
{
    echo "ERROR: $*" >&2
    exit 1
}

# Check dependencies

for tool in mcopy mformat curl
do
    command -v "$tool" >/dev/null 2>&1 ||
        die "Missing command: $tool"
done

for file in \
    DOSUTILS/TASM2/MAKE.EXE \
    DOSUTILS/STUFFIT/STUFFIT.COM \
    DOSUTILS/CHKMEM/CHKMEM.COM \
    OUT/BIN/3CCFGCLI.EXE
do
    [ -f "$file" ] || die "Missing file: $file\nCheck README.md for further details"
done

# Download original 3Com utility
curl -fL \
    https://archive.org/download/3C5X9CFG/3.2/3C5X9CFG.EXE \
    -o OUT/3C5X9CFG.EXE

# Create FAT12 floppy image
create_image()
{
    local image="$1"
    local sectors="$2"
    local format_kb="$3"

    echo "Creating: $image"

    dd if=/dev/zero of="$image" bs=512 count="$sectors" status=none

    mformat -i "$image" -f "$format_kb" ::

    mcopy -v -s -o -i "$image" \
        OUT/3C5X9CFG.EXE \
        DOSUTILS/TASM2/MAKE.EXE \
        DOSUTILS/STUFFIT/STUFFIT.COM \
        DOSUTILS/CHKMEM/CHKMEM.COM \
        OUT/BIN/3CCFGCLI.EXE \
        harness/hwc/HWCREAD.MK \
        harness/hwc/HWCTEST.BAT \
        harness/hwc/HWCWRITE.MK \
        harness/hwc/HWCLIB.MK \
        ::

    gzip -kf "$image"

    echo "Created: $image"
}

# Main
create_image OUT/HWCTEST_1440K.IMG 2880 1440
create_image OUT/HWCTEST_720K.IMG  1440 720
create_image OUT/HWCTEST_1200K.IMG 2400 1200
create_image OUT/HWCTEST_360K.IMG  720  360

echo
echo "All HWC test images created successfully."