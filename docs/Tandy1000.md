# The Tandy 1000 and 1000 SX

The Tandy 1000 (1984) is an IBM PC compatible with the graphics and sound of IBM's PCjr: the CGA's modes, 16-color ones
in system RAM, and a sound chip with three tones and noise. The 1000 SX (1986) is the same design with a faster 8088 and
DMA on the main board. [`Tandy1000Machine`](../src/Retrocore.Machines.Tandy1000/Tandy1000Machine.cs) runs both. They
start MS-DOS from a floppy or a hard disk and run GW-BASIC's 16-color modes and DeskMate.

## The ROMs

Each model has its BIOS and its character generator. The launch looks for their dumps in `romDirectory`, else
`RETROCORE_TANDY1000_ROMS`, else the cache's `tandy1000-roms/extract`, there or in the set's folder:

| Model | MAME's set | Files |
| --- | --- | --- |
| Tandy 1000 | `t1000` | `v010100.f0` (BIOS 01.01.00), `video-array.chr` |
| Tandy 1000 SX | `t1000sx` | `8040328.u41` (BIOS 01.02.00), `bigblue.chr` |

The [hard disk card](#hard-disks) has its own, `wdbios.rom`, which only a machine with the card needs. It can be in
those folders or in one named `wd1002s-wx2` beside the sets'. A [VGA](#a-vga) in the SX has its own too, `ibm-vga.bin`,
there or in a folder named `ibm_vga`.

When there are no dumps, or `roms` is `sdk`, the machine runs the SDK's build of all of them, which match the dumps byte
for byte: [`Tandy1000Bios.asm`](../src/Retrocore.Machines.Tandy1000/Roms/Bios/Tandy1000Bios.asm), in both versions,
[`Tandy1000Characters.asm`](../src/Retrocore.Machines.Tandy1000/Roms/Characters/Tandy1000Characters.asm), and the cards'
[`HardDiskBios.asm`](../src/Retrocore.Machines.Pc/Roms/HardDisk/HardDiskBios.asm) and
[`VgaBios.asm`](../src/Retrocore.Machines.Pc/Roms/Vga/VgaBios.asm). The debugger shows the source of the BIOS and of the
cards', with the dumps too. `sdkRoms` names another copy: the folder with `Tandy1000` in it, or `Tandy1000`, whose
cards' sources are those in the `Pc` folder beside it, or else the SDK's.

### ROMs with symbols and no source

Without its source, the BIOS has its names from a symbol file in
[`Roms/Symbols`](../src/Retrocore.Machines.Tandy1000/Roms/Symbols), one for each version, and a listing. Your own source
goes in `Sdk\Roms\Tandy1000\Bios` in Retrocore's data folder, as `Tandy1000Bios.asm`. [The PC's
guide](IbmPc.md#roms-with-symbols-and-no-source) tells more, and has the cards' files. `Retrocore.Debug --symbols
tandy1000 <folder>` makes the files again after a change to the source.

## Launching

`"machine": "tandy1000"` starts it, as Start Machine and the Desktop's machine list do.

| Option | What it does |
| --- | --- |
| `model` | `1000` (the default) or `1000sx` |
| `ramKilobytes` | 128 to 640 (the default) in steps of 128. With 128, the 1000 has no DMA controller, as its memory board brings it |
| `displayAdapter` | `tandy` (the default), the machine's own video, or on the SX `vga`, [IBM's VGA](#a-vga) in a slot |
| `vgaMonitor` | The VGA's: `color` (the default) or `monochrome` |
| `floppyDrives` | One or two drives, such as `360`, `360,720` or `720,720`. `auto`, the default, is two drives that read the launch's disks |
| `disks` | Images for drives A and B |
| `hardDisks` | Images for hard disks 0 and 1, on the [hard disk card](#hard-disks), which they bring |
| `hardDiskCard` | `true` puts the card in with no images, for a disk that is made or inserted later |
| `fastDisk` | Runs as fast as it can while a disk controller works; `false` runs it at its own speed |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed), in place of `fastDisk`. Skip takes the waits out of the diskette drives' transfers |
| `printer` | One of the [printers](Printers.md) on the parallel port |
| `serialPort` | What is on [COM1](#the-serial-port): `file` (the default), a device that is always ready, or `mouse` |
| `sound` | `speaker` (the default) or `off` |
| `soundCard` | `none` (the default) or `adlib`, [the Ad Lib card](AdLib.md) |
| `midiCard` | `none` (the default), `mpu401`, [Roland's MIDI interface](Mpu401.md), or `lapci`, [the same with a sound module on the card](Mt32.md) |
| `midiOut` | What the MIDI card plays on: `none` (the default), `mt32` or `cm32l`, [Roland's modules](Mt32.md), or `auto` or a part of a name, [the computer's MIDI device](Mpu401.md#launching) |
| `screen` | `color` (the default), `composite` or `tv` ([composite color](#the-machine)), or `white`, `green` or `amber`. With a VGA it has no `composite` or `tv`, and no `color` with its monochrome monitor |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the BIOS runs before a program loads: 9 seconds, or 0 with no program. With the hard disk card it is 16, or 38 without a disk 0. A VGA adds 1.6 |

The BIOS tests all of the memory first, which takes about 15 seconds at the machine's own speed with 640 KB. Before a
program loads, the launch leaves the test out.

A program or source file, with `.cpu I8086` in it, goes in RAM at `$10000` unless it says otherwise, and starts there.

A project's target can be either model, `tandy1000` or `tandy1000sx`, as [the PC's is](IbmPc.md#projects). With 128 KB its
segment is `$0800`, below the 32 KB that the video's largest modes take from the end of the memory, and with more it is
`$1000`. `<machine.inc>` adds the modes with 16 colors, the sound chip and the video array to the PC's names, and a
program for the SX with a VGA includes `<machines/ibmpc/vga.inc>`, as [`sample/vga`](../sample/vga) does. In the `msdos`
environment the program runs under your own disk's MS-DOS 3.20.

## Disks

A `360` drive is a 5¼-inch one of 40 tracks, for the 160K, 180K, 320K and 360K disks. A `720` drive is a 3½-inch one of 80.
The machine reads double density only, so 1.2 MB and 1.44 MB disks don't work in it.

`.img` and `.ima` files hold the disk's sectors in order. The drives read IMD, Teledisk, DMK, HFE and flux captures
too, and [DiskImages.md](DiskImages.md) says what each saves as. The Desktop makes new disks, and so does `media new` as
`msdos`, `msdos-160`, `msdos-180`, `msdos-320` and `msdos-720`. They hold files but don't start the machine: MS-DOS's own
`FORMAT /S` makes one that does. The sets of MS-DOS that Tandy sold have its `BASIC`, a GW-BASIC with the 16-color modes.

### Hard disks

Neither model came with a hard disk, but both look for a card's BIOS as they start, as an option ROM. The one here is
Western Digital's WD1002S-WX2 of 1985, a controller for two drives that takes the commands of the IBM PC XT's. It needs
DMA, so a 1000 has to have more than 128 KB. The card's BIOS waits 25 seconds for a disk 0 that isn't there.

An image is of the disk's sectors alone (`.img` or `.hda`), which Save writes back, or a
[CHD](DiskImages.md#chd-images), which it saves as another. The card's BIOS knows four drives, all with 17 sectors a
track, and an image is of the one whose size it has, or the largest that it has the sectors for:

| Cylinders | Heads | Size | New disk |
| --- | --- | --- | --- |
| 612 | 4 | 21.3 MB | |
| 615 | 4 | 21.4 MB | 20 MB |
| 615 | 6 | 32.1 MB | 32 MB |
| 977 | 5 | 42.5 MB | 42 MB |

A new disk has nothing on it. Tandy's MS-DOS 3.20 makes it one that starts the machine: `FDISK`, on its second disk, and
after the restart that asks for `FORMAT C: /S`. A partition of less than the whole disk also has to be made the active
one, `FDISK`'s second choice. `FORMAT` reads every track, which takes four minutes of the machine's time for 20 MB.
`HSECT`, the low-level format, works too but isn't needed, as an image has no marks between its sectors. A disk that is
inserted while the machine runs is there for MS-DOS after the next start. The image explorer and `media ls` read its DOS
partition's files, as [a hard disk's partitions](DiskImages.md#a-hard-disks-partitions) says.

## A VGA

With `displayAdapter` `vga` the SX has IBM's PS/2 Display Adapter in a slot, [the card that the PC
takes](IbmPc.md#the-video-graphics-array). The first 1000 can't have it: its BIOS looks for a card's BIOS from `C8000h`
only, and the VGA's is at `C0000h`.

The SX's BIOS looks for a display card as it starts, with the board's own video off. After power-on a VGA doesn't answer
yet, as only its own BIOS turns it on, so the memory test's "Memory Size" shows on the board's video, which this machine
doesn't show with a VGA. After Ctrl+Alt+Del the text isn't seen either, because the BIOS turns the VGA's picture off
first. Then the BIOS starts the VGA's and looks at which display that chose:

- **With a color monitor** it turns the board's video off for good, with port `A0h` bit 0. The 16 KB of the board's
  screen are free then, so MS-DOS has all 640 KB: `CHKDSK` finds 655,360 bytes.
- **With a monochrome monitor** the VGA is at the addresses of a monochrome adapter, and the board's video stays on
  beside it, with its 16 KB. A program that then sets a color mode has both at the color addresses. Both take what it
  writes, and here it reads the board's bytes. Which it reads on the real machine isn't known.

The modes with 16 colors that only the Tandy has are the board's, so a program that uses them shows nothing on the VGA.
The sound chip works as before.

The SX's BIOS keeps the board's video pages in the byte `0040:008A`, where the VGA's BIOS has the number of the displays
that it found, and the SX's BIOS writes the byte after the VGA's has. So `INT 10h` with `AX` `1A00h`, by which programs find a VGA, returns `FFh` for the
display, and many programs then don't use the VGA. The real machines did this too: the comp.sys.tandy newsgroup's [Tandy
1000 FAQ](https://groups.google.com/g/comp.sys.tandy/c/px4dLwISsyE) has owners set the byte with a small program in
`AUTOEXEC.BAT`. `DEBUG`'s `E 40:8A 0B` does it, or `0D` for a monochrome monitor. A program can take `FFh` for a VGA
too, as `sample/vga` does.

The card shares interrupt 2 with the hard disk card. It holds the CPU for its memory at either speed, but not DMA.

MS-DOS 3.20 and `sample/vga` run with it. MAME can't be compared: version 0.289's `t1000sx` stops in the BIOS's first
tests with a `vga` or an `ega` card in any slot, as all of its memory reads `FFh` then.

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

The debugger steps, steps over and steps out of 8088 code, shows CS, DS, ES, SS and the flags, and follows calls near
and far. An address is the 20-bit one on the bus. The memory areas are the CPU's own RAM, the RAM it shares with the
video, the window on that at `$B8000`, the hard disk card's BIOS at `$C8000`, and the BIOS. With a VGA they are also its
memory at `$A0000` and its BIOS at `$C0000`. The screen's text is read from the text modes; the graphics ones have none.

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
| `320h`-`323h` | The hard disk card: data, status and reset, drive jumpers and select, and the DMA and interrupt mask |
| `378h` | Printer |
| `3D4h`-`3DFh` | Video: 6845, mode `3D8h`, color `3D9h`, array address and status `3DAh`, array data `3DEh`, pages `3DFh` |
| `3F0h`-`3F7h` | Floppy controller: NEC 765 and its output register; on the SX `3F1h` swaps drives A and B, as holding F3 at the start does |
| `3F8h`-`3FFh` | The RS-232 board's WD8250, by address lines 3 to 9 alone |

Interrupts: 0 timer, 1 keyboard, 2 hard disk and VGA, 3 and 4 serial, 5 vertical sync, 6 floppy, 7 printer. A program
lets the serial one through with the WD8250's OUT 2. The hard disk card's is 5 on a PC, and its jumper is at 2 here, as
the vertical sync has 5.

**DMA.** The 1000 has it on the board that brings its memory past 128 KB. Channel 0 reads memory every 15 µs to refresh
it, as timer counter 1 asks, channel 2 is the floppy controller's, and channel 3 the hard disk card's. The BIOS looks
for the 8237 as it starts, and moves the disk's bytes itself only without one. The 8237 runs at 4.77 MHz at either speed
of the SX, and every transfer has a wait state. The 1000's 8088 has HOLD and HLDA. The SX's is in maximum mode, and its
timing chip makes the two from RQ/GT.

**Hard disk card.** [`XtFixedDiskAdapter`](../src/Retrocore.Machines.Pc/XtFixedDiskAdapter.cs) is made from Western
Digital's manual and IBM's description of the XT's adapter. Every drive has the times that IBM gives for its 20 MB one,
and an interleave of 3. Its known limits: no sector or track is bad, also after the command that marks one, and a format
doesn't change the interleave.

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

The video [runs on demand](OnDemandDevices.md), as [the PCjr's](Pcjr.md#the-machine) does. Anything new that writes its
RAM must go through `Tandy1000Video.WriteMemory`, or get the RAM from `Memory` each time.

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
which gets the bus's line from 2 and the sound chip from the rest, and bit 4 turns the speaker off. An
[Ad Lib card](AdLib.md) in a slot has its own output, which is heard whatever these bits choose.

## Documents

In the plans repository, `RetroCore/assets/docs/tandy1000`; its `README.txt` says where each came from. The SX's manual
describes each custom chip register by register, so it is the source for both models, and the 1000's service manual
decides where they differ.

- *Tandy 1000 SX Technical Reference Manual*
- *Tandy 1000 Service Manual*, and the *1000A* supplement to it
- *Tandy 1000 enhancements to MS-DOS and GW-BASIC*
