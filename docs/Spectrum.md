# ZX Spectrum

Sinclair's ZX Spectrum of 1982 is a Z80 at 3.5 MHz, a 16 KB ROM with Sinclair BASIC, RAM and one custom chip, the ULA,
which makes the picture and the sound and reads the keyboard and the tape. The 128 of 1986 adds RAM in pages, a second
ROM and a sound chip, and Amstrad's +2A and +3 of 1987 two more ROMs, more ways to page the RAM, a printer port and, in
the +3, a disk drive. Retrocore has six of its models:

| `model` | Machine | Has |
| --- | --- | --- |
| `48k` | ZX Spectrum 48K, and the Spectrum+ of 1984, the same board in a better case | 48 KB of RAM |
| `16k` | ZX Spectrum 16K | 16 KB of RAM, all of it shared with the ULA |
| `128k` | ZX Spectrum 128 | 128 KB of RAM in 8 pages, two ROMs and an AY-3-8912 sound chip |
| `plus2` | ZX Spectrum +2, Amstrad's grey one of 1986 | What the 128 has, a cassette recorder and two joystick ports |
| `plus2a` | ZX Spectrum +2A, Amstrad's black one | What the +2 has, four ROMs with +3 BASIC, and a printer port |
| `plus3` | ZX Spectrum +3 | What the +2A has, and [disk drives](#disks) in place of the recorder, which plugs in |

[`SpectrumMachine`](../src/Retrocore.Machines.Spectrum/SpectrumMachine.cs) runs them all. They are the British
ones, at 50 Hz: the Spanish 128, the Timex machines and the clones aren't here ([plan](backlog/Sinclair.md)). All but
the +2A and +3 take the [ZX Interface 1 and its Microdrives](#microdrives). [The hardware](#the-hardware) and
[how it is checked](#how-it-is-checked) are at the end.

## The ROMs

The machines' ROMs, and the ZX Interface 1's, come from [the ROM library](Roms.md): from your own places, or the SDK's
build. It has the sources of every model's, which assemble to the same bytes. The debugger shows the source of the ROM that is in place, so you can step into a ROM call or break in a BASIC
statement's routine; [their log](conversions/Spectrum.md) says where the names come from.

| Models | ROM 0 | ROM 1 | ROM 2 | ROM 3 |
| --- | --- | --- | --- | --- |
| `48k`, `16k` | [`Spectrum.asm`](../src/Retrocore.Machines.Spectrum/Roms/Spectrum.asm): 48 BASIC | | | |
| `128k`, `plus2` | [`Spectrum128.asm`](../src/Retrocore.Machines.Spectrum/Roms/Spectrum128.asm): the menu, the editor and 128 BASIC | `Spectrum.asm` | | |
| `plus2a`, `plus3` | [`Plus3Editor.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Editor.asm): the menu and the editor | [`Plus3Syntax.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Syntax.asm): +3 BASIC | [`Plus3Dos.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Dos.asm): +3DOS | `Spectrum.asm` |

The ZX Interface 1's ROM, in both versions, is
[`Interface1.asm`](../src/Retrocore.Machines.Spectrum/Roms/Interface1/Interface1.asm), with
[a log](conversions/Interface1.md) of its own.

With a launch's `roms` as `auto`, `sdk` or `dumps`, or a `romDirectory`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds them instead: dumps in `romDirectory`, else
`RETROCORE_SPECTRUM_ROMS`, else the cache's `spectrum-roms/extract`, there or in the folder of MAME's set, or without them
the SDK's build.

Amstrad have kindly given their permission for the redistribution of their copyrighted material but retain that
copyright.

| Model | MAME's set | Files |
| --- | --- | --- |
| `48k`, `16k` | `spectrum` | `spectrum.rom` |
| `128k` | `spec128` | `zx128_0.rom`, `zx128_1.rom` |
| `plus2` | `specpls2` | `zxp2_0.rom`, `zxp2_1.rom` |
| `plus2a` | `specpl2a` | `40092.ic7`, `40093.ic8` |
| `plus3` | `specpls3` | `40092.ic7`, `40093.ic8` |
| The ZX Interface 1 | `spectrum_intf1` | `if1-1.rom`, `if1-2.rom` |

### ROMs with symbols and no source

Every one of these ROMs also has a **symbol file**, in
[`Roms/Symbols`](../src/Retrocore.Machines.Spectrum/Roms/Symbols), with its names, documentation and addresses but none of
its instructions. Where the source isn't there, the debugger makes a listing from the file and the installed ROM, and
stops, steps and sets breakpoints in it. A source of your own, in `Sdk\Roms\Spectrum` in Retrocore's data folder with the
SDK's name (`Spectrum.asm`, `Interface1\Interface1.asm`), is used in place of either.
[The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has the rules, which are the same here.

`Retrocore.Debug --symbols spectrum <folder>` makes the files again after a change to a source.

## Launching

`"machine": "spectrum"` starts the 48K, and with another `model` that one. Start Machine and the Desktop's machine list
have all six.

| Option | What it does |
| --- | --- |
| `model` | `48k` (the default), `16k`, `128k`, `plus2`, `plus2a` or `plus3` |
| `disks` | Up to two [disk](#disks) images for the +3's drives A and B |
| `interface1` | `true` connects the [ZX Interface 1](#microdrives), on any but the +2A and +3. `microdrives` does too, and a `printer` but `zxprinter` |
| `interface1Rom` | The version of its ROM, `1` or `2`. Without it, [the library's default set](Roms.md#sets), which is the second version's until you change it |
| `microdrives` | Up to eight `.mdr` images of cartridges for its Microdrives. `null` leaves one empty |
| `serialBaud` | The rate of what is on its [serial port](#the-serial-port), 50 to 19200, by default 9600 |
| `cassette` | A `.tzx` or `.tap` [tape](#tapes) or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `executable` | A `.z80` or `.sna` [snapshot](#snapshots), which goes on from the moment it was saved |
| `cartridge` | A `.rom` or `.bin` image of a [cartridge's](#cartridges) ROM, on any but the +2A and +3 |
| `basic` | A [BASIC program](#spectrum-basic), such as `game.spectrum.bas`, to load and run on the 48K or 16K |
| `printer` | A [printer](#printing): on the +2A's or +3's port, on the others' ZX Interface 1, or `zxprinter`, Sinclair's own, on the others' expansion port |
| `joystickInterface` | `kempston`, `sinclair`, `cursor` or `none`, by default `kempston`, and on the +2, +2A and +3 `sinclair`: [what the joysticks are on](#joysticks) |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the ROM runs before a program loads: 3 seconds, which takes BASIC or the 128's menu to its start, and 0 with a snapshot or no program |

A program or source file goes in RAM at `$8000`, or `$6000` on the 16K, unless it says otherwise. It can be anywhere
after the screen, from `$5B00`. The ROM stays at `$0000` for it to call. A project targets the machines as `spectrum`,
`spectrum16`, `spectrum128`, `spectrumplus2`, `spectrumplus2a` and `spectrumplus3`, in the `bare` environment.

From the 128 on, a program finds the machine as BASIC's `USR` would leave it: the 48K's ROM at `$0000`, page 0 at `$C000`
and BASIC's stack, not the menu's. The debugger's hardware list says which page and ROM are in place, which page the
screen is in, whether the machine is locked as a 48K, and on a +2A or +3 the four pages when RAM is in all of the Z80's
space.

## Spectrum BASIC

A listing with a name such as `game.spectrum.bas`, or a first line of `REM retrocore spectrum`, is Spectrum BASIC. VS Code
colors it and checks it as you type, and a launch's `basic` option loads it and types `RUN`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Squares",
    "machine": "spectrum",
    "basic": "${workspaceFolder}/squares.spectrum.bas"
}
```

A Spectrum's keys give whole words, so a listing here has rules of its own, which are close to 128 BASIC's. A word is found
where it stands alone, in either case, with or without the space inside it: `go to`, `GOTO` and `GO TO` are the same, and
`total` is a name. A number can hide another value behind its digits, as some tapes' programs do; a listing then
has the value's bytes after them, as in `0{$0E}{$00}{$00}{$0A}{$00}{$00}`, which shows 0 and is 10.

The BASIC thread has breakpoints on lines and statements, steps, GO SUBs on the call stack, FOR loops, and the variables
and arrays, which can be changed. Set Next Statement moves to another statement, and the BASIC filters stop at errors, with
the ROM's reports, and at STOP, BREAK and the program's end. The Debug Console works out expressions with the ROM's own
arithmetic, to the last bit but for functions such as `SIN` and `LN`, which can differ in the last digit, and a sum of
-65536, which the ROM can have in a form that its own `INT` takes for -1. `RND`, `INKEY$`,
`IN`, `USR`, `POINT`, `SCREEN$` and `ATTR` aren't available there. While BASIC is at its prompt,
**Retrocore: Open BASIC Program** edits the program in memory.

This is for the 48K and 16K with their own ROM. The 128 and the later ones run a program with another interpreter in
another ROM, which the debugger doesn't follow, and take no `basic`, though a listing can have 128 BASIC's `PLAY` and `SPECTRUM`.

## The 128's menu

The 128 and the +2 start at a menu. The arrows move in it and Enter chooses. **Tape Loader** loads a tape, **128 BASIC**
has an editor in which words are typed letter by letter, and **48 BASIC** is the 48K's, which locks the machine as a 48K
until a reset.

The +2A's and +3's menu has **Loader**, which starts the disk in drive A or else loads a tape, **+3 BASIC**, whose editor is
the 128's, **Calculator** and **48 BASIC**. The first key after a report in +3 BASIC only brings the editor back.

## Disks

The +3 has two drives of 3-inch disks, 40 tracks on a side: A, its own, and B, the external one. `disks` puts images in
them, and **Insert** and **Eject** change them while the machine runs. The Desktop opens a +3's disk by choosing the
menu's Loader. A 3-inch disk turned over is another image.

- [`.dsk`](DiskImages.md#cpc-and-spectrum-3-dsk-images), `.ipf`, IMD, DMK and [HFE](DiskImages.md#hfe-images) images and
  [flux captures](DiskImages.md#flux-captures) go in. A changed disk saves as `.dsk`, IMD, DMK or HFE.
- `FORMAT "a:"` in +3 BASIC formats a disk, `SAVE "name"` and `LOAD "name"` use it, and `CAT` lists it. Drive M is a RAM
  disk, which the +2A has too.
- An `.ipf` image keeps a disk's copy protection. Of the 125 in MAME's `specpls3_flop` list, 122 start from the Loader.
  *Rex*, *Skatball* and *Welltris* ask for a tape there, as they do in MAME.

## Microdrives

Sinclair's ZX Interface 1 of 1983 goes under any Spectrum but the +2A and +3, whose expansion port hasn't the line that
turns their ROM off. Its own 8 KB of ROM adds statements to BASIC for up to eight Microdrives, whose cartridges are an
endless loop of tape. Here it has two, or as many as `microdrives` names. It also has [a serial port](#the-serial-port), and a network that has
nothing on it.

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Microdrive",
    "machine": "spectrum",
    "microdrives": ["${workspaceFolder}/work.mdr"]
}
```

| Statement | What it does |
| --- | --- |
| `FORMAT "m";1;"name"` | Formats the cartridge in drive 1 |
| `CAT 1` | Lists its files and the room left, in KB |
| `SAVE *"m";1;"file"` | Saves the program; `LINE`, `CODE`, `DATA` and `SCREEN$` go after the name as on tape |
| `LOAD *"m";1;"file"` | Loads it, as do `VERIFY` and `MERGE` |
| `ERASE "m";1;"file"` | Erases it |

- **Starting one:** `RUN` as the first thing after power-on or `NEW` loads the program named `run` from drive 1, which
  starts itself if it was saved with `LINE`. The Desktop types it when you open a cartridge that has one, on the
  48K and 16K. On a 128, choose 128 BASIC first.
- **New cartridges:** a new `.mdr` image is blank, so format it first. **Insert** and **Eject** change cartridges while
  the machine runs.
- **Saving:** a cartridge that the machine changed saves to its image by the rules for [disks](Devices.md). A write
  protected image, or a drive's own lock, gives BASIC's `Drive 'write' protected`.
- **The image:** `.mdr` has the bytes of each sector, but not where they are on the tape, so the gaps are made again as an
  image is read. Its sectors are saved in the tape's order from the image's start, and a
  recording that isn't a sector's header or record isn't kept as it was.
- **Speed:** while a Microdrive runs the machine goes as fast as it can, as with a tape.

In the debugger, the interface's reports, such as `Microdrive not present`, stop as BASIC's errors do. The interface puts
its variables and channels below the program, which moves it; breakpoints go along. Its ROM is at `$0000` and again at
`$2000` while it is in place, and the hardware list has a row for the interface.

## The serial port

The ZX Interface 1's RS-232 port sends to a file that **Record** names, or to a [printer](#printing), and takes what
**Send** gives it. It is a channel in BASIC, `"t"` for text or `"b"` for bytes:

| Statement | What it does |
| --- | --- |
| `FORMAT "t";1200` | Sets the Spectrum's rate, of 50, 110, 300, 600, 1200, 2400, 4800, 9600 and 19200 baud. It is 9600 at first |
| `OPEN #3;"t"` | Has `LPRINT` and `LLIST` print there |
| `OPEN #4;"b"` | Opens a stream for `PRINT #4` and `INPUT #4` |
| `SAVE *"b"` | Sends the program, which `LOAD *"b"` takes on another Spectrum |

- **`"t"`** sends BASIC's words by their letters and a line feed after each return, and leaves out most codes below 32. A
  program that sends a printer's own commands uses `"b"`.
- **The rate** has to be the other end's too, which is `serialBaud`.
- **Without a file** the port holds what it gets until **Record** names one.

## The keyboard

A PC's letters, digits and signs type the Spectrum's, with the shift each needs, and `` ` `` types £ as £ does. `[`, `]`,
`{`, `}`, `\`, `|` and `~` take EXTEND MODE on a Spectrum, and type nothing here. The 48K's ROM decides what a key means by its
cursor: at **K**, where a line starts, a letter is a whole word, so `j` is `LOAD`, `p` is `PRINT` and `r` is `RUN`, and
at **L** it is the letter. `LOAD ""` is typed `j""`.

Pasted text is typed a key at a time. After each line of a program, the next waits until BASIC has stored that one and shown
the program, which takes about a second on a 128, and for 2 seconds at most.

| PC | Spectrum |
| --- | --- |
| Esc | BREAK |
| Home | EDIT |
| Tab | EXTEND MODE |
| Insert | GRAPHICS |
| End | CAPS LOCK |
| Backspace | DELETE |
| Arrows | The cursor keys |

The display has buttons for the first five, and in VS Code for TRUE VIDEO and INV VIDEO too.

## Tapes

The Desktop types `LOAD ""` when you open a tape, or chooses the menu's Tape Loader or Loader. In VS Code type `j""` and Enter
once the copyright line shows, or press Enter at the menu. A +3 without a disk tries its drive first, and its report after
the program is then `Drive not ready`.

- A Spectrum can't start a recorder, so the tape starts itself when a program listens: when it reads the tape's port 64
  times in a tight loop with interrupts off. It stops 1.2 seconds after the last such read, or at a block of a `.tzx`
  tape that says to.
- A `.tzx` tape can have any loader's timing, as the *TZX Format* 1.20 describes. One with a CSW recording in it (block
  `$18`) is refused. A `.tap` tape has only blocks as the ROM saves them.
- **Record** takes what the ROM's `SAVE` writes, as a `.tzx` or `.tap` file by the name you give. Another way of writing
  to tape is not kept.

Of 27 programs tried from MAME's `spectrum_cass` list, 25 load on the 48K and reach their menu or first screen.
*Castlevania* loads on the 128, which it needs, and *Shadow of the Unicorn* needs the Mikro-Plus, which isn't modelled.

## Snapshots

A snapshot is the RAM and registers of a machine that another emulator saved: a `.sna` file, or a `.z80` file of
version 1, 2 or 3. A 16K's snapshot runs on any model, a 48K's on any but the 16K, a 128's or +2's on any
from the 128 on, and a +2A's or +3's on those two. The Desktop opens each on the 48K, the 128 or the +3 by what is in it.

## Cartridges

The ZX Interface 2 has a slot for a ROM of 16 KB, which takes the place of the Spectrum's own, or of 8 KB, which shows
twice. A cartridge can go in or out while the machine runs, and takes effect at the next reset
([CartridgeSlots.md](CartridgeSlots.md)). The +2A and +3 don't take one: their expansion port hasn't the line that turns
the ROM off. All 18 of MAME's `spectrum_cart` list start.

## Joysticks

| `joystickInterface` | Joysticks | How a program reads them |
| --- | --- | --- |
| `kempston` | One | Port `$1F`, or any other whose A5 to A7 are 0 |
| `sinclair` | Two, on the Interface 2 or in the +2, +2A and +3 | As the keys 6 to 0, and 1 to 5 |
| `cursor` | One | As the keys 5 to 8 and 0 |

The first game controller is joystick 1, and on `sinclair` a second is joystick 2. The **Joystick** button puts one on the numeric
keypad.

## Printing

The +2A and +3 have a parallel port, for one of [the printers](Printers.md) by the `printer` option. `LPRINT` and `LLIST`
print in +3 BASIC.

The other models take the same printers on the ZX Interface 1's [serial port](#the-serial-port), through a serial
interface, or the DMP-100's own port. The `printer` option brings the ZX Interface 1. After `OPEN #3;"t"`, `LPRINT` and `LLIST` print on it.

They also take Sinclair's [ZX Printer](Printers.md#the-zx-printer) on the expansion port, with `"printer": "zxprinter"`.
In 48 BASIC, `LPRINT` and `LLIST` print on it, and `COPY` prints the screen but for its two lines at the bottom. The 128's and
+2's own BASIC prints on the computer's own serial port instead, which has nothing on it here.

## The picture

The frame is 352 by 296 dots: the ULA's 256 by 192 in 8 colors, bright or not, with a border. The debugger's screen text
is the squares whose shape is one of the ROM's characters, dark or light, and a space for every other.

## The hardware

The 48K's is from the *Servicing Manual for ZX Spectrum*, by its section numbers, and the ROM's disassembly. Where the
issues of its board differ, it is issue 3.

| Part | What it does | Class |
| --- | --- | --- |
| CPU | A Z80A at 3.5 MHz, a quarter of the ULA's 14 MHz crystal (5.1). The ULA stops its clock while it reads the RAM that the CPU is about to use (3.8) | `Retrocore.Cpu.Z80`, `SpectrumMachine` |
| Memory | 16K of ROM, 16K of RAM at `$4000` shared with the ULA, and on the 48K 32K more at `$8000` (4) | `SpectrumBus` |
| Video | 256 by 192 dots, with two colors of 15 in each square of eight by eight, and a border (5.2) | `SpectrumUla` |
| Interrupt | The ULA's, 50 times a second (3.7) | `SpectrumUla` |
| Port `$FE` | Any even port: the border, tape output and loudspeaker written; the keyboard and the tape input read (5) | `SpectrumBus` |
| Keyboard | Eight half-rows of five keys, on A8 to A15 and D0 to D4 | `SpectrumKeyboard` |
| Sound | The loudspeaker, on the tape's pin (5.4.3) | `SpectrumAudio` |

The manual says that the ULA stops the clock but not when, nor how many T-states a line, a frame or an interrupt has. Those were
measured with programs run on MAME, twice, the second time from the manual and MAME's traces alone. Both gave:

- 224 T-states to a line, 312 lines to a frame, and an interrupt 32 T-states long that starts it.
- From T-state 14335 on, in the first 128 T-states of each of 192 lines, an access to the shared RAM waits 6, 5, 4, 3,
  2, 1, 0 or 0 T-states by its place in each eight. Opcode fetches, reads and writes wait once, as they start; an
  internal T-state waits by the address left on the bus.
- A port's cycle waits once, in its second T-state, if the port is the ULA's, and before its first if its address is
  one of the shared RAM's; a port that isn't the ULA's at such an address waits in all four.
- A port that nothing answers reads the ULA's reads: bitmap, attribute, bitmap, attribute in four of every eight
  T-states from 14338, and `$FF` otherwise.

The border's color changes in steps of eight dots, and flashing squares change every 16 frames, measured once. MAME
takes the color a T-state too early: here it is as the FAQ has it, and as photographs of a real 48K, 128 and +2 running
Mark Woodmass's IR Contention show.

## The 128 and +2

From the *Spectrum 128 Service Manual*, by its section numbers, and the *comp.sys.sinclair* FAQ's 128K reference.

- The clock is 3,546,894 Hz, a line has 228 T-states and a frame 311 lines. The RAM's waits start at T-state 14361, in
  the 48K's pattern. The interrupt's 36 T-states are in neither document: MAME's traces show them.
- A write to a port with A1 and A15 at 0, such as `$7FFD`, sets the bank register: the page at `$C000`, the screen's
  page (5 or 7), the ROM, and the lock that keeps it all until a reset. The manual's logic clocks it on a read too, so
  a read writes what is on the bus (4.12.11). The FAQ says that a read does nothing special.
- The odd pages are the ULA's, by the FAQ and by MAME. The manual says pages 4 to 7. A port's address counts as shared
  when an odd page is at `$C000`.
- The AY-3-8912 answers ports with A15 at 1 and A1 at 0: `$FFFD` chooses and reads a register, `$BFFD` writes it. The
  loudspeaker's pin and the chip are mixed through 68K and 39K resistors (table 5.2).

## The Interface 1

From Sinclair's circuit diagrams of the interface and the Microdrive, and for what the bits mean, Ian Logan's *Spectrum
Microdrive Book* and the ROM's own code.

- Its ROM takes the place of the Spectrum's as the Z80 fetches an instruction at `$0008`, where errors go, or `$1708`,
  where CLOSE # does, before the byte is read. It goes out after the fetch at `$0700`. The ROM hasn't A13, so its
  8 KB shows twice. A cartridge in an Interface 2 turns both ROMs off.
- Its ports are chosen by A3 and A4 alone: both at 0 are `$E7`, the cartridges' bytes; A4 alone `$EF`, the control
  lines and the state; and A3 alone `$F7`, the serial port's and the network's data.
- The serial port's lines are `$F7`'s, but for the two that say whether an end takes a character, bits 3 (read) and 4
  (written) of `$EF`. `$F7`'s bit 0 is the serial port's output only while `$EF`'s bit 0 is 1. A line at 1 is a start bit or
  a data bit of 0. The ROM times each bit with a loop, and stops interrupts for a character.
- Each drive passes a bit on to the next at the falling edge of the clock line in `$EF`, so the ROM shifts a single bit along
  the eight to choose one, whose motor runs.
- A byte goes past the heads every 50 µs, half of it on each of two tracks. The Z80 waits at `$E7` until the byte is
  there; where none comes a real one hangs, and this one reads `$FF`. In `$EF`, bit 2 is 1 in a gap, bit 1 is 0 once `$FF $FF` has come after one, and bit 0 is 0 when the cartridge is
  protected or there is no drive.
- The ROM's `FORMAT` writes sectors 254 down to 1 until the loop comes round. A blank tape here is a little shorter than the
  254 that the ROM writes, and one from an image that is over half full is as long as the sectors in it.

## The +2A and +3

From the *+3 Service Manual* and its schematics, the +3's own manual, and the FAQ's reference.

- Amstrad's gate array takes the ULA's place. The clock, the lines and the frame are the 128's. Pages 4 to 7 are its own,
  and the RAM's waits are of 1, 0, 7, 6, 5, 4, 3 and 2 T-states by the place in each eight. Only memory cycles wait, not
  ports or internal T-states. The FAQ and MAME have the first wait at T-state 14365. Here it is at 14361, where
  photographs of a real +2A and a real +3 running Patrik Rak's Timing Test have it.
- A port that nothing answers reads `$FF`. The printer's, `$0FFD`, has the last byte that the gate array read for the
  picture, or that the Z80 read or wrote in its RAM, in bits 1 to 7: the first of a frame's from T-state 14367. Once the
  bank registers are locked it has 1s there. That is from the notes to Hikaru's +2A/+3 Floating Bus Test on
  [redcode's wiki of tests](https://github.com/redcode/ZXSpectrum/wiki), and all of the port's bytes on a photograph of a
  real +2A are the same here. MAME has `$FF`. Bit 0 is BUSY, which is 1 with no printer connected; here one always is,
  so it reads 0 while that is ready.
- `$7FFD` needs A15 at 0, A14 at 1 and A1 at 0. A second register, at a port with A15 to A13 and A1 at 0 and A12 at 1,
  `$1FFD`, has the ROM number's high bit, and a bit that puts four pages of RAM in all of the Z80's space, in one of four ways.
  The first register's lock keeps those three bits too, but not the drives' motors or the printer's strobe.
- The ROMs are the editor, the rest of +3 BASIC, +3DOS and 48K BASIC.
- `$0FFD` is the printer's data written and its BUSY line read. The printer takes a character as its strobe, bit 4 of
  `$1FFD`, goes high again: +3 BASIC writes the second of two characters while it is low.
- The +3's uPD765 is at `$2FFD` and `$3FFD`. Its terminal count is grounded and its interrupt goes nowhere, so the ROM
  polls it and each transfer ends by itself. US0 chooses the drive and US1 goes nowhere. The pin that is write protection or
  two sides has only the first, so the ROM sees two sides on a disk that is protected, and in an
  empty drive, which says it is: that is how the ROM finds drive B.
- Many copy-protected disks have tracks of one 8K sector, longer than the track. `FloppySector.LongData` has what the
  controller reads of one, past the track's start again.
- Read ID on a track with nothing on it ends with Missing Address Mark alone. The ROM formats a new disk only then, while
  the uPD765's data sheet can be read as saying that No Data comes with it, as MAME has it.

## How it is checked

`SpectrumOracleTests` runs MAME's `spectrum` next to this machine. They take the same instructions at the same
T-states for the ROM's first 3 seconds, and for 1.2 seconds of `SpectrumInstructionProgram`, which runs nearly every
instruction of the Z80 in and on the shared RAM, with the refresh address in it and out of it. Their pictures are the
same after the ROM starts, and with attributes that change all through the frame. The border is left out of that
comparison, since MAME's changes about a T-state away from this machine's. MAME times an instruction with a prefix that
does nothing otherwise than the same one without it, so the program leaves those out.

The 128 matches `spec128` in the same way, and the +2 `specpls2` as its ROM starts, but for two things in which this
machine follows the documents. The tests allow for them.

- MAME's picture starts 2 T-states later after the interrupt.
- MAME ends a write to the bank register up to 6 T-states sooner while the picture is drawn.

The +2A and +3 match `specpl2a` and `specpls3` in the same way, in their ROMs' first three seconds, the instructions and the
changing picture, but for five more things in which this machine follows the documents or photographs of real machines:

- MAME makes the Z80 wait for ports as a 48K's does. The FAQ says that they don't, so the program for these two leaves ports
  out.
- MAME's waits start 4 T-states later, which the tests allow for.
- MAME's printer port has none of the bytes in the picture's RAM.
- MAME has no wait that starts after the picture's 128 T-states of a line, where the FAQ's pattern has one of a T-state.
- MAME's drives with no disk say that they have two sides but not that they are protected, so its ROM finds no drive B. This
  machine has one.

`SpectrumBasicTests` have the ROM itself store and list lines, print and read numbers, calculate and work out expressions,
beside the debugger's own code, and take the programs on MAME's tapes to text and back. `SpectrumBasicDebuggingTests` run
programs in the debugger, and `SpectrumRomSourceTests` compare the source's build with the ROM, every byte. The tests that
run the ROMs take the build when there is no dump.

`SpectrumInterface1RomSourceTests` compare the source of the Interface 1's ROM with both versions, and
`SpectrumInterface1Tests` have each of them format, save, list, load and erase on the
48K, and format, save and load on the 128 and +2. On the 48K and 128 they send a listing and a program on the serial
port at rates from 110 to 19200 baud, another machine loads the program from it, and an MX-80 prints. All 73 cartridges of the TOSEC collection were listed by the ROM, and their sectors came back from the tape the same and in order; the tests keep five of them.

## Documents

In the plans repository, `RetroCore/assets/docs/spectrum`; its `README.txt` says where each came from. The first is the
one the machine follows.

- *Servicing Manual for ZX Spectrum*, with the schematics, and the service manuals of the 128 and the +2A and +3
- Sinclair's *ZX Spectrum BASIC Programming*, and the +2's and +3's manuals
- *The Complete Spectrum ROM Disassembly*, by Ian Logan and Frank O'Hara
- The TZX format's description
- In `interface1`, the circuit diagrams of the ZX Interface 1 and the Microdrive, the data sheet of the Microdrive's chip,
  and Ian Logan's *Spectrum Microdrive Book*

The ROMs are in `RetroCore/assets/spectrum-roms`, and MAME's cassettes, cartridges and +3 disks and
TOSEC's Microdrive cartridges in `RetroCore/assets/spectrum-media`. Amstrad, which has the copyright of the ROMs, lets emulators carry them with their copyright messages
if nothing is charged for them; `amstrad-rom-permissions.txt` has its words.
