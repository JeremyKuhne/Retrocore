# The Coleco Adam

Retrocore's Adam is [`AdamMachine`](../src/Retrocore.Machines.Coleco/AdamMachine.cs): a Z80 with 64 KB of RAM and the
[ColecoVision](ColecoVision.md)'s video, sound and controllers, a keyboard, two Digital Data Pack drives, two disk
drives and the SmartWriter printer. Each device runs its own firmware on its own 6801, on the ADAMnet serial line. It
starts SmartWriter, plays ColecoVision cartridges, loads SmartBASIC from tape and boots CP/M 2.2 from disk.

This guide covers what it emulates, its ROMs, how to launch and debug it, and how it is checked.
[The backlog](backlog/ColecoAdam.md) has what is left.

## The machine

| Part | Emulated |
| --- | --- |
| CPU | A Z80A at 3.579545 MHz. The VDP's interrupt is its NMI; INT is the expansion slots' and the controllers' spinners'. It runs without wait states, as MAME's Adam does (below). |
| Memory | 64 KB of RAM in two 32 KB halves, which the memory controller (MIOC, ports `$60`-`$7F`) maps ([`AdamBus`](../src/Retrocore.Machines.Coleco/AdamBus.cs)). Low half: SmartWriter's ROM (with EOS's 8 KB at `$6000` when the ADAMnet port's bit 1 enables it), RAM, the expander's RAM, or OS7 at `$0000`-`$1FFF` with RAM above. High half: RAM, the center slot's expansion ROM (none can be fitted, so it reads `$FF`), the expander's RAM, or the cartridge. |
| Memory expander | 64 KB in the right slot, there by default, at the addresses the board's RAM has. The ADAMnet master's DMA reaches only the board's RAM. |
| I/O | Decoded by A7-A5: `$20`-`$3F` the ADAMnet port (bit 0 resets the network on a falling edge, bit 1 enables EOS's ROM), `$60`-`$7F` the MIOC, `$80`-`$9F` keypad mode, `$A0`-`$BF` the VDP, `$C0`-`$DF` joystick mode, `$E0`-`$FF` the sound chip on writes and the controllers on reads. |
| Video and sound | A TMS9928A ([`Tms9918`](../src/Retrocore.Machines.Chips/Tms9918.cs)) with 16 KB of its own RAM, and an SN76489A, as the ColecoVision has. |
| ADAMnet | One half-duplex serial line, wired-AND and idle high, at 62.5 kbit/s ([`AdamNet`](../src/Retrocore.Machines.Coleco/AdamNet.cs)). The master 6801 reads and writes the Z80's RAM by DMA, holding the Z80 off its bus while it does. EOS reaches it through the processor control block (`$FEC0` by default) and the device control blocks after it, 21 bytes each. |
| Keyboard | Device 1: its 6801 scans the key matrix ([`AdamKeyboard`](../src/Retrocore.Machines.Coleco/AdamKeyboard.cs)). |
| Printer | Device 2: its 6801 drives a daisy wheel, a carriage, a platen and a hammer ([`AdamPrinterMechanism`](../src/Retrocore.Machines.Coleco/AdamPrinterMechanism.cs)). Its page is recorded as text. |
| Disk drives | Devices 4 and 5: two 5¼-inch single-sided 160 KB drives, each a 6801 with a 4 KB EPROM, 1 KB of RAM and a WD2793 ([`AdamDiskController`](../src/Retrocore.Machines.Coleco/AdamDiskController.cs)). |
| Digital Data Pack | Device 8: one 6801 with 1 KB of RAM and two tape drives ([`AdamDataPackController`](../src/Retrocore.Machines.Coleco/AdamDataPackController.cs)). |

**The two resets.** Computer Reset starts the machine with SmartWriter low and RAM high. EOS then boots a disk or a pack
in the first Data Pack drive, or without either starts SmartWriter. Cartridge Reset starts it with OS7 low and the
cartridge high, as a ColecoVision.

**The two models.** Coleco also sold the Adam as an add-on to a ColecoVision, Expansion Module #3. The Technical
Reference Manual calls the two "essentially identical in function" once connected (chapter 1), and section 2.4 lists the
differences: buffers between the boards, no composite video, and OS7 in the ColecoVision. A program sees the same memory
and I/O as far as the manual shows, so this machine stands for both.

**Color TV** (`"screen": "tv"`) shows the picture as a television on the Adam's RF modulator did, as the
[ColecoVision](ColecoVision.md#the-machine)'s does. The Technical Reference Manual derives the color subcarrier and the VDP's
clock from the same 3.58 MHz (2.2.6 and "Clock Generation"), so its false colors stand still too.

**Wait states.** MAME's Adam has no waits on opcode fetches or sound chip writes, where its ColecoVision has both; its
READY line is commented out. The manual says the system has wait-request hardware for the sound chip but not how it is
wired, so the Adam here runs without waits too.

**The 6801s** ([`M6801Microcomputer`](../src/Retrocore.Cpu.M6800/M6801Microcomputer.cs)) run at E = 1 MHz, a cycle at a
time by Appendix F's Table F-1 of the MC6801 Reference Manual, with their ports, timer, serial interface, RAM and ROM.
The table lists `TST`'s last cycle as a write; `TST` changes nothing, so the model leaves that cycle idle. The bi-phase
serial format, the expanded modes' bus strobes, mode 0's external reset vector and standby are not modeled.

All but the keyboard's sleep while their firmware waits in a loop whose turns only look at pins and status, or, but
for the disk drives', in a delay. They wake for a change of the pins, the timer or the serial interface, and for a
look, and have then done what they would have done awake. A debugger that steps keeps them all awake.

**Data Packs** hold two tracks of 128 1 KB blocks. A `.ddp` image's blocks are laid on the tracks as MAME's `adam_cas`
format has them, in 70 µs bi-phase mark cells, and what the firmware writes is decoded back into the image. MAME's drive
never records.

**Disks.** The sectors pass the head where the Adam's own format puts them: the first ID field 115 bytes after the
index, and one every 674 bytes. With the even spacing the WD controller's format gives, CP/M's loader read a block's
status just as the master polled again, the two collided on the line, and the loader said "Bad System".

**The printer's mechanism** is worked out from its firmware, as MAME leaves it out: the wheel's 96 petals in the
firmware's order, its home switch at place 5, two steps to a column with the left margin switch at column 1, and a half
line from detent to detent of the platen. CP/M 2.2 v1.50's list device is I/O port `$40`, not this printer.

## ROMs

The machine's ROMs, and the ColecoVision's, come from [the ROM library](Roms.md): from your own places, or the SDK's build,
which is byte-identical.

With a launch's `roms` as `auto`, `sdk` or `dumps`, or a `romDirectory`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds them instead: MAME's dumps in `romDirectory`, else
`RETROCORE_COLECO_ROMS`, else the cache's `coleco-roms/extract`, each in its set's folder there, or without a whole set the
SDK's build.

| ROM | MAME's set | Source |
| --- | --- | --- |
| OS7, 8 KB: the ColecoVision's BIOS | `adam` | [`Os7.asm`](../src/Retrocore.Machines.Coleco/Roms/Os7.asm) ([log](conversions/Os7.md)) |
| SmartWriter revision 57, 32 KB: the word processor and the boot code | `adam` | [`SmartWriter.asm`](../src/Retrocore.Machines.Coleco/Roms/SmartWriter.asm) ([log](conversions/SmartWriter.md)) |
| EOS 6, 8 KB: the operating system, copied to RAM at `$E000` | `adam` | [`Eos.asm`](../src/Retrocore.Machines.Coleco/Roms/Eos.asm) ([log](conversions/Eos.md)) |
| The ADAMnet master's 6801, 2 KB | `adam` | [`Master.asm`](../src/Retrocore.Machines.Coleco/Roms/Master.asm) ([log](conversions/Master.md)) |
| The keyboard's 6801, 2 KB | `adam_kb` | [`Keyboard.asm`](../src/Retrocore.Machines.Coleco/Roms/Keyboard.asm) ([log](conversions/Keyboard.md)) |
| The printer's 6801, 2 KB | `adam_prn` | [`Printer.asm`](../src/Retrocore.Machines.Coleco/Roms/Printer.asm) ([log](conversions/Printer.md)) |
| The Data Pack drive's 6801, 2 KB | `adam_ddp` | [`DataPack.asm`](../src/Retrocore.Machines.Coleco/Roms/DataPack.asm) ([log](conversions/DataPack.md)) |
| The disk drive's EPROM, 4 KB | `adam_fdc` | [`Disk.asm`](../src/Retrocore.Machines.Coleco/Roms/Disk.asm) ([log](conversions/Disk.md)) |

SmartWriter's last 8 KB is the second half of EOS's 16 KB chip. MAME's `adam` loads a 32 KB `wp_r80.rom` over
SmartWriter's chips, which it marks `BAD_DUMP` and which is a different revision: 27,023 of its bytes differ from
revision 57's. Retrocore runs revision 57. For the oracle tests, MAME is given the revision 57 chips put together as
that file.

Coleco's Technical Reference Manual prints OS7's and EOS's assembly listings. They are copyrighted and not a licensed
release, so the sources don't follow them. The names of the entry points and variables are the manuals'; the rest are
the SDK's.

SmartBASIC 1.0 (Lazer MicroSystems for Coleco, 1983) is a program on its own Data Pack, and has a source too,
[`SmartBasic.asm`](../src/Retrocore.Machines.Coleco/Roms/SmartBasic.asm) ([log](conversions/SmartBasic.md)). The tape
itself is yours to supply.

### ROMs with symbols and no source

OS7, EOS, SmartWriter and the 6801s' firmware also have **symbol files**, in
[`Roms/Symbols`](../src/Retrocore.Machines.Coleco/Roms/Symbols), each with its names, documentation and addresses but
none of its instructions. Where the source isn't there, the debugger makes a listing from the file and the installed
ROM, and stops, steps and sets breakpoints in it. A source of your own, in `Sdk\Roms\Coleco` in Retrocore's data folder
with the SDK's name (`Os7.asm`, `Eos.asm`), is used in place of either. SmartBASIC is a program on a Data Pack, and
needs its source for BASIC debugging. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has the rules,
which are the same here.

`Retrocore.Debug --symbols coleco <folder>` makes the files again after a change to a source.

## Launching

**Start Machine** in the extension and the Desktop list the Adam, bare or with a cartridge, a disk, a Data Pack or a
SmartBASIC file. A launch configuration has `"machine": "adam"` and:

- `cartridge`: a cartridge's image, or MAME's split files in order; the machine starts as Cartridge Reset does;
- `dataPack1`, `dataPack2`: `.ddp` images for the two Data Pack drives;
- `disks`: up to two `.dsk`, IMD, DMK or [HFE](DiskImages.md#hfe-images) images or [flux
  captures](DiskImages.md#flux-captures). A `.dsk` is an Adam image, in 1 KB blocks of two sectors each, interleaved 1,
  6, 3, 8, 5, 2, 7, 4;
- `memoryExpander`: `false` leaves the 64 KB expander out;
- `roms`, `romDirectory`, `sdkRoms`: the ROMs, as above;
- `sound`: `speaker` (the default) or `off`; `controllers`: `false` leaves game controllers out;
- `basic`: a SmartBASIC file, with SmartBASIC's tape in `dataPack1`.

The Data Pack drives, the disk drives and the printer are there. Where the older rule finds dumps, each
needs its set among them. Packs and disks are changed media like any other machine's ([Devices](Devices.md)), and the printer's
**Record** names the file its page goes to.

**Keys.** Typed characters go to the keyboard, one change at a time as its firmware takes them. The other keys are on
the PC keys MAME gives them: Insert is MOVE/COPY, Home STORE/GET, Page Up CLEAR, Delete INSERT, End PRINT, Page Down
DELETE and Caps Lock LOCK. In the Desktop, F1-F6 are the smart keys, F7 WILD CARD, F8 UNDO and F9 HOME; in the extension
they are buttons. Game controllers hold the hand controllers, as on the ColecoVision.

## Debugging

- **The Z80** debugs at source level in OS7, EOS and SmartWriter. A program loads into RAM wherever the memory map has
  it, `$8000`-`$FFFF` as SmartWriter maps it.
- **The six 6801s** (the master's, the keyboard's, the printer's, the Data Pack drive's and each disk drive's) are
  threads beside the Z80, each with its registers, its own memory, a call stack and its firmware's source. They all run
  at once. A breakpoint in a firmware's source stops the machine when that 6801 reaches it, leaving the Z80 where it is,
  in the middle of an instruction if need be. Stepping a 6801 runs the whole machine until its instruction ends.
- **SmartBASIC** has the BASIC thread, once it is loaded: line breakpoints and statement steps, GOSUBs as frames, FOR
  loops and variables, errors with their messages, and `.smartbasic.bas` files. A variable can be changed but not made,
  as SmartBASIC adds a name only when a line naming it is typed.

SmartBASIC's own habits show in the debugger. SAVE writes the program as text and LOAD types it back in, and LIST puts a
space before a REM's text, so each SAVE and LOAD adds a space to it. It reads `.25` a unit low (`$FF $FF $FF $7F $7E`).

## How it is checked

MAME 0.289's `adam` is the oracle. Tests that need dumps, media or MAME are inconclusive without them.

- **`AdamOracleTests`**: with only the keyboard on the network, from power-on the Z80 matches MAME's instruction by
  instruction for 0.4 s. They part at about 0.42 s, in EOS's poll of a device, as MAME's master samples each serial bit
  once from a timer that runs from power-on, so its bytes land some cycles earlier. SmartWriter's screen at 10 s, a line
  typed into it, SmartBASIC loaded from tape at 130 s and CP/M 2.2 booted from disk at 30 s are MAME's dot for dot.
- **The 6801** runs every opcode for Table F-1's count (`M6801CoreTests`), and the keyboard's firmware is traced against
  MAME's (`M6801OracleTests`). The master's, Data Pack's and disk's are checked only through the whole machine's
  boot, tape and disk tests, and the printer's has no oracle.
- **`AdamDataPackSaveTests`** save a SmartBASIC program to a new pack and load and run it from there; `AdamDiskTests`
  and `AdamPrinterTests` run the disk drives and the printer's self-test and SmartWriter's PRINT.
- **`AdamSleepTests`** and **`M6801SleepTests`** run 6801s that sleep beside ones that run every cycle.
- **`Adam6801StopTests`** stop each 6801 in its firmware's main loop, and check that a run with such stops ends with
  every processor's registers as a run without them does.
- **`SmartBasicMachineTests`** and **`SmartBasicDialectTests`** compare the dialect's tokens, listings, numbers and
  memory with SmartBASIC's own on the Adam, and `ColecoRomSourceTests` pins every source's digest.

## The documents

- Coleco, *ADAM Technical Reference Manual*, preliminary release (1984), ADAMTRM in the [bibliography](Bibliography.md):
  the board, the MIOC, ADAMnet and EOS.
- Coleco, *ColecoVision Programmer's Manual*: OS7's entry points.
- Coleco, *ADAM SmartBASIC Manual*, revised edition (1983): the statements, the errors, and BASIC's memory map (appendix
  C). The interpreter lies below LOMEM at 27407, then the symbol table, variables, arrays and strings, the program up to
  HIMEM at 53632, the stack, and EOS's area from 54160.
- Texas Instruments, *TMS9918A/TMS9928A/TMS9929A Video Display Processors Data Manual* (1982).
- Motorola, *MC6801 8-Bit Single-Chip Microcomputer Reference Manual*, and Western Digital's WD279X data sheet.
- MAME's `adam.cpp`, `coleco.cpp` and ADAMnet devices, for what the manuals leave out.
