#!/bin/bash
#
# test.sh - Run test suite for 3CCFGCLI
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

# ---------------------------------------------------------------------------
# Concurrency lock, shared between build.sh and test.sh.
#
# Rebuilding the sources while a test run is executing the previously built
# binaries produces bogus results. Both scripts therefore serialize on one
# common lock file. This implementation must stay identical in both scripts.
# ---------------------------------------------------------------------------
LOCK_FILE="/tmp/.3CCFG.LOCK"
LOCK_NOTIFY_INTERVAL=15
LOCK_HELD=0
TESTREPORT="harness/testreport.py"

release_lock() {
    if (( LOCK_HELD == 1 )); then
        LOCK_HELD=0
        rm -f "${LOCK_FILE}"
    fi
    return 0
}

acquire_lock() {
    local waited=0
    local owner

    while true; do
        # atomic create, fails if the lock file already exists
        if ( set -o noclobber; echo "$$ $( basename "$0" ) $( date )" > "${LOCK_FILE}" ) 2>/dev/null; then
            LOCK_HELD=1
            trap 'release_lock' EXIT
            trap 'release_lock; exit 130' INT TERM HUP
            return 0
        fi

        # drop a stale lock whose owning process no longer exists
        owner=$( awk 'NR==1 { print $1 }' "${LOCK_FILE}" 2>/dev/null )
        if [ -n "${owner}" ] && ! kill -0 "${owner}" 2>/dev/null; then
            echo "Removing stale lock of no longer running process ${owner} ..."
            rm -f "${LOCK_FILE}"
            continue
        fi

        if (( waited % LOCK_NOTIFY_INTERVAL == 0 )); then
            echo "A concurrent build/test process is still running, waiting for it to complete ..."
        fi

        sleep 1
        waited=$(( waited + 1 ))
    done
}

acquire_lock

DOSBOX_BIN=${DOSBOX_BIN:-/Applications/DOSBox-X.app/Contents/MacOS/dosbox-x}
LOGDIR=${LOGDIR:-./LOGS/TEST}
TEST_LOG="${LOGDIR}/TEST.LOG"
TEST_MK="harness/test/TEST.MK"
ARTIFACT_DIR="${LOGDIR}/ARTIFACT"
SAVE_MAX_BATCH_LINE=128
UV=$(command -v uv 2>/dev/null)

# ---------------------------------------------------------------------------
# Troubleshooting aid: selectively enable/disable individual test steps.
#
# Each step defaults to enabled (1). Set the corresponding variable to 0 to
# skip that step, e.g.: RUN_PIC=0 RUN_PNPBIOS=0 ./test.sh
#
# The canonical step order and fail-fast chaining are unaffected by these
# toggles: skipped steps are simply bypassed, disabled steps do not count
# towards failure, and a failing enabled step still stops all later steps.
# ---------------------------------------------------------------------------
RUN_SMOKE=${RUN_SMOKE:-1}
RUN_SAVECONFIG=${RUN_SAVECONFIG:-1}
RUN_HWLIMIT=${RUN_HWLIMIT:-1}
RUN_PIC=${RUN_PIC:-1}
RUN_PNPBIOS=${RUN_PNPBIOS:-1}


# ensure log directories exist
[ ! -d "${LOGDIR}" ] && mkdir -p "${LOGDIR}"
[ ! -d "${ARTIFACT_DIR}" ] && mkdir -p "${ARTIFACT_DIR}"


# clear TEST.LOG
[ -f ${TEST_LOG} ] && rm ${TEST_LOG}
[ ! -f ${TEST_LOG} ] && touch ${TEST_LOG}


# General Smoke Regression Tests
#
test_smoke() {
  echo Dispatching smoke regression tests to DOSBox-X ...
  "${DOSBOX_BIN}" -defaultdir "$(pwd)" -conf "$( pwd )/harness/test/autoexec-test" > /dev/null 2>&1

  grep -e "Smoke test: run completed" ${TEST_LOG} > /dev/null 2>&1 && return 0 || return 1
}


