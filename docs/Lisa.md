# The Apple Lisa 2

Retrocore's Lisa 2 is [`LisaMachine`](../src/Retrocore.Machines.Lisa/LisaMachine.cs): Apple's 1984 Lisa, a 5 MHz 68000
with 1 MB of memory behind an MMU, a 720-by-364 black-and-white screen, a keyboard and mouse read by a COP421, a 400K
Sony floppy drive run by a 6504, a ProFile hard disk on the parallel port, and a speaker. It runs Apple's own ROMs,
either dumps you supply or the SDK's build of them from their sources, and boots LisaTest, the Lisa Office System and
MacWorks from disk images. This guide covers launching it under the debugger, what debugging it shows, [what is not
modeled](#what-is-not-modeled) and [how it is checked](#how-it-is-checked). [The backlog](backlog/M68000-Lisa.md) has
what comes next.

## Launching

**Retrocore: Start Machine…** in the editor and Start Machine in the desktop app list the Lisa as Apple Lisa 2, which
starts as it is or with a floppy disk image in its drive, and a project's target can name `lisa` as its machine, with
`68000` as its CPU: a `bare` program loads at `$020000`, as a launch's does, and runs only once a segment maps that
memory (below). The screen keeps its shape, its dots two wide by three tall, and dims as the Lisa sets its contrast
(dark while the boot ROM tests the screen's memory, dimmer as the Office System dims an idle screen, as LisaEm's notes
have it). Reset, on the editor's key bar or in the panel the desktop app's keyboard icon opens, presses the reset
switch on the back, and Return, Backspace and Tab type the Lisa's keys, as letters, digits and symbols do.

A launch configuration with `"machine": "lisa"` starts a Lisa 2. Its ROMs are, by default, MAME's `lisa2`, `lisa2fdc`
and `lisavideo` sets, unzipped, in the folder `romDirectory` names, else `RETROCORE_LISA_ROMS`, else the cache's
`lisa-roms/extract` folder; each chip may be in that folder or in its set's folder there:

| Chip | MAME's file | Set |
| --- | --- | --- |
| Boot ROM, high bytes and low bytes (revision H) | `341-0175-h`, `341-0176-h` | `lisa2` |
| Video state PROM | `341-0229-a.rom` | `lisavideo` |
| COP421 firmware (keyboard, mouse, clock and power) | `341-0064a.u9f` | `lisa2` |
| Floppy disk controller program ROM | `341-0290-b` | `lisa2fdc` |
| Floppy disk state machine PROM | `341-0172-a` | `lisa2` |
| Sun Remarketing's floppy disk controller ROM, for `floppyDrive` `800K` only | `341-8003-b` | none (`sun800k`) |

With no folder named (`romDirectory` or `RETROCORE_LISA_ROMS`) and no whole set of dumps in the cache, or with `roms`
`sdk`, the launch builds every chip from the SDK's sources, which assemble byte for byte to the dumps (`roms` `dumps`
refuses the launch without them): the boot ROM's (below),
[`VideoStateProm.asm`](../src/Retrocore.Machines.Lisa/Roms/VideoStateProm.asm), with the serial number of the machine
MAME's dump came from, [`CopRom.asm`](../src/Retrocore.Machines.Lisa/Roms/CopRom.asm), the COP421 firmware, written with
[`Cop421.asm`](../src/Retrocore.Machines.Lisa/Roms/Cop421.asm)'s macros for the COP421's instructions under `.cpu
Cop421`, [`FloppyStateProm.asm`](../src/Retrocore.Machines.Lisa/Roms/FloppyStateProm.asm), and the floppy disk
controller's program, [`FloppyRom.asm`](../src/Retrocore.Machines.Lisa/Roms/FloppyRom.asm) and Sun Remarketing's
[`SunFloppyRom.asm`](../src/Retrocore.Machines.Lisa/Roms/SunFloppyRom.asm), built from one source
([`FloppyRom.Program.asm`](../src/Retrocore.Machines.Lisa/Roms/FloppyRom.Program.asm)). Most of the COP421 firmware's
and the floppy disk controller's labels are still addresses. The sources are the copy beside the debug host, or the
folder `sdkRoms` names.

