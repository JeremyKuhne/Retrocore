# Backlog: the Xerox Alto

Status: **proposed 2026-12-16, revised the same day** for Jeremy's rule that every machine is designed from its
documentation first. Implementation started 2026-12-17 at Jeremy's ask, ahead of the order below, in
`Retrocore.Cpu.Alto` ([progress](#progress)): phase 1 (the engine, its disassembler, debug view and ContrAlto 2
oracle) is built. So is phase 2: the microassembler, ROM0's source (with the constant ROM) documented task by task,
the control board's and ALU PROMs built from the manual, and the emulator's instruction set with its disassembler and
assembler. Phase 3, the machine, is built: its memory and core (3a) run the emulator's instructions, and the
display (3b) shows ROM0's picture, the keyboard, mouse and keyset (3c) answer, and the disk controller and Diablo
drive (3d) boot the Executive from a Bitsavers pack, where three of Xerox's diagnostics (3e) pass; it runs in the
debugger, Start Machine and the Desktop, with its packs as drives (3f), and its boots match ContrAlto 2's (3g), which
completes the phase. Phase 4 has the Diablo 44 and blank packs (4a), the Alto file system (4b), Xerox's software
compared with ContrAlto 2's screens (4c), and ROM1's Mesa emulator from source, with the 2K ROM the default (4d), which
completes the phase. Phase 5 has the Ethernet board and its cable over UDP (5a), and the keyset and the
software that needs them, with a net boot and FTP from an IFS server (5b), which completes the phase but for the few
things [it leaves](#5-the-ethernet). Phase 6, the rest, has the last of the PROMs (6a), the
Trident disks (6b), the Orbit with a Dover printer (6c), and the 3K RAM checked and keys held at the boot (6d), which
completes the phase. Phase 7 has the Alto I (7a) and the audio DAC with Smalltalk-72's music system (7b).
Phase 8 has Mesa's byte codes in the debugger. The rest is [later work](#7-later).
The proposed decisions below go ahead as written unless Jeremy changes them; each phase ends in a review.
Jeremy has put the Coleco machines ([ColecoAdam.md](../ColecoAdam.md)) first and the TI-99/4A ([Ti99.md](../Ti99.md)) after
them; this plan follows those two and needs nothing from either.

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
- the machine designed from Xerox's manuals and schematics, with other emulators run only as oracles to compare
  against.

## How it is designed

Jeremy's standing rule (2026-12-16): implement from documentation first, not by porting. For the Alto:

1. **The documents come first.** Each part is designed from the *Alto Hardware Manual*, the Alto II schematics, the
   operating system and subsystems manuals, the protocol specifications and the PROM dumps' contents, all in the
   plans repository (phase 0). The design records which section, page or schematic sheet each behavior comes from.
2. **Permissive emulators are read only afterwards.** Once a part is designed and its tests written from the
   documents, ContrAlto 2's and MAME's BSD-3 code for that part may be read to check it. Where the code teaches
   something the documents don't cover and the implementation uses it, that is credited: a THIRD-PARTY-NOTICES entry
   and a remark on the class saying what came from it, as MAME is credited elsewhere in Retrocore. Confirming what
   the documents already say is fact checking and needs no credit. Nothing is ported or translated.
3. **Copyleft code is never read.** GPL, AGPL and LGPL sources (ContrAlto 1, LCM+L's IFS, MAME's `alto2.cpp` driver)
   are not opened while designing or implementing, and nothing is taken from them. They may only be run as separate
   programs (an oracle, a server) and compared by what they do.
4. **Oracles are compared by behavior.** ContrAlto 2 and MAME run as programs that produce traces, screens and test
   cases. When Retrocore and an oracle differ, the documents decide, and the plan records what each says.

The plan takes its values from the documents: the clock is in the *Hardware Manual*'s sections 2 and 3.1, and the
display's size, rates and words per scan line are in its sections 1 and 4. The first draft took the clock and screen
values from MAME's GPL-2.0+ `alto2.cpp`; those were discarded, the values in the tables below were taken from the
manual, and a reviewer who had not seen that file checked each one against it.

## The hardware

From the *Alto Hardware Manual* (Xerox PARC, May 1979; it covers the Alto I and Alto II and the standard microcode
versions I:24 and II:3), section numbers in brackets. Phase 0 checks each row against the Alto II schematics.

| Part | What it is |
| --- | --- |
| Processor | A synchronous microcoded engine of 74181 ALUs and TTL with a clock interval of about 170 ns, one microinstruction a cycle [2]: a 16-bit ALU and shifter, the T, L and M registers, 32 R registers, S registers with the RAM [8.7], the constant ROM, IR, MAR and MD. The memory refresh task's wakeup every 38.08 µs is 224 clock ticks [3.1], so the tick is 170 ns. |
| Microinstructions | 32 bits [2, App. A]: RSELECT (bits 0-4), ALUF (5-8), BS (9-11), F1 (12-15), F2 (16-19), LOADT (20), LOADL (21, loading L and M) and NEXT (22-31). There is no program counter: each instruction names its successor, and branch conditions OR bits into the NEXT field of the instruction already fetched, since the engine fetches one ahead [2.4]. The ALUF field is mapped by a PROM onto the 74181's functions, 14 values defined and 16B-17B undefined, tabulated in section 2.1. F1 and F2 values 0-7 mean the same in every task (except BLOCK); 10B-17B mean different things in each [2.1]. |
| Tasks | Sixteen, numbered by priority, 0 lowest [2.4, App. D]: 0 emulator (always awake), 4 KSEC (disk sector), 7 ETHER, 10B MRT (memory refresh, every 38.08 µs), 11B DWT (display word), 12B CURT (cursor), 13B DHT (display horizontal), 14B DVT (display vertical, every 16.666 ms), 15B PART (parity), 16B KWD (disk word); 1, 2, 3, 5, 6 and 17B are unused in the standard machine, and the option boards (the Trident controller, the Orbit) use some of them, as their own documents give. Each task saves only its micro program counter; a task switch happens only at a microinstruction with TASK, and at a boot each task starts at the address of its number. |
| Control store | 1K × 32 of microinstruction ROM (ROM0) and 1K of RAM; an Alto II may instead have 2K of PROM (ROM0 and ROM1) or 3K of RAM [1, 2.4, 8]. The emulator's `JMPRAM`, `RDRAM` and `WRTRAM` instructions run, read and write RAM microcode [8.5]; Smalltalk, BITBLT's S registers [3.1] and the Trident controller need the RAM. |
| Constant ROM | 256 16-bit constants, addressed by RSELECT and BS together, gated to the bus by F1 = 7, F2 = 7 or BS ≥ 4 (as the printed page reads; the text scan reads it as "BS>4"); with BS ≥ 4 another source is on the bus as well (a task's own source where it has one, or `<-MOUSE` and `<-DISP` at BS 6 and 7) and the bus ANDs them, so those constants act as masks for the `<-MOUSE` and `<-DISP` sources [2.2]. |
| Memory | 16-bit words. Addresses 0-176777B are memory and 177000B-177777B the I/O devices on the memory bus [2.3]. 64K words, to 256K on the extended memory (XM) Alto II, whose bank registers at 177740B + N choose task N's bank [2.3, App. B]. A reference starts with `MAR<-` in cycle 1 and lasts 5 or 6 cycles; on the Alto II a store's `MD<-` comes in cycle 3 or 4 and a fetch's `<-MD` in cycle 5 or 6 (or later, since the Alto II latches it), the second word of a double word at the address XOR 1, and the processor waits when the interface isn't ready [2.3]. The Alto II checks parity on stores and fetches, keeps error correction, and wakes the parity task on an error, with MEAR, MESR and MECR at 177024B-177026B [2.3, 5.5, App. B]. |
| Emulator | Task 0's microcode in ROM0 [3]: the Nova's arithmetic, memory reference and jump instructions, and the Alto's in place of the Nova's I/O ones (App. E's S group): `CYCLE`, interrupts, `RCLK`, `SIO`, `BLT`, `BLKS`, `SIT`, `JMPRAM`, `RDRAM`, `WRTRAM`, `VERS`, `DREAD`, `DWRITE`, `DEXCH`, `MUL`, `DIV`, `BITBLT` and more, with traps to RAM for the rest [3.1, 8.6]. Interrupts, with `DIR`, `EIR`, `BRI` and `DIRS`, come from the I/O microcode setting bits in a word of channels [3.2]. BCPL compiles to this instruction set. |
| Display | 606 by 808 points on an 875-line portrait monitor, 60 fields (30 frames) a second, 38 words a scan line [1, 4]. Software gives a chain of display control blocks starting at DASTART (420B), each a band of scan lines with its bitmap's address, width, indent (HTAB), low resolution and polarity [4.1]. The bit clock is 50 or 100 ns, set per line by the horizontal task's SETMODE [4.2]; DVT starts each field, DHT each line, DWT feeds the FIFO [4.3]. A 16 by 16 cursor at CURMAP (431B-450B), placed by CURSORX and CURSORY (426B, 427B), is drawn by DVT fetching the coordinates, MRT the bitmap's rows and CURT loading the cursor's shift register [4.4]. |
| Disk | Up to two Diablo Model 31 drives or one Model 44 [1]: 203 (Model 44: 406) cylinders, 2 tracks a cylinder, 12 sectors a track, 4,872 (9,744) sectors, each a 2-word header, an 8-word label and 256 data words [6]. The controller is a shift register and sector timing; KSEC and KWD's microcode moves every word, working through disk command blocks from KBLK (521B) [6, 6.1]. |
| Trident | An option for file and print servers: the TriCon controller and T-80 or T-300 drives, its microcode in the RAM. From its own documents (`Tricon.pdf`, `TriconDoc.pdf`). |
| Ethernet | The 3 Mb/s Ethernet, up to 256 hosts, interconnected by gateways [1, 7]. The Ethernet task's microcode in ROM0 moves each word; EPLOC-EHLOC (600B-610B) are its post location, counts, pointers and host address [App. B]. |
| Keyboard | The Microswitch keyboard (61 keys in figure 6; the manual's "61 or 64" covers the earlier, larger ADL keyboard) [1], read as four words at KBDAD (177034B-177037B), a 0 for a key held [5.1]. Software polls; nothing interrupts. |
| Mouse and keyset | The mouse's buttons and the five-finger keyset are bits of UTILIN (177030B) [5.2, 5.3]. The mouse's motion goes to the microcode, which keeps MOUSEX and MOUSEY (424B, 425B) [5.2, App. B]. |
| Boot | The button at the rear of the keyboard, or `SIO`, resets every task's micro PC [3.3]. The emulator stores the PC in location 0, turns the display off, disables interrupts and reads KBDAD: without BS held, the keys held are a disk address (0 if none), whose sector's data goes to 1-400B and label to 402B-411B, and the emulator starts at 1; with BS held it waits for an Ethernet "breath of life" packet to host 377B and starts at 3. |
| Options | UTILOUT (177016B-177017B, the Diablo HyType printer [5.4.1]), the Orbit and its printers (the Orbit and the Dover from Sproull's guide, `OrbitGuide.pdf`), a Versatec, tape controllers, and BBN-1822, SDLC, BiSync and async communications [1]. |

### The ROMs

The Alto's only ROMs are PROMs on its boards: the microcode, the constants and a set of logic PROMs that decode
fields, sequence the display and the Ethernet, and map memory addresses. The Alto II XM set dumped from a real
machine is on Bitsavers (`pdf/xerox/alto/Alto_II_XM/Alto_II_XM_Firmware.zip`, with the dumpers' checksums) and in
the plans repository. None may be committed.

| ROM | Size | What it is |
| --- | --- | --- |
| ROM0 microcode (`55X.3`, `64X.3`, `65X.3`, `63X.3`, `53X.3`, `60X.3`, `61X.3`, `62X.3`) | 1K × 32 bits | Eight 1K × 4 PROMs, together one microinstruction per address. The 2K control board's PROM table and sheets `2KCONTR.SIL-12` and `-13` give the order (U55 bits 0-3, then U64, U65, U63, U53, U60, U61, U62) and the complemented address; the chips hold the control RAM form's complement (`AltoProms`, phase 2a), so the assembler's PROM output can match: the standard microcode II:3, with the emulator, the display, disk, Ethernet, refresh, cursor and parity tasks and the boot. |
| ROM1 microcode (`XM51.U52`, `U54`, `U70`-`U75`) | 1K × 32 bits | XM Mesa 5.1, by the dumpers' checksum file: the Mesa emulator for the 2K ROM configuration. The zip also has a second eight-chip ROM1 set (`XM652.41`, `XM654.41`, `XM670.41`-`XM675.41`) that its checksum file doesn't list: version 41, Mesa 6.0's. ContrAlto 2 ships the 5.1 set with one bit of `U70` wrong (phase 4d). U54 has bits 0-3, then U74, U75, U73, U52, U70, U71 and U72, in ROM0's form. |
| Constant PROMs (`C0.3`-`C3.3`, also dumped as `MADR.A3`-`A6`) | 256 × 16 bits | Four 256 × 4 PROMs. |
| Control PROMs (`2KCTL.U3`, `U38`, `U76`, `3KCRAM.A37`, `SW1_U51_0180`, `SW2_U51_0240`, `SW3K_U51_0783`) | 256 × 4 and 32 × 8 | The 2K control board's and 3K CRAM board's PROMs. The bank-switch PROM sits in position 51: SW2K if ROM1 exists, SW1K if not, and the other one is kept in unused socket 76 [8.4]; this dump's `2KCTL.U76` is the SW1K chip (`SW1_U51_0180`, checksum 0180), so the 2K ROM's is `SW2_U51_0240`. Section 8.4 names only SW1K and SW2K; `SW3K_U51_0783` is the 3K RAM board's (phase 2c-3a); the zip's `C03.BIN` and `CTR.BIN` are copies of `2KCTL.U3` and `U38`. `U3` is the emulator's dispatch on IR and `U38` the task counter, which gives each task's starting address (phase 2c-3a). |
| Memory PROMs (`MADR.A32`, `A64`, `A65`, `A90`, `A91`) | 256 × 4 | On the XM memory address interface board, built from its schematic and matching the dumps. `A32` is the mouse's (phase 3c); `A65` and `A64` decode the I/O addresses 177000B-177037B, and `A90` and `A91` an encoded keyboard, the path the ADL keyboard takes, which the Microswitch keyboard doesn't use (phase 6a). |
| Display PROMs (`DISPL.A38`, `A63`, `A66`) | 256 × 4 and 32 × 8 | On the display control board: the FIFO's control and the horizontal and vertical timing. Built from the board's schematic and matching the dumps (phase 3b). |
| ALU and Ethernet PROMs (`alu.a10`, `enet.a41`, `a42`, `a49`) | 32 × 8 and 256 × 4 | Not in the Bitsavers dump; the Salto simulator's PROM folder on Bitsavers has images of them (the plans repository's `alto-roms/Salto_roms`), which its checksum lists don't name. The ALU PROM is built from section 2.1's table and matches `alu.a10` (phase 2c-3b); the Ethernet board's come from its schematic, checked against those images. |
| Alto I (`00_23`-`37_23`, `C0_23`-`C3_23`, `DP14`) | 32 × 256 × 4 | The Alto I's microcode and constants (Bitsavers' `Alto_I_Firmware.zip`), PROMs marked 23 while the manual documents version 24; phase 0 compares them. For the Alto I. |

Software is on disk packs, not in ROM. Bitsavers has a collection of Diablo images (`bits/Xerox/Alto/disk_images`):
the Alto OS and Executive, BCPL, Bravo and BravoX, Laurel, Smalltalk-72 and Smalltalk-76, the games and the
diagnostics. The image format, sector after sector, is pinned in phase 3d (`DiabloPack`): 267 little-endian words a
sector, the sector's index first, then the header, label and data in memory order.

## The sources and their licenses

Two rules: nothing used may need a change to Retrocore's MIT license, and the design comes from the documents
([How it is designed](#how-it-is-designed)). Each source's license was checked on 2026-12-16, file by file for the
code.

| Source | License | Use |
| --- | --- | --- |
| The *Alto Hardware Manual* (May 1979 and August 1976), the *Alto Operating System Reference Manual*, the *Alto Software Reference*, the *Alto Subsystems* manual and catalog, the *Alto User's Handbook*, the maintenance bulletins, the BitBLT memo, the Pup, boot and CopyDisk protocol specifications, the TriCon and Orbit documents, and the Alto I, Alto II and XM schematics (Bitsavers, `pdf/xerox/alto`) | Xerox's copyright | The design's source: facts and names, as with every machine's manuals. Copies in the plans repository. |
| The PROM dumps (Bitsavers) | Xerox's | Checked against, never committed. |
| Xerox's microcode sources (`AltoIICode3.mu`, `AltoCode24.mu`, `AltoConsts23.mu`, on Bitsavers and in the Computer History Museum's Alto archive) | Xerox's; the Museum's archive is offered for non-commercial use. Not an open license | Names only, kept in the plans repository for checking the SDK source's historical names, as Apple's and Coleco's listings are; never imported or quoted. |
| ContrAlto 2 (`github.com/jdersch/Contralto2`, C#) | BSD-3-Clause (Living Computers: Museum+Labs and Josh Dersch), in each file's header or, for the 8 of 83 C# files without one, the repository's LICENSE | An oracle run as a program. Its code may be read to check a part after that part's design, and is credited for what it teaches beyond the documents. Its `.mu`, ROM and disk image files are Xerox's, not BSD. |
| MAME `src/devices/cpu/alto2/*` and `src/devices/machine/diablo_hd.*` | BSD-3-Clause, every file (Juergen Buchmueller) | As ContrAlto 2's code: read after the design to check, credited for what it teaches beyond the documents. |
| MAME `src/mame/xerox/alto2.cpp` (the `alto2` driver) | **GPL-2.0+** | Not read again (see [How it is designed](#how-it-is-designed)). MAME as a whole runs as an oracle program. |
| ContrAlto 1 (`github.com/livingcomputermuseum/ContrAlto`) | AGPL-3.0 | Never read; ContrAlto 2 replaces it. |
| LCM+L's IFS (`github.com/livingcomputermuseum/IFS`), Pup file, boot and gateway services | AGPL-3.0 | Never read. Run as a separate server for the Ethernet's tests. |
| Ken Shirriff's articles on restoring an Alto (2016-2017) | Articles | Facts, read after the documents. |

## Proposed decisions

1. **One machine first, in its own project.** `Retrocore.Machines.Alto`, with the machine id `alto-ii` (the Alto I's is
   `alto-i`): the Alto II XM with 256K words, the 2K ROM configuration (ROM0, ROM1 with Mesa, 1K RAM), two Diablo 31
   drives and the Ethernet. The 1K ROM and 3K RAM configurations (the launch's `controlStore`), the Diablo 44, the
   Trident and the Orbit are options; the Alto I is the launch's `model`.
2. **A new processor project for the microcoded engine.** `Retrocore.Cpu.Alto`: the microinstruction format (the
   fields and the F1, F2 and BS values per task, from appendix A; constants for the engine, which
   `AltoMicrocodeDisassembler` and, to come, the microassembler share; `AltoMicrocodeIsa.txt` names the registers
   for the debugger, as microinstructions are fields, not opcodes), the engine (tasks, wakeups, R and S registers,
   the ALU and shifter, the constant ROM, the control store's banks, the memory reference's timing; the XM's bank
   registers are the machine's memory, which the engine tells the task and whether a reference is extended) and its
   debug view (the running task, each task's micro PC, T, L, M, the R and S registers and MAR; MD is memory's answer
   to a read, not a register). The clock is one microinstruction; nothing finer is visible to software. A device is
   the hardware half of its task: it raises and drops the wakeup, and answers its task's F1, F2 and BS values,
   through an interface the engine calls (`IAltoEngineHost`), so the machine assembles the engine from its devices
   rather than the engine knowing them.
3. **Two levels in the debugger.** The engine is the target's processor, with microcode breakpoints, steps and a
   microcode disassembly. The emulator's instruction set is a second level, as Apple Pascal's p-code and the TI-99's
   GPL are: an ISA description, a disassembler and an assembler for the Alto's Nova instructions (section 3 and
   appendix E), and a debug view that reads the emulator's PC and accumulators out of the R registers the standard
   microcode keeps them in, with breakpoints and steps at that level. Mesa's byte codes are a third level (phase 8).
4. **The devices at the hardware level.** The disk controller is the Diablo's bits under the disk tasks' microcode;
   the display is its FIFO and timing under the display tasks'; the Ethernet is its FIFO and state machine under the
   Ethernet task's, each from its manual chapter and its board's schematic. Nothing traps an OS call or a disk
   command block.
5. **The microcode from SDK sources, early.** The microcode is the machine, so the SDK's source of ROM0 is needed before
   the machine runs at all, not in a late phase as with the Adam's and the TI-99's ROMs. Phase 2 builds a
   microassembler, ROM0's source and the sources of the PROMs the engine reads (the constants, the emulator's dispatch,
   task priority, the ALU (generated from section 2.1's table) and the bank switch, SW1K and SW2K), and from phase 3 the
   machine runs only what those build, with the other logic PROMs built from their schematics as their boards come;
   the dumps check them. The machine ran the 1K ROM configuration (ROM0 and the RAM) until phase 4 gave ROM1 its source, and the
   2K ROM is its default since. The display's, the mouse's and the Ethernet's PROMs are built in phases 3b, 3c and
   5a and the memory board's and the 3K RAM's in phase 6a, so no phase needs a dump to run.
   - **The microassembler.** Section 9 and the manual's examples use the notation of Mu, Xerox's microassembler: a
     statement is the microinstruction's operations (`L<- MD`, `MAR<- L<- DASTART+1`), its functions (`TASK`,
     `BUS=0`) and its successor (`:label`), with predefinitions that place dispatch targets at aligned addresses and
     symbols for registers and constants. Phase 2b built `AltoMicroassembler` in `Retrocore.Cpu.Alto`, an assembler
     for Mu's own language from the Mu document (declarations, `!` and `%` predefinitions, executable statements),
     checked by assembling Xerox's ROM0 source to the dump word for word. Taking the notation into Retrocore's native
     assembler as an instruction set (`.cpu AltoMicrocode`, with its labels, `;;` documentation and `.if`) is left
     for the editor integration, since Mu's placement (predefinitions, the lowest free location) is what makes
     Xerox's sources and the dump agree.
   - **How the source is written.** ROM0's source is written by disassembling the dump with Retrocore's own microcode
     disassembler and documenting it from the manual: the emulator's instructions from section 3, each task from its
     chapter, the boot from section 3.3. Names are the manual's (fields, functions, registers, low-memory locations,
     task names such as KSEC and DVT); a label the manual doesn't give is named for what it does, and Xerox's own
     label from the `.mu` sources is added afterwards as a historical name (`;; Also:`), as ConvertingSources.md
     does with other vendors' listings.
   - **The constants.** The constant ROM is built from the constants the sources use, at the addresses the dump
     gives them.
   - **The logic PROMs.** Each is a small source of its own: a table of its outputs, or the equations they come from,
     with the signal names of the manual and the schematics, as the Disk II's sequencer PROM is
     (`Sequencer13.asm`).
6. **Tests from the documents, then the oracles.** Each part's tests are written from the manual first: the ALUF
   table, the memory timing rules and their SUSPEND examples, the task priority rules, the display's DCB fields, the
   disk command block, the boot sequence. No SingleStepTests suite exists for the Alto; phase 1 then generates one by
   running ContrAlto 2's engine as a program (a random task, state and microinstruction, one cycle, the resulting
   state, in the SingleStepTests JSON shape), so the engine is checked against a second implementation the way the
   Z80 and the 68000 are. Traces from reset come from ContrAlto 2 run as a program and, where it can run, MAME.
7. **Disk images as media.** The Bitsavers `.dsk` images first (and the Diablo 44's), with saving as every Retrocore
   disk saves, and the Alto file system in `Retrocore.Media` from the OS reference manual: list, extract and add
   files, so programs built on the host can be put on a pack. Packs are never committed; a blank, formatted pack can
   be made.
8. **The Ethernet on the host.** The 3 Mb/s Ethernet's frames are carried over UDP so a Retrocore Alto can be on one
   network with ContrAlto 2 and IFS, both run as programs; the encapsulation is ContrAlto 2's, which only its source describes
   (`AltoUdpEther`). IFS gives net boot, file service and time, by the Pup, boot and CopyDisk specifications. Raw host Ethernet
   is later.
9. **Fixtures outside the repository.** Tests that need Xerox's PROMs read them from `RETROCORE_ALTO_ROMS`, and those
   that need packs from `RETROCORE_ALTO_MEDIA` (from phase 3), the ContrAlto 2 oracle's tests read its results from
   `RETROCORE_ALTO_ORACLE`, and the test that assembles Xerox's own microcode sources reads them from
   `RETROCORE_ALTO_MICROCODE`; all are Inconclusive without them. The SDK's microcode, built by the tests,
   needs none of them.

## Shape in the code base

A new processor project, `Retrocore.Cpu.Alto`, with `AltoEngine` (the control store's ROM and RAM banks, the
constant ROM, the shifter, the memory reference's timing, and the emulator's own F2 hardware: IR, SKIP, CARRY and
the dispatches, which sit on the processor's boards and change its R addressing, shifter and NEXT), `AltoAlu`,
`AltoMicroinstruction` and `IAltoEngineHost` (memory, wakeups and each task's device); and a new machine project,
`Retrocore.Machines.Alto`, with `AltoMachine`, `AltoMemory` (banks, XM bank registers, error checking and the I/O
page), `AltoDisplay` (with the cursor and the memory refresh task's wakeup, built in phase 3b), `AltoKeyboard`,
`AltoMouse` (with the keyset), `AltoDiskController`, `DiabloDrive` (with `DiabloPack` and `DiabloTrack`, built in
phase 3d), `AltoEthernet`, `TridentController` (with `TridentDrive`, `TridentPack` and `TridentTrack`, built in phase
6b), `AltoOrbit`, `RosAdapter` and `DoverPrinter` (built in phase 6c), and `AltoAudio` (built in phase 7b).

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
  Alto's documents and tools use octal, so the debugger shows it);
- the Diablo drive and pack image, the Alto file system;
- a portrait 606 by 808 one-bit display in the Desktop and extension, a three-button mouse (the host's middle button
  or a modifier) and the keyset (Home and the arrow keys, left to right);
- a UDP Ethernet link.

## Evidence

- **The *Alto Hardware Manual*** (May 1979) for the microinstruction, the tasks, the memory timing, the devices, the
  emulator's instructions and the boot, with the August 1976 edition for what changed, and the maintenance
  bulletins.
- **The Alto II and XM schematics** (Bitsavers, `pdf/xerox/alto/schematics`) for the logic PROMs' signals, the
  memory and display timing, and the disk and Ethernet boards.
- **The *Alto Operating System Reference Manual*** and the *Alto Subsystems* manual for the file system and the
  disk command blocks; the Pup, boot and CopyDisk specifications for the Ethernet's services; the BitBLT memo.
- **The diagnostics.** Xerox's microcode, memory, display and disk diagnostics (the Bitsavers packs and the *Alto
  Disk Diagnostic* memo) run on the machine and are conformance tests of their own.
- **ContrAlto 2** as the trace oracle, run as a program. A small runner outside the repository loads it, sets the
  configuration and packs, and logs each cycle's task, microaddress, T, L, MAR and the emulator's PC at each
  instruction fetch, the way `LisaOracle.lua` logs MAME's 68000. Its scripting (keys, mouse, pack changes) drives
  sessions to Bravo, Smalltalk and the games.
- **MAME's `alto2`** (0.289 is in the cloud cache) as the second opinion, with a Lua script. It reads packs as CHD
  hard disk images, so the fixtures carry each `.dsk` converted. How far it gets is phase 0's question.
- **Ken Shirriff's restoration articles** for the timing restorers measured on a working Alto II.

## Phases

### 0. Fixtures and references

In Jeremy's private `plans` repository under `RetroCore/assets`, as the Coleco and Lisa fixtures are, listed in its
`fixtures.md`, each folder with a `README.txt` of sources and hashes.

- **`docs/alto`:** **fetched 2026-12-16** from Bitsavers (`bitsavers.trailing-edge.com`), the PDFs with text beside
  them (`pdftotext`, or Tesseract OCR for the scans): the hardware manual (May 1979 and August 1976, and the
  *AltoHWRef* scan), the OS reference manual, the *Alto Software Reference*, the Subsystems manual and catalog, the
  User's Handbook, the maintenance bulletins, *AltoDisc* and the disk diagnostic memo, the BitBLT memo, the Pup,
  boot, CopyDisk and miscellaneous services protocols, the TriCon and Orbit documents, the Alto I, Alto II and XM
  schematics, and Xerox's microcode sources (`microcode/`) for checking names.
- **`alto-roms`:** **fetched 2026-12-16**: Bitsavers' `Alto_II_XM_Firmware.zip`, `Alto_II_firmware.zip` and
  `Alto_I_Firmware.zip`, extracted, with the dumpers' checksum files; a `mame` ROM path for MAME's `alto2`.
- **`alto-media`:** the Bitsavers packs (the OS and Executive, the diagnostics, BCPL, Bravo and Laurel, Smalltalk-72
  and -76, the games, BravoX), each also as a CHD for MAME. **Fetched 2026-12-18** (plans PR 17): the CHM folder's
  XM Executive (`xmsmall`), diagnostics, games, BCPL and BravoX packs and `allgames.dsk`, with the Diablo Series 30
  maintenance manual and product description in `docs/alto`; the CHDs and the other packs wait for their phases.
- ContrAlto 2 and MAME run unmodified, as programs, where a question below needs a running Alto. Running them is
  allowed at any time; the scripted ContrAlto 2 runner waits for phase 1 only because writing it means reading its
  engine's code, which comes after the engine's own design.

Then: the pack image format, whether MAME's `alto2` boots the Executive from a pack (its status is that oracle's
limit), which Mesa version each ROM1 set is (settled in phase 4d), whether the ALU PROMs were ever dumped (images of
the Ethernet's are kept with Salto), and how the Alto I PROMs marked 23 differ from the manual's version 24.

### 1. The engine

- The microinstruction format and the F1, F2 and BS values as data, with each task's own values, from appendix A.
- The engine: task priority and switching at TASK, wakeups, BLOCK, the R, M and S registers, the ALU through the
  ALUF mapping of section 2.1, the shifter and its special functions, the constant ROM, NEXT's branch modifiers with
  the one-ahead fetch, the control store's banks and RAM reads and writes, and the memory reference's timing; the XM
  bank registers belong to the machine's memory, which the engine tells each reference's task and whether it is
  extended. The engine's tests bring their own constants and microcode, so phase 1 needs no dump.
- Tests from the manual's rules and examples. Then, with the engine designed, the ContrAlto 2 runner (in the plans
  repository's `tools/contralto-oracle`) and the SingleStepTests-format suite it generates.
- The debug view and the microcode disassembler.

Settled while building the engine (2026-12-17): section 2.1's table and appendix A disagree only on whether ALUF 0
(BUS) loads T from the ALU or the bus, which for that function are the same value, so the question is moot.

### 2. The microassembler and ROM0's source

- Mu's language in `AltoMicroassembler`: operations, functions, successors, predefinitions, symbols, placement,
  and a source map from each microaddress to its line (done in phase 2b).
- ROM0 as SDK source (`Roms/AltoIIRom0.mu` and its includes), assembling byte-identically to the eight PROMs with
  the dumps present (and to a committed SHA-256 without), with the constant ROM built beside it (phase 2c-1, as a
  first form generated from the dump), then documented as the maintained style documents a ROM: each task's
  microcode, the emulator's instructions, the boot (2c-2 onward).
- The constant, `2KCTL.U3` and `U38` (with the roles phase 0 found), ALU (from section 2.1's table) and bank switch
  (SW1K, `SW1_U51_0180`, and SW2K, `SW2_U51_0240`) PROMs as sources, byte-identical where a dump exists, so the engine
  runs without dumps; the dumps check them.
- The emulator's instruction set: ISA description, disassembler and assembler.

### 3. The machine

- Memory with the XM's banks, error checking and the I/O page, the emulator task's hardware, memory refresh, the
  real-time clock and the parity task.
- The display: the vertical, horizontal and word tasks' hardware, the FIFO, the display control blocks' effects
  (low resolution, polarity, indent), and the cursor.
- The keyboard, mouse and keyset, and the boot button.
- The Diablo 31 drive (rotation, sector marks, seek times) and the disk controller under the disk tasks; booting the
  Executive from a pack, then checked against ContrAlto 2's trace from reset and its screens.
- The diagnostics pack's tests.
- The machine in the extension, Start Machine and the Desktop, with the emulator-level debug view.

### 4. Disks and software

- Packs that save, a second drive, the Diablo 44 and blank packs (built, 4a), and the Alto file system in
  `Retrocore.Media` (built, 4b).
- Bravo, Laurel, the games, Smalltalk-76 on the XM, and Smalltalk-72's animation system, compared with ContrAlto 2's
  screens (built, 4c). BravoX, Invaders and a few others need the Ethernet of phase 5.
- ROM1's Mesa microcode as SDK source, byte-identical, so the 2K ROM configuration runs from the SDK too (built, 4d).

### 5. The Ethernet

- The controller's FIFO and state machine under the Ethernet task, from section 7 and the Ethernet board's
  schematic, the host address, and the UDP link (built, 5a).
- The Ethernet PROMs' sources (built, 5a).
- Two Retrocore Altos playing Maze War (built, 5a), and the keyset in the clients, which the game is played with
  (built).
- The other programs that need the Ethernet: BravoX, `FTP`, BattleShip, Invaders and the Mesa Chess (built, 5b).
- Booting from the net with IFS run as a server, and IFS's file service from `FTP` (checked, 5b).
- Left: Chat, which needs a server to talk to (and which the Executive fetches from a boot server on a pack without it,
  such as `allgames.dsk`); BattleShip and the Mesa Chess between two machines; and a ContrAlto on the same network.
- Holding BS or a disk address's keys at the boot (the launch's `bootKeys`, done after 6c).

### 6. The rest of the PROMs and options

- The 3K RAM's control PROM and the rest of the memory board's, so every PROM in the Alto II XM's dump but the second
  ROM1 set (Mesa 6.0's) is built in Retrocore (6a, done).
- Software for the 3K RAM configuration, which the launch's `controlStore` chooses (checked, 6d).
- The Trident controller and T-80 and T-300 packs from the TriCon documents (6b, done).
- The Orbit and Dover, printing to PDF (6c, done).

The audio DAC goes with the Alto I in phase 7: the Smalltalk-72 music system, the one program for it here, runs only
there.

### 7. Later

- The Alto I, with its own microcode and memory timing (built, 7a).
- The audio DAC, with Smalltalk-72's music system, which runs only on the Alto I (built, 7b). Its organ keyboard can't
  be played, and its other pieces aren't checked.
- Mesa's byte codes as a debug level (built, 8 for Mesa in ROM1, 17 in the control RAM). Left are the names of modules
  and procedures, and Smalltalk's contexts as a call stack.
- The calls of the emulated instructions as a call stack, for BCPL's programs above all (built, 9).
- Building Alto programs, with the Alto's own tools run on the emulated machine: BCPL's (built, 10), with the load map's
  names in the debugger (built, 11), and from a launch (built, 12). Left are a `retrocore.json` environment for it, and
  Mesa. BCPL's programs can have sources in assembly (built, 13), and the debugger shows the lines of the BCPL ones
  (built, 14) with their local variables (built, 15), and those of the assembly (built, 16).
- RS-232, the other communications boards and raw host Ethernet.

## Progress

- **Phase 1, the engine** (2026-12-17): `Retrocore.Cpu.Alto`'s `AltoEngine`, from sections 2, 3.1, 3.4 and 8 of the May
  1979 manual, with `AltoEngineTests` from its rules and examples (the ALU table, the one-ahead branch, the task
  switching table, the Alto II memory sequences, the Nova arithmetic's carry and skip, the IDISP and ACSOURCE tables,
  the SWMODE tables, WRTRAM and RDRAM in the control RAM's form, M and the S registers). What it leaves open, to be
  settled against the schematics and ContrAlto 2 run as an oracle: the clock stop of RDRAM and WRTRAM (8.8), a store
  before cycle 3 (forbidden; suspended here), the undefined ALUF 16B and 17B (BUS here), BS 4's undefined source in a
  RAM-related task (nothing here, so the bus is its constant), when a new `MAR<-` may start (cycle 6 here, from the
  store examples), which word a lone `<-MD` after cycle 5 returns (the first here: rule h's latch), how the hardware
  makes DNS's carry (here CY applied to CARRY, complemented by the ALU's carry, which gives every section 3.1 rule), and
  whether DNS ever clears SKIP (no here). Whether DNS stores R without `RName<-` was settled in phase 1d.
- **Phase 1, the disassembler and debug view** (2026-12-17): `AltoMicrocodeDisassembler` writes microinstructions
  in Mu's notation, by the manual's names per task (`L<- MD, TASK, :325`); not yet compared with ROM0, whose PROMs
  phase 2 decodes. The engine's `ICpuDebugView` reads and sets `PC`, `BANK`, `TASK`, `NEXTTASK`, T, L, M, MAR, IR,
  SKIP, CARRY and ALUC0, which `AltoMicrocodeIsa.txt` lists for a debug frame (a description with registers and no
  encodings; a frame holds 24), and by name `R0`-`R37`, `S1`-`S37` and each task's `MPC0`-`MPC17` (octal numbers),
  which the machine's debugger will show some other way.
- **Phase 1d, the ContrAlto 2 oracle** (2026-12-17): a runner in the plans repo (`RetroCore/tools/contralto-oracle`)
  drives ContrAlto 2's `ContraltoLib` (BSD-3, run, not ported) for one emulator-task cycle per test from random
  registers and a random microinstruction in its control RAM, and writes the results as JSON. `AltoContraltoOracleTests`
  replays `alto-emulator.json` from the folder `RETROCORE_ALTO_ORACLE` names (or from `alto-oracle` under the external
  test data), and is inconclusive without one. The first 2,000 tests found two places where the engine misread the
  manual, both fixed from its own text: the constant ROM is selected by BS 4 as well (2.2's printed "BS≥4", which the
  text scan reads as "BS>4"), and DNS stores R whatever BS is ("causes a store into R unless IR[12] is set", 3.4). After
  them 20,000 tests match. Where ContrAlto goes past the manual, the runner keeps to states the manual defines:
  ContrAlto rejects ALUF 16B and 17B (left out); its DNS loads SKIP, clearing it when no skip is taken, and gates its
  carry inversion by IR's ALU field (COM, MOV and AND don't invert), which matter only for a DNS entered with SKIP set,
  or with ALUC0 set after one of those three, a state the emulator's microcode never reaches (the runner clears them
  there); BS 4's own source in the emulator adds nothing, so the bus is its constant, as here. Not yet covered: memory
  timing past one cycle, task switching with wakeups, and the other tasks.
- **Phase 2a, the PROM layouts** (2026-12-17): `AltoProms` reads and writes ROM0's and the constant ROM's PROM images.
  ROM0's chip order is the 2K control board's PROM table (drawing 218147, sheet 3, `2KCONTR.SIL-10`, in
  `218094A_CTL2K.pdf`: 0/S in U55 to 28/S in U62), and its sheets `2KCONTR.SIL-12` and `-13` drive the chips' address
  pins with the complemented microaddress, SAD00' on A9. The stored polarity, the control RAM form complemented (F1's
  and F2's high bits and LOADL as they are), is what makes the dumped NEXT fields point near their own addresses, and it
  agrees word for word with the decoded listing kept with the 1997 dump; the sheets' output names alone don't settle it,
  since their primes don't follow one rule across the fields. The constant PROMs' sheet is not among the 2K boards'
  drawings, so their layout (each bit complemented, each nibble's bits reversed, and the address lines in the order A0
  RSELECT[4], A1-A2 BS[0-1], A3-A6 RSELECT[3-0], A7 BS[2]) is read from the dumps, and agrees with the constants listed
  with the 1997 dump and with those ContrAlto 2 runs with. The dumped ROM0 disassembles and runs in the engine from the
  boot. Found on the way: the same sheet 3 puts CTR in U51 (`CTR.MB`), C03 in U3 and 2KSW (`SWMODE2KSW`) in U38, which
  phase 2c sets against section 8.4's "position 51" and the dump's file names.
- **Phase 2b, the microassembler** (2026-12-17): `AltoMicroassembler` assembles Mu's language as *Mu: Alto
  Microassembler* (March 1978, in *Alto Subsystems*, October 1979) describes it: `#` includes, `$` symbol, R,
  constant and mask constant declarations, `!` and `%` predefinitions, and executable statements whose
  assignments are checked and split by appendix I's attribute bits. It returns the microcode, a source line per
  address, the constant memory, the labels and any errors. `AltoMicroassemblerTests` follow the document's rules
  and examples. Where the document leaves the rule open, Xerox's ROM0 source (`altoIIcode3.mu` with
  `altoconsts23.mu` and the 16K memory refresh task, Bitsavers' `pdf/xerox/alto/microcode`) settled it, by
  assembling to the dump's 1,021 microinstructions and its constants exactly (`AltoMicroassemblerXeroxTests`, with
  `RETROCORE_ALTO_MICROCODE` and `RETROCORE_ALTO_ROMS`): a `!` block takes the lowest place where all k locations
  are still free, named or not; a `%` block puts its names at P ORed with mask2's free bits (Xerox's `%17,17,14`
  puts its first name at 14B); a constant takes the first location searching up from 0 that
  is free or already holds its value, and a mask constant the same among its bus source's locations; a source that
  is an F1 or F2 function alone sets BS 2. Xerox's sources stay out of the repository.
- **Phase 2c-1, ROM0's source, first form** (2026-12-17): `Retrocore.Cpu.Alto/Roms` holds `AltoII.Definitions.mu`,
  Retrocore's own Mu symbols, by the manual's names where it gives one (appendix A's functions per task, the bus
  sources, the ALU's functions such as `ANDNOTT`, the shifts) and Retrocore's otherwise (`BS3`, `ALUF16`), and
  `AltoIIRom0.mu`, ROM0 and the constant ROM as Mu statements, one per microinstruction in address order and labeled
  by address (`A1234`), written from the dump by a generator in the plans repo (`RetroCore/tools/alto-rom0-source`).
  `AltoSdkMicrocode` assembles them from embedded resources; `AltoRom0SourceTests` check the twelve PROM images
  against committed SHA-256s, and against the dumped files with `RETROCORE_ALTO_ROMS`. What the round trip showed: an
  unprogrammed PROM location reads 0 on every output (the three unused microwords 1775B-1777B and every unused
  constant, 177777B logically); the constant ROM holds ROM1's constants too (240B-337B, which ROM0 doesn't read), so
  the source declares them for their addresses; an ordinary constant may sit at a BS 4-7 location, which a read
  through F1 or F2 7 leaves ungated (2.1), and a word that reads such a location through BS alone, ANDed with its
  source (2.2's "BS≥4"), names it as a mask too; ACDEST, RSNF, EILFCT and EPFCT appear beside other bus sources, so
  they are functions as well as sources, and DNS appears beside R loads (`R0<- LLCY8, DNS`), so it is a function; and
  an S register's load from M (BS 4) leaves the bus undefined (8.7), which the source writes as `UNDEFINED`. Which
  task runs each word, for the task-specific names, follows each task's start (its own number; the standard Alto's
  tasks first, then the numbers it never wakes) through NEXT and the values each branch condition ORs into it (2.1,
  3.4, 4, 6, 7); 738 words that no start reaches, entered through BUS dispatches and from other banks, are named as
  the emulator's for now. Documenting the source from the manual is phase 2c-2 onward.
- **Phase 2c-2a, the tasks' entry points and the cursor task** (2026-12-17): `AltoIIRom0.mu` names each standard
  task's first word for the task (`CursorTask`, `MemoryRefreshTask`, appendix D's tasks with their sections) and
  documents the cursor task from 4.4: its two words copy `CursorXComplement` (R20, CURSORX XOR 177777, which the
  display vertical task loads each field) and `CursorBits` (R21, which the memory refresh task sets up for each scan
  line) into XPREG and CSR. Other code still uses R21 as a temporary. The rest keeps its address labels until its task
  is documented. The statements stay in address order, one per word, so the source remains plain Mu.
- **Phase 2c-2b, the display tasks** (2026-12-17): `AltoIIRom0.mu` documents DVT, DHT and DWT from section 4.3, with
  a label for each word (`Dvt...`, `Dht...`, `Dwt...`) and the registers they use named: NWW (R4, 3.2), CBA (R22),
  AECL (R23), SLC (R24), HTAB (R26) and DWA (R30). The code has no MTEMP. Two details the manual leaves out: DHT
  leaves NWRDS in AECL and DWT turns it into the address of the line's last doubleword, and DVT leaves 177700B less
  the cursor's y (one less in the odd field) in R27 for the memory refresh task. Walking the display code showed
  that the generator (plans `RetroCore/tools/alto-rom0-source`) applied each branch condition to the NEXT of the
  instruction that tests it; section 2.4 ORs it into the NEXT of the instruction after. With that fixed (and
  ACSOURCE's ten values and IR<- of a constant followed exactly, 3.4), 60 words are named for a different task:
  DDR<-, SETMODE and EVENFIELD in the display tasks, the Ethernet functions, and the disk functions. Unreached words
  fall from 738 to 487. The bits are unchanged.
- **Phase 2c-2c, the memory refresh task** (2026-12-17): `AltoIIRom0.mu` documents MRT (`Mrt...` labels) from sections
  2.3, 3.1 (RCLK, SIT), 4.4 and 5.2, and names R27 `CursorRow`. Each wakeup makes four refresh cycles (RSELECT 37B, at
  R37 and R37 XOR 2B, 200B and 202B) and between them takes one mouse step through a 16-way dispatch on MOUSE, ticks
  the clock (R37[4-13], then RTC), runs the interval timer with TIMEMASK 7774B (mode 3 stores only the clock bits in
  ITQUAN), and sets up the cursor's x and bits for the next line. From the code: MOUSE values 1-8 move MOUSEX, MOUSEY or
  both by one step each (value 5 adds 2 to MOUSEY as written); past the cursor's 16 rows MRT zeroes `CursorXComplement`,
  which is the manual's flag that stops cursor work for the field. R11 (MRT's own temporary) and R25 (shared by several
  tasks) stay unnamed.
- **Phase 2c-2d, the parity task** (2026-12-17): `AltoIIRom0.mu` documents PART (`Par...` labels) from section 5.5:
  it stores all ones in MECR (177026B), then a count in R21 dispatches through BUS to save SAD, PC, CBA, DWA, KNMAR
  and DCBR in 621B down to 614B, and NWW[15] interrupts the emulator. Those registers take 5.5's names: SAD (R5),
  PC (R6), KNMAR (R33) and DCBR (R34).
- **Phase 2c-2e, the disk sector task** (2026-12-17): `AltoIIRom0.mu` documents KSEC (`Ksec...` labels) from sections
  6.0 and 6.1. A sector wakeup that ends a command first completes it (status into DCB+1, DCB+6 or DCB+7's interrupts,
  DCBR to the link); every wakeup then interrupts through KBLK+3, stores the status in KBLK+1, and takes the next
  command: it checks the 110B seal, folds C[15] into A[14], fails a sector of 14B or more (by the carry of A+40000B) at
  the next sector, compares cylinder and drive with KBLK+2 under mask 7772B, seeks with STROBE when they differ, and
  clears WDINHIB (KCOM 44000B) when the sector arrives. Any error restarts the task at DiskSectorTask, which stores -1
  in KBLK+2 and 0 in KBLK. The KSTAT<- values the task loads are left uninterpreted.
- **Phase 2c-2f, the disk word task** (2026-12-17): `AltoIIRom0.mu` documents KWD (`Kwd...` labels) from sections 6.0
  and 6.1. Each sector starts with the header (2 words, pointer DCB+3), then RECNO's dispatch takes the label (10B
  words, DCB+4) and the data (400B words, DCB+5), with INCRECNO as each starts. RWC picks the mode for each record. A
  start delay counts up to 0 in R32 (177774B reading or checking, 177775B writing; for the header 177757B and 177744B),
  and INIT ends any wait at KwdNewSector. Words go from R31 plus the count less one down to R31, high to low, with the
  checksum seeded at 521B in R32. Writing sends the sync word 1 first and the checksum last; reading compares the disk's
  checksum with its own; check mode takes one word more, the checksum, and a memory word of 0 takes the disk's word
  instead of being compared. A check mismatch turns transfers off and loads KSTAT<- 6 (check error); a checksum mismatch
  loads KSTAT<- 0 and the command goes on. Section 6.1 says a checksum error is noted in the status (S[13]), yet by its
  own KSTAT<- rule 0 cannot set S[13] while the normal end (KSTAT<- 4) does, the same bit 13 puzzle as the sector
  task's, so these values stay uninterpreted beyond bits 14-15.
- **Phase 2c-2g, the Ethernet task** (2026-12-17): `AltoIIRom0.mu` documents task 7 (`Eth...` labels) from section 7,
  and names R12 and R13 ECNTR and EPNTR (7.3). ERBFCT dispatches the SIO command: neither bit posts status 6, both reset
  (5). Output ANDs R37's bits with ELLOC for a countdown, shifts a one into ELLOC (status 3 when its top bit was already
  set), counts down with EWFCT while the receiver listens when EICLOC is not 0 (EPNTR 177400B meanwhile flags the
  waiting transmission), then loads ECNTR and EPNTR from EOCLOC and EOPLOC (status 4 for a count of 0) and fills the
  FIFO, retrying from ELLOC on a collision and posting 1 when done. Input starts the receiver, accepts a destination
  equal to EHLOC's host, 0, or any when EHLOC is 0, loads from EICLOC and EIPLOC, and stores words until the packet ends
  (0, or 2 when the FIFO is empty by then) or the buffer fills (2). Posting stores ECNTR in EELOC, the status word
  (microcode byte, then 377B ANDed with the interface's byte by EPFCT) in EPLOC, and ORs EBLOC, the reference's second
  word, into NWW.
- **Phase 2c-2h-1, the emulator's main path** (2026-12-17): `AltoIIRom0.mu` documents the emulator's fetch, interrupt
  and dispatch words and its M, J and A group instructions (`Emu...` labels) from sections 3.1, 3.2 and 3.4, and names
  R3-R1 AC0-AC2 (R0, AC3, keeps its name: many tasks sink it as an idle source, and ACSOURCE, ACDEST and DNS select the
  instruction's AC through RSELECT's low bits). EmuStart fetches at PC+SKIP; a nonzero NWW with NWW[0] clear goes to the
  interrupt check, which ORs WW into NWW and ANDs ACTIVE. With an active channel it saves PC in PCLOC, scans from
  channel 15 (bit 15) down, jumps through INTVEC and leaves NWW 100000B; either way WW gets the channels still waiting.
  IR_ dispatches on IR[0] and IR[5-7]: the index mode loads the base (0, PC-1, AC2 or AC3), ACSOURCE's IR[5] picks
  direct or one-level indirect, and IDISP picks JMP, JSR (AC3 gets the return address), ISZ, DSZ (a result of 0 skips),
  LDA or STA. The A group's ALU function runs, then ACSOURCE's 3-SH picks the shift word, whose DNS sets SKIP and,
  unless the no-load bit is set, stores the result and sets CARRY (3.4).
- **Phase 2c-2h-2, the emulator's S group** (2026-12-17): `AltoIIRom0.mu` documents CYCLE, JSRII and JSRIS, the traps
  and the 61xxxB instructions from sections 3.1, 3.2, 8.5 and 8.6, and names R7 XREG (8.6; also the emulator's
  temporary). EmuNopar cycles the instruction into XREG, traps DISP 27B and up, and dispatches the rest on DISP.
  EmuTrap1 (8.6's TRAP1) saves PC in TRAPPC and simulates JMP@ TRAPVEC+OP with IR 37B; RAMTRAP's SWMODE sends it to the
  RAM's TRAP1 when there is one. JSRII and JSRIS fetch the first pointer and become a JSR through EmuIndirect with IR
  4000B. CYCLE rotates by MAGIC shifts and byte cycles (left up to 4, or 8 then 1 to 3 either way, or right up to 4) and
  returns through a SAD dispatch, 0 for its own store. DIR and DIRS set NWW[0] (DIRS skips when it was clear); EIR and
  BRI clear it and take the interrupt check, which ORs WW back in. BLT and BLKS count AC3 up to 0, backing PC up when an
  interrupt waits and interrupts are on. Both, either way, and parts of MUL and DIV leave through 9.2.1's PC CALL
  return: the main loop, or, when PC is 177000B or above (ALUCY), PC AND 777B in the bank SWMODE picks. WRTRAM leaves
  through it too, which 9.2.1 doesn't list. RCLK, SIO, VERS (30003B), SIT, JMPRAM (NOVEM 0), RDRAM, DREAD, DWRITE,
  DEXCH, DIAGNOSE1, DIAGNOSE2, XMLDA and XMSTA are as 3.1 and 8.5 give them. CONVERT and BITBLT follow.
- **Phase 2c-2h-3, MUL, DIV and boot** (2026-12-17): `AltoIIRom0.mu` documents MUL, DIV and the bootstrap from sections
  3.1 and 3.3. MUL keeps AC2-1 in XREG so that XREG+T+1 adds AC2, and runs 8 passes of 2 bits with SAD counting up from
  -7: each bit of AC1 (BUSODD) adds AC2 to AC0 when set, then AC0 and AC1 shift right together, the carry coming in
  through MAGIC. AC2 0 takes a shortcut that leaves AC0 0 and AC1 the old AC0. DIV leaves without a skip when AC0 is at
  least AC2 (ALUCY); otherwise SAD holds a bit shifted left each pass, 16 passes in all, and each pass shifts AC0 and
  AC1 left as one 32-bit value, subtracts AC2 when the 17-bit AC0 is at least AC2, and shifts the quotient bit into AC1.
  Success skips through the PC CALL return's PC store. MUL and a failed DIV leave through the PC CALL return. A boot
  starts at EmulatorTask: location 0 gets PC, then a table dispatched on IR builds the boot DCB at 1B (link and status
  1, so 1B is also JMP 1; command 44000B; header and label to 402B; data to 1B) and sets EICLOC to 400B and EIPLOC to
  1B. DASTART gets 0, NWW 100000B, and KBDAD[15] (BUSODD) picks the boot: a disk boot stores the keys down as the disk
  address at 12B and points KBLK at the DCB with PC 1; an Ethernet boot sets EHLOC to 377B, issues STARTF 2 and waits on
  EPLOC until a good packet (status 377B) whose location 2 is 602B, then starts at PC 3.
- **Phase 2c-2h-4, CONVERT and RAMCYCX** (2026-12-17): `AltoIIRom0.mu` documents CONVERT from section 3.1 and the cycle
  subroutine's REGISTER CALL from 9.2.1, which names SAD (R5) CYRET: each caller sets SAD and the cycle returns through
  600B+SAD. RAMCYCX (22B) enters with SAD 1, and its return dispatches on PC's low 10 bits into the bank SWMODE picks.
  CONVERT reaches EmuConvert through ACSOURCE's indirect path and IDISP 6 with XREG the table address and SAD NWRDS. AC1
  gets DBA AND 17B, AC3 the address of XW, R10 HD and then XH, R35 the line above the next row's (AC0, which is DWA-
  NWRDS, then down HD lines), and R36 the MASKTAB word. Each row word, top first, rotates left by DBA AND 17B plus 1
  through the cycle table (SAD 5); the bits under the mask are ORed into the destination word and the rest, when any,
  into the next. After the last row an IR of 14023B makes the A group's right shift put XW over 2 in AC3 and skip when
  XW's low bit is 1, a width rather than an extension code. R10, R35 and R36 stay unnamed: BITBLT uses them too. The IR_
  dispatches land on 577B and 777B, whose low four bits are already set. BITBLT and its cycle returns (SAD 2-4) follow.
- **Phase 2c-2h-5, BITBLT** (2026-12-17): `AltoIIRom0.mu` documents BITBLT from section 3.1, which leaves no statement
  named by its address. BITBLT checks for the RAM card by reading M (S0), which only that card drives, and traps without
  it. It reads the BBTable in word pairs, AC2 being even, and works out a direction (S7: right to left when SLX <= DLX),
  the skew ((SLX-DLX) AND 17B, in AC0), the edge masks from MASKTAB (AC3 the first word's, S11 the last's), the line's
  words less 2 (S10), the vertical order (S6), and each block's first word address and line step (R36 and S2 for the
  source, R35 and S4 for the destination) by a shift-and-add multiply. The cycle subroutine does its shifts through SAD
  returns 2-4. Each line checks for an interrupt first, backing PC up with AC1 the lines done, then loads its gray word
  and goes word by word: the source word (merged with the one before under S3's skew mask and rotated left by the skew),
  its source type, its operation, and, for the first and last words, the bits outside the mask kept. The new
  `AltoRom0BitBltTests` runs the SDK's ROM0 on the engine for 17 cases, three of them interrupted and resumed, against a
  model of the documents. Running it settled what the manual leaves open: a block goes bottom to top when DTY is at
  least STY (3.1 names only DTY > STY); each line takes gray word (lines left - 1) AND 3, counting down; and source type
  2 is the November 1975 BitBLT memo's brush, the gray where the source is 1 and the destination where it is 0, rather
  than 3.1's plain AND.
- **Phase 2c-3a, the control board's logic PROMs** (2026-12-17): `AltoControlProms` builds the 2K control board's
  dispatch (U3, dumped as `2KCTL.U3` and `C03`), task counter (U38, `2KCTL.U38` and `CTR`) and bank switch (U51: SW1K,
  SW2K and the 3K board's SW3K) PROMs from sections 3.4's and 8.4's tables, and `AltoControlPromsTests` checks each
  against the dump bit for bit (committed SHA-256s, and the files when `RETROCORE_ALTO_ROMS` names them). The engine now
  takes IDISP's and ACSOURCE's dispatch for IR[0] = 0 and SWMODE's next bank from these images. The chips' pins (the
  3601's and 82S129's A0 on pin 5, outputs from pin 12; the 82S23's A0 on pin 10, B0 on pin 1) settle the layouts the
  sheets' labels leave open (U51's A labels on `2KCONTR.SIL-3` run in order while its pins don't). What the dumps
  showed: U3's IR inputs are complemented, and it sends ACSOURCE's S-group IR[3-7] = 1, 3 and 4 to 16B rather than 3.4's
  5, 6 and 7 (all RAMTRAP; appendix G's bug list, for Alto II version 2, says ACSOURCE "does not work precisely as
  documented"), so ACSOURCE never reaches ROM0's EmuRamTrap5-7, and the ContrAlto 2 oracle test, which follows the
  table, takes the PROM's value there. U51's bank codes are 0 ROM0, 1 RAM0, 2 ROM1 or RAM1, 3 RAM2; A2 is NEXT[2]' on
  the 3K board and grounded on the 2K one; EMACT' gates the switch, so, as 8.4 says, tasks other than the emulator
  cannot switch banks (the engine let them before). U38 gives, for task count c, c+1 on RDCT and c on NEXT[6-9]: the
  next count and task c's starting address. The sheet 3 PROM table's positions (CTR in U51, 2KSW in U38) are wrong
  against the boards' drawings and the dumps. The ALU PROM, from the ALU board's sheets and 2.1's table, is next.
- **Phase 2c-3b, the ALU PROM** (2026-12-17): `AltoAlu.BuildProm` builds the ALU board's U10 (an 82S23 on
  `ALU09.sil`: A0-A3 ALUF[3]-ALUF[0], A4 SKIP; B1 TSELECT, B2 ALUCI', B3 ALUM', B4-B7 ALUS0'-ALUS3') from section 2.1's
  table read as 74181 functions, and `AltoAluPromTests` checks it against the `alu.a10` image from Salto's PROM folder
  (now in the plans repository) and runs a 74181 model on its outputs against `AltoAlu.Compute`. The image gives ALUF
  16B and 17B as BUS (logical A), as the engine already had, and shows TSELECT taking T from the bus for ALUF 0 and
  from the ALU for 16B and 17B: the same value either way, so `LoadsTFromAlu` keeps section 2.1's marks.
- **Phase 2d-1, the emulator's instruction set and disassembler** (2026-12-18): `AltoEmulatorIsa` (registers PC,
  AC0-AC3 and CARRY, section 3.1) and `AltoEmulatorDisassembler`, which writes the emulator's instructions in the
  notation of the Alto's assembler, ASM, as section 3.1's examples do: `LDA 0 4,2`, `STA 3 .+4`, `JMP @3`, `ADCL# 1 0
  SZC`, with octal numbers, and the S group by appendix E and section 3 (`CYCLE n`, `JSRII`, `JSRIS`, `CONVERT` and
  the parameterless 61000B-61026B by name; a word the manual names no instruction for, a trap, or a CYCLE with bits
  8-11 set, as its octal value). The instruction set description has no encodings, as the microcode's hasn't: the
  description format's encodings are byte-addressed, and the Alto's memory is 16-bit words addressed by word, so the
  disassembler and the assembler (2d-2) stand alone, as the microcode's do, and the shared instruction set tables are
  unchanged. `AltoEmulatorDisassemblerTests` checks the manual's examples and the S group.
- **Phase 2d-2, the emulator's assembler** (2026-12-18): `AltoEmulatorAssembler` assembles the emulator's instructions
  in ASM's notation, as the disassembler writes them, into the 65,536 words of memory, with labels, `name =
  expression`, `.LOC` and `.END`, and ASM's expressions (*Alto Subsystems*, ASM sections 8 and 9: octal, `nBm`,
  operators left to right without precedence, `10.` and `"c` with their customary meanings, which ASM lists but
  doesn't spell out, opcodes in upper or all lower case, ASM's `RDRM`, `WTRM` and `JMPRM` beside the manual's names).
  An address picks page 0 below 400B and relative addressing above it, as the manual's `JMP LABEL2` says; one written
  from `.` is always relative, so the disassembler's `.+n` reads back as written. `.LOC` is this assembler's own:
  ASM's output is relocatable (its NREL, ZREL and SREL regions), and this one's absolute. `AltoEmulatorAssemblerTests`
  assembles the manual's examples and the disassembler's text for every word back to that word, at two addresses.
- **Phase 3a, the machine's core and memory** (2026-12-18): a new project, `Retrocore.Machines.Alto`, with
  `AltoMemory` (section 2.3 and appendix B: four 64K banks with the extended memory option, the bank registers at
  177740B, normal references from bits 12-13 and extended ones from bits 14-15, cleared by booting; the I/O page
  answered in every bank by the devices' registers; section 5.5's MEAR as a shadow of MAR, MESR reading no error, low
  true, and MECR) and `AltoMachine`, the processor's host, running the SDK's ROM0 in the 1K ROM configuration. Choices
  the manual leaves open: an I/O address no device answers reads 177777B, a bank register's undefined bits read 0,
  MESR's bank bits read ones with no error, and MEAR follows references to true memory, not to the I/O page or
  refreshes. `AltoMemoryTests` checks the bank rules; `AltoEmulatorProgramTests` runs programs from
  `AltoEmulatorAssembler` on ROM0 and checks them against section 3.1: addressing, JSR, ISZ and DSZ, JSRII and JSRIS,
  2,000 random arithmetic instructions against figure 4's carry generator, function generator, shifter, skip sensor and
  no-load switch, MUL, DIV and CYCLE. The devices come next, each the hardware half of its task.
- **Phase 3b, the display** (2026-12-18): `AltoDisplayProms` builds the display control board's three PROMs from its
  schematic (drawing 216339G), byte-identical to the dumps: the horizontal sync generator A63 (a 32-state line of 1.19
  microsecond states, 7 processor cycles each, 224 a line: horizontal blank 6 states, sync 3, SCANEND and the half
  line count), the vertical one A66 (half lines 150-1899, 875 lines; each field blanks 33 or 34 lines and shows 404,
  the second's sync half a line later) and the buffer control A38 (empty, and STOPWAKE at 12 words). `AltoDisplay`
  runs from them on the processor's cycles, with the "Wakeups" sheet's logic: DVT and DHT woken at each field's
  vertical blank and cleared when they run, DHT again when DWT blocks, DWT while it and DHT haven't blocked, the
  buffer has room and the field is shown, CURT once a line, MRT at each horizontal sync; `DDR<-`, `SETMODE`,
  `EVENFIELD` (H[1024] = 0, the field whose lines are higher), `XPREG<-` and `CSR<-`; and a 606 x 808 picture,
  each line's words taken by the bit clock (50 or 100 ns) and the cursor ORed in before the polarity. The "Video Bit
  Clock" sheet's names give SETMODE's resolution from bus bit 1 and polarity from bit 0; section 4.2 and ROM0's branch
  on the resolution say bit 0 and bit 1, which this follows. Choices the documents leave open: the cursor starts at
  point x, a word taken from an empty buffer shows as 0, and the buffer's 1-word stage and shift register, which delay
  every word alike, aren't modeled. `AltoDisplayTests` runs ROM0 on `AltoMachine`: the fields' 874 and 876 half
  lines, MRT every 224 cycles, a full-screen bitmap, low resolution, white on black, tabs and empty blocks, the cursor
  and its x = -1, and the field interrupt reaching WW.
- **Phase 3c, the keyboard, mouse and keyset** (2026-12-18): `AltoKeyboard` gives KBDAD's four words (177034B-177037B),
  a bit a key, 0 while down, with `AltoKey` naming the Microswitch keyboard's 61 keys by figure 6's word and bit.
  `AltoMouse` gives UTILIN (177030B-177033B: the keyset in bits 8-12, the red, blue and yellow buttons in 13-15, the
  memory configuration switch's bit 6 at 0, normal) and UTILOUT (177016B-177017B), and answers `<-MOUSE`. The mouse
  logic is on the memory address module (drawing 217173G, `AIM.SIL-1`, PDF page 5): one 74174 samples the encoders' MX1,
  MX2, MY1 and MY2 as `<-MOUSE` reads, a second keeps the last sample, and the 3601 A32 turns the two into the code;
  `AltoMouseProm` builds A32 from that, byte-identical to `MADR.A32`. The code is a step of each quadrature axis between
  reads, as ROM0's `MrtMouse1`-`8` take it; ROM0 adds the MY lines' step to MOUSEX and MX's to MOUSEY. A move given to
  the machine is taken a step an axis a read, once a scan line. ROM0's code 5 (left and down at once) adds 2 to MOUSEY,
  not 1 (its `L<- 177777 XOR T`); the tests record it. Choices the documents leave open: the external interface's UTILIN
  bits read 1 with nothing connected, and the memory configuration switch stays normal. `AltoInputTests` checks A32
  against the dump, its codes for every step pair, KBDAD through memory and an emulator program, UTILIN, and ROM0 moving
  MOUSEX and MOUSEY.
- **Phase 3d, the disk controller and the Diablo drive** (2026-12-18): `AltoDiskController` is the disk control board
  (drawing 216389H) under ROM0's KSEC and KWD, from section 6.1's tables and sheets 10-18; `DiabloDrive` the Model 31's
  File Ready, Ready to Seek, Read or Write and seeks (the Diablo maintenance manual's interface lines, figure 7 of the
  hardware manual for the seek time); `DiabloPack` the `.dsk` image; and `DiabloTrack` a sector's 5,550 bit cells (the board's 3,330 kHz crystal
  halved, 40 ms a turn, 12 sectors). Time is exact: a 170 ns cycle and a 600.6 ns bit cell in units of 1/33,300 µs. Each
  sector mark wakes KSEC; the bit counter is held clear for the sector's first 86 µs (a one-shot, sheet 16) and, with
  WFFO 0, at 15 until a 1 bit; each word wakes KWD until it blocks, and a word or sector not serviced in time sets the
  late latch. Records are read and written bit by bit, so a pack's sectors are laid out where ROM0's own write puts them
  (header 1 bit at cell 670, label 878, data 1182), which `AltoDiskTests` pins by writing a sector with ROM0. Found on
  the way: RESET wakes KSEC (sheet 16), so its reset code runs before the boot's command block is set; WDINIT ORs 37B
  into NEXT at every one of the board's F2s in KWD, not only INIT (sheet 15), which ROM0 needs because KWD's reset
  address starts a record; and KSTAT<- sets the checksum flip-flop when BUS[13] is 0, so ROM0's `KSTAT<- 0` after a
  mismatch is S[13] and its `KSTAT<- 4` at the end is not, which settles the bit 13 puzzle of phases 2c-2e and 2c-2f.
  Those last two readings were checked against MAME's BSD-3 `a2disk.cpp` (THIRD-PARTY-NOTICES entry 24). Choices the
  documents leave open: both drives share one rotation, the strobe lasts 133 cycles (the Diablo's 22.5 µs Address
  Acknowledge), an empty drive wakes KSEC 2 ms after each CLRSTAT (ERRWAKE), and a write's first word, the disk address
  KSEC left in KDATA, lands in the preamble ahead of the header's zeros, as on the board. The section 3.3 boot reads
  sector 0 of the Bitsavers XM pack word for word, and the Executive's banner and prompt are on the screen after 10
  seconds of machine time; `AltoDiskTests` checks the boot sector and that the display then has over 1,000 black
  points (with `RETROCORE_ALTO_MEDIA`), the image round trip, the format, a write and read back across a seek and head,
  a header check, a checksum error, a failed seek and an empty drive.
- **Phase 3e, the diagnostics pack** (2026-12-18): Xerox's diagnostics pack (Bitsavers' `diags.dsk`) boots to the
  Executive, and `AltoDiagnosticsTests` (with `RETROCORE_ALTO_MEDIA`) runs three of its programs by typing their names
  and clicking, and reads their answers off the display point by point. MadTest, the catalog's "bootfile diagnostic that
  runs tests on an Alto's RAM, ALU, and emulator", counts "1 pass" on its summary line (about 4 minutes of host time).
  DiEx, the Diablo exerciser, run with its menu's starting settings (writing disabled, "All Disk", one repeat),
  finishes, and its status report then gives the last track as 202 and "No errors.". KeyTest changes the points within
  the cap of every `AltoKey` and no others, the letters and digits under their labels, each keyset key's column left to
  right, and each mouse button's mark in the cursor (red left, yellow middle, blue right). MadTest also reports
  "ACSOURCE ROM is old" for the dumped U3, which the SDK's PROM matches and which differs from manual section 3.4 (phase
  2c-3a; appendix G's ACSOURCE bug). CrtTest, the display linearity patterns, has nothing to check beyond phase 3b's
  display.
- **Phase 3f-1, the machine as a host sees it** (2026-12-18): `AltoMachine` is an `IMachine`, with its clock (a step is
  one 170 ns cycle; an instruction step waits out the cycles a microinstruction spends waiting on the memory), lifecycle
  (a warm reset is the boot button), keyboard and memory inspection, and `AltoDisplay` is its `IVideoSource` (a frame is
  196,000 cycles, an even and an odd field). The byte-addressed host sees the emulator's view of memory: the normal bank
  of the emulator task's bank register, word w at bytes 2w (high) and 2w + 1, the I/O page readable but not pokeable.
  Typed characters press and release their keys for 200,000 cycles each, SHIFT first for the shifted ones; the manual names
  the keys but not their characters, so they type the US typewriter layout's. `AltoHostingTests` checks these, typing
  "keytest" to the Executive among them. Next, 3f-2: a debug target, with the emulator's instructions disassembled in
  octal from main memory (the debugger is byte-addressed and decodes from ISA encodings, which the emulator's macro-only
  ISA has none of), then 3f-3: Start Machine, the Desktop and the extension.
- **Phase 3f-2, the debug target** (2026-12-18): `AltoDebugTarget` debugs the emulated instruction set. An instruction
  starts where ROM0's emulator starts each one, `EmuStart` (`AltoMachine.EmulatorStart`), so the emulator is between
  instructions while that is its next microinstruction, whichever task has the processor; the program counter is the
  byte address of the word fetched next, R6 (+1 with SKIP), and the registers show the word addresses. Where the
  microcode takes an interrupt from `EmuStart` instead (NWW has channels waiting, bit 0 clear), the step is an
  interrupt's response. A reset stops at the boot's first instruction: on a disk boot, location 1, which holds `JMP 1`
  while the disk reads the boot record over it. The debugger decodes through a new `IDebugDisassembly`, which a
  processor implements to write its own instructions: the Alto's are words, written in ASM notation in octal, and an
  odd address is a byte. `AltoEmulatorIsa`'s address width is now 17 bits, the 64K words as bytes. The emulator's
  calls leave nothing on a stack, so none are followed (until phase 9). `AltoDebugTargetTests` checks stepping, the registers,
  disassembly and the reset stop. Next, 3f-3: Start Machine (launching `DebugMachines.Alto`, "alto"), the Desktop and
  the extension.
- **Phase 3f-3a, the debugger and the display panel** (2026-12-18): a launch names the machine `alto`, with up to two
  Diablo pack images in `disks` (drive 0 boots); the packs are read into memory, and what the Alto writes to them is
  not saved yet. The extension's launch configuration takes it, and its display panel takes the mouse, whose left,
  middle and right buttons are the Alto's red, yellow and blue (`alto/mouse`), with Ctrl+F12 as the boot button.
  `AltoDebugTargetTests` launch it through the debugger. Run and Debug, Start Machine and the Desktop list the
  machines of the host's catalog (`CatalogMachine`), which also names the machines projects target with their CPU; the
  Alto has no project CPU, so it joins them in 3f-3c, with the Desktop.
- **Phase 3f-3b, the drives as devices** (2026-12-18): the two Diablo drives are the machine's devices (`disk0`,
  `disk1`), so the Drives view and `retro/media` load, unload, write-protect and save packs, and the
  recovery journal keeps a changed one. A pack is a medium (`DiabloPack`, snapshot `alto-dsk`, `DiabloPackCodec` for
  `.dsk`): a write that changes a bit marks it changed. A write-protected pack keeps its bits, as the Diablo's write
  protect option "prevents writing by inhibiting Write Current" (81503-03, option 005); the Alto Hardware Manual
  shows no status bit for it, so the command completes as if written. Next, 3f-3c: the host's catalog, Start Machine,
  Run and Debug and the Desktop.
- **Phase 3f-3c, Start Machine and the Desktop** (2026-12-18): the host's catalog (`CatalogMachine`) lists `alto`
  with no project CPU (`Cpu` null): projects can't target it (`CatalogMachine.Targets` and the schema leave it out),
  and Start Machine (`programs: false`) offers the bare machine and a pack, not a source or binary. Run and Debug and
  the Desktop list it; the Desktop's keys (Return, BS, TAB, ESC, DEL), a Boot button (Ctrl+F12), the 606x808 screen
  in its shape, and a three-button mouse that steps a dot at a time (left, middle and right are red, yellow and blue,
  and a right click over the picture is the blue button, not the screen's menu).
- **Phase 3g, the boots against ContrAlto 2** (2026-12-22): the plans repository's runner has a `boot` mode that boots
  a pack on ContrAlto 2 from reset for 60 million cycles and writes what ROM0 ran, the disk transfers and seeks, and
  the screen. `AltoContraltoBootTests` (with `RETROCORE_ALTO_ORACLE` and `RETROCORE_ALTO_MEDIA`) boots the six
  Bitsavers packs and finds each screen the same point for point; the transfers and seeks the same in the same order,
  but for one; and the last three instructions of every run of eight microinstructions within a task that both ran
  (about 1,800 to 1,900 a pack) taking the same cycles. The machines don't run in step cycle for cycle, because their
  devices keep different time, and the documents decide for ours: a line is 224 cycles (section 4's 875 lines at 60
  fields a second), where ContrAlto's is about 234, and seeks take the hardware manual's figure 7's time. The one seek
  that differs is the operating system's try for cylinder 203, which the Model 31 lacks, made while the arm still
  moves: here the not ready latch, left set by its try for a missing drive 1, ends the command first, as the disk
  control board's sheets 11 and 15 have it. The boots also differ in a few branches: ContrAlto lets the disk word task
  run once after WDINHIB (section 6.1 has it keep the task from awakening), doesn't report the drive not ready during
  a seek (section 6.1's SWRNRDY), interrupts BITBLTs at other times, and has the Ethernet task. Checking the latch
  against sheet 16 found one fault here, fixed: once a ready drive is selected, a latch left set by the other wakes
  the disk sector task at once, not at the next sector. The runner gives ContrAlto host address 377B, which the Alto
  without an Ethernet board reads. Phase 3 is complete.
- **Phase 4a, the second drive, blank packs and the Diablo 44** (2026-12-22): `DiabloModel` has each drive's geometry
  and timing. The launch's `diabloModel` (Start Machine's and the Desktop's "Disk drives") picks two Model 31s or one
  Model 44, or follows the packs, whose size gives their model: a pack of the other model put in the empty drives changes
  them. The Model 44 has 406 cylinders a pack, figure 7's seek
  times and a bit clock from the board's 5,000 kHz crystal (sheet 14); its removable pack is drive 0 and its fixed one
  drive 1, under one arm, with nine track address lines and Logical Address Interlock past cylinder 407 (the Diablo
  *Series 40* manual, 81603, section 4.2, fetched from Bitsavers). New makes a blank pack for either. Xerox's CopyDisk,
  which goes on without the Ethernet when Swat is told to proceed, shows 203 or 406 cylinders, and copies the
  diagnostics pack from drive 0 onto a blank in drive 1 with every sector alike, on a Model 44 with formatted, empty
  sectors after the Model 31's to fill the pack (`AltoDiagnosticsTests.CopyDiskWritesABlankPack`). One thing the documents
  leave open: at figure 7's 25 ms a turn, a
  sector is 5,208 bit cells, too short for ROM0's write of one after the 86 µs that sheet 16's one-shot holds the word
  timing clear, and the drawings and the parts list give that one-shot the same parts for both drives. ContrAlto 2
  times both models as a Model 31, so it doesn't settle it. The sector here is 5,500 cells, a turn 26.4 ms. The fixed
  pack, always there on a real drive, is an image like any other, and the drive reads as not ready on that side without
  one.
- **Phase 4b, the Alto file system** (2026-12-22): `retrocore media`, the desktop's media window and everything else
  that reads volumes lists, extracts, adds, replaces, renames and deletes files on a pack of either model, and makes a
  new, formatted one (`media new pack.dsk alto`). It is the operating system manual's "Disks & Bfs", section 2
  (`AltoFileSystem`); the places of the fields, which the manual leaves to `AltoFileSys.D`, are what Xerox's own packs
  show, and every file on the six packs reads whole (`AltoVolumeTests.XeroxsPacksRead`). Free pages are found by their
  labels, as the manual asks, since the descriptor's bits are hints. The check on what is written is Xerox's own
  Scavenger, run on this Alto: "You have a beautiful disk!" for new packs of both models and a changed `bcpl.dsk`
  (`AltoVolumeTests.TheScavengerFindsNothingWrong` keeps the Model 31's). Files copied to a new pack don't make one
  that starts whole: the operating system keeps the disk addresses it was installed with, so a startable pack is a copy
  of one. Subdirectories aren't followed; none of the packs has one.
- **Phase 4c, the software** (2026-12-23): ContrAlto 2's runner has a third mode, `run`, that types and points by a
  script and keeps screens, and `AltoContraltoSoftwareTests` runs the same scripts here. All twelve sessions show
  ContrAlto's screens point for point: Bravo with typed text and a selection by mouse, Draw, Laurel, Sil, Neptune,
  Smalltalk-76, Smalltalk-72 (`3+4` gives 7), and the calculator, Othello, Pinball, SpaceWar and TI-55 of the games
  packs. Another 40 or so programs were run beside ContrAlto once and looked at; the games that move or pick at random
  can't be compared point for point. One difference is ContrAlto's: a field's first line has the last field's polarity
  there, and the first display control block's here, since DHT runs at the start of vertical retrace (section 4.2).
  BravoX, Chat, FTP, Maze and BattleShip stopped in Swat for want of a network interface, on both. Invaders ran on
  ContrAlto but waited here, where no Ethernet was fitted, for a packet it sends to post; the Mesa Chess on
  `allgames.dsk` waited too, probably for the same, as it has set up a packet's buffer that is never posted. One fault
  came out: a typed capital had SHIFT and its key go down together, and Bravo took the letter small, so
  `AltoKeyboard.Type` now puts SHIFT down first.
- **Phase 4d, ROM1** (2026-12-23): `Roms/AltoIIRom1.mu` is ROM1, the Mesa emulator, in Mu's language, and assembles to
  the dump's `XM51` PROMs bit for bit (`AltoRom1SourceTests`). Its statements are in routine order rather than address
  order, with the predefinitions that put each where the PROMs have it, and `AltoII.Constants.mu` holds the constant
  ROM for both ROMs. The byte codes' names and behavior are Xerox's *Mesa 6.0 Bytecodes*, *Mesa Processor Principles
  of Operation* and *Mesa 4.0 Microcode Update* (plans repo, `docs/mesa`); the routines were checked with the listing
  of version 41, and nothing of it was copied. Mu's symbol type 2, a defined address, now works as a goto, for ROM1's
  jumps into ROM0 and the RAM. ROM1 isn't the whole of Mesa: the double-precision codes, block transfers, RR and WR
  run in the control RAM, whose microcode RunMesa loads, and MUL, DIV, BITBLT and field cycles in ROM0. A code word's
  even byte, which runs first, is its right half. ContrAlto 2's ROM1 lacks a bit at 1022B, where BNDCK (the bounds
  check) returns: without it the difference never reaches L, so the dump's is right. The machine now has the 2K ROM
  unless the launch's `controlStore` (Start Machine's and the Desktop's "Microcode") says `1kRom` or `3kRam`.
  `AltoRom1MesaTests` run small programs of byte codes from Nova code's `JMPRAM` to STOP, and need no pack. With the
  packs, Laurel, which is written in Mesa, runs 955 of ROM1's 1,022 words on the way to its first screen, and the
  sessions of phase 4c match ContrAlto 2 with the 2K ROM. Othello is the exception, on both: it jumps to 1775B in its
  own RAM microcode, which the 2K ROM's board takes to ROM1 (8.4), so it needs the 1K ROM, and its session has it.
- **Phase 5a, the Ethernet board** (2026-12-23): `AltoEthernet` is the board of drawing 216323 at its 170 ns clock:
  the 16-word buffer and its write latch, the phase encoder run from its PROMs, the receiver's carrier, sync bit and
  silence rules, the 9401's CRC-16, the countdown and the wakeups. `AltoEthernetProms` builds the board's three PROMs
  (41, 42 and 49) bit for bit as the images kept with Salto. The scan of sheet 21 in `216323G_ENET.pdf` is faded;
  `AltoIIMaintSchem_1978.pdf` has a clean one on PDF page 205. ROM0's Ethernet task sends, receives, filters
  addresses, retries after collisions, listens under the transmitter and boots a Breath-of-Life packet on it
  (`AltoEthernetTests`). The cable carries whole packets, so stations can't collide on it, and a packet always arrives
  whole. `AltoUdpEther` is the cable over UDP, by multicast on the loopback interface (the launch's `ethernet` is
  `computer`) or broadcast on the local network (`network`), in ContrAlto 2's datagrams; without the option the board
  isn't fitted. Two machines running `MazeWar` from `allgames.dsk` find each other and play one game
  (`AltoMazeWarTests`). Not yet tried: Windows' and macOS's loopback multicast.
  One fault came out in the engine: a fetch after a store in the same reference read the word stored, not the other
  word of the pair (section 2.3's double-word store/fetch), so EBLOC's interrupts were lost. The memory address
  board's flip-flop a2b (`AIM.SIL-7`) toggles at each store or fetch of a reference, and the engine now does.
- **Phase 5b, the keyset and the software** (2026-12-23): the keyset is on Home and the arrow keys in VS Code and the
  Desktop (`alto/keyset`), which type nothing on it; Maze War's five keys turn around, turn left, go forward, turn
  right and back up. With the board fitted, two Altos copy a file with `FTP` (`AltoFtpTests`; the other Alto is
  `0#2#`, net 0 and host 2), Invaders plays, BravoX opens (it needs a 2K ROM), the Mesa Chess opens after about 10
  name lookups that no server answers, and BattleShip opens and waits for an opponent. LCM+L's IFS, run as a server in
  a network namespace of its own on Linux, boots an Alto with BS held: its Breath of Life packet starts the loader,
  which fetches `DMT.boot` over EFTP and runs it. It answers the OS's time request, and the Alto's `FTP` lists and
  retrieves its files (plans repo, `tools/ifs-server`). IFS takes only the datagrams sent from port 42424, so
  `AltoUdpEther` sends from the port that it listens on and knows its own datagrams by what is in them.
- **Phase 6a, the last PROMs** (2026-12-23): the memory address board's I/O decode (`AltoIoDecodeProms`: `MADR.A65`
  and `A64`) and encoded keyboard (`AltoEncodedKeyboardProms`: `A91` and `A90`), from drawing 216645B's sheets 7 and 13
  to 15, and the 3K RAM board's control (`AltoControlProms.BuildRamControl`: `3KCRAM.A37`), from drawing 217812E's
  sheet 8, each bit for bit its dump. The keyboard's codes are in no document; read from the dumps through the
  sheets, they follow the keyboard's columns. The machine keeps its own I/O map, which a test checks against the
  decode. The decode showed one difference: nothing puts MECR (177026B) on the bus, so a stored value can't be read
  back; it now reads 177777B, this machine's value for an address that no device answers.
- **Phase 6b, the Trident disks** (2026-12-23): `TridentController` is the TriCon board of drawing 216468J (sheets 7
  to 17) with the multiplexer of drawing 216621, a word at a time, for up to eight T-80 and T-300 drives, each the
  model its pack needs. The launch's `tridentDrives` or `hardDisks` fits it. Its two tasks, 3 and 17B, run microcode
  that programs load in the control RAM, and are RAM-related (the hardware manual's 8.1). The board's PROMs have no
  dump: the block delays come from the "words lost" in Bates's manual (section 5), of which a write's are certain and
  a read's, which the manual doesn't give, are only short enough to start in the preamble. Sheet 16's decoder has its
  outputs' names in another order from its pins; the pins are right, as Xerox's microcode shows: a control word's bits
  1-3 are 1 for the control lines, 3 for a head, 5 for a cylinder and 7 for a drive. Packs are ContrAlto's `.dsk80` and
  `.dsk300` images, in sector order from the index pulse; a header's sector number is one less than its place, as the
  controller's count is of the next sector. A sector in another format is kept in memory but has no place in an image.
  Tested with `TRIEX` and `TFU` from `diags.dsk` (`AltoTridentSoftwareTests`): they format a blank pack, make a file
  system, copy a file both ways and correct a bad bit from the controller's remainders. The manual's correction
  equation (section 6) comes out 2,047 bits short with the remainders as sheet 15 gives them; `TFU` corrects the right
  bit from them all the same. `TFU` lists ContrAlto's Spruce server's T-300 pack with the screen that ContrAlto 2
  shows, point for point. Both programs want the Ethernet board fitted. The drives' spin-up time, and where bad data
  would read better with the heads off the track's center, aren't modeled.
- **Phase 6c, the Orbit and the Dover** (2026-12-23): `AltoOrbit` is the image generator, `RosAdapter` the raster
  output scanner's adapter on its cable and `DoverPrinter` the printing engine, all from Sproull's *Programmer's Guide
  to Orbit, the ROS Adapter, and the Dover Printer* (April 14, 1978); no schematics are known. The launch's
  `doverPrinter` fits them. Its task is 1, RAM-related, with microcode that programs load. The board's FIFO never
  fills here, as the guide doesn't give its length or speed. A page goes from the band buffers through the adapter's
  scan-line timing to the sheet under the beam, so margins and resolution are what the program's settings make them,
  and into a PDF (`PdfPageWriter`), an incremental update a page. The adapter's page sync delay counts groups of four
  lines, as its first version does, which the `Orbit` program knows by the printer's serial number. Where the paper
  lies and the scan's length are not the guide's typical ones but those that center Spruce's `Align.Press` and make
  its arms 5 inches with the settings Spruce has as it comes.
  Tested with `OrbitTest` from `diags.dsk`, whose board and adapter tests find no errors (its test 3 wants jumpers on
  the cable, and isn't run), and with `Orbit`, which prints a text file (`AltoOrbitSoftwareTests`; both want the
  Ethernet board). Spruce 11.2, Xerox's print server, prints Press files: put `Sprint.Run`, `Spruce.Run` and
  `Spruce.Errors` on a pack, run `Sprint` and then `Spruce/I`, choose the Trident for the fonts, spool and bands files
  of ContrAlto's Spruce server's T-300 pack, wait for each (the fonts file takes a minute or two of the Alto's time),
  and `Spruce print align.press` prints a title page and the page.
  Spruce brought out a fault in the engine: its microcode stores in cycle 8 of a memory reference, which the manual
  forbids (section 2.3). The memory address board's write pulse is over by then (`AIM.SIL-7`), so nothing may change,
  but the engine stored into the pair's other word, and Spruce ran into it on its title page.
- **Phase 6d, the 3K RAM and the boot's keys** (2026-12-23): with `controlStore` `3kRam` the software needed no fixes. The
  twelve sessions compared with ContrAlto 2 show the same screens (`AltoContraltoSoftwareTests` keeps Laurel's as a
  test), BravoX and the Mesa Chess start, and `MadTest` completes a pass. RunMesa finds the configuration by itself and
  puts Mesa's microcode in RAM1, where the 1K configuration has it in RAM0 and the 2K one in ROM1.
  The launch's `bootKeys` holds keys each time the boot button is pressed, until the program has read them: the
  microcode for a disk boot, and for a boot from the Ethernet the loader that the boot server sends, which reads the
  second keyboard word for its file's number. Checked with IFS: BS loads its file 0, and BS with `'` file 10B, the
  network's Executive in the usual order.
- **Phase 7a, the Alto I** (2026-12-23): the launch's `model` `alto1` (Start Machine's and the Desktop's "Xerox Alto I")
  is an Alto I with 64K words, 1K of ROM and 1K of control RAM, from section 2.3 and the schematics
  (`AltoI_Schematics.pdf` in the plans repo, whose pages 65 to 71 are the memory interface). `AltoIRom0.mu` is its ROM0,
  version 23, byte-identical: 894 of its words are the Alto II's at other addresses. The rest are for the store in
  cycle 5, the clock's place in R37, and the traps where the Alto II has its own instructions, and a task 6 that
  nothing here wakes: it moves words between a device and a list of blocks at 520B, like the disk's. No document
  describes it; appendix J gives tasks 5 and 6 to a tape controller, but that one's list is at 622B. `VERS` reads an
  unprogrammed location of the constant ROM for its ones. The memory waits for cycle 5 to store as well as to fetch,
  and keeps nothing: a fetch after cycle 6 from an even address reads 0, as does an I/O address that nothing answers.
  The refresh task's microcode never blocks; the refresh cycle ends its wakeup (sheet 65). `DP14`, the dispatch on IR,
  follows section 3.4's table where the Alto II's doesn't; Xerox's `MadTest` calls it "new" and the Alto II's "old",
  and completes a pass on both (by hand on the Alto I). The Alto I's boots of two packs match ContrAlto 2's as the Alto
  II's do, but for one thing: ContrAlto's takes the next `MAR<-` in cycle 7 of a reference, where the schematic makes
  it wait in cycles 3 and 4 only and section 2.3 has an example with it in cycle 6. Bravo, Pinball and Smalltalk-72
  show ContrAlto's screens, and `FTP` copies a file from an Alto I to an Alto II.
- **Phase 7b, the music hardware** (2026-12-23): `AltoAudio` is a digital-to-analog converter at 177776B and an organ
  keyboard at 177140B-177157B, which the launch's `musicHardware` fits. The hardware manual (its list of I/O addresses)
  and *Reserved Alto Memory Locations* (January 1975) give only the addresses, and no schematic of either is known, so
  the converter does what the Smalltalk-72 music system, the one program for it here, needs: it holds each 16-bit word
  stored until the next, as a level around 100000B. The keyboard has no key held; which bits are keys, and that they
  read 0 while held, is from ContrAlto 2's `OrganKeyboard.cs`. Nothing plays without the keyboard, as the system takes
  the Alto I's 0 for keys held.
  The system's microcode, `EIGHTFOLD.WAVE`, replaces the memory refresh task's in the control RAM and stores a word
  every second scan line, 13,128 a second (a comment in it that ContrAlto's source quotes has 240 in 18 ms, 13,333).
  To play `hh` from ContrAlto's `music.dsk` on an Alto I with the Ethernet board, whose `SIO` the microcode's loader
  boots with: give the Executive a date, such as `12/22 1200`, then `@hh@`, and when the Executive is back
  `resume hh.sv2` (the boot loses the command file's own), and to Smalltalk `hh p` and Line Feed. The first 2,712 words
  are those that ContrAlto 2's converter gets, but for a leftover word among the first eight (`AltoAudioTests` checks
  2,600); then a
  loudness change, made 60 times a second, falls at another sample, as the two machines' speeds differ.
- **Phase 8, Mesa's byte codes in the debugger** (2026-12-23): on an Alto with ROM1, Mesa is a processor beside the
  emulated instruction set, with the thread **Mesa** (`MesaDebugProcessor`). ROM1 starts each byte code at one of four
  microinstructions (`AltoMesaStarts`), which are the instruction boundaries to break at and step to. `MesaByteCodes`
  names and decodes the codes from *Mesa 6.0 Bytecodes* and *Mesa 4.0 Microcode Update*. The registers are the
  processor's in *Mesa Processor Principles of Operation*: PC, the local and global frames, the code segment, the
  evaluation stack and the wakeup disable counter. The call stack is the local frames' return links, so it is there
  whether the calls were seen or not; a caller whose call wasn't seen shows where it goes on. A step over or out waits
  for the procedure to return, though another process may run meanwhile. The `mesa` bank has the four banks of memory
  as the byte codes run, a word's right half first; its addresses are 19 bits, or 17 with
  one memory bank, where every other bank's are 16.
  A `NOOP` at an odd byte is padding, which ROM1 passes without starting it, so it is never stopped at. PC can't be set,
  as ROM1 has fetched the code by the time it starts it. Two things in Laurel weren't as the documents have them: the
  microcode takes `LADRB`'s and `GADRB`'s operand from the next byte, though the memo calls them aligned, and the long
  pointers' `RBL`, `WBL` and `BLTL` aren't in the documents' table.
  `MesaDebugProcessorTests` steps small programs and needs no pack. `MesaSoftwareTests` follows the first 400,000 byte
  codes of Laurel and of the Mesa Chess: each goes on where the decoder says, and each return lands where the caller's
  frame says.
- **Phase 9, the emulated instructions' call stack** (2026-12-23): `AltoCallStack` follows `JSR`, `JSRII`, `JSRIS` and
  the interrupts, which leave nothing on a stack, so the main thread shows a BCPL procedure's callers with their
  registers and steps over and out of it. A frame ends when a jump lands at its return address or up to four words past
  it, since BCPL returns past the count of the call's arguments (*Alto Operating System Reference Manual*, section 4.8);
  AC2, the BCPL stack frame, tells one call from another. Its remarks say what in BCPL's code is no call, a `JSR` over
  a string and the runtime's vectors in page 0, and which programs in assembly it gets wrong. A program that starts another without returning leaves its frames below
  the new one's, as the Executive does for Bravo.
  `AltoCallStackTests` has small programs and the debugger's steps. `AltoCallStackSoftwareTests` checks each
  procedure return against the BCPL frames in memory, from the Executive's prompt through the first screens of Bravo and
  Pinball. The operating system makes its own first frame before that, without a call.
- **Phase 10, building BCPL programs** (2026-12-23): `retrocore bcpl` compiles and loads sources from the host with
  `BCPL.RUN` and `BLDR.RUN` on an emulated Alto, and writes a pack with the program ([the guide](../AltoBcpl.md)). The
  Executive runs what `Rem.Cm` has when it starts, so the commands need no typing. They have finished when the keys typed
  ahead are taken from the operating system's keyboard buffer, whose place word 176777B and `Sys.Bk`'s `OsBuffer` give.
  A small program takes the Alto about 45 seconds, most of them the loader's.
  The compiler loops for good on some tiny valid sources, such as twenty statics and `let Main() be return`; ContrAlto
  2 does the same with it, so the fault is the compiler's. In 24 small sources tried, it looped on just those that have
  names they don't use and use fewer than two, an external procedure counting as used.
  `BcplCommandTests` builds a program of two sources and runs it, and checks the errors' lines, with Bitsavers'
  `tdisk4.dsk`.
- **Phase 11, the load map's names** (2026-12-23): a launch's `debugFile` can be a BCPL program's load map (`.BS`),
  whose procedures, labels and variables the breakpoints, call stack, disassembly and memory view then name
  (`BcplMapModule`). Other programs use the same memory, so a name applies while its static has the place the loader
  gave it. The operating system's `BITBLT` as `tdisk4.dsk` boots takes 1.8 million cycles, past the most the debugger
  gave an instruction, so a launch with that pack stopped with an error; it now has 16 million.
- **Phase 12, BCPL from a launch** (2026-12-23): a launch's `bcpl` lists a program's files, which it builds with the
  tools on the first pack in `disks` (`BcplLaunch`). It then boots a copy of the pack, in no file, until the program's
  first procedure, as a launch of an Atari ST `executable` does.
- **Phase 13, assembly in BCPL programs** (2026-12-23): `retrocore bcpl` and a launch's `bcpl` take `.asm` sources, which
  `ASM.RUN` assembles as *Alto Subsystems* (October 1979) describes it. Its errors have their file and line. The loader
  starts a program at the second word of its first file's code, whether or not a label is there (checked with a program
  whose first word stops it), so an assembly source, whose second word can be anything, isn't taken as the first file.
  The load map calls assembly's names labels, and the debugger takes those of a file with no procedure as it does
  procedures.
- **Phase 14, BCPL's source lines in the debugger** (2026-12-23): a launch's build has the compiler list its code
  (`BCPL/F/A`), after each source line the words made for it. The lines have no numbers, so `BcplListing` finds each in
  the source as the compiler reads it, with the files it gets in their places, and `BcplMapModule` puts them at the load
  map's addresses. Code that has no line, at the end of a loop or a switch, is known by the labels that the lines before
  jump to, and a procedure's return goes to its closing bracket.
- **Phase 15, BCPL's local variables** (2026-12-23): the listing of phase 14 names each variable's place in the stack
  frame where the code uses it, so `BcplProcedure` tells which are in use at an address, and `IDebugModule.Locals` gives
  them for a call, from its AC2, to the Variables view and the debugger's expressions.
- **Phase 16, assembly's source lines in the debugger** (2026-12-23): the assembler's listing (`ASM/L`) has each line's
  number and its first word's place, in the region that `.nrel`, `.srel` or `.zrel` begins. `AltoAssemblyListing` reads
  the lines of the code's region, through the files that a source takes with `.get`.
- **Phase 17, Mesa in the control RAM in the debugger** (2026-12-23): an Alto without ROM1 gets Mesa's microcode in the
  control RAM from RunMesa, and the debugger now follows it there too, on the Alto I and the Alto II. The microcode that
  Laurel and the Mesa Chess bring for the 1K RAM and the 3K one starts byte codes with the same four microinstructions
  as ROM1, two of them at the same addresses, so `AltoMesaStarts` tells a start by the microinstruction itself. The one
  for the 1K RAM never uses the second memory bank (it has no `XMAR_`), so there Mesa's code is in the primary bank,
  whatever the bank register's other bank is. `MesaSoftwareTests` follows 400,000 of Laurel's byte codes with each control store.
