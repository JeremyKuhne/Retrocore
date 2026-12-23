# Backlog: the Dragon and other Color Computer compatibles

Status: **phases 1 to 7 built, 2026-12-23.** Jeremy asked for a plan for "CoCo based machines like the Dragon", and on
2026-12-22 to build it; the decisions below go ahead as written unless he changes them. The board is
[`CocoBoard`](../../src/Retrocore.Machines.Coco/CocoBoard.cs), and the [Dragon 32, 64 and 200 and the Tano](../Dragon.md)
launch, load tapes, cartridges and disks, print, and debug BASIC programs, and so do [the clones](../Coco.md#the-clones).
All their BASICs, and DragonDOS, build from the SDK's sources. The Dragon 200-E's character ROM and keyboard are left.

Motorola published a reference design for the MC6809E, MC6883 SAM, MC6847 VDG and two MC6821 PIAs. Tandy's Color
Computer follows it, and so do the Welsh Dragon 32 and 64 and a group of Brazilian and Mexican machines. Retrocore's
[Color Computer](../Coco.md) already has those chips, the cartridge port, the cassette, the 6551 ACIA and the Western
Digital disk controller, so these machines are variants of one it runs, not new ones.

The goal is the Color Computer's level of support: the machines at their own clock and field rate, tapes, cartridges
and disks that save, the debugger with BASIC programs, the extension, Start Machine and the Desktop, and ROMs built from
SDK sources.

## What was tried

On 2026-12-22 each machine's ROM dumps ran on today's `CocoMachine` (a 64 KB CoCo 2), unchanged, from a throwaway
program; the one CoCo 3 clone ran on the CoCo 3:

| ROM | Result |
| --- | --- |
| CP 400, MX-1600, Color 64, CD-6809 (1984) | Each signs on with its own name, and runs `PRINT 2+2`. |
| Dragon 32 | Signs on. Runs `PRINT 2+2` when the program presses the keys by the Dragon's matrix. |
| Dragon 64, Dragon 200-E | Blank screen. Not traced; both ROMs use the 6551 at `$FF04`, where a CoCo has PIA 0 again, which is the likely cause. |
| Micro-SEP Model 3, as a CoCo 3 | Signs on with its own name, and runs `PRINT 2+2`. |
| Micro-SEP 1600, lower 16 KB alone | Blank screen, as expected: it jumps to code in the upper half. |

So the Brazilian machines need little more than a ROM choice, and the Dragon needs the differences below.

## The machines

ROM differences are bytes that differ from the nearest Tandy ROM at the same address, counted from the dumps.

### In this plan

| Machine | Maker, year | How it differs from a CoCo 1 or 2, unless it says | ROM |
| --- | --- | --- | --- |
| Dragon 32 | Dragon Data, 1982 | [The Dragon](#the-dragon) below | 16 KB, its own arrangement of Microsoft's 6809 BASIC |
| Dragon 64 | Dragon Data, 1983 | A Dragon 32 with 64 KB, a 6551 serial port and a second BASIC ROM for 64K mode | Two of 16 KB; the first is the 32's with fixes and serial code |
| Tano Dragon 64 | Tano, 1983 | The Dragon 64 for the US, NTSC | The 64's but for 2 bytes at `$BFF0` |
| Dragon 200 | Eurohard (Spain), 1985 | A Dragon 64 in another case | The Tano's |
| Dragon 200-E | Eurohard, 1985 | A Dragon 200 with a Spanish keyboard and a character ROM with lowercase and accents, on a board under the VDG | BASIC 1.4, and a 4 KB character ROM |
| CP 400 Color, Color II | Prológica (Brazil), 1983 and 1985 | PAL-M video. The Color II has 64 KB and four more keys, PA1-PA3 and CTRL, with no function [10] | Color BASIC 1.1 (43 bytes differ) and Extended 1.1 (80) |
| MX-1600 | Dynacom (Brazil), 1984 | PAL-M video, its own joystick and serial connectors [10] | Color BASIC 1.2 (42) and Extended 1.1 (38) |
| Color 64 | LZ / Novo Tempo (Brazil), 1983 | Monitor output, with a TV modulator as an extra; otherwise none in its manual [10] | Color BASIC 1.1 (22) and Extended 1.0 (50) |
| CD-6809 | Codimex (Brazil), 1983 and 1984 | PAL-M video, and a numeric keypad wired across the same keys [10] | Color BASIC 1.1 (44) and Extended 1.0 (80); its own Disk BASIC |
| Micro-SEP 1600 | ILCE / SEP (Mexico), 1987 | A 32 KB ROM | Color BASIC 1.2 (28), Extended 1.1 (439), and a Spanish BASIC (`BASICO CINVESTAV-IPN 1.0`) at `$F000-$FEFF`; `$C000-$EFFF` is blank |
| Micro-SEP Model 3 | ILCE / SEP, 1987 | A CoCo 3, with a GIME | The CoCo 3's 32 KB ROM with 223 bytes changed |

Years, makers and the ROM sets are MAME 0.289's `-listxml`. The schematics of the CP 400 and CD-6809 [10] show the
CoCo's keyboard matrix. PAL-M has NTSC's 525 lines and about 60 fields a second and differs in color coding, so the
PAL-M machines should keep the CoCo's clock and field. The Color 64's manual does not name its video standard.

### Not in this plan

| Machine | Why |
| --- | --- |
| Dragon Professional (Alpha) and Dragon 128 (Beta) | Prototypes that were never sold. The Alpha is a Dragon 64 with built-in drives, an AY-3-8912 and a boot ROM, so it is a small step after phase 4 if wanted. The Beta has two 6809s and a 6845, and shares little with a CoCo. |
| Dragon 64 Plus | Compusense's upgrade board for the 64, with a 6845 80-column display. No document for its registers was found. |
| Deluxe Color Computer | Tandy's unsold prototype of 1983 ("Advanced Color BASIC 00.00.07"). |
| Terco 4426 | A CNC programming station, not a personal computer. |
| Varix VC-50 | Listed as a Brazilian clone; no ROM dump was found. |
| Tandy MC-10 and Matra Alice | Relatives by BASIC, not by hardware: a 6803 and a 6847, with no SAM or PIAs. Retrocore's 6801 core would suit them, as a plan of their own. |

## The Dragon

From *Inside the Dragon* [1], the Dragon 64 supplement [2] and the ROM dumps. The memory map, SAM, PIA 1's DAC, cassette
and VDG lines, joysticks and cartridge port (CART on PIA 1's CB1, `$C000-$FEFF`, `$FF40-$FF5F`) are the CoCo's.

| Part | Dragon | CoCo |
| --- | --- | --- |
| Clock and field | A 14.218 MHz crystal on the 64; the 32's drawing says 14.32 MHz [8]. The board makes 312 lines from the VDG's 262 [4] ([the field](#the-dragon)), about 50 Hz. MAME runs the CPU at 888,625 Hz (14.218 MHz / 16) with 312 lines. | 14.31818 MHz and 262 lines |
| Keyboard | The same keys and columns; rows PA0 and PA1 are the digits, PA2 to PA5 the letters [1 p. 202]. A CoCo row `r` below 6 is Dragon row `(r + 2) mod 6`; ENTER's row is the same. | `CocoKeyboard`, with the digits on PA4 and PA5 |
| Printer | A parallel (Centronics) port: data on PIA 0's port B, shared with the keyboard's columns; strobe on PIA 1's PA1, inverted; busy on PB0; acknowledge on CA1 [1 sec. 8.4.2] | A serial port on the same PA1 and PB0 |
| Memory size | PIA 1's PB2 low for 32 or 64 KB, high for 16 KB [1 app. 7] | High for 16 KB; follows PIA 0's PB6 for 64 KB |
| Serial (64) | A 6551 ACIA at `$FF04-$FF07`, a 7-pin RS232 port [1 app. 5] [2]. The board selects it by A2, so in `$FF00-$FF1F` PIA 0 and the ACIA alternate every four bytes, and PIA 1 answers only where A2 is low [8] | PIA 0 repeats there |
| 64K mode (64) | PIA 1's PB2 is an output that selects the ROM: 1, the default, the 32K BASIC; 0, the 64K BASIC, which the ROM's `EXEC 48000` copies to RAM at `$C000-$FEFF`, switching to map type 1 for each write and back for each read [1 app. 5, app. 7] | No second ROM |
| BASIC | One 16 KB image, in two 8 KB ROMs on the 32. 66% of its bytes lie in runs of eight or more that are also in Tandy's Color or Extended BASIC, mostly at other addresses. Its tokens differ: `LET` is `$8E` and `RUN` `$8F`. A direct jump table at `$8000` and Tandy's indirect one at `$A000` [1 app. 7] | Two 8 KB ROMs |
| Disk | The DragonDOS cartridge, with a WD2797 and its own DOS, which shares nothing measurable with Disk BASIC (1% of its bytes) | A WD1793 and Disk BASIC |

**The field.** Sheet 3 of both boards' drawings [8] shows it. 24 lines after the VDG's field sync (FS) falls, the board
stops the VDG's clock for 25 lines and makes its own line pulses, then stops it for 25 more when FS rises. The SAM's
clock goes on. So the VDG draws its 262 lines, the field has 312, and PIA 0 gets no HS in the added 50, as its HS comes
from the VDG.

**The DragonDOS cartridge.** Its ROM writes the WD2797's command register at `$FF40`, track at `$FF41` and sector at
`$FF42`, and a control latch at `$FF48`, whose bits 0-1 select the drive and bit 2 the motor. That order differs from
Tandy's (`$FF48-$FF4B` and `$FF40`). On its schematic [8] the latch's bit 3 is single density, bit 4 write
precompensation and bit 5 lets INTRQ raise NMI; DRQ is wired to CART, which raises FIRQ through PIA 1; and the board
decodes only A2 and A3. (A web search summary of MAME's BSD-3 `dragon_fdc.cpp` gave the register addresses first; the
ROM and the schematic confirm them.) The WD2797 takes the FD179x's commands, with two differences [5]: a bit of the Type
II and III commands sets a side select output, which the chip compares with the ID's side, and the sector commands' `L`
flag picks which table of sector lengths the ID's length byte means. `WesternDigitalFloppyDiskController` had neither
before phase 4.

Three other controllers have dumps. SuperDOS E7T, for the Tano, is for a board with Tandy's register addresses: it
writes commands at `$FF48` and the latch at `$FF40`, and runs on the Color Computer's controller. SuperDOS E6, in the
TOSEC set [6], uses DragonDOS's. Delta DOS
keeps the chip's registers at `$FF40-$FF43` and its latch at `$FF44`. Cumana's controller drawing is in hand [8]; its
ROM is not yet looked at.

**The 200-E's characters.** An article that traced the board from photographs [11] says that the VDG's data bits 0-6 are
the ROM's address bits 0-6, its INT/EXT line is bit 7, and a counter of the character's 12 rows bits 8-11; semigraphics
and graphics still come from the VDG. The ROM's dump has that layout: with bit 7 clear codes 0 to 31 are lowercase and
accented letters, and with it set they are the VDG's inverse capitals.

**Media.** Tapes are `.cas`, as the CoCo's; that the two machines read each other's blocks is to be tested. Disks are
`.vdk`: the eight in the TOSEC set [6] have a header of 12 bytes and a name (`dk`, the header's length, versions, tracks
and sides), then 40 tracks of 18 256-byte sectors. Cartridges are `.dgn`, with a 16-byte header, or bare ROM images.

## Proposed decisions

1. **One machine class, described by a board.** The Dragons and clones stay in `Retrocore.Machines.Coco` and run on
   `CocoMachine` and `CocoBus`. What varies moves into a `CocoBoard` that the configuration picks: clock, lines a
   field, keyboard rows, the printer or serial port on PA1 and PB0, the memory-size strap, the ACIA, and the ROMs. A
   second bus would copy about 800 lines to change a few decodes.
2. **Two names in a launch.** The Dragons are `"machine": "dragon"` with `model` `dragon32`, `dragon64` (the default),
   `tano64`, `dragon200` and `dragon200e`: they have their own BASIC, disks and software. The Brazilian and Mexican
   machines are more models of `"machine": "coco"`, as they run the CoCo's software, disks and paks.
3. **The Dragon first.** It has the most software and the fullest documentation. The Brazilian machines follow the
   groundwork at any point, as they depend on nothing else.
4. **The CoCo keeps its speed.** The bus and video are hot paths, and the bundled Desktop profile includes the CoCo 2 at
   its prompt. Board choices are read from fields set at construction, never through an interface, and phase 1 measures
   the CoCo 2 and 3 before and after, with the profile refreshed if [the
   checklist](../../AGENTS.md#native-aot-pgo-maintenance) calls for it.
5. **The Dragon's BASIC gets its own dialect.** The token order differs, so a Dragon program is not a CoCo program: a
   `DragonBasicDialect` beside `ColorBasicDialect`, with DragonDOS's words, and a statement-hook table of its own for
   BASIC debugging.
6. **ROMs as sources.** The Brazilian and Mexican ROMs' Color and Extended BASICs are conditions in `ColorBasic.asm` and
   `ExtendedBasic.asm`, as the versions and `COCO3` are: each 8 KB differs from Tandy's in a few ranges. The Micro-SEP
   1600's Spanish BASIC is a source of its own. The Dragon's BASIC is a source of its own that takes its labels and
   comments from the CoCo's where the code is the same. Machines run on dumps until then.
7. **Designed from documents.** As [AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure) says: the
   documents and dumps first; MAME run as an oracle (its `trs/dragon.cpp`, `trs/coco12.cpp` and
   `bus/coco/dragon_fdc.cpp` are BSD-3 by their own lines, read only after a part is designed and tested); XRoar and
   other GPL emulators never read.

## Phases

Each phase is one or two pull requests, and ends with the machine usable for what it covers.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Documents | Answer the [questions](#questions-for-phase-0). The documents and ROM sets in hand are already in the plans repository. | Each question has a cited answer, or is Jeremy's to decide |
| 1. The board | Built: `CocoBoard`, with the clock, field, keyboard rows, printer or serial port and RAM strap, and the Dragon 32's. | Done: the CoCo tests pass, one of them with the Dragon ROM added to its list of memory areas, and the CoCo 2 and 3 run at their speed before it (29.4 against 29.2 ns a cycle, and 41.1 against 40.8, the best of 80 runs of 2 million cycles each, within the runs' noise) |
| 2. Dragon 32 | Built: the `dragon` launch, ROM loading; tapes, with cut leaders made whole, and cartridges (`.dgn`); the debugger, extension and Desktop entries | Done: its ROM boots and types the same screens as MAME; TOSEC's Chuckie Egg and Donkey King load from tape and start, and two cartridges start; `LLIST` prints |
| 3. Dragon 64, Tano, 200 | Built: the ACIA, the second ROM and 64K mode; the Tano's NTSC board; `dragon64` the default model | Done: `EXEC 48000` reaches 64K mode and survives a reset, with MAME's screens; serial `LLIST` works. `DLOAD` can't, by [a fault in the ROM](../Dragon.md#what-differs), and does with it mended |
| 4. DragonDOS | Built: the cartridge and its WD2797, with the side select and `L` flag; `.vdk` as a codec that keeps its header; SuperDOS E7T on Tandy's controller, and other DOSes with `dosRom` | Done: a disk DragonDOS formats and saves to is MAME's byte for byte, and changed disks save. MAME's SuperDOS controller fails every command, so SuperDOS is checked by reading back |
| 5. BASIC | Built: `DragonBasicDialect`, tokenizing as the ROM does; the BASIC thread, breakpoints and variables | Done: typed lines are stored as the library tokenizes them, and a program steps, in the 64K mode too |
| 6. Brazilian and Mexican machines | Built: CP 400, MX-1600, Color 64 and CD-6809 as `coco` models, with Prológica's and Codimex's disk ROMs, the Micro-SEP 1600 with its ROM at `$F000-$FEFF` and Spanish words, and the Model 3 as a CoCo 3 | Done: each types, runs and saves to disk with MAME's screens and bytes, loads a CoCo's tape, and debugs its BASIC |
| 7. ROM sources | Built: the clones' BASICs, with the Micro-SEP 1600's Spanish one, the CP 450's Disk BASIC, the BASIC of every Dragon, the 200-E's too, and DragonDOS 1.0. Left without a source: Codimex's disk ROM, which is ADOS 1.02 (A. J. Flexser's) with other messages, not Tandy's, and SuperDOS | Done: each builds to its dump's bytes, and launches and tests fall back to the build |
| 8. Dragon 200-E | Its character ROM ([layout](#the-dragon)) and Spanish keyboard | Its lowercase and accents show as in MAME |

After these, if wanted: OS-9 for the Dragon 64 (the disks are in hand [9]) and FLEX (none found), the Dragon
Professional, the sound and speech cartridges MAME lists, and the SDK's `dragon` target header.

## Questions for phase 0

1. Whether the Dragon 32 was built with the 14.32 MHz crystal of its drawing or the 64's 14.218 MHz, which MAME uses for
   both. The board takes 14.218 MHz until something settles it.
2. What a PAL Dragon shows for the 256-dot two-color modes that make artifact colors on NTSC. The board shows none until then.
3. The 200-E's keyboard matrix.
4. How a PAL-M set shows the 256-dot two-color modes, whose artifact colors depend on NTSC's. No source was found; the
   Brazilian machines show none until a launch's `artifacts` asks for NTSC's.
5. The Color 64's video standard, which its manual does not name. It is taken to be PAL-M.
6. How the Micro-SEP 1600's ROM at `$F000-$FEFF`, which its lower half jumps to, shares `$C000-$FEFF` with a cartridge
   such as the disk controller. Answered by MAME, not by a drawing: the ROM keeps its place, and the cartridge has
   `$C000-$EFFF`.

## Documents and dumps

In the plans repository's `RetroCore/assets`, each folder with a `README.txt` of sources; `SHA256SUMS` has the digests.
The text beside a scan is OCR, to be checked against it.

1. `docs/dragon/inside-the-dragon-1983`: Smeed and Sommerville, *Inside the Dragon* (Addison-Wesley, 1983): input and
   output (chapter 8), the chips' data sheets (appendixes 1-4), the Dragon 64 (5), the PIAs, tokens and ROM entry points
   (7) and DragonDOS (8).
2. `docs/dragon/dragon-64-supplement`: *Dragon 64 Supplement* (Dragon Data, 1983).
3. `docs/dragon/dragon-32-basic-manual` and `dragondos-introduction-1983`: the BASIC and DragonDOS manuals.
4. `docs/dragon/mc6847-1984` and `mc6883-advance-sheet`: Motorola's VDG and SAM data sheets.
5. `docs/dragon/wd279x-02`: Western Digital's WD279X-02 data sheet.
6. `dragon-media`: TOSEC's Dragon set of 2012, 694 titles, mostly tapes. Commercial software, never shipped.
7. `dragon-roms` and `coco-clone-roms`: MAME's sets for the Dragons and Color Computer clones above, planned and not,
   with the Dragon disk and sound cartridges. `mame-0.289 -verifyroms` finds all of them good.
8. `docs/dragon/schematics`: Dragon Data's drawings of the Dragon 32 (SA2120, 1982) and 64 (CD 41505, 1983) boards, and
   the DragonDOS and Cumana controllers.
9. `dragon-os9`: OS-9 Level One 1.2 for the Dragon 64, and its user guide. Proprietary, never shipped.
10. `docs/coco-clones`: the CP 400's technical manual and schematic, the Color II's, MX-1600's, CD-6809's and Color 64's
    manuals, and the CD-6809's schematics, from datassette.org. In Portuguese.
11. go4retro, [Expanding the MC6847: Deciphering the Interface, Part 2](https://www.go4retro.com/2024/11/), 2024.

Still to find: schematics of the Tano, 200-E, MX-1600 and Color 64, and any manual or schematic for the Micro-SEP
machines. The [Dragon Archive](https://archive.worldofdragon.org/) is where 8, 9 and the DragonDOS manual came from.
