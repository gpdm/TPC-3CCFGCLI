# CHKMEM

A compact DOS utility for checking available conventional memory (in KB) from batch scripts.

## Background

This utility is a clean reimplementation of `CHKMEM.COM`, originally found on the ICL EtherTeam / AMD PCNET driver and diagnostics disk (archived on [Metropoli BBS](https://files.mpoli.fi/unpacked/hardware/net/other/etherte2.zip/)).

Because it was not possible to determine whether the original `CHKMEM.COM` was a public-domain tool or a proprietary vendor utility, this standalone version was written from scratch to keep the repository free of third-party binaries with unclear licensing.

## Usage

```bat
CHKMEM <required_kb>
```

* `<required_kb>`: unsigned decimal integer (`1`–`640`) specifying the minimum required free conventional memory in kilobytes.

### Exit Codes (`ERRORLEVEL`)

| Code | Meaning |
| :--- | :--- |
| `0` | Available conventional memory is greater than or equal to `<required_kb>`. |
| `1` | Available conventional memory is less than `<required_kb>`. |
| `99` | Missing or invalid argument (displays inline usage help). |

## Example

See [DEMO.BAT](DEMO.BAT).

## Building

Requires Borland Turbo Assembler (`TASM`), `TLINK`, and `MAKE`:

```bat
make clean all
```

## License

Licensed under the GNU General Public License v3.0 or later (`GPL-3.0-or-later`).