# Check that the generated RESTORE.BAT file does not exceed the maximum line length limit.
# This is easier to test with AWK than from plain DOS, as DOS has no built-in way to check line lengths.
#
test_saveconfig_line_lengths() {
  local result
  
  echo "SAVECONFIG: inspecting RESTORE.BAT file ..." >> "${TEST_LOG}"

  if [ ! -f "${ARTIFACT_DIR}/RESTORE.BAT" ]; then
    echo "[SAVECONFIG] RESTORE.BAT: file is missing or unreadable" >> "${TEST_LOG}"
    return 1
  fi

  echo "[SC0001]: Max ${SAVE_MAX_BATCH_LINE} byte line length for DOS PSP not exceeded" >> "${TEST_LOG}" 
  result=$(awk '{ if (length > max) max = length } END { print max }' "${ARTIFACT_DIR}/RESTORE.BAT")

  if [ "$result" -gt "$SAVE_MAX_BATCH_LINE" ]; then
    echo "[SC0001] FAILED (max length exceed: ${result} chars found)" >> "${TEST_LOG}"
    return 1
  else
    echo "[SC0001] PASSED" >> "${TEST_LOG}"
  fi

  echo "SAVECONFIG: run completed" >> "${TEST_LOG}"
}


# This is an artificial test to verify that the 3CCFGCLI is capable of
# running with a limited amount of memory.
# It does no additional assertions than that.
#
test_hwlimits() {
  local template="harness/test/autoexec-testhwl.template"

  echo "Running Hardware Limit test ..." >> "${TEST_LOG}"

  # clear old logs - if any ...
  find "${ARTIFACT_DIR}" -maxdepth 1 -type f -name 'HWL*.LOG' -exec rm -f {} \;

  for memkb in 64 128 256; do
    local conf
    local log
    conf=$(mktemp "autoexec-testhwl-${memkb}.XXXXXX")
    log="${ARTIFACT_DIR}/HWL${memkb}.LOG"

    echo "Dispatching resource test with ${memkb} KB memory limit to DOSBox-X ..." >> "${TEST_LOG}"
    echo "[HWL${memkb}] 8086/8088 with ${memkb} KB memory limit" >> "${TEST_LOG}"
    sed "s:__MEMKB__:${memkb}:g" "${template}" > "${conf}"
    "${DOSBOX_BIN}" -defaultdir "$(pwd)" -conf "${conf}" > /dev/null 2>&1
    rm -f "$conf"

    grep -q "HWLIMIT PASS memsizekb=${memkb}" "$log" > /dev/null 2>&1
    if [ $? -eq 0 ]; then
      echo "[HWL${memkb}] PASSED" >> "${TEST_LOG}"
      continue
    fi

    # implicit + silent fail if no PASS found.
    # mimic behaviour of TEST.MK/Borland MAKE;
    # which silently & prematurerly bails on non-zero exit code
    return 1
  done

  echo "Hardware Limit test: run completed" >> "${TEST_LOG}"
}



# This test verifies that 3CCFGCLI can handle single-PIC configurations.
# On a true 8086/8088 system with the original PC/XT bus, there would be
# only one PIC available, thus limitting the allowed IRQ values.
#
test_pic() {
  local conf
  conf=$(mktemp "autoexec-test-pic.XXXXXX")
  local template="harness/test/autoexec-test"

  echo "Running PC Interrupt Controller tests ..." >> "${TEST_LOG}"

  # clear old logs - if any ...
  find "${ARTIFACT_DIR}" -maxdepth 1 -type f -name 'PIC*.LOG' -exec rm -f {} \;

  sed -e "s:CALL TEST:CALL TEST PIC_GATE:g;" -e $'/\\[dosbox\\]/a\\\nenable slave pic = false\\\nenable pc nmi mask = true\\\n' "${template}" > "${conf}"
  echo "Dispatching tests to DOSBox-X ..." >> "${TEST_LOG}"
  "${DOSBOX_BIN}" -defaultdir "$(pwd)" -conf "${conf}" > /dev/null 2>&1
  # FIXME check return code for imminent fail
  rm -f "$conf"


  if grep -q '^\[t9101\] PASSED' "${TEST_LOG}" &&
     grep -q '^\[t9102\] PASSED' "${TEST_LOG}" &&
     grep -q '^\[t9103\] PASSED' "${TEST_LOG}"; then
    echo "PC Interrupt Controller tests: run completed" >> "${TEST_LOG}"
    return 0
  fi

  return 1
}

# This test verifies behaviour with an ISA PnP BIOS actually present.
# The normal smoke regression intentionally runs with isapnpbios = false
# (see autoexec-test); PNP_BIOS_GATE runs separately with isapnpbios = true
# and provides complementary coverage for host dependent PnP behaviour.
#
test_pnp_bios() {
  local conf
  conf=$(mktemp "autoexec-test-pnp-bios.XXXXXX")
  local template="harness/test/autoexec-test"

  echo "Running PnP BIOS tests ..." >> "${TEST_LOG}"

  # Clear only artifacts owned by the PnP BIOS group.
  find "${ARTIFACT_DIR}" -maxdepth 1 -type f -name 'T20*.LOG' -exec rm -f {} \;

  sed -e "s:CALL TEST:CALL TEST PNP_BIOS_GATE:g;" -e "s:isapnpbios = false:isapnpbios = true:g" "${template}" > "${conf}"
  echo "Dispatching tests to DOSBox-X ..." >> "${TEST_LOG}"
  "${DOSBOX_BIN}" -defaultdir "$(pwd)" -conf "${conf}" > /dev/null 2>&1
  rm -f "$conf"

  if grep -q '^\[t9201\] PASSED' "${TEST_LOG}" &&
     grep -q '^\[t9202\] PASSED' "${TEST_LOG}" &&
     grep -q '^\[t9203\] PASSED' "${TEST_LOG}" &&
     grep -q '^\[t9204\] PASSED' "${TEST_LOG}"; then
    echo "PnP BIOS tests: run completed" >> "${TEST_LOG}"
    return 0
  fi

  return 1
}


# formats a step's summary status: SKIPPED if disabled via its RUN_*
# toggle, otherwise SUCCESS/FAILED based on the step's fail flag(s).
step_status() {
  local enabled="$1"
  shift
  local fail_sum=0
  local f

  if [ "${enabled}" != "1" ]; then
    echo SKIPPED
    return 0
  fi

  for f in "$@"; do
    fail_sum=$(( fail_sum + f ))
  done

  (( fail_sum == 0 )) && echo SUCCESS || echo FAILED
}


# Agent doesn't like if there's no output for prolonged time.
# Let's simply tail the log continuosly to the terminal
tail -f ${TEST_LOG} &
TAIL_PID=$!


# Runs a single test step unless it was disabled via its RUN_* toggle.
# A skipped step returns success (0) so the fail-fast chain below keeps
# moving on to the next step; it does not count as a pass or a failure.
#
run_step() {
  local enabled="$1"
  local fn="$2"

  if [ "${enabled}" != "1" ]; then
    echo "${fn}: SKIPPED (disabled via troubleshooting toggle)" >> "${TEST_LOG}"
    return 0
  fi

  "${fn}"
}

# run tests in sequence
# chaining only on successful assertion of previous tests
#
run_step "${RUN_SMOKE}" test_smoke &&
  run_step "${RUN_SAVECONFIG}" test_saveconfig_line_lengths &&
  run_step "${RUN_HWLIMIT}" test_hwlimits &&
  run_step "${RUN_PIC}" test_pic &&
  run_step "${RUN_PNPBIOS}" test_pnp_bios

# render junit xml file if uv is available
#
if [ -n "$UV" ]; then
    echo "Rendering test results as JUnit XML ..." >> "${TEST_LOG}"

    uv run "$TESTREPORT" -f ${TEST_LOG} -m ${TEST_MK} >> "${TEST_LOG}"
else
cat <<EOF | tee >> "${TEST_LOG}"
NOTICE: uv is not currently installed, JUnit rendering not available.
        Please install uv to run the testreport.py script for JUnit rendering.
EOF
fi


# kill tail running in background
kill -INT ${TAIL_PID} 2>&1 >/dev/null


# test summary
#
# assume fail by default, and only clear the fail flags if the tests pass.
SMOKE_FAIL=1
SAVECONFIG_FAIL=1
PIC_FAIL=1
HWLIMIT_FAIL=1
PNP_BIOS_FAIL=1

# run completed usually means success, but there may be exceptions
grep -q '^Smoke test: run completed' "${TEST_LOG}" && SMOKE_FAIL=0
grep -q '^SAVECONFIG: run completed' "${TEST_LOG}" && SAVECONFIG_FAIL=0
grep -q '^Hardware Limit test: run completed' "${TEST_LOG}" && HWLIMIT_FAIL=0
grep -q '^PC Interrupt Controller tests: run completed' "${TEST_LOG}" && PIC_FAIL=0
grep -q '^PnP BIOS tests: run completed' "${TEST_LOG}" && PNP_BIOS_FAIL=0

# steps disabled via a RUN_* troubleshooting toggle were never run, so they
# must not count as failures towards the overall result or exit code.
[ "${RUN_SMOKE}" != "1" ] && SMOKE_FAIL=0
[ "${RUN_SAVECONFIG}" != "1" ] && SAVECONFIG_FAIL=0
[ "${RUN_HWLIMIT}" != "1" ] && HWLIMIT_FAIL=0
[ "${RUN_PIC}" != "1" ] && PIC_FAIL=0
[ "${RUN_PNPBIOS}" != "1" ] && PNP_BIOS_FAIL=0

# Check defined vs. executed tests per test group. A missing pass marker means
# that a test failed or the group stopped before completing.
if [ "${RUN_SMOKE}" = "1" ]; then
  SMOKE_TESTS_DEFINED=$(grep -Ec '^t[0-8][0-9]{3}:' "$TEST_MK")
  SMOKE_TESTS_PASSED=$(grep -Ec '\[t[0-8][0-9]{3}\][[:space:]]PASSED' "$TEST_LOG")
  SMOKE_TESTS_FAILED=$(( SMOKE_TESTS_DEFINED != SMOKE_TESTS_PASSED ))
else
  SMOKE_TESTS_DEFINED=0
  SMOKE_TESTS_PASSED=0
  SMOKE_TESTS_FAILED=0
fi

if [ "${RUN_PIC}" = "1" ]; then
  PIC_TESTS_DEFINED=$(grep -Ec '^t91[0-9]{2}:' "$TEST_MK")
  PIC_TESTS_PASSED=$(grep -Ec '\[t91[0-9]{2}\][[:space:]]PASSED' "$TEST_LOG")
  PIC_TESTS_FAILED=$(( PIC_TESTS_DEFINED != PIC_TESTS_PASSED ))
else
  PIC_TESTS_DEFINED=0
  PIC_TESTS_PASSED=0
  PIC_TESTS_FAILED=0
fi

if [ "${RUN_PNPBIOS}" = "1" ]; then
  PNP_BIOS_TESTS_DEFINED=$(grep -Ec '^t92[0-9]{2}:' "$TEST_MK")
  PNP_BIOS_TESTS_PASSED=$(grep -Ec '\[t92[0-9]{2}\][[:space:]]PASSED' "$TEST_LOG")
  PNP_BIOS_TESTS_FAILED=$(( PNP_BIOS_TESTS_DEFINED != PNP_BIOS_TESTS_PASSED ))
else
  PNP_BIOS_TESTS_DEFINED=0
  PNP_BIOS_TESTS_PASSED=0
  PNP_BIOS_TESTS_FAILED=0
fi

cat <<EOF | tee >> "${TEST_LOG}"

Test summary
============
Smoke Test                   : $( step_status "${RUN_SMOKE}" "${SMOKE_FAIL}" "${SMOKE_TESTS_FAILED}" )
    Defined Tests            : ${SMOKE_TESTS_DEFINED}
    Executed Tests           : ${SMOKE_TESTS_PASSED}
    Failed Tests             : $( [ "${RUN_SMOKE}" != "1" ] && echo N/A || { (( SMOKE_TESTS_FAILED == 0 )) && echo NONE || echo YES; } )
SAVECONFIG Test              : $( step_status "${RUN_SAVECONFIG}" "${SAVECONFIG_FAIL}" )
Hardware Limit Test          : $( step_status "${RUN_HWLIMIT}" "${HWLIMIT_FAIL}" )
PC Interrupt Controller Test : $( step_status "${RUN_PIC}" "${PIC_FAIL}" "${PIC_TESTS_FAILED}" )
    Defined Tests            : ${PIC_TESTS_DEFINED}
    Executed Tests           : ${PIC_TESTS_PASSED}
    Failed Tests             : $( [ "${RUN_PIC}" != "1" ] && echo N/A || { (( PIC_TESTS_FAILED == 0 )) && echo NONE || echo YES; } )
PnP BIOS Test                : $( step_status "${RUN_PNPBIOS}" "${PNP_BIOS_FAIL}" "${PNP_BIOS_TESTS_FAILED}" )
    Defined Tests            : ${PNP_BIOS_TESTS_DEFINED}
    Executed Tests           : ${PNP_BIOS_TESTS_PASSED}
    Failed Tests             : $( [ "${RUN_PNPBIOS}" != "1" ] && echo N/A || { (( PNP_BIOS_TESTS_FAILED == 0 )) && echo NONE || echo YES; } )

Overall result        : $( (( SMOKE_FAIL + SAVECONFIG_FAIL + PIC_FAIL + HWLIMIT_FAIL + PNP_BIOS_FAIL + SMOKE_TESTS_FAILED + PIC_TESTS_FAILED + PNP_BIOS_TESTS_FAILED > 0 )) && echo FAIL || echo PASS )

EOF

# emmit return code based on assertions of the individual tests.
#
exit $(( SMOKE_FAIL + SAVECONFIG_FAIL + PIC_FAIL + HWLIMIT_FAIL + PNP_BIOS_FAIL + SMOKE_TESTS_FAILED + PIC_TESTS_FAILED + PNP_BIOS_TESTS_FAILED > 0 ))
