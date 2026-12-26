# The Tandy 1000 and 1000 SX

The Tandy 1000 (1984) is an IBM PC compatible with the graphics and sound of IBM's PCjr: the CGA's modes, 16-color ones
in system RAM, and a sound chip with three tones and noise. The 1000 SX (1986) is the same design with a faster 8088 and
DMA on the main board. [`Tandy1000Machine`](../src/Retrocore.Machines.Tandy1000/Tandy1000Machine.cs) runs both. They
start MS-DOS from a floppy disk and run GW-BASIC's 16-color modes and DeskMate.

## The ROMs

Each model needs its BIOS and its character generator, which the SDK has no source for. The launch looks in
`romDirectory`, else `RETROCORE_TANDY1000_ROMS`, else the cache's `tandy1000-roms/extract`, there or in the set's folder:

| Model | MAME's set | Files |
| --- | --- | --- |
| Tandy 1000 | `t1000` | `v010100.f0` (BIOS 01.01.00), `video-array.chr` |
| Tandy 1000 SX | `t1000sx` | `8040328.u41` (BIOS 01.02.00), `bigblue.chr` |

## Launching

`"machine": "tandy1000"` starts it, as Start Machine and the Desktop's machine list do.

| Option | What it does |
| --- | --- |
| `model` | `1000` (the default) or `1000sx` |
| `ramKilobytes` | 128 to 640 (the default) in steps of 128. With 128, the 1000 has no DMA controller, as its memory board brings it |
| `floppyDrives` | One or two drives, such as `360`, `360,720` or `720,720`. `auto`, the default, is two drives that read the launch's disks |
| `disks` | Images for drives A and B |
| `fastDisk` | Runs as fast as it can while the disk controller works; `false` runs it at its own speed |
| `printer` | One of the [printers](Printers.md) on the parallel port |
| `serialPort` | What is on [COM1](#the-serial-port): `file` (the default), a device that is always ready, or `mouse` |
| `sound` | `speaker` (the default) or `off` |
| `screen` | `color` (the default), `composite` or `tv` ([composite color](#the-machine)), or `white`, `green` or `amber` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the BIOS runs before a program loads: 9 seconds, or 0 with no program |

The BIOS tests all of the memory first, which takes about 15 seconds at the machine's own speed with 640 KB. Before a
program loads, the launch leaves the test out.

A program or source file, with `.cpu I8086` in it, goes in RAM at `$10000` unless it says otherwise, and starts there.

A project's target can be either model, `tandy1000` or `tandy1000sx`, as [the PC's is](IbmPc.md#projects). With 128 KB its
segment is `$0800`, below the 32 KB that the video's largest modes take from the end of the memory, and with more it is
`$1000`. `<machine.inc>` adds the modes with 16 colors, the sound chip and the video array to the PC's names. In the `msdos`
environment the program runs under your own disk's MS-DOS 3.20.

## Disks

A `360` drive is a 5¼-inch one of 40 tracks, for the 160K, 180K, 320K and 360K disks. A `720` drive is a 3½-inch one of 80.
The machine reads double density only, so 1.2 MB and 1.44 MB disks don't work in it.

`.img` and `.ima` files hold the disk's sectors in order. The drives read IMD, Teledisk, DMK, HFE and flux captures
too, and [DiskImages.md](DiskImages.md) says what each saves as. The Desktop makes new disks, and so does `media new` as
`msdos`, `msdos-160`, `msdos-180`, `msdos-320` and `msdos-720`. They hold files but don't start the machine: MS-DOS's own
`FORMAT /S` makes one that does. The sets of MS-DOS that Tandy sold have its `BASIC`, a GW-BASIC with the 16-color modes.

## The keyboard and joysticks

The screen's keys are the Tandy's, held while they are down, by their place on a United States keyboard. These differ:

| PC | Tandy 1000 |
| --- | --- |
| Pause | BREAK; with Ctrl it stops a program |
| Scroll Lock | HOLD, which pauses the screen |
| Print Screen | PRINT |
| Backslash, <code>\`</code> | The keypad's 7 and 2, which type those characters while NUM LOCK is off |
| Shift with the keypad's 4 and 8 | 4 and 8, which alone are `\|` and `~` |
| End, Page Up, Page Down | The keypad's 1, 9 and 3 |
| F1 to F12, or VS Code's buttons | F1 to F12 |

Text that is pasted, or typed through the debugger, takes the key and shift that the BIOS reads as each character. The
BIOS keeps 15 characters, so paste a line at a time while a program loads.

The first game controller is the right joystick and the second the left, and the numeric keypad can be either.

## The serial port

Tandy's RS-232 board, sold apart from the computer, is always in a slot here, as COM1. A program sees the PC's port in
it, and it works [as that one does here](IbmPc.md#the-serial-port): what it sends goes to a file or the terminal, or
`serialPort` `mouse` puts a mouse of two buttons there. A program that uses the mouse needs a driver, such as
Microsoft's `MOUSE.COM`, loaded first. The SX's manual describes the board, and the 1000 takes the same one. The
1000's BIOS sends one character, `B0h`, as it starts, so a file has that first.

## Debugging

The debugger steps, steps over and steps out of 8088 code, shows CS, DS, ES, SS and the flags, and follows calls near and
far. An address is the 20-bit one on the bus. The memory areas are the CPU's own RAM, the RAM it shares with the video,
the window on that at `$B8000`, and the BIOS. The screen's text is read from the text modes; the graphics ones have none.

## The machine

| Part | 1000 | 1000 SX |
| --- | --- | --- |
| CPU | 8088, 4.77 MHz (28.63636 MHz / 6) | 8088-2, 7.16 or 4.77 MHz by port `62h` bit 3 |
| RAM | 128 KB on the board; to 640 KB with expansion boards, which also bring the 8237 | 384 KB on the board, or 640 KB |
| Video | 6845 and a custom video array, in system RAM | The same, in one chip |
| Sound | SN76489-type chip at `C0h` | The same |
| ROM | 64 KB at `F0000h`; the dump is the same 32 KB twice | 32 KB, selected for all of `F0000h`-`FFFFFh`, so it is there twice |

| Port | What it is |
| --- | --- |
| `00h`-`0Fh`, `80h`-`83h` | 8237 and its page registers |
| `20h`, `40h` | 8259 and 8253 |
| `60h` | The keyboard's scan code |
| `61h` | Bit 0 gate of timer 2, 1 speaker data, 4 internal speaker off (SX), 5-6 sound source, 7 keyboard clear |
| `62h` | Out: bits 1-2 keyboard data and clock, 3 fast CPU (SX). In: 5 timer 2, 4 256 KB video RAM and 6 mono monitor (SX) |
| `A0h` | Bits 1-3 which 128 KB the video RAM is at, 7 NMI enable; on the SX also 0 video off and 4 256 KB of video RAM |
| `C0h` | Sound chip, write only. It holds the CPU for 32 of its clocks |
| `200h` | Joysticks |
| `378h` | Printer |
| `3D4h`-`3DFh` | Video: 6845, mode `3D8h`, color `3D9h`, array address and status `3DAh`, array data `3DEh`, pages `3DFh` |
| `3F0h`-`3F7h` | Floppy controller: NEC 765 and its output register; on the SX `3F1h` swaps drives A and B, as holding F3 at the start does |
| `3F8h`-`3FFh` | The RS-232 board's WD8250, by address lines 3 to 9 alone |

Interrupts: 0 timer, 1 keyboard, 2 hard disk, 3 and 4 serial, 5 vertical sync, 6 floppy, 7 printer. A program lets
the serial one through with the WD8250's OUT 2. The hard disk and other cards aren't built.

**DMA.** The 1000 has it on the board that brings its memory past 128 KB. Channel 0 reads memory every 15 µs to refresh
it, as timer counter 1 asks, and channel 2 is the floppy controller's. The BIOS looks for the 8237 as it starts, and
moves the disk's bytes itself only without one. The 8237 runs at 4.77 MHz at either speed of the SX, and every transfer
has a wait state. The 1000's 8088 has HOLD and HLDA. The SX's is in maximum mode, and its timing chip makes the two from
RQ/GT.

**Video.** The 6845 counts characters of 8 dots (or 16 when `3D8h` bit 0 is clear) of a 14.31818 MHz clock. Every
character fetches two bytes, so a line of 80 fetches 160 bytes.

| Mode | Pixels | From each two bytes |
| --- | --- | --- |
| 0-3 | Text, 40 or 80 columns | Character, attribute |
| 4, 5 | 320×200, 4 colors | 8 pixels of 2 bits |
| 6 | 640×200, 2 colors | 16 pixels |
| 8 | 160×200, 16 colors | 4 pixels of 4 bits, 16 dots a character |
| 9 | 320×200, 16 colors | 4 pixels of 4 bits, 8 dots a character |
| A | 640×200, 4 colors | 8 pixels, the first byte their low bits and the second their high bits |

Every pixel becomes a 4-bit color, is masked by array register 1, and looks up one of 16 palette registers. The border
(register 2) joins after the palette. `3DFh` picks the 16 KB page shown (bits 0-2), the page the CPU sees at `B8000h`
(bits 3-5), and how the 6845's row address splits memory into banks (bits 6-7).

**Composite color.** The screen `color` is an RGB display, `composite` a composite monitor and `tv` a television, as on
the [CGA](IbmPc.md#composite-color): the monitor shows as colors only the patterns of dots that go on, and the
television all fine detail. The first 1000 mixes the colors with the PCjr's resistors, which give each color a
brightness of its own. One of the SX's, and of the 1000A's, differs, which makes the colors of patterns of dots stronger
there. The video array makes the signal inside, and Tandy's manuals don't say how: the hues' phases are taken to be the
CGA's without the delays of its gates, so patterns of dots may have other hues than on the real machine. MS-DOS starts
with the color on. Mode register bit 2 turns it off, and then each color is a gray of its own.

**Keyboard.** 90 keys on a serial link: eight bits, lowest first, then an end bit. A received code interrupts and holds
the keyboard off until port `61h` bit 7 clears it. Caps Lock and Num Lock send a make on one press and a break on the
next. The scan codes past the PC's 83 are Tandy's own.

**Sound.** The timer's square wave enters the sound chip's audio input, so the chip's output has PC beeps too. On the
1000 the internal speaker always gets that output. Port `61h` bits 5-6 choose what the audio jack gets: 0 the timer's
wave alone, 1 nothing, 2 the expansion bus's audio line, 3 the sound chip. On the SX the switch serves the speaker too,
which gets the bus's line from 2 and the sound chip from the rest, and bit 4 turns the speaker off.

## Documents

In the plans repository, `RetroCore/assets/docs/tandy1000`; its `README.txt` says where each came from. The SX's manual
describes each custom chip register by register, so it is the source for both models, and the 1000's service manual
decides where they differ.

- *Tandy 1000 SX Technical Reference Manual*
- *Tandy 1000 Service Manual*, and the *1000A* supplement to it
- *Tandy 1000 enhancements to MS-DOS and GW-BASIC*
