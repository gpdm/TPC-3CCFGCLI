#!/usr/bin/env python3
#
# JUnit test report generator
#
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


import argparse
import re
import sys
from datetime import datetime
from pathlib import Path


# global init ars
args = None




# a bunch of regexes to match the line format
# emitted by test.sh and the .MK files
#
# TEST.MK defines symbolic test groups, optional group headers,
# and the individual test cases:
#
# (Group)    IRQ_CHANGE: t02xx t0201 t0202 t0203
#
# (Header)   t02xx:
#                @echo [t02xx] IRQ_CHANGE: Verify IRQ change behaviour ... >> $(TESTLOG)
#
# (testcase)  t0201:
#                @echo [t0201] Testing CONFIGURE /INT transition ... >> $(TESTLOG)
#
# possible formats currelty used for test cases:
#
# t0000 (main tests in TEST.MK)
# HWL00 (hardware limit test in test.sh)*
# SC0000 (script output test in test.sh)*
# HWCR0000 (Hardware Compliance Test - Read Tests)
# HWCW0000 (Hardware Compliance Test - Write Tests)
#
# *) these are defined as dummy targets in TEST.MK, but only to keep the parser below happy.
#
TARGET_RE = re.compile(
    r"^([A-Za-z0-9_.%/+@\x2D]+)\s*:(?!=)\s*(.*)$"
)

MAKE_INCLUDE_RE = re.compile(
    r'^\s*!include\s+(?:"([^"]+)"|([^\s#]+))\s*$',
    re.IGNORECASE,
)

HWC_TAG_ECHO_RE = re.compile(
    r"^\s*@?echo\s+\[\$\(HWC_TAG\)([0-9]{2,4}|[0-9]{2}xx)\]"
    r"(?:\.\[([A-Za-z0-9_.%/+@\x2D]+)\])?\s*:?\s*"
    r"(.+?)(?=\s*>>|\s*$)(?:\s*>>.*)?\s*$",
    re.IGNORECASE,
)

TARGET_ID_RE = re.compile(
    r"^([A-Za-z]{1,5})([0-9]{2,4}|[0-9]{1,2}xx)$",
    re.IGNORECASE,
)

TEST_HEADER_RE = re.compile(
    r"^[A-Za-z]{1,5}[0-9]{1,2}xx$",
    re.IGNORECASE,
)

TEST_CASE_RE = re.compile(
    r"^[A-Za-z]{1,5}[0-9]{2,4}$",
    re.IGNORECASE,
)

REPORT_GROUP_RE = re.compile(
    r"^[A-Z][A-Z0-9_]*$"
)


# regex to match for this:
# @echo [t02xx] IRQ_CHANGE: Verify IRQ change behaviour ... >> $(TESTLOG)
# but the log redirection handling is the culprit:
# it can be there, or absent, both is valid.
# generally, I don't care if the log redirectionis present.
#
MAKE_TESTLOG_ECHO_RE = re.compile(
    r"^\s*@?echo\s+\[([A-Za-z]{1,5}(?:[0-9]{2,4}|[0-9]{2}xx))\]"
    r"(?:\.\[([A-Za-z0-9_.%/+@\x2D]+)\])?\s*:?\s*"
    r"(.+?)(?=\s*>>|\s*$)(?:\s*>>.*)?\s*$",
    re.IGNORECASE,
)

LOG_PASS_RE = re.compile(
    r"^\[([A-Za-z]{1,5}[0-9]{2,4})\]"
    r"(?:\.\[[A-Za-z0-9_.%/+@\x2D]+\])?\s+PASSED\s*$",
    re.IGNORECASE,
)

NONFAIL_STATUSES = {
    "DISABLED",
    "NOT IMPLEMENTED",
    "NOT SUPPORTED",
    "NOT APPLICABLE",
}

LOG_NONFAIL_RE = re.compile(
    r"^\[([A-Za-z]{1,5}[0-9]{2,4})\]"
    r"(?:\.\[[A-Za-z0-9_.%/+@\x2D]+\])?\s+"
    r"(DISABLED|NOT IMPLEMENTED|NOT SUPPORTED|NOT APPLICABLE)\s*$",
    re.IGNORECASE,
)

