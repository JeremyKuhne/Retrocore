# Backlog: the Acorn Archimedes

Status: **proposed, 2026-12-27.** Nothing is built. Jeremy asked for an assessment and a plan. The [proposed
decisions](#proposed-decisions) go ahead as written unless he changes them.

The Archimedes (1987) was the first computer sold with an ARM processor: a 32-bit RISC with a 26-bit address, three
support chips that Acorn designed with it, and an operating system, Arthur and then RISC OS, in ROM. This plan is for
the machines with a 26-bit ARM and those chips: the A305, A310, A400 series, A3000, A540, A5000, A3010, A3020 and
A4000. The Risc PC and later have other chips and are out of scope.

## Assessment

**It is viable, and worth doing.** The hardware is small, regular and unusually well documented, and the machine is
close to what Retrocore already does well. Four things decide the cost:

| Question | Finding | Verdict |
| --- | --- | --- |
| Can it be designed from documents? | Yes. Acorn's data sheets for the MEMC, VIDC and IOC, VLSI's data manual for the processors and all three, seven machine manuals and both editions of the *Programmer's Reference Manual* are in hand [1-11], with data sheets for the clock, keyboard, hard disk and 82C711 chips [12-15]. None was found for the A5000's 82C710, but another machine's manual describes its registers [20], and what is left open matters little (question 7) | Good |
| Is there something to compare with? | Yes. MAME 0.264 starts Arthur 1.20, RISC OS 2.00 and RISC OS 3.11 on its A310 to the desktop (tried 2026-12-27), though it calls its driver preliminary | Good |
| Will it be fast enough? | Yes, by a trial: a quick ARM interpreter ran at least 110 million instructions a second, 13 times what an ARM2 can, and with an ARM3's cache at least 4 times. See [Speed](#speed) | Good, if the board doesn't work on every clock |
| Can its ROMs be SDK sources, as every machine's should be? | The ROMs are 512K, then 2 MB: far more new code than any so far. See [ROM sources](#rom-sources) | The largest cost, larger than the machine |

Two smaller risks:

- **No permissive code to fall back on for the chips.** MAME's MEMC, VIDC and IOC and its machine driver are LGPL, so
  they may never be read, only run. Where the documents leave something open, black-box comparison is the only help.
- **No test suite for the ARM2 was found** of the kind that the 68000 and Z80 have. The core's tests have to come from
  the data manual's tables, and from comparing with MAME a step at a time.

### What there is already

| Part | In Retrocore | What it needs |
| --- | --- | --- |
| Floppy controller (to the A3000 and A540) | The WD1772, for the Atari ST | The board's drive select latch |
| Floppy, serial and printer (A5000, A3010 and later) | The µPD765, 8250 and printer ports of the IBM PCs | An 82C710/82C711 around them |
| Serial port (to the A540) | The 6551, for the Apple IIc | The board's wiring |
| IDE hard disk (A5000, A3020, A4000) | The AT's fixed disk adapter, whose registers IDE kept | An IDE drive's own commands |
| ST506 hard disk (A400 series) | An ST506 drive, for other controllers | The Hitachi HD63463 |
| ADFS disks | 160K, 320K and 640K, with their files | The 800K D and E and the 1.6 MB F formats, and the new map that E, F and RISC OS's later hard disks have |
| BBC BASIC | The BASIC II dialect, editor and debugger | BASIC V's keywords, tokens and storage, on an ARM |
| Mouse, windowed desktop | From the ST and the Macintosh | Three buttons |
| Addresses | The assembler stops at 24 bits | The ARM's 26. The 68030's first step widens them to 32, for every processor |
| Assembler, debugger, extension, Desktop | Shared by every machine | An ARM instruction set, fixed-width and conditional |

New from nothing: the ARM, the MEMC, VIDC and IOC, the keyboard, the PCF8583 clock and settings memory on its two-wire
bus, and the later models' IOEB. Neither an ARM nor an 8051, which is the keyboard's processor, is among Retrocore's
cores.

### Speed

An Archimedes asks for more than an ST: an ARM2's sequential accesses take one 125 ns clock each [1 6.2.3], where a
68000 takes at least four for any. The first version of this plan worked from the ST's and the PC's speeds of the time
and got about 4 times real time for the ARM2, and little to spare for an ARM3. Two things have changed that.

**The ST runs its chips on demand** since 2026-12-28, and went from 50 to 139 MHz at its desktop, 17 times real time on
a Ryzen 7 9700X ([measurements](../CoreOptimization.md#2026-12-28-the-atari-st-on-demand)). Most of its time had gone to
chips that nobody was looking at. [Running devices on demand](../OnDemandDevices.md) has the rules.

**A trial of the processor** (2027-01-02, not part of Retrocore): an ARM interpreter in C# that runs an instruction at a
time and adds up its clocks, on compiled C that sorts, searches, multiplies, copies and scrolls. It got the results that
the same C gets on the host. On a shared 2.1 GHz Xeon in the cloud, under the JIT, over several runs:

| Trial | Million instructions a second | An instruction takes |
| --- | ---: | ---: |
| The pages mapped, each access priced | 120 to 160 | 6 to 8 ns |
| With the screen's DMA charged, writes to the screen noticed, and a deadline for the board | 110 to 140 | 7 to 9 ns |
| With an ARM3's 4K cache as well | 105 to 140 | 7 to 10 ns |

An ARM can't do more than one instruction a clock. So at the lowest of these, 105, an 8 MHz ARM2 runs at 13 times the
most it can do, and a 25 MHz ARM3 (the A5000's, from a 50 MHz oscillator halved [9 1-5]) at 4 times. The trial left out aborts,
protection, the flags in R15, banked registers, interrupts, and all drawing and sound, so the machine will be slower.
The goals are 10 times real time for the A310 and 3 for the A5000.

**What the 68030 and the ST teach here:**

- **The processor runs whole instructions and adds up clocks**, as the 68030's will. The ARM is the easier of the two:
  its instructions don't overlap by amounts that depend on their neighbours, and the manual gives each one's cycles
  one by one [4 section 2].
- **The machine prices memory, not the core.** On the 68030 that lets other machines share it. Here it is the MEMC,
  with its sequential, random and ROM cycles, and the ARM250 is the same core with other prices. The ARM3 adds its cache
  and a second clock.
- **The board has one deadline**, as the ST's has: the next time that anything can interrupt, such as a timer, the
  vertical flyback, the keyboard, the disk controller or the sound. Until then only clocks are counted. A register
  access catches up the chip it is for, and another only if that one drives a line the access can see and has no
  deadline for it.
- **The screen's DMA must not be a deadline.** At 640 pixels in 16 colours the MEMC takes four words every 16 clocks
  while the line is drawn, and every 8 in 256 colours, so each run would be a few instructions long. Its clocks are
  charged as part of an access's price, as in the trial, and the VIDC draws later, in runs.
- **Writes that the picture can show catch the VIDC up first**: its own registers, the MEMC's screen addresses and DMA
  switch, and the part of physical memory that is displayed and not yet drawn.
- **Measure before building on it.** The 68030 has a benchmark in its processor step, and so has phase 1. The ST was
  made exact first and fast later, which took traces of the old code and a second way through the board. Here the
  board starts on demand.

### How much work

By comparison with machines already built: the machine, from core to Desktop (phases 1 to 5), is of the Atari ST's
order, with a new processor in place of the ST's many board chips. Phases 6 and 7 add about as much as the Mega ST,
STE and Mega STE did. The ROM sources are more than all of that together.

## The hardware

From the documents named; [n] is in [the list](#documents-and-dumps). Most of the text in hand is OCR, so phase 0
checks the numbers against the scans.

| Part | What it is |
| --- | --- |
| ARM2 (VL86C010) | 32-bit data, 26-bit address. 16 registers in view, with banked ones for the FIQ, IRQ and supervisor modes. R15 holds the program counter with the flags, interrupt masks and mode in one word. Every instruction is conditional. Three-stage pipeline, so R15 reads 8 ahead. The manual gives every instruction's cycles, one by one [4 section 2] |
| ARM3 (VL86C020) | The same instructions and `SWP`, with a 4K cache for both instructions and data, controlled through coprocessor 15 [4 section 3] |
| ARM250 | A static ARM2 with the MEMC, VIDC and IOC on one chip, at 12 MHz [8] |
| IOEB | Acorn's glue chip in the A5000, the A4 and the ARM250 machines: inside the ARM250 by one page of [8], a chip of its own by one of its parts lists. Video control latch `&3350048`, presence `&3350050` (reads 5), printer interrupt clear `&3350058`, monitor type `&3350070` [9 1-11, 1-12]. It also selects the VIDC's clock and runs the I/O cycles that are timed by the memory clock, not the IOC's |
| MEMC | Address decoding, 128 physical pages of 4K to 32K mapped into 32 MB of logical memory, three protection levels, ROM speeds, and the DMA addresses for the screen, pointer and sound. It has no data bus: writes carry their data in the address [1 5.3.6]. ROM shows at address 0 from reset until the first access above 32 MB [1 5.4] |
| Timing | 24 MHz in on the 8 MHz machines, whose times these are. The A5000's MEMC has 36 MHz, for 12 MHz memory [9 1-5]. An access takes 250 ns, or 125 ns if sequential, with at most three sequential ones in a row; internal cycles 125 ns; ROM cycles 250, 375 or 500 ns, as set [1 6.2.3, 8.5]. DMA takes four words at a time, 625 ns, and waits for the processor's burst to end [1 6.7.4, 6.7.5] |
| VIDC | 1, 2, 4 or 8 bits a pixel at 8, 12, 16 or 24 MHz from a 24 MHz clock (the A5000 also gives it 25.175 or 36 MHz [9 1-12]), 16 palette entries of 4096 colours, a border, and a pointer 32 pixels wide of any height in three colours. Every edge of the picture is programmable. Up to eight sound channels, each with a stereo position, through an exponential converter [2] |
| IOC | Four 16-bit counters at 2 MHz (two timers, the serial and keyboard rates), IRQ and FIQ status, request and mask, six control pins, the keyboard's serial link, and four speeds of peripheral cycle [3] |
| Keyboard and mouse | An 8051-family microcontroller on the serial link. The protocol, with its acknowledges and reset, is written out in full [8 1-13 to 1-17] |
| Clock and settings | A PCF8583, on two of the IOC's control pins [12] |
| Expansion cards ("podules") | Up to four, by the model, each with an identity byte, and often a ROM that the system reads its drivers from [6, 18] |

**The I/O map** of the first machines [6]:

| Address | Speed | Device |
| --- | --- | --- |
| `&3200000` | | The IOC's own registers |
| `&3310000` | Fast | WD1772 |
| `&33A0000` | Synchronous | 6854, Econet (optional) |
| `&33B0000` | Synchronous | 6551 |
| `&32D0000` | Medium | HD63463 (A400 series) |
| `&3350010` | Fast | Printer data |
| `&3350018` | Fast | Latch B: density, floppy controller reset, printer strobe |
| `&3350040` | Fast | Latch A: drive select, side, motor |
| `&3240000` and its other speeds | All four | Expansion cards |

In the A5000, the 82C710 is at `&3010000`. Its floppy's DMA is simulated: accesses from `&3012000` acknowledge a byte
each, and one at `&302A000` ends the transfer [9 1-3, 1-7].

**The models:**

| Group | Models | What differs |
| --- | --- | --- |
| A. First board | A305, A310, A400 series, A3000 | ARM2 at 8 MHz. Memory from 512K (A305) to 4 MB; the A400 series adds the HD63463 [14]; the A3000 is one board with its keyboard |
| B. ARM3 | A540 (group A's chips), A5000 (IOEB, 82C710, IDE, high-density floppy) | The cache and a second clock; more than one MEMC in an A540 with more than 4 MB |
| C. ARM250 | A3010, A3020, A4000 | ARM250, 82C711; IDE except on the A3010, which has joystick ports instead [8, 13] |

## ROM sources

The sizes, by reading each ROM's chain of modules:

| ROM | Size | Modules | |
| --- | --- | --- | --- |
| Arthur 1.20 (1987) | 512K | 23 | Of it 99K is the desktop |
| RISC OS 2.00 (1988) | 512K | 38 | Of it 93K the kernel's `UtilityModule`, 61K BASIC V, 55K the window manager and 52K FileCore |
| RISC OS 3.11 (1992) | 2 MB | 88 | Of it 244K fonts, 203K messages, 182K the C library, and `!Draw`, `!Paint` and `!Edit` |
| The keyboard | 4K | | Needs an 8051 core and assembler |

The largest ROM converted so far is the Macintosh Classic's, 512K, which shares much of the Macintosh SE's 256K and
leaves out its startup disk. RISC OS 2.00 is as large with nothing to share, and RISC OS 3.11 is four times that. But a
ROM here is a chain of separate modules, each with its own name, entry points and command tables, so it divides into
pull requests naturally, and a build can mix source modules with a dump's until it is complete.

RISC OS 5, which descends from RISC OS 3, was released under the Apache 2.0 license in 2018 by its owners. That
license is on [AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure)'s list, so its names, and
where the code is unchanged its text, might be used with its notices. Whether it helps with the 26-bit versions is
[question 1](#questions-for-phase-0). It is not a license for the RISC OS 2 and 3 ROMs, for which none was found.

## Proposed decisions

1. **The A310 first**, with 1 MB as sold and 512K to 4 MB as a setting. It runs every version from Arthur to RISC OS
   3.11, its chips are the A3000's and A400's too, and MAME's starts. Then the A3000 and the A400 series, which differ
   mostly by data.
2. **RISC OS 3.11 is the default, RISC OS 2.00 and Arthur 1.20 are choices**, as TOS versions are on the ST. Most
   software that needs a version needs 3.
3. **A project for the core and one for the machine.** `Retrocore.Cpu.Arm`, with the ARM2, the static ARM2 and the
   ARM3 as variants, and `Retrocore.Machines.Archimedes`. The BBC Micro's `Retrocore.Machines.Acorn` shares no
   emulated chip with it. The MEMC, VIDC and IOC go in the machine's project, since nothing else has them.
4. **The core runs an instruction at a time**, reporting each access as sequential, non-sequential or internal, so the
   MEMC can price it. There is no step inside an instruction in the debugger. Accuracy is to the clock at each access.
   The board runs its chips on demand from the start, with one path for running and for the debugger ([Speed](#speed)).
5. **The ARM2 as it was, faults included.** The *Programmer's Reference Manual* has an appendix on instructions that
   don't do what they should [10 volume 4, appendix B], such as a load relative to the program counter with writeback.
   Tests come from it.
6. **The keyboard by its protocol first.** Its 8051 and ROM come with the ROM sources, if at all.
7. **Disks at the level of files and sectors, and protected disks by the formats there are**, HFE, IPF and flux
   captures, if their readers take these disks.
8. **`.cpu ARM` in the native assembler**, with Acorn's register and condition names, since the manuals use them.
   BASIC V's built-in assembler has nearly the same.
9. **ROM sources start with RISC OS 2.00.** RISC OS 3.11 waits for Jeremy's decision, after 2.00 shows what a module
   costs. Until then an Archimedes runs only on dumps.
10. **Designed from documents**, as AGENTS.md says. Of MAME, the ARM core (`cpu/arm`), the PCF8583 and the expansion
    cards are BSD-3-Clause by their own first lines (2026-12-27), and may be read after a part is designed and tested.
    `acorn_memc`, `acorn_vidc`, `acorn_ioc` and `aa310.cpp` are LGPL-2.1+ and are never read. Nor is ArcEm, which is
    GPL. Arculator's license wasn't checked, so it isn't read either.

## Phases

Each phase ends with something that works, and a review.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Questions | Check the OCR's tables against the scans; answer the [questions](#questions-for-phase-0) | Each has a cited answer or is Jeremy's to decide |
| 1. The ARM2 | After the assembler's 32-bit addresses: the core, its instruction set description, disassembler and assembler; the register banks, exceptions, aborts and coprocessor handshake | Every instruction takes the data manual's cycles [4 tables 5 to 20]; random programs give MAME's registers and memory, or the documents say why not; a benchmark shows at least 80 million instructions a second on the PC used above, with pages mapped and accesses priced |
| 2. The chips | MEMC, VIDC and IOC, each tested alone from its data sheet; clock prices for memory, ROM and I/O; DMA | Each register and timing rule in the data sheets has a test |
| 3. The A310 | The board, keyboard, mouse, PCF8583, sound and the 1772 with 640K and 800K disks | Arthur 1.20, RISC OS 2.00 and 3.11 reach their desktops with MAME's screens; an application runs from a floppy; the machine runs at 10 times real time or more at its desktop on the PC used above, or the design is changed before going on |
| 4. Disks | ADFS D and E with files, new blank disks, and saving | RISC OS and Retrocore read each other's disks, after files are added, changed and deleted |
| 5. Launch and debugger | The debug target, with SWI names, module names and the page map; the extension, Start Machine, Desktop and `docs/Archimedes.md` | F5 starts each version, and stops at a breakpoint in a module |
| 6. The rest of group A, and projects | A305, A3000, A400 series with the HD63463 and hard disks; projects that build a program or module to an 800K disk; the BASIC V dialect and BASIC debugging | A hard disk made by RISC OS's formatter starts the machine; a project runs from F5; a BASIC V program stops at a breakpoint |
| 7. Later models | The ARM250 with the 82C711, high-density floppies and ADFS F, IDE and joysticks, as the A3010, A3020 and A4000; then the ARM3's cache with the A5000 and A540 | Each starts RISC OS 3.11 from its own ROMs, F disks pass phase 4's test, and runs at 3 times real time or more, measured first with the ARM3 core alone |
| 8. ROM sources | RISC OS 2.00 a few modules at a time, the kernel last; the keyboard's 8051 | The ROM builds to its dump's bytes, and a launch without a dump runs it |

Phases 1 to 5 are the least that is worth having. The order of 6, 7 and 8 can change.

**Afterwards, if wanted:** SCSI and other expansion cards, Econet, the floating-point hardware, the R140 with RISC iX
(Acorn's Unix), several MEMCs, and the A4 portable.

## Questions for phase 0

1. Which releases of RISC OS the Apache-licensed sources and their history reach back to, and what of them matches
   RISC OS 2 or 3.11. The downloads at riscosopen.org are of the current sources only. The history is in
   its GitLab, which couldn't be reached for this assessment.
2. When the VIDC takes a register write that comes while it draws. The data sheet gives the FIFOs, their request
   points and the limits, but games that change the palette during a line depend on the exact pixel. Test programs in
   MAME can show it, if MAME is right.
3. What reads from addresses with nothing there give. The MEMC data sheet says that an I/O access nobody answers stops
   the processor until reset [1 5.3.3].
4. The A540's processor clock, and how the ARM3's and the MEMC's clocks are brought together.
5. The sound's filter and output level, from the machines' drawings, such as the A5000's [17].
6. Whether the disk readers for HFE, IPF and flux take 1024-byte sectors, and which protected disks exist for this
   machine.
7. For the A5000: the bits of the 82C710's configuration registers 0, 2, 9, A, C and E. Its own data sheet wasn't found,
   but the SPARCbook 1, a SPARC portable, has the chip, and its manual gives the opening sequence, the registers' names
   and power-up values, and what registers 1, 6, B and D hold [20 pages 103 to 106]. RISC OS 3 opens the chip the same
   way [21]. What is open matters little to a machine that only RISC OS sets up. For register C the manual contradicts
   itself: bit 6 set is to choose the AT kind of IDE [20 page 90], but its table has the bit clear in a machine with AT
   disks. RISC OS leaves it clear too. The 82C711 has much the same floppy, serial and printer parts, so its data sheet
   [13] serves for those, but not for the setup: it has 4 configuration registers at `3F0` and `3F1` where the 82C710
   has 16 at an address the software chooses, and a second serial port in place of the mouse port. MAME's `upc82c710`
   is BSD-3-Clause, to compare with after that.
8. Whether MAME's ARM2 can be stepped and read by a script fast enough for random programs, as the other cores'
   oracles are.

## Documents and dumps

In the plans repository's `RetroCore/assets`, with sources in each `README.txt`. All are from archive.org, but [16] to
[19] from Chris's Acorns, and [9]'s reference manual from www.jeffray.uk, all fetched 2026-12-27 and 28. [21] is our
own, and the 82C721's data sheet is from Jeremy.

1. `docs/archimedes/memc-datasheet-1986`: *MEMC Datasheet*, Acorn 0460,019, issue 1.0, 30 September 1986.
2. `vidc-datasheet-1986`: *VIDC Datasheet*, 0460,020, the same date.
3. `ioc-datasheet-1986`: *IOC Datasheet*, 0460,018, the same date.
4. `arm-family-data-manual-1990`: VLSI Technology, *Acorn RISC Machine (ARM) Family Data Manual*, 1990: the ARM2,
   ARM3, MEMC, VIDC and IOC.
5. `a300-service-manual` and `a400-1-r140-service-manual-1989`, with `a400-1-schematic-sheet`.
6. `a3000-technical-reference-manual`: the clearest description of the first board's I/O.
7. `a500-r200-technical-reference-manual-1990`: the A540 and R260, with the ARM3.
8. `a3010-a3020-a4000-technical-reference-manual-1993`, with the A3010's three drawings: the ARM250, the 82C711 and
   the keyboard's protocol.
9. `a5000-technical-reference-manual-1991`: Acorn 0492,058, issue 1, August 1991: the page numbers cited are its own.
   Also `a5000-service-manual-1991`.
10. `riscos3-programmers-reference-manual-1` to `-4`: RISC OS 3's calls, modules, the disk formats (volume 2) and
    warnings about the ARM (volume 4). Text only.
11. `arthur-programmers-reference-manual-1` and `-2`: the same for Arthur. Text only.
12. `pcf8583-philips-1997`: Philips, *PCF8583 Clock/calendar with 240 x 8-bit RAM*, 15 July 1997.
13. `82c711-chips-1991`: Chips and Technologies, *82C711/712 Universal Peripheral Controller II*, January 1991. Also
    `82c721-chips-1993`: the 82C721, October 1993, pin and software compatible with the 82C711, with clearer text. It
    adds a fifth configuration register for MIDI's data rate, and its data separator is digital.
14. `hd63463-hitachi-data-book-1987`: the HD63463's pages of Hitachi's *8/16-Bit Peripheral LSI Data Book*, U70-A.
15. `mcs-51-intel-users-manual-1982`: Intel, *Microcontroller User's Manual*, May 1982, chapters 6 to 8: the 8051, for
    the keyboard.
16. `a4-technical-reference-manual-1993`: the A4 portable's, with an ARM3 and an 82C711: the same account
    of the IOEB as the A5000's.
17. `a5000-circuit-diagram-1of4` to `-4of4`, with its backplane's: from its technical reference manual.
18. `expansion-card-specification-issue-5-1994`: *Acorn Enhanced Expansion Card Specification*, 0472,200, July 1994.
19. `io-podule-guide-1987`: the I/O Expansion Podule, with a 1 MHz bus, a user port and an analogue converter,
    August 1987.
20. `sparcbook-1-technical-reference-manual-1992`: Tadpole Technology 980 011, issue A, January 1992: chapter 7 is the
    82C710. The page numbers cited are its own. Also `82c710-short-form-catalog-1990`: the chip's two pages of Chips and
    Technologies' catalogue, with features and a block diagram.
21. `82c710-riscos-3-trace.txt`: what RISC OS 3 writes to the 82C710 to set it up, traced in MAME on 2026-12-28.
22. `archimedes-roms`: Arthur 0.30 and 1.20, RISC OS 2.00, 2.01, 3.00, 3.10 and 3.11, the A3010's and R140's chips,
    and the keyboard's 8051. Acorn's copyright, never shipped.

For software to test with, MAME's software lists name 461 floppy titles, and archive.org has TOSEC's set of 2012.
Neither is in the plans repository yet.
