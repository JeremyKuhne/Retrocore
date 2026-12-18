# Backlog: the Coleco Adam and the ColecoVision

Status: **started 2026-12-15.** Phases 0 to 7 are built. Phase 7's sources are OS7's, EOS's and SmartWriter's ([naming logs](../conversions/Os7.md), [EOS](../conversions/Eos.md), [SmartWriter](../conversions/SmartWriter.md)) and the 6801 firmware's: the keyboard's ([log](../conversions/Keyboard.md)), the printer's ([log](../conversions/Printer.md)), the Data Pack's ([log](../conversions/DataPack.md)), the disk drive's ([log](../conversions/Disk.md)) and the ADAMnet master's ([log](../conversions/Master.md)); phase 8 has begun: the PAL ColecoVision and SmartBASIC's source ([log](../conversions/SmartBasic.md)) are done, and the Adam builds every chip from the SDK's sources when there are no dumps (or with `roms: sdk`). The debugger shows and stops on the six 6801s beside the Z80. The proposed decisions below go
ahead as written unless Jeremy changes them; each phase ends in a review.

The Coleco Adam (1983) is a Z80 home computer that grew out of the ColecoVision console's Expansion Module #3, and
it keeps the console's chips: a Z80, a TMS9928A video display processor (VDP) with 16 KB of its own memory, an
SN76489A sound chip, the hand controllers and the cartridge slot. What sets it apart is ADAMnet: the keyboard, the
printer, the Digital Data Pack tape drives and the disk drives each have their own 6801 microcontroller, and a
master 6801 on the motherboard talks to them over one shared serial line and moves their data into the Z80's memory
by DMA. The Z80 never touches a peripheral: it writes a request into a device control block in its own memory, and
the master 6801 does the rest. Its firmware is EOS (the Elementary Operating System) and SmartWriter, the word
processor it starts in when no tape or disk boots; SmartBASIC loads from tape.

The goal is the Kaypro's and the Lisa's level of support:

- the ColecoVision first, as its own machine, since it is the Adam's video, sound, controllers and game mode with
  nothing else;
- the Adam with SmartWriter, the keyboard, both Digital Data Pack drives, two disk drives, the printer and the
  64 KB memory expander;
- every ADAMnet device running its own 6801 firmware, as MAME does, rather than a trap that answers EOS's requests;
- tapes and disks that save;
- the debugger, the extension, Start Machine and the Desktop;
- MAME's `coleco` and `adam` drivers as the trace oracle.

## The hardware

From MAME's `adam` and `coleco` drivers and its ADAMnet devices (`src/mame/coleco/adam.cpp`, `coleco.cpp`,
`src/devices/bus/adamnet/`), Coleco's ADAM Technical Reference Manual and the TI VDP data manual. Phase 0 confirms
each row against the manuals.

