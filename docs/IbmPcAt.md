# The IBM PC AT

The IBM Personal Computer AT, the 5170 of 1984: an 80286 at 6 or 8 MHz with memory above the first megabyte, a clock
kept by a battery, 1.2 MB diskette drives, fixed disks, and [the PC](IbmPc.md)'s printer and color/graphics, enhanced
graphics, VGA or monochrome adapter. [`AtMachine`](../src/Retrocore.Machines.Pc/AtMachine.cs) runs it. It starts PC DOS
3.3 from a diskette or from a fixed disk. [The 286 clone](#the-286-clone) is the same machine as other makers built it
later, at 12 to 25 MHz.

## The ROMs

The AT's ROMs, and its display adapter's, come from [the ROM library](Roms.md), unless the launch's `roms` is `auto`, `sdk`
or `dumps` or it has a `romDirectory`. They are the chips below, or others that `roms` chooses, and come from your own files
or from the SDK's build of
[`AtBios.asm`](../src/Retrocore.Machines.Pc/Roms/AtBios/AtBios.asm), with Cassette BASIC C1.10
([`CassetteBasic.asm`](../src/Retrocore.Machines.Pc/Roms/Basic/CassetteBasic.asm)), the same as the PC's, which starts when
there is no disk. The build matches IBM's ROMs byte for byte. The debugger shows the BIOS's source, Cassette BASIC's and
the EGA's or the VGA's, for your own files too, and for any of the three versions of the AT's BIOS.

The BIOS is in two chips:

| BIOS | Clock | MAME's set | Files |
| --- | --- | --- | --- |
| June 10, 1985, the default at 6 MHz | 6 MHz | `ibm5170` | `6480090.u27`, `6480091.u47` |
| January 10, 1984 | 6 MHz | `ibm5170` | `6181028.u27`, `6181029.u47` |
| November 15, 1985 | 8 MHz | `ibm5170a` | `62x0820.u27`, `62x0821.u47` |

With `roms` `auto` or `dumps` or a `romDirectory`, the AT looks for these files, and the display adapter's, where
[the PC](IbmPc.md#the-roms) looks for its own, and uses the 1984 BIOS only when the other isn't there. With `sdk`, or with
`auto` when they aren't there, it has the SDK's build. [A changed BIOS or BASIC](Roms.md#building-a-rom) from your own sources is two chips too.

### ROMs with symbols and no source

Without its source, each version of IBM's BIOS and the one for a clone of any speed has its names from a symbol file,
`AtBios.At1.asm` to `AtBios.At3.asm` and `AtBios.AtClone.asm`, and a listing. Cassette BASIC, in the same ROM, has its
own. [The PC's guide](IbmPc.md#roms-with-symbols-and-no-source) tells more.

## Launching

`"machine": "ibmpc"` with `"model": "5170"` starts it, as Start Machine and the Desktop's machine list do.
`displayAdapter`, `cgaVersion`, `monitor`, `egaKilobytes`, `vgaMonitor`, `screen`, `printer`, `serialPort`, `soundCard`,
`midiCard`, `midiOut`, `sound` and `controllers` are [the PC's](IbmPc.md#launching), and these are its own:

| Option | What it does |
| --- | --- |
| `processorMegahertz` | 6 (the default) or 8, each with its BIOS |
| `ramKilobytes` | 256, 512 or 640 (the default) |
| `extendedKilobytes` | The memory above the first megabyte, 0 (the default) to 14848 in steps of 512 |
| `floppyDrives` | One or two of `1200` and `360`, such as `1200,1200`. `auto`, the default, is `1200,360` |
| `disks` | Images for drives A and B |
| `hardDisks` | Images for fixed disks 0 and 1 |
| `fastDisk` | Runs as fast as it can while a disk controller works; `false` runs the disks at their own speed |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed), in place of `fastDisk`. Skip takes the waits out of the diskette drives' transfers |
| `bootSeconds` | How long the BIOS runs before a program loads: 13 seconds, 15 with an EGA, 14 with a VGA, and 0.8 more for each megabyte of extended memory, or 0 with no program |

Each launch writes the battery's memory as IBM's Setup program would, for the drives, memory and display that the
machine has, and sets its clock to the computer's time. What a program changes there is lost at the end.

A program or source file, with `.cpu I80286` or `.cpu I8086` in it, goes in RAM at `$10000` unless it says otherwise,
and starts there in real mode.

## The 286 clone

`"model": "clone286"` starts an AT of about 1988 to 1991, as many makers sold: IBM's design with a faster 80286 on a
chipset, and expansion cards that still run at 8 MHz. It is no one maker's board. Everything in this guide holds for it
but its processor's speed and what this section says. Its options are the AT's, but for these:

| Option | What it does |
| --- | --- |
| `bootSeconds` | With Retrocore's own BIOS 1 second, 2 with an EGA and 2.25 with a VGA, however much memory there is, and else the AT's |
| `processorMegahertz` | 12, 16 (the default), 20 or 25 |
| `bios` | `retrocore` (the default), Retrocore's own, or `ibm`, IBM's changed to take any speed |
| `floppyDrives` | `1440` and `720` too, which are 3½-inch drives, such as `1200,1440`. They need Retrocore's own BIOS, or a `biosImage` that knows them. With Retrocore's, `auto` makes a drive whose disk in `disks` is of 720 KB or 1.44 MB a 1.44 MB one |
| `hardDisks` | [Of any size](#disks) with Retrocore's own BIOS |
| `fastDisk` | As the AT's, and with Retrocore's own BIOS the disks take almost no time of the machine's either; `false` switches both off |
| `biosImage` | A 64 KB file with another BIOS for the board, in place of `bios` |
| `roms` | `auto` or `sdk`, which are the same, as there are no dumps |

**The timing** is that of Chips and Technologies' NEAT chipset (CS8221), from its data book of October 1987. The board's
memory has one wait state at any speed, as the chips start with (register `6Bh`, bit 5). Cards, ports and the refresh
run on a clock of their own at 8 MHz, the data book's external mode, and take the AT's wait states of that clock, which
the chips allow (register `62h`). So a 25 MHz clone works three times as fast as an 8 MHz AT in memory, and no faster
with a display adapter's memory or a disk, but for the shortcut below. The 8237s run at about 4 MHz.

What it leaves out of the NEAT: page mode and interleaving, which would bring memory to 0.7 wait states on average; the
three wait states of the ROM, as if the BIOS had been copied to shadow RAM; the clocks that the two sides take to agree;
expanded memory; and the chips' registers at ports `22h` and `23h`, so a BIOS or program that sets those changes
nothing. The NEAT was made for up to 20 MHz. At 25 MHz the clone has the same rules.

**The BIOS** is always built from the SDK, whatever dumps there are, and the debugger shows its source. It is one of two:

**Retrocore's own** ([`RetroBios.asm`](../src/Retrocore.Machines.Pc/Roms/RetroBios/RetroBios.asm)) is written for this
board, from IBM's descriptions of the interface and not from its listings. It drives the chips as IBM's does, but tests
nothing, so it looks for a disk after 0.6 seconds of the machine's time with a CGA, and 2 with an EGA or a VGA, where
IBM's takes 20 to 32. Its waits are timed by the board's refresh, its timer, its clock chip or the display, and not by counting
instructions, so they last as long at any speed.
It has the services of IBM's, down to the enhanced keyboard's codes, with these differences:

- 3½-inch diskette drives of 720 KB and 1.44 MB, and [fixed disks of any size](#disks), not only those in IBM's table.
- No Cassette BASIC. Without a disk to start, it says so and waits for a key.
- `POST`'s beeps, error numbers and count of the memory as it is tested are gone. Ctrl+Alt+Del restarts as fast as the power does.
- Registers that IBM's documents give no value after a call can differ.

**The disk shortcut** is a port that only Retrocore has, `E0h`. While its bit 0 is set, the heads' moves and the disks'
turns take almost no time, and a fixed disk's sector takes the controller a tenth of a millisecond. Retrocore's BIOS sets it as
`INT 13h` begins and clears it at the end, and otherwise does just what it does without it: the same commands, interrupts
and DMA, which the debugger shows. PC DOS 3.30 then starts from a diskette in less than half a second of the machine's time at 25 MHz,
and not in 8. A program that drives the controllers itself, as a copy protection can, finds the disks at their own
speed. So does everything with `"fastDisk": false`, or with the disks set to their normal speed while the machine runs.
Only a clone has the port. Nothing reads from it, so a BIOS doesn't have to know whether it is there.

**IBM's**, `"bios": "ibm"`, is that of November 15, 1985, assembled with `ANY_SPEED` 1. IBM's stops with a long beep and a short one on a machine faster than 8 MHz, and this leaves that check
out. IBM's also counts loops to wait for a drive, the keyboard or the clock, which end too early at 25 MHz, so this
counts more.

`biosImage` is for a BIOS that you have from a clone of the time. None has been tried yet. One that is made for a chipset
may need registers that aren't here.

## Projects

A project's target can be the AT: `"cpu": "8088"`, `"machine": "ibmpcat"` and `"environment"` `bare` or `msdos`. The
80286 runs the program in real mode, and everything in [the PC's projects](IbmPc.md#projects) holds for it: the segment,
the headers, the portable macros and how a program ends. The headers don't name what only the AT has, and no project's
CPU is the 80286 yet. `clone286` is a target in the same way. `msdos` needs your own PC DOS 3.30 disk, as DOS 2.10 is
from before the AT.

## Disks

The 1.2 MB drive has 80 tracks and takes the PC's 40-track disks too, by stepping twice for each track. Images are of
[the PC's formats](IbmPc.md#disks). The Desktop makes new disks for it, and so does `media new`, as `msdos-1200` and
`msdos`.

A fixed disk is an image of its sectors alone (`.img` or `.hda`), which Save writes back, or a
[CHD](DiskImages.md#chd-images), which it saves as another. The BIOS knows a drive by its type, a number for its
cylinders and heads, always with 17 sectors a track. An image is of the type whose size it has, or the largest of the
BIOS's types 1 to 14 that it has the sectors for. One that is connected while the machine runs is there for the BIOS
after the next start.

The 286 clone's 1.44 MB drive takes 720 KB diskettes too. PC DOS and MS-DOS know those from 3.20 on and 1.44 MB from 3.30 on. `media
new` makes them as `msdos-720` and `msdos-1440`.

**With Retrocore's BIOS a fixed disk has its image's own cylinders, heads and sectors**, and no type. They are those that its
partition table was made for. A disk without one that has just the size of an AT's drive gets that drive's, and any other 63
sectors a track, up to 1,024 whole cylinders, and 16 heads, or the first of 32, 64, 128 and 255 that reach all of it. That is as
much as `INT 13h` can name, about 8 GB, but Retrocore holds the whole image in memory, so an image has at most 2 GB. The launch writes them in the
battery's memory, as type 47, where BIOSes of the time had such a type for a drive that wasn't in their tables. IBM's
adapter has room for 16 heads. For more, the BIOS gives it a sector's number in the whole disk, as later drives
took it. DOS 3.30 makes partitions of up to 32 MB, and DOS 4 and later larger ones. The BIOS has no services but these, so
nothing reaches past the first 1,024 cylinders, and the adapter doesn't tell a program what drive it has (`IDENTIFY
DEVICE`). With `"bios": "ibm"` or a `biosImage`, a disk is of one of IBM's types, as on the AT.

A new disk, which the drive's menu makes with 10, 20, 30, 44 or 117 MB, or on a 286 clone with Retrocore's BIOS with any from 1 to 504, has nothing on it. DOS's `FDISK` and `FORMAT C:
/S` make it one that starts the machine. `FORMAT` reads all of it, which takes three minutes of the machine's time for
20 MB. The image explorer and `media ls` then read its [partitions](DiskImages.md#a-hard-disks-partitions): the primary DOS
partition, `C`, and the logical drives of an extended one, each a volume whose files can be copied in and out.
`retrocore media new disk.hda msdos-hd`, or New Image's MS-DOS (hard), makes one that is partitioned and formatted
already, as DOS 3.30's FDISK and FORMAT would, and DOS's `SYS C:` then makes it start the machine. One larger than 114,750K is
for the 286 clone alone.

## The keyboard

The keys are [the PC's](IbmPc.md#the-keyboard-and-joysticks). The AT's keyboard has one more, System Request,
which only the `ibmpc/key` request holds, with `code` 84. The joysticks are the PC's too, and the AT's BIOS reads them
for a program with `INT 15h` and AH `84h`.

[The serial port](IbmPc.md#the-serial-port) is the PC's as well, with its mouse.

## Debugging

The debugger steps, steps over and steps out of 80286 code, and shows the PC's registers and the machine status word.
An address is the 24-bit one that the processor makes, with address line 20 let through. In protected mode it comes
from the base of the segment, which the processor has read from a descriptor, so a selector that no segment register
holds shows no memory. The program counter can move only in the code segment there. Calls are followed through
interrupts and exceptions, with an exception's error code left out, but not onto the other stack that a call or an
interrupt to a more privileged level goes to.

The 80286 can start an instruction before the last one's write is on the bus. The debugger shows RAM as that write will
leave it, but for one of a `REP MOVS` or `REP INS` that still waits for its data. Display memory changes only
with the write, and a data breakpoint can stop one instruction after the one that wrote.

## The hardware

From IBM's *Technical Reference* for the board, and *Options and Adapters* for the disks.

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | An 80286 at 6 or 8 MHz | `Retrocore.Cpu.I80286`, `AtMachine` |
| Memory | RAM from 0 and from `100000h`, 64 KB of ROM at `F0000h` and again at `FF0000h` | `AtBus` |
| 8237s | Two, at half the CPU's clock: channel 2 is the diskette's, and the others are free | `Dma8237`, `AtBus` |
| 8254 | The tick on IRQ 0, the refresh and the speaker | `Pit8253`, `AtBus` |
| 8259s | Two: IRQ 0 the timer, 1 the keyboard, 2 the second one's 8 to 15, 4 the serial port, 6 the diskette, 7 the printer, 8 the clock, 14 the fixed disk | `Pic8259` |
| MC146818 | The clock and 64 bytes of memory, at `70h` and `71h` | `Mc146818`, `AtConfiguration` |
| 8042 | The keyboard's codes, turned into the PC's, the processor's RESET and the gate of address line 20, at `60h` and `64h` | `AtKeyboardController` |
| Keyboard | 84 keys, with commands from the 8042 and a repeat that programs set | `AtKeyboard` |
| Diskettes | A µPD765 at `3F4h` and `3F5h`, its drive register at `3F2h` and its data rate at `3F7h` | `AtDisketteAdapter` |
| Fixed disks | Eight registers at `1F0h` to `1F7h`, through which the processor moves the data itself | `AtFixedDiskAdapter` |

Memory and ROM have one wait state. On the 8-bit part of the board or its channel, and where nothing answers, a byte
has four and a word's two bytes ten between them; a display adapter adds its own in its memory, and the monochrome
adapter at its 6845's ports too. The display adapters [run on demand](IbmPc.md#display-cards-run-on-demand), as
[OnDemandDevices.md](OnDemandDevices.md) describes.

A gate on address line 20 makes the addresses above a megabyte wrap to 0 as the 8088's do, and the BIOS leaves it so.
To return from protected mode, a program has the 8042 reset the processor. The BIOS sees from a byte in the battery's
memory that it was asked to, and goes on where the program says.

The fixed disks have the times that IBM gives for its 20 MB drive, and an interleave of 3.

What isn't there: the 80287, parity errors, and the 101-key keyboard of the last models.

The machine has been compared with MAME 0.264's `ibm5170` and `ibm5170a`, with each of the three BIOSes. From power-on
to where the BIOS starts the diskette, both read and write the same ports in the same order, but for how often a loop
waits and when interrupts come. From there to PC DOS 3.30's first prompt, with the two BIOSes of 1985, the diskette
controller gets the same 141 commands to seek, read and recalibrate, but the 1.2 MB drive's heads step twice here for
each track of a 360 KB diskette. The values that are read were compared too, but for the display's status, the timer,
port `61h` and the diskette controller's status. They differ in the time of day, undefined bits, the bits of `3F7h`
that show the fixed disk's lines, the EGA's two feature bits at `3C2h`, port `64h` before the first self-test, and the
fixed disk's status, as only MAME had a drive. MAME has no cycles for the coprocessor's ports, and it gets there
sooner. The machine hasn't been compared with a real AT.

## Documents

In the plans repository, `RetroCore/assets/docs`:

- `ibmpc`: *IBM Personal Computer AT Technical Reference*, March 1984 (1502494) and March 1986 (6183355), *IBM Options
  and Adapters Technical Reference*, volumes 1 and 2, and Intel's 80286 *Programmer's Reference* (210498-005) and
  *Hardware Reference* (210760-002), and for the clone's BIOS and 3½-inch drives IBM's *Personal System/2 and Personal
  Computer BIOS Interface Technical Reference*, April 1987, and *Personal System/2 Hardware Interface Technical
  Reference*, May 1988
- `pc-chips`: Motorola's MC146818 data sheet and Intel's 8237A, and for the clone Chips and Technologies' *CS8221 New
  Enhanced AT (NEAT) Data Book*, October 1987