LOG_TEST_RE = re.compile(
    r"^\[([A-Za-z]{1,5}[0-9]{2,4})\]"
    r"(?:\.\[[A-Za-z0-9_.%/+@\x2D]+\])?\s*:?\s*"
    r"(?!PASSED\s*$)(.+?)\s*$",
    re.IGNORECASE,
)

LOG_HEADER_RE = re.compile(
    r"^\[([A-Za-z]{1,5}[0-9]{1,2}xx)\]\s*:?\s*(.*?)\s*$",
    re.IGNORECASE,
)


class ReportError(Exception):
    pass


# sanitize the input args
def parse_arguments():
    parser = argparse.ArgumentParser(
        description="Generate a JUnit report from test output."
    )

    parser.add_argument(
        "-f",
        dest="logfile",
        type=Path,
        required=True,
        metavar="LOGFILE.LOG",
        help="The logfile to analyze, e.g. ./LOGS/TEST/TEST.LOG",
    )

    parser.add_argument(
        "-m",
        dest="makefile",
        type=Path,
        required=True,
        metavar="FILE.MK",
        help="The .MK file containing the test definitions, e.g. ./TEST.MK",
    )

    parser.add_argument(
        "-verbose",
        dest="verbose",
        action="store_true",
        help="Enable verbose report output"
    )

    parser.add_argument(
        "-debug",
        dest="debug",
        action="store_true",
        help="Enable parser debug output"
    )

    return parser.parse_args()


# sanitize the input paths and return the
# JUnit file path
def validate_paths(logfile, makefile):
    if not logfile.is_file():
        raise ValueError(
            f"Log file is not a regular file: {logfile}"
        )

    if not makefile.is_file():
        raise ValueError(
            f"Makefile is not a regular file: {makefile}"
        )

    log_dir = logfile.parent
    artifact_dir = log_dir / "ARTIFACT"

    if not artifact_dir.is_dir():
        raise ValueError(
            f"ARTIFACT is not a directory: {artifact_dir}"
        )

    junit_file = log_dir / f"{logfile.stem}.JUNIT.XML"

    return log_dir, artifact_dir, junit_file


# get source of truth from the .MK file
# Parse the .MK file and extract the test targets and their metadata.
#
# It's a bit ugly, as I have to deal with the .MK format which puts
# the description in the echo line after the target declaration.
# Maybe I should use a proper comment format in the .MK file.
#
# But then again, I'd blow up TEST.MK for duplicated stuff? Nah!
#
# So this is what's parses here:
#
#   HWL00xx:
#      @echo [HWL00xx] Verify 3CCFGCLI startup with RAM and CPU ARCH constraints
#
#   HWL64:
#      @echo [HWL64] 8086/8088 with 64 KB memory limit
#
#
def load_makefile_lines(makefile, seen=None):
    if seen is None:
        seen = set()

    makefile = makefile.resolve()

    if makefile in seen:
        return []

    seen.add(makefile)

    lines = makefile.read_text(
        encoding="utf-8",
        errors="replace",
    ).splitlines()

    expanded = []

    for line in lines:
        include_match = MAKE_INCLUDE_RE.match(line)

        if not include_match:
            expanded.append(line)
            continue

        include_name = include_match.group(1) or include_match.group(2)
        include_file = makefile.parent / include_name

        if not include_file.is_file():
            raise FileNotFoundError(
                f"Included Makefile does not exist: {include_file}"
            )

        expanded.extend(load_makefile_lines(include_file, seen))

    return expanded


def target_echo_matches(current_target, numeric_id, subtest):
    match = re.match(
        r"^[A-Za-z]{1,5}([0-9]{2,4}|[0-9]{1,2}xx)"
        r"(?:-([A-Za-z0-9_.%/+@\x2D]+))?$",
        current_target,
        re.IGNORECASE,
    )

    if not match:
        return False

    target_numeric = match.group(1).lower()
    target_subtest = match.group(2)

    if target_numeric != numeric_id.lower():
        return False

    if subtest is None:
        return target_subtest is None

    return (target_subtest or "").lower() == subtest.lower()


