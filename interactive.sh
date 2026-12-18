#!/bin/bash
#
# interactive.sh - Launch interactive DOSBox-X session
# ---------------------------------------------------------------------------
# Copyright (C) 2026 Gianpaolo Del Matto (The Phintage Collector)
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# This program is free software, distributed under the terms of
# the GNU General Public License version 3 or any later version.
#
# This program is distributed WITHOUT ANY WARRANTY.
# See the LICENSE file for details.
#

set -u

DOSBOX_BIN=${DOSBOX_BIN:-/Applications/DOSBox-X.app/Contents/MacOS/dosbox-x}

echo Loading interactive DOSBox-X session ...
"${DOSBOX_BIN}" -defaultdir "$(pwd)" -conf "./harness/autoexec-interactive"