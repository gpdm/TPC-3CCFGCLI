3CCFGCLI - CLI Configuration Utility for 3COM Etherlink III cards

3CCFGCLI is a compact command line configuration utility for
3Com EtherLink III 3C509 and 3C509B ISA Ethernet adapters.

It supports DOS systems with an 8086 processor or newer.
Operation in an 8 bit ISA slot requires a 3C509B adapter.

COMMANDS

  3CCFGCLI /?
    Display available commands and options.

  3CCFGCLI LIST
    Detect installed adapters and display their configuration,
    capabilities and current link status.

  3CCFGCLI CONFIGURE [options]
    Change the configuration of an installed adapter.
    Multiple options can be specified in a single command.

  3CCFGCLI SAVECONFIG [options]
    Export the current configuration of all installed adapters
    to a DOS batch file for later restoration.


CONFIGURE OPTIONS

  /ADAPTERNUM:n
    Select the adapter number as displayed by LIST.
    Required if multiple adapters are installed.

  /IOBASE:nnnn
    Set the hexadecimal I/O base address.
    Supported addresses: 0200 to 03E0 in increments of 10h.

  /INT:n
    Set the interrupt request (IRQ).
    Supported values: 3, 5, 7, 9, 10, 11, 12, 15.

  /TR:TP|AUI|COAX|AUTO
    Select the network transceiver and connector.
    AUTO is available on supported 3C509B adapters only.
    /XCVR is an alternative spelling of /TR.

  /PNP:ENABLED|DISABLED
    Enable or disable ISA Plug and Play.
    Available on 3C509B adapters only.

  /FULLDUPLEX:ENABLED|DISABLED
    Enable or disable Full Duplex operation.
    Requires a supporting 3C509B adapter and the TP transceiver.

  /OPTIMIZE:DOS|WINDOWS|OS/2|SERVER
    Optimize the adapter for the intended operating environment.

  /MODEM:n|NONE
    Configure the maximum interrupt disable time for modem use.
    Supported modem speeds: 1200, 2400, 9600, 19200, 38400.
    Alternatively specify a time between 25 and 1600 microseconds
    in increments of 25.

  /BADDRESS:nnnnn
    Specify the hexadecimal Boot ROM base address.
    Supported addresses: C0000 to DE000 in increments of 2000h.

  /BSIZE:8|16|32|DISABLED
    Specify the Boot ROM size in KB or disable the Boot ROM.
    When enabling a Boot ROM, specify /BADDRESS and /BSIZE
    together. Boot ROM support depends on the adapter model.


SAVECONFIG OPTIONS

  /OUTPUTFILE:filename
    Specify the name of the generated restore batch file.
    Default: RESTORE.BAT.

  /EXECFILE:filename
    Specify the executable used in the generated restore commands.
    Default: 3CCFGCLI.EXE.


GLOBAL OPTIONS

  /VERBOSE
    Display additional diagnostic information.
    Can be used with any supported command.


EXAMPLES

  Display all installed adapters:

    3CCFGCLI LIST

  Configure adapter 1 to use I/O address 300h and IRQ 5:

    3CCFGCLI CONFIGURE /ADAPTERNUM:1 /IOBASE:0300 /INT:5

  Select the twisted pair connector:

    3CCFGCLI CONFIGURE /TR:TP

  Enable a 16 KB Boot ROM at address D0000h:

    3CCFGCLI CONFIGURE /BADDRESS:D0000 /BSIZE:16

  Save the current configuration:

    3CCFGCLI SAVECONFIG /OUTPUTFILE:BACKUP.BAT

  Restore the saved configuration:

    BACKUP.BAT


IMPORTANT

Configuration changes are persistent. It is recommended to save
the existing adapter configuration before making changes.

Not all configuration options are available on all adapter models.

This software is experimental. Use entirely at your own risk.

Project homepage:
https://github.com/gpdm/TPC-3CCFGCLI

LICENSE

3CCFGCLI is free software distributed under the terms of the GNU General Public License,
version 3 or any later version (GPL-3.0-or-later).

Copyright (C) 2026 Gianpaolo Del Matto (The Phintage Collector).

See LICENSE.TXT for the full license text.

Third party software and documentation are subject to their respective licenses.