def load_makefile(makefile):
    targets = {}
    lines = load_makefile_lines(makefile)

    for line in lines:
        match = TARGET_RE.match(line)

        if not match:
            continue

        label = match.group(1)
        prerequisites = match.group(2)
        prerequisites = prerequisites.split("#", 1)[0].split()

        targets[label] = {
            "prerequisites": prerequisites,
            "description": None,
        }

    current_target = None

    for line in lines:
        target_match = TARGET_RE.match(line)

        if target_match:
            current_target = target_match.group(1)
            continue

        if current_target is None:
            continue

        echo_match = MAKE_TESTLOG_ECHO_RE.search(line)

        if echo_match:
            message_id = echo_match.group(1).lower()
            subtest = echo_match.group(2)
            message = echo_match.group(3).strip()

            source_target = message_id

            if subtest:
                source_target = f"{message_id}-{subtest.lower()}"

            if (
                source_target == current_target.lower()
                and message.upper() != "PASSED"
                and targets[current_target]["description"] is None
            ):
                targets[current_target]["description"] = message

            continue

        hwc_echo_match = HWC_TAG_ECHO_RE.search(line)

        if not hwc_echo_match:
            continue

        numeric_id = hwc_echo_match.group(1)
        subtest = hwc_echo_match.group(2)
        message = hwc_echo_match.group(3).strip()

        if (
            target_echo_matches(current_target, numeric_id, subtest)
            and message.upper() != "PASSED"
            and targets[current_target]["description"] is None
        ):
            targets[current_target]["description"] = message

    return targets


# build test groups from the parsed targets.
def build_test_groups(targets):
    groups = []

    for label, target in targets.items():
        header = None
        tests = []
        invalid = False

        for prerequisite in target["prerequisites"]:
            if TEST_HEADER_RE.match(prerequisite):
                header = prerequisite
            elif TEST_CASE_RE.match(prerequisite):
                tests.append(prerequisite)
            else:
                invalid = True
                break

        #
        # A report group consists exclusively of a header and test cases.
        #
        if invalid or header is None or not tests:
            continue

        groups.append({
            "name": label,
            "header": header,
            "header_target": header,
            "tests": tests,
            "test_targets": {test_id.lower(): test_id for test_id in tests},
        })

    return groups


# read the log file to get the test results
def parse_logfile(logfile):
    started = {}
    passed = set()
    nonfails = {}
    headers = {}

    with logfile.open(
        "r",
        encoding="utf-8",
        errors="replace",
    ) as file:
        for line_number, line in enumerate(file, start=1):
            line = line.rstrip("\r\n")

            header_match = LOG_HEADER_RE.match(line)

            if header_match:
                header_id = header_match.group(1).lower()
                headers[header_id] = header_match.group(2).strip()
                continue

            pass_match = LOG_PASS_RE.match(line)

            if pass_match:
                passed.add(pass_match.group(1).lower())
                continue

            nonfail_match = LOG_NONFAIL_RE.match(line)

            if nonfail_match:
                test_id = nonfail_match.group(1).lower()
                nonfails[test_id] = nonfail_match.group(2).upper()
                continue

            test_match = LOG_TEST_RE.match(line)

            if test_match:
                test_id = test_match.group(1).lower()
                message = test_match.group(2).strip()

                if message.upper() != "PASSED":
                    started.setdefault(
                        test_id,
                        {
                            "line": line_number,
                            "description": message,
                        },
                    )

    return started, passed, nonfails, headers


def split_target_id(value):
    match = TARGET_ID_RE.match(value)

    if not match:
        return None

    return match.group(1).lower(), match.group(2).lower()


def resolve_group_ids(group, external_tag, header_description=None):
    header_parts = split_target_id(group["header_target"])

    if header_parts is None:
        return group

    internal_prefix, header_suffix = header_parts
    resolved = dict(group)
    resolved["header"] = f"{external_tag}{header_suffix}"

    if header_description:
        resolved["description"] = header_description

    resolved_tests = []
    test_targets = {}

    for target_name in group["tests"]:
        test_parts = split_target_id(target_name)
        report_id = target_name.lower()

        if test_parts is not None:
            test_prefix, test_suffix = test_parts

            if test_prefix == internal_prefix:
                report_id = f"{external_tag}{test_suffix}"

        resolved_tests.append(report_id)
        test_targets[report_id] = target_name

    resolved["tests"] = resolved_tests
    resolved["test_targets"] = test_targets

    return resolved


