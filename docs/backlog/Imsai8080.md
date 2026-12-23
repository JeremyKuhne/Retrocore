# Backlog: the IMSAI 8080

Status: **started 2026-12-22.** Phases 0 and 1 are done: the [questions are answered](#phase-0s-answers), and
[`ImsaiMachine`](../../src/Retrocore.Machines.Imsai/ImsaiMachine.cs) runs, though nothing launches it yet. The IMSAI
8080 is the sixth step of [the 8080 machines](I8080Machines.md). The decisions below go ahead as written unless Jeremy
changes them.

The IMSAI 8080 (IMS Associates, 1975) is an S-100 machine like the [Altair 8800](../Altair8800.md): an 8080A at 2 MHz on
the same bus, with a front panel, RAM and whatever boards the owner fitted. What it adds is IMSAI's own boards:
the front panel with its programmable lights, the SIO 2 serial board with its two 8251s, and the FIF floppy system,
whose controller has an 8080 of its own.

The goal is the Altair's level of support: the machine at its own speed, disks that save, BASIC, CP/M and IMDOS, the
debugger, the extension, Start Machine and the Desktop. The front panel becomes a view, which the Altair still lacks and
shares.

## What was tried

On 2026-12-22 IMSAI's software ran on today's 8080 core from a throwaway program with 64 KB of RAM, a stub of the
SIO 2's first channel, and a floppy controller that carried out the FIF's command strings at once, written from IMSAI's
manual [2]. It loaded a disk's first sector at `$0000` and ran it.

| Software [12, 13] | Result |
| --- | --- |
| IMSAI CP/M 1.31 (16K), CP/M 1.3 with Udo Munk's 2014 BIOS (52K) | Each signs on, and `DIR` lists the disk. |
| IMDOS 2.02 and 2.05 (54K) | Each signs on, and `DIR` lists the disk. |
| CP/M 2.2 (54K) | Signs on and runs a program. |
| SCS-1, the Self-Contained System | `DUMP 0 20` works. |
| 8K BASIC 1.4, 4K BASIC | Each runs `PRINT 2+2`, and lists and runs a `FOR` loop, after `NEW`. The manual asks for `NEW` first [9]; without it expressions fail, in 8K BASIC because the pointer to the program's end is not set. |
| z80pack's CP/M 3 | Shows its BIOS's sign-on and stops. It selects memory banks through a port of z80pack's own, not IMSAI hardware, so it is out of this plan. |

So the software needs no more of the CPU than the core has. The controller, the panel and the serial chip are the work.

## The machine

Page numbers are the user manual's [1] unless another document is cited.

### Boards in this plan

| Board | What it is | Ports and addresses |
| --- | --- | --- |
| MPU-A | An 8080A at 2 MHz, from an 18 MHz crystal through an 8224. Pull-ups make a bus nothing drives read `$FF`. Starts at `$0000`. | |
| CP-A front panel | 16 address switches, whose high 8 are also an input port; 8 lights for an output port; examine, deposit, single step and run (pp. 4-23 to 4-28) | `IN $FF`, `OUT $FF` |
| RAM 4A | 4 KB, with write protection under program control | Protection through `$FE` |
| SIO 2 | Two 8251s and a control port in a block of 16 ports (pp. 9-20 to 9-22) | At base 0: channel A data `$02`, status `$03`; channel B `$04`, `$05`; control `$08` |
| FIF | The floppy system: an IFM board with its own 8080A and firmware, a FIB board, up to four 8-inch drives [2] | `$FD` |
| PIC-8 | An 8214 with 8 interrupt levels, and an interval clock from 0.1 ms to 1 s | `$F7` in IMSAI's BOOT |
| LIF | Line printer interface | `$F6` |
| MIO, UCRI | Cassette interfaces; the MIO [7] adds serial and parallel ports | Set by jumpers |
| VIO-C | Memory-mapped video, 80 or 40 columns by 24 or 12 lines, with firmware in ROM [6, 12] | `$F000`-`$F7FF` screen, `$F800`-`$FFFF` firmware |

### The front panel

Its circuit is the Altair's, by MITS's *Altair 8800 Theory of Operation* and the CP-A's schematic, with PROGRAMMED
OUTPUT lights added and no PROTECT switch. `S100FrontPanel` models both, and the IMSAI's bus holds the PROGRAMMED OUTPUT
byte. The HOLD light comes with HOLD, in phase 3.

- **Lights:** 16 address, 8 data, 8 status, INTERRUPTS ENABLED, RUN, WAIT and HOLD, and 8 PROGRAMMED OUTPUT, where a 0
  bit written to `$FF` lights the light.
- **Switches:** RUN/STOP, SINGLE STEP (one machine cycle), EXAMINE/EXAMINE NEXT, DEPOSIT/DEPOSIT NEXT, RESET/EXTERNAL
  CLEAR and POWER.
- **How it examines:** the panel puts instructions on the bus. EXAMINE gives the CPU a `JMP` to the switches, and
  EXAMINE NEXT a `NOP`. So EXAMINE sets the program counter, and RESET, EXAMINE, RUN starts a program.

### The FIF floppy system

The computer sends it a byte through `OUT $FD`, which either acts at once (set a pointer, restore, write protect or
enable drives, clear the interrupt) or starts the command string that one of 16 pointers gives. The string, in the
computer's memory, holds the command and drive, a status byte, the track, the sector and the buffer's address; the
controller reads it, moves the data and writes the status by DMA [2 pp. 1-43 to 1-58].

- **The controller is a computer.** The IFM has a 2 MHz 8080A, 2 KB of EPROM at `$0000`, 512 bytes of RAM at `$0800`,
  the command port at `$1400` and `$1800`, and a 32 KB window at `$8000` onto the computer's memory. The FIB's registers
  are at `$4000`-`$4007`: raw data and clock bytes, drive status, and latches for select, step, head load and write.
  On a data write, address bits 3 and 4 choose the clock pattern, so the firmware writes its marks at `$4017` and
  `$401F`.
- **It times itself by READY.** A read of the data register holds the IFM's CPU until the next byte (32 µs), or until
  the missing-clock mark that starts a field. The firmware writes the gaps, marks and CRCs itself, so formatting works
  as the firmware does it.
- **It holds the computer.** An `OUT $FD` holds the computer's CPU until the IFM takes the byte, and each DMA byte takes
  the bus through HOLD.
- **Disks:** 77 tracks of 26 sectors of 128 bytes, single density, in IBM's 3740 format, so an image of the sectors
  alone is 256,256 bytes. The drives are CalComp 140s at 360 RPM, with a 6 ms step.
- **It boots without a ROM in the computer.** At reset, with drive 0 ready, the firmware writes `JMP 0` at `$0000` and a
  short loader at `$0080` into the computer's memory, then points the jump at the loader. The operator presses RESET,
  EXAMINE at 0, and RUN; the loader reads track 0, sector 1 to `$0000` and jumps to it. A stopped CPU keeps the DMA
  waiting, and each EXAMINE lets some through, so a later manual says to press it two or three times [3 p. DSK-45].
  An error shows in the PROGRAMMED OUTPUT lights.

The manual contradicts itself on write protection at power-up: its programming guide says the drives come up write
enabled, and its firmware description that they come up protected. The Rev. 3 listing settles it for that firmware: it
sets each drive's byte to `$7F` at `$0096`-`$00A1`, which is write enabled, and to be restored before use.

IMDOS also writes ports among `$DE`, `$DF`, `$EE` and `$EF`, which its source on the 2.02 disk [13] names as the
switches of two DIO controllers. The trial ignored those writes, and both versions booted.

### Not in this plan

| Hardware | Why |
| --- | --- |
| MPU-B, PCS-80/15 and /30, VDP-40 and VDP-80 | 8085 machines with a monitor ROM, an 8251 and an 8253, and other disk controllers. Their manual, schematic and ROM are in hand [6, 12], so they are the next step after this plan if wanted. IMSAI sold the FIF for the 8080 machine only [9]. |
| MDIO and DIO | Later disk controllers for 5.25- and 8-inch drives. The MDIO has a WD1771 and a manual in hand [8]; the DIO's manual was not found. They go with the MPU-B machines. |
| Hard disk, and z80pack's banked memory, Dazzler and network devices | Only a sales description of the HD-10 is in hand [9]; the others are not IMSAI's. |

## Proposed decisions

1. **The base machine** is the one most of the software wants: MPU-A, CP-A, 64 KB of RAM, an SIO 2 with a terminal on
   channel A, and a FIF with two drives. `"machine": "imsai"` launches it; the other boards are options.
2. **A machine of its own, with shared S-100 parts.** `Retrocore.Machines.Imsai` has its own bus, as the boards and
   ports differ. What it shares with the Altair, such as the panel's bus cycles and the terminal, moves out of
   `Retrocore.Machines.Altair` rather than being copied. The Sol-20 needs S-100 parts too, so whichever of the two is
   built first makes the move.
3. **The FIF runs its own firmware** on a second 8080, as the Commodore and Atari drives run theirs. That gives its
   timing, error codes, retries, formatting and boot without writing them again, and lets its firmware be debugged.
   A controller that only follows the command strings, as the trial's did, is the fallback if the firmware's missing
   half ([below](#the-firmware)) cannot be restored.
4. **HOLD goes into the 8080 core**, as [I8080.md](I8080.md) leaves it until a machine needs it. The core is a hot path
   that the Altair and Model 100 share, so their speed is measured before and after.
5. **The 8251 is a shared chip** in `Retrocore.Machines.Chips`, written from Intel's data sheet [10], as the PMD 85
   needs it too. The 8214 stays with the PIC-8 until another machine wants it.
6. **The front panel is one view for both machines**, with the Altair's or the IMSAI's lights and switches. The machine
   models the panel's bus cycles, and the view only draws lights and sends switches.
7. **Dumps are user supplied, with SDK sources where the listings allow.** IMSAI published the FIF firmware's listing,
   and SCS-1's and 8K BASIC's.
8. **Designed from documents**, as [AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure) says. The
   oracles are run as programs. z80pack's code is read only after a part is designed and tested, and SIMH's only if
   Jeremy agrees to its license.

## The firmware

The FIF's firmware is two 1 KB EPROMs. A dump of the second (`$0400`-`$07FF`) is in hand; none of the first was found.
The manual lists all of the code [2, after p. 4-15], so the first half can be typed from the listing. A first check
is encouraging: of 453 bytes of the second half that a script could read from the scan's OCR, 412 match the dump, and
the rest look like OCR errors, though they were not checked against the scan.

The source is written from the scan, the second half is proved by the dump, and the first by its own printed addresses
and opcodes, and by running it. A dump of the first EPROM would settle it.

## Phases

Each phase is one or two pull requests, and ends with the machine usable for what it covers.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Questions | **Done:** the [answers](#phase-0s-answers) from the scans | |
| 1. The machine | **Done:** the 8251 and SIO 2, RAM, and the CP-A, in a front panel model (`Retrocore.Machines.S100`) that the Altair uses too. The user manual's Test Program 1, keyed in through the switches, shows the lights it gives for every step, Test Program 2 shows the switches in the output lights as it runs, and SCS-1 and both BASICs run. **Left:** comparing a session with an oracle's, as none has been run yet | |
| 2. Launching it | The `imsai` launch, debug target, extension, Start Machine and Desktop entries, and a guide, `docs/Imsai8080.md` | A native program and SCS-1 launch and step in the extension and the Desktop |
| 3. The floppy system | HOLD in the core; the firmware's source; the IFM and FIB; the drives, with 256,256-byte images and formats that keep a whole track | RESET, EXAMINE, RUN boots CP/M 1.31, IMDOS 2.02 and 2.05 and CP/M 2.2; changed disks save; a disk formatted here reads in an oracle; the second half of the firmware builds to its dump |
| 4. The panel's view | The view, for the IMSAI and the Altair | Its lights follow a running program without slowing it, and its switches boot CP/M |
| 5. Debugging with disks | The FIF's 8080 as a second thread, CP/M programs by name, a `cpm` target for the SDK beside the Altair's | A `.COM` file launches under CP/M and steps, and a breakpoint in the firmware stops |
| 6. More boards | PIC-8, RAM 4A protection, the LIF printer, and MIO cassettes | Each passes tests written from its manual, and IMSAI's software uses it: the BIOS its printer, and 9K BASIC the cassette (`CSAVE`, `CLOAD`) and memory protection. 9K BASIC is the 8K source with its `LARGE` switch on [12], which has to be assembled |
| 7. Video | The VIO-C, its firmware, and the keyboard | CP/M runs on the screen, and a screen of text in each of the firmware's modes matches z80pack's |
| 8. Sources | SCS-1, 4K and 8K BASIC, the VIO-C's firmware, and CP/M 1.31's BOOT and BIOS as SDK sources | Each builds to the bytes in hand, and launches and tests fall back to the build |

Phases 4 to 7 need phases 2 and 3, as their last checks run under CP/M, and can go in any order after them. Phase 8's
sources can each start once the part that runs them works; the VIO-C's firmware waits for phase 7.

## Oracles

| Program | License | Use |
| --- | --- | --- |
| z80pack's `imsaisim` | MIT | The machine with its panel, SIO 2, FIF and VIO-C. It comes without the FIF's firmware, so it must carry out the command strings itself, and checks results, not timing. |
| SIMH's `altairz80` | X11-style, with a clause against advertising its author's name; not one AGENTS.md lists | A FIF as well (`s100_fif.c`), for a second opinion |
| MAME | `skeleton/imsai.cpp` is BSD-3-Clause | None for this machine: the driver is a skeleton of an MPU-B system. Its `i8251.cpp` and `i8214.cpp` are BSD-3-Clause too. |

Of either simulator's C code, only the license and opening declarations of SIMH's `s100_fif.c` have been read. Nothing
found runs the FIF's firmware, so phase 3's timing rests on the manual, the listing and the drives' specifications.

## Phase 0's answers

### The FIB's registers

From the FIB Rev. 3 schematic (5/76) [2, the last sheet of the FIB's section], and each agrees with what the firmware's
listing does with it.

| Bit | `$4004` read: status | `$4005` write: control 1 | `$4006` write: control 2 |
| --- | --- | --- | --- |
| 0 | 1: the drive is write enabled | Select drive 0 | PLO sync |
| 1 | 1: an index pulse has passed since the last clear | Select drive 1 | Write enable |
| 2 | 1: the head is at track 0 | Select drive 2 | Step |
| 3 | 1: sector pulse (hard-sectored disks) | Select drive 3 | Step direction: 1 is out, toward track 0 |
| 4 | Not driven | Head load | Interrupt request to the computer, through a jumper |
| 5 | Not driven | Above track 43 | Address bit 15 of the DMA window |
| 6 | Not driven | Not connected | Not connected |
| 7 | Not driven | Not connected | 1 clears the index bit; not latched |

RESET clears both latches. A selected drive that is not ready interrupts the IFM's 8080, whose acknowledge reads `$FF`,
`RST 7`, and frees its READY line, so a drive opened during a transfer does not hang it.

### HOLD and the DMA

- **The two CPUs' clocks are independent.** The IFM has an 18 MHz crystal of its own, so counts of the computer's states
  vary with their phase. Running both CPUs gives them; there is no constant to look up.
- **After `OUT $FD`** the IFM asks for HOLD at the next trailing edge of the computer's φ2, and keeps it until its
  firmware reads the byte at `$1400` [2 pp. 2-7 to 2-9]. An idle controller reads it on its next pass of the scan loop.
  One that is seeking or moving a sector reads it only when that command is finished, so an `OUT $FD` then holds the
  computer until the end of the command.
- **Each DMA byte** asks for HOLD at a trailing edge of φ2, and waits for HLDA. One φ2 later the strobe goes out, and
  one more later the IFM's READY follows the computer's. The IFM's CPU then finishes its access, and HOLD ends unless a
  command byte is waiting [2 pp. 2-8 and 2-9].
- **The 8080** samples HOLD with READY, on φ2 of T2 or a wait state. It acknowledges at T3 of a read or an input, and in
  the state after T3 otherwise, and finishes T4 and T5 meanwhile. After HOLD it resumes with the next machine cycle [11
  p. 2-13]. A halted 8080 acknowledges too.
- **A stopped computer** has READY low, so it acknowledges nothing, and each machine cycle the panel lets through frees
  at most one DMA byte. EXAMINE lets three through. The boot first writes `JMP 0`, three bytes, and whether one EXAMINE
  is enough depends on how soon each is ready; phase 3 measures it. After RUN the computer loops on that jump while the
  loader is written behind it, until the firmware changes the jump's low byte [2, listing `$0015`-`$0033`].

### The front panel's controls

From the CP-A's schematic [5] and user guide [1 pp. 4-23 to 4-28]:

- STOP takes effect at the next instruction fetch.
- SINGLE STEP, EXAMINE and DEPOSIT, with their NEXT halves, work only while the machine is stopped. A stopped CPU waits
  with the address and the byte being read on the bus, which is what the lights show.
- SINGLE STEP finishes the machine cycle and stops in the next, of whatever kind. EXAMINE and EXAMINE NEXT put `$C3` and
  the switches, or `$00`, on the bus for the cycles that follow, so they do what they say only from an instruction
  fetch.
- RESET restarts the CPU at 0 and resets the boards; EXTERNAL CLEAR resets only the boards. Power-on and RESET clear the
  output latch, which lights all 8 PROGRAMMED OUTPUT lights.
- The Rev. 4 modification of March 1977 [1, after p. 4-28] clears RUN at power-on, and so at RESET too, which drives the
  same line. The schematic [5] has it. Without it, as the user guide describes, a running machine runs on from 0 after
  RESET, and may power up running. The modified panel is the one to build.
- `IN $FF` reads the switches as they are, so a CPU stopped in that cycle shows them live.

### The other questions

- **The PIC-8's and LIF's ports are jumpers**, any of the 256 ports for either [1, PIC-8 "Board Addressing"; 2 p. 2-23].
  The LIF is an IFM like the FIF's, with a 16.129 MHz crystal in place of 18 MHz and an interface board of its own, and
  the FIF's manual gives `$FD` as the floppy's address and `$F6` as the printer's. CP/M 1.31's BOOT writes the PIC-8
  once, at `$F7`, to accept only interrupt 7, and does not use it [4]. So `$F7` and `$F6` are the defaults.
- **9K BASIC's tapes:** a web search on 2026-12-22 found none. IMSAI sold 8K BASIC on a Tarbell-format cassette, but no
  image of one turned up. Phase 6 makes its own tapes with `CSAVE`, in the format BASIC's source describes [12].
- **The IKB-1** sends ASCII through a parallel port with READY and ACKNOWLEDGE, or serially at 110 to 2400 baud, and
  starts with parallel output, upper case only and auto-repeat [6 pp. V-25 to V-29]. FLAG 1 sets the high bit of the
  character. That is enough to model it as a keyboard that sends ASCII. Its unencoded mode, a map of the key matrix, is
  in the Keyboard Manual, and stays out until that is in hand. ManualsLib lists a 41-page IKB-1 manual of January 1978,
  which may be it and may have the schematic; it was not fetched.

## Documents, software and dumps

In the plans repository's `RetroCore/assets`, each folder with a `README.txt` of sources; `SHA256SUMS` has the digests.
The text beside a scan is OCR, to be checked against it. 1 to 11 are in `docs/imsai`.

1. `imsai-8080-user-manual`: *IMSAI 8080 Microcomputer System User Manual*: the bus, CP-A, MPU-A, RAM 4A, SIO 2, PIC-8
   and cassette boards, and the Self-Contained System's listings.
2. `floppy-disk-system-manual-1977`: *IMSAI Floppy Disk System*: programming, the IFM and FIB boards, the firmware's
   description and listing, and the CalComp 140's OEM manual.
3. `diskette-systems-reference-1978-11`: the FIF, MDIO and DIO compared.
4. `cpm-1.31-alteration-guide-1977`, with BOOT's and the BIOS's listings; `cpm-1.31-users-guide-1977`;
   `cpm-interface-guide-1976`; `shakdown-users-guide-1977`, a disk and memory test.
5. `cp-a-schematic-2014`, `mpu-a-schematic`, `ram-4a-schematic`, `sio2-2-b-manual`.
6. `pcs-80-15-user-manual-1977-10`, for the MPU-B, VIO-C and IKB-1; `mpu-b-schematic-rev-2`.
7. `mio-manual-1977`.
8. `mdio-manual`.
9. `product-descriptions-1979-01` and `8k-basic-1.3-listing-1976`.
10. `intel-8251-data-sheet`.
11. `intel-8080-systems-users-manual-1975-09`: HOLD's and READY's timing (chapter 2), and the 8214's data sheet.
12. `imsai-roms`: the FIF firmware's second EPROM, the VIO-C's and MPU-B's ROMs, SCS-1, and 4K and 8K BASIC. All but the
    first are z80pack's copies, some with small changes that their headers list.
13. `imsai-disks`: the CP/M and IMDOS disks above, from z80pack, with a few files of its own added.

IMSAI's programs, manuals and dumps are copyrighted and never shipped.

Still to find: the first FIF EPROM, the VIO-C, DIO and IMDOS manuals, and the IKB-1's own manual. The sites most likely
to have them (deramp.com, imsai.net) are not reachable from the cloud environment this plan was written in.