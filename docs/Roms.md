# The ROM library

The ROM library knows ROMs by their bytes: a file's size and SHA-256 say which ROM it is, whatever its name. It ties each
ROM to the chip sockets it fits, groups ROMs into sets, and finds them in folders of ROM files, in SDK folders and in
Retrocore's own SDK. Retrocore Desktop and VS Code share one library.

The machines in [this table](#in-a-launch) get their ROMs from it, as do the cards and drives there. The others still follow
[the older rule](Development.md#roms-dumps-or-the-sdks-build).

## Where ROMs come from

`romPlaces` in local data's `locations.json` ([settings and locations](MachineFiles.md#settings-and-locations)) lists
the places, which are looked in from the top. Each ROM comes from the first place that has it:

```json
"romPlaces": [
  { "path": "D:\\MAME\\roms" },
  { "path": "C:\\src\\my-iie-fixes" },
  { "path": "E:\\Old ROMs", "off": true },
  { "sdk": true }
]
```

- **A folder of ROM files** is looked through with the folders below it and the `.zip` files in them. Nothing in it is
  changed or copied. A file, or one in a `.zip`, is read only when a known ROM has its size, and again when its size or
  date changes. A path can also be one file's. One file with both of a PC AT's BIOS chips' bytes in turn fills both
  sockets.
- **A published ROM** is a `.zip` that [Publish](#publishing-a-rom) wrote. Its ROM joins the library.
- **An SDK folder** has a `retrocore.json` that [builds ROMs](#building-a-rom). It can have ROM files too.
- **Retrocore's SDK** (`"sdk": true`) builds every ROM of its own in the library from source, with the chips' own bytes. It
  is last until it is moved, and comes back at the end of a list that doesn't have it, so switch it off with
  `"off": true` rather than take it out.

A machine whose ROMs are not all found doesn't start. The message names each socket, its ROM's id, usual file name,
size and hash, and the places that were looked in. No other ROM is put in its place. In VS Code, a saved machine
starts without the ROMs of a card or drive that was added to it, and gives the same message.

In the Desktop, **Settings → ROMs** opens the **ROM Library** window, as does the button beside **ROMs** in a machine's
pane. It has the hardware, the places, every set and ROM, where each was found, and which machines use a set. Folders
and `.zip` files are added there, moved up and down, switched off and taken out.

## Sets

A set has a ROM for each socket of a piece of hardware. Retrocore has:

- **Original IIe** and **Enhanced IIe**, and the Disk II's **16-sector** and **13-sector**;
- **Kernal revision 1**, **2** and **3** for the Commodore 64;
- **NTSC kernal** and **PAL kernal** for the VIC-20, 901486-06 and -07;
- **ROMs of 1986** and **ROMs of 1985** for the Commodore 128;
- **DOS 2.6** for the 1541, in 901229's revisions 01, 02, 03, 05 and 06, and for the 1540, 325303-01; **DOS 3.0** for the
  1571, in 310654's revisions 03 and 05; and **DOS 10** for the 1581, in 318045's revisions 01 and 02;
- **BIOS 10/27/82**, **BIOS 10/19/81** and **BIOS 04/24/81** for an IBM PC, each with its Cassette BASIC;
- **BIOS 11/08/82** and **BIOS 08/16/82** for a PC XT, **BIOS 05/09/86** and **BIOS 01/10/86** for the XT of 1986, and the
  ROM of each one's fixed disk adapter;
- **BIOS 06/10/85** and **BIOS 01/10/84** for a PC AT at 6 MHz and **BIOS 11/15/85** for one at 8, and the ROM of each
  display adapter;
- the **first**, **second** and **third version** of the ZX81's ROM, the **first** and **second version** of the ZX
  Interface 1's, and the one set of the ZX80, the Timex Sinclair 1000 and 1500, each ZX Spectrum, the Jupiter Ace, each
  Amstrad CPC and its disk interface, the ColecoVision, NTSC or PAL, and the Coleco Adam;
- **Level II, revision 1.2** and **1.3** for the TRS-80 Model I, whose character generator has **Stock characters** or the
  **Lowercase kit**'s, **Revision B** and **C** for the Model III, **Version 1**, **2**, two of **3**, and **5** for the
  Model II, 12 and 16, and the one set of a machine with **Level I BASIC**, the Model 4, the 4P, the Model 100 and the
  Tandy 102;
- CorComp's disk controller's ROMs of **1986** and **1989** for a TI-99, and the one set of each TI-99 and its other cards,
  each Kaypro, the BBC Micro and its disk interface, each MSX, its disk interface and FM unit, each boot PROM of an
  Altair, those of North Star's **MDS-A** and **MDS-A-D** disk controllers, **SOLOS** for a Sol-20 or Sol-10, and each PROM of an OSI Model 400.

The last revision or version is the default of each, and the last BIOS of a PC, an XT and an AT. A VIC-20's kernal is for its
television standard, and an AT's BIOS for its speed. Hardware with no
set of its own has its default one, which **Make Default** in the library window changes. A Disk II card for disks of the
other kind than the default **16-sector** or **13-sector** set, or than the one yours is based on, has the set for its own.

In the Desktop, a machine's **ROMs** section chooses its sets, and a ROM for any one socket: one of the library's, one
that an SDK folder builds, or a file. **Save as Set** makes a set of a machine's changed ROMs. Your sets and defaults
are in `roms.retrocore` beside your `settings.json`. A set is based on another, and has only the ROMs that differ:

```json
{
  "sets": {
    "my-title": {
      "name": "My Title",
      "hardware": ["apple2-iie-enhanced"],
      "basedOn": "apple2-iie-enhanced",
      "roms": { "ef": { "sdk": "my-iie-fixes/firmware" } }
    }
  },
  "defaults": { "apple2-iie-enhanced": "my-title" }
}
```

A set is a choice of ROMs alone. The machine decides its processor, so the original IIe's set in an enhanced IIe runs
on the 65C02.

## In a launch

A launch or a machine file chooses ROMs with `roms`. Without it, each piece of hardware has its default set.

```json
"roms": {
  "sets": { "apple2-iie-enhanced": "apple2-iie-original", "disk2@5": "disk2-13" },
  "chips": {
    "apple2-iie-enhanced/video": { "file": "D:\\ROMs\\my-video.bin" },
    "apple2-iie-enhanced/ef": { "sdk": "my-iie-fixes/firmware" }
  }
}
```

| Hardware | Id | Sockets |
| --- | --- | --- |
| Apple IIe | `apple2-iie` | `cd`, `ef`, `video` |
| Apple IIe, enhanced | `apple2-iie-enhanced` | `cd`, `ef`, `video` |
| Disk II, in any slot, or in one as `disk2@6` | `disk2` | `p5` (the boot ROM), `p6` (the sequencer) |
| Commodore 64 | `c64` | `basic`, `kernal` (BASIC's last part too), `characters` |
| VIC-20, and a PAL one | `vic20`, `vic20-pal` | `basic`, `kernal` (BASIC's last part too), `characters` |
| Commodore 128 | `c128` | `basic-low` (U33), `basic-high` (U34, the monitor too), `kernal` (U35, the screen editor and the Z80 BIOS too), `characters`, `c64` (U32, C64 mode's BASIC and kernal) |
| 1541, any on a machine, or one by its device as `c1541@8` | `c1541` | `c000`, `e000` |
| 1540, likewise | `c1540` | `c000`, `e000` |
| 1571 and 1581, likewise | `c1571`, `c1581` | `dos` |
| IBM PC | `ibm-pc` | `basic-f6` (U29), `basic-f8` (U30), `basic-fa` (U31), `basic-fc` (U32), `bios` (U33) |
| IBM PC XT, and with the BIOS of 1986 | `ibm-xt`, `ibm-xt-86` | `low` (U19), `high` (U18) |
| The XT's fixed disk adapter, and in the XT of 1986 | `ibm-fixed-disk`, `ibm-fixed-disk-85` | `bios` |
| IBM PC AT at 6 MHz, and at 8 | `ibm-at`, `ibm-at-8` | `even` (U27), `odd` (U47) |
| CGA and MDA | `ibm-cga`, `ibm-mda` | `characters` |
| EGA and VGA | `ibm-ega`, `ibm-vga` | `bios` |
| ZX81, Timex Sinclair 1000 and 1500 | `zx81`, `ts1000`, `ts1500` | `basic` |
| ZX80 | `zx80` | `basic` |
| ZX Spectrum, 48K or 16K | `spectrum` | `rom` |
| ZX Spectrum 128 and +2 | `spectrum-128`, `spectrum-plus2` | `rom-0`, `rom-1` |
| ZX Spectrum +2A and +3 | `spectrum-plus2a`, `spectrum-plus3` | `rom-01`, `rom-23`, with two ROMs each |
| ZX Interface 1 | `zx-interface1` | `rom` |
| Jupiter Ace | `jupiter-ace` | `low` (Z1), `high` (Z2) |
| Amstrad CPC 464, 664 and 6128 | `cpc464`, `cpc664`, `cpc6128` | `system` (the firmware and BASIC) |
| The CPC's disk interface | `cpc-disk-interface` | `amsdos` |
| ColecoVision, NTSC and PAL | `colecovision`, `colecovision-pal` | `os7` |
| TRS-80 Model I, and with Level I BASIC | `trs80-model1`, `trs80-model1-level1` | `rom-a` (Z1), `rom-b` (Z2), `rom-c` (Z3); `rom` |
| The Model I's character generator | `trs80-characters` | `characters` (Z29) |
| TRS-80 Model III, and Model 4 | `trs80-model3`, `trs80-model4` | `rom-a` (U104), `rom-b` (U105), `rom-c` (U106), `characters` |
| TRS-80 Model III with Level I BASIC, and Model 4P | `trs80-model3-level1`, `trs80-model4p` | `rom`, `characters` |
| TRS-80 Model II, 12 and 16 | `trs80-model2` | `boot` (U11), `characters` (U9) |
| TRS-80 Model 100, and Tandy 102 | `trs80-model100`, `tandy102` | `rom` |
| Kaypro II and 4 | `kaypro2`, `kaypro4` | `monitor` (U47), `characters` (U43) |
| BBC Micro Model B and A | `bbc-b`, `bbc-a` | `os`, `basic`, `characters` |
| The BBC Micro's disk interface | `bbc-disk-interface` | `dnfs` |
| Spectravideo SVI-728 | `svi728` | `bios` (BASIC too, as on each MSX) |
| Yamaha CX5M, PAL and NTSC | `cx5m`, `cx5mu` | `bios` |
| Philips NMS 8250 | `nms8250` | `bios` (IC119), `extension` (IC118), `disk` (IC117) |
| Panasonic FS-A1WX | `fsa1wx` | `bios`, `extension`, `kanji-driver`, `music`, `disk`, `characters`, and `firmware`, which can be empty |
| Panasonic FS-A1ST | `fsa1st` | `firmware` (all of its programs), `characters` |
| The MSX's disk interface and FM unit | `msx-fscf351`, `msx-sfg05` | `rom` |
| TI-99/4A, 99/4QI and 99/4 | `ti99-4a`, `ti99-4qi`, `ti99-4` | `rom-even` (U610), `rom-odd` (U611), `grom0`, `grom1`, `grom2` |
| TI's disk controller | `ti99-disk` | `low` (U26), `high` (U27) |
| CorComp's, and Myarc's two | `ti99-corcomp`, `ti99-myarc`, `ti99-myarc-hfdc` | `first` and `second`; `rom` |
| TI's RS232 card and Speech Synthesizer | `ti99-rs232`, `ti99-speech` | `rom`; `first` and `second` |
| TI's P-Code card | `ti99-pcode` | `rom0`, `rom1`, `grom0` to `grom7` |
| The Altair's boot PROMs | `altair-dbl`, `altair-mdbl`, `altair-dbl33`, `altair-mbl`, `altair-hdbl` | `prom` |
| North Star's controllers, in an Altair or a Sol-20 | `north-star-mds-a`, `north-star-mds-a-d` | `boot` |
| Sol-20 and Sol-10 | `sol20`, `sol10` | `personality` |
| OSI Model 400, 6502 and 6800 | `osi400-6502`, `osi400-6800`, or with its PROM at `$FF00` `osi400-6800-ff00` | `monitor` |
| The Model 400's boot PROM | `osi400-boot` | `boot` |
| Coleco Adam | `adam` | `smartwriter-1` (U8), `smartwriter-2` (U20), `smartwriter-3` (U21), `eos` (U22, SmartWriter's end too), `os7`, and the 6801s' `master`, `keyboard`, `printer`, `data-pack` and `disk` |

A chip is the id of a ROM in the library, such as `"342-0303-A"`, a `file`, whose bytes only have to be the socket's
size, or an SDK folder's ROM as `sdk`, by the project's name and the target's.

A launch whose `roms` is `auto`, `sdk` or `dumps`, or that has a `romDirectory`, doesn't use the library. On a VIC-20, a Commodore 64 or a 128, the
drives alone take their ROMs from a `driveRomDirectory`. Nor does one that names a dump by an option: a Kaypro's, a Model
100's, a Sol-20's or a Sol-10's `rom`, a Model II's `bootRom`, or a Sol's `personality` but SOLOS.
[Apple2.md](Apple2.md#roms), [Vic20.md](Vic20.md#roms), [C64.md](C64.md#roms) and [C128.md](C128.md#roms) have those options, as has each other machine's guide.

## Building a ROM

A target of `retrocore.json` whose `kind` is `rom` builds one:

```json
{
  "sdk": "1", "name": "my-iie-fixes", "cpu": "6502",
  "targets": {
    "firmware": {
      "kind": "rom",
      "title": "Enhanced IIe EF ROM with my title",
      "fits": ["apple2-iie/ef"],
      "sources": [
        "<Roms/Apple2/AppleSoft/AppleSoft.asm>",
        { "path": "<Roms/Apple2/System/Monitor.asm>", "address": "$F800" }
      ],
      "defines": { "ENHNCD": 1, "ENHANCED": 1, "MONITOR": 2 }
    }
  }
}
```

The folder needs only the files it changes, at the paths they have in the SDK, such as
`Roms/Apple2/System/Monitor/Commands.asm`. The others come from Retrocore's SDK. Each source is assembled by itself. What the
sources have at the chip's addresses is the ROM, and the rest of it is `$FF`.

A Commodore 64's kernal chip has the last part of BASIC, with the title, so it needs both sources:

```json
"kernal": {
  "kind": "rom",
  "title": "C64 kernal ROM with my title",
  "fits": ["c64/kernal"],
  "sources": [
    { "path": "<Roms/Commodore/C64/Basic.asm>", "address": "$A000" },
    { "path": "<Roms/Commodore/C64/Kernal.asm>", "address": "$E4B7" }
  ],
  "defines": { "REVISION": 3 }
}
```

`REVISION` is the kernal's, `1`, `2` or `3`; for `1`, the kernal's source is at `$E4AD`. A VIC-20's is the same with the sources
in `Roms/Commodore/Vic20`, at `$C000` and `$E47C`, and `"defines": { "PAL": 0 }`, or `1` for the PAL kernal.

A Commodore 128's kernal chip also has a program for its Z80, which runs at `$0000` and is in the chip at `$D000`. A
source's `cpu` is its processor, when it isn't the project's, and its `place` is where its first byte goes in the chip,
when that isn't the address it runs at:

```json
"kernal": {
  "kind": "rom",
  "title": "Commodore 128 kernal ROM with my changes",
  "fits": ["c128/kernal"],
  "sources": [
    { "path": "<Roms/Commodore/C128/ScreenEditor.asm>", "address": "$C000" },
    { "path": "<Roms/Commodore/C128/Z80Bios.asm>", "cpu": "z80", "place": "$D000" },
    { "path": "<Roms/Commodore/C128/Kernal.asm>", "address": "$E000" }
  ],
  "defines": { "REVISION": 5 }
}
```

`REVISION` is `5` for 1986's kernal and `3` for 1985's. BASIC 7.0's source, `Basic7.asm` at `$4000`, is in two chips,
with `REVISION` `4` or `2`. `c128/basic-high` has the monitor after it, `MachineLanguageMonitor.asm` at `$B000`.

Most Z80 machines' ROMs are one source with no address, such as `<Roms/Zx81/Zx81.asm>` with `"cpu": "z80"` and the
`VERSION` that it has. These have two sources in a chip:

| Chip | Sources | `defines` |
| --- | --- | --- |
| `spectrum-plus3/rom-01` | `<Roms/Spectrum/Plus3Editor.asm>`, and `<Roms/Spectrum/Plus3Syntax.asm>` with `"place": "$4000"` | `"MODEL": 3` |
| `spectrum-plus3/rom-23` | `<Roms/Spectrum/Plus3Dos.asm>`, and `<Roms/Spectrum/Spectrum.asm>` with `"place": "$4000"` | `"MODEL": 3` |
| `cpc6128/system` | `<Roms/Cpc/Firmware/Firmware.asm>`, and `<Roms/Cpc/Basic/Basic.asm>` at `$C000` | `"MODEL": 6128`, `664` or `464` |
| `adam/eos` | `<Roms/Coleco/SmartWriter.asm>` with `"place": "$A000"`, and then `<Roms/Coleco/Eos.asm>` at `$E000` | |

So are most others, each with its processor as `cpu`. These are some whose `cpu`, `address` or `defines` aren't plain:

| Chip | Source | `cpu` | `defines` |
| --- | --- | --- | --- |
| `trs80-model1/rom-a`, `rom-b` and `rom-c` | `<Roms/Trs80/Level2.asm>` | `z80` | `"REVISION": 13`, or `12` |
| `trs80-model3/rom-a`, `rom-b` and `rom-c` | `<Roms/Trs80/Model3.asm>` | `z80` | `"MODEL": 3, "ROMC": 67` for revision C, or `66` for B |
| `trs80-model100/rom`, `tandy102/rom` | `<Roms/Trs80Model100/Model100.asm>` | `8085` | `"MODEL": 100`, or `102` |
| `bbc-b/os` | `<Roms/Acorn/Mos.asm>` at `$C000` | `6502` | |
| `bbc-b/basic` | `<Roms/Acorn/BbcBasic.asm>` at `$8000` | `6502` | |
| `svi728/bios` | `<Roms/Msx/Msx.asm>` | `z80` | `"MODEL": 0`; each computer's is listed in the source |
| `ti99-4a/rom-even` and `rom-odd` | `<Roms/Ti99/Ti99Console.asm>` | `tms9900` | |
| `ti99-4a/grom0` | `<Roms/Ti99/Ti99Monitor.asm>` | `gpl` | |
| `ti99-4a/grom1` and `grom2` | `<Roms/Ti99/Ti99Basic.asm>` at `$2000` | `gpl` | |

A change that moves code from one chip to the next needs a target for each. An FS-A1ST's ROM has many sources in
banks, which a target can't describe.

An IBM PC AT's BIOS and its Cassette BASIC are in two chips, one with the even addresses and one with the odd. Each is a
target, with the same sources:

```json
"even": {
  "kind": "rom",
  "title": "PC AT BIOS with my BASIC, even addresses",
  "fits": ["ibm-at/even"],
  "cpu": "80286",
  "sources": [
    { "path": "<Roms/Pc/AtBios/AtBios.asm>", "address": "$F0000", "defines": { "VERSION": 3 } },
    { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
  ],
  "checksum": "$FFFFF"
}
```

The other target is the same with `"fits": ["ibm-at/odd"]`. The BIOS's `VERSION` is `1` for 01/10/84, `2` for 06/10/85 and
`3` for 11/15/85, and BASIC's is `2`. A source's own `defines` come before the target's. Where two sources have bytes for
the same address, the later one's are used, so BASIC has a `size`, which keeps it from the BIOS after it.

The BIOS halts when its bytes don't add up to 0. `checksum` is the address of a byte that is set so that they do.

An IBM PC has Cassette BASIC in four chips of 8K, and its BIOS checks each by itself. BASIC's title is in the third:

```json
"basic": {
  "kind": "rom",
  "title": "My Cassette BASIC, third chip",
  "fits": ["ibm-pc/basic-fa"],
  "cpu": "8088",
  "sources": [
    { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
  ],
  "checksum": "$FABE4"
}
```

The bytes that BASIC C1.10 has for its chips' sums are `$F600B`, `$F9EF9`, `$FABE4` and `$FDFE8`.

Where a BIOS checks parts of a chip, or more than the chip, `checksum` is a list, and each `address` is set after the ones
before it. A PC XT of 1982 has BASIC's first 8K in `ibm-xt/low`, and the rest of BASIC and the BIOS, whose own byte is the
last, in `ibm-xt/high`:

```json
"checksum": [
  { "address": "$FABE4", "from": "$FA000", "size": 8192 },
  { "address": "$FFFFF", "from": "$FE000", "size": 8192 }
]
```

The BIOS of 1986 checks both chips as one: `{ "address": "$FFFFF", "from": "$F0000", "size": 65536 }`. That byte is in the high
chip, so a change to the low one needs a target for both.

A machine that has the ROM by name builds it again each time it starts: it is **live**. With a `sha256`, the target
also supplies the ROM of that size and hash to any set that has it, for as long as its sources build exactly that.

Add the folder to the list of places, and choose its ROM for a socket, or start it from VS Code:

- The debugger stops and steps in the folder's files, and in the SDK's for the rest.
- The editor checks each file as part of the ROM it is in, so a file that is only a piece of a larger source has no
  false errors.

## Publishing a ROM

**Publish...** in the library window makes one `.zip` of a ROM that an SDK folder builds, for other people to use. It is
shared as one of:

- **A patch**: only the changed bytes, and the size and hash of the ROM they go in. Whoever uses it needs that
  original, which comes from any of their own places, Retrocore's SDK included. It can have the folder's source files
  too, for debugging.
- **A built ROM**: all of its bytes, so it works by itself.
- **Source**: the folder's files that the ROM is built from and its `retrocore.json`. Retrocore builds it where it is used.

To use one, add the `.zip` to the places and choose its ROM for a socket, or in a set. The bytes are checked against
the published hash each time, and a ROM that comes out different isn't used. When the file has source, it is unpacked
in local data's `Published ROMs`, and the debugger stops and steps in it. Building it reads only the
`.zip`'s files and the SDK's, never others on the computer. A copy in `Published ROMs` that someone changes is set aside,
and the file is unpacked again.

Publishing writes the title, the description, the `version` and the `sha256` in the folder's `retrocore.json`, and leaves
its comments and layout as they are. The next time, it offers the version after that one.

The `.zip` has a `roms.retrocore`, which describes the ROM:

```json
{
  "roms": [
    {
      "id": "my-iie-fixes-1.0",
      "title": "Enhanced IIe EF ROM with my title",
      "version": "1.0",
      "size": 8192,
      "sha256": "...",
      "fits": ["apple2-iie/ef"],
      "names": ["my-iie-fixes-1.0.rom"],
      "patch": {
        "rom": "342-0303-A",
        "sha256": "...",
        "changes": [{ "at": "$1B11", "bytes": "CDF9" }]
      }
    }
  ]
}
```

`at` is the place in the ROM's file. A built ROM has no `patch`, and its `.rom` file is in the `.zip`. Source has neither.