def select_active_groups(groups, headers):
    # Most makefiles describe one complete test plan and all parsed groups
    # belong to that run. TEST.MK is one example, some tests are emitted by
    # test.sh itself and therefore do not necessarily emit their group header.
    #
    # The HWC makefiles define neutral shared target names in HWCLIB.MK.
    # Their externally visible IDs are emitted through HWC_TAG and therefore
    # differ from the internal target names. The group name and log header
    # identify which external HWC namespace was active.
    multi_groups = [
        group
        for group in groups
        if group["name"].upper().endswith("_MULTI")
    ]

    if not multi_groups:
        return groups

    selected = list(groups)

    for multi_group in multi_groups:
        family_prefix = multi_group["name"].rsplit("_", 1)[0].upper()
        family = [
            group
            for group in groups
            if group["name"].upper().startswith(f"{family_prefix}_")
        ]
        active_family = []

        for group in family:
            header_parts = split_target_id(group["header_target"])

            if header_parts is None:
                continue

            _, header_suffix = header_parts
            external_tag = family_prefix.lower()

            if group["name"].upper().endswith("_MULTI"):
                external_tag += "m"

            expected_header = f"{external_tag}{header_suffix}"

            if expected_header in headers:
                active_family.append(
                    resolve_group_ids(
                        group,
                        external_tag,
                        headers.get(expected_header),
                    )
                )

        if not active_family:
            raise ReportError(
                f"No active {family_prefix} Makefile test group header found in log"
            )

        if len(active_family) > 1:
            raise ReportError(
                f"Multiple active {family_prefix} Makefile test group headers found in log: "
                + ", ".join(group["header"] for group in active_family)
            )

        active_group = active_family[0]
        selected = [
            group
            for group in selected
            if group not in family
        ]
        selected.append(active_group)

    return selected


# classiy the results retrieved from the log
#
# Mind fail-fast behavior when interpreting the log, error during a testcase
# won't yield a FAILED marker, but just abort the entire MAKE run.
#
# Example:
#
#   [t0201]: Testing ...
#   [t0201] PASSED
#   [t0202]: Testing ...
#                 <execution stops here>
#.  ( no FAILED marker - T0202 FAIL is implicit by absence of MARKER )
#
# In this case:
#
#   t0201 = PASS
#   t0202 = FAIL
#   everything that follows = SKIPPED
#
def classify_results(groups, started, passed, nonfails):
    planned = [
        test_id.lower()
        for group in groups
        for test_id in group["tests"]
    ]

    planned_set = set(planned)
    unknown_passed = sorted(passed - planned_set)
    unknown_nonfails = sorted(set(nonfails) - planned_set)

    if unknown_passed:
        raise ReportError(
            "Log contains PASS results for tests not present in the "
            "active Makefile test groups: "
            + ", ".join(unknown_passed)
        )

    if unknown_nonfails:
        raise ReportError(
            "Log contains non-fail results for tests not present in the "
            "active Makefile test groups: "
            + ", ".join(unknown_nonfails)
        )

    conflicting = sorted(passed & set(nonfails))

    if conflicting:
        raise ReportError(
            "Log contains conflicting PASS and non-fail results for: "
            + ", ".join(conflicting)
        )

    completed = passed | set(nonfails)
    first_missing_index = None

    for index, test_id in enumerate(planned):
        if test_id not in completed:
            first_missing_index = index
            break

    results = {}
    failed_test = None

    if first_missing_index is None:
        for test_id in planned:
            if test_id in passed:
                results[test_id] = "PASS"
            else:
                results[test_id] = nonfails[test_id]

        return results, failed_test

    failed_test = planned[first_missing_index]

    later_completed = [
        test_id
        for test_id in planned[first_missing_index + 1:]
        if test_id in completed
    ]

    # gah .... basically should never happen
    # but I had some - prefixed calls from earlier trials,
    # maybe good to leep in as safeguard anyway.
    if later_completed:
        raise ReportError(
            f"Fail fast log is inconsistent: {failed_test} has no result "
            "marker, but later tests completed: "
            + ", ".join(later_completed)
        )

    for index, test_id in enumerate(planned):
        if index < first_missing_index:
            if test_id in passed:
                results[test_id] = "PASS"
            else:
                results[test_id] = nonfails[test_id]
        elif index == first_missing_index:
            results[test_id] = "FAIL"
        else:
            results[test_id] = "SKIPPED"

    return results, failed_test


