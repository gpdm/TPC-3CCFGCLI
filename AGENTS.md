# 3CCFG Project Agent Instructions

## 1. Purpose and Sources of Truth

This file defines repository rules for automated coding agents.

It contains only instructions that affect how an agent modifies, builds, tests, and validates this project.

For project behavior, supported commands, implementation scope, usage, and technical background, consult `README.md`.

For current work items and known follow ups, consult GitHub issues.

The changelog is maintained in `CHANGES`.

If this file and `README.md` appear to disagree about implemented project scope, `README.md` is authoritative.

Do not infer desired functionality from the original 3Com utility alone.

Features intentionally omitted by this project must remain omitted unless the task explicitly requests them.

## 2. Scope Discipline

Keep changes focused on the requested task.

Do not perform unrelated refactoring merely because nearby code could also be changed.

Do not silently change established CLI semantics during cleanup, optimization, or maintenance work.

For behavior intended to reproduce the original utility, preserve the compatibility semantics chosen by this project rather than introducing generic best practice behavior that changes compatibility.

Before removing apparently dead code, verify its references across all relevant source files.

Before changing shared constants, EEPROM handling, hardware interface behavior, transaction behavior, or mock record layout, inspect all consumers.

`README.md` is authoritative for which commands, features, and original utility behaviors this project intentionally supports.

## 3. Target and Toolchain Constraints

The production target is 16 bit DOS on 8086 and 8088 class processors.

Assembly source uses TASM IDEAL mode syntax.

Instructions requiring an 80186 or later processor are forbidden.

Do not accidentally introduce newer processor instructions during implementation, cleanup, or optimization.

The normal build produces both hardware implementations:

```text
/dREALHW
/dMOCKHW
```

The corresponding executables are:

```text
OUT/BIN/3CCFGCLI.EXE
OUT/BIN/3CHWMOCK.EXE
```

The test seeder is:

```text
OUT/BIN/3CSEED.EXE
```

File and directory names referenced from inside DOS must remain compatible with DOS 8.3 naming. Host only paths, such as the directory mounted as drive D, do not have this restriction.

## 4. Source Architecture

The principal source responsibilities are:

```text
3CCFGCLI.ASM
    Main CLI implementation.
    Parsing, adapter discovery orchestration, transaction logic,
    configuration handlers, output, and high level policy.

3CHWIF.ASM
    Real hardware backend.
    ISA hardware access and hardware specific primitives.

3CMOCKIF.ASM
    Mock hardware backend.
    Implements the corresponding hardware interface using mock state.

3CSEED.ASM
    Deterministic test fixture utility.
    Creates and modifies mock hardware state used by the test suite.

3C509DEF.INC
    Shared constants and data definitions.
    Includes EEPROM definitions, product definitions, and shared mock layout values.
```

Keep hardware access behind the existing backend boundary.

When changing a generic hardware interface contract, inspect both `3CHWIF.ASM` and `3CMOCKIF.ASM`.

Their implementations may differ internally, but their shared caller contract must remain consistent.

The mock backend should reproduce externally relevant real hardware behavior where practical.

Do not add production behavior merely to make a mock test easier to implement.

Do not introduce nondeterministic behavior into `3CSEED` or the automated tests.

## 5. Build and Validation

### 5.1 When validation is required

Build and test validation is required when the agent modifies code, tests, build files, or any other file that affects produced binaries or automated tests.

Validation is not required when no such files were modified.

Examples include:

1. Source review or analysis without repository modifications.

2. Explanation of existing code.

3. Producing implementation recommendations or prompts.

4. Reviewing changes already supplied by the user without modifying the repository.

5. Documentation only changes.

Do not run `build.sh` or `test.sh` for such tasks unless the user explicitly requests validation.

A previous validation run becomes invalid after any relevant source, test, or build file has changed.

### 5.2 Mandatory validation sequence

When validation is required, perform the following sequence exactly.

1. Review the final changes for accidental or unrelated edits.

2. Run exactly:

```text
./build.sh
```

3. Wait until the command has completely finished.

4. Check the process exit status and the `Build summary` emitted by the script.

5. Only if the build is successful, run exactly:

```text
./test.sh
```

6. Wait until the original test process has completely finished.

7. Check the process exit status and the `Test summary` emitted by the script.

8. Inspect additional logs under `ARTIFACT/` separately when they are relevant to the changed behavior or needed to establish the final result.

9. Report the modification as fully validated only when both build and test validation succeeded.

If `build.sh` fails, do not run `test.sh`.

If a relevant file is changed after the build, run `build.sh` again before running `test.sh`.

Tests run against binaries produced before the latest relevant source change are invalid validation.

### 5.3 Build success criteria

`build.sh` provides both a process exit status and an explicit summary.

A zero exit status indicates that the script reports success.

A nonzero exit status indicates failure.

A normal successful build ends with a summary equivalent to:

```text
Build summary
=============
Build                     : SUCCESS
    Defined Build Steps   : 7
    Completed Build Steps : 7
    Failed Build Steps    : NONE
Warnings                  : 0
Errors                    : 0

Overall result            : PASS
```

For the normal repository build, successful validation requires:

```text
build.sh exit status = 0
Build                = SUCCESS
Defined Build Steps  = Completed Build Steps
Failed Build Steps   = NONE
Warnings             = 0
Errors               = 0
Overall result        = PASS
```

The exact whitespace used to align summary fields is not significant.

A nonzero exit status is always a failed build.

A summary reporting warnings, errors, or an overall result other than `PASS` is also a failed build.

If the exit status and summary disagree, or the expected summary is missing or incomplete, do not assume success.

Inspect the emitted build output and report the inconsistency.

Do not run `test.sh` until the current build has been established as successful.

### 5.4 Test success criteria

`test.sh` provides both a process exit status and an explicit summary.

A zero exit status indicates that the script reports success.

A nonzero exit status indicates failure.

A successful current test run has a summary equivalent to:

```text
Test summary
============
Smoke Test            : SUCCESS
    Defined Tests     : 161
    Executed Tests    : 161
    Failed Tests      : NONE
SAVECONFIG Test       : SUCCESS
Hardware Limit Test   : SUCCESS
PC Interrupt Controller Test : SUCCESS
    Defined Tests     : 3
    Executed Tests    : 3
    Failed Tests      : NONE
PnP BIOS Test          : SUCCESS
    Defined Tests     : 4
    Executed Tests    : 4
    Failed Tests      : NONE

Overall result        : PASS
```

The exact whitespace used to align summary fields is not significant.

The number of defined tests may legitimately change when tests are intentionally added or removed.

Successful validation requires all of the following:

```text
test.sh exit status         = 0
Smoke Test                  = SUCCESS
Defined Tests               = Executed Tests
Failed Tests                = NONE
SAVECONFIG Test             = SUCCESS
Hardware Limit Test         = SUCCESS
PC Interrupt Controller Test = SUCCESS
PnP BIOS Test               = SUCCESS
Overall result              = PASS
```

The hardware limit phase must complete normally, including successful checks for 64 KB, 128 KB, and 256 KB memory limits.

A nonzero exit status is always failed validation.

Any failed test, incomplete test count, failed test phase, failed hardware limit check, or overall result other than `PASS` is failed validation.

If the exit status and summary disagree, or the expected summary is missing or incomplete, do not assume success.

Inspect the emitted test output and relevant logs to determine what happened, then report the inconsistency.

### 5.5 Script invocation rules

`build.sh` and `test.sh` must always be executed as bare standalone commands.

The complete shell command used to invoke them must be exactly:

```text
./build.sh
```

or:

```text
./test.sh
```

Nothing may be appended, prepended, chained, wrapped, redirected, piped, or combined with either command.

In particular, do not:

1. Append another command using a shell separator.

2. Add conditional command execution.

3. Pipe script output into another program.

4. Redirect script output.

5. Capture the script exit status into a shell variable.

6. Wrap the script using `sh`, `bash`, a subshell, or another helper.

7. Combine script execution with cleanup, log inspection, or status reporting.

Forbidden examples include:

```text
./test.sh; echo $?
```

```text
./test.sh && cat LOGS/TEST/TEST.LOG
```

```text
./test.sh | tee output.log
```

```text
./test.sh; ret=$?; cat LOGS/TEST/TEST.LOG; exit $ret
```

```text
./build.sh; cat LOGS/BUILD/BUILD.LOG
```

Run each script by itself and wait for it to finish.

Any later inspection must use a separate command or tool call.

Do not prepend speculative cleanup commands such as `rm`, `find`, or cache removal.

The test infrastructure performs its own required cleanup.

If stale state is suspected, investigate the cause rather than changing the normal validation invocation.

### 5.5.1 Exception to Script invocation rules

`test.sh` support specific environment vars, which are useful for debugging of the test harness.

You are not allowed to use this by yourself unless you ask for specific permission, or are specifically instructed to do so by the operator.

Currently implemented vars for enabling or disabling specific tests include:

`RUN_SMOKE`
`RUN_SAVECONFIG`
`RUN_HWLIMIT`
`RUN_PIC`
`RUN_PNPBIOS`

Without vars, all regression tests are run by default.

Disabling selected tests mnay be reqired to debug specific parts of the test harness only, e.g. for issues with the DOSBox-X environment.

A debugging invocation may look like this:

```text
RUN_SMOKE=0 RUN_SAVECONFIG=0 RUN_HWLIMIT=0 RUN_PIC=1 RUN_PNPBIOS=0 ./test.sh
```

### 5.6 Log handling

`build.sh` emits the contents of `LOGS/BUILD/BUILD.LOG` as part of its normal output.

`test.sh` emits the contents of `LOGS/TEST/TEST.LOG` as part of its normal output.

Do not dump or `cat` either main log again merely to duplicate output already emitted by the corresponding script.

Use the emitted summaries as the primary concise validation result.

Inspect the preceding emitted log content when the summary indicates a failure, when the summary is incomplete or inconsistent, or when details are needed to diagnose a problem.

Additional regression logs under `LOGS/TEST/ARTIFACT/` must be inspected separately when they are relevant to the changed functionality or necessary to establish the validation result.

Do not treat the process exit status alone as proof of complete validation.

Successful validation requires a successful exit status and a complete successful summary without contradictory evidence in the corresponding output or relevant artifacts.

### 5.7 Long running tests

A complete `test.sh` run may take more than 120 seconds and may exceed the default timeout of an execution tool.

Use an execution timeout long enough for the complete test suite whenever possible.

A tool timeout does not mean that the test suite passed, failed, or completed.

If the execution tool returns while the original test process is still running, continue observing that existing process when the environment permits it.

Do not start another `test.sh` merely because the original invocation exceeded a tool timeout.

Do not replace the required bare invocation with additional shell logic intended to work around a timeout.

The test suite uses fail fast behavior.

A run that terminates before all expected phases and hardware limit checks have completed is failed validation, even if every test executed before termination passed.

Never describe a partial test run as successful.

### 5.8 Reporting validation

Never report a modification as fully validated when any of the following is true:

1. The current build failed.

2. Tests were run without a successful build of the current relevant source state.

3. The test process terminated before normal completion.

4. Only an isolated subset of the required suite was run.

5. The test process was still running.

6. The build or test summary was missing, incomplete, contradictory, or reported failure.

7. Required relevant artifact logs were not inspected.

8. Tests used binaries from an earlier relevant source state.

If required validation cannot be completed, state exactly what was performed, what succeeded, what failed, and what remains unvalidated.

## 6. Test Design Rules

Tests in `TEST.MK` are grouped by feature and use numbered test identifiers.

New or changed behavior should normally include appropriate positive and negative coverage.

Each test must explicitly establish its own required mock state at the start of that test, using the appropriate `3CSEED` operation, rather than depend on state left behind by a preceding test.

Tests use explicit `3CSEED` state to remain deterministic.

A test must not rely on a following test to seed the state it needs, and must not depend on state left behind by an unrelated preceding test.

A test does not need to reset or restore mock state at its own end merely for the sake of the next test. Do not add a trailing `3CSEED` call whose only purpose is to leave a defined state for a later test; instead, have that later test establish its own prerequisite state at its own start.

The complete `3CSEED` command reference is documented in `README.md`.

Do not weaken an existing assertion merely to make a changed implementation pass unless the expected behavior itself is intentionally being changed.

## 7. DOS Toolchain Constraints in `TEST.MK` and `MAKEFILE`

Borland MAKE and the DOS command interpreter running under DOSBox-X impose real-mode DOS limits that do not exist on the host shell. Recipe lines that look correct by ordinary shell standards can still fail inside DOS.

DOS command lines (the PSP command tail) are limited to 128 bytes. This limit applies per invoked command line, including the expanded text of the command itself and any redirection targets, not merely to arguments a human would count.

A `MAKE` recipe line such as `@echo ... >> TEST.LOG` or a long `FIND "..." file > NUL` can silently exceed this limit. When it does, `MAKE` fails immediately with `Fatal: Command arguments too long` before running or logging anything for that target. No banner, partial log, or partial output is produced for the failing target; the run simply stops after the last target that completed successfully.

If a `test.sh` run stops emitting further `[tNNNN]` banners partway through with no error visibly tied to a specific test, first investigate it as a normal regression, the same as any other failed or missing test output. A genuine code or test-logic regression is the far more common cause and should remain the default assumption.

Only if that investigation finds no plausible regression in the next target's own logic, also consider a command-tail-length failure in that target's recipe lines as a possible cause. Check the length of `@echo` banners and `FIND` assertion lines in that case.

Keep `TEST.MK` recipe lines well under the ~128 byte limit. Prefer shorter `@echo` banner text over descriptive completeness.

DOS `FIND` treats a `/` character in its search string as a switch introducer, not as literal text. A `FIND "/SOMETHING" file` style assertion is parsed incorrectly. Do not include a `FIND` search string with `/`; rephrase the assertion text or search on a substring that does not include a `/`.

## 8. Line Ending Requirements

DOS source files, build files and distribution documentation use CRLF line endings in the working tree:

```text
SRC/*.ASM
SRC/*.INC
SRC/*.TXT
*.BAT
*.MK
MAKEFILE
```

This is enforced by `.gitattributes`.

Do not manually normalize these files to LF.

Python scripts, shell scripts and Markdown documentation use LF.

If another DOS consumed file type is introduced and requires CRLF, update `.gitattributes` accordingly.