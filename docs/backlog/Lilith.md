# Backlog: the Lilith

Status: **proposed 2026-12-18**. Nothing is built yet. The documents it designs from are fetched and listed in
[phase 0](#0-fixtures-and-references). The proposed decisions below go ahead as written unless Jeremy changes them;
each phase ends in a review. It follows the Xerox Alto ([XeroxAlto.md](XeroxAlto.md)) and shares its shape: a
microcoded engine whose microcode is the machine's ROM, and an instruction set that programs see one level up.

The Lilith (1980) is the workstation Niklaus Wirth's group at ETH Zürich built for Modula-2, after Wirth's year at
Xerox PARC with the Alto. Its processor is microcoded, of AMD 2900 bit-slice parts: four Am2901s make a 16-bit ALU,
three Am2911s sequence 40-bit microinstructions, and the microcode interprets M-code, a byte code designed with the
Modula-2 compiler so that compiled programs are small. M-code has no general registers: a 16-level expression stack
in fast memory takes the operands, and base registers for the module's globals, the procedure's locals and the stack
let most loads and stores fit in one byte. Coroutines and interrupts are one mechanism, the `TRANSFER` instruction.
The machine has a bitmapped display refreshed from main memory over a 64-bit path, a three-button mouse, a removable
10 MB Honeywell Bull cartridge disk and, later, a 3 Mb/s network and a laser printer. Its operating system, Medos-2,
the compiler and every tool are written in Modula-2. Production of the first 30 began at Brigham Young University in
Provo, Utah, in January 1980; the Modula Research Institute in Provo built 60 more from September 1981; more than a
hundred were built in all, over 60 installed at ETH, and at least three companies made Liliths or variants [O 1.4].
The hardware manual [HM] is Modula Computer Systems' of Provo, for its machine with a Winchester disk, a floppy and more
memory. Wikipedia calls the machine the DISER Lilith, a name none of the documents below uses; this plan keeps it
only as the second generation's machine id.

The goal is the Alto's level of support:

- the ETH Lilith (the first generation): 128K words, the 2K microcode, the display, keyboard, mouse, clock and UART,
  and the Honeywell Bull D120 cartridge drive, booting Medos-2 and running the compiler, the editors and the drawing
  programs from the surviving cartridge images;
- the second generation (Modula Computer Systems): the 4K microcode, the IFU boot ROM and the Winchester and floppy
  disks, as a variant;
- its microcode built from SDK sources, as every other machine's ROMs are, with the dumps used only to check them;
- cartridge images that save, and the Medos-2 file system readable and writable from the host;
- the debugger at the microcode's level and at M-code's, the extension, Start Machine and the Desktop;
- the machine designed from the Lilith's manuals, reports and schematics, with other emulators run only as programs
  to compare against.

## How it is designed

As the Alto's: AGENTS.md's [Reference material first](../../AGENTS.md#reference-material-first-and-license-exposure).

1. **The documents come first.** Each part is designed from the *Lilith Hardware Manual* (Modula Computer Systems),
   Ohran's dissertation, Wirth's report, the M-code interpreter definition, the Lilith Handbook, Knudsen's Medos-2
   dissertation, the schematics and wire lists, and the Am2900 data book, all in the plans repository (phase 0). The
   design records which section, page or schematic sheet each behavior comes from.
2. **No emulator's code is read.** Every Lilith emulator found is copyleft or has no license: Jos Dreesen's Emulith
   (C, no license stated, so treated as copyleft), A. F. Borchert's 1983 emulator (GPL) and Guido Hoss's `m2emul`
   M-code interpreter (GPL-3.0). None is opened while designing or implementing. MAME has no Lilith driver.
3. **Emulith runs as an oracle.** It is a register-level emulator that runs the real microcode and cartridge images,
   so it is the reference for behavior: screens, boot, the disk and the timing a user sees. It runs as a separate
   program, unmodified; when it and the documents differ, the documents decide, and the plan records what each says.
4. **The DPU's test programs are conformance tests.** The diagnostic processor's own test listings (`Hardwaretest`,
   `Panel`, `Submon`) say what each board must do and how it was checked; their checks become tests.

## The hardware

From the *Lilith Hardware Manual* [HM], Ohran's dissertation [O], Wirth's *The Personal Computer Lilith* [W] and
Knudsen's *Medos-2* [K], with the M-code interpreter definition [interpreter], the microcode listing [listing] and the
D120 product specification [D120 spec]; section numbers in brackets. Where the sources disagree, the row says so and
phase 0 settles it.

| Part | What it is |
| --- | --- |
| Processor | A microprogrammed engine on two boards [HM 5.1-5.2] [O 4]. The ALU board: four Am2901 slices (16 registers and the Q register), a barrel shifter before the 2901s' inputs, a 16-level expression stack in fast RAM beside them, and condition codes. The MCU board: the microinstruction register, the control store, three Am2911 sequencers with their 4-level return stack, the map ROM, the clock and the interrupt priority logic. The bus is 16 bits, tri-state, one source at a time [HM 5.0.1]. |
| Clock | One microinstruction every 150 ns, or 225 ns when its slow bit is set (the M-code map lookup needs it) [HM 5.1.3, 5.1.5]. The master oscillator runs at 13.333 MHz, twice the fastest rate [O 4.6]. The clock stops while a memory port the instruction names is busy, while an I/O device holds it, and while the DPU halts it [O 4.6]. The most frequent M-codes take about five microinstructions on average [W]; the manual says three or four [HM 2.1] and four or five [HM 5.1.1]. |
| Microinstructions | 40 bits in three formats, chosen by two bits [O 4.2] [HM 5.1.4]: format 1 has 20 bits of ALU control (the 2901's source, function and destination, its A and B registers, the shift and the stack), 4 bits of bus source and 4 of destination, and the next address by increment or the M-code map; format 2 puts 8 bits on the bus as a constant, to the ALU; format 3 has no ALU or bus action and holds a 12-bit jump address and a condition to test, with an optional subroutine call. The bit positions are in figure 5.2 and the MCU schematics; the microcode listing's columns name the fields (K, DST, FCT, RS, C, A, B, SHFT, SP, PC, S, E, BD, BS). |
| Control store | 4096 words addressable; 2048 used, in bipolar PROMs [HM 2.1] [K], and the second-generation dump fills 4K. A writable control store board is an option, selected by the address's bit 11 [HM 6.1.2] [W 9.7], and `ESC 0` jumps to it to try new instructions [interpreter]. |
| M-code dispatch | The map ROM takes the bus's low 8 bits (the next M-code from the IFU) and gives the 12-bit start of its microcode [O 4.5]. Interrupts are taken only at that dispatch: the highest unmasked of 8 request levels (0-7) replaces the map's address with the level + 8, so level 7's microcode vector is 15, since address 0 is the master reset [HM 5.1.8]. The interpreter numbers the same requests as lines 8-15 [interpreter]. |
| M-code | Byte instructions of 1 to 3 bytes; 256 opcodes in octal groups (loads and stores of locals, globals, externals and indirect, by 4-bit or 8-bit offsets; jumps; calls; `TRANSFER`; arithmetic, unsigned, double and floating; `READ` and `WRITE` to I/O channels; the disk's `DSKR`, `DSKW` and `SETRK`; and the bitmap instructions `DDT`, `REPL`, `BBLT` and `DCH`) [interpreter] [O App. 1]. The interpreter written in Modula-2 by Wirth, Jacobi and Winiger (January 1982) is the definition the compiler writers and hardware team agreed on [interpreter]. |
| Registers | The M-code machine's G (globals), L (locals), S (stack top), H (heap limit), F (code frame) and PC, P (the current process descriptor) and M (the interrupt mask) [HM 3.2]. Low memory holds the device mask, P, the saved P, the boot flag, the trap vector at 16B and the interrupt vectors from 20B, two words a line (line 8, the clock; line 9, the disk), with the data frame table at 40B [interpreter]. |
| IFU | The instruction fetch unit has its own memory port, F and PC, and an 8-byte buffer filled by 64-bit reads [HM 5.4]. The byte address is F × 4 + PC, so code lies in the low 256K bytes [HM 5.4.7-5.4.8]. |
| Memory | 16K dynamic RAMs on four boards, read 64 bits at a time (32K addresses) and written 16 at a time (128K words) [HM 2.3, 5.5]. The first machines had 64K words, then all got 128K, and Medos-2 keeps the bitmap, fonts and resident code in the upper bank, which M-code can't address directly [K]. The memory has eight ports, four used in the standard machine [HM 5.0.1]; an arbiter gives them fixed priorities, the display highest, and refresh reads each of 128 rows every 2 ms [HM 2.3]. The CPU data port's address register is 18 bits, loaded in two transfers, the high part cleared after each cycle [HM 5.3.2]. |
| Display | A bitmap refreshed from memory, 64 bits every 5 µs, 70 ns a dot, words painted from bit 15 [HM 5.7.2]. Three displays are documented: the landscape 15-inch at 768 × 592, interlaced 50 fields a second, whose controller Hoppe designed [O 1.4] (592 in [O] and [K], 594 in [HM] and [W]) [HM 5.7.1]; a portrait one at 640 × 832 [K]; and the portrait 17-inch at 704 × 928, 36 frames a second, which Wirth designed the interface for [O 1.4, 2.3]. Which machines had which is phase 0's question. Software passes the address of a 4-word bitmap descriptor (address, words per line, lines, and a word of inversion and offsets) with `PUT(0, ...)`, and the controller reads it each vertical retrace [HM 5.7.3]. |
| Disk | The Honeywell Bull D120 cartridge drive: two surfaces of 392 tracks, formatted by the maker with 50 sectors of 256 bytes a track, about 9.8 MB [K] [D120 spec]; Medos-2's `D140Disk`, which drives the D120 and D140, declares 784 tracks of 48 sectors of 128 words [K App. 1.5], so how many sectors a track an image holds is phase 0's question. The controller has a 128-word sector buffer [O 2.4]; the microcode moves each word with `READ` and `WRITE` on channel 10B, with status and command on 11B, the track on 12B and 13B and the sector on 14B (`DSKR`, `DSKW`, `SETRK`) [interpreter] [HM App. A table 2]. |
| Second-generation disk | A 15 MB Winchester behind a Western Digital WD1001 controller, with a single-sided double-density floppy for backup, the transfers between them over a UART [HM 2.4, 5.8]; the floppy is the FD6502 unit, a 6502 controller, which the first-generation dump has too, as an external floppy (the dumps' notes). |
| Keyboard | An ASCII keyboard with its own firmware (the dumps' `KBD_EPROM`), read on the CDP board as status on channel 1 and data on 2 [HM 5.0.1, App. A table 2]. The first key after a reset chooses the boot file: CTRL-A loads `PC.BootFile.Back`, CTRL-D dumps the machine to disk first, any other key `PC.BootFile` [HM 5.1.9]. |
| Mouse | Three buttons and quadrature motion counted into x and y counters on the CDP board, with a PROM mapping two samples of the signals into count pulses (the dumps' `150-0001-04A`) [W 9.5]. The buttons are read on channel 3, x and y on 6 and 7, and writing 6 resets the counters [HM App. A table 2]. |
| Clock and UART | A line-frequency interrupt (50 Hz, 60 Hz in the USA) on the interpreter's line 8 wakes the task that keeps time and scans the keyboard [O 2.7]; channel 3's output is the real time clock [HM App. A table 2]. The UART runs at 75 to 9600 baud [HM 2.6], its data on channel 4 and status on 5 [HM App. A table 2]; the appendix's example driver uses 5 for status, as the table does, and 6 for data, which the table gives to the mouse, so the table is taken. The table's input and output labels for channel 4 read reversed (transmit under input), which phase 0 checks on the CDP schematic. |
| I/O | Not memory mapped: `READ` and `WRITE` (code procedures `GET` and `PUT`, 240B and 241B) put a channel number in the CDP's I/O address register, then move a word over 4 microcycles with `IOClock` [HM App. A]. The CDP decodes channels in banks of 8 [HM App. A]. Table 2 of the manual's appendix A assigns 0-7 to the CDP (0 the display) and 10B-17B to the disk; the rest are free for options, whose channels come from their schematics and Medos-2's drivers. |
| Options | The MagNet 3 Mb/s network board (its PROMs `TX`, `RX`, `PD`, `IO` are dumped), the laser printer interface (`ESC 1`-`3`), and the DPU, a 6802 board that can stop the clock, step it, read and drive the microinstruction register and bus, used to build and test every machine [HM 5.16] [W 9.6]. |
| Boot | A master reset starts the microcode at 0: it reads the boot file from disk by a short microprogram, sets up a coroutine state from it and starts its first process [HM 5.1.9] [interpreter `readBootFile`]. The second generation's IFU has a 2K EPROM of M-code used in booting (`BOOT_V5`, the dumps' notes). |

### The ROMs

Jos Dreesen dumped every programmable part of his first-generation Lilith (a D120 machine) and of a second-generation
one; both sets are on Bitsavers (`pdf/eth/lilith/firmware`) with his MD5 lists, and in the plans repository. None may
be committed.

| ROM | Size | What it is |
| --- | --- | --- |
| Microcode, first generation (`150-0002-01A`-`05A`, MCU U6-U10) | 2K × 40 | Five 82S191 (2K × 8). The interpreter: the M-code instructions, the boot and dump, the bitmap instructions and floating point. The ETH listing is version 13.2 of 12 June 1981 [listing]; which version the dump is, is phase 0's. |
| Map ROM (`150-0001-01A`-`03A`, MCU U38-U40) | 256 × 12 | Three 82S129 (256 × 4): each M-code's microcode start. |
| Microcode, second generation (`W4_A`-`E`, `W4_LA`-`LE`, U1-U10) | 4K × 40 | Ten parts; `W4_A`-`C` match three of the first generation's chips, so the low 2K is mostly the same code. The dumper notes that the second set of PROMs is hardly used. |
| Map ROM, second generation (`LPB_U38`-`U40`) | 256 × 12 | As the first generation's, for the second's code. |
| IFU boot ROM (`BOOT_V5`) | 2K × 8 | Second generation only: M-code used in booting. |
| Display timing (`HORTIM`/`HOR_U41`, `VERTIM`/`VER_U37`) | 2K × 8 each | Horizontal and vertical timing; the same in both sets, so both machines had the same display, and the Modula Computer Systems manual's machine has the 768 × 594 landscape display [HM 2.2]. Which raster they make is phase 0's question. |
| Mouse PROM (`150-0001-04A`, CDP U4) | 256 × 4 | The quadrature decoder [W 9.5]. |
| Network PROMs (`TX_U23`, `RX_U20`, `PD_U38`, `IO_U43`) | 256 × 8 | The MagNet board's control; `RX_U20` differs between the sets. |
| Keyboard firmware (`KBD_EPROM`) | 2K | The keyboard's own controller. |
| FD6502 firmware (`FD6502U1`, `U2`; `FDC_U1`, `U2`) | 2K × 8 each | The external floppy unit's 6502 program, in both sets; the sets differ. |
| WD1001 microcode (`MFM_U14`-`U16`) | 1K × 8 each | The Winchester controller's own sequencer, second generation. The notes name 82S191s (2K × 8 parts); the files are 1K. |

Software is on cartridges, not in ROM. Dreesen read the surviving D120 cartridges, including 38 from the Museum für
Kommunikation in Bern with the compilable sources of Medos-2 version 4, Modula-2 version 19 and many programs, and
published images with Emulith (`disks.tar.gz`, `ETH_Disks.zip`, `medos.zip`), mirrored on Hans Otten's
`pascal.hansotten.com`.

## The sources and their licenses

Checked on 2026-12-18.

| Source | License | Use |
| --- | --- | --- |
| The *Lilith Hardware Manual*, the schematics and wire lists, the installation sheet, the DPU monitor and test listings (Modula Computer Systems; Bitsavers `pdf/eth/lilith`) | Modula's copyright | The design's source: facts and names. Copies in the plans repository. |
| Ohran, *Lilith: A Workstation Computer for Modula-2* (Diss. ETH 7646, 1984) | Ohran's copyright | A primary source: the designer's description of every board. Its appendix 2, "Simulator", is a Modula-2 model of the machine at the register level; see decision 7. |
| Wirth, *The Personal Computer Lilith* (ETH report 40, 1981, reproduced by CFB Software with permission) and Wirth's shorter paper of the same name (1981, an IEEE-printed scan), the M-code interpreter definition (ETH, 1982), the *Lilith Handbook* (ETH, August 1982), Knudsen, *Medos-2* (Diss. ETH 7346, 1983) | ETH's or the authors' copyright | Primary sources for the M-code machine, the boot, Medos-2 and the disk layout. |
| The ETH microcode listing (MIA assembler, interpreter version 13.2) | ETH's copyright | Names only, as Xerox's `.mu` sources are for the Alto: kept in the plans repository for checking the SDK source's historical names, never imported or quoted. |
| The Honeywell Bull D100, D120 and D140 manuals, the WD1001 manual, the *Am2900 Family Data Book* (1978) | Their makers' | Facts, for the drive, the controller and the 2901 and 2911. |
| The PROM dumps (Dreesen, Bitsavers) | ETH's and Modula's code | Checked against, never committed. |
| Medos-2, the compiler and the cartridge images | ETH's copyright; the compiler's sources are distributed by ETH under an agreement | Media fixtures outside the repository, as other machines' disks are. |
| Emulith (Dreesen; C, FLTK) | None stated | Treated as copyleft: never read. Run as a program, as the oracle. |
| Borchert's `lilith` (1983) | GPL | Never read. Too old to build; not needed. |
| Hoss's `m2emul`, `m2decode`, `m2disk` | GPL-3.0 | Never read. `m2disk` may be run as a program to check the file system phase's listings. |

## Proposed decisions

1. **The first generation first, in its own project.** `Retrocore.Machines.Lilith`, machine id `lilith`: 128K words,
   the 2K microcode, the D120 drive, the landscape display (or the portrait one, if phase 0 finds the dumped timing
   PROMs make it), keyboard, mouse, clock and UART. It is the machine the surviving media, the dumps, the ETH
   documents and the oracle all cover. The second generation (`lilith-diser`: 4K microcode, boot ROM, Winchester)
   is a variant in phase 6, since its disk images and documentation are thinner (the hardware
   manual's Winchester section says "to be added"); the FD6502 floppy unit, in both generations' dumps, comes then
   too.
2. **A new processor project for the engine.** `Retrocore.Cpu.Lilith`: `LilithEngine` (the microinstruction
   register and its three formats, the sequencer, the map ROM, interrupts at dispatch, the slow bit and the clock's
   stalls, the shifter and the expression stack), `Am2901` (a 16-bit four-slice ALU from the data book: sources,
   functions, destinations, Q, carries and flags) and `Am2911` (the sequencer slice with its 4-level return stack),
   classes of their own because they are standard parts other machines used, and `ILilithEngineHost` (the bus
   sources and destinations the boards answer, the memory ports, the IFU, the I/O address register, the interrupt
   lines). The clock is one microinstruction.
3. **Two levels in the debugger.** The engine is the processor, with microcode breakpoints, steps and disassembly.
   M-code is the second level, as Apple Pascal's p-code and the Alto's Nova instructions are: an ISA description, a
   disassembler and an assembler (for `CODE` procedures and tests), and a debug view reading G, L, S, H, F, PC, P,
   M and the expression stack from where the microcode keeps them, with breakpoints and steps at M-code boundaries.
   Modula-2 source-level debugging from the compiler's reference files is later.
4. **The devices at the hardware level.** The disk controller is its sector buffer and registers under the
   microcode's `DSKR` and `DSKW`; the display is its descriptor fetch and 64-bit refresh; the mouse its counters;
   nothing traps a Medos-2 call.
5. **The microcode from SDK sources, early.** As with the Alto, the microcode is the machine, so phase 2 builds a
   microassembler and the microcode's source before the machine runs: the source is written by disassembling the
   dump with Retrocore's own microcode disassembler and documenting it from the interpreter definition and the
   manuals, the names the documents give (M-code mnemonics, registers, the boot's steps), and the ETH listing's label
   added afterwards as a historical name (`;; Also:`), as ConvertingSources.md does with other vendors' listings. The
   map ROM is generated from the source's dispatch table. The machine runs only what these build, and the dumps
   check them byte for byte. The second generation's 4K microcode and the boot ROM (M-code, assembled by the M-code
   assembler) get their sources in phase 6; the FD6502 firmware in Retrocore's native 6502 dialect then too.
6. **The disk images as media.** Emulith's D120 images first (their format pinned in phase 0 against Medos-2's
   `D140Disk` and the drive manual, which disagree on sectors a track), with saving as every Retrocore disk saves, and
   the Medos-2 file system in `Retrocore.Media` from Knudsen's chapter on `DiskSystem`: list, extract and add files.
   Images are never committed; a blank, formatted cartridge can be made.
7. **Ohran's "Simulator" is read as a document, not ported.** It is part of a published dissertation, the board
   designer's own register-level description, and the closest thing to a specification for timing details the
   prose leaves out. It is read with the rest of the dissertation, cited where it settles a question, and never
   transcribed into Retrocore. If Jeremy prefers to treat it as an emulator (read only after a part's design, credited
   for what it teaches), the plan changes only in when it is opened.
8. **Tests from the documents, then the oracle.** The 2901's and 2911's tests come from the data book's function
   tables; the engine's from the manual and figure 5.2; M-code's from the interpreter definition, instruction by
   instruction; the boards' from the DPU test listings. No single-step suite exists and no oracle exposes the engine,
   so Emulith is compared at the screen and disk level: the same cartridge booted in both, screens compared after
   scripted keys (its `startup.cmd` gives keyboard input at start).
9. **Fixtures outside the repository.** `RETROCORE_LILITH_ROMS` for the dumps and `RETROCORE_LILITH_MEDIA` for the
   cartridge images; tests are Inconclusive without them. The SDK microcode needs neither.

## Shape in the code base

`Retrocore.Cpu.Lilith`: `LilithEngine`, `LilithMicroinstruction`, `Am2901`, `Am2911`, `ILilithEngineHost`,
`LilithMicrocodeDisassembler`, `LilithMicroassembler`, `LilithMicrocodeIsa.txt`, and the M-code level's
`MCodeDisassembler`, `MCodeAssembler` and `MCodeIsa.txt`. `Retrocore.Machines.Lilith`: `LilithMachine`,
`LilithMemory` (the ports, the arbiter, the 64-bit read path, the 18-bit data port), `LilithInstructionFetchUnit`,
`LilithDisplay`, `LilithKeyboard`, `LilithMouse`, `LilithClock`, `LilithUart`, `D120Controller` and `D120Drive`
(with `D120Cartridge`), and later `Wd1001Controller`, `Fd6502Unit`, `MagNetInterface` and `LilithLaserPrinter`.

What it reuses: the assembler's ISA descriptions and `CpuCatalog`, `Retrocore.Media`'s block devices and saving, the
debugger's second level, the device model, extension and Desktop. The Alto's microassembler shows the shape of the
Lilith's, though the notation differs.

What is missing: the 2901 and 2911 models; the engine, its ISA description, disassembler, microassembler and debug
view; M-code's ISA description, disassembler, assembler and debug view; the D120 drive and its image; the Medos-2
file system; a 768 × 592 one-bit display in the Desktop and extension (and the portrait sizes later); a three-button
mouse.

## Evidence

- **The *Lilith Hardware Manual*** for the MCU, ALU, data port, IFU, memory, display, I/O interfacing and the
  diagnostics, with **Ohran's dissertation** for each design decision and the clock, and the **schematics and wire
  lists** for bit positions, the I/O decode and the timing PROMs' signals.
- **The M-code interpreter definition** (in the manual's appendix C and the shorter 1981 paper's appendix 1) for every
  instruction, the low-memory layout, the traps and the boot.
- **The *Lilith Handbook*** and **Knudsen's *Medos-2*** for the user's view, the keys, the boot files, the disk
  layout and the file system.
- **The *Am2900 Family Data Book*** for the 2901 and 2911.
- **The DPU listings** (`Hardwaretest`, `Hardwaretest2`, `Panel`, `Submon`, `DPU_monitor`) for board-level tests.
- **Emulith**, run as a program, for boot and screens.

## Phases

### 0. Fixtures and references

In Jeremy's private `plans` repository under `RetroCore/assets`, each folder with a `README.txt` of sources and
hashes.

- **`docs/lilith`:** **fetched 2026-12-18** (plans PR 19) from Bitsavers (`bitsavers.trailing-edge.com/pdf/eth/lilith`),
  each PDF with Tesseract OCR text beside it (only the CFB reproduction page of Wirth's report has a text layer; the OCR
  of the schematics and of the `Hardwaretest`, `Hardwaretest2`, `Panel` and `Submon` listings is nearly empty, so those
  are read from the images): the hardware manual, the schematics and the installation sheet; Wirth's report and
  paper, Ohran's and Knudsen's dissertations, the handbook, the M-code interpreter and the microcode listing; the D100,
  D120 and D140 manuals and the WD1001 manual; the DPU monitor and test listings; and the *Am2900 Family Data Book*
  (Bitsavers `components/amd/bitslice`, with its own text layer).
- **`lilith-roms`:** **fetched 2026-12-18** (plans PR 19): `Lilith_V1_PROMS.zip` and `Lilith_V2_PROMS.zip`, extracted,
  with Dreesen's MD5 lists.
- **`lilith-media`:** Emulith's cartridge images and the Medos-2 sources (`disks.tar.gz`, `ETH_Disks.zip`,
  `medos.zip`, `medos_txt.zip`) and the Emulith manual and v1.3 packages from `pascal.hansotten.com`. **Not fetched
  yet**: this cloud environment's network doesn't reach that host; Jeremy's machine or a widened allowlist can.
- Emulith v1.3 run unmodified as a program, on Windows or Linux.

Then: which microcode version the first-generation dump is, against the 13.2 listing and Emulith's later release 14;
which raster `HORTIM` and `VERTIM` make (768 × 592 or a portrait one); 592 or 594 lines; the options' I/O channels;
whether the 1K `MFM` files are whole parts; the D120 image format; and the bit positions of the microinstruction from
figure 5.2 and the MCU schematics, since the OCR loses the figures.

### 1. The engine

`Am2901` and `Am2911` from the data book, with their tests from its tables. Then `LilithEngine`: the three formats,
the sequencer's sources (increment, jump, call and return, map, interrupt vector), the slow bit, the bus sources and
destinations as host calls, the shifter, the expression stack (push, pop, empty) and the condition codes. A
`LilithMicrocodeDisassembler` in the listing's field notation, `LilithMicrocodeIsa.txt` for the debugger, and a
debug view: the micro PC, the MIR, the 2901's 16 registers and Q, the stack and the conditions.

### 2. The microassembler and the microcode's source

A microassembler for the field notation, its output the five PROM images and the map ROM. Then the source of the
first-generation microcode, routine by routine against the interpreter definition: dispatch, the loads and stores,
jumps and calls, `TRANSFER` and interrupts, arithmetic, floating point, the bitmap instructions, the I/O and disk
instructions, the boot and the dump. It assembles to the dump byte for byte.

### 3. M-code and the machine

M-code's ISA description, disassembler and assembler, tested instruction by instruction against the interpreter
definition run on the engine. Then `LilithMachine`: memory and its ports, the IFU, the data port, the I/O decode,
the display (its descriptor and refresh, shown in the Desktop), keyboard, mouse, clock and UART. The M-code debug
view. The microcode runs its own instructions in tests loaded into memory, before any disk exists.

### 4. The disk and Medos-2

The D120 controller and drive, `D120Cartridge` for Emulith's images, and the boot: reset, the first key, the boot
file, Medos-2's command interpreter. Then the compiler, the editors (`Edit`, `Sil`), the drawing programs and the
games, each compared with Emulith. The Medos-2 file system in `Retrocore.Media`, and Start Machine, the extension and
the Desktop.

### 5. The DPU

The diagnostic processor as a device: a 6802 (Retrocore has the 6800 family) running the DPU monitor ROM's tests
against the engine, as the factory did. Its listings become the machine's conformance suite.

### 6. The second generation

`lilith-diser`: the 4K microcode and its map ROM with their sources, the IFU boot ROM's M-code source, the WD1001
Winchester, more memory, and the FD6502 floppy unit for both generations (its 6502 firmware's source in the native
dialect).

### 7. Later

The portrait displays (640 × 832 and 704 × 928) where phase 0 doesn't make one the first, the MagNet network (between
two Retrocore Liliths, over UDP), the laser printer, the writable control store, and
Modula-2 source-level debugging.