# helper: add group description
def clean_group_description(group_name, description):
    if not description:
        return None

    prefix = f"{group_name}:"

    if description.lower().startswith(prefix.lower()):
        return description[len(prefix):].strip()

    return description

# helper: add test property
def add_testcase_property(case, Properties, Property, name, value):
    properties = case.child(Properties)

    if properties is None:
        properties = Properties()
        case.append(properties)

    properties.add_property(Property(name, value))


# This is the report builder for JUnit XML
#
# after normaling definitions form the .MK file
# and reading actual results from the logs,
# it now builds the XML file.
#
def build_junit_report(
    junit_file,
    artifact_dir,
    targets,
    groups,
    started,
    results,
    failed_test,
):
    # FIXME: I should move this up to init so it catches right at the start
    try:
        from junitparser import (
            Failure,
            JUnitXml,
            Properties,
            Property,
            Skipped,
            TestCase,
            TestSuite,
        )
    except ImportError as error:
        raise ReportError(
            "Python package 'junitparser' is required. "
            "Install it with: python3 -m pip install junitparser"
        ) from error

    report_timestamp = datetime.now().astimezone().isoformat(timespec="microseconds")
    xml = JUnitXml(f"3CCFGCLI Test Results {report_timestamp}")

    for group in groups:
        group_name = group["name"]
        header_id = group["header"]
        header_target_name = group.get("header_target", header_id)
        header_target = targets.get(header_target_name, {})

        group_description = group.get("description")

        if not group_description:
            group_description = clean_group_description(
                group_name,
                header_target.get("description"),
            )

        suite_name = group_name

        if group_description:
            suite_name = f"{group_name}: {group_description}"

        suite = TestSuite(suite_name)
        suite.add_property("header_id", header_id)

        if group_description:
            suite.add_property(
                "description",
                group_description,
            )

        for raw_test_id in group["tests"]:
            test_id = raw_test_id.lower()
            target_name = group.get("test_targets", {}).get(
                test_id,
                raw_test_id,
            )
            target = targets.get(target_name)

            if target is None:
                target = targets.get(target_name.lower())

            if target is None:
                raise ReportError(
                    f"Test target is missing from Makefile: {target_name}"
                )


            if test_id in started:
                description = started[test_id]["description"]
            else:
                description = target.get("description")

            # FIXME remove this once the description handling is finalized
            #description = target.get("description")

            #if not description and test_id in started:
            #    description = started[test_id]["description"]

            if not description:
                description = "No test description available"

            case_name = f"{test_id}: {description}"

            case = TestCase(
                case_name,
                classname=group_name,
            )

            add_testcase_property(
                case,
                Properties,
                Property,
                "description",
                description,
            )

            # Per-test artefacts follow the case ID by convention:
            #
            #   t0707  -> ARTIFACT/T0707.LOG
            #   HWL64  -> ARTIFACT/HWL64.LOG
            #
            # Artefact files do usually exist, but not every test produces one.
            # Also it may be missing due to test-case failure.
            #
            # Either way, I'll only add it the file exists.
            #
            artifact_file = artifact_dir / f"{test_id.upper()}.LOG"

            if artifact_file.is_file():
                add_testcase_property(
                    case,
                    Properties,
                    Property,
                    "artifact",
                    f"ARTIFACT/{artifact_file.name}",
                )

            status = results[test_id]

            if status == "FAIL":
                failure = Failure(
                    "PASSED marker missing",
                    "assertion",
                )

                if test_id in started:
                    failure.text = (
                        f"{test_id} started at line "
                        f"{started[test_id]['line']} of the test log, "
                        "but no PASSED marker was emitted."
                    )
                else:
                    failure.text = (
                        f"{test_id} is the first planned test without "
                        "a PASSED marker."
                    )

                case.result = [failure]

            elif status == "SKIPPED":
                case.result = [
                    Skipped(
                        f"Not executed because {failed_test} failed"
                    )
                ]

            elif status in NONFAIL_STATUSES:
                case.result = [Skipped(status)]

            suite.add_testcase(case)

        suite.update_statistics()
        xml.add_testsuite(suite)

    xml.update_statistics()
    xml.write(junit_file, pretty=True)