The SDK has a source of the boot ROM, [`BootRom.asm`](../src/Retrocore.Machines.Lisa/Roms/BootRom.asm), which
assembles byte for byte to revision H and is converted throughout, from the vectors to the data
([its log](conversions/LisaBootRom.md)). When the dump is revision H, the debugger maps it to that source: the call
stack shows the ROM's routines and lines, their names evaluate, and breakpoints set in its files bind. The copy beside
the debug host is used, or the folder `sdkRoms` names, such as the repository's `src/Retrocore.Machines.Lisa/Roms`.

| Option | What it does |
| --- | --- |
| `disks` | The floppy disk: a DiskCopy 4.2 image of a 400K disk (TOSEC's `.image` files), or of an 800K disk in the 800K drive; or a [flux capture](DiskImages.md#flux-captures), which is only read, and has to read whole. |
| `floppyDrive` | `400K` (the default) or `800K`: the Lisa 2's single-sided drive, or the double-sided drive of Sun Remarketing's 800K upgrade with its floppy disk controller ROM, 341-8003-B, which MAME has no set for (the plans repository keeps a dump in `lisa-roms/extract/sun800k`). MacWorks Plus reads 800K Macintosh disks, such as System 6's, in it; the boot ROM still boots only from 400K disks, so MacWorks Plus boots from its 400K disk first. |
| `profile` | The ProFile's disk: raw 532-byte blocks (each block's 20 tag bytes, then its 512 data bytes, in block order) or a DiskCopy 4.2 image with 20-byte tags. |
| `profileSize` | A blank ProFile: `none` (the default), `5MB` or `10MB` (Apple's drives, 9,728 and 19,456 blocks), or another whole number of megabytes up to `64MB`, at 2,048 blocks a megabyte. The blank limit keeps creation within the image codecs' in-memory budget; existing ProFile images can be larger. Without `profile` the blank drive is in memory, to keep with Save As; with a `profile` file that isn't there yet, it is written there first, raw for a `.image` and DiskCopy for a `.dc42`. An existing `profile` image keeps its own size. |
| `parameterMemory` | A file that keeps the floppy disk controller's 1K of RAM between sessions, as the Lisa's battery does: parameter memory, where the boot ROM keeps the startup device and the Office System its configuration, is in it. When the file exists it is loaded before the power comes on; it is saved as the session ends, and at the recovery journal's checkpoints once it has changed (a file that did not exist yet, at the first checkpoint). |
| `time` | The clock's date and time to start at, as an ISO 8601 date and time; the host's by default. The clock keeps the year as 0-15 from 1980, so the year moves by twelve years at a time into 1983-1994, which keeps the day of the year and leap years (but for a century year that isn't a leap year, such as 2100). |
| `sound` | `speaker` (the default) or `off`: what the display panel plays, the speaker, which the keyboard VIA's CB2 tone drives at the volume on its PB1-PB3, 0 silent to 7 the loudest. Sound plays in time only at the machine's real speed. |
| `serialLines` | `ready` (the default) or `none`: whether the serial ports' far end is a ready device, asserting each port's DCD and CTS, or nothing plugged in, asserting neither. |
| `bootSeconds` | How long to run before stopping, from the reset entry; without it, the launch stops at the entry. |
| `screen` | `white` (the default), `green` or `amber`. |

The machine starts with the power off. The launch runs until the COP turns the power on, about 75 ms with Apple's
firmware, and the 68000 takes its reset exception, then stops at the boot ROM's entry, `$FE00F6` with revision H. With
a ProFile that holds a system, the boot ROM boots from it; with only a floppy disk, from the disk. The ProFile takes a
real one's time for each block: its seek, half a turn of the disk and the block's sector. A ProFile the Office System
was installed on starts again only with the parameter memory its installer set up (without it the system stops with
error 10738, no driver for the boot device), so keep a `parameterMemory` file with it.

The ProFile protocol numbers blocks with 24 bits, so the drive takes an image of any size; the software on the Lisa
decides how much of it is used. Apple made 5 MB and 10 MB ProFiles (the Lisa 2/10's built-in Widget is 10 MB too), and
the drive answers as the one its image's size is, larger images as a 10 MB one, as the hardware emulators that make
larger drives do. By the X/ProFile's notes, Lisa OS 1.0 uses up to 5 MB, the Office System 2.0 to 3.1 up to 10 MB,
MacWorks XL up to 16 MB, MacWorks Plus 1.0.18 up to 32 MB and MacWorks Plus II up to 2 GB.

A launch's program (`source` or `program`) loads into main memory at its physical address, `$020000` by default,
past the MMU, and the PC is set to that address. It runs from there only once a segment maps that memory. In setup mode,
as the 68000 leaves reset, an address with bits 14-16 clear, as `$020000` is, bypasses the MMU and reads the boot ROM.

Both drives save to their images. The floppy disk saves as a DiskCopy 4.2 image, to its own file or with Save As to a
`.image` or `.dc42`. The ProFile saves to its own file as the kind of image it held, whatever the file is named: raw
blocks stay raw, and a DiskCopy image (as LisaEm writes them) stays DiskCopy with its name. Save As picks the kind by
the new file's name instead: raw blocks to a `.image`, and a DiskCopy image to a `.dc42`, with the name of the DiskCopy
image the disk came from, or `-not a Macintosh disk-` for one that came from raw blocks. A changed disk is kept across a
crash as other machines' disks are. When a program ejects the floppy disk with the controller's eject command, a changed
disk is kept, as `ejected`, until a `save`, `insertAgain` or `discard` names it (see [Devices](Devices.md)).

Outside the machine, [`retrocore media`](DiskImages.md) makes an empty ProFile (`blank-profile`), converts one between the
two kinds of image, and reads and writes its blocks with their tags. It also lists, copies, changes, checks and recovers
the files of the Office System's and Workshop's floppies and ProFiles, and makes new ones (`lisa`, `lisa-hd`).

**New Blank Image...** on the Lisa's ProFile or floppy row in **Drives** creates and inserts a blank image, whether the
machine is on or off. If it is off, the image is in the drive on the next start. For the ProFile, pick 5 MB, 10 MB,
16 MB, 32 MB or another whole-megabyte size up to 64 MB, then choose `.dc42` or `.image`. A launch's missing `profile`
file is created at start, after saved and recovered media have been restored and before booting, if the launch's blank
is still mounted. If another file appears at the deferred path, startup reports a conflict rather than mounting it.
The floppy drive makes a 400K disk (and, as the 800K drive, an 800K one) as a `.dc42` or `.image`, both DiskCopy 4.2.
A DiskCopy image can't hold a disk with nothing on it, so every sector is there, zeroed, for the Office System, the Workshop or MacWorks to
initialize. A file already there is never overwritten. Replacing a changed disk asks whether to save it or discard its
changes. In VS Code, Undo is only available while the machine has an active session. The picker starts in the machine
file's `Disks` folder. For a quick start it uses the default data folder's `Disks`; for a VS Code workspace launch
without a machine file, it uses an existing workspace `Disks` folder, or the workspace itself.

The two serial ports, `serialA` and `serialB`, are the serial controller's channels A and B. What a channel sends goes
to the file its port's **Record** names, each character as its last bit leaves. What the host **sends** to a port
reaches the channel's receiver a character's time apart, at the rate and format its transmitter is set to (the Lisa's
software sets both sides alike; with no rate set, back to back), each once the receiver is on and has none waiting, as a
line with flow control sends them; while the receiver is off, looped back, or held off by the controller's auto enables
without DCD, they wait. The far end is a ready device by default, asserting each port's DCD and CTS, so software that
waits for carrier or clear to send, or sets the controller's auto enables, gets on; with `serialLines` `none` it asserts
neither, as with nothing plugged in. The ports' DTR and RTS outputs aren't acted on.

## Debugging

Addresses are the 68000's 24-bit logical addresses, translated by the MMU as the 68000's mode reads them now:
supervisor mode's in context 0, user mode's in the current context, and before the boot ROM sets the MMU up, setup
mode's, where the ROM is at every address with bits 14-16 clear. A breakpoint at an address meets whatever is mapped
there when the 68000 gets to it. The Variables view shows `D0`-`D7`, `A0`-`A7` (A7 the active stack pointer), `USP`,
`SSP`, `PC`, `SR` and `CCR`, and expressions read memory as `[address]`, `[address].w` or `[address].l`.

The call stack follows `JSR`, `BSR`, `TRAP` and the words from `$A000` to `$AFFF`, which MacWorks' system calls are, on
the user and supervisor stacks, and the interrupts, traces, bus and address errors and the exceptions an instruction
takes (`CHK`, a division by zero, an illegal opcode) as frames on the supervisor stack
([`M68000CallStack`](../src/Retrocore.Hosting/M68000CallStack.cs)). The Lisa's own systems' calls, a word from `$A000`
with the rest of the routine's address in the next, are followed only into the system's handler, so a step over one
stops there. Scrolling back in the Disassembly view finds the instructions before an address on even addresses, as the
68000's are, and lists words that are no instruction as `.dbyt`.

The keyboard types ASCII through the Lisa's keys, holding Shift for capitals; the Lisa has no control key. It is a US
keyboard: its COP reports the US layout (`$BF`). The `lisa/mouse` request moves the mouse `dx` steps right and `dy`
steps down and sets its button with `pressed`. Each step moves the Office System's pointer about one and a half dots
across, or one line down. In the editor's display, click the screen to capture your mouse as the Lisa's mouse, and press
Esc to let it go; in the desktop app, moving the pointer over the screen moves the Lisa's mouse, and its left button is
the Lisa's. The window's pointer is hidden over the screen, and the Lisa's own pointer can drift from it once the Lisa's
stops at the screen's edge. A reset presses the reset switch on the back, which resets the boards, the floppy disk
controller and the 68000, keeping memory, as a double bus fault does.

Retrocore Memory shows the 68000's 16M a 64K window at a time, with six-digit addresses: the window the address it
opens at is in, such as the boot ROM's at `$FE0000`. Going to an address in another window opens that window in its
place.

Data breakpoints watch any of the 68000's addresses, a word read or write matching either of its bytes.

Unless `checkContracts` is `off`, the debugger checks the boot ROM's `;; Keeps:` comments, such as `SendCopsCommand`'s
`Keeps: d0-d4, a0-a2`, each time a call to the routine returns.

### ROMs with symbols and no source

Without `BootRom.asm` the debugger takes the boot ROM's names and documentation from its symbol file,
[`BootRom.LisaH.asm`](../src/Retrocore.Machines.Lisa/Roms/Symbols/BootRom.LisaH.asm), and stops in a listing that it
writes from the installed ROM. Your own source goes in `Sdk\Roms\Lisa` in Retrocore's data folder, as `BootRom.asm`, and
comes before the SDK's. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) says how these files and the
listing work.

`Retrocore.Debug --symbols lisa <folder>` makes the file again after a change to the source.

## How the hardware was read

The machine follows the Lisa Hardware Reference Manual (May 1983) and the Lisa Boot ROM Manual, and MAME's Lisa driver
where the manual's scanned figures are unreadable. The boot ROM and other software settled what they leave open:

- **Memory cycles** start on a 4-clock boundary, as MAME has them. Memory above the installed size reads 0 with no bus
  error, as the boot ROM's memory sizing expects.
- **The VIAs' cycles and the interrupts' acknowledges** end with the 68000's E clock (the manual's section 3): with the
  first of its falls at least ten clocks on, so in 10 to 19 clocks (Motorola's *M68000 User's Manual*, revision 8,
  appendix B), where MAME's take 4. Where the falls are from power-up isn't documented; here one is at clock 0.
- **The `RESET` instruction** pulls RESET/, which "makes all peripheral devices return to their power-on state" (section
  3), so it resets the boards and the floppy disk controller as the reset switch does.
- **The retrace interrupt.** The boot ROM's video test disables and enables it a few microseconds after the retrace bit
  reads clear, and needs the bit to read set again. So disabling ends the request, and enabling again in the same
  retrace does not repeat it. How long a request nothing disables lasts is open: until the latch disables it in MAME,
  90 µs in the manual.
- **Reset** clears every latch, as an LS259 cleared by RESET/ would, the retrace interrupt's among them. MAME leaves
  that one as it was. The manual does not show the LS259's clear input.
- **The keyboard's COP** drives the keyboard line only while its SO is high, and reads its layout on L. MAME's COPs
  report the keyboard unplugged (`$80 $FD`).
- **DIS** holds a 68000 cycle until the floppy disk controller's 6504 clears it, or until the bus timer ends the cycle
  with a bus error after 30 µs (the manual's sections 6.2.2 and 2.7). MacWorks Plus depends on this, as it polls the
  controller without watching DSKDIAG.
- **The floppy disk controller [sleeps](OnDemandDevices.md)** through the loop in which its program waits for a command
  (`$147E`), once its state machine has settled. What each turn leaves in the shared RAM is known, so a look at the
  controller or a command finds it as if every cycle had run.
- **A double bus fault** resets the system. The Office System's installer restarts the Lisa with a deliberate one.
- **Sun Remarketing's floppy ROM**, 341-8003-B, is 341-0290-B with three changes: the speed calibration at `$1E7F` cut
  short, the branch at `$12D4` in the sector header's check made NOPs, and the call at `$143D` made NOPs.

## What is not modeled

No software seen needs these:

- **The keyboard VIA's PB0**, which the manual (6.6.5) has "reset the keyboard". The boot ROM holds it low for about 17
  ms, then waits 1.5 s and reads the COPs' codes again. Holding the I/O board's COP in reset with it turns the power off
  once released, and pulling the keyboard line low with it loses the `$80` before the layout's ID, so neither is the
  wiring. As it is, the ROM reads the power-up's `$80 $BF` after its wait. MAME leaves PB0 unconnected; LisaEm queues
  the keyboard's ID on PB0 low.
- **The parallel port's parity:** the drive's PARITY/ on CB2 (6.5.2), DIAGPAR on PB5, and PRES/ on the keyboard VIA's
  PB5, which "can be used to reset a parity error" (6.6.5). An emulated drive never sends bad parity.
- **DEN/** (PB2), which enables the parallel port's drivers: the drive sees the port whatever it is, as in MAME.
- **The contrast latch's** six bits (a 74C174 holds six), the screen blanked while RESET/ is low, and timer 1 driving
  PB7.
- **The 6504's timing.** It runs at a fixed 2 MHz, as in MAME. The manual (6.2.3) has its timing counter run 8 or 9 states
  of 16 MHz, by whether the 68000 is locked out of the shared RAM, and hold while the 68000 accesses it. It gives the 8
  states to the RAM being shared, but the circuit it goes on to describe gives them to the 68000 keeping away, as in the
  lockout, when the program writes a byte every eight bits of the disk.
- **The floppy disk's speed.** The tachometer follows the speed byte, so the program's speed check and adjustment run as
  on the Lisa, but the bits pass the head at the middle speed of the program's window.

## How it is checked

- **The 68000** matches SingleStepTests' m68000 files cycle by cycle for every instruction: bus cycles, idle clocks,
  registers, prefetch and memory. They were generated from MAME's microcoded core, so they are a strong reference rather
  than ground truth. They do not divide by zero, run an unassigned opcode outside lines A and F, or cover a double bus
  fault, bus errors, trace or interrupts; core tests check those against the manual's sequences and clocks.
  [`Fetch-M68000Tests.ps1`](../tools/Fetch-M68000Tests.ps1) fetches the files at a pinned commit, outside the
  repository, and the suites are inconclusive without them.
- **The boot ROM.** `LisaBootRomOracleTests` follows MAME's 68000 instruction by instruction from reset to the ROM's
  first command to the COP, and clock by clock to its first access of a VIA. `LisaMachineTests` runs its self tests to the end without an error, where
  MAME's Lisa 2 stops at I/O board error 57, and boots LisaTest and the Office System 3.0 startup diskette. The screens
  were checked by eye.
- **The COPs and the floppy controller** follow MAME's in `Cop421OracleTests`, `LisaCopsOracleTests` and
  `LisaFloppyOracleTests`. MAME's controller has no disk data path, so `LisaFloppyDiskTests` read and write disks
  through the 6504's program: every sector of the Office System boot disk, five on each of the TOSEC set's 30 disks, and
  both sides of MacWorks Plus's 800K installer disk.
- **The ProFile.** `LisaProFileTests` follow the boot ROM driver's handshakes and boot from the drive. A whole install
  of the Office System from its five floppies, and its start to the desktop, were run by hand.
- **Disk files.** `LisaWorkshopTests` starts the Workshop 3.0 from a ProFile that Retrocore added a file to. Its File
  Manager repairs a floppy that Retrocore made, copies files on it and to the ProFile, and deletes some, and the floppy
  is whole after it.
- **MacWorks.** MacWorks XL 3.0 and the 1984 MacWorks start the Finder (`MacWorksStartsTheFinder`), and MacWorks Plus
  1.1h starts System 6's from the 800K drive (`MacWorksPlusStartsTheFinderFromAn800KDisk`).
