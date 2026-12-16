# Backlog: the Xerox Alto

Status: **proposed 2026-12-16.** Nothing is built yet. The proposed decisions below go ahead as written unless Jeremy
changes them; each phase ends in a review. Jeremy has put the Coleco machines ([ColecoAdam.md](ColecoAdam.md))
first and the TI-99/4A ([Ti99.md](Ti99.md)) after them; this plan follows those two and needs nothing from either.

The Xerox Alto (1973; the Alto II from 1976) is the workstation Xerox PARC built to try out personal computing: a
bitmapped portrait display, a mouse, a removable 2.5 MB disk pack and the Ethernet, with Bravo, Smalltalk, Mesa and
Laurel written for it. Its processor is unlike any Retrocore has. There is no microprocessor: a microcoded engine of
TTL parts runs sixteen tasks that share one ALU, switching between them on the microinstruction boundaries the
microcode allows. Task 0, the emulator, runs the instruction set that programs see (the Data General Nova's, with
Alto additions) and, on an Alto II with a second ROM, Mesa's byte codes. The other tasks are the I/O controllers'
other half: the display, the disk, the Ethernet and memory refresh each have only enough hardware to wake their task
and shift bits, and their task's microcode does the rest. Everything the machine does, from booting to drawing the
cursor, is microcode, so the microcode PROMs are its ROMs.

The goal is the Lisa's level of support:

- the Alto II XM with its standard microcode, the display, keyboard, mouse and keyset, two Diablo drives and the
  Ethernet, booting the Alto Executive and running Bravo, Laurel, Smalltalk-76, Mesa programs and the games;
- its microcode built from SDK sources, as every other machine's ROMs are, with dumps used only to check them;
- disk packs that save, and the Alto file system readable and writable from the host;
- the debugger at the microcode's level and the emulator's, the extension, Start Machine and the Desktop;
- ContrAlto as the trace oracle, with MAME's `alto2` as a second opinion.

## The hardware

From the *Alto Hardware Manual* (Xerox PARC, May 1979, which covers the Alto I and Alto II and the standard
microcode versions I:24 and II:3), MAME's Alto II CPU device (`src/devices/cpu/alto2/`) and its Diablo drive
(`src/devices/machine/diablo_hd.cpp`), and ContrAlto 2 (`ContraltoLib`). Phase 0 confirms each row against the
manual and the schematics.

