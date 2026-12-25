# MSX and MSX2

MSX is a standard that many makers built from 1983: a Z80, a TMS9918A, an AY-3-8910 and Microsoft's MSX BASIC, wired
alike, so that a cartridge or tape runs on all of them. The MSX2 of 1985 adds screens, memory and a clock, and still runs
what the MSX does. Retrocore has one of each, built from the schematics in their service manuals:

| `model` | Machine | Has |
| --- | --- | --- |
| `svi728` | Spectravideo SVI-728 (1984), an MSX | MSX BASIC 1.0, 64 KB of RAM, a TMS9918A with 16 KB, and two [disk drives](#disks) if you like |
| `nms8250` | Philips NMS 8250 (1986), an MSX2 | MSX BASIC 2.1, 128 KB of RAM, a V9938 with 128 KB, a clock that keeps its settings, and two disk drives |

[`MsxMachine`](../src/Retrocore.Machines.Msx/MsxMachine.cs) runs both. [The backlog](backlog/Msx.md) has what comes next:
more models.

## The ROM

The SVI-728's 32 KB ROM is the BIOS and MSX BASIC 1.0. The SDK has its source,
[`Msx.asm`](../src/Retrocore.Machines.Msx/Roms/Msx.asm) and what it includes, which assembles to the same bytes and is
what the machine runs when no folder has been set for dumps and the cache has none. The debugger shows that source, so
you can step into a BIOS call or break in a BASIC statement's routine; [its log](conversions/Msx.md) says where the
names come from.

With the `roms` option `auto` (the default), a dump is used if there is one: MAME's `svi728` set, whose file is
`728bios.rom`, in `romDirectory`, else `RETROCORE_MSX_ROMS`, else the cache's `msx-roms/extract`, there or in its
`svi728` folder. A folder you set must have the file; the source's build doesn't stand in for it. `sdk` takes the
source's build whatever dumps there are, and `dumps` refuses the launch without one.

The disk drives need a second ROM, which has no source: MAME's `fscf351` set, whose file is `fs_cf351.rom`, in the same
places or an `fscf351` folder there.

The NMS 8250's ROMs have no source either, so it needs MAME's `nms8250` set, in the same places or an `nms8250` folder
there: `d23c256eac.ic119`, the BIOS and BASIC, `d23128ec.ic118`, their extension, and `v1.08.ic117` for the drives.

## Launching

`"machine": "msx"` starts the SVI-728, and with `"model": "nms8250"` the NMS 8250. Start Machine and the Desktop's
machine list have both.

| Option | What it does |
| --- | --- |
| `model` | `svi728` (the default) or `nms8250` |
| `roms` | `auto` (the default), `sdk` or `dumps`: [where the ROM comes from](#the-rom) |
| `video` | `ntsc` (the default), the TMS9918A at 60 Hz, or `pal`, the TMS9929A at 50 Hz. The NMS 8250 is always PAL |
| `cartridge` | A `.rom` or `.bin` image of a cartridge's ROM |
| `cartridgeBoard` | The [board](#cartridges) the cartridge is on, when `auto` (the default) takes it for another |
| `cartridgeRam` | A file that keeps the cartridge's RAM between sessions, as its battery does |
| `cartridge2`, `cartridge2Board`, `cartridge2Ram` | The same three for the NMS 8250's second slot |
| `disks` | Images for drives A and B, which fit the [disk interface](#disks) |
| `diskController` | `true` fits the disk interface with no disk in it, as the NMS 8250 has it; `false` leaves it out and refuses `disks` |
| `time` | The NMS 8250's clock's time to start at, such as `1986-09-15T09:30:00`; the PC's by default |
| `batteryRam` | A file that keeps the NMS 8250's [clock's memory](#the-msx2) between sessions, as its battery does |
| `cassette` | A `.cas` tape or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape's motor is on; `false` plays it at its own speed |
| `printer` | One of the [printers](Printers.md) on the parallel port |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `basic` | A [BASIC program](#msx-basic), such as `game.msx.bas`, to load and run |
| `bootSeconds` | How long the ROM runs before a program loads: 6 seconds, which takes BASIC to its prompt, or 10 with the disk interface, to its question for the date, and 12 on the NMS 8250; 0 with no program |

A program or source file goes in RAM at `$C000` unless it says otherwise. BASIC keeps the RAM at `$8000`-`$FFFF` in the
memory map and its own work area above about `$F380`, so a program there can call the BIOS, whose ROM stays at
`$0000`. A project targets them as `msx` and `nms8250`, in the `bare` environment.

## MSX BASIC

A listing with a name such as `game.msx.bas`, or a first line of `' retrocore msx`, is MSX BASIC. VS Code colors it and
checks it as you type, and a launch's `basic` option loads it and types `RUN`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Squares",
    "machine": "msx",
    "basic": "${workspaceFolder}/squares.msx.bas"
}
```

The BASIC thread has breakpoints on lines and statements, steps, GOSUBs on the call stack, FOR loops, and the variables
and arrays, which can be changed. Set Next Statement moves to another line, and the BASIC filters stop at errors and at
STOP, END and Ctrl+STOP. A subroutine that `ON INTERVAL`, `ON KEY` or another event calls has the statement it
interrupted as its caller. The Debug Console works out expressions as BASIC does, with its 14 digits and types; `RND`,
`TIME`, `VPEEK`, `STICK` and the others that read the machine aren't available there. With disk drives the program has
less memory, and on the SVI-728 the launch presses Return at Disk BASIC's question for the date. While BASIC is at its
prompt, **Retrocore: Open BASIC Program** edits the program in memory.

On an [MSX-DOS disk](DiskImages.md#text-and-basic) a program that `SAVE` made opens as a listing, and a `.bas` file copied
to one is a program there.

The debugger finds BASIC by the statement loop's place in the ROM, which is the same in the SVI-728's and the NMS
8250's. Their reserved words are the same too: BASIC 2.1's new statements, such as `SET PAGE` and `COLOR=`, start with
words that 1.0 already had. A listing here always makes the same program again. Where the text that LIST writes would
not, as with two numbers side by side, it has bytes in hexadecimal, such as `{$1D}`. The pointer over a word shows how it
is written and what it does, with what the MSX2 adds.

## Cartridges

The BIOS looks for `AB` at `$4000` and `$8000` and starts the program whose address follows. An image doesn't say where
it goes, so its header decides: `$8000` for one of up to 16 KB that starts there, `$0000` for one with a header 16 KB in
and none at its start, or of more than 48 KB, and `$4000` for the rest. A cartridge can go in or out while the machine
runs; it starts at the next reset ([CartridgeSlots.md](CartridgeSlots.md)).

The NMS 8250 has two slots, `cartridge` and `cartridge2`. The BIOS starts the first slot's program before the second's,
so a cartridge that works with another, such as Konami's Game Master 2 with one of their games, goes in the first.

An image of more than 64 KB is on a board that shows a part of it at `$4000`-`$BFFF` and switches the parts, the banks,
when the program writes to certain ROM addresses:

| `cartridgeBoard` | Bank | Written to switch | Also has |
| --- | --- | --- | --- |
| `standard` | None: up to 64 KB | | |
| `konami` | 8 KB | `$6000`, `$8000` and `$A000`, each through the next 8 KB; bank 0 stays at `$4000` | |
| `konami-scc` | 8 KB | `$5000`, `$7000`, `$9000` and `$B000`, each through the next 2 KB | The SCC sound chip, which bank `$3F` at `$9000` shows at `$9800` |
| `ascii8` | 8 KB | `$6000`, `$6800`, `$7000` and `$7800`, each through the next 2 KB | |
| `ascii8-ram` | 8 KB | The same | 8 KB of RAM, the bank after the ROM's last |
| `ascii16` | 16 KB | `$6000` and `$7000`, each through the next 2 KB | |
| `ascii16-ram` | 16 KB | The same | 2 KB of RAM, bank `$10` |
| `game-master-2` | 8 KB | `$6000`, `$8000` and `$A000`, each through the next 4 KB; bank 0 stays at `$4000` | 8 KB of RAM |
| `r-type` | 16 KB | `$7000`-`$7FFF`; the last bank stays at `$4000` | |

The image doesn't name its board. `auto` counts the program's writes to the addresses that each board's games
usually write, and looks for the values that select RAM. If a game stops at a blank or broken screen, name another
board. A smaller image is taken as `standard`, so one of 64 KB or less that switches banks needs its board named.
Boards that only one or two games used, such as Cross Blaim's and the Konami Synthesizer's, aren't here.

The RAM holds saved games. Name a file with `cartridgeRam` to keep it, and another with `cartridge2Ram` for the second
slot's: the file is read as the cartridge goes in, if it exists, and written as the session ends, at the recovery
journal's checkpoints and as the cartridge comes out. It is the launch's cartridge's alone. Another one put in while
the machine runs has RAM only until it comes out or the machine stops.

The banks' addresses are the ones that the games of each board write. The SCC's test register and the effects of
changing its registers in the middle of a sample aren't modeled, and nothing says how loud a cartridge is beside the
machine's own sound, so a channel of the SCC is as loud as one of the AY-3-8910's.

## Disks

On the SVI-728 `disks`, or `diskController` alone, puts a disk interface with two 3½-inch drives on the expansion bus.
The machine starts from the disk in drive A if it has MSX-DOS, and otherwise in Disk BASIC, which asks for the date
first: press Enter. In BASIC `FILES` lists a disk, `RUN"NAME.BAS"` runs a program and `CALL SYSTEM` goes back to
MSX-DOS, where `BASIC` starts BASIC. An `AUTOEXEC.BAS` runs by itself, as many games' disks do.

A `.dsk` image has the disk's 512-byte sectors in order, each track's first side and then its second, as an Atari ST's
`.st` has, so the drive shows its format as `ST`. The boot sector gives the disk's shape, or else its size does. The
drives read IMD, DMK, HFE and flux captures too, and save all but the captures. Double density is all the
interface has.

`CALL FORMAT` in BASIC, or `FORMAT` in MSX-DOS, formats a disk, as the ROM asks:

| Answer | Tracks and sides | Holds |
| --- | --- | --- |
| 1, one side | 40, one | 180K |
| 2, two sides | 40, two | 360K |
| 3, one side, double track | 80, one | 360K |
| 4, two sides, double track | 80, two | 720K |

The Desktop makes new disks of the last two shapes, and so does [`media new`](DiskImages.md) as `msx` and `msx-360`.
They start Disk BASIC. On the NMS 8250 the answers are 1, for 360K on one side, and 2, for 720K. For one that starts
MSX-DOS, format it on the machine and copy `MSXDOS.SYS` and `COMMAND.COM` to it.

The interface takes some of BASIC's memory for its buffers. A program that needs all of it, as some tapes and cartridges
do, wants the machine without drives: `diskController` `false` on the NMS 8250.

## Tapes

A tape moves only while the BIOS runs its motor, so it is loaded by typing one of these:

| Written with | Loads with |
| --- | --- |
| `CSAVE"NAME"` | `CLOAD`, then `RUN` |
| `SAVE"CAS:NAME"` | `RUN"CAS:"` |
| `BSAVE"CAS:NAME",...` | `BLOAD"CAS:",R` |

A `.cas` file has the bytes of each block after an 8-byte marker, `1F A6 DE BA CC 13 7D 74`, that stands for the
block's leader. Opening one on the Desktop types the command for the tape's first file. It plays at 1200 baud;
what BASIC saves is recorded at 1200 or 2400 baud, as `SCREEN,,,1` or `SCREEN,,,2` sets.

## The keyboard and joysticks

Keys type their characters. The others are:

| PC | MSX |
| --- | --- |
| Pause | STOP, which pauses a BASIC program |
| Ctrl+C | CTRL+STOP, which breaks it |
| End | SELECT |
| Insert, Delete, Home, Tab, Esc, arrows | The same |
| F1 to F10, or VS Code's buttons | F1 to F10 |
| Ctrl+letter | CTRL with the letter; Ctrl+L is CLS. H, I, J, K, M, R and X have the codes of BS, TAB, RETURN, HOME, RETURN, INS and SELECT, and press those keys |

Each key is held for three frames and let go for three, because the BIOS scans the keyboard at every third interrupt.
GRAPH, CODE and CAPS LOCK can't be typed yet. The first game controller is joystick 1 and the second joystick 2, and the
display's keys can be either.

## The MSX2

BASIC on the NMS 8250 has `WIDTH 80` and the V9938's screens:

| `SCREEN` | Shows |
| --- | --- |
| 0 | Text, 40 or 80 characters wide |
| 1 to 3 | What they do on an MSX |
| 4 | Screen 2 with the new sprites, which can have a color on each line |
| 5 | 256 by 212 dots in 16 colors |
| 6 | 512 by 212 in 4 |
| 7 | 512 by 212 in 16 |
| 8 | 256 by 212 in 256 |

`COLOR=(n,r,g,b)` picks the colors, from 512. The picture has every dot and line of a PAL television's, 568 by 588 with
its border, so interlaced screens and those of 512 dots show whole.

The clock starts at the PC's time, or the launch's `time`, and Disk BASIC takes the date from it without asking. It has
26 digits of memory, where `SET SCREEN`, `SET BEEP`, `SET TITLE`, `SET PROMPT` and `SET PASSWORD` store what the machine
starts with; the last three share their place, so it keeps the last one set. Name a file with `batteryRam` to keep the
memory: the file is read as the machine starts, if it exists, and written as the session ends and at the recovery
journal's checkpoints.

## The SVI-728

- **The Z80** runs at 3.579545 MHz. Each opcode fetch gets one wait clock.
- **Slots:** the 8255's port A picks one of four for each 16 KB of memory: 0 is the ROM, which repeats at `$8000`, 1 the
  RAM, 2 the cartridge and 3 the expansion bus, empty or with the disk interface. The debugger shows the memory the Z80
  sees.
- **Ports:** the printer at `$90`-`$91`, the video at `$98`-`$99`, the AY-3-8910 at `$A0`-`$A2` and the 8255 at
  `$A8`-`$AB`.
- **The disk interface** is the SVI-707's, from its schematic: an FD1793, whose registers are at `$7FB8`-`$7FBB`, a
  latch for the drive, side and motors at `$7FBC`, which reads the chip's two requests, and 16 KB of ROM at `$4000`. The
  SVI-707 had a 5¼-inch drive and no dump of its ROM was found, so the ROM and drives are National's FS-CF351 and
  FS-FD351 (1985), whose ROM uses the same registers and bits. The board repeats all of it every 16 KB. National's ROM
  uses the repeated registers but would start twice and take more memory if it was repeated too, so here it is at
  `$4000` alone. The SVI-707's second ROM, for CP/M, isn't here.
- **Sound:** the AY-3-8910, the 8255's bit that clicks for a key, and a cartridge's SCC.

## The NMS 8250

What isn't here is as on the SVI-728.

- **Slots:** 0 is the ROM, at `$0000`-`$7FFF` alone, 1 and 2 the cartridges, and 3 is four more, which
  the byte at `$FFFF` picks for each 16 KB: 3-0 the extension ROM, 3-2 the RAM and 3-3 the disk interface; 3-1 is empty.
- **The RAM** is eight segments of 16 KB. Ports `$FC`-`$FF` choose the one that each 16 KB of memory shows.
- **The video** is a V9938 at ports `$98`-`$9B`, whose light pen, mouse and digitizer inputs aren't here.
- **The clock** is an RP5C01 at ports `$B4` and `$B5`, which answers while bit 7 of port `$F5` is set.
- **The disk interface** is a WD2793 with its registers at `$7FF8`-`$7FFF`, repeated in every 16 KB. The board
  has a connector for each of two drives, and both are fitted here.

## How it is checked

`MsxRomSourceTests` compare the source's build with the ROM: its hash, and with the dump at hand every byte. The tests that
run the ROM take the build when there is no dump.

`MsxOracleTests` match MAME 0.289's `svi728` instruction for instruction, with T-states and registers, for the first 1.6
seconds, and dot for dot, within a frame, on BASIC's screen and 17 cartridges' at 7.9 seconds. MAME's picture runs on a
rounded clock, which later moves an interrupt by an instruction. With the disk interface and MSX-DOS 1.03, 1.8 or no
disk, the screens match too. `MsxDiskTests` run MSX-DOS and Disk BASIC, which lists, copies, formats and saves.

`Msx2OracleTests` match MAME's `nms8250` for the first 1.8 seconds, with the V9938 and the clock set to come up as MAME's
do, and its pictures in every mode and of two cartridges. Four of SCREEN 8's sprite colors are the V9938 data book's, not MAME's.
`Msx2RomTests` format, save and copy disks in BASIC and read, set and keep the clock.

`MsxBasicDialectTests` have the ROM itself store and list about 4,000 made-up lines and those of the BASIC programs on
MAME's tapes, and `MsxBasicEvaluatorTests` have it work out expressions; `MsxBasicDebuggingTests` run programs in the
debugger. `MsxRomTests` type, save and load programs in BASIC, and `MsxDebugTargetTests` load tapes as the Desktop does.