# verbose diagnostics for parsed/selected MAKE groups
def print_makefile_debug(targets, groups, title):
    print()
    print(title)
    print("=" * len(title))
    print()

    if not groups:
        print("  <none>")
        print()
        return

    for group in groups:
        header = group["header"]
        header_target_name = group.get("header_target", header)
        group_target = targets.get(group["name"], {})
        header_target = targets.get(header_target_name, {})

        description = group.get("description")

        if not description:
            description = clean_group_description(
                group["name"],
                header_target.get("description"),
            )

        print(f"{group['name']}:")
        print(f"  target      : {group['name']}")
        print(
            f"  prerequisites: "
            f"{' '.join(group_target.get('prerequisites', []))}"
        )
        print(f"  header      : {header}")

        if header_target_name.lower() != header.lower():
            print(f"  header target: {header_target_name}")

        print(f"  description : {description}")
        print(f"  tests       : {' '.join(group['tests'])}")
        print()


def print_log_debug(headers, started, passed, nonfails):
    print("Log parser state")
    print("================")
    print()
    print(f"  headers     : {' '.join(sorted(headers)) or '<none>'}")
    print(f"  started     : {' '.join(sorted(started)) or '<none>'}")
    print(f"  passed      : {' '.join(sorted(passed)) or '<none>'}")

    if nonfails:
        values = " ".join(
            f"{test_id}={status}"
            for test_id, status in sorted(nonfails.items())
        )
    else:
        values = "<none>"

    print(f"  non-fail    : {values}")
    print()


# and some debug header for the results
def print_result_debug(groups, targets, started, results):
    print("Test results")
    print("============")
    print()

    for group in groups:
        print(group["name"])

        for test_id in group["tests"]:
            normalized_id = test_id.lower()
            target_name = group.get("test_targets", {}).get(
                normalized_id,
                test_id,
            )

            if normalized_id in started:
                description = started[normalized_id]["description"]
            else:
                description = targets[target_name].get("description") or ""

            print(
                f"  {test_id}: {results[normalized_id]}: "
                f"{description}"
            )

        print()



# ###################################
# main()
# ###################################
#
def main():
    global args
    args = parse_arguments()

    try:
        log_dir, artifact_dir, junit_file = validate_paths(
            args.logfile,
            args.makefile,
        )

        targets = load_makefile(args.makefile)
        groups = build_test_groups(targets)
        started, passed, nonfails, headers = parse_logfile(args.logfile)

        if args.debug:
            print_makefile_debug(
                targets,
                groups,
                "Parsed MAKE test groups",
            )
            print_log_debug(headers, started, passed, nonfails)

        groups = select_active_groups(groups, headers)

        if args.debug:
            print_makefile_debug(
                targets,
                groups,
                "Active MAKE test groups",
            )
            sys.stdout.flush()

        results, failed_test = classify_results(
            groups,
            started,
            passed,
            nonfails,
        )

        build_junit_report(
            junit_file,
            artifact_dir,
            targets,
            groups,
            started,
            results,
            failed_test,
        )

    except (
        FileNotFoundError,
        ValueError,
        ReportError,
    ) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1

    passed_count = sum(
        status == "PASS"
        for status in results.values()
    )
    failed_count = sum(
        status == "FAIL"
        for status in results.values()
    )
    skipped_count = sum(
        status == "SKIPPED" or status in NONFAIL_STATUSES
        for status in results.values()
    )

    if args.verbose:
        print(f"Log file       : {args.logfile}")
        print(f"Log directory  : {log_dir}")
        print(f"Artifact dir   : {artifact_dir}")
        print(f"Makefile       : {args.makefile}")
        print(f"JUnit file     : {junit_file}")
        print()
        print("Report summary")
        print("==============")
        print()
        print(f"Active groups  : {len(groups)}")
        print(f"Tests defined  : {len(results)}")
        print(f"Tests passed   : {passed_count}")
        print(f"Tests failed   : {failed_count}")
        print(f"Tests skipped  : {skipped_count}")
        print()

        print_result_debug(groups, targets, started, results)

    print(f"JUnit report written: {junit_file}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