| Part | What it is |
| --- | --- |
| Processor | A microcoded engine of 74181 ALUs and TTL: a 16-bit ALU, a shifter, the T and L registers (L latches the ALU output), 32 R registers, the constant ROM, IR, MAR and MD. A microinstruction takes one cycle of about 170 ns (MAME: 29.4912 MHz over 5, 5.898 MHz). |
| Microinstructions | 32 bits: RSEL (5, the R register), ALUF (4, the ALU function, through a PROM on the Alto II), BS (3, the bus source), F1 and F2 (4 each, special functions), LOADT, LOADL, and NEXT (10, the next address). There is no program counter: each instruction names its successor, and branch functions (F2's `BUS=0`, `SH<0`, `SH=0`, `ALUCY`, the emulator's `IDISP`, the disk's and Ethernet's) OR bits into NEXT. F1 and F2 values from octal 10 up mean different things in each task. |
| Tasks | Sixteen, each with its own microprogram counter; the highest-numbered task asking to run takes the next cycle, but only after the running task's microinstruction has `TASK` in it, so microcode gives up the processor every few instructions. As ContrAlto numbers them: 0 emulator, 1 Orbit (an option, the printer's raster engine), 3 Trident output (an option), 4 disk sector, 7 Ethernet, 8 memory refresh, 9 display word, 10 cursor, 11 display horizontal, 12 display vertical, 13 parity, 14 disk word, 15 Trident input (an option). MAME numbers 0, 4 and 7-14 the same and leaves 1, 3 and 15 unused. A task's hardware sets its wakeup; its microcode clears it with `BLOCK`. At reset each task starts at the microaddress of its number. |
| Control store | The Alto I has 1K words of microcode ROM and 1K of RAM. The Alto II has ROM0 (1K, the standard microcode) and either a 1K RAM, a second 1K ROM (ROM1, usually the Mesa emulator) with the RAM, or 3K of RAM; MAME and ContrAlto call these the 1K ROM, 2K ROM and 3K RAM configurations. Microcode moves between banks with `SWMODE`; the emulator's `JMPRAM`, `RDRAM` and `WRTRAM` instructions load and run RAM microcode, which Smalltalk, the Trident controller and some games use. The RAM configurations also bring S registers, 32 to a bank (ContrAlto keeps eight banks). |
| Constant ROM | 256 16-bit constants, addressed by RSEL and BS together, gated to the bus by F1 = 7, F2 = 7 or BS > 4; with BS > 4 another source is on the bus too, and the bus ANDs them, so those constants serve as masks, chiefly for the mouse and display sources. The microassembler built it: each constant a source used was given a place. |
| Memory | 16-bit words, word-addressed. 64K words on the Alto II; the XM (extended memory) Alto II has up to four 64K banks, chosen per task by bank registers at `177740`-`177757` (octal, as all Alto addresses are; ContrAlto's address, which phase 0 checks against MAME's). `177000`-`177777` is the I/O page, not memory. A reference starts with `MAR<-`; counting that microinstruction as the first cycle, on the Alto II a store's MD is written in the third or fourth and a fetch's read in the fifth or sixth (ContrAlto's model), and a task that asks too soon is held. The display reads two words at once. The Alto II stores each 32-bit double word with 6 Hamming code bits and a parity bit, corrects single-bit errors and wakes the parity task on others. |
| Emulator | Task 0's microcode in ROM0: the Nova's arithmetic, memory reference and jump instructions, with its I/O instructions replaced by the Alto's: `CYCLE`, `JSRII`, `JSRIS`, `CONVERT`, interrupts (`DIR`, `EIR`, `BRI`, `DIRS`), `RCLK`, `SIO`, `BLT`, `BLKS`, `SIT`, `JMPRAM`, `RDRAM`, `WRTRAM`, `VERS`, `DREAD`, `DWRITE`, `DEXCH`, `MUL`, `DIV`, `BITBLT` and the XM's `XMLDA` and `XMSTA`. AC0-AC3 are R3 down to R0 and the PC is R6. Interrupts come from the I/O tasks' microcode setting bits in a word of channels. BCPL compiles to this instruction set. |
| Display | A 606 by 808 bitmap on a portrait CRT, two interlaced fields of 404 lines at 60 Hz, from a 20.16 MHz bit clock. Software lays it out as a chain of display control blocks starting at `420`, each giving a band of scan lines, its bitmap's address and width, an indent, half resolution and black on white or white on black; the vertical task starts each field, the horizontal task each line, and the word task feeds a 16-word FIFO. A 16 by 16 cursor, its bitmap at `431`-`450`, is placed by `426` and `427` and drawn by the cursor task. |
| Disk | Diablo Model 31 drives, two at most, with 14-inch removable cartridges: 203 cylinders, 2 heads, 12 sectors a track, each sector a 2-word header, an 8-word label and 256 words of data with their checksums; about 2.5 MB. The Diablo 44 doubles the cylinders to 406. The controller is a shift register, sector and index timing and a few flip-flops; the sector task and the disk word task's microcode read and write every word, following a chain of disk command blocks at `521`. |
| Trident | The TriCon, an option for servers: up to eight Century T-80 or T-300 drives (815 cylinders, 5 or 19 heads, 9 sectors), its microcode loaded into RAM, run by tasks 3 and 15. |
| Ethernet | The experimental 3 Mb/s Ethernet, with 8-bit host addresses, carrying Pup. The Ethernet task's microcode in ROM0 moves each word. A boot server answers an Alto that boots from the net. |
| Keyboard | Read as four words at `177034`-`177037`, one bit a key held; there is no key interrupt, so software polls. The reset button is on the keyboard's back. |
| Mouse and keyset | Three buttons and the five-key chording keyset read at `177030` (UTILIN). The mouse's motion is counted by the memory refresh task's microcode into `424` and `425`, which also keeps the real-time clock at `430`. |
| Boot | Pressing reset boots: the emulator's microcode reads the disk's boot page, or the page whose address is the keys held down, into memory and starts it; with BS held it boots from the Ethernet instead. |
| Options | UTILOUT at `177016` (the Diablo printer's interface; MAME drives a speaker with it), the Orbit raster engine and Dover laser printer, an audio DAC at `177776`, an organ keyboard, RS-232 and an IMP interface. |

### The ROMs

The Alto's only ROMs are PROMs on its boards: the microcode, the constants and a set of logic PROMs that decode
fields, sequence the display and the Ethernet, and map memory addresses. MAME's `alto2_cpu` device set has all of
them; ContrAlto 2 needs only the microcode, the constants and the emulator's dispatch PROM (`ACSOURCE.NEW`). None
may be committed.

| ROM | Size | What it is |
| --- | --- | --- |
| ROM0 microcode (`55x.3`, `64x.3`, `65x.3`, `63x.3`, `53x.3`, `60x.3`, `61x.3`, `62x.3`) | 1K × 32 bits | Eight 1K × 4 PROMs, together one microinstruction per address, version II:3: the emulator, the display, disk, Ethernet, refresh, cursor and parity tasks and the boot. Some fields are stored inverted. |
| ROM1 microcode (`xm51.u52`-`u75`; an alternative set `xm6*.41`) | 1K × 32 bits | The Mesa emulator for the 2K ROM configuration. MAME's comments name the two sets' Mesa versions inconsistently (5.1 and 4.1), and ContrAlto's ROM1 ("Mesa 5.0") is MAME's `xm51` set with a different `U70`. Phase 0 settles which is which and which one the SDK's source reproduces. |
| Constant PROMs (`madr.a3`-`a6`) | 256 × 16 bits | Four 256 × 4 PROMs, address bits scrambled as MAME's `const_proms` comment gives them. |
| Control PROMs (`2kctl.u3`, `2kctl.u38`, `2kctl.u76`, `3kcram.a37`) | 256 × 4 and 32 × 8 | The emulator's dispatch on IR (u3; MAME's `2kctl.u3` is identical to ContrAlto's unused `ACSOURCE.OLD`, while ContrAlto loads `ACSOURCE.NEW`, which is MAME's Alto I `dp14.bin`; phase 0 settles which an Alto II has), task priority and starting addresses (u38), and the 2K ROM and 3K RAM bank decoding. |
| ALU PROM (`alu.a10`) | 32 × 8 | ALUF to the 74181's function and carry. |
| Memory PROMs (`madr.a32`, `a64`, `a65`, `a90`, `a91`) | 256 × 4 | Address decoding and the mouse's motion signals. |
| Display PROMs (`displ.a38`, `a63`, `a66`) | 256 × 4 and 32 × 8 | The FIFO's control, horizontal and vertical timing. |
| Ethernet PROMs (`enet.a41`, `a42`, `a49`) | 256 × 4 | The Ethernet's state machine. |
| Alto I (`00_23.bin`-`37_23.bin`, `C0_23`-`C3_23`) | 32 × 256 × 4 | The Alto I's microcode and constants, PROMs marked 23 (the manual documents version 24; phase 0 compares them), in MAME's `alto1` skeleton and in ContrAlto. For the later Alto I variant. |

Software is on disk packs, not in ROM. Bitsavers has a collection of Diablo images (`bits/Xerox/Alto/disk_images`),
and ContrAlto 2's repository carries a curated set (`Contralto/Disks`): the Alto OS and Executive, BCPL, Bravo and
BravoX, Laurel, Smalltalk-72's animation and music systems, Smalltalk-76 for the XM, the games and the diagnostics.
Their image format is the sector's words in order, cylinder, head, sector, each sector 267 words: an unused word,
the header, the label and the data (2,601,648 bytes for a Diablo 31 pack).

## The sources and their licenses

Jeremy's rule: nothing ported may need a change to Retrocore's MIT license. Each source was checked file by file on
2026-12-16.

| Source | License | Use |
| --- | --- | --- |
| ContrAlto 2 (`github.com/jdersch/Contralto2`, the maintained one, C#, .NET 8) | BSD-3-Clause (Living Computers: Museum+Labs and Josh Dersch), in each file's header or, for the 8 of 83 C# files without one, the repository's LICENSE | May be ported with a THIRD-PARTY-NOTICES entry and a class remark crediting the holders. The `.mu` files, the ROM files and the disk images inside the repository are Xerox's and are not covered by it. |
| ContrAlto 1 (`github.com/livingcomputermuseum/ContrAlto`, no longer maintained) | AGPL-3.0 | Facts only. Where its code differs from ContrAlto 2's, read ContrAlto 2's. |
| MAME `src/devices/cpu/alto2/*` (the CPU, tasks, memory, display, disk, Ethernet, keyboard, mouse, disassembler) | BSD-3-Clause, every file (Juergen Buchmueller) | May be ported, with a notices entry. |
| MAME `src/devices/machine/diablo_hd.cpp`, `.h` | BSD-3-Clause | May be ported, with a notices entry. |
| MAME `src/mame/xerox/alto2.cpp` (the driver: keyboard map, configuration switches, Ethernet ID, screen) | **GPL-2.0+** | Facts only, not ported. |
| MAME `src/mame/xerox/alto1.cpp` | BSD-3-Clause | A skeleton with the Alto I's ROM list only. |
| LCM+L's IFS server (`github.com/livingcomputermuseum/IFS`), Pup file, boot and gateway services | AGPL-3.0 | Run as a separate program for the Ethernet's tests; not ported. |
| Xerox's sources and documents in the Computer History Museum's Alto archive (`xeroxalto.computerhistory.org`): the microcode sources (`AltoIICode3.mu`, `AltoConsts23.mu`, the Mesa microcode), the OS, BCPL, Bravo | PARC permits the Museum to show them and to give them to individuals and non-profits; press coverage of the 2014 release calls it non-commercial use only. Not an open license | Names and facts only, as with Apple's and Coleco's listings: kept privately for checking, never committed or quoted. The archive's host is blocked from the cloud sessions. |
| The *Alto Hardware Manual*, the *Alto Operating System Reference Manual*, the BCPL and Mesa manuals (Bitsavers, `pdf/xerox/alto`) | Xerox's copyright | Facts and names, as with every machine's manuals. |
| Ken Shirriff's articles on restoring an Alto (2016-2017), and the restorers' measurements | Articles | Facts. |

## Proposed decisions

1. **One machine first, in its own project.** `Retrocore.Machines.Alto`, with the machine id `alto-ii`: the Alto II
   XM with 256K words, the 2K ROM configuration (ROM0, ROM1 with Mesa, 1K RAM), two Diablo 31 drives and the
   Ethernet. ContrAlto 2's shipped configuration file chooses the 2K ROM with one drive and no host network link;
   its code's own default is the 1K ROM. The oracle runs whichever configuration a test needs. The 1K ROM and 3K RAM
   configurations, the Diablo 44 and the Trident are options, though the 1K ROM is the default until ROM1 has its
   source (decision 5); the Alto I is a later variant.
2. **A new processor project for the microcoded engine.** `Retrocore.Cpu.Alto`: the microinstruction format as data
   (`AltoMicrocodeIsa.txt`, the fields and the F1, F2 and BS values per task), the engine (tasks, wakeups, R and S
   registers, the ALU and shifter, the constant ROM, the control store's banks, the memory reference's timing and the
   XM's banks) and its debug view (the running task, each task's microprogram counter, T, L, the R and S registers,
   MAR and MD). The clock is one microinstruction; nothing finer is visible to software. A device is the hardware half
   of its task: it raises and drops the wakeup, and answers its task's F1, F2 and BS values, through an interface
   the engine calls (`IAltoTaskDevice`), so the machine assembles the engine from its devices rather than the engine
   knowing them.
3. **Two levels in the debugger.** The engine is the target's processor, with microcode breakpoints, steps and a
   microcode disassembly. The emulator's instruction set is a second level, as Apple Pascal's p-code and the TI-99's
   GPL are: an ISA description, a disassembler and an assembler for the Alto's Nova instructions, and a debug view
   that reads the emulator's PC and accumulators out of the R registers, with breakpoints and steps at that level.
   Mesa's byte codes are a third level later.
4. **The devices at the hardware level.** The disk controller is the Diablo's bits under the disk tasks' microcode;
   the display is its FIFO and timing under the display tasks'; the Ethernet is its FIFO and state machine under the
   Ethernet task's. Nothing traps an OS call or a disk command block.
5. **The microcode from SDK sources, early.** The microcode is the machine, so the SDK's source of ROM0 is needed before
   the machine runs at all, not in a late phase as with the Adam's and the TI-99's ROMs. Phase 2 builds a
   microassembler, ROM0's source and the sources of the PROMs the engine reads (the constants, the emulator's dispatch,
   task priority, the ALU and the 2K ROM's bank control), and from phase 3 the machine runs only what those build, with
   the logic PROMs below modelled in code; the dumps check them. Until phase 4 gives ROM1 its source, the machine runs
   the 1K ROM configuration (ROM0 and the RAM), and the 2K ROM becomes its default then. The Ethernet PROMs are logic
   the machine models in code, as ContrAlto does, until phase 5 gives them sources, and the display, memory and 3K RAM
   PROMs until phase 6, so no phase needs a dump to run.
   - **The microassembler.** Mu, Xerox's microassembler, has its own notation: a statement is the microinstruction's
     operations (`L<- MD`, `T<- 177400`, `MAR<- L<- DASTART+1`), its functions (`TASK`, `BUS=0`) and its successor
     (`:label`), with `!` predefinitions that place dispatch targets at aligned addresses and `$` symbols for
     registers and constants. Retrocore's assembler takes that notation, with the native dialect's labels, `;;`
     documentation, `.include` and `.if`, as a new instruction set (`.cpu AltoMicrocode`). A notation is not a
     copyrighted text, and every Alto microcoder's book teaches it. The placement constraints (a dispatch's targets at
     consecutive addresses, a branch's two successors at an even and an odd address) are solved by the assembler,
     with directives to fix an address where other microcode depends on it.
   - **The constants.** The constant ROM is built from the constants the sources use, at the addresses the dump
     gives them, with the address scrambling the PROMs need.
   - **The logic PROMs.** Each is a small source of its own: a table of its outputs, or the equations they come from,
     with the signal names of the hardware manual and the schematics, as the Disk II's sequencer PROM is
     (`Sequencer13.asm`).
   - **Names.** The hardware manual's names for the fields, functions, registers and low-memory locations, and the
     microcode's labels (`NOVEM`, `DVT`, `KSEC`, `MRT`) checked against the archive's sources and kept as historical
     names (`;; Also:`) where a clearer name is used. The archive's `.mu` files are never imported, quoted or kept in
     the repository.
6. **Tested from both oracles.** No SingleStepTests suite exists for the Alto. Phase 1 builds one from ContrAlto 2's
   engine (BSD-3, so the generator may live beside the other fetch scripts): a random task, state and microinstruction,
   one cycle, and the resulting state, in the SingleStepTests JSON shape, so the engine is tested the way the Z80 and
   the 68000 are. Traces from reset come from ContrAlto 2 in-process and, where it can run, MAME.
7. **Disk images as media.** The Bitsavers and ContrAlto `.dsk` format (and `.dsk44` for the Diablo 44) first, with
   saving as every Retrocore disk saves, and the Alto file system in `Retrocore.Media`: list, extract and add files,
   so programs built on the host can be put on a pack. Packs are never committed; a blank, formatted pack can be made.
8. **The Ethernet on the host.** The 3 Mb/s Ethernet's frames are carried in UDP broadcasts the way ContrAlto
   carries them, so a Retrocore Alto, ContrAlto and IFS can be on one network; IFS gives net boot, file service and
   time. Raw host Ethernet (ContrAlto's pcap option) is later.
9. **Fixtures outside the repository.** Tests that need Xerox's PROMs read them from `RETROCORE_ALTO_ROMS`, and those
   that need packs from `RETROCORE_ALTO_MEDIA`; both are Inconclusive without them. The SDK's microcode, built by
   the tests, needs neither.

## Shape in the code base

A new processor project, `Retrocore.Cpu.Alto`, with `AltoEngine`, `AltoMicroinstruction`, `AltoControlStore` (ROM
and RAM banks), `AltoConstantRom`, `AltoAlu`, `AltoShifter`, `AltoMemoryReference` and `IAltoTaskDevice`; and a new
machine project, `Retrocore.Machines.Alto`, with `AltoMachine`, `AltoMemory` (banks, XM registers, parity and the I/O
page), `AltoEmulatorTask` (the emulator's F1 and F2 hardware: IR, the dispatches, the bank registers),
`AltoDisplay`, `AltoCursor`, `AltoKeyboard`, `AltoMouse` (with the keyset), `AltoMemoryRefresh`,
`AltoDiskController`, `DiabloDrive`, `AltoEthernet`, and later `TridentController`, `AltoOrbit` and `AltoAudio`.

What it reuses:

- **The assembler's instruction set descriptions and `CpuCatalog`**, for the microcode and the emulator's
  instructions, and its linker for placing microcode in a bank.
- **`Retrocore.Media`'s block devices and saving**, for the packs.
- **The debugger's second level**, as Pascal's p-code thread uses it.
- **The device model, debugger, extension and Desktop**, unchanged in shape: the machine adds a debug target and
  catalog entries.

What is missing:

- the microcoded engine, its ISA description, disassembler and debug view;
- the microassembler for Mu's notation, with its placement solver;
- the emulator's instruction set: ISA description, disassembler, assembler and debug view (octal throughout: the
  Alto's tools print octal, so the debugger shows it);
- the Diablo drive and pack image, the Alto file system;
- a portrait 606 by 808 one-bit display in the Desktop and extension, a three-button mouse (the host's middle button
  or a modifier) and the keyset (five host keys);
- a UDP Ethernet link.

## Evidence

- **ContrAlto 2** as the trace oracle. It runs all known Alto software. A small runner outside the repository loads
  `ContraltoLib`, sets the configuration and packs, and logs each cycle's task, microaddress, T, L, MAR and the
  emulator's PC at each instruction fetch, the way `LisaOracle.lua` logs MAME's 68000. Its scripting (keys, mouse,
  pack changes) drives sessions to Bravo, Smalltalk and the games.
- **MAME's `alto2`** (0.289 is in the cloud cache) as the second opinion, with a Lua script. It reads packs as CHD
  hard disk images, so the fixtures carry each `.dsk` converted. How far it gets is phase 0's question; where it and
  ContrAlto differ, the hardware manual and the schematics settle it.
- **The diagnostics.** Xerox's microcode, memory, display and disk diagnostics (ContrAlto's `diag.dsk`) run on the
  machine and are conformance tests of their own.
- **The *Alto Hardware Manual*** (May 1979) for the microinstruction, the tasks, the memory timing, the devices and
  the emulator's instructions, and the Alto II schematics (Bitsavers, `pdf/xerox/alto/schematics`) for the PROMs'
  signals.
- **The *Alto Operating System Reference Manual*** and the *Alto Subsystems* manual for the boot, the file system and
  the disk command blocks, and *BCPL Reference Manual* and the *Mesa Language Manual* for the later levels.
- **Ken Shirriff's restoration articles** for the timing restorers measured on a working Alto II.

## Phases

### 0. Fixtures and references

In Jeremy's private `plans` repository under `RetroCore/assets`, as the Coleco and Lisa fixtures are, listed in its
`fixtures.md`, each folder with a `README.txt` of sources and SHA-256 hashes.

- **`alto-roms`:** MAME's `alto2_cpu` device set and the `alto1` set, with a `mame` ROM path; ContrAlto 2's ROM files.
- **`alto-media`:** the Bitsavers and ContrAlto packs (the OS and Executive, `diag`, `bcpl`, `nonprog` with Bravo and
  Laurel, `xmsmall` with Smalltalk-76, `games`, `bravox54`, `animation` with Smalltalk-72), each also as a CHD for MAME.
- **`docs/alto`:** the hardware manual, the OS reference manual, the Subsystems manual, the BCPL and Mesa manuals, the
  schematics, and the archive's microcode sources for checking names (from Bitsavers' copies where it has them, since
  the archive's host is blocked here).
- **`tools/contralto-oracle`** in the plans repository: the ContrAlto 2 runner.

Then: whether MAME's `alto2` boots the Executive from a pack (its status is that oracle's limit), which ROM1 set is
which Mesa version, which of ContrAlto's and MAME's memory timings matches the manual, where the XM's bank registers
are (ContrAlto puts them at `177740`, MAME's I/O map at `177040` while its disassembler names `177740`), and how the
boot page is read.

### 1. The engine

- The microinstruction format and the F1, F2 and BS values as data, with each task's own values.
- The engine: task priority and switching at `TASK`, wakeups, `BLOCK`, the R and S registers, the ALU through the ALUF
  PROM's mapping (from ContrAlto 2's model of it in code until phase 2 builds the PROM; the engine's tests bring their
  own constants and microcode, so phase 1 needs no dump), the shifter with its masks and the emulator's magic shifts,
  the constant ROM, NEXT's branch modifiers, the control store's banks with `SWMODE` and RAM reads and writes, and the
  memory reference's timing with the XM's banks.
- The SingleStepTests-format suite generated from ContrAlto 2's engine, and the hardware manual's tables.
- The debug view and the microcode disassembler, reading Xerox's dumps with the PROMs present.

### 2. The microassembler and ROM0's source

- Mu's notation in the assembler: operations, functions, successors, predefinitions, symbols, the placement solver,
  and a source map from each microaddress to its line.
- ROM0 as SDK source (`Roms/AltoIIRom0.mu` and its includes), assembling byte-identically to the eight PROMs with
  the dumps present (and to a committed SHA-256 without), with the constant ROM built beside it, documented as the
  maintained style documents a ROM: each task's microcode, the emulator's instructions, the boot.
- The constant, dispatch (`2kctl.u3`), task priority (`2kctl.u38`), ALU (`alu.a10`) and 2K ROM control (`2kctl.u76`)
  PROMs as sources, byte-identical, so the engine runs without dumps; the dumps check them.
- The emulator's instruction set: ISA description, disassembler and assembler.

### 3. The machine

- Memory with the XM's banks and the I/O page, the emulator task's hardware, memory refresh, the real-time clock and
  the parity task.
- The display: the vertical, horizontal and word tasks' hardware, the FIFO, the display control block chain's
  effects (half resolution, inverse, indent), and the cursor.
- The keyboard, mouse and keyset, and the reset button.
- The Diablo 31 drive (rotation, sector marks, seek times) and the disk controller under the disk tasks; booting the
  Executive from a pack, checked against ContrAlto's trace from reset and its screens.
- The diagnostics pack's tests.
- The machine in the extension, Start Machine and the Desktop, with the emulator-level debug view.

### 4. Disks and software

- Packs that save, a second drive, the Diablo 44, blank packs, and the Alto file system in `Retrocore.Media`.
- Bravo, Laurel, the games, BravoX (Mesa, so ROM1), Smalltalk-76 on the XM, and Smalltalk-72's animation system, each
  to its first screen against ContrAlto's.
- ROM1's Mesa microcode as SDK source, byte-identical, so the 2K ROM configuration runs from the SDK too.

### 5. The Ethernet

- The controller's FIFO and state machine under the Ethernet task, the host ID, and the UDP link.
- Booting from the net with IFS, IFS's file service from the Executive's `FTP`, and two Retrocore Altos playing Maze
  War.
- The Ethernet PROMs' sources.

### 6. The rest of the PROMs and options

- The 3K RAM control, memory and display PROMs as sources, replacing the logic modelled in code, so every PROM the
  machine has is built from the SDK.
- The 3K RAM configuration.
- The Trident controller and T-80 and T-300 packs; the Orbit and Dover, printing to PDF or PNG; the audio DAC (the
  Smalltalk-72 music system that uses it runs on the Alto I, in phase 7).

### 7. Later

- The Alto I, with its own microcode and memory timing, whose sources then follow ROM0's, and Smalltalk-72's
  music system, which needs it.
- Mesa's byte codes as a debug level, and BCPL's frames and Smalltalk's contexts as call stacks.
- Building Alto programs: BCPL and Mesa run on the Alto, so the SDK path is a pack built on the host with the
  program's sources and a command file, the way the Apple III's Pascal tools are run on the emulated machine.
- RS-232, the organ keyboard and raw host Ethernet.
