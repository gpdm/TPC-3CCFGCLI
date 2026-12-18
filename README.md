# 3CCFGCLI

[![Build and Test](https://github.com/gpdm/TPC-3CCFGCLI/actions/workflows/build.yml/badge.svg)](https://github.com/gpdm/TPC-3CCFGCLI/actions/workflows/build.yml)
[![Hardware Compliance Tests](https://github.com/gpdm/TPC-3CCFGCLI/actions/workflows/junit-report.yml/badge.svg)](https://github.com/gpdm/TPC-3CCFGCLI/actions/workflows/junit-report.yml)

```text
+-----------------------------------------------------------------------------------+
|                                                                                   |
|  EXPERIMENTAL RELEASE, LIMITED HARDWARE TESTING                                   |
|                                                                                   |
|  3CCFGLI has seen limited hardware testing on real                                |
|  3C509-TP, 3C509B-TP and 3C509B-TPCoax NICs.                                      |
|  Generally, all config verbs are expected to behave correctly at this time.       |
|  BUGS MAY STILL BE PRESENT - USE ENTIRELY AT YOUR OWN RISK.                       |
|                                                                                   |
+-----------------------------------------------------------------------------------+
```

## Overview

This project is a compact CLI only reimplementation of the 3Com EtherLink III
configuration utility for early DOS systems, especially 8 bit ISA machines
with 8086 and 8088 class CPUs.

It was created to fill a remaining gap in the effort to make the 3Com
EtherLink III 3C509B useful in original IBM PC, XT, and compatible systems.

The work documented in [3C509B nestor](https://github.com/hackerb9/3C509B-nestor)
demonstrated that the 3C509B itself can operate in an 8 bit ISA slot and
provided an 8086 compatible packet driver. The original 3Com configuration
software was also adapted so that it could run on 8086 and 8088 processors.

That solved the CPU compatibility problem, but not the memory requirement.

The original 3Com EtherLink III Configuration Utility was designed around a
large text mode user interface. Even when invoked from the command line, the
entire program loads into memory, making it impractical on systems with
256 KB of RAM or less.

The usual workaround is to install the card in a newer computer, configure it
there using the original `3C5X9CFG.EXE` or adapted `3CCFG.EXE` utility, and
then move the configured adapter back into the target system.

`3CCFGCLI` was created to remove that limitation.

Rather than attempting to strip down the original program, it is a purpose
built reimplementation based on analysis of the original 3Com
`3C5X9CFG.EXE` v3.2. It retains the configuration functionality needed for
ISA EtherLink III adapters while deliberately omitting the text mode interface
and other unnecessary functionality.

The implementation history, reverse engineering approach, design decisions,
and validation methodology behind `3CCFGCLI` are documented separately in
[docs/](docs/DEVELOPMENT.md).

## Implementation status

Current task notes and open follow ups are tracked as
[GitHub issues](https://github.com/gpdm/TPC-3CCFGCLI/issues).

The implementation currently provides:

* `HELP`
* `LIST`
* `CONFIGURE`
* `SAVECONFIG`, exports a restore batch file for all installed adapters

Supported `CONFIGURE` subverbs include:

* `/ADAPTERNUM`
* `/INT`
* `/IOBASE`
* `/PNP`
* `/FULLDUPLEX`
* `/TR`
* `/XCVR`
* `/MODEM`
* `/OPTIMIZE`
* `/BADDRESS`
* `/BSIZE`

Supported global CLI options, valid with any command verb:

* `/VERBOSE`, new enhancement


## Supported Adapters

3CCFGCLI supports 3Com EtherLink III ISA adapters from the 3C509 family.

Adapter generation is determined from the hardware ASIC revision:

* ASIC Revision 1: 3C509 generation
* ASIC Revision 2 or later: 3C509B generation

The following Product IDs are recognized:

| Product ID | Internal name         | 3C509 | 3C509B | Notes                     |
| ---------- | --------------------- | -------------: | -----: | ------------------------- |
| `9050h`    | `PRODUCT_3C509_TP`    |            Yes |    Yes | Twisted-pair variant      |
| `9150h`    | `PRODUCT_3C509`       |            Yes |    Yes | 3C509 family variant      |
| `9450h`    | `PRODUCT_3C509_COMBO` |            Yes |    Yes | Combo variant             |
| `9550h`    | `PRODUCT_3C509_TPO`   |            Yes |    Yes | TPO variant               |
| `9850h`    | `PRODUCT_3C509_TPC`   |            Yes |    Yes | 3C509B-generation variant |

Support for a Product ID does not imply that every configuration feature is available on every adapter generation.

## Command Support

| Command / Option          | 3C509 | 3C509B | Notes                                                                      |
| ------------------------- | -------------: | -----: | -------------------------------------------------------------------------- |
| `LIST`                    |            Yes |    Yes | Displays detected adapter and configuration information                    |
| `CONFIGURE /ADAPTERNUM:n` |            Yes |    Yes | Selects the adapter to configure                                           |
| `/IOBASE:value`           |            Yes |    Yes | Changes the ISA I/O base address                                           |
| `/INT:value`              |            Yes |    Yes | Changes the IRQ                                                            |
| `/TR:TP`                  |            Yes |    Yes | Selects twisted pair                                                       |
| `/TR:AUI`                 |            Yes |    Yes | Selects AUI                                                                |
| `/TR:COAX`                |            Yes |    Yes | Selects BNC/coax                                                           |
| `/TR:AUTO`                |             No |    Yes | Auto Select is a 3C509B-generation feature                                 |
| `/MODEM:value`            |            Yes |    Yes | Configures maximum interrupt-disable time                                  |
| `/OPTIMIZE:value`         |            Yes |    Yes | Configures software optimization                                           |
| `/FULLDUPLEX:value`       |             No |    Yes | Full Duplex is a 3C509B-generation feature      |
| `/PNP:value`              |             No |    Yes | ISA Plug and Play configuration is supported only on the 3C509B generation |
| `/BADDRESS:value`         |            Yes |    Yes | Boot ROM configuration and restore supported, except on TPO models          |
| `/BSIZE:value`            |            Yes |    Yes | Boot ROM configuration and restore supported, except on TPO models          |
| `SAVECONFIG`              |            Yes |    Yes | Exports supported configuration settings                                   |

### Boot ROM configuration

Boot ROM support includes `LIST`, `CONFIGURE`, and `SAVECONFIG` export and
restore for supported original 3C509 and 3C509B models. Supported sizes are
8K, 16K and 32K, using generation-correct probing. TPO models
(`3C509-TPO` and `3C509B-TPO`) do not support Boot ROM functionality.

On a 3C509B with a PnP BIOS and adapter PnP enabled, an enabled Boot ROM
retains its configured 8, 16, or 32 KB size, but its persistent base selector
is zero and Boot ROM Size Valid (BRSV) is set for PnP resource assignment.
Without a PnP BIOS, or with adapter PnP disabled, an enabled ROM keeps its
explicit ISA address and BRSV is clear. `/BSIZE:DISABLED` clears both ROM
fields and BRSV. The utility detects the BIOS but does not allocate PnP
resources or call its services. When a supported non-TPO 3C509B Boot ROM
configuration changes its effective memory requirement, CONFIGURE also
synchronizes the optional ISA PnP memory descriptor and Logical Device ID
Boot Device flag in EEPROM Resource Data, then updates its stream checksum and
the EEPROM secondary checksums. A configured 32 KB 3C509B ROM uses the same
16 KB host-aperture resource descriptor as a 16 KB ROM.

Switching from a PnP-managed ROM to `/PNP:DISABLED` requires an explicit
`/BADDRESS` and `/BSIZE`; no address is chosen automatically. `LIST` displays
the size of a PnP-managed ROM as awaiting resource assignment.
`SAVECONFIG` refuses to export that state because the existing CONFIGURE
syntax cannot restore the unknown ROM address; use an explicit ROM address
when restoring instead.

Whenever `/BADDRESS` is given explicitly, the requested host memory range is
inspected read-only before the adapter Boot ROM is temporarily mapped there,
and the result is reported, for example:

```text
Memory range D8000-DFFFF appears unused.
```

```text
Memory range C0000-C7FFF appears occupied.
WARNING: Boot ROM mapping may conflict with existing memory.
```

A range consisting entirely of FFh bytes appears unused; any other byte makes
the range appear occupied. This conservative heuristic cannot prove that a
range is free, so the check is purely informational: no memory is written, and
neither result changes Boot ROM validation, staging, or commit behavior. The
check is skipped when the request matches the selected adapter's already active
Boot ROM mapping, because the bytes in that range are the adapter's own ROM.
For `/PNP:ENABLED`, the check covers only the temporary probe address; it
cannot validate the address a PnP BIOS assigns later.


### No 8-Bit Bus Support for 3c509 (ASIC Revision 1)

3CCFGCLI is primarily designed for the 3Com EtherLink III 3C509B ISA (ASIC Revision 2) adapters.

Because the 3C509 and the 3C509B are closely related, the utility also supports the 3C509 family where their hardware and configuration interfaces are compatible.

*This does not change the hardware limitations of the adapters themselves:*
**The 3C509 cannot operate in an 8-bit ISA slot. 8-bit ISA operation requires a 3C509B-generation adapter.**

## Where 3CCFGCLI differs

`3CCFGCLI` intentionally differs from the reference implementation in several
areas, including deliberately omitted functionality and a small number of
extensions.

### Omitted Functionality

The following functionality of the original `3C5X9CFG.EXE` was deliberately
omitted:

* MEWEL based text mode UI
* EISA and MCA support, including the `/SLOT` configuration subverb
* `/LANGUAGE` CLI verb
* `/ECHOSERVER` CLI verb
* `/RUN` CLI verb
* `/LINKBEAT` configuration verb
* `/SYNCREADY` configuration verb
* `/CONFIGPORT` configuration verb

For more details, see [DESIGN DECISIONS](docs/Architecture/DESIGN_DECISIONS.md).

### New /VERBOSE global CLI option

`/VERBOSE` is a new global option handled by the common command parser before
dispatch to the selected command verb. It may therefore be supplied with any
supported command.

Examples:

```text
LIST /VERBOSE
CONFIGURE /VERBOSE /INT:5
SAVECONFIG /VERBOSE
SAVECONFIG /OUTPUTFILE:BACKUP.BAT /VERBOSE
```

It takes no value and may be supplied only once. Duplicate `/VERBOSE`
arguments are rejected.

`/VERBOSE` is intended as a diagnostic aid. For `CONFIGURE`, it prints
additional EEPROM and live register read and write details so transactions can
be traced while investigating hardware behavior, mock state, or parser and
transaction sequencing.

A typical `/VERBOSE` transaction may look like this:

```text
Adapter 1 selected.
BADDRESS parameter accepted. Requested base address: C2000H
BSIZE parameter accepted. Requested size: 8K

Reading current configuration...
Current active IOBASE: 0300
Current live Address Configuration: 0010
Current live Resource Configuration: A000
Memory range C2000-C3FFF appears occupied.
WARNING: Boot ROM mapping may conflict with existing memory.
Boot ROM page 0 header: 55 AA 10 00 00 00 00 00 00 00 00 00 00 00 00 00

Preparing requested configuration...
Prospective active IOBASE: 0300
New live Address Configuration: 0110
New live Resource Configuration: A000

Writing changed EEPROM configuration...
Boot ROM configuration word written.

Updating EEPROM checksum...
EEPROM checksum updated.

Synchronizing live configuration...

Verifying requested configuration...
EEPROM Boot ROM base address verified.
EEPROM Boot ROM size verified.
Live Boot ROM configuration verified.
```

### New SAVECONFIG command verb

`SAVECONFIG [/OUTPUTFILE:file] [/EXECFILE:program]` reads the persistent
configuration of every installed adapter with an active IOBASE and writes a
batch file containing restore commands.

One or more `program CONFIGURE /ADAPTERNUM:N ...` lines are generated for each
adapter as required.

Both options are optional and may appear in either order. Each may be supplied
only once. Duplicate and unknown options are rejected.

`file` defaults to `RESTORE.BAT`. `/OUTPUTFILE:` requires a nonempty value.
The default is used only when the option is omitted entirely.

Examples:

```text
SAVECONFIG
SAVECONFIG /OUTPUTFILE:BACKUP.BAT
SAVECONFIG /EXECFILE:3CCFGCLI.EXE
SAVECONFIG /OUTPUTFILE:BACKUP.BAT /EXECFILE:3CCFGCLI.EXE
SAVECONFIG /EXECFILE:3CCFGCLI.EXE /OUTPUTFILE:BACKUP.BAT
```

`program` defaults to `3CCFGCLI.EXE`.

`/EXECFILE:%1` is the only supported batch placeholder form and is emitted
literally. Other `/EXECFILE` values are interpreted as literal executable
paths. General percent expansion is not supported, and the referenced file
must exist before the restore batch is created.

Restore commands are split dynamically before exceeding the practical
128 byte DOS batch command line limit. The available line budget consists of
the reserved executable length, one separating space, and the generated
`CONFIGURE ...` argument text.

The default executable reserves its actual length. `%1` reserves 64 bytes
because the caller supplies the executable path at runtime. Literal executable
paths reserve their actual supplied length.

`SAVECONFIG` exports only persistent settings supported by the current
implementation and does not modify any adapter.

It can be used to preserve a known configuration and is also used internally
by the standalone hardware conformance tests.

### Enhanced LIST verb

The `LIST` verb extends the original command line output with additional
configuration and status information that would otherwise have been available
through the original text mode interface.

This includes the current Link Status, also known as Link Beat.

Example:

```text
3Com EtherLink III CLI Configuration Program v0.8.2
by The Phintage Collector (Gianpaolo Del Matto)
https://github.com/gpdm/TPC-3CCFGCLI
reimplementation of the original 3Com EtherLink III Configuration Utility v3.2

Host System:
  Interrupt Controllers = 2 PICs
  Plug and Play BIOS = detected

NIC                            NIC
Number                       Description
--------------------------------------------------------------------------
  1    3Com 3C509B-TP: Ethernet Address = 02608C654321
       EtherLink III 16-bit ISA NIC (ASIC Revision 2)
       Connectors = TP, AUI
       Full Duplex Capability = yes
       Plug and Play Capability = yes
              ---
       IOBASE = 0300, IRQ = 10
       Transceiver = on-board TP
       Plug and Play = enabled
       Boot ROM = 32K awaiting PnP resource assignment
       Optimization = DOS
       MODEM Interrupt Disable Time = 25 us
       Full Duplex = disabled
```

## How it works

The implementation is split into several assembly modules.

For a detailed internal architecture reference, including the hardware
backend contract, discovery, state model, CONFIGURE transactions, EEPROM
layout, capability model, the mock hardware model, low level conventions,
testing architecture, and the standing architectural invariants, see
[docs/Architecture/ARCHITECTURE.md](docs/Architecture/ARCHITECTURE.md).

CLI behavior is kept separate from hardware access. Real hardware access and
the equivalent mock interface are exposed through common interfaces, allowing
the same main program logic to operate against either backend.

A mock state seeder is supplied to create deterministic EEPROM and live
register state for automated testing. Each mock adapter record stores its own
ASIC revision byte, exposed to the CLI only through the normal Window 4
Network Diagnostic register (bits 5:1), the same path real hardware uses. The
mock state file format is v4.

| File                         | Explanation                                                                                   |
| ---------------------------- | --------------------------------------------------------------------------------------------- |
| [SRC/3CCFGCLI.ASM](SRC/3CCFGCLI.ASM) | Reduced scope CLI reimplementation.                                                           |
| [SRC/3CHWIF.ASM](SRC/3CHWIF.ASM)     | Real hardware interface.                                                                      |
| [SRC/3CMOCKIF.ASM](SRC/3CMOCKIF.ASM) | Persistent mock backend for development and tests.                                            |
| [SRC/3CSHIF.ASM](SRC/3CSHIF.ASM)       | Backend-independent NIC algorithms.                                                       |
| [SRC/3CSEED.ASM](SRC/3CSEED.ASM)     | Mock state seeder used to create deterministic test fixtures.                                 |
| [TEST.MK](harness/test/TEST.MK)           | Smoke test suite orchestration.                                                               |
| [TESTHWL.BAT](harness/test/TESTHWL.BAT)   | Test run on an emulated IBM PC compatible constrained system with 64, 128, and 256 KB of RAM. |
| [HWCTEST.BAT](harness/hwc/HWCTEST.BAT), [HWCREAD.MK](harness/hwc/HWCREAD.MK), [HWCWRITE.MK](harness/hwc/HWCWRITE.MK), [HWCLIB.MK](harness/hwc/HWCLIB.MK) | Real hardware Compliance suite; see [HWCTEST.md](harness/hwc/HWCTEST.md). |

## Build

Builds are driven through DOSBox-X so the original Borland TASM toolchain can
run in a DOS environment.

This utility was developed on macOS. The automated GitHub builds and tests
run on Ubuntu with DOSBox-X.

If your host setup differs, set `DOSBOX_BIN` to your DOSBox-X executable path
when running [build.sh](build.sh), [test.sh](test.sh), or
[interactive.sh](interactive.sh).

Example:

```sh
DOSBOX_BIN=/custom/path/dosbox-x ./test.sh
```

### Prerequisites

* `DOSBox-X` 

* Wrapper scripts default to
  `/Applications/DOSBox-X.app/Contents/MacOS/dosbox-x` and can be overridden
  by setting `DOSBOX_BIN`.

* The repository contains a local `./DOSUTILS/TASM5` placeholder directory.

* TASM, TLINK, and MAKE are not bundled with this repository. Install them
  separately. The project was built around `TASM 5.0`, that's what I recommened.

* DOSBox-X maps the current working directory as `C:`, so `./DOSUTILS/TASM5` on the host
  corresponds to `\DOSUTILS\TASM5` inside DOSBox-X.

* For interactive installation, run [interactive.sh](interactive.sh), which
  starts DOSBox-X with `C:` mapped to the current working directory. This
  allows the Borland TASM installer to be run directly from floppy disk
  images and install to `C:\DOSUTILS\TASM5`.

* Alternatively, copy `TASM.EXE`, `TLINK.EXE`, `MAKE.EXE`, `32RTM.EXE`, and
  `DPMI32VM.OVL` into `./DOSUTILS/TASM5/BIN`.

* The repository contains a local `./DOSUTILS/PKLITE` placeholder directory.

* PKLITE is not bundled with this repository. Install it separately.

* Simply drop PKLITE binaries into `./DOSUTILS/PKLITE` (`C:\DOSUTILS\PKLITE` inside DOSBox-X)

* BUILD's MAKEFILE will automatically check for `C:\DOSUTILS\PKLITE\PKLITE.EXE` and
  create compress the main `3CCFGCLI.EXE` binary.

* `Python 3` and `uv` for the JUnit test report converter [testreport.py](harness/testreport.py).
  uv manages its Python environment in `harness/`.

* `Borland MAKE 3.0` (i.e. from `TASM 2.0`) needed for Hardware Compliance Checks (HWC).
  Must be available in `./DOSUTILS/TASM2/`

* [STUFFIT](http://ftp.oldskool.org/pub/simtelnet/msdos/keyboard/stuff310.zip) for HWCs.
  Must be available in `./DOSUTILS/STUFFIT`.

  Mind: This is *NOT* Stuff-It Expander for the Mac, despite the same name!
 

### Build flow

1. Run `./build.sh`.

2. [build.sh](build.sh) starts DOSBox-X with
   [autoexec-build](harness/build/autoexec-build).

3. [autoexec-build](harness/build/autoexec-build) mounts `C:` from the current working
   directory, then runs `BUILD.BAT`.

4. `build.sh` clears the old `LOGS/BUILD/BUILD.LOG`.
   [BUILD.BAT](harness/build/BUILD.BAT) invokes:

```text
MAKE -f \HARNESS\BUILD\MAKEFILE ALL
```

After `BUILD.BAT` finishes, the DOSBox-X configuration exits DOSBox-X.

5. [MAKEFILE](harness/build/MAKEFILE) builds:

   * `OUT\BIN\3CCFGCLI.EXE`, using `/dREALHW`
   * `OUT\BIN\3CHWMOCK.EXE`, using `/dMOCKHW`
   * `OUT\BIN\3CSEED.EXE`


6. If PKLITE is available, `OUT\BIN\3CCFGCLI.EXE` will automatically be compressed to `OUT\BIN\PKLITE\3CCFGCLI.EXE`

7. `build.sh` prints the build log and a build summary. Logs and JUnit reports
   are written to `LOGS/BUILD/`, with individual build artifacts in
   `LOGS/BUILD/ARTIFACT/`.

### GitHub Actions

Relevant source and build/test harness changes trigger the build workflow,
which runs the regression suite after a successful build. Logs and JUnit
reports are uploaded as workflow artifacts rather than committed to Git.
Hardware Compliance Test reports in `LOGS/HWC/` remain separate.

Pushing a version tag matching `v*` calls the same build and test chain.
If both succeed, the release workflow creates a draft GitHub release
with a ZIP containing `3CCFGCLI.EXE`, [README.TXT](SRC/README.TXT), and
the optional compressed executable in `PKLITE/`.

### Interactive DOSBox-X session

For manual or incremental build and test work, run:

```sh
./interactive.sh
```

This starts DOSBox-X with
[autoexec-interactive](harness/autoexec-interactive), mounts the repository root as
`C:`, and leaves you at a DOS prompt instead of running an automatic build or
test command.

From there you can invoke the Borland and TASM tools directly, for example:

```text
MAKE -f \HARNESS\BUILD\MAKEFILE ALL
MAKE -f \HARNESS\TEST\TEST.MK SMOKE
MAKE -f \HARNESS\TEST\TEST.MK IRQ_CHANGE
```

Or use the included batch files, which are also used for build and test
automation:

```text
BUILD
TEST
TEST IRQ_CHANGE
```

This is useful when iterating on one area and avoiding a complete host side
`./build.sh` or `./test.sh` cycle.

## Test

Tests use the same DOSBox-X environment.

The normal test run consists of:

* the regular smoke suite in [TEST.MK](harness/test/TEST.MK)
* `SAVECONFIG` line length validation
* memory constrained execution with 64, 128, and 256 KB of RAM
* single PIC regression checks
* PnP BIOS regression checks

### Seeder usage in tests

[3CSEED.ASM](SRC/3CSEED.ASM) exists mainly to support deterministic testing. It
prepares mock NIC state in `3C509B.MCK` so tests can begin from known card
profiles, capability overrides, configuration values, and cleanup states.

Usage is `3CSEED verb [options]`, where `verb` is one of `INIT`, `ADD`, `CLEAR`,
or an explicit model name. `INIT` and `ADD` both accept the same model names
and options; `INIT` (re)creates the seed file with one card, `ADD` appends a
card to an existing seed file (defaulting to the next free I/O base), and a
bare model name is a shorthand for `INIT model`.

| Verb / model   | Description                                                                                 |
| -------------- | ------------------------------------------------------------------------------------------- |
| `INIT`         | Alias for `INIT 3C509B-TP`: Product 9050h, ASIC revision 2, TP + AUI, IRQ 10, base 0x0300. Default for most tests. |
| `ADD model`    | Appends one card of the given model to the existing seed file.                              |
| `CLEAR`        | Deletes `3C509B.MCK`.                                                                       |
| `3C509B-TP`    | Product 9050h, ASIC revision 2, TP + AUI.                                                    |
| `3C509B-COAX`  | Product 9150h, ASIC revision 2, AUI + BNC.                                                   |
| `3C509B-COMBO` | Product 9450h, ASIC revision 2, TP + AUI + BNC.                                              |
| `3C509B-TPO`   | Product 9550h, ASIC revision 2, TP only.                                                     |
| `3C509B-TPC`   | Product 9850h, ASIC revision 2, TP + BNC.                                                    |
| `3C509-TP`     | Product 9050h, ASIC revision 1, TP + AUI, no B-specific PNP/Full Duplex/AUTO semantics. |
| `3C509-COAX`   | Product 9150h, ASIC revision 1, AUI + BNC.                                                   |
| `3C509-COMBO`  | Product 9450h, ASIC revision 1, TP + AUI + BNC.                                              |
| `3C509-TPO`    | Product 9550h, ASIC revision 1, TP only.                                                     |
| `3C509-TPC`    | Product 9850h, ASIC revision 1, TP + BNC.                                                    |

Optional `/`-prefixed attributes accepted by `INIT`/`ADD`/a bare model name:

| Option           | Description                                                        |
| ---------------- | ------------------------------------------------------------------- |
| `/IOBASE:value`  | Sets the initial I/O base address.                                  |
| `/INT:value`     | Sets the initial IRQ.                                                |
| `/MODEMPRESERVE` | Seeds EEPROM word `0Dh` preservation-test fields (non-MODEM bits). |
| `/M1200US`       | Seeds the MODEM raw value `2Fh`, 1200 microseconds, for serialization tests. |
| `/ROM8K`         | Attaches an 8 KB mock Boot ROM.                                      |
| `/ROM16K`        | Attaches a 16 KB mock Boot ROM.                                      |
| `/ROM32K`        | Attaches a 32 KB mock Boot ROM.                                      |

Revision-2+ seeds also contain a minimal, test-only synthetic PnP Resource
Data fixture for exercising Boot ROM resource synchronization. Its Logical
Device ID payload bytes are synthetic values, not real adapter identifiers;
the fixture is not a complete or representative 3C509B EEPROM image. Revision
1 seed Network Management Data is left unchanged.

### Test flow

1. Run `./test.sh`.

2. [test.sh](test.sh) starts DOSBox-X with
   [autoexec-test](harness/test/autoexec-test). The smoke suite intentionally uses an
   absent PnP BIOS to retain its conventional ISA Boot ROM assertions.
   A separate `PNP_BIOS_GATE` stage re-dispatches the same template with an
   ISA PnP BIOS present, providing complementary coverage for host dependent
   PnP behaviour, including the PnP-managed Boot ROM representation.

3. [autoexec-test](harness/test/autoexec-test) mounts the repository root as `C:`
   and `harness/test/asserters/` as `D:`, then runs `TEST`.

4. [TEST.BAT](harness/test/TEST.BAT) invokes:

```text
MAKE -f \HARNESS\TEST\TEST.MK SMOKE
```

5. [TEST.MK](harness/test/TEST.MK) runs the smoke groups, writing:

   * summary log, `LOGS/TEST/TEST.LOG`
   * individual test logs, `LOGS/TEST/ARTIFACT/TNNNN.LOG`

6. [test.sh](test.sh) validates the generated `RESTORE.BAT` files and ensures
   that individual batch commands do not exceed the practical 128 byte DOS
   command line limit.

7. [test.sh](test.sh) then performs hardware limit checks using
   [autoexec-testhwl.template](harness/test/autoexec-testhwl.template), generating:

   * `LOGS/TEST/ARTIFACT/HWL64.LOG`
   * `LOGS/TEST/ARTIFACT/HWL128.LOG`
   * `LOGS/TEST/ARTIFACT/HWL256.LOG`

   Progress and result information is also appended to `TEST.LOG`.

8. The PIC and PnP BIOS regression stages run next. `test.sh` then renders
   `LOGS/TEST/TEST.JUNIT.XML` when uv is available and prints the test summary.

The smoke suite exercises `OUT\BIN\3CHWMOCK.EXE` by default because there is
currently no suitable emulation of a 3Com EtherLink III in DOSBox-X, 86Box,
or PCem.


### Running selected test targets

[TEST.BAT](harness/test/TEST.BAT) defaults to the `smoke` target:

```text
TEST
```

It also accepts one optional argument and forwards it as the
[TEST.MK](harness/test/TEST.MK) target:

```text
TEST IRQ_CHANGE
TEST SAVECONFIG_TEST
TEST t0203
```

This allows direct execution of any target defined in [TEST.MK](harness/test/TEST.MK),
including symbolic test groups such as `LISTING`, `IRQ_CHANGE`,
`SAVECONFIG_TEST`, or individual test cases such as `t0101`.

Some tests depend on previously seeded mock state. The complete `smoke` target
begins with `prep` and executes the groups in their intended order.

Individual targets are therefore primarily intended for manual debugging and
development work.

### Running tests against real hardware

A minimal Hardware Compliance Checks test suite is provided, see [HWCTEST.md](harness/hwc/HWCTEST.md)

## AI Development Transparency

This project was developed with assistance from large language models.

AI tools were used for code review, reasoning about 8086 and 8088 assembly,
comparison with the original 3Com utility, identification of possible defects
and cleanup opportunities, preparation of implementation plans, and review of
proposed changes.

Development remains human directed. Design decisions, compatibility goals,
feature scope, implementation choices, and acceptance of changes remain under
the control of the maintainer. AI generated suggestions are treated as
engineering and review aids, not as substitutes for verification.

More details about the development and validation process are available in
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## License

3CCFGCLI is free software distributed under the terms of the GNU General Public License,
version 3 or any later version (GPL-3.0-or-later).

Copyright (C) 2026 Gianpaolo Del Matto (The Phintage Collector).

See [LICENSE](LICENSE) for the full license text.

Third party software and documentation are subject to their respective licenses.

## References

* [3C509B nestor, project context and upstream ideas](https://github.com/hackerb9/3C509B-nestor)
* Wikipedia, [3Com EtherLink III](https://en.wikipedia.org/wiki/3Com_3c509)
* [3Com EtherLink III User's Guide](https://archive.org/details/09-1310-000)
* [3Com EtherLink III technical reference](https://www.janwagemakers.be/PIC18F452_3COM_3C509B_Ethernet/3c5x9b.pdf)
* [Original 3Com 3C509 configuration utilities](docs/3C5X9CFG)
