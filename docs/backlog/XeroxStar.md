# Backlog: the Xerox 8010 Star Information System

Status: **proposed 2026-12-18**. Nothing is built yet. The plan is designed from Xerox's documents first, as every
machine is ([AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure)); the
[Alto](../XeroxAltoHardware.md) is its model and its nearest relative, and the proposed decisions below go ahead as
written unless Jeremy changes them. Each phase ends in a review.

The Xerox 8010 Information System (1981), sold with the Star software and later with ViewPoint, is the office
workstation that brought the Alto's ideas to market: a 17-inch landscape bitmap display, a two-button mouse, icons on
a desktop, documents with fonts and graphics, and the 10 Mb/s Ethernet to file, print and mail servers. Its
processor, the Dandelion (also sold as the 1108 for Interlisp-D), is a microcoded machine like the Alto, but built
differently:

- a **Central Processor (CP)** of four AMD 2901 bit slices, running 48-bit microinstructions from a 4K writable
  control store, shared between the Mesa emulator and the high-speed device controllers in a fixed round of clicks;
- an **Input/Output Processor (IOP)**, an Intel 8085 with 16K bytes of RAM and 8K bytes of EPROM, that runs the
  floppy disk, keyboard, mouse, maintenance panel, clock and serial ports, and boots the machine by loading the CP's
  control store.

The CP has no microcode ROM (its PROMs are logic). The IOP's EPROM holds its boot code and a first, small CP microcode;
everything else (the boot microcode, the Mesa emulator and device microcode, the IOP's control program and the Pilot
operating system) comes from the rigid disk, a floppy or the Ethernet. So the ROMs that hold code are the IOP's four
EPROMs (the others are a host address PROM and logic PROMs), and the CP's microcode is software, as the Alto's ROM1-less
RAM microcode would be.

The goal is the Alto's and the Lisa's level of support:

- the 8010 with its standard 8085 EPROMs, the display, keyboard, mouse, maintenance panel, an SA1000-family rigid
  disk, the 8-inch floppy drive and the Ethernet, booting ViewPoint 2.0 and the Star software from their disks and
  floppies, and XDE;
- the IOP's EPROMs built from SDK sources (8085 native assembly, with the CP microcode they carry in the
  Dandelion's microassembler notation), with dumps used only to check them;
- rigid disk images and floppies that save, and the Pilot file system readable from the host later;
- the debugger at three levels (the CP's microcode, the IOP's 8085 and the Mesa byte codes), the extension, Start
  Machine and the Desktop;
- the 1108 (Interlisp-D) as a variant once the 8010 runs, since its hardware is the same.

## How it is designed

The same four rules as the Alto's ([XeroxAltoHardware.md](../XeroxAltoHardware.md#how-it-is-designed)):

1. **The documents come first.** Each part is designed from the *Dandelion Hardware Manual*, the *Dandelion
   Microcode Reference*, the Dandelion memos (booting, display, memory system, clocks), the *Mesa Processor
   Principles of Operation*, AMD's 2900 family data book, Intel's 8085 documents and the Dandelion schematics, all
   copied into the plans repository in phase 0. The design records which section, page or schematic sheet each
   behavior comes from.
2. **Permissive emulators are read only afterwards.** Once a part is designed and its tests are written from the
   documents, Darkstar's BSD-2-Clause code for that part may be read to check it, and Dwarf's BSD-3-Clause code for
   Mesa questions. Where the code teaches something the documents don't cover and the implementation uses it, that
   is credited (a THIRD-PARTY-NOTICES entry and a remark on the class). Confirming what the documents already say is
   fact checking and needs no credit. Nothing is ported or translated.
3. **Copyleft and unlicensed code is never read.** Guam (`yokwe/mesa-emulator`) has no license file, so it is
   treated as copyleft: it may be run as a program, never read.
4. **Oracles are compared by behavior.** Darkstar runs as a program that produces traces, MP codes and screens; Dodo
   runs as the network's servers. When Retrocore and an oracle differ, the documents decide, and the plan records
   what each says.

**Where the documents run out.** The *Dandelion Hardware Manual* (version 2.2, March 1982) leaves its Ethernet, LSEP,
tape and IOP chapters "to be added" (page 92 holds only those headings, pages 93-94 the IOP's bus drawings). For those
parts the design comes from the schematics (the IOP, HSIO and option boards), the 1979 overview memo, the service
manuals, the *Dandelion Booting* slides and the MP code list. Phase 0 records each question those don't answer, and
Jeremy is asked before Darkstar's code is read for it, as AGENTS.md requires.

## The hardware

From the *Dandelion Hardware Manual* (DHM, v2.2, March 1982), the *Dandelion Microcode Reference* (DMR, R. Garner,
December 1980), the *Dandelion - Function and Performance* memo (R. Belleville, August 1979), the *Dandelion
Booting* slides (April 1983) and the *Xerox 8010 Information System Hardware Reference* (610E12460, June 1988).
Phase 0 checks each row against the schematics.

| Part | What it is |
| --- | --- |
| CP | A 16-bit microprogrammed processor on one board (slot 3), about 160 chips, built around four 2901 bit slices [DHM 2.1]. One microinstruction a **cycle** of 137.14 ns (seven of the display's 19.59 ns bit periods) [DHM 1]; three cycles (c1, c2, c3) make a **click** of 411 ns, in which exactly one memory word can move; five clicks make a **round** of about 2 µs [DHM 2.1]. The successor is read while an instruction executes; nothing else is pipelined. |
| Microinstructions | 48 bits [DHM 2.2, DMR fig. 1]: rA, rB (2901 A and B addresses, also the U and RH addresses), aS, aF, aD (2901 source pair, function, destination and shift), ep (even parity), Cin, enSU, mem (MAR<- in c1, MDR<- in c2, <-MD in c3), fS (selects how fY and fZ decode), fX, fY, fZ (function fields; fY is a branch or dispatch, a function, an I/O register to load or a byte constant's high nibble; fZ a function, a nibble, a U address or an I/O register to read) and INIA (the 12-bit next address). Branches and dispatches OR condition bits into the next instruction's INIA, so every instruction is a potential jump. |
| Registers | The 2901's 16 R registers and Q; the RH registers (8 bits, the high address bits); 256 "slow" SU registers on the X bus; 8 link registers for subroutines; a 3-byte instruction buffer with ibPtr; stackP (pushes and pops trap on over- and underflow by a table of stackP values, which limits the Mesa stack to 14 words when its top is kept in an R register [DHM 2.5.5.2]); pc16; Mint; a rotator for 4, 8 and 12-bit rotations; 24 I/O registers on the X and Y buses [DHM 2.3, DMR A-H]. No register belongs to a task. |
| Tasks | Eight [DHM 2.5.6.1]: 0 Emulator, 1 Display (or LSEP or tape), 2 Ethernet, 3 Refresh, 4 Disk, 5 IOP, 6 the IOP's control store address, 7 Kernel. The round's clicks are allocated: 0 and 3 Ethernet, 1 Disk, 2 IOP, 4 Display/LSEP [DMR A]; a device's task runs in its click when it asks, and the Emulator takes every click no device uses. The Kernel preempts everything while it runs: on a control store parity error, an IOP wait, or `EnterKern` [DHM 2.5.6.6]. A 10-click extended round serves the Trident controller [DHM 2.5.6.2]. |
| Control store | 4K × 48 bits of RAM with parity, read and written by the IOP through task 6 while the CP is stopped [DHM 2.1, 2.5.6.7]. The low 128 locations hold the IOP task, refresh, trap catchers and loops, and 32 locations of Kernel microcode are never overlaid [Booting slide 6]. Error traps go to location 0 in c1: control store parity (Kernel), an Emulator double-bit memory error, stack over- and underflow, and an empty instruction buffer; an instruction buffer dispatch that must refill instead sets the next address's top four bits to 4-7, by Mint and ibPtr, keeping its low eight bits [DHM 2.5.5.1]. A Schedule PROM picks each click's task from the wakeups and the click number, and a Switch PROM switches tasks [DHM 2.5.6.4]. |
| Memory | Two boards, the control card (MCC) and storage card (MSC), in 16K-chip and 64K-chip (MCC-X, MSC-X) versions: 64K to 768K words of 16 bits, real addresses to 20 bits [DHM 1]. Single-bit errors are corrected, double-bit errors detected [DHM 3.2]. The display bank is the lowest 64K words, dual-ported, and CP access to it slows while the display runs. Virtual memory is a map in real memory: 16K words for 22-bit virtual addresses (MCC), 64K for 24-bit (MCC-X) [DHM 1, 2.4.2]. A memory operation always starts in c1 of a click [DHM 1]. The 8010 has at least 512 KB, in 256 KB steps [610E12460 ch. 2]. |
| Display | 1024 × 808 active points on a landscape 17-inch monitor, P40 phosphor; a frame (two fields) 38.7 times a second; 51 MHz bit rate; 54 lines of top and bottom border and 32 bits of border at each end of a line, filled from a pattern register; each scan line can be split into up to seven segments from different memory lines, for scrolling windows [DHM 1, 4]. The cursor is microcode: the display task ORs a 16 × 16 cursor into a copy of the words under it each frame. The display task also refreshes memory, keeps a 32-bit counter of scan lines (28.8 µs each, 14 rounds) and can wake the Emulator at a chosen line [DHM 1, 4]. The 1979 memo says 809 lines; the manual's 808 is taken. |
| Rigid disk | One drive on the HSIO board: a Shugart SA1000-interface drive (the manual's SA1004, 8.38 MB formatted, 4.27 MHz) or an SA4000 (SA4008, 23.17 MB, 7.14 MHz) [DHM 1, 5.1]. The 1988 reference lists 10, 29 and 42 MB drives and says the 10 MB one doesn't run ViewPoint 2.0 [610E12460 ch. 2]; which interface and geometry the larger drives have (Darkstar's README offers 10, 40 and 80 MB SA1000-interface drives) is a phase 0 question. The disk task's microcode moves every word; the controller serializes, finds address marks and checks CRC. An SA1000 field is a 7-word zero gap, an address mark (A141'x header, A143'x label or data), 2 header words, 12 label words or 256 data words, and a CRC word [DHM 5.1.5]. The HSIO-L board serves up to four Trident T-80 or T-300 drives instead. |
| Ethernet | 10 Mb/s on the HSIO board: phase encoder and decoder, a 16-word FIFO shared between input and output, CRC, a 9.6 µs and a 51.2 µs counter, two clicks a round (one word per 1.6 µs), and a loopback mode [DHM 1]. The microcode queues packets for the Emulator. The 48-bit host address is in a PROM on the IOP board [DHM 1]. |
| IOP | An 8085 with 16K bytes of RAM and four socketed EPROMs for 8K bytes [DHM 1] (2K-byte chips in U129-U132, by the dump's `firmware.txt` and file sizes). Its devices: the floppy disk (IBM-compatible, single and double density, double-sided, 8-inch, an SA850 [DHM 1] or SA800 [1979 memo]), the Level 4 keyboard and the mouse, a tone generator for the keyboard's speaker, a TTY port (RS-232-C DCE), the maintenance panel (four 7-segment digits, Boot and Alt Boot buttons), the time-of-day clock (32 bits of seconds from the 60 Hz line), the CP's control store and task program counters, the CP-IOP port (polled or DMA, a byte per 4 µs), the Alto umbilical debugging port and the host address PROM; on the option card the LSEP's UART and baud-rate generator and a Z80-SIO with RS-232-C and RS-366 [DHM 1]. Which chips do which is the IOP schematic's (phase 0). |
| Boot | Boot is wired to the 8085's reset; holding Alt Boot while pressing it steps the maintenance panel through alternate boot codes (rigid, floppy, Ethernet, their diagnostic forms, Trident, floppy cleaning) [DHM 1, Booting appendix]. The EPROM holds the PreBoot diagnostics, the IOP boot code, the Phase 0 CP microcode boot file and the IOP's interrupt links. Phase 0 runs the diagnostics, picks the device and loads `Phase0.db` into the control store; Phase 1 runs it to read `Initial.db` (on the rigid disk, cylinder 0, head 1, from sector 0); Phase 2 runs that to read `Mesa.db` (the Mesa and I/O microcode and the IOP's control program, Domino) and the germ (Pilot's boot loader), set up the map and start the Mesa emulator. The Physical Volume Root Page at cylinder 0, head 0, sector 0 points to the boot files [Booting slides 3-7]. A boot file (`*.db`) is a series of typed blocks (control store words, task PCs, U registers, IOP memory, start address, last block) and a checksum [Booting slide 4]. Progress and errors appear as MP codes on the maintenance panel (*Dandelion MP Codes*, March 1985). |
| Options | LSEP (the low-speed electronic printer's video buffer, sharing click 4 and the display bank) [DHM 1], RS-232-C and RS-366, the Trident controller, tape, and the 1109's CP extension (Bitsavers has its schematic, `156P12560_1109_CPE-FP`; phase 7 finds what it does). |

### The ROMs

| ROM | Size | What it is |
| --- | --- | --- |
| IOP EPROMs, level 3.1 (`537P03029` U129, `537P03030` U130, `537P03700` U131, `537P03032` U132) | 4 × 2K bytes | The 8085's boot code, diagnostics, interrupt links and the Phase 0 CP microcode boot file. Bitsavers' `pdf/xerox/8010_dandelion/firmware/8010_Domino_IOProms.zip` lists three levels with MD5s: 2.4 (`537P02563`-`02565`, `02278`), 3.0 (`537P03029`-`03032`; `03031` is not in the zip) and 3.1. Levels 2.4 and 3.1 are dumped whole; 3.1 is the latest and the one Darkstar ships, so it is the SDK's target. A 1109 80 MB set (`1109_80mb_129`-`132`) differs from 3.1 in 4 bytes of U130 and 5 of U131. |
| `85331.8090.bin`, `85581.8090.bin` | 8K bytes each | In the same zip (a Z80-mnemonic listing, `85331.dsm.txt`, is beside the first); for the 8090 server, by the names. Phase 0 identifies them; not needed for the 8010. |
| Ethernet host address PROM | 48 bits | On the IOP board, per machine [DHM 1]. Retrocore makes one per machine (an address in Xerox's block, with a configurable host number), so no dump is needed. |
| CP and memory logic PROMs | various | The CP's Schedule and Switch PROMs [DHM 2.5.6.4] and whatever others the CP, memory and display schematics show (the display memo describes a PROM state machine). Not dumped anywhere known; modelled in code from the schematics first, then written as sources (phase 7), as the Alto's are. |

None is committed. Software is on media: the rigid disk images and floppies below.

### Software and media

Bitsavers `bits/Xerox/8010`, listed 2026-12-18 (the contents of `star_os_5.0`, `xde_4.0`, `XDE_5.0_imd`
and the Languages and Expert zips not listed):

| Archive | What it holds |
| --- | --- |
| `8010_hd_images.zip` | Three rigid disk images of 65,433,601 bytes each: ViewPoint 2.0 (1990), XDE 5.0 and Interlisp-D Harmony. Their format and the drive geometry they assume are pinned in phase 0 from the bytes and the disk chapter, not from code. |
| `star_os_5.2.zip` | The 8010 Workstation (Star) 5.2 floppies as DMK images, and their files extracted: `Mesa.db`, `SAx000Initial.db`, `MoonBoot.db`, `DLion.germ`, `StarDLion.boot`, `SetTimeDLion.boot`, `Prometheus.script`, `FDConversionConfig.autoload`. |
| `Star-4.3.zip`, `star_os_5.0.zip` (+ help and training) | Star 4.3 floppies (IMD): workstation (`WS-1`-`WS-6`), XCU and diagnostics disks; the 5.0 zip, by its name, Star 5.0's. |
| `8010_ViewPoint_2.0.6_2Q89.zip`, `…_Languages_3Q89.zip`, `Xerox_VP_2.0_Expert_4.0.zip` | ViewPoint 2.0.6 installation floppies (IMD, with label photos), diagnostics and install disks included; the other two are, by their names, its languages and Expert add-ons. |
| `xde_4.0.zip`, `xde_5.0.zip`, `XDE_5.0_imd.zip`, `star_os_3.3.zip` | XDE (the Mesa development environment) floppies (`xde_5.0` listed, the others by name); `star_os_3.3.zip` actually holds XDE 3.0. |

`Retrocore.Media` already reads IMD (`ImdFormat`) and DMK (`DmkFormat`), so the floppies open as they are.

## The sources and their licenses

Checked 2026-12-18. Nothing used may need a change to Retrocore's MIT license.

| Source | License | Use |
| --- | --- | --- |
| The Dandelion manuals, memos, schematics and service manuals (Bitsavers `pdf/xerox/8010_dandelion`), the *Mesa Processor Principles of Operation* 4.0 (`pdf/xerox/mesa/princ_ops`), the Star and ViewPoint manuals (`pdf/xerox/star`, `pdf/xerox/viewpoint`) | Xerox's copyright | The design's source: facts and names. Copies in the plans repository. |
| AMD's *Am2900 Family Data Book* (1978, 1979), Intel's 8085 manuals (Bitsavers `components`) | AMD's, Intel's | The 2901's behavior; the 8085 core already exists (`Retrocore.Cpu.I8080`). |
| The EPROM dumps and disk images (Bitsavers) | Xerox's | Checked against and run, never committed. |
| Xerox's CP microcode sources (`*.mc`) and IOP sources (`*.asm`), kept as RCS files in Darkstar's repository (`D/CP/Source`, `D/IOP/Source`) | Xerox's, not BSD | Names only, as the Alto's `.mu` sources: the historical names for the SDK source's labels, and test input that the microassembler must assemble to the boot files on the disks. Never imported or quoted. |
| Darkstar (`github.com/livingcomputermuseum/Darkstar`, C#, v1.1.9) | BSD-2-Clause (Vulcan Inc. and Living Computer Museum + Labs); 60 of 61 C# files carry the header, the repository's LICENSE covers the rest. Its NuGet dependency SharpPcap 4.2 is LGPL and SDL2-CS is zlib (neither is read) | The trace oracle, run as a program. Its code may be read to check a part after that part's design and tests exist, and is credited for what it teaches beyond the documents. Its PROM, microcode, IOP source and disk image files are Xerox's. Its README asks for .NET Framework 4.5.3 or later (or Mono), with SDL2 for the display; running it headless is a phase 0 question. |
| Dwarf (`github.com/devhawala/dwarf`, Java) | BSD-3-Clause (Dr. Hans-Walter Latz) | A Mesa-level emulator of the 6085 and GVWin, not the Dandelion's hardware: a second opinion on PrincOps semantics for the Mesa debug level. Read only after that level's design, credited as Darkstar is. |
| Dodo (`github.com/devhawala/dodo`, Java) | BSD-3-Clause | XNS services (boot, file, print, mail, clearinghouse, time), run as servers for the Ethernet phase. Darkstar connects to its NetHub directly. |
| Guam (`github.com/yokwe/mesa-emulator`) | No license found | Treated as copyleft: never read; may be run. |
| MAME | | Has no Dandelion driver (checked `src/mame/xerox`, 2026-12-18), so no MAME oracle. |

## Proposed decisions

1. **Order.** The 8010 follows the Alto, whose microcoded engine, microassembler and source-from-dump work it repeats
   in a new shape. It needs nothing from the Alto's code, and could start in parallel if Jeremy wants. It needs the
   8085 core (done) and the IMD and DMK codecs (done).
2. **One machine first, in its own project.** `Retrocore.Machines.Dandelion`, named for the processor the 8010 and
   1108 share, with the machine id `xerox-8010`: the 8010 with 768K words (the most the memory boards hold [DHM 1],
   and Darkstar's default, by its README), the level 3.1 EPROMs, an SA1000-interface rigid disk, the SA850 floppy
   drive and the Ethernet. The 1108 (`xerox-1108`) is a variant once the 8010 runs (phase 7).
3. **A new processor project for the CP.** `Retrocore.Cpu.Dandelion`: the microinstruction format as data, the 2901
   slices (from AMD's data book, one 16-bit ALU of four slices with its carry and shift ends), the X and Y buses, the
   rotator, the U, RH, link and instruction buffer registers, stackP, pc16 and Mint, the branch and dispatch
   conditions ORed into INIA, the click and round structure with task scheduling and the Kernel, the traps, and the
   memory interface's c1/c2/c3 timing. Devices are the hardware half of their tasks, through an interface the engine
   calls (`IDandelionEngineHost`): each raises its wakeup and answers its I/O registers, as `IAltoEngineHost` does.
4. **Three levels in the debugger.** The CP's microcode (breakpoints, steps, a MASS-notation disassembly), the IOP's
   8085 as a second processor (as the Apple II's SoftCard Z80 is), and Mesa's byte codes as a level above the CP, from
   *Principles of Operation* 4.0, reading the Mesa state (TOS, L, G, PC and the stack in R and U registers, as the
   standard microcode allocates them [DMR A.1]) once the microcode's register use is documented.
5. **Devices at the hardware level.** The disk controller is the drive's bit stream under the disk task's microcode;
   the display is its controller under the display task's; the Ethernet its FIFO and state machine; the floppy,
   keyboard, mouse and panel are the IOP's devices under the 8085. Nothing traps a Pilot face or a boot file.
6. **The EPROMs from SDK sources.** The IOP's EPROM image is 8085 native assembly (`.cpu I8085` in the native dialect),
   written by disassembling the level 3.1 dump with Retrocore's own disassembler and documenting it from the manuals
   and the schematics, with Xerox's own labels from the IOP sources added afterwards as historical names
   (`;; Also:`). The Phase 0 CP microcode inside it is a MASS-notation source assembled by Retrocore's microassembler
   and placed in the image as its boot file blocks. The image assembles byte-identically to the four dumped chips
   (and to committed SHA-256s without them). From phase 3 on, the machine runs only what the SDK builds.
7. **The microassembler.** The DMR documents MASS, Xerox's Dandelion microassembler: its statement notation (in its
   MASS section and in the examples throughout), its register assignment rules and its timing constraints;
   `Dandelion_uCoding_Apr83` is the course.
   `DandelionMicroassembler` implements it from those, and is checked by assembling Xerox's own microcode sources to
   the `*.db` files on the Star 5.2 floppies, where the source versions match (phase 0 finds which do). Taking the
   notation into the native assembler (`.cpu Dandelion`) is left for the editor work, as the Alto's is.
8. **Tests from the documents, then the oracle.** Each part's tests come from the manuals first (the 2901 function
   table, the field decodes, the stack trap table, the click timing, the boot block format, the SA1000 field format).
   Darkstar run as a program then produces traces from reset, MP code sequences and screens; a single-instruction
   suite in the SingleStepTests shape, as the Alto's ContrAlto runner makes, if Darkstar's CP can be driven that way
   (phase 0).
9. **Media.** Floppies are IMD and DMK as they come. Rigid disks are images in a format phase 0 pins (keeping the
   Bitsavers images readable), with saving as every Retrocore disk saves; a blank disk can be made and formatted by
   the installer on the machine. The Pilot file system on the host (list and extract) is later.
10. **The Ethernet on the host** as the Alto's: frames carried over UDP, plus Dodo's NetHub protocol so a Retrocore
    8010 joins Dodo's services and Darkstar on one network; the encapsulation is pinned by watching Dodo and Darkstar
    run, from Dodo's own documentation where it describes it.
11. **Fixtures outside the repository.** `RETROCORE_STAR_ROMS` (the EPROM dumps), `RETROCORE_STAR_MEDIA` (disk images
    and floppies), `RETROCORE_STAR_MICROCODE` (Xerox's sources, for the assembler's check) and
    `RETROCORE_STAR_ORACLE` (Darkstar's results); tests are Inconclusive without them.

## Shape in the code base

`Retrocore.Cpu.Dandelion`: `DandelionEngine` (control store, tasks and clicks, the 2901 data path, X and Y buses,
registers, traps, memory timing), `Am2901` (the slice, as AMD documents it, ganged four wide),
`DandelionMicroinstruction`, `IDandelionEngineHost`, `DandelionMicrocodeDisassembler`, `DandelionMicroassembler`,
`DandelionMicrocodeIsa.txt` (registers for the debug frame), and later `MesaIsa` (the byte codes from *Principles of
Operation*, with a disassembler).

`Retrocore.Machines.Dandelion`: `DandelionMachine`, `DandelionMemory` (MCC/MSC: display bank, map, ECC, error
logging), `DandelionDisplay`, `DandelionDiskController` with `Sa1000Drive` (and `Sa4000Drive`), `DandelionEthernet`,
`DandelionIop` (the 8085's bus, RAM, EPROM and I/O map) with `IopFloppyController` and `Sa850Drive`,
`IopKeyboard`, `IopMouse`, `MaintenancePanel`, `TimeOfDayClock`, `IopCpPort`, and the EPROM sources in `Roms/`.

What it reuses: `Retrocore.Cpu.I8080` (the 8085, with interrupts, RST 5.5-7.5, SIM and RIM), the native assembler
and its 8085 description, `Retrocore.Media`'s IMD, DMK and block devices, the debugger's multi-processor and
second-level support, the device model, the extension and the Desktop.

What is missing: the 2901 and the CP engine, MASS, the Mesa level, a 1024 × 808 landscape display with a border
pattern in the Desktop and extension, the Level 4 keyboard's extra keys (Again, Delete, Find, Same, Open, Props,
Copy, Move, Help, Undo and the rest) mapped to host keys, the maintenance panel's four digits shown in the Desktop's
status (they are how the machine reports boot progress and errors), and a rigid disk image format.

## Evidence

- **The *Dandelion Hardware Manual*** (v2.2) for the CP, memory, display, clocks and Shugart disk controllers; the
  **DMR** (December 1980, with the February 1980 edition) for the microinstruction fields, functions, timing rules
  and MASS; the **memos** for the display, memory system, clocks and booting; the **MP code list** for what each
  boot stage shows.
- **The schematics** (Bitsavers `pdf/xerox/8010_dandelion/schematic`: CP 156P11442B/156P11673A and 1980-81 drawings,
  IOP 156P11446B and 140S2650X, HSIO 156P11448B, memory MCC/MSC and the X versions, options board, backplane
  signals, maintenance panel) for the IOP's chips and I/O map, the Ethernet and floppy controllers, the logic PROMs
  and the memory timing.
- **The service manuals** (processor, 29 MB disk, display and keyboard, Ethernet; November 1984) for the drives and
  the diagnostics they describe.
- ***Mesa Processor Principles of Operation*** 4.0 (May 1985) for the byte codes, and its *Overview* (1982).
- **The diagnostics.** The PreBoot diagnostics in the EPROM and the diagnostic floppies (Star 4.3 `DIAGS`,
  ViewPoint `130P26300`) run on the machine and are conformance tests of their own; their MP codes say where they
  stop.
- **Darkstar** as the oracle, run as a program: MP codes and screens from reset through each boot phase; traces
  of a part (the CP's task and microaddress, the IOP's PC) once that part's own design and tests exist, since a
  runner that logs them reads its code.
- **Dodo** as the network's services.

## Phases

### 0. Fixtures and references

In the plans repository under `RetroCore/assets`, listed in its `fixtures.md`, each folder with a `README.txt` of
sources and hashes:

- **`docs/star`:** the Dandelion manuals, memos and course, the 1988 hardware reference, the MP code list, the
  schematics, the service manuals, *Principles of Operation* 4.0 and its overview, the Burdock guide, the Star 1
  functional specification and the ViewPoint references, AMD's 2900 data book and Intel's 8085 manuals, each PDF with
  text beside it (most are scans: Tesseract, one thread per process). Xerox's CP and IOP sources from Darkstar's
  repository's `D/CP/Source` and `D/IOP/Source` (in a `microcode/` folder, names only).
- **`star-roms`:** the Domino IOP PROM zip, extracted, with its MD5 list.
- **`star-media`:** the rigid disk images and the floppy sets above.

Then the questions: the rigid disk image's layout; which Xerox microcode source versions match the `*.db` files on the
Star 5.2 floppies (by their dates and names; assembling them waits for phase 2's assembler); the IOP's chips and I/O
addresses from its schematic (DMA, floppy controller, timer, UARTs, keyboard and mouse ports); what the 8090 PROMs are;
whether Darkstar, run unmodified as a program (on .NET Framework under Mono), can be driven and logged from outside (a
runner that loads its classes waits for phase 1, as the Alto's did, since writing one means reading its code); and which
questions the documents leave open (the Ethernet controller's and the IOP's missing chapters), to put to Jeremy before
any code is read for them.

### 1. The CP engine

- The 2901 from AMD's data book: sources, functions, destinations, the Q shifter, carry, and the shift ends the
  microinstruction's Cin and aD give [DMR fig. 1].
- The microinstruction fields and their decodes from DMR figure 1 and DHM 2.2, as data.
- The engine: the X and Y buses, the rotator, U, RH, link and IB registers, stackP and its trap PROM's table, pc16
  and Mint, branches and dispatches, clicks and rounds, task wakeups and switching, the Kernel task, traps, control
  store parity, and the memory interface's cycle rules. Tests from the manuals' tables and examples, bringing their
  own microcode, so no dump is needed.
- The MASS-notation disassembler and the debug view (task, each task's PC, R, RH, Q, U, links, IB, stackP, MAR).
- Then, with the engine designed and tested, a Darkstar runner for the CP alone (in the plans repository's
  `tools/darkstar-oracle`), reading only Darkstar's CP code, and a single-step suite from it. The runner grows to the
  IOP and the devices only as later phases design them.

### 2. MASS and the EPROM's source

- `DandelionMicroassembler` from the DMR's MASS section and the course, with its register assignment and timing
  checks, checked by assembling Xerox's sources to the floppies' boot files.
- The boot file format (`*.db` blocks and checksum) as a reader and writer, so tests can load a boot file the way the
  IOP does.
- The level 3.1 EPROMs as SDK source: 8085 native assembly in `Roms/`, its Phase 0 microcode as MASS source,
  assembling byte-identically; first as a generated form, then documented routine by routine (PreBoot diagnostics,
  boot device selection, boot block processing, interrupt links), with Xerox's labels as historical names.

### 3. The IOP

- The 8085's memory and I/O map from the IOP schematic, its RAM and the SDK EPROMs; the maintenance panel (MP codes
  on the Desktop's status, the Boot and Alt Boot buttons); the time-of-day clock; the keyboard, mouse and tone
  generator; the CP-IOP port, its DMA, and the control store and task PC access through the Kernel.
- The floppy controller and SA850 drive, with IMD and DMK floppies.
- Milestone: the EPROM's PreBoot diagnostics pass and the MP codes match the list and Darkstar through Phase 0,
  booting from the Star 5.2 floppy (which the IOP reads itself [Booting slide 8]).

### 4. The machine

- Memory: the display bank, the map and virtual references, ECC and error logging, refresh.
- The display controller, its border, segments and timing, under the display task; the cursor as the microcode makes
  it.
- The SA1000 rigid disk controller and drive under the disk task, and the rigid disk images.
- Booting through Phase 1 and Phase 2 to the germ and Pilot: ViewPoint 2.0 from its disk image to the desktop, then
  the Star 5.2 install from floppies onto a blank disk and its desktop, XDE 5.0 from its image; checked against
  Darkstar's MP codes and screens.
- The machine in the extension, Start Machine and the Desktop.

### 5. The Mesa level

- The byte codes from *Principles of Operation* 4.0 as an ISA description and disassembler, and a debug view of the
  Mesa state from the standard microcode's registers; breakpoints and steps at that level; Pilot's processes and
  frames as call stacks later.

### 6. The Ethernet

- The HSIO's Ethernet controller from its schematic and the Ethernet service manual, the host address PROM, the UDP
  link and Dodo's NetHub.
- Booting from the net with Dodo's boot service, and ViewPoint's file, print and mail services through Dodo.

### 7. Later

- The 1108 variant with Interlisp-D (Harmony, Koto, Lyric, Medley images), and the 1109's CPE.
- The SA4000 drive, the Trident controller (HSIO-L, the extended round), the LSEP printing to PDF or PNG, the
  RS-232-C and RS-366 options, tape.
- The CP and memory logic PROMs as sources from their schematics.
- The Pilot file system on the host; building Mesa programs with XDE on the emulated machine as the SDK path.
- Smalltalk-80 on the Dandelion (`pdf/xerox/8010_dandelion/smalltalk`, the Dandelion Smalltalk microcode listing),
  if images exist.

## Progress

Nothing is built yet.
