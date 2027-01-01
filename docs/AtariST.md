# The Atari ST

Retrocore's Atari ST is [`StMachine`](../src/Retrocore.Machines.AtariST/StMachine.cs): Atari's 520ST and 1040ST of 1985
and 1986, Mega ST of 1987, STacy and STE of 1989 and Mega STE of 1991, a 68000 at 8 MHz with 512 KB to 4 MB of memory,
and TOS and its GEM desktop in ROM. It has the ST's screens, 320 by 200 in 16 colors, 640 by 200 in 4 and 640 by 400 in
black and white; its YM2149 sound chip; a keyboard whose own microcomputer runs Atari's firmware; a mouse and two
joysticks; two 3½-inch floppy drives; and printer, serial and MIDI ports. The Mega ST adds the blitter, which moves
blocks of the screen, and a clock, the portable [STacy](#the-stacy) a clock and an LCD panel, and the [STE](#the-ste)
the blitter, 4096 colors, scrolling, sampled sound and two more controller ports. The [Mega STE](#the-mega-ste) runs at
16 MHz too. This guide covers launching it, using it, what debugging it shows, [what isn't
emulated](#what-isnt-emulated) and the [documents](#the-documents) it is designed from.

## Launching

**Retrocore: Start Machine…** in the editor and Start Machine in the desktop app list the **Atari ST**, the **Atari Mega
ST**, the **Atari STacy**, the **Atari STE** and the **Atari Mega STE**, which start as they are or with a disk image in
drive A. The desktop app starts an Atari ST with an `.st`, `.msa`, `.stx` or `.ipf` disk dropped on its window. A launch
configuration has `"machine": "atarist"`, with `"model": "megast"` for the Mega ST, `"stacy"` for the STacy, `"ste"` for
the STE or `"megaste"` for the Mega STE, and a project's target is `atarist`, `megast`, `stacy`, `atariste` or
`megaste`, with `68000` as its CPU.

The ROMs are those of MAME's `st` set, unzipped: `tos100.bin`, `tos102.bin` or `tos104.bin`, TOS's, and `keyboard.u1`,
the keyboard's. They come from the folder `romDirectory` names, else `RETROCORE_ATARIST_ROMS`, else the cache's
`atarist-roms/extract` folder, there or in its `st` folder. The STE's are those of the `ste` set, `tos106.bin` or
`tos162.bin` and `keyboard.u1`, there or in its `ste` folder, and the Mega STE's those of the `megaste` set,
`tos206.bin` or the two chips of TOS 2.05 and `keyboard.u1`, there or in its `megaste` folder.

No model needs dumps. Where one isn't there, the SDK builds it from its source, byte for byte the same: every version of
TOS from [`Tos.asm`](../src/Retrocore.Machines.AtariST/Roms/Tos.asm), the keyboard's ROM from
[`IntelligentKeyboard.asm`](../src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm), and the boot ROM of the
first 520STs from [`BootRom.asm`](../src/Retrocore.Machines.AtariST/Roms/BootRom.asm). `roms` set to `sdk` builds them
whether there are dumps or not, and set to `dumps` never does.

**The boot ROM** has no TOS: it shows a picture that asks for a disk, and starts the disk, which brings TOS, as Atari's
first disks did. `"tos": "boot"` starts an ST with it. A click on **OK** or Return tries drive A again, and then drive
B. It reads floppies only, and has nothing that could start an `executable`.

| Option | What it does |
| --- | --- |
| `model` | `st` (the default), `megast`, `stacy`, `ste` or `megaste`. |
| `tos` | The version of TOS, in its United States edition, or for 1.62, of which MAME only has European ones, in its British one: `1.00`, `1.02` or `1.04` (the default), or `boot`, the boot ROM without it. The Mega ST takes `1.02` and `1.04`, the STacy `1.04`, the STE `1.06` or `1.62` (its default), and the Mega STE `2.05` or `2.06` (its default). |
| `ramKilobytes` | The memory: 512, as in the 520ST, 1024, as in the 1040ST and 1040STE (the default), 2048 or 4096; on the Mega ST, 2048 (the default) or 4096; on the STacy, 1024 (the default), 2048 or 4096; on the Mega STE, 1024, 2048 (the default) or 4096. |
| `time` | The Mega ST's, STacy's and Mega STE's clock's time to start at, as an ISO 8601 date and time; the host's by default. |
| `monitor` | `color` (the default), for the low and medium resolutions, or `monochrome`, for the high one. The STacy's own panel is `monochrome`, its default, and `color` puts a color monitor on its port. TOS reads which it is as it starts, so a change restarts the machine. |
| `disks` | Images for drives A and B: `.st`, `.msa`, `.stx`, `.dmk`, `.imd`, `.hfe`, or an `.ipf` or a [flux capture](DiskImages.md#flux-captures), which are only read. A `null` leaves its drive empty. |
| `hardDisks` | Hard disks on the hard disk port, up to eight raw images of their 512-byte blocks (`.img` or `.hda`), or [CHDs](DiskImages.md#chd-images), by their controllers' numbers from 0. A `null` leaves its number's place empty. Without the option there is one empty place, number 0. |
| `cartridge` | An image of a cartridge's ROM, up to 128 KB, high byte first. TOS looks for one at `$FA0000` as it starts, so a change asks for a reset. |
| `executable` | A GEMDOS program (`.prg`, `.app`, `.tos` or `.ttp`), which TOS starts. See [Programs](#programs). |
| `programFiles` | Files to put on the disk beside the `executable`. |
| `commandLine` | The `executable`'s command line, up to 125 characters. The debugger sets it as the program starts, so the desktop app doesn't. |
| `controllers` | Whether game controllers are joysticks; on by default. |
| `sound` | `speaker` (the default) or `off`. |
| `printer`, `printerSpeed`, `printerLayout`, `printerFonts`, `printerPaper`, `printerDensity` | `mx80`, `fx80`, `jx80` or `fx850` puts one of Epson's printers on the printer port, `gemini10x` a Star Gemini-10X, `ml80`, `ml82a` or `ml83a` an Okidata Microline, `centronics779` a Centronics 779, and `dmp100` Radio Shack's DMP-100, printing at its own speed (`real`, the default) or as fast as characters come (`full`). `printerLayout` is for its Word documents, and `printerDensity` is the 779's characters to the inch. See [Printers](Printers.md). |
| `bootSeconds` | How long to run before stopping, from the reset entry. Only 0 with an `executable`. When the launch loads a program it is about 5 by default with a disk in drive A, and 60 without, about 15 and 43 on the STE, and 12 and 29 on the Mega STE, or 130 without a disk on TOS 2.05; else 0. |
| `screen` | With the color monitor, `color` (the default) or a monochrome screen's `white`, `green` or `amber`, which are also the monochrome monitor's, white first. The STacy's own panel has no choice. |

**Put a disk in drive A.** With none, TOS keeps trying the drive, and takes about a minute to draw the desktop, or 40
seconds on the STE. With any readable disk it takes a few seconds. The STE's waits first for a hard disk to answer,
until ten seconds after power-on.

**Press a key on the Mega STE.** After power-on its TOS gives a hard disk 80 seconds to start turning, whether there is
one or not, while a bar shrinks on the screen. A key ends the wait, and the desktop is there about 10 seconds after
power-on. A launch that loads a program presses the key itself.

A launch stops where the 68000's reset exception enters the ROM, unless it starts something.

### Programs

`executable` starts a program built for the ST, as a double click on the desktop does. It goes on a new disk in drive A,
with its `.RSC` file, if one of its name is beside it, the `programFiles`, and the `DESKTOP.INF` that the desktop of TOS
1.04 writes to start a program by itself, or on the Mega STE a `NEWDESK.INF`, so `tos` must be `1.04`, or one of the
STE's or Mega STE's, `disks` can have only drive B's, and there can be no hard disk: the debugger takes out one that a
saved machine has. A `.ttp` is on it as a `.TOS`, since the desktop would ask for its command line, and a name that
GEMDOS can't have, of more than 8 characters and 3, or one with an `@`, becomes `PROGRAM.PRG` or `PROGRAM.TOS`. The disk
holds 711 KB. It is in no file of the host's until it is saved from the drive.

The launch stops at the program's first instruction, about 7 seconds after power-on in the machine's time, 16 on the STE
and 12 on the Mega STE, or more for a long one. The symbols in the file name its addresses in breakpoints, expressions,
the listing and the call stack: the assemblers' and linkers' usual 14-byte ones, and the long names of HiSoft's (GenST's
`OPT X+`). There are no source lines.

`source` and `program` load code into RAM at `$010000` by default once TOS has drawn its desktop, and the PC is set to
that address. The program is not one GEMDOS started: it runs in supervisor mode, so that it can reach the chips, and it
ends by looping or resetting.

## The keyboard, the mouse and the joysticks

The host's keys are the ST's by their place on the keyboard, and are down while they are held. The layout is the United
States keyboard's, whatever the host's.

| Host | Atari ST |
| --- | --- |
| Either Alt | Alternate |
| Either Ctrl | Control |
| Page Up, Page Down | Help, Undo |
| Home | Clr Home |
| Caps Lock | Caps Lock, a key like the others, which TOS turns over. It doesn't follow the host's. |
| F1 to F10 | F1 to F10 in the desktop app. In the editor, which keeps them, they are the key bar's buttons. |
| Numeric keypad | The keypad, or a joystick. In the desktop app the arrow keys and Ctrl are the joystick too while it is on. |
| Ctrl+F12, Ctrl+Break | The reset switch |

In the editor, Help and Undo are on the key bar too. Shift+Insert pastes the clipboard's text, typed on the ST's keyboard.

In the editor, a click on the screen captures the mouse, and Esc lets it go. In the desktop app the pointer over the
picture moves the ST's. The host's left and right buttons are the mouse's. A step of the mouse is a dot of the ST's
screen. The desktop app reads where TOS has its pointer and steers it to yours, so they stay together. In a program that
reads the mouse itself the two pointers can drift apart; pushing against the screen's edge brings them together.

The key bar's **Joystick** makes the host's keypad a joystick, in port 1, which most games read, then in port 0, the
mouse's, then off. 8, 2, 4 and 6 push it, 7, 9, 1 and 3 diagonally, and 0, 5 or Enter fires. In the desktop app the
arrow keys push it and Ctrl fires as well, and opening a disk by dropping it on the window turns it on, so turn it off
for a program that needs the arrows or Control.

Game controllers are joysticks too, unless `controllers` is false: the first in port 1, the second in port 0, and on the
STE four more as the joysticks 0 to 3 of its controller ports. The left stick or the d-pad pushes the joystick, and A, B,
X or Y fires.

## The blitter

TOS 1.02 and later find the blitter of the Mega ST, the STE and the Mega STE and use it to draw, unless **Blitter** in
the desktop's Options menu is turned off. The 68000 waits while the blitter has the bus, so an instruction that starts
or meets a transfer can take much longer than usual, and in the blitter's HOG mode until the transfer is done.

## The STacy

The STacy is an ST in a portable case, with the Mega ST's clock and no blitter, and came with TOS 1.04. Its LCD panel is
640 by 400 in black and white, and TOS takes it for a monochrome monitor. Bit 1 of `$FF827E` turns the panel off and bit
2 its backlight, and bit 0 turns off the chip that drives it: with any of them the picture here is black, or
with the desktop app's LCD look all dark dots. The mouse is its trackball. Its hard disk goes on the hard disk port, as any ST's.

## The STE

What the STE adds has registers of its own, which Atari's *STE Developer Addendum* describes:

- **Colors:** each of red, green and blue has 16 levels, whose lowest bit is above its other three in the palette's
  register, so the ST's colors stay as they were.
- **Scrolling:** the screen can start at any word (`$FF820D`), a line can be longer in memory than on the screen
  (`$FF820F`), and it can start up to 15 pixels into its first words (`$FF8265`). A program can also write the address
  the video has reached.
- **Sampled sound:** frames of 8-bit samples, in mono or stereo, at 6,258 to 50,066 a second, play from memory at
  `$FF8900` without the 68000's help. A volume control on a serial line (`$FF8922`) sets the levels of the output, which
  is in stereo. Its bass and treble are kept and not heard.
- **Board clock:** the STE and Mega STE model the PAL 32.084988 MHz master oscillator, which gives the board
  8,021,247 clocks a second (*520STE Field Service Manual*, §§2.5 and 2.11). A switch of video standard changes
  the raster's clock counts, not its oscillator. The NTSC oscillator is not modeled separately. The independent
  8.010613 MHz sound clock keeps both sampled sound and the PSG at their own rates.
- **Controller ports:** four joysticks and four paddles are read at `$FF9200`. The key bar's **Joystick** is for the
  keyboard's two ports, as on the ST; a client can hold these with `retro/joystick`, whose ports 3 to 6 are joysticks 0
  to 3. There is no light gun.

## The Mega STE

The Mega STE has the STE's video and sound, without its controller ports, the Mega ST's clock, and:

- **16 MHz:** the 68000 runs at 8 MHz until a program sets bit 1 of `$FF8E21`, as Atari's control panel does. The rest
  of the machine keeps its 8 MHz, so only what the 68000 does inside is faster. Bit 0 adds a cache of 16 KB, which
  answers without the wait. The debugger's clocks are the board's, at 8 MHz.
- **Serial ports:** Modem 2 and Serial 2, on a Z8530 at `$FF8C80`, beside the ST's own.
- **High-density disks:** the drives read, write and format disks of 1.44 MB as well as 720 KB ones.
- **A system control unit:** it masks each level of interrupt and can make levels 1 and 3 itself. `$FF8E01` has the
  masks of levels 1, 2 and 4, and `$FF8E0D` those of 3, 5 (the Z8530) and 6 (the 68901).

There are no cards in its VME slot and no 68881 in its socket, so both answer with a bus error. The cache without the
16 MHz does nothing. LocalTalk isn't connected.

## Disks and ports

The drives read and save `.st` images, a disk's sectors alone, and `.msa` ones, which pack them, as well as DMK, IMD and
[HFE](DiskImages.md#hfe-images), and read [flux captures](DiskImages.md#flux-captures). A changed disk saves to its
image. The printer, serial and MIDI ports write what the machine sends to a file, unless a [printer](Printers.md) is
connected, and the serial ports and MIDI IN take what the host sends ([Devices](Devices.md)).

TOS uses the floppy's write-protect bit to detect a possible media change (*A Hitchhiker's Guide to the BIOS*,
`Mediach`, and the TOS floppy VBL probe). No Atari document establishes the level with no disk; Retrocore reports
a selected empty drive as protected. A direct host swap also reports protection until the drive is deselected,
standing in for the time a physical swap takes. This does not write-protect the new disk.

An `.stx` image, which the Pasti tools make of a copy-protected disk, has what the protection looks at: where each
sector is on its track, ID fields with no data, bits that read at random, sectors that take longer or shorter to read,
and whole tracks as Read Track gives them. The controller plays all of it, so the disk's own check runs as it is. Such
a disk saves as `.stx`; saved as another format, it lists what that leaves out. A game can still depend on its TOS,
model or country: a European one may stop at a black screen where the American TOS sets 60 Hz, and one of 1988 may need
TOS 1.00.

An `.ipf` image, the Software Preservation Society's, has what was written on each track. Retrocore reads the same from
it as an `.stx` has, and the controller plays that. It is only read: a changed disk saves as `.stx`, which keeps the protection, or
as another format.

Retrocore also lists, copies, changes and deletes the files on these disks (an `.stx`'s and an `.ipf`'s are only listed and copied) and
on hard disks' partitions, without the machine: in the desktop app's image explorer, and with `retrocore media` ([Disk and tape images](DiskImages.md)).

```text
> retrocore media mkdir work.st AUTO
Made the directory AUTO.

> retrocore media put work.st clock.prg AUTO/
Copied clock.prg, 2140 bytes, to AUTO/CLOCK.PRG.
```

`retrocore media new work.st atarist` makes a formatted disk, as **New Image** in the image explorer does.

## Hard disks

A hard disk on the ST's hard disk port, the Atari Computer System Interface, is a raw image of its blocks. The host
makes blank ones, of 20 MB, the size of Atari's SH204, or of any size to 256 MB. TOS has no hard disk driver of its own,
so a new disk needs Atari's:

1. Start with a floppy of Atari's Hard Disk Utilities in drive A, whose `AUTO` folder starts the driver, `AHDI.PRG`.
2. Partition the disk with `HDX.PRG`. Its **Format** also checks every block, which takes the ST a quarter of an hour
   for 20 MB; a blank disk needs only **Partition**.
3. Install the driver on the disk with `HINSTALL.PRG`. TOS then starts from the disk without the floppy.

`retrocore media new disk.img atarist-hd` makes a disk that is partitioned already, so that step 2 isn't needed
([its sizes](DiskImages.md#a-new-image)), and `retrocore media partition` adds, deletes, moves and resizes its partitions
([A hard disk's partitions](DiskImages.md#a-hard-disks-partitions)).

The disk is a SCSI one behind an adapter, as Atari's drives were, and answers SCSI's six-byte commands. It takes no time
to seek, and moves its bytes at the port's 1 MB a second.

## Debugging

Breakpoints, stepping and the call stack work in the ROM and in RAM, over the 68000's 24-bit addresses, as on the
[Lisa](Lisa.md). Memory reads as it does in supervisor mode, so TOS's variables below `$800` and the chips' registers
show whatever mode the program is in.

A function breakpoint such as `gemdos Fopen`, `xbios Setscreen` or `aes form_alert` stops at a call to TOS by its name,
a log message can trace the calls with their parameters, and the call stack names the call after the routine it reached
([Breakpoints](Breakpoints.md#tos-call-breakpoints)). TOS's variables, such as `_v_bas_ad` at `$044E`, have Atari's
names in expressions, from the SDK's
[`SystemVariables.asm`](../src/Retrocore.Machines.AtariST/Roms/SystemVariables.asm). The disassembly names the GEMDOS,
BIOS or XBIOS call of a `TRAP` when the instruction before it puts the function's number on the stack. It doesn't name
GEM's, which a program makes through one `TRAP #2` with the number in memory; a stopped machine does.

The keyboard's HD6301 is a thread beside the 68000's, with its registers, call stack and memory (`keyboard:$0080`), for
a program that loads code of its own there. Both run at once. A breakpoint in the keyboard stops the machine with the
68000 where it is, and stepping the keyboard runs the whole machine until its instruction ends. The debugger shows the
source of Atari's program there,
[`IntelligentKeyboard.asm`](../src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm), which says how it works,
what it keeps where in its RAM, and where it differs from Atari's description of its commands. With the boot ROM it
shows the source of that too, [`BootRom.asm`](../src/Retrocore.Machines.AtariST/Roms/BootRom.asm). With TOS it shows all
of its source, [`Tos.asm`](../src/Retrocore.Machines.AtariST/Roms/Tos.asm): the BIOS, GEMDOS, the VDI, the AES
and the Desktop.

### ROMs with symbols and no source

Without its source a ROM has its names and documentation from a symbol file in
[`Roms/Symbols`](../src/Retrocore.Machines.AtariST/Roms/Symbols), and the debugger stops in a listing that it writes from
the installed ROM. There is one for each version of TOS, one for the boot ROM and one for the keyboard's. Up to TOS 1.04
GEM's routines call each other by a word from `$F000` on, and the listing names the routine, as in
`.dbyt $F000 | ::GemCall::PlaceText`. Your own source goes in `Sdk\Roms\AtariST` in Retrocore's data folder, as `Tos.asm`,
`BootRom.asm` or `IntelligentKeyboard.asm`, and comes before the SDK's.
[The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) says how these files and the listing work. Another edition
of TOS, such as another country's, has only the names of the system's variables.

`Retrocore.Debug --symbols atarist <folder>` makes the files again after a change to a source.

### Chips run on demand

When the 68000 runs in a batch, the board keeps track of the clocks each chip still owes. At the next possible
interrupt, bus grant or other change another chip can see, it catches up to the previous slice. It then runs the
event's slice in the usual order, including a display edge due at the 68901's Timer B input. The Mega STE also
checks its serial controller before skipping a slice; the board still sees events at the board clock even when the
68000 runs at twice its speed. The board catches up before returning to the host, and debugger steps run every slice.
`StOnDemandTests` runs a board each way, side by side. [Running devices on demand](OnDemandDevices.md) has the method.

- **A new chip** that can affect another chip on its own needs to say when that can next happen. Make the board
  check again when a write, reset or host input could change that time. Keep chips with work on every slice running
  until they are quiet again.
- **A new register or other way to observe a chip** catches up the work it shows first, as the video counter and
  timer registers do. Catch up before changing a chip too, so older clocks use the old settings. A palette write,
  for example, draws the pixels before it in the old colors.
- **A new RAM writer** must catch up the video before overwriting a word that the beam or sampled sound could
  have fetched. The 68000 and debugger use `CatchUpBeforeRamWrite`. DMA and the blitter already run the video
  to their slot before writing.

## What isn't emulated

- **The STE's light gun**, on its controller ports. Those ports' paddles have their registers, but nothing on the host
  moves them, and their joysticks aren't on the host's keys.
- **The STE's bass and treble:** the LMC1992 keeps what a program sets, and the sound doesn't change. The filters
  after the sampled sound's converters aren't there either. National's data sheet for the chip hasn't been found.
- **LocalTalk** at the Mega STE's Z8530, its synchronous modes other than SDLC, and the synchronous format of every
  model's 68901.
- **Cards in the Mega STE's VME slot**, and a 68881 in its socket.
- **Bits 3 to 7 of the STacy's `$FF827E`**, whose use its schematic doesn't show.
- **The ST Book**, which [waits for its ROM](#the-st-book).
- **The TT030 and the Falcon030**, which need a 68030.
- **External sync**, bit 0 of `$FF820A`.

TOS from a disk is untried: the boot ROM asks for its disk and starts a boot sector, but no image with TOS on it has
been at hand. Nor has a dump of TOS 2.02, an early one of the Mega STE's, which MAME doesn't list. Whether to offer
EmuTOS, fetched as the unmodified GPL program it is and never kept or built here, where there is no dump is not decided.

### The ST Book

Atari's notebook of 1991 is compatible with the STE but for what follows. It has an MC68HC000, 1 or 4 MB, the blitter,
the Mega ST's clock, an IDE disk, no floppy drive inside, and an LCD of 640 by 400, monochrome only, whose controller
has a memory of its own, so that the video can stop to save power [34] [36]. It came with a TOS 2.06 of its own, and no
dump of that has been found: MAME has no set for the machine, and archive.org's collections have none. The Mega STE's
TOS 2.06 has a driver for the IDE disk, but it takes input 7 of the 68901 for the monochrome monitor's line, where the
ST Book has its power alarms, so it would set up the wrong screen. What the documents settle:

- Its ROM has 512 KB of addresses at `$E00000`, though the parts list has 256 KB. Its memory is always set to two banks
  of 2 MB, and 1 MB repeats in them.
- `$FF827E` is written: bit 0 turns the LCD controller off, 2 the machine's power, 3 the LCD's bias and 5 the RS-232
  drivers' supply; 4 turns a refresh controller on, 7 is the disk motor's power, and 1, the controller's SHFT output,
  isn't used. That is section 8 of the specification. Its section 10 has 1 turn the Shifter off, 4 the RS-232 supply,
  and 5 unused.
- `$FF9200` reads the switches in its high byte (13 self test, 14 low-speed floppy, 15 DMA sound) and in its low byte
  signals that are 0 when active: 0 the power switch, 1 the lid closed, 2 the clock's alarm, 3 the supply dead, 4 the
  supply low, 5 the modem's wake-up, 7 the expansion bus's. `$FF9210` reads the power's level and `$FF9214` its
  reference.
- The IDE disk is at `$F00000`-`$F0FFFF`, on the low byte's strobe, with A2 to A4 its register and A5 its second set,
  its data not swapped. Its interrupt joins the floppy controller's. The sound chip's port A resets it with bit 6, and
  sets the floppy's density with bit 7.
- Interrupt level 7 is the supply dead, and level 3 the expansion bus.
- Still open: its keyboard and pointing device, and whether it has sampled sound, which its specification leaves to a
  configuration switch.

## Where the documents are silent

The machine is designed from the documents below, and what they leave open is settled by what Atari's own programs need
where that decides it, and otherwise read as the classes' remarks say. These readings are what to doubt first when a
program looks or sounds wrong, especially where Atari's GST MCU drawing does not apply or leaves a timing open:

The [timing evidence table](AtariSTTiming.md) records the current values, how the evidence bounds them,
and which measurements could settle the remaining assumptions.

- **Video timing** (`StGlue`, `StBus`, `StShifter`): [Troed of SYNC's ST STE Scanlines](https://atari-wiki.co.uk/index.php?title=ST_STE_Scanlines)
  records 50 Hz timing and measurements that Atari's documents don't give. Numbering line 0 as the first after
  vertical sync is Retrocore's reading of Atari's monitor charts. Troed places the ST's PAL compare at 56, MMU LOAD
  at 64 and the first pixel 18 clocks after LOAD; this is not a measurement of CPU counter reads or the STE's LOAD.
  Cuddly Demos, More Or Less Zero and Spectrum 512 viewers support an eight-clock counter-read delay relative to
  Retrocore's fetch slots. Atari's *STE Developer Addendum*, “Video Modifications”, describes live writes to the STE counter.
  A write changes the addressed byte immediately without discarding pending advances. A frame reload starts the
  counter afresh. The classic ST applies its line-length and next-line display decisions in slots 56 and 504,
  before writes starting at 54 or 502 respectively can affect them. ST-4081 Rev A sheets 26 and 30 put the
  GST MCU edges at 59.5 and 503.5; its modeled slot order gives the write boundary observed in
  [Troed's bottom-border pulses](https://web.archive.org/web/20240504100245/https://www.atari-forum.com/viewtopic.php?t=24855&start=475#p245652).
  The monochrome vertical-display check stays at slot 220 in the model; the GST MCU drawing puts it at
  215.5 (slot 216), an open difference. The STE and Mega STE model early fetches from slot 0:
  the high-to-low switch used by More Or Less Zero, without fine scrolling, adds 20 bytes at the PAL left edge.
  Fullast Vinner 2 and Soul Surfer also leave the scroll prefetch request set while clearing the pixel shift.
  In that case fetching starts immediately, giving 232 bytes with the right border open. The drawing (sheet 29)
  advances DE through its phase chain; it does not show a separate preload that fetches without advancing the counter.
  The [published GST MCU table](https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#Horizontal_GST_MCU_state_machine.2C_STE)
  also puts the color start decisions at 36 and 40. They choose the modeled fetch slots at 52 and 56 respectively,
  so a pulse can change the start without shortening the line. Normal fetch slots are unchanged.
  The ST, Mega ST and STacy use the separate GLUE and MMU and add 26 by a different switch. See Atari's
  *STE Field Service Manual*, §2.5; [*MegaSTE Service Manual*](https://archive.org/details/Atari_MegaSTE_Service_Manual_June_1991),
  “GSTMCU”; [*Mega ST2/ST4 Schematic*](https://archive.org/details/Mega_ST2-4_Schematic_2-19-1987);
  and [*STacy Schematic* C103419](https://archive.org/details/Atari_STacy_Schematics_smaller_PDF_file).
  The Shifter uses the frame's horizontal origin for color lines, including a line that starts during a transient
  sync-mode switch. [Steve Belczyk's Spectrum 512 palette columns](https://atari-wiki.co.uk/index.php?title=Spectrum_512_file_format)
  constrain the relative timing on all five models, and More Or Less Zero's color raster exercises it on the STE.
  Retrocore infers that pixels begin 28 clocks after its modeled fetch and a
  color write first shows at the second low-resolution pixel of the next slot (third pixel in medium resolution).
  This does not move the fetches or a picture with an unchanged palette.
  [Dio's DL6 trace](https://web.archive.org/web/20171030171753/https://www.atari-forum.com/viewtopic.php?f=16&t=24855&start=363#p238041)
  has 24 clocks from the DE pin to RGB, consistent with 28 if paired with Troed's four-clock comparison-to-DE
  example. The internal comparison wasn't traced. [DE to LOAD varied from three to six clocks](https://web.archive.org/web/20240506133423/https://www.atari-forum.com/viewtopic.php?t=24855&start=250#p236531)
  with the ST wake state. Other preload sequences and exact blanking pulse timing aren't settled here.
- **Words left over** (`StShifter`): on the ST, Mega ST and STacy, a line whose words don't come out in fours leaves
  the rest in the Shifter for the next one, and a resolution pulse while words arrive moves the point where they become
  pixels. Overscan programs depend on both: they end a line with a high-resolution pulse to have the leftovers dropped,
  or start it with a medium one to move the picture by four pixels at a time. Jorge Cwik's reading of the chip gives the
  logic, by which medium resolution also starts four dots after low. When high resolution opens the left border,
  the model drops one held word; if that leaves the count empty, the first LOAD restarts the pixel counter.
  See [the timing evidence](AtariSTTiming.md#s19-one-held-word-at-the-left-opening). The STE and Mega STE start
  each line's words afresh.
- **Wake state**: the ST, Mega ST and STacy model WS4 (DL4), not all possible cold-start phases. The
  [published GLUE comparisons](https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#Horizontal_GLUE_state_machine.2C_ST)
  give different last qualifying writes for each phase. A color display-end comparison requires a color
  resolution as well as the matching frequency, so a high-resolution pulse can open the right border.
  Translating [Troed's WSDETECT](https://github.com/troed/WSDETECT/releases/tag/v1.0) write positions to four clocks
  after our bus-cycle starts gives all five published byte totals from the comparison tables. The corrected
  board agrees with WS4's 204 bytes and [Paulo Simões' three WS4 pulses](https://web.archive.org/web/20240506025733/https://www.atari-forum.com/viewtopic.php?t=24855&start=175#p235739);
  the STE and Mega STE use the GST MCU's
  timing and give 180. This resolves the earlier uncertainty about a single modeled state by consistency,
  not by measuring the CPU write or video-counter read on a hardware trace.
  The late cutoff for an open right border follows the line length: slot 460 on a 508-clock line, instead
  of slot 464 on a 512-clock line. These are modeled fetch slots, not measured DE pin edges.
- **Video and memory writes** (`StBus`): [Jorge Cwik's *Cycle counting on the Atari ST*](https://pasti.fxatari.com/68kdocs/AtariSTCycleCounting.html)
  distinguishes the alignment of RAM and Shifter accesses from the GLUE's timing. A CPU write that starts
  between slots lets the next video or sampled-sound fetch see the old word, and the next video slot see the
  old Shifter registers. The ST's GLUE sees sync and resolution writes at their start; the STE's GST MCU uses
  the later slot. This ordering is inferred, not a measurement of register latch edges. The wait counts are
  unchanged. Nothing can change RAM before the CPU's slot, so it can still read at the start; when an off-slot
  video-counter read samples is unknown and is left unchanged.
- **Color frame length and VBL** (`StGlue`): Atari's GST MCU drawing, ST-4081 Rev A, sheets 26–28,
  places the frame standard comparison at clock 59.5 of line 1 (in slot 56; a CPU write must start by
  52) and VBL at clock 59.5 of line 0 (delivered in slot 60). The classic ST family retains line 0
  slot 76 for the standard and slot 56 for VBL. The selected standard sets the line count, sync and picture origin; the other lines have
  their own width comparisons. The board keeps HBL at slot 0 pending measurements of CPU interrupt response.
- **Display enable to Timer B** (`StBus`): both edges reach the MFP 17 **board** clocks after the modeled comparison,
  even on the Mega STE at 16 MHz. The MFP still selects the active edge through AER; the count, pending bit and
  interrupt follow the input. This does not add a separate IRQ or acknowledge delay. A reversal before the
  pending edge is due cancels the pulse. This also drops 13–16-clock pulses, although the data sheet
  guarantees reliable counting with about 13.02 clocks in each state. In this model, such short pulses
  have only been seen when a line is cut to 224 clocks.
  Only the selected count edge needs a deadline in event-count mode. Pulse-width mode needs both;
  otherwise the board settles the input before an MFP mode or AER write, the next display transition, or the end of a slice.
  Reset does not rewind the running video or its in-flight edge, and the ST has no full machine save state.
  On the GST MCU, sheet 29 places the DE edge 3.5 clocks into the slot. The classic board's offset is not
  known: [Troed's illustrated ST example](https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#MMU.2C_ST)
  shows 376 at the comparison and 380 at the DE pin, not a four-clock constant across wake states and models.
  The [MK68901 data sheet](https://oldwiki.cpcwiki.eu/imgs/9/90/MK68901_MFP_datasheet.pdf) specifies four 2.4576 MHz
  timer periods (~13.02 nominal board clocks) as the **minimum stable input time**, not a measured count
  latency. Combined with the drawing's 3.5 clocks this supports rounding to 17, without modeling crystal-phase
  jitter. Cuddly Demos' classic ST menu has no dashes in 381 sampled frames at 17–24 clocks; 16 leaves dashes.
  The STE service manual (§2.8 and diagnostic T3), Mega STE schematic (rev. 2, sheet 3, U306), Mega ST schematic
  (C100166, sheet 2), and STacy schematic (C103419, sheet 2, U10) document the corresponding DE-to-68901 wiring.
- **Other board timing**: the 68901 makes the 68000 wait one slot, and the ROM none; E falls at clock 0.
  The PSG waits one board clock on every access before the next transfer aligns normally. The GST MCU drawing
  supports it on the STE family; Sommarhack's six-write raster supports the total, not the distribution, on
  the classic family. See [Atari ST timing evidence](AtariSTTiming.md).
  The blitter lets the 68000 run one more cycle, as the manual's example is read. The Atari Wiki's
  [Blitter Starting Time](https://atari-wiki.co.uk/index.php?title=Blitter_execution_times#Blitter_Starting_Time)
  says the STE spends four clocks on arbitration at the start and another four at the end of a transfer.
  The Mega STE takes four additional clocks to start. The Mega ST's exchange timing is not documented here
  and is unchanged. Later bus exchanges in shared mode are not modeled.
- **The STE:** writes to the video base's high bytes clear its low one. `$FF8265` requests an early group of words
  for scrolling; a line that missed that fetch starts from its first pixel. An even-byte write to `$FF8264` sets the
  modeled displacement without changing the fetch request; a word write sets both. From Shifter Inside's even-byte
  write of zero after requesting prefetch, we infer that the write clears the displacement but leaves the request
  set. This exposes the early group on the left in low resolution without moving the end of the line, giving
  336 pixels; the [same sequence does not extend medium resolution](https://zerkman.sector1.fr/index.php?post/2025/08/30/Shifter-Inside-v1.1).
  The model does not apply displacement to a line that did not fetch ahead; nonzero even-byte writes without
  prefetch have not been independently measured.
  Other assumptions include the LMC1992's power-up settings and the level of the samples against the YM2149's.
- **The Mega STE:** the cache takes memory and the ROM, and is emptied when another master has the bus, since its PALs'
  equations aren't known and TOS never empties it; its register's other bits read as 1s; the Z8530 makes the 68000 wait
  as the 68901 does; a drive sees a disk's density by its tracks' length; and the switches read as a machine with a
  high-density drive.
- **`.stx` disks:** a protected track is taken as double density whatever its sectors' lengths, and a write to a sector
  changes its data in the track's image, where that has it whole, but not the CRC there. That a Mega STE has formatted a
  track at high density isn't kept, unless the track's sectors are in order.
- **`.ipf` disks:** cells without a transition for more than 32 µs read at random. The sixth block of a Copylock ST track
  plays 5% slower than the others, as copies of two such disks measure it; the speeds of Amiga protections
  play as usual ones. An unformatted track reads as a gap, not as noise.

Atari's programs and other documents decided some of it. On the STE a bank of memory set too large repeats after the
bank's own size, as TOS 1.06 needs, and not as the specification has it for the ST; the STE's Microwire data register
ends at 0, where the addendum has it end as it began; the blitter's Y increment with NFSR, and a source X increment
whose sign counts even for one word, are as TOS 1.04 uses them. A game showed that the WD1772 takes its sector register
while a command runs, which its data sheet only says not to do, and the chip's step rates, 6, 12, 2 and 3 ms, follow
Atari's BIOS documents, which disagree with Western Digital's sheet and with the developer's kit's page on the chip.

**To compare with,** MAME 0.289 runs `st`, `megast`, `ste` and `megaste`, all marked preliminary, with the keyboard's
real firmware. In low resolution the ST's desktop here has the same screen memory as MAME's, byte for byte, with TOS
1.00, 1.02 and 1.04. MAME's STE and Mega STE have placeholder screen timing, its STE doesn't repeat a bank after its own
size and waits for the Microwire register for ever, its Mega STE has no 16 MHz mode, cache or VME slot, and none has the
hard disk port. Hatari 2.4.1, as Ubuntu packages it, should be the better one for the video's timing, the blitter, the
STE's sound and the Mega STE, but no comparison with it is recorded, nor one of raster and border programs with either.
Atari's diagnostic cartridge [27] [30] would test the machine too, if a dump is found. Hatari and EmuTOS are under the
GPL: neither's source was read, and they may only be run, never copied from.

## The documents

They are in the plans repository's `RetroCore/assets/docs/atarist` unless noted; its `README.txt` gives each one's
source, size and hash. The text beside each scan is OCR, so a number taken from it is checked against the scan.

The ST:

1. `st-hardware-spec-1986-01-07`: *Engineering Hardware Specification of the Atari ST Computer System* (Atari, 7
   January 1986): the main reference, with the memory, I/O and interrupt maps (sections 8-10).
2. `st-hardware-spec-1985-01-24` and `devkit-2-hardware-documentation-1985`: its earlier forms.
3. `devkit-4-ikbd-internals-1985` and `ikbd-protocol-1985-02-26`: the intelligent keyboard's scan codes, commands and
   reports (Atari, 1985).
4. `devkit-3-fd1772-1985`, `interfacing-wd1772` and `wd1770-1772-spec`: the floppy controller and its use through the
   DMA chip.
5. `acsi-application-notes-1985-09-27`: the hard disk bus.
6. `giaccess-sound-chip-1990-03-07`: the sound chip's shared use.
7. `monitor-summary-specifications-1986-05-14` and `sm124-schematic-1986`: the monitors' scan rates and timing.
8. `128k-rom-cartridge-schematics-1987-03-29`: the cartridge port.

TOS and GEM:

9. `hitchhikers-guide-bios-1990-03-05` and `-1985-06-26`: *A Hitchhiker's Guide to the BIOS* (Atari): BIOS and XBIOS
   calls, system variables, startup, boot sectors, cartridges.
10. `gemdos-reference-manual-1990-03-07` and `pexec-cookbook-1991-09-06`: GEMDOS and its program loader (Atari).
11. `gem-programmers-guide-vdi-1989-01`: *GEM Programmer's Guide* volume 1, the VDI (Digital Research).
12. `gem-programmers-guide-aes-1989-01`: volume 2, the AES.
13. `salad-line-a-1987-12-17`: the Line-A calls and their variables (Atari).
14. `ahdi-3.00-release-notes-1989-05-04`: Atari's hard disk driver and its partitions.
15. `rainbow-tos-release-notes-1991-03-05`: TOS 1.04.
16. `ste-tos-release-notes-1990-01-12`: the STE's TOS and the cookie jar.
17. `hard-disk-file-systems-guerin-2014` (third party, a secondary source): partitions, FAT sizes and TOS's limits.

The chips:

18. `mk68901-1982-12` and `mk68901-sgs-thomson-1988-12`: the 68901 (Mostek, SGS-Thomson).
19. `ym2149-1992`: the YM2149 (Yamaha).
20. `rp5c15-1995-06`: the clock (Ricoh).
21. `hd6301-hd6303-handbook-1989`: the keyboard's HD6301V1 (Hitachi; text only, the scan is at the README's URL).
22. `ste-developer-addendum-1989-05-25`: the STE's palette, scrolling, DMA sound, Microwire, controllers and clocks
    (Atari).
23. `blitter-users-manual-1987-06-17` and `-1990-01-25`: *User Manual for the Atari ST Bit-Block Transfer Processor*.
24. In `docs/macintosh`: `z8530-scc-technical-manual-1986-09`. In `docs/m68000`: Motorola's 68000 manual. In
    `docs/scsi`: ANSI X3.131-1986.

The boards:

25. `vme-expansion-tt-megaste-1991-07-19`: the VME slot (Atari).
26. `520st-schematics-1985` (January and February 1985; no text).
27. `520st-1040st-service-manual`: theory of operation, the diagnostic cartridge's tests, schematics.
28. `megast-schematic-1987-02-19`.
29. `ste-schematic-rev-a-1989-10-03`.
30. `ste-field-service-manual-rev-a`.
31. `megaste-schematic-rev-2-1990-04-25`, 11 sheets.
32. `megaste-16mhz-lockup-techinfo-104-fr`: a Mega STE fault at 16 MHz (Atari Benelux, in French).
33. `stacy-schematics`.
34. `stbook-hardware-spec-1992-09-10`: *STBook Hardware Specification* (Atari).
35. `atari-compendium-1992` (Scott Sanders; a secondary source): the models, every call, and a memory map of every
    model (appendix B).
36. `stbook-schematic-rev-7-1992-03-18` (no text).
37. `st-internals-abacus-3rd-ed` (1986; a secondary source): it holds a commented BIOS listing, used for facts and
    names and not for its text.
38. `megafile-30-60-service-manual`: Atari's ACSI hard disks.
39. For later machines: `tt030-hardware-reference-1990-06`, `tt030-schematic-1990-08-08` and
    `falcon030-developer-documentation-1992-10-01`.
40. `pasti-stx-format-guerin-2014-01`: *Pasti File Documentation*, version 0.5, on the STX format, from files.
41. `ipf-documentation-guerin-2016`: *IPF Documentation*, version 1.6, on the IPF format.

Not found, searched for on archive.org and Bitsavers in December 2026: National's LMC1992 data sheet, a hardware
specification of the Mega STE or the STacy, and Atari drawings of the classic ST's GLUE timing.
