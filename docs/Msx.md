# MSX, MSX2, MSX2+ and MSX turbo R

MSX is a standard that many makers built from 1983: a Z80, a TMS9918A, an AY-3-8910 and Microsoft's MSX BASIC, wired
alike, so that a cartridge or tape runs on all of them. The MSX2 of 1985 adds screens, memory and a clock, and the MSX2+
of 1988 more colors, sideways scrolling and often FM music. The MSX turbo R of 1990 adds a second processor, the R800,
several times as fast as the Z80 beside it, and recorded sound. Each still runs what came before. Retrocore has one of
each, and Yamaha's music computer, built from their makers' schematics:

| `model` | Machine | Has |
| --- | --- | --- |
| `svi728` | Spectravideo SVI-728 (1984), an MSX | MSX BASIC 1.0, 64 KB of RAM, a TMS9918A with 16 KB, and two [disk drives](#disks) if you like |
| `cx5m` | Yamaha CX5M (1984), an MSX | MSX BASIC 1.0, 32 KB of RAM, a TMS9929A with 16 KB, an [FM synthesizer](#the-cx5ms-music) with a music keyboard and MIDI, and two disk drives if you like |
| `nms8250` | Philips NMS 8250 (1986), an MSX2 | MSX BASIC 2.1, 128 KB of RAM, a V9938 with 128 KB, a clock that keeps its settings, and two disk drives |
| `fsa1wx` | Panasonic FS-A1WX (1988), an MSX2+ for Japan | MSX BASIC 3.0, 64 KB of RAM, a V9958 with 128 KB, FM music, Kanji, a clock that keeps its settings, a disk drive and built-in programs |
| `fsa1st` | Panasonic FS-A1ST (1990), an MSX turbo R for Japan | An R800 beside the Z80, MSX BASIC 4.0 and MSX-DOS2, 256 KB of RAM, PCM sound and what the FS-A1WX has, but no cassette port |

[`MsxMachine`](../src/Retrocore.Machines.Msx/MsxMachine.cs) runs them all. The [documents](#documents)
it follows are listed at the end.

## The ROM

The SVI-728's 32 KB ROM is the BIOS and MSX BASIC 1.0. The SDK has its source,
[`Msx.asm`](../src/Retrocore.Machines.Msx/Roms/Msx.asm) and what it includes, which assembles to the same bytes and is
what the machine runs when no place of yours in [the ROM library](Roms.md) has the ROM. The debugger shows that
source, so you can step into a BIOS call or break in a BASIC statement's routine; [its log](conversions/Msx.md) says
where the names come from.

The library finds the ROMs of each model here, its disk interface and its FM unit. With a launch's `roms` as text, or a
`romDirectory`, [the older rule](Development.md#roms-dumps-or-the-sdks-build) finds them instead, as in the rest of this
section. With `auto`, a dump is used if there is one: MAME's `svi728` set, whose file is
`728bios.rom`, in `romDirectory`, else `RETROCORE_MSX_ROMS`, else the cache's `msx-roms/extract`, there or in its
`svi728` folder. A folder you set must have the file; the source's build doesn't stand in for it. `sdk` takes the
source's build whatever dumps there are, and `dumps` refuses the launch without one.

The disk drives need a second ROM, with MSX-DOS and Disk BASIC. The SDK has its source too,
[`DiskRom.asm`](../src/Retrocore.Machines.Msx/Roms/DiskRom.asm) ([its log](conversions/MsxDisk.md)), for the interface of
each model here. The SVI-728 and the CX5M have National's FS-CF351: MAME's `fscf351` set, whose file is `fs_cf351.rom`, in
the same places or an `fscf351` folder there, or without it the source's build, whichever ROM the BIOS is.

The CX5M's BIOS and BASIC are the same source with another `MODEL`, which the machine runs as the SVI-728 does, or MAME's
`yis503f` set, in the same places or a `yis503f` folder there: `yis503f.rom`. With `video` `ntsc` it is the CX5MU, on the
`cx5mu` set's `ym2301-23907.tmm23256p-2011`. Its FM unit's program has a source of its own,
[`FmUnit.asm`](../src/Retrocore.Machines.Msx/Roms/FmUnit.asm), or runs from the dump of it, `sfg05a.rom` of the
`msx_cart_sfg05` set, there or in a `msx_cart_sfg05` folder, by the same rule: a folder you set must have it, unless
`fmUnit` is `false`.

The NMS 8250's BIOS and BASIC, the FS-A1WX's and the FS-A1ST's are the same source too, and the rest of their ROMs have
theirs, so these computers also run on the source's builds, by the same rule. Only the Panasonics' built-in programs, the
word processor and the others that `programSwitch` starts, have no source: on the build the place of those is empty, the
computers start BASIC, and `programSwitch` needs the dumps. In the library, choose `a1wxfirm.rom` as a file for
`fsa1wx/firmware`, or `a1stfirm.rom` for `fsa1st/firmware`. The debugger shows the sources where they run, whether it is
the build that runs or the dump, so you can break in `PALETTE`, `CALL KANJI` or `PLAY #2`.

| Source | What | In |
| --- | --- | --- |
| [`ExtensionRom.asm`](../src/Retrocore.Machines.Msx/Roms/ExtensionRom.asm) ([log](conversions/MsxExtension.md)) | The BIOS's and BASIC's extension, 16 KB | All three |
| [`KanjiDriver.asm`](../src/Retrocore.Machines.Msx/Roms/KanjiDriver.asm) ([log](conversions/MsxPanasonic.md)) | The Kanji driver, 32 KB | The Panasonics |
| [`FmMusic.asm`](../src/Retrocore.Machines.Msx/Roms/FmMusic.asm) (the same log) | FM music's statements, 16 KB | The Panasonics |
| [`KanjiCharacters.asm`](../src/Retrocore.Machines.Msx/Roms/KanjiCharacters.asm) (the same log) | The Kanji's shapes, 256 KB, which take a few seconds to build at a launch | The Panasonics |
| `DiskRom.asm`, as above | MSX-DOS 1 and Disk BASIC, 16 KB | All three |
| [`MsxDos2.asm`](../src/Retrocore.Machines.Msx/Roms/MsxDos2.asm) ([log](conversions/MsxDos2.md)) | MSX-DOS2, 48 KB in three banks, of which the debugger shows the one that is there, and its kernel's lines in RAM | The FS-A1ST |

Their dumps are in the same places, there or in a folder with the set's name:

- **NMS 8250**, MAME's `nms8250` set: `d23c256eac.ic119`, the BIOS and BASIC, `d23128ec.ic118`, their extension, and
  `v1.08.ic117` for the drives, for which the build stands in when it alone is missing.
- **FS-A1WX**, `fsa1wx`: `a1wxbios.rom`, the BIOS and BASIC, `a1wxext.rom`, their extension, `a1wxkdr.rom`, the Kanji
  driver, `a1wxmusp.rom`, FM music's statements, `a1wxfirm.rom`, the built-in programs, `a1wxkfn.rom`, the Kanji's shapes,
  and `a1wxdisk.rom` for the drive, as the NMS 8250's.
- **FS-A1ST**, `fsa1st`: `a1stfirm.rom`, 4 MB with all of its programs, the BIOS, BASIC and the disk interface's 64 KB
  among them, and `a1stkfn.rom`, the Kanji's shapes.

### ROMs with symbols and no source

Each ROM with a source also has a **symbol file**, but for the Kanji's shapes, which are data. It is in
[`Roms/Symbols`](../src/Retrocore.Machines.Msx/Roms/Symbols), with its names, documentation and addresses but none of
its instructions. Where the source isn't there, the debugger makes a listing from the file and the installed ROM, and
stops, steps and sets breakpoints in it. Computers whose ROMs have the same names share a file. BASIC debugging needs
neither. A source of your own, in `Sdk\Roms\Msx` in Retrocore's data folder with the SDK's name (`Msx.asm`,
`DiskRom.asm`), is used in place of either. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has the
rules, which are the same here.

`Retrocore.Debug --symbols msx <folder>` makes the files again after a change to a source.

## Launching

`"machine": "msx"` starts the SVI-728, with `"model": "cx5m"` the CX5M, with `"model": "nms8250"` the NMS 8250, with `"model": "fsa1wx"` the FS-A1WX
and with `"model": "fsa1st"` the FS-A1ST. Start Machine and the Desktop's machine list have all five.

| Option | What it does |
| --- | --- |
| `model` | `svi728` (the default), `cx5m`, `nms8250`, `fsa1wx` or `fsa1st` |
| `roms` | [Where the ROMs come from](#the-rom): the sets and chips of [the ROM library](Roms.md), or `auto`, `sdk` or `dumps` |
| `video` | `ntsc` (the default), the TMS9918A at 60 Hz, or `pal`, the TMS9929A at 50 Hz, which is the CX5M's default. The NMS 8250 is always PAL and the FS-A1WX and FS-A1ST NTSC |
| `cartridge` | A `.rom` or `.bin` image of a cartridge's ROM |
| `cartridgeBoard` | The [board](#cartridges) the cartridge is on, when `auto` (the default) takes it for another |
| `cartridgeRam` | A file that keeps the cartridge's RAM between sessions, as its battery does |
| `cartridge2`, `cartridge2Board`, `cartridge2Ram` | The same three for the second slot of the others |
| `disks` | Images for drives A and B, which fit the [disk interface](#disks); the FS-A1WX and FS-A1ST have one drive |
| `fmUnit` | `false` takes the CX5M's [FM unit](#the-cx5ms-music) out, as the YIS503F was sold |
| `diskController` | `true` fits the disk interface with no disk in it, as the models with a drive built in always have it; `false` leaves it out and refuses `disks` |
| `time` | The time an MSX2's or later machine's clock starts at, such as `1986-09-15T09:30:00`; the PC's by default |
| `batteryRam` | A file that keeps an MSX2's or later machine's [clock's memory](#the-msx2) between sessions, as its battery does, and on the FS-A1WX and FS-A1ST the 16 KB of RAM that the built-in programs use |
| `programSwitch` | `true` turns on the switch on the front of the FS-A1WX or FS-A1ST, which starts its [built-in programs](#the-msx2-1); it needs the [dumps](#the-rom) |
| `cassette` | A `.cas` tape or a `.wav` recording; the FS-A1ST takes none |
| `fastCassette` | Runs as fast as it can while the tape's motor is on; `false` plays it at its own speed |
| `printer` | One of the [printers](Printers.md) on the parallel port |
| `screen` | `color` (the default), `tv` with NTSC ([a color television](#on-a-television)), `white`, `green` or `amber` |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `basic` | A [BASIC program](#msx-basic), such as `game.msx.bas`, to load and run |
| `bootSeconds` | How long the ROM runs before a program loads: 6 seconds, which takes BASIC to its prompt, or 10 with the disk interface, to its question for the date, a second more on the CX5M, 12 on the NMS 8250 and 20 on the FS-A1WX and FS-A1ST; 0 with no program |

A program or source file goes in RAM at `$C000` unless it says otherwise. BASIC keeps the RAM at `$8000`-`$FFFF` in the
memory map and its own work area above about `$F380`, so a program there can call the BIOS, whose ROM stays at
`$0000`. A project targets them as `msx`, `cx5m`, `nms8250`, `fsa1wx` and `fsa1st`, in the `bare` environment.

## On a television

An NTSC machine can be shown on a color television (`"screen": "tv"`): softer, with colors that run into their neighbors.
The picture of an SVI-728 or CX5M for NTSC is as the [ColecoVision](ColecoVision.md#the-machine)'s. The FS-A1WX's and the FS-A1ST's
V9958 draws up to three dots to a cycle of the color subcarrier, so text of 80 columns has colored fringes and is hard to
read. A line of its is 228 cycles too, and the FS-A1WX's encoder has the subcarrier from it, so false colors stand still.
Which ones they are is assumed, as on the ColecoVision. A PAL machine has no such choice.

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
less memory, and on the SVI-728 and CX5M the launch presses Return at Disk BASIC's question for the date. While BASIC is at its
prompt, **Retrocore: Open BASIC Program** edits the program in memory.

On an [MSX-DOS disk](DiskImages.md#text-and-basic) a program that `SAVE` made opens as a listing, and a `.bas` file copied
to one is a program there.

The debugger finds BASIC by the statement loop's place in the ROM, which is the same in all five. Their
reserved words are the same too: the new statements of the later BASICs, such as `SET PAGE`, `COLOR=` and `SET SCROLL`,
start with words that 1.0 already had. A listing here always makes the same program again. Where the text that LIST writes would
not, as with two numbers side by side, it has bytes in hexadecimal, such as `{$1D}`. The pointer over a word shows how it
is written and what it does, with what the MSX2 adds.

## Cartridges

The BIOS looks for `AB` at `$4000` and `$8000` and starts the program whose address follows. An image doesn't say where
it goes, so its header decides: `$8000` for one of up to 16 KB that starts there, `$0000` for one with a header 16 KB in
and none at its start, or of more than 48 KB, and `$4000` for the rest. A cartridge can go in or out while the machine
runs; it starts at the next reset ([CartridgeSlots.md](CartridgeSlots.md)).

All but the SVI-728 have two slots, `cartridge` and `cartridge2`, though the CX5M's drives take the second. The BIOS starts the first slot's program before the second's,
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

On the SVI-728 `disks`, or `diskController` alone, puts a disk interface with two 3½-inch drives on the expansion bus,
and on the CX5M in the second cartridge slot.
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
They start Disk BASIC. On the NMS 8250 the answers are 1, for 360K on one side, and 2, for 720K. The FS-A1WX and FS-A1ST ask for
the drive first, A, and then the same two, and format each side twice, so 720K takes over two minutes. For a disk that
starts MSX-DOS, format it on the machine and copy `MSXDOS.SYS` and `COMMAND.COM` to it.

The interface takes some of BASIC's memory for its buffers. A program that needs all of it, as some tapes and cartridges
do, wants the machine without drives: `diskController` `false` on all but the SVI-728 and CX5M.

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
| F11, or VS Code's **Caps** | CAPS LOCK, which stays on until it is pressed again |
| Ctrl+letter | CTRL with the letter; Ctrl+L is CLS. H, I, J, K, M, R and X have the codes of BS, TAB, RETURN, HOME, RETURN, INS and SELECT, and press those keys |

Each key is held for three frames and let go for three, because the BIOS scans the keyboard at every third interrupt.
GRAPH and CODE can't be typed yet; the FS-A1WX and FS-A1ST have [keys of their own](#the-msx2-1). The first game controller is joystick
1 and the second joystick 2, and the display's keys can be either.

## The CX5M's music

`CALL MUSIC` in BASIC starts the FM unit's program: a synthesizer with 48 voices, automatic accompaniment and a recorder, whose
screen the cursor keys, Space and the function keys work. Its music keyboard has 49 keys, four octaves from C to C. The PC's
keys play it while **Piano** is on in VS Code, or between one press of F12 and the next on the Desktop:

| Keys | Play |
| --- | --- |
| Z X C V B N M , . / | The white keys from the C below middle C |
| S D, G H J, L ; | The black keys between them |
| Q W E R T Y U I O P [ ] | The white keys from middle C |
| 2 3, 5 6 7, 9 0, = | The black keys between them |

They go by their place on a United States keyboard. Turn it off to type; keys with Ctrl are the computer's either way.

The debugger shows the program's source ([its log](conversions/MsxFmUnit.md) says how it was written), and with it the
driver that other programs call: the Music BIOS, whose entries are at the start of the ROM, and which play up to 13
instruments from lists of events.

MIDI IN takes the bytes that the host **sends** to the MIDI ports, with their buttons in the list of devices, and MIDI OUT
goes to a file ([Devices.md](Devices.md)).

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

## The MSX2+

BASIC on the FS-A1WX starts in `SCREEN 1`, 29 characters wide, and has what the NMS 8250's has, and:

| Statement | Does |
| --- | --- |
| `SCREEN 10`, `SCREEN 11` | 256 by 212 dots, each in one of 12,499 colors or one of the 16 that `COLOR=` picks; text and drawing use the 16 in 10 |
| `SCREEN 12` | 256 by 212 dots in 19,268 colors |
| `SET SCROLL x,y` | Moves the picture by single dots, sideways too |
| `CALL MUSIC` | Turns on the YM2413, whose nine FM channels `PLAY #2` then plays |
| `CALL KANJI` | Shows Japanese text, 16 dots tall |

Four dots side by side share their color in the screens of thousands, and differ in brightness.

The picture is 568 by 486 with its border, every dot and line of an NTSC television's. The machine starts BASIC, or the
disk or cartridge in it. With `programSwitch` `true` it starts Panasonic's own programs: a menu, in Japanese, with a word
processor. The programs have 16 KB of RAM of their own that the battery keeps, which `batteryRam`'s file has after the
clock's 26 digits, 16,410 bytes in all.

The keyboard is Japanese. Characters are typed as they are elsewhere, and the backslash is the yen sign, which has its
code. Its other keys are on buttons in VS Code and on these keys:

| Desktop | VS Code | FS-A1WX |
| --- | --- | --- |
| F12 | **Kana** | かな: the keys type the kana on them, in JIS order, until it is pressed again. In the word processor, it changes between hiragana and katakana |
| Shift+F12 | **Romaji** | SHIFT+かな: letters spell kana, until it is pressed again |
| Page Down | Page Down, **Execute** | 実行, Execute |
| Page Up | Page Up, **Cancel** | 取消, Cancel |

A number starts one of the menu's programs, and 1 is the word processor. It takes kana spelled in letters from the
start, and SELECT changes between that and the kana on the keys. `nn` is ん: type `nihonngo`, press Space until the kanji
are right, and then Execute; Cancel brings back the kana. It keeps the words it learns in the battery's RAM.

## The MSX turbo R

The FS-A1ST has two processors, a Z80 and an R800, which take turns: one stops while the other runs. BASIC 4.0 starts on
the R800, with the ROMs copied to RAM, where they are faster; a loop runs over six times as fast as on the Z80. A disk
with MSX-DOS 1 starts on the Z80, and so does BASIC with `diskController` `false`.

A program changes processors with the BIOS's `CHGCPU` at `$0180`: `A` is 0 for the Z80, 1 for the R800 with the ROMs
where they are, and 2 for it with them in RAM, plus `$80` to change the front's light too. `GETCPU` at `$0183` tells which
runs. The debugger has one thread, which follows the processor that runs through the change, so a step goes over a call to
`CHGCPU`; the first of the machine's hardware rows says which it is. It counts the R800's clocks, two for each of the Z80's.
The R800 runs the Z80's instructions, and two of its own that multiply: `MULUB A,B` puts `A` times `B`, `C`, `D` or `E` in
`HL`, and `MULUW HL,BC` puts `HL` times `BC` or `SP` in `DE` and `HL`. The assembler takes them in a project
whose `cpu` is `r800`, and after `.cpu R800`. The disassembly shows them while the R800 runs; to the Z80 they do nothing.

BASIC has what the FS-A1WX's has, and:

| Statement | Does |
| --- | --- |
| `CALL PCMREC(@a,b,r)` | Records from `a` to `b`, at a rate from 0, 15.75 kHz, to 3, 3.94 kHz. There is no microphone here, so it records silence |
| `CALL PCMPLAY(@a,b,r)` | Plays a recording, whose bytes are 128 for silence |
| `CALL PAUSE(n)` | Waits `n` milliseconds, on either processor |

Disk BASIC is MSX-DOS2's, with directories: `CALL MKDIR`, `CALL CHDIR`, `CALL RMDIR` and `CALL RAMDISK`.

The PAUSE key stops a program until it is pressed again: Shift+Pause on the Desktop, and the **Pause** button in VS Code. The other
keys, the built-in programs, which `programSwitch` starts, and their battery's RAM are as the FS-A1WX's.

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
- **Sound:** the AY-3-8910, the 8255's bit that clicks for a key, and a cartridge's SCC. They run when something looks or a
  block of samples is due ([on demand](OnDemandDevices.md)).
- **The cassette** has tones that the ROM makes and times itself. A 0 is one cycle of 1200 Hz and a 1 two cycles of 2400 Hz,
  or twice that at 2400 baud; a byte has a start bit, eight bits from the lowest, and two stop bits. A block starts with
  a long or a short header of 1s.
- **The video chips** in the SVI-728 were a TMS9118 or, for PAL, a TMS9129, which are a TMS9918A and a TMS9929A with other
  memory chips.

## The CX5M

What isn't here is as on the SVI-728, whose Z80, ports and sound it has.

- **Slots:** 0 is the ROM, at `$0000`-`$7FFF`, and the RAM, at `$8000`-`$FFFF`; 1 is the cartridge slot on top, 2 the one at
  the back, and 3 the one at the side, with the FM unit.
- **The FM unit** is an SFG-01, with the later program of an SFG-05 for that board. Its ROM repeats every 32 KB but for the
  last 128 bytes of each 16, where `$3FF0` and `$3FF1` are the YM2151 and `$3FF2`-`$3FF7` the YM2148, and an access waits
  a clock. The YM2148 has MIDI, the music keyboard and the vectors that tell its interrupts from the others' in mode 2.
  The unit runs once a sample, or seldom while it is silent with its timers off ([on demand](OnDemandDevices.md)), but on every clock while MIDI
  passes.
- **Sound:** the FM unit's two channels are mixed into one, as the computer's own output has them. The documents don't say
  how far its chips swing, so its level beside the YM2149's is an estimate.
- **Not here:** the YM2164 that some SFG-05s have, and the filter on the right channel.

## The NMS 8250

What isn't here is as on the SVI-728.

- **Slots:** 0 is the ROM, at `$0000`-`$7FFF` alone, 1 and 2 the cartridges, and 3 is four more, which
  the byte at `$FFFF` picks for each 16 KB: 3-0 the extension ROM, 3-2 the RAM and 3-3 the disk interface; 3-1 is empty.
- **The RAM** is eight segments of 16 KB. Ports `$FC`-`$FF` choose the one that each 16 KB of memory shows.
- **The video** is a V9938 at ports `$98`-`$9B`, whose light pen, mouse, digitizer and superimposing aren't here.
- **The clock** is an RP5C01 at ports `$B4` and `$B5`, which answers while bit 7 of port `$F5` is set.
- **The disk interface** is a WD2793 with its registers at `$7FF8`-`$7FFF`, repeated in every 16 KB. The board
  has a connector for each of two drives, and both are fitted here.

## The FS-A1WX

What isn't here is as on the NMS 8250.

- **Slots:** 0 is four more too. 0-0 is the ROM and 0-2 FM music's, 1 and 2 the cartridges, 3-0 the RAM, 3-1 the
  extension ROM and the Kanji driver, 3-2 the disk interface and 3-3 the built-in programs, 2 MB in banks of 8 KB.
- **The RAM** is four segments of 16 KB.
- **The video** is a V9958 at ports `$98`-`$9B`. Its wait for the processor isn't here.
- **The music** is a YM2413 at ports `$7C` and `$7D`. The documents don't give the AY-3-8910's level beside
  it, so a channel of each at its loudest is as loud.
- **Kanji:** ports `$D8`-`$DB` read the shapes of 8,192 characters of 16 by 16 dots.
- **Panasonic's ports**, `$40`-`$4F`, read the program switch and turn dots into colors.
- **The disk interface** is a TC8566AF, a µPD765 with a drive's register, at `$7FF8`-`$7FFB`, with one drive.
- **Not here:** the faster Z80 clock, 5.37 MHz, and the slider that repeats the fire button.

## The FS-A1ST

What isn't here is as on the FS-A1WX, whose slots, video, music, Kanji and disk drive it has, but not Panasonic's ports.

- **The R800** runs at 7.16 MHz. An access waits two clocks more in ROM, three in a cartridge or a port, and one in RAM
  when it leaves the 256 bytes of the last; one to the V9958 waits until 8 µs after the last. The RAM's refresh takes two
  clocks in every 31 µs.
- **The RAM** is sixteen segments of 16 KB. With the ROMs in RAM, segments 12 to 15 hold the BIOS and BASIC, their
  extension and the first half of the Kanji driver, and take no writes.
- **The system IC**, an S1990, has the PCM converter at ports `$A4` and `$A5`, PAUSE and the lights at `$A7`, its own
  registers at `$E4` and `$E5`, where bit 6 of 5 is the front switch and 6 chooses the processor and the ROMs' place, and
  a timer that counts every 3.911 µs at `$E6` and `$E7`.
- **The disk interface** has 64 KB of ROM in four banks, MSX-DOS2's three and MSX-DOS1's. `$7FF0` chooses the bank, `$7FF1`
  tells if the disk was changed, and the TC8566AF is at `$7FF2`-`$7FF5`.
- **Not here:** main RAM through the built-in programs' banks from `$180`, the PCM sound's filters and the microphone.

## How it is checked

`MsxRomSourceTests` and `MsxDos2SourceTests` compare the sources' builds with the ROMs: their hashes, and with the dumps
at hand every byte. The tests that run the ROMs take the build when there is no dump, but for those of the Panasonics'
built-in programs and the comparisons with MAME, which need the dumps.

`MsxOracleTests` match MAME 0.289's `svi728` instruction for instruction, with T-states and registers, for the first 1.6
seconds, and dot for dot, within a frame, on BASIC's screen and 17 cartridges' at 7.9 seconds. MAME's picture runs on a
rounded clock, which later moves an interrupt by an instruction. With the disk interface and MSX-DOS 1.03, 1.8 or no
disk, the screens match too. `MsxDiskTests` run MSX-DOS and Disk BASIC, which lists, copies, formats and saves.

The CX5MU without its FM unit matches `cx5mu` for the first 1.4 seconds, and the screen of `CALL MUSIC` matches with it;
MAME's unit doesn't answer above `$8000`, as the schematic's does. `Cx5mRomTests` play notes from the music keyboard and MIDI
through the unit's program.

`Msx2OracleTests` match MAME's `nms8250` for the first 1.8 seconds, with the V9938 and the clock set to come up as MAME's
do, and its pictures in every mode and of two cartridges. Four of SCREEN 8's sprite colors are the V9938 data book's, not MAME's.
`Msx2RomTests` format, save and copy disks in BASIC and read, set and keep the clock.

`FsA1wxOracleTests` match `fsa1wx` for the first second, and its pictures of the built-in menu, BASIC's prompt, screens 5,
8 and 10 to 12, scrolling and Kanji. MAME's needs a disk in the drive to reach BASIC, so those of BASIC have one.
`FsA1wxRomTests` type the keyboard's characters, format and save a disk, and play FM music.

MAME doesn't run the FS-A1ST well enough to compare with. `R800CoreTests` have the processor's clocks from the *MSX turbo R
Technical Handbook*'s table, `FsA1stMachineTests` the rest of the machine from the documents, and `FsA1stRomTests` time
BASIC on both processors, format and save a disk, record, play and pause.

`MsxBasicDialectTests` have the ROM itself store and list about 4,000 made-up lines and those of the BASIC programs on
MAME's tapes, and `MsxBasicEvaluatorTests` have it work out expressions; `MsxBasicDebuggingTests` run programs in the
debugger. `MsxRomTests` type, save and load programs in BASIC, and `MsxDebugTargetTests` load tapes as the Desktop does.

## Documents

They are in the plans repository, in `RetroCore/assets/docs/msx`, whose `README.txt` says where each came from. The ROMs are
in `RetroCore/assets/msx-roms`, and MAME's cartridges, cassettes and MSX-DOS disks in `RetroCore/assets/msx-media`.

- The SVI-728: Spectravideo's *SVI-728 Service and Technical Manual*, which also covers the SVI-707 disk drive.
- The CX5M: Yamaha's CX5M and CX5MU service manuals, the FM units' circuit diagrams, the YM2151's manual, and
  the SFG-05's *Music BIOS Reference Manual* and user's manual.
- The NMS 8250: Philips's service manual, and Yamaha's *V9938 MSX-VIDEO Technical Data Book*.
- The FS-A1WX: its schematic, redrawn, the *MSX turbo R Technical Handbook* for the V9958 and Kanji BASIC, and Yamaha's
  YM2413 application manual and catalogs.
- The FS-A1ST: Panasonic's technical guide, with the whole schematic, the *MSX turbo R Technical Handbook*, and
  volume 3 of ASCII's *MSX-Datapack*.
- What every MSX has in common: the *MSX Technical Data Book* and the *MSX2 Technical Handbook*.
