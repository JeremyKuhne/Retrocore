# The Atari ST

Retrocore's Atari ST is [`StMachine`](../src/Retrocore.Machines.AtariST/StMachine.cs): Atari's 520ST and 1040ST of 1985
and 1986, Mega ST of 1987, STacy and STE of 1989 and Mega STE of 1991, a 68000 at 8 MHz with 512 KB to 4 MB of memory,
and TOS and its GEM desktop in ROM. It has the ST's screens, 320 by 200 in 16 colors, 640 by 200 in 4 and 640 by 400 in
black and white; its YM2149 sound chip; a keyboard whose own microcomputer runs Atari's firmware; a mouse and two
joysticks; two 3½-inch floppy drives; and printer, serial and MIDI ports. The Mega ST adds the blitter, which moves
blocks of the screen, and a clock, the portable [STacy](#the-stacy) a clock and an LCD panel, and the [STE](#the-ste)
the blitter, 4096 colors, scrolling, sampled sound and two more controller ports. The [Mega STE](#the-mega-ste) runs at
16 MHz too. This guide covers launching it, using it and what debugging it shows. [The plan](backlog/AtariST.md) has how
the machine was worked out from Atari's documents, and the models that come next.

## Launching

**Retrocore: Start Machine…** in the editor and Start Machine in the desktop app list the **Atari ST**, the **Atari Mega
ST**, the **Atari STacy**, the **Atari STE** and the **Atari Mega STE**, which start as they are or with a disk image in
drive A. The desktop app's **Open a Disk or Game** starts an Atari ST with an `.st`, `.msa` or `.stx` disk. A launch
configuration has `"machine": "atarist"`, with `"model": "megast"` for the Mega ST, `"stacy"` for the STacy, `"ste"` for
the STE or `"megaste"` for the Mega STE, and a project's target is `atarist`, `megast`, `stacy`, `atariste` or
`megaste`, with `68000` as its CPU.

The ROMs are those of MAME's `st` set, unzipped: `tos100.bin`, `tos102.bin` or `tos104.bin`, TOS's, and `keyboard.u1`,
the keyboard's. They come from the folder `romDirectory` names, else `RETROCORE_ATARIST_ROMS`, else the cache's
`atarist-roms/extract` folder, there or in its `st` folder. The STE's are those of the `ste` set, `tos106.bin` or
`tos162.bin` and `keyboard.u1`, there or in its `ste` folder, and the Mega STE's those of the `megaste` set,
`tos206.bin` or the two chips of TOS 2.05 and `keyboard.u1`, there or in its `megaste` folder.

The SDK has only the first part of TOS's source, so a launch with TOS needs its ROM. It builds two others, byte for byte the same as the dumps:
the keyboard's from [its source](../src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm), when there is no
`keyboard.u1`, and the boot ROM of the first 520STs, from [its](../src/Retrocore.Machines.AtariST/Roms/BootRom.asm).
With `roms` set to `dumps` the launch needs their dumps too, the boot ROM's only with `boot`.

**The boot ROM** has no TOS: it shows a picture that asks for a disk, and starts the disk, which brings TOS, as Atari's
first disks did. `"tos": "boot"` starts an ST with it, and an ST with neither a `tos` nor an `executable` does when
`roms` is `sdk`, or when no folder of dumps is named and the cache has no whole set. The apps' TOS setting at its
default, 1.04, is the same as none given. A click on **OK** or Return tries drive A again, and then drive B. It reads
floppies only, and has nothing that could start an `executable`.

| Option | What it does |
| --- | --- |
| `model` | `st` (the default), `megast`, `stacy`, `ste` or `megaste`. |
| `tos` | The version of TOS, the United States one: `1.00`, `1.02` or `1.04` (the default), or `boot`, the boot ROM without it. The Mega ST takes `1.02` and `1.04`, the STacy `1.04`, the STE `1.06` or `1.62` (its default), and the Mega STE `2.05` or `2.06` (its default). |
| `ramKilobytes` | The memory: 512, as in the 520ST, 1024, as in the 1040ST and 1040STE (the default), 2048 or 4096; on the Mega ST, 2048 (the default) or 4096; on the STacy, 1024 (the default), 2048 or 4096; on the Mega STE, 1024, 2048 (the default) or 4096. |
| `time` | The Mega ST's, STacy's and Mega STE's clock's time to start at, as an ISO 8601 date and time; the host's by default. |
| `monitor` | `color` (the default), for the low and medium resolutions, or `monochrome`, for the high one. The STacy's own panel is `monochrome`, its default, and `color` puts a color monitor on its port. TOS reads which it is as it starts, so a change restarts the machine. |
| `disks` | Images for drives A and B: `.st`, `.msa`, `.stx`, `.dmk` or `.imd`. A `null` leaves its drive empty. |
| `hardDisks` | Hard disks on the hard disk port, up to eight raw images of their 512-byte blocks (`.img` or `.hda`), by their controllers' numbers from 0. A `null` leaves its number's place empty. Without the option there is one empty place, number 0. |
| `cartridge` | An image of a cartridge's ROM, up to 128 KB, high byte first. TOS looks for one at `$FA0000` as it starts, so a change asks for a reset. |
| `executable` | A GEMDOS program (`.prg`, `.app`, `.tos` or `.ttp`), which TOS starts. See [Programs](#programs). |
| `programFiles` | Files to put on the disk beside the `executable`. |
| `commandLine` | The `executable`'s command line, up to 125 characters. The debugger sets it as the program starts, so the desktop app doesn't. |
| `controllers` | Whether game controllers are joysticks; on by default. |
| `sound` | `speaker` (the default) or `off`. |
| `bootSeconds` | How long to run before stopping, from the reset entry. Only 0 with an `executable`. When the launch loads a program it is about 5 by default with a disk in drive A, and 60 without, about 15 and 43 on the STE, and 12 and 29 on the Mega STE, or 130 without a disk on TOS 2.05; else 0. |
| `screen` | With the color monitor, `color` (the default) or a monochrome screen's `white`, `green` or `amber`, which are also the monochrome monitor's. |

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
screen. The keyboard's firmware drops a step when the mouse turns back, and a program can scale the steps, so in the
desktop app the two pointers can drift apart; pushing against the screen's edge brings them together.

The key bar's **Joystick** makes the host's keypad a joystick, in port 1, which most games read, then in port 0, the
mouse's, then off. 8, 2, 4 and 6 push it, 7, 9, 1 and 3 diagonally, and 0, 5 or Enter fires. In the desktop app the
arrow keys push it and Ctrl fires as well, and opening a disk with **Open a Disk or Game** turns it on, so turn it off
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
2 its backlight, and bit 0 turns off the chip that drives it: with any of them the picture here is black. The mouse is
its trackball. Its hard disk goes on the hard disk port, as any ST's.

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

The drives read and save `.st` images, a disk's sectors alone, and `.msa` ones, which pack them, as well as DMK and IMD.
A changed disk saves to its image. The printer, serial and MIDI ports write what the machine sends to a file, and the
serial ports and MIDI IN take what the host sends ([Devices](Devices.md)).

An `.stx` image, which the Pasti tools make of a copy-protected disk, has what the protection looks at: where each
sector is on its track, ID fields with no data, bits that read at random, sectors that take longer or shorter to read,
and whole tracks as Read Track gives them. The controller plays all of it, so the disk's own check runs as it is. Such
a disk saves as `.stx`; saved as another format, it lists what that leaves out. A game can still depend on its TOS,
model or country: a European one may stop at a black screen where the American TOS sets 60 Hz, and one of 1988 may need
TOS 1.00.

Retrocore also lists, copies, changes and deletes the files on these disks (an `.stx`'s are only listed and copied) and
on hard disks' partitions, without the machine: in the desktop app's media window, and with `retrocore media` ([Disk and tape images](DiskImages.md)).

```text
> retrocore media mkdir work.st AUTO
Made the directory AUTO.

> retrocore media put work.st clock.prg AUTO/
Copied clock.prg, 2140 bytes, to AUTO/CLOCK.PRG.
```

`retrocore media new work.st atarist` makes a formatted disk, as **New Image** in the media window does.

## Hard disks

A hard disk on the ST's hard disk port, the Atari Computer System Interface, is a raw image of its blocks. The host
makes blank ones, of 20 MB, the size of Atari's SH204, or of any size to 256 MB. TOS has no hard disk driver of its own,
so a new disk needs Atari's:

1. Start with a floppy of Atari's Hard Disk Utilities in drive A, whose `AUTO` folder starts the driver, `AHDI.PRG`.
2. Partition the disk with `HDX.PRG`. Its **Format** also checks every block, which takes the ST a quarter of an hour
   for 20 MB; a blank disk needs only **Partition**.
3. Install the driver on the disk with `HINSTALL.PRG`. TOS then starts from the disk without the floppy.

`retrocore media new disk.img atarist-hd` makes a disk that is partitioned already, so that step 2 isn't needed
([its sizes](DiskImages.md#a-new-image)).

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
BIOS or XBIOS call of a `TRAP` when the instruction before it puts the function's number on the stack.

The keyboard's HD6301 is a thread beside the 68000's, with its registers, call stack and memory (`keyboard:$0080`), for
a program that loads code of its own there. Both run at once. A breakpoint in the keyboard stops the machine with the
68000 where it is, and stepping the keyboard runs the whole machine until its instruction ends. The debugger shows the
source of Atari's program there,
[`IntelligentKeyboard.asm`](../src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm), which says how it works,
what it keeps where in its RAM, and where it differs from Atari's description of its commands. With the boot ROM it
shows the source of that too, [`BootRom.asm`](../src/Retrocore.Machines.AtariST/Roms/BootRom.asm). With TOS 1.04 it
shows the source of its BIOS, GEMDOS, VDI, the AES's start and drawing, and the Desktop,
[`Tos.asm`](../src/Retrocore.Machines.AtariST/Roms/Tos.asm); the rest of the AES is a disassembly.