| Part | What it is |
| --- | --- |
| CPU | A Z80A at 3.579545 MHz (the 7.15909 MHz crystal halved), as in the ColecoVision. The VDP's interrupt is the Z80's NMI, not INT; INT is the expansion slots' and the controllers' spinners'. In MAME's ColecoVision the sound chip's READY holds the Z80's WAIT while it takes a write and each M1 cycle gets one wait clock; MAME's Adam has neither (its READY line is commented out, waiting on better WAIT emulation in MAME's Z80), and the Technical Reference Manual doesn't say how the Adam wires READY, so the Adam runs without waits, as MAME's does. |
| Memory | 64 KB of RAM, in two 32 KB halves the memory controller (MIOC, port `$60`-`$7F`) maps. Low half: SmartWriter's ROM (with EOS's 8 KB at `$6000` when the ADAMnet port's bit 1 enables it), RAM, the expander's RAM, or OS7 at `$0000`-`$1FFF` with RAM above. High half: RAM, an expansion ROM, the expander's RAM, or the cartridge. |
| Game mode | The reset switch beside the cartridge slot (Cartridge Reset) starts the machine with OS7 low and the cartridge high, as a ColecoVision; Computer Reset starts it with SmartWriter low and RAM high. |
| I/O | Decoded by `A7`-`A5`: `$20`-`$3F` the ADAMnet port (bit 0 resets the network on a falling edge, bit 1 enables EOS's ROM), `$60`-`$7F` the MIOC, `$80`-`$9F` keypad mode, `$A0`-`$BF` the VDP (A0 chooses data or register), `$C0`-`$DF` joystick mode, `$E0`-`$FF` the sound chip on writes and the two controllers on reads (A1 chooses which). The rest go to the expansion slots: the ADAMlink modem at `$5E`-`$5F`, and third-party cards: MAME's port notes give `$40` to a parallel printer port and `$42` to the bank of expansion memory larger than 64 KB. |
| VDP | A TMS9928A at 10.738635 MHz (a 5.37 MHz pixel clock, 342 pixel clocks a line, 262 lines). 16 KB of VRAM reached only through the VDP's ports; Graphics I, Graphics II, Multicolor and Text modes; 32 sprites, four a line, with the fifth-sprite flag and coincidence; the frame interrupt. The CPU's VRAM accesses must be spaced while the screen is drawn, and games that write too fast lose bytes on real chips. The 9928A has a Y, R-Y, B-Y output; PAL ColecoVisions have the TMS9929A (313 lines). |
| Sound | An SN76489A at 3.579545 MHz: three tones and noise. MAME's `sn76489` and `sn76489a` differ in the noise register's feedback and output bits and in the output's polarity; phase 1 checks which of the two chips Retrocore's `Sn76489` (the BBC Micro's) models. |
| Controllers | Two ColecoVision ports, each a joystick, two fire buttons and a 12-key keypad, read in two halves selected by keypad or joystick mode. The Super Action Controller and the Roller Controller add spinners, whose edges raise INT. |
| ADAMnet | One half-duplex serial line, wired-AND, idle high, at 62.5 kbit/s (the 6801s' serial interfaces at E/16 with a 1 MHz E). The master 6801 (internal 2 KB mask ROM, "master rev A") reads and writes the Z80's RAM through its ports 1, 3 and 4 (address and data) and port 2's DMA and write lines, strobed by SC2. EOS reaches it through the processor control block (PCB, `$FEC0` by default) and the device control blocks (DCBs) after it, 21 bytes each. |
| Keyboard | Device 1: its own 6801 (internal ROM) scanning the key matrix. |
| Printer | Device 2: the SmartWriter daisy wheel printer, its own 6801 (internal ROM) driving the wheel, carriage, platen and ribbon. The Adam's power supply is in the printer. |
| Digital Data Pack | Device 8 (and 24 for the second drive): one 6801 (internal ROM, expanded multiplexed mode) and its RAM, driving up to two drives. A pack is a cassette-shaped tape with two tracks of 128 1 KB blocks (256 KB), phase encoded at 70 µs a bit cell, read and written at 20 inches a second and searched at 80. |
| Disk drive | Devices 4 and 5: a 5¼-inch single-sided drive (40 tracks, 8 sectors of 512 bytes, 160 KB), each with a 6801 in expanded mode running a 4 KB EPROM (MAME's `M6803`), 1 KB of RAM and a WD2793 at 1 MHz. Third-party EPROMs gave 320 KB, 720 KB and 1.44 MB drives. |
| Expansion | Three internal slots: left (the ADAMlink 300-baud modem), centre (an expansion ROM), right (the 64 KB memory expander, banked further through `$42` by third-party expanders). The side port took third-party hard disks, serial and parallel cards. |

### The ROM sets

All but the PAL OS7 are in MAME's `adam` set and its devices' sets; none may be committed.

| ROM | Size | What it is |
| --- | --- | --- |
| OS7 (`os7.u2`) | 8 KB | The ColecoVision's BIOS: the start-up screen, the VDP, sound and controller routines cartridges call. The same dump is MAME's `coleco`. |
| SmartWriter (`alf @1`-`@3 rev 57`) | 24 KB | The word processor and the Adam's boot code, `$0000`-`$5FFF` in computer mode; its last 8 KB is in the EOS chip, so SmartWriter is 32 KB in all. MAME also loads a 32 KB `wp_r80.rom` it marks `BAD_DUMP` ("should be separate 8/16K ROMs"); phase 0 finds out which image is right. |
| EOS 6 (`eos 6 rev 57`) | 16 KB | Two 8 KB halves, both mapped at `$6000`: SmartWriter's last 8 KB, and EOS when the ADAMnet port's bit 1 is set (MAME loads the chip's halves swapped). EOS is copied into high RAM at start-up. |
| Master 6801 (`master rev a`) | 2 KB | The ADAMnet master's mask ROM. |
| Keyboard, printer, Digital Data Pack 6801s | 2 KB each | Each device's mask ROM. |
| Disk controller (`adam disk u10 ad 31 rev a 09-27-84`) | 4 KB | The disk drive's EPROM; the 320 KB, 720 KB and 1.44 MB EPROMs are options. |
| ColecoVision PAL OS7 | 8 KB | `colecop`'s BIOS, for the PAL ColecoVision. |

## Proposed decisions

1. **Two machines in one project.** `Retrocore.Machines.Coleco`, with the machine ids `colecovision` and `adam`. The
   ColecoVision is built first: it is a third of the work and needs none of ADAMnet, so it proves the VDP, the sound
   chip, the controllers and cartridges on hundreds of games before the Adam needs them. A cartridge launched on the
   Adam starts it in game mode.
2. **The VDP is shared.** `Tms9918` goes in `Retrocore.Machines.Chips` with the 9918A, 9928A and 9929A as variants,
   since the TI-99/4A, MSX and SG-1000 have the same chip and are likely later machines. The sound chip is the
   existing `Sn76489`, which gains the SN76489A's noise register as a variant if it differs from the SN76489A's.
3. **ADAMnet at the hardware level.** Every ADAMnet device runs its own 6801 firmware on a 6801 core, and the
   network is the shared serial line between their serial interfaces, as MAME does it and as the Lisa runs its COP's
   firmware rather than imitating its protocol. A device that answered EOS's DCBs directly would be faster to build,
   but copy-protected tapes, the third-party disk EPROMs, the firmware's own timing and the debugger's view of the
   6801s all need the real firmware, and the dumps exist. The keyboard, printer and tape 6801s have mask ROMs that
   are dumped in MAME's sets, so nothing is missing.
4. **A 6801 core, from the 6800's.** `Retrocore.Cpu.M6800` gains the MC6801 (and MC6803, its ROM-less part) as a
   variant instruction set and core, as the 65C02 is to the 6502: the new instructions (`ABX`, `ADDD`, `SUBD`,
   `LDD`, `STD`, `LSRD`, `ASLD`, `MUL`, `PSHX`, `PULX`, `BRN`, `CPX`'s full flags, `JSR` direct), its own cycle
   counts, and the on-chip ports, timer and serial interface as a chip the core's bus reaches at `$00`-`$1F`, with
   the internal RAM and ROM by mode. The 6800 core's bus timing has not been checked against hardware traces; the
   6801's is checked against MAME's `m6801` core per instruction, and against the data sheet's cycle-by-cycle table.
5. **Tape as signal, from block images.** A Digital Data Pack is kept as its 256 blocks (MAME's `.ddp`), and the
   drive turns them into the two tracks' phase-encoded transitions at the tape's speed as the 6801 reads them, and
   decodes what it writes back into blocks, as the Lisa's Sony drive does with GCR tracks. MAME's `adam_cas` format
   and the Technical Reference Manual say how a track is laid out (leader, sync bytes, header, data, checksum, gap).
6. **The sources.** Coleco's Technical Reference Manual includes EOS 6's and OS7's assembly listings, from Coleco's
   development system, but it is a copyrighted printed listing, not a licensed release, so as with Atari's OS it is
   not imported or followed. The ROM sources (phase 7) are our own native source that assembles byte-identically to
   the dumps, with the names EOS's and OS7's published entry points and DCB fields have (the Technical Reference
   Manual's tables, the EOS Programmer's Manual, the ColecoVision Programmer's Manual) and descriptive names
   elsewhere. The 6801 firmware's sources come after the Z80's.
7. **ROMs outside the repository.** Tests that need Coleco's ROMs read them from `RETROCORE_COLECO_ROMS`, as the
   Lisa's read `RETROCORE_LISA_ROMS`, and are Inconclusive without it. Once a ROM has an SDK source, the tests that run it
   are to take the SDK's build when the dump is missing, as the other machines' do. Unit tests use synthetic ROMs and VDP
   programs written here.

## Shape in the code base

A new project, `Retrocore.Machines.Coleco`, with `ColecoVisionMachine`, `AdamMachine`, `ColecoBus` (the ColecoVision's
map) and `AdamBus` (the MIOC's map), `ColecoControllers`, `ColecoCartridge`, `AdamNet` (the line), `AdamMasterPins`,
`AdamKeyboard`, `AdamPrinter`, `AdamDataPack` and `AdamDiskDrive`, and the memory expander (built into `AdamBus`).

What it reuses:

- **The Z80 core** (`Retrocore.Cpu.Z80`), T-state exact and checked against SingleStepTests, ZEXDOC and FUSE. It has
  NMI and WAIT; the VDP drives the first and, on the ColecoVision, the sound chip's READY the second.
- **`Sn76489`**, already the BBC Micro's, with the A variant's noise register if it differs.
- **The 6800 core** (`Retrocore.Cpu.M6800`), the base for the 6801, with its instruction set as data, assembler,
  disassembler and debug view.
- **`WesternDigitalFloppyDiskController`**, the FD179x model the Kaypro and the CoCo use, for the drive's WD2793 (an
  FD1793-compatible part, with a true data bus, that adds an internal data separator), which it gains as a variant.
- **`Retrocore.Media`'s floppy images** (`FloppyDisk`, IMD and DMK) and its block devices, for disks, and its tapes'
  patterns for the Data Pack.
- **The device model, debugger, extension and Desktop**, unchanged in shape. Each machine adds a debug target and
  catalog entries. A debug target lists the processors it shows as threads (`IDebugTarget.Processors`, each an
  `IDebugProcessor`), so the Adam's shows the Z80; its 6801s joined it as threads in phase 8.

At the start, the missing pieces were (the dated entries below record what was built; the ColecoVision and Adam are
now in both catalogs):

- the TMS9918 family;
- the 6801 (instructions, on-chip ports, timer, serial interface, modes);
- the master 6801's DMA path into the Z80's RAM. MAME writes the RAM at once and doesn't stop the Z80; phase 0 reads
  the schematics for how the board arbitrates (the Z80 core has BUSRQ since phase 4's first part);
- the ColecoVision controllers and the Adam keyboard's matrix;
- the Data Pack's tape transport and `.ddp` images;
- Adam disk images (`.dsk`: 1 KB blocks as two 512-byte sectors, in the 8-sector interleave 1, 6, 3, 8, 5, 2, 7, 4,
  as MAME's `adam_dsk` reads them);
- ColecoVision cartridge images (`.col`, `.rom`; 8 KB to 32 KB, and the larger bank-switched ones later);
- the printer's output, as text and as the page it types.

## Evidence

- **MAME** (0.289 is in the cloud cache) as the trace oracle: `coleco` for the ColecoVision and `adam` for the Adam,
  with Lua scripts like `LisaOracle.lua` that log the Z80's and each 6801's instructions and clocks. MAME's VDP is a
  scanline renderer with its own access timing; where it and the data manual differ the manual wins, and the plan
  records what each says, as the Lisa's does.
- **The TMS9918A/TMS9928A/TMS9929A Video Display Processors Data Manual** (TI, 1982) and Sean Young's TMS9918
  documentation for the access windows and status flag timing.
- **The MC6801 data sheet and the MC6801 Reference Manual** for the instructions, cycles and on-chip peripherals.
- **Coleco's ADAM Technical Reference Manual**, the EOS Programmer's Manual and *The Hacker's Guide to ADAM* for
  EOS's DCBs, ADAMnet's commands and the media layouts; the ColecoVision Programmer's Manual for OS7's entry points.
- **MAME's software lists**, the ColecoVision's (`coleco`, `coleco_homebrew`) and the Adam's (`adam_cart`, `adam_cass`,
  `adam_flop`; the Adam takes the ColecoVision's too), for the test media, with their hashes.

## Phases

### 0. Fixtures and references

Under `%USERPROFILE%\Retrocore`, never committed, each folder with a `README.txt` of sources and SHA-256 hashes.

- **`coleco-roms`:** MAME's non-merged `coleco`, `colecop` and `adam` sets with the ADAMnet devices' sets (`adam_kb`,
  `adam_prn`, `adam_ddp`, `adam_fdc` and its variants), with a `mame` ROM path.
- **`coleco-media`:** a few cartridges, SmartBASIC on a Data Pack, a CP/M 2.2 boot disk and a few `.dsk` and `.ddp`
  images from MAME's lists.
- **`docs\coleco`:** the Technical Reference Manual, the EOS Programmer's Manual, *The Hacker's Guide to ADAM*, the
  ColecoVision Programmer's Manual, the VDP data manual, the MC6801 data sheet and the WD279x data sheet.

Then: which SmartWriter image is right, whether MAME's `adam` boots SmartWriter and loads SmartBASIC from tape and a
disk (its status is the oracle's limit), and how the master 6801's DMA holds the Z80.

**Built 2026-12-15.** In Jeremy's private `plans` repository under `RetroCore/assets`, listed in its `fixtures.md`:

- **`coleco-roms`** holds MAME 0.289's non-merged `adam`, device, `coleco` and `colecop` sets, extracted, with a `mame`
  ROM path (`coleco` and `colecop` verify good, `adam` best available).
  - MAME's `adam` loads `wp_r80.rom` last over `$0000`-`$7FFF`, and it is a different SmartWriter revision from the
    rev 57 chips (27,023 of its bytes differ from `alf @1`-`@3` and the EOS chip's second half). Retrocore runs the rev
    57 chips, the good dumps; `mame-rev57` is a ROM path whose `wp_r80.rom` is those chips put together, so MAME runs
    them too and stays the oracle. Both revisions boot to SmartWriter's screen.
  - With `mame-rev57`, MAME 0.289 loads SmartBASIC 1.0 from a Data Pack in about 110 seconds and boots CP/M 2.2 from a
    disk in under 30, so tapes and disks are within the oracle's reach.
- **`coleco-media`** holds MAME 0.202's `adam_cart`, `adam_cass` and `coleco` lists and three `adam_flop` disks
  (CP/M 2.2, SmartBASIC, EOS utilities), each extract folder a ROM path; MAME 0.289 verifies every set they have.
- **`docs/coleco`** holds the text of the Technical Reference Manual, the ColecoVision Programmer's Guide, the VDP
  data manual, the MC6801 Reference Manual and the WD279X data sheet (for the disk drive's firmware). The EOS
  Programmer's Manual and *The Hacker's Guide* are still to fetch.
- **The master 6801's DMA:** the Technical Reference Manual (section 2) has the MIOC assert the Z80's BUSRQ for it,
  "generally" the only device that does. MAME doesn't model BUSRQ. Phase 4 adds BUSRQ and BUSAK to the Z80 core.
  Built 2026-12-16 in the core: `Z80Signals.BusRequest`, sampled at the end of each machine cycle, and
  `Z80Processor.IsBusReleased`; the Adam drives it from phase 4's second part (below). In MAME's trace of the
  master's firmware (its byte read at `$F800`), the master's P2 bit 0 (_DMA) is an output, low, for about 20 E cycles
  around each byte it moves.

### 1. The VDP and the sound chip

- `Tms9918`: registers, the address and read-ahead latches, VRAM, the four modes, sprites with the four-a-line limit,
  the fifth-sprite flag and coincidence, the frame interrupt and the status register's read-to-clear, a frame at a
  time with the CPU's accesses placed in the line they land in. Tests run VDP programs on a bare Z80 and check frames
  by hash, as `Trs80RenderExactnessTests` and `GtiaShifterTests` do.
- The access windows: where a too-fast CPU write is lost on the real chip, and whether MAME models it.
- `Sn76489` checked against MAME's `sn76489a` noise register (a variant if they differ), and its READY wait, which
  both machines need.

**Built 2026-12-15.** [`Tms9918`](../../src/Retrocore.Machines.Chips/Tms9918.cs) (with `Tms9918Model`) has the ports,
registers, the four modes and MAME's undocumented mixes (Text and Multicolor with M3's tables, and the bars of M1 with
M2, with or without M3), sprites as MAME draws them (the fifth sprite's flag and number, coincidence on transparent
sprites, the early clock), and the frame flag and INT at MAME's point, as the beam reaches the picture's first dot on
the picture's line 193. It counts the master clock (three to each Z80 clock on the ColecoVision) and draws a line at a
time, as MAME does, into a frame of MAME's visible area (the picture and 12 dots of border). `Tms9918Tests` checks each
of the four modes, the sprites and the status by program; the MAME comparison of whole frames comes with the
ColecoVision's OS7 screen in phase 2.

- The access windows are not modeled: MAME doesn't lose too-fast accesses either, so a game that writes too fast
  runs as it does in MAME. Revisit if a game needs it.
- `Sn76489` serves the SN76489A unchanged: MAME's A has the same noise sequence two shifts later after each restart
  and the opposite output polarity, which a mix from 0 to 1 doesn't show (documented on the class). READY's wait, 32
  chip clocks after a write, is the board's, in phase 2.

### 2. The ColecoVision

- `ColecoBus`: the M1 wait clock MAME adds (checked against the schematics), OS7 at `$0000`, the 1 KB RAM at `$6000`
  (mirrored to `$7FFF`), the cartridge at `$8000`; the I/O ports; the controllers in both modes, with the
  keypad's keys named; the spinner interrupts.
- Cartridges: plain 8-32 KB images first, then the larger bank-switched boards (MegaCart) and the Super Game Module.
- OS7's start-up screen and a few games to their title screens, checked against MAME's traces from reset.
- The machine in the extension, Start Machine and the Desktop, with the controller on the host's keys and gamepad.
- The cartridge slot is ROM-only in the hosts and Drives views: standard, MegaCart and X-in-1 single-file images
  insert, replace and eject live, with **reset to start**; split-file launches are launch-only. A debugger-loaded
  program is identified as an in-memory overlay and must be explicitly discarded before replacement. No image is
  saved back. See [the ColecoVision guide](../ColecoVision.md).

Built 2026-12-15 (first part): `Retrocore.Machines.Coleco` with `ColecoVisionMachine`, `ColecoBus`, `ColecoController`
(`ColecoButton`), `ColecoCartridge` (plain images up to 32 KB) and `ColecoAudio`. The M1 wait is MAME's (the ADAM
Technical Reference Manual's expansion bus describes WAIT stretching opcode fetches; the schematics weren't read). An
output to the sound chip lasts 32 T-states in all, as MAME times READY from its write at the output cycle's start,
through a new `Z80Processor.OutputSamplingWait`; the NMI response gets no M1 wait, as in MAME. At power-on the VDP's
beam is on line 244, the line after MAME's visible area, where MAME's screen starts. `ColecoVisionOracleTests` match
MAME 0.289 instruction for instruction, with T-state counts and registers, through OS7's first half second and
Frogger's first second (60 frame NMIs, some out of HALT), and OS7's and Smurf Rescue's screens ten seconds in dot for
dot (`tools/ColecoOracle.lua`). MAME's screen runs at 5,369,317 Hz, the VDP's clock halved in whole hertz, so its
frames drift against the Z80 by a sixtieth of a master clock each, and after 79 frames it takes an NMI a HALT later.
Built 2026-12-15 (second part): `ColecoDebugTarget` (machine `colecovision`, `video` ntsc or pal, `cartridge` a file
or MAME's split files in order), Start Machine and the extension's display. A program loads as the cartridge, typed
digits, `*` and `#` press the first controller's keypad for about a tenth of a second (`ColecoTyping`), `retro/joystick` holds either
controller's joystick, fire buttons and keys, and game controllers drive both (Start `#`, Back `*`).
The Desktop has it too (arrows, Space, Z and X on the first controller), and projects have a `colecovision` target
(Z80, cartridge at `$8000`, 1 KB). `tools/Test-ColecoDap.mjs` runs it with a synthetic OS7.
Built 2026-12-15 (third part): `ColecoCartridge` takes the bank-switching boards MAME emulates, picked by the image's
size as MAME's slot picks them (`ColecoCartridgeKind`): over 32 KB a MegaCart (16 KB banks, the last fixed at `$8000`,
a read of `$FFC0`-`$FFFF` selecting the bank at `$C000`, from three banks up), 1 or 2 MB an X-in-1 (32 KB games, the last at reset). The
debugger's reads peek without switching. `ColecoSuperGameModule` (launch option `superGameModule`, a choice in Start
Machine and the Desktop) follows MAME's `sgm.cpp`: ports `$50`-`$52` reach an AY-3-8910 at half the Z80's clock, mixed
with the SN76489A channel for channel, and ports `$53` and `$7F` put its 24 KB over `$2000`-`$7FFF` and its 8 KB over
OS7. `ColecoVisionOracleTests.XIn1ScreenMatchesMame` checks the `coleco` list's 31-in-1 menu against MAME dot for
dot. That list has no MegaCart or SGM game (MAME's `coleco_homebrew` list has them, not fetched yet), so synthetic
images test those.
Built 2026-12-15 (fourth part): the spinners, timed as MAME's `coleco.cpp` times them (`ColecoController.Spinner`, a
speed in MAME's dial units sampled every 20 ms; a pulse every `500 / |speed|` whole ms sets bit 7 for 500 µs, shows
the direction in bits 4 and 5 and holds INT for 11 µs), and the Super Action Controller's blue and purple buttons
(keypad codes 4 and 8). `retro/joystick` takes `spinner`, `blue` and `purple`; a game controller's right stick turns
its port's spinner and its shoulder buttons are blue and purple; `rollerController` makes the first game
controller's right stick the Roller Controller's ball (X port 1, Y port 2). MAME's INT response, like its NMI
response, gets no M1 wait. No oracle: MAME needs its controller-select configuration and dial input from Lua. Next:
phase 3, the 6801.
Built 2026-12-15 (phase 3, first part): the MC6801's processor. `M6800Isa.txt` has an `M6801` set (the MC6800's
instructions and the added ones, with Table F-1's counts, which match MAME's `cycles_6803`; the tests run every
opcode for its count and trace a sample of Table F-1's groups), and `M6800Processor` takes `M6800Model.Mc6801`,
whose instructions run cycle by cycle as Appendix F's Table F-1 lists them, reads of `$FFFF` on internal cycles
included. Table F-1 lists TST's last cycle as a write and footnotes the indexed row without printing the footnote;
TST changes nothing, so the model leaves that cycle idle. `.cpu M6801` assembles, disassembles and highlights it.
The static analysis treats it as the MC6800 but has no evaluator for it yet: the `$FFFF` reads would use up the
values the evaluator feeds an instruction's reads. No MAME oracle yet: MAME's `m6801` has no bus timing within an
instruction, so its traces check instruction order and counts, which the next part does with the keyboard's firmware.
`LSLD`, Motorola's other name for `ASLD`, is not accepted yet: the description's aliases apply to every set, and the
MC6800 has no `ASLD`. Next: the on-chip ports, timer, serial interface, RAM and modes.
Built 2026-12-15 (phase 3, second part): `M6801Microcomputer` (MC6801, or MC6803 without the ROM), the processor with
its on-chip parts per the Reference Manual: the modes latched from port 2 at reset and their memory maps, ports 1-4
with their direction registers (`IM6801Pins`), port 3's IS3 and OS3 handshake in the single-chip modes, the timer's
counter, output compare and input capture with their flags and interrupts, the serial interface with its internal
and external clocks, wake-up and flags, the 128 bytes of RAM with RAME, and the 2K ROM. Not modeled: the bi-phase
format, the expanded modes' bus strobes, mode 0's external reset vector and standby. The keyboard 6801's ROM matches
MAME's trace instruction for instruction through its start-up, to its first read of the counter (MAME counts the
timer from the first instruction, the manual from reset), and then takes its output compare interrupt as often as
MAME's until the master resets it, a quarter of a second in. Next: phase 4, ADAMnet and the Adam's board.
Built 2026-12-16 (phase 4, second part): `AdamMachine` and `AdamBus`: the MIOC's maps, the ADAMnet port, game and
computer reset, the network's wired-AND line (`AdamNet`), the master 6801 with its DMA into the Z80's RAM
(`AdamMasterPins`: ports 1 and 4 the address, port 3 the data, OS3 with _DMA low the access, a read strobing IS3) and
the keyboard's 6801 with its matrix (`AdamKeyboard`). The 6801s run at E = 1 MHz, stepped as the Z80's T-states add up
to a microsecond; while _DMA is low the Z80 gives up its bus (`BusRequests`, off for MAME's runs). From power-on, with
only the keyboard on the network, the Z80 runs as MAME's does for 0.4 s, instruction by instruction, and SmartWriter's
screen at 10 s is MAME's dot for dot (`AdamOracleTests`). The two part ways at about 0.42 s, in EOS's poll of a device's
status: MAME's master samples each serial bit once, from a timer running since power-on, so its bytes land some E
cycles earlier. Next: the keys' names and typing into SmartWriter.
Built 2026-12-16 (phase 4, third part): `AdamKey`, the keys by their places in the matrix with MAME's names, and
`AdamTyping`, which types characters as MAME's natural keyboard does: SHIFT a step before its key, steps of three
frames (RETURN's twelve). The keyboard's firmware takes one change at a time (row 12 down, then about 10 ms to
settle). A line with capitals, digits and symbols typed into SmartWriter shows as MAME's, dot for dot
(`AdamOracleTests`). Next: the Adam in the catalog, the desktop and the debugger, then the Data Pack (phase 5).
Built 2026-12-16 (phase 4, last part): the Adam in Start Machine, the display panel, the Desktop, projects and the
debugger (`AdamDebugTarget`, machine `adam`), from MAME's `adam` and `adam_kb` sets in `romDirectory`,
`RETROCORE_COLECO_ROMS` or the cache's `coleco-roms/extract`. It starts SmartWriter, or a cartridge as the cartridge
reset switch does; a program loads into RAM wherever the memory map has it ($8000-$FFFF as SmartWriter maps it).
Typed characters go to the keyboard, and the keys that type nothing are 128 plus their place in the matrix, on the
PC keys MAME gives them (F1-F6 the smart keys, F7 WILD CARD, F8 UNDO, F9 HOME, Insert MOVE/COPY, Home STORE/GET, Page
Up CLEAR, Delete INSERT, End PRINT, Page Down DELETE, Caps Lock LOCK); game controllers hold the hand controllers.
Next: the Data Pack (phase 5).
Built 2026-12-16 (phase 5): the Digital Data Pack. `AdamDataPack` lays a `.ddp` image's blocks on two tracks of flux
changes as MAME's `adam_cas.cpp` does (bi-phase mark, 70 µs cells, a 1's extra change at 31 µs) and decodes them back
into the image; `AdamDataPackController` runs the drive's 6801 firmware (MAME's `adam_ddp`, mode 6, 1K of RAM at
$400) on ADAMnet as device 8, with two `AdamDataPackDrive`s that move only with STOP and BRAKE low and one GO line,
and record what the firmware writes while writing forward (MAME's drive never records). SmartBASIC loads from tape
and its screen at 130 s is MAME's, dot for dot (`AdamOracleTests`); a program SmartBASIC saves goes through the image
onto a new pack and loads and runs from it (`AdamDataPackSaveTests`). The drive is there when `adam_ddp` is.
Built 2026-12-16 (phase 5, second part): packs in the app. The two drives are devices (`dataPack1`, `dataPack2`) that
take `.ddp` images: insert, eject, lock (the drive records nothing on a locked pack), save and save as through
`AdamDataPackCodec`, the changed blocks named, Undo and the recovery journal. The launch options `dataPack1` and
`dataPack2` start the Adam with packs in, and Start Machine and the Desktop offer a Data Pack as the Adam's tape.
Built 2026-12-16 (phase 6, first part): the first disk drive. `AdamDiskController` runs the drive's 4K EPROM on a 6801
in mode 2 with 1K of RAM and a WD2793 at 1 MHz whose INTRQ is the 6801's NMI, on ADAMnet as device 4; it is there
when `adam_fdc` is. `AdamDiskFormat` reads and writes 160K and 320K `.dsk` images (the drive, MAME's 160K one, reads side 0
only). The sectors pass the head where the Adam's format puts them (the first ID field 115
bytes after the index, one every 674 bytes): with the WD controller's even spacing, CP/M's loader read a block's
status reply just as the master polled again, the two collided on the line and the loader said "Bad System". CP/M 2.2
boots to `A0>` and its screen at 30 s is MAME's, dot for dot (`AdamOracleTests`).
Built 2026-12-16 (phase 6, second part): disks in the app. The drive is a device (`disk0`) that takes `.dsk`, IMD and
DMK images: insert, eject, write protect, save and save as (a `.dsk` on the Adam's drive is an Adam image), Undo and
the recovery journal. The launch option `disks` (one image) starts the Adam with a disk in, and Start Machine and the
Desktop offer a disk image.
Built 2026-12-16 (phase 6, third part): the second disk drive. As in MAME's Adam, both drives are there with
`adam_fdc`: the second (`disk1`) is the same controller with switch SW3 set to DS2, ADAMnet device 5, on the line's
bit 32. `disks` takes up to two images, and EOS boots CP/M from either drive with the other empty.
Built 2026-12-16 (phase 6, fourth part): the printer. `AdamPrinter` runs the printer's 6801 mask ROM on ADAMnet as
device 2 (line bit 8), there when `adam_prn` is, as MAME wires it. MAME leaves the mechanism out (each motor step
toggles its switch, and the platen never reaches its detent, so the firmware stops two seconds after power-on), so
`AdamPrinterMechanism` is worked out from the firmware: the wheel's 96 petals in the firmware's order, its home
switch at place 5, the carriage two steps a column with the left margin switch at column 1, the platen a half line
from detent to detent (a line feed is two), and the hammer typing the petal at the carriage. The firmware's self-test
types its line, and SmartWriter's PRINT types the document; the hosts take the page as text through `printer`'s
Record. CP/M 2.2 v1.50's list device is I/O port `$40`, not the printer.
Built 2026-12-16 (phase 6, fifth part; phase 6 done): the 64 KB memory expander, as MAME's `bus/adam/ram.cpp`: in
`AdamBus`, there by default as in MAME's Adam (launch option `memoryExpander`, a choice in Start Machine and the Desktop), the
memory map register's expansion RAM settings reach its RAM at the same address (the lower 32K its lower half, the
upper its upper half; in game mode the upper setting is still the cartridge's), and the master's DMA reaches only
the board's RAM, as MAME wires it. The oracle runs keep MAME's expander. Next: phase 7, the ROM sources.

### 3. The 6801

- The instruction set and core in `Retrocore.Cpu.M6800`, its debug view, assembler and disassembler.
- The on-chip peripheral: ports 1-4 with their data direction registers, the 16-bit timer with its output compare and
  input capture, the serial interface (the rate and mode control, transmit and receive with their flags and interrupt),
  the RAM control register, the operating modes read from port 2 at reset, and SC1 and SC2: the IS3 and OS3
  handshake in single-chip mode (the master's DMA strobe and acknowledge, in mode 7 as the keyboard and printer are)
  and the address strobe and read/write lines in the expanded modes.
- Checked per instruction against MAME's `m6801` and against the data sheet's cycle table. No SingleStepTests exist for
  the 6801; if the 6800's tests are fetched, the common instructions are checked against them as well.

### 4. ADAMnet and the Adam's board

- `AdamBus`: the MIOC's maps, the ADAMnet port with EOS's enable and the network reset, game and computer reset.
- The line and the master 6801 with its DMA into the Z80's RAM, interleaved with the Z80 closely enough for the
  firmware's bit timing (MAME runs the master with a perfect quantum).
- The keyboard's 6801 and matrix, with the keys named by the Technical Reference Manual's codes.
- SmartWriter's screen and typing, checked against MAME from reset to the first keystroke.

### 5. The Digital Data Pack

- The drive's 6801, the transport (motor, direction, speed, the track and the drive selects, cassette present and
  write protect), and the tracks made from and decoded back into `.ddp` blocks.
- Loading SmartBASIC, saving a file and reading it back; a blank pack formatted by EOS.

### 6. The disk drives and the printer

- The disk drive's 6801 with its EPROM, RAM and WD2793, and `.dsk` images with the interleave; the 320 KB EPROM as an
  option. Booting CP/M 2.2 and a game disk, saving a file.
- The printer's 6801 and mechanism: what SmartWriter prints, as text and as the typed page.
- The 64 KB memory expander.

### 7. ROM sources

- OS7, SmartWriter and EOS as native Z80 source, byte-identical to the dumps, documented as the Kaypro's monitor is,
  so a cartridge's or SmartBASIC's calls step into OS7's and EOS's routines by name, with EOS's calls named for
  breakpoints and descriptions as `SosCalls` names SOS's.
- The 6801 firmware (keyboard, printer, Data Pack, disk, master) after those.

### 8. Later

- SmartBASIC as a BASIC dialect (it is close to Applesoft), and the debugger at its level. Done 2026-12-18 (below).
- The ADAMlink modem, the third-party serial cards and hard disks, the 720 KB and 1.44 MB disk EPROMs. Waiting for
  documents (checked 2026-12-18): the Technical Reference Manual names only the modem's ports ("Optional Modem Data
  I/O", "Optional Modem Control Status", and an "Optional Auto Dialer"), not its chips or registers, and a community
  port map (ADAM Computer Detailed I/O Port Address Map v3.2, adamarchive.org) gives it two different pairs of ports.
  The third-party cards and the larger disk EPROMs have no maker's documents in the plans repository. Each needs a
  schematic or a maker's register description before it can be built from documents; the owner decides whether to
  go further without one.
- The PAL ColecoVision and the TMS9929A's timing. Done 2026-12-18: oracle tests check the PAL machine against MAME's
  `colecop` (they matched with no change), and `Os7.asm` builds the PAL OS7 with `PAL` set to 1.
- The 6801s in the debugger beside the Z80: their threads, registers and memory (below). Done 2026-12-18 (PRs #862,
  #865 and #866).
- The Adam from the SDK's sources (added 2026-12-18 from the SDK review): `roms: sdk`, or no dumps, builds OS7, EOS,
  SmartWriter and the five 6801 firmware ROMs, and the Adam's tests take that build when the dumps are missing. Done.
- The ColecoVision's Expansion Module #3 path: the Adam as an add-on to a ColecoVision rather than the stand-alone
  model. Proposed 2026-12-18: no separate machine. The Technical Reference Manual says the two models are
  "essentially identical in function" once the memory console is connected (chapter 1). Section 2.4 lists the
  differences: the CPU board's parts are the ColecoVision's, the address, data and control lines are buffered between
  the two boards, and there is no composite video output; and the memory options say OS7, the ROM in both, is in
  the ColecoVision. So far as the manual shows, the memory map and I/O a program sees are the same, so the `adam`
  machine stands for both. The wait states stay as open as for the stand-alone Adam (the CPU row above): the manual
  says the system has wait-request hardware for the sound chip (chapter 2, the sound generator) but not how it is
  wired, and Retrocore's Adam runs without waits.

#### SmartBASIC

SmartBASIC 1.0 (Lazer MicroSystems for Coleco, 1983) is on MAME's `smartbas` Data Pack: EOS's directory names one
file, `BASICPGM`, 28 blocks from block 2, which booting the tape loads. It is not a Microsoft BASIC, though its
statements follow Applesoft's, so its dialect is new code, as Atari BASIC's was.

References: Coleco's *ADAM SmartBASIC Manual* (revised edition, 1983), whose OCR text is in the plans repository
(`RetroCore/assets/docs/coleco/smartbasic-manual.txt`): the statements and functions (appendices A and B), the error
messages, and BASIC's memory map (appendix C: the interpreter below LOMEM at 27407, then the symbol table, variables,
arrays and strings, the tokenized program up to HIMEM at 53632, the stack, and EOS's area from 54160, $D390). The ADAM
Technical Reference Manual's chapter 3, section 7, has a similar map, with its own figures (its user program starts at
6A9EH). The rest comes from the program itself: its name tables (statements `{token}{syntax steps}{length}{name}`,
tokens $01-$42; operators and words such as `THEN`, `TO` and `STEP`, $A0-$BA; functions with their handlers) and
memory as SmartBASIC leaves it after a program is typed.

Steps, one PR each:

1. **`SmartBasic.asm`**, the SDK's source of `BASICPGM`, byte-identical to the tape's blocks, named and documented
   in the manner of SmartWriter (named, not converted), with the name tables as macros
   ([SmartBasic.md](../conversions/SmartBasic.md)). `ColecoRomSourceTests` checks its hash, and checks it against the
   tape when the media are present. Done (2026-12-18); the tape's boot block is left for later.
2. **`SmartBasicDialect`** in `Retrocore.Basic`: tokenizing and listing from those tables, the line format, the
   number format and the memory pointers. Tests type a broad program on the Adam (SmartBASIC loaded from the tape)
   and compare the tokenized bytes, LIST's output and the variables with the dialect's. Done (2026-12-18):
   `SmartBasicSyntax` follows TOKENIZE_LINE and its syntax steps, `SmartBasicListing` LIST_STATEMENTS,
   `SmartBasicNumbers` STRING_TO_FLOAT and FLOAT_TO_STRING (checked by running the program's own routines on a Z80),
   and `SmartBasicDialect` reads a program and its symbol table from memory and reads and writes SAVE's files.
   `SmartBasicMachineTests` types a broad program on the Adam (tokens, symbols, refused lines and their carets, LIST,
   SAVE and LOAD); `SmartBasicDialectTests` checks the tables against the SDK's build and holds what the Adam stored.
   Found on the way: SAVE writes the program as text, each line as LIST prints it but without its spaces before the
   statements' words and with `?` for PRINT, and LOAD types it back in after a NEW. A REM's, DATA's or `&`'s text
   keeps every character typed after the word, and LIST puts a space before it, so each SAVE and LOAD adds a space
   to a REM's text. The dialect's text form leaves that space out, so it reads back to the same tokens. Writing a
   program into memory, the dialect's memory image and clearing the variables wait for step 3, which needs
   SmartBASIC's run-time state.
3. **Debugging at BASIC's level**: the BASIC thread (breakpoints on lines, from the source's interpreter loop),
   variables, the extension's language for `.smartbasic.bas` files, and a `basic` launch that loads SmartBASIC from
   its tape and then the program. In three PRs:
   - 3a, the BASIC thread and the launch: `SmartBasicDialect.Write` lays a program into
     memory as typing it would (the line index sorted below HIMEM, each line's tokens above it, new names added to
     the symbol table, then CLEAR's and RESTORE's work), checked against typed lines on the Adam: the pointers, the
     symbol entries (but a one-letter name's unused second byte), the names area, and the index and lines.
     `AdamDebugTarget.Basic.cs` finds the statements at EXECUTE_STATEMENT (DE at the statement's length byte, the
     line from the index entry before HL'), errors at REPORT_TRAPPABLE_ERROR (REPORT_ERROR's codes below $14 are
     the ones ONERR can take, the Break key's among them; a program's CONT reports Can't Continue past it) and at
     REPORT_DOS_ERROR (the file errors, $16 on, which ONERR can take too), GOSUBs from the frames
     IX chains, machine code from CALL, `&` and USR, and the prompt from COMMAND_LOOP. The Adam's Z80 counts as held
     while the master 6801 has its bus. Done (2026-12-18, PR #851).
   - 3b, the variables from the symbol table, arrays and FOR loops. `BasicVariables`
     reads the entries after the built-in functions (JF and JL are reals until a NEW), an integer's value in its
     word, a string's through it (a back pointer, the length, the characters), a real's five bytes where its word
     points (0 until first used), arrays from their headers (subscript count, sizes, elements with the last
     subscript fastest), and FOR loops from the frames IY chains. Writing a real not yet used gives it five bytes as
     VARIABLE_NEW does; a string goes into string space as ALLOCATE_STRING puts it. New variables can't be made
     from the debugger: SmartBASIC adds a name only when a line naming it is typed. SmartBASIC reads `.25` a unit
     low ($FF $FF $FF $7F $7E). Done (2026-12-18, PR #856).
   - 3c, the extension's `retrocore-smartbasic` language. Done (2026-12-18, PR #858): `.smartbasic.bas` files and a
     grammar generated from SmartBASIC's reserved words (whole words only, as CLASSIFY_CHARACTER reads them, with `&`
     keeping the rest of its line as REM does); the language server and the debug host take the language id, a
     session on the Adam gives a plain `.bas` SmartBASIC, and Start Machine's BASIC file on the Adam asks for
     SmartBASIC's Data Pack, which goes in `dataPack1` (a machine file keeps it as its run's `basicTape`).

#### The 6801s in the debugger

The Adam has six 6801s beside the Z80: the ADAMnet master on the main board, and the keyboard's, the printer's,
the Data Pack drive's and each disk drive's. Unlike the SoftCard's Z80, which runs only while it has the bus, they
all run at once, each clocked in E cycles as the machine steps. The SDK assembles their firmware from
`Master.asm`, `Keyboard.asm`, `Printer.asm`, `DataPack.asm` and `Disk.asm`, so their code can be shown and stepped
as source.

What there is to build on: `IDebugTarget.Processors` and `IDebugProcessor` (from the IDebugTarget break-up),
`M6801Microcomputer` (cycle-stepped, with `StepInstruction`), and the 6800 family's debug pieces that the OSI
Model 400's 6800 uses (`IM6800Core`, `M6800Frames`, `M6800CallStack`, `M6800Stepper`). What the session lacks:
it shows one second processor (the SoftCard's, thread 4, frames from 1000) and assumes only the processor with the
bus runs.

Steps, one PR each:

1. **The 6801s as threads, while stopped.** A view per installed 6801 (`IDebugProcessor`: registers, its own
   address space of internal RAM, ports and ROM, the call stack, disassembly), named for its board ("ADAMnet
   master 6801", "Keyboard 6801" and so on), listed in the Adam's `Processors` after the Z80. The session gives every
   processor after the first a thread and a frame range of its own, not only the SoftCard's. The firmware's SDK
   modules map each 6801's ROM to its source, so a stopped 6801 shows its line and its routine's name. The run
   still checks breakpoints only on the Z80. Done (2026-12-18, PR #862).
2. **Stopping on a 6801.** Breakpoints in a 6801's firmware source, and pausing, stepping and stepping over on a
   6801 thread: the machine steps cycle by cycle while any 6801 has a breakpoint, and stops when that 6801 reaches
   an instruction boundary at the address, leaving the Z80 where it is, mid-instruction if need be (as beam breaks
   do). Stepping a 6801 runs the whole machine until that 6801 finishes its instruction. Done (2026-12-18): each
   6801's view counts the boundaries it reaches (`IBesideProcessor`), and the run checks a 6801's breakpoints
   between the Z80's cycles whenever there are breakpoints; each boundary is met once, a loop's every time round,
   and not again where an interrupt taken there returns. Continuing or stepping passes the boundaries it starts at,
   unless a stop in the middle of the Z80's cycles left them unchecked.
   A 6801 step goes through the session's existing step for a processor without the bus, which runs the machine
   until that processor has left its boundary and come back to one. Pausing stops the whole machine, as before.
   PR #865.
3. **Tests and the oracle.** Session tests that stop in each firmware's main loop by source line, and a check that
   a 6801 stop doesn't change what the machine does (a run with and without the stop ends in the same state).
   Done (2026-12-18, PR #866, `Adam6801StopTests`): each 6801 stops at a breakpoint on the first line of its firmware's
   main loop (a disk line stops whichever drive gets there first), and a run from reset until SmartWriter first
   draws a SMART key's label ends with every register of the Z80 and the six 6801s the same whether or not the
   master and the keyboard stopped at the start of their main loops on the way (registers only, not memory). MAME
   is not needed here, as the check compares the machine with itself; the keyboard's 6801 is traced against MAME
   on its own (`M6801OracleTests`), the master, Data Pack and disk 6801s only through the whole machine's boot,
   Data Pack and disk oracle tests, and the printer's not at all.

