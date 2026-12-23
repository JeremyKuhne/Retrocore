# Backlog: the 68000 Atari computers (ST, Mega ST, STacy, STE, Mega STE and ST Book)

Status: **planned and started 2026-12-22.** Phase 1's chips are built, and phase 2's ST runs TOS to the desktop in the
debugger, the extension and the Desktop ([guide](../AtariST.md)), as phase 3's Mega ST, with hard disks, phase 5's STE
and phase 6's Mega STE and STacy do. The ST Book waits for a dump of its ROM. The proposed decisions below go ahead as
written unless Jeremy changes them; each phase ends in a review.

The Atari 520ST (1985) is an 8 MHz 68000 with 512 KB of memory, a 192 KB ROM holding TOS (the GEM desktop on a GEMDOS,
BIOS and XBIOS), a bitmap of 320 × 200 in 16 colors, 640 × 200 in 4 or 640 × 400 in black and white read from main
memory, a floppy and hard disk DMA channel, MIDI ports, and four custom chips (GLUE, the memory controller, the Shifter
and the DMA chip) that hold it together [1] [27]. Atari kept that design for seven years and extended it:

| Machine | Year | What it adds |
| --- | --- | --- |
| 520ST, 1040ST | 1985-86 | The base machine, with 512 KB or 1 MB; the 1040ST has a floppy drive inside [27]. Early 520STs have a 16 KB boot ROM and load TOS from disk [27]. |
| Mega ST 2, 4 | 1987 | 2 or 4 MB, the blitter, a battery-backed clock, a separate keyboard and an internal expansion bus [28] [35]. |
| STacy | 1989 | A portable ST: a 640 × 400 LCD, a trackball, an optional hard disk [33] [35]. |
| 520STE, 1040STE | 1989 | 4,096 colors, hardware scrolling, stereo sampled sound with a tone control, two more controller ports, the blitter, a 256 KB ROM [22] [30]. |
| Mega STE | 1991 | The STE at 8 or 16 MHz with a cache, a coprocessor socket, a clock, a Z8530 for more serial ports and LocalTalk, a VME slot, an inside hard disk [25] [31] [35]. |
| ST Book | 1991 | A notebook, compatible with the STE except as [34] says: an MC68HC000, 1 or 4 MB, a 640 × 400 LCD, the blitter, an IDE disk and no floppy drive inside [34] [36]. |

The TT030 and Falcon030 continue the family with a 68030, which Retrocore has no core for; they are left for
[later](#8-later). The years are general knowledge, not checked against the documents, and set no behavior.

Retrocore already has much of what this needs. The 68000 core is complete and conforms to the SingleStepTests suite,
and the Lisa and the Macintosh brought its debugger, its call stack and its operating-system trap names. The chips
library has the 6850, the AY-3-8910 (the YM2149's relation), Western Digital's floppy controllers, the Z8530 and a SCSI
hard disk; the 6801 that the keyboard's processor extends is a complete microcomputer. What is new is Atari's custom
chips and their timing, the 68901, the blitter, the STE's sound, and the machines themselves.

The goal is the same level of support as the other machines':

- each machine above running Atari's own TOS to the desktop, in every video mode the machine has;
- the keyboard, mouse, joysticks, MIDI, serial and printer ports, the clock, sound, cartridges, floppy disks that save,
  and hard disks;
- timing close enough that programs which change the palette or the video address in the middle of a line, and the
  usual border tricks, look as they do on the machine;
- the debugger at the 68000's level with the names of TOS's calls and system variables, the extension, Start Machine
  and the Desktop;
- the machines designed from Atari's documentation, with other emulators run only as oracles to compare against.

## How it is designed

The project's standing rule: implement from documentation first, not by porting.

1. **The documents come first.** Each part is designed, and its tests written, from Atari's specifications, manuals and
   schematics and the chip makers' data sheets, listed below, and from the ROM dumps' behavior. The design records
   which document each behavior comes from, as this plan does with numbered citations. Where the documents leave a
   question open, it is listed in phase 0, to be answered from them or taken to Jeremy before going further.
2. **Permissive emulator code comes only afterwards.** Once a part is designed and its tests exist, permissively
   licensed code for that part may be read to check it or to settle what the documents leave open. MAME's files whose
   own license lines were checked and say BSD-3-Clause: `atari/atarist.cpp`, `atarist_v.cpp`, `stkbd.cpp`, `stmmu.cpp`
   and `stvideo.cpp`; `machine/mc68901.cpp`, `rp5c15.cpp` and `wd_fdc.cpp`; `sound/lmc1992.cpp` and `ay8910.cpp`;
   `m6800/m6801.cpp`; `formats/st_dsk.cpp` and `pasti_dsk.cpp`; `bus/st/stcart.cpp` and `replay.cpp`. Any other file,
   the blitter's among them, is checked the same way before it is opened. What such code teaches beyond the documents,
   and the implementation uses, is credited: a THIRD-PARTY-NOTICES entry and a remark on the class. Nothing is ported
   or translated.
3. **Copyleft code is never read.** Hatari, EmuTOS and any other GPL, AGPL or LGPL source are not opened, and nothing
   is taken from them. A source with no license, or one that can't be determined, is treated as copyleft. A program for
   the ST that measures the hardware may be run whatever its license.
4. **Oracles are compared by behavior.** MAME and Hatari run as separate programs that produce traces, screens and
   sound to compare against. Where one differs from the documents, the documents decide, and the plan records what each
   says.

### The documents

In the private `plans` repository's `RetroCore/assets/docs/atarist` unless noted, fetched 2026-12-22; its `README.txt`
gives each one's source, size and hash. The text beside each scan is OCR, so each number taken from it is checked
against the scan.

The ST:

1. `st-hardware-spec-1986-01-07`: *Engineering Hardware Specification of the Atari ST Computer System* (Atari, 7
   January 1986): the main reference, with the memory, I/O and interrupt maps (sections 8-10).
2. `st-hardware-spec-1985-01-24` and `devkit-2-hardware-documentation-1985`: its earlier forms.
3. `devkit-4-ikbd-internals-1985` and `ikbd-protocol-1985-02-26`: the intelligent keyboard's scan codes, commands and
   reports (Atari, 1985).
4. `devkit-3-fd1772-1985`, `interfacing-wd1772` and `wd1770-1772-spec`: the floppy controller and its use through the
   DMA chip.
5. `acsi-application-notes-1985-09-27`: the hard disk bus.
6. `giaccess-sound-chip-1990-03-07`: the sound chip's shared use.
7. `monitor-summary-specifications-1986-05-14` and `sm124-schematic-1986`: the monitors' scan rates and timing.
8. `128k-rom-cartridge-schematics-1987-03-29`: the cartridge port.

TOS and GEM:

9. `hitchhikers-guide-bios-1990-03-05` and `-1985-06-26`: *A Hitchhiker's Guide to the BIOS* (Atari): BIOS and XBIOS
   calls, system variables, startup, boot sectors, cartridges.
10. `gemdos-reference-manual-1990-03-07` and `pexec-cookbook-1991-09-06`: GEMDOS and its program loader (Atari).
11. `gem-programmers-guide-vdi-1989-01`: *GEM Programmer's Guide* volume 1, the VDI (Digital Research).
12. `gem-programmers-guide-aes-1989-01`: volume 2, the AES.
13. `salad-line-a-1987-12-17`: the Line-A calls and their variables (Atari).
14. `ahdi-3.00-release-notes-1989-05-04`: Atari's hard disk driver and its partitions.
15. `rainbow-tos-release-notes-1991-03-05`: TOS 1.04.
16. `ste-tos-release-notes-1990-01-12`: the STE's TOS and the cookie jar.
17. `hard-disk-file-systems-guerin-2014` (third party, a secondary source): partitions, FAT sizes and TOS's limits.

The chips:

18. `mk68901-1982-12` and `mk68901-sgs-thomson-1988-12`: the 68901 (Mostek, SGS-Thomson).
19. `ym2149-1992`: the YM2149 (Yamaha).
20. `rp5c15-1995-06`: the clock (Ricoh).
21. `hd6301-hd6303-handbook-1989`: the keyboard's HD6301V1 (Hitachi; text only, the scan is at the README's URL).
22. `ste-developer-addendum-1989-05-25`: the STE's palette, scrolling, DMA sound, Microwire, controllers and clocks
    (Atari).
23. `blitter-users-manual-1987-06-17` and `-1990-01-25`: *User Manual for the Atari ST Bit-Block Transfer Processor*.
24. In `docs/macintosh`: `z8530-scc-technical-manual-1986-09`. In `docs/m68000`: Motorola's 68000 manual. In
    `docs/scsi`: ANSI X3.131-1986.

The boards:

25. `vme-expansion-tt-megaste-1991-07-19`: the VME slot (Atari).
26. `520st-schematics-1985` (January and February 1985; no text).
27. `520st-1040st-service-manual`: theory of operation, the diagnostic cartridge's tests, schematics.
28. `megast-schematic-1987-02-19`.
29. `ste-schematic-rev-a-1989-10-03`.
30. `ste-field-service-manual-rev-a`.
31. `megaste-schematic-rev-2-1990-04-25`, 11 sheets.
32. `megaste-16mhz-lockup-techinfo-104-fr`: a Mega STE fault at 16 MHz (Atari Benelux, in French).
33. `stacy-schematics`.
34. `stbook-hardware-spec-1992-09-10`: *STBook Hardware Specification* (Atari).
35. `atari-compendium-1992` (Scott Sanders; a secondary source): the models, every call, and a memory map of every
    model (appendix B).
36. `stbook-schematic-rev-7-1992-03-18` (no text).
37. `st-internals-abacus-3rd-ed` (1986; a secondary source): it holds a commented BIOS listing, used for facts and
    names and not for its text.
38. `megafile-30-60-service-manual`: Atari's ACSI hard disks.
39. For later: `tt030-hardware-reference-1990-06`, `tt030-schematic-1990-08-08` and
    `falcon030-developer-documentation-1992-10-01`.
40. `pasti-stx-format-guerin-2014-01`: *Pasti File Documentation*, version 0.5, on the STX format, from files.

Not found (searched December 2026: archive.org and Bitsavers): National's LMC1992 data sheet, a hardware specification
of the Mega STE or the STacy, and any Atari document giving the custom chips' internal timing, which the [timing
questions](#0-fixtures-and-references) depend on.

## The hardware

From the documents above, cited by number.

| Part | What it is |
| --- | --- |
| CPU | A 68000 at 8 MHz [1], divided from the board's 32 MHz crystal: 32.0424 MHz on the ST [27], 32.215905 MHz on an NTSC and 32.084988 MHz on a PAL STE [22]. The Mega STE switches between 8 MHz, 16 MHz, and 16 MHz with its cache, at `$FF8E21` [35]. |
| Memory map | RAM from 0, its first 8 bytes reading as the ROM's (the reset vectors); the cartridge's 128 KB at `$FA0000`-`$FBFFFF`; the 192 KB ROM at `$FC0000` (`$E00000`, 256 KB, on the STE [30]; the ST Book gives its ROM 512 KB there, though its parts list has 256 KB [34]); I/O space from `$FF0000`, its registers from `$FF8000` [1 §8-9]. The first 2 KB and the I/O space are the supervisor's alone [1 §8]. |
| Bus errors | A user access to the supervisor's areas, a write to ROM, an access to a reserved I/O address, a byte write to a word register, and a cycle nobody answers within 64 clocks (8 µs) [1] [27] [30]. |
| RAM | One or two banks of 128 KB, 512 KB or 2 MB, set in `$FF8001`. The ROM finds the sizes by writing a pattern and looking for its repeats, by an algorithm the specification gives, so a bank set to the wrong size has to repeat as the hardware's does [1 §2.2]. The processor's cycles interleave with the video's [1]. The ST Book is always set to 2 MB and 2 MB, and its 1 MB repeats [34]. |
| Interrupts | GLUE gives level 2 to horizontal and level 4 to vertical blanking, both autovectored, and level 6 to the 68901, which gives its own vector; only IPL1 and IPL2 are used on the ST [1 §10] [27]. The ST Book adds level 3 on its expansion bus and a power failure at level 7 [34], and the Mega STE masks the VME slot's levels in its system control unit [25] [35]. |
| 68901 (MFP) | Sixteen interrupts, four timers and a serial port at `$FFFA01`-`$FFFA2F`, odd addresses, its timers on 2.4576 MHz. Its inputs, 7 to 0: monochrome monitor, RI, disk, the two 6850s, blitter done, CTS, DCD and the printer's BUSY. Timer B counts display lines, C is TOS's 200 Hz tick, D makes the serial port's clock, and A counts sampled-sound ends on the STE [1 §10] [30]. On the ST Book, input 7 is the power alarms [34]. |
| Video | The Shifter takes 1, 2 or 4 interleaved planes a word at a time and looks up 16 palette registers of 3 bits a gun at `$FF8240`; color 0 is the border, and in monochrome its bit 0 inverts [1 §3]. The base address is on 256-byte boundaries at `$FF8201/03`, the running address reads at `$FF8205/07/09`, `$FF820A` picks 50 or 60 Hz and external sync, `$FF8260` the mode [1 §9]. A monochrome monitor runs at 35.7 kHz and 71.2 Hz on 32 MHz dots, a color one at 15.75 kHz and 60 Hz on 16 MHz dots [7]. |
| DMA and disks | One channel with a 32-byte FIFO, shared by the WD1772 and the hard disk port: data and registers through `$FF8604`, mode and status at `$FF8606`, the address at `$FF8609/0B/0D`, loaded low, middle, high, and a count of 512-byte sectors [1 §2.3, §5.6, App. C]. The drive and side selects are the sound chip's port A [1]. ACSI takes six-byte commands like SCSI's, from up to eight targets [1] [5]. |
| Sound | A YM2149 at 2 MHz, at `$FF8800/02`; port A also has the drive selects, RTS, DTR, the printer's strobe and a spare output, port B the printer's data [1 §9]. Its envelope has 32 steps, twice the AY-3-8910's [19]. |
| Keyboard | A 1 MHz HD6301V1 with its own 4 KB ROM scans the keys, mouse and joysticks, keeps a clock, and talks to a 6850 at 7,812.5 baud; programs can load code into it [1 §5.1] [3]. |
| MIDI | A second 6850 at 31,250 baud. Both 6850s are at `$FFFC00`-`$FFFC06`, clocked at 500 kHz, and share one 68901 input [1]. |
| Blitter | At `$FF8A00`-`$FF8A3D`: 16 words of halftone pattern, source and destination increments and addresses, three end masks, counts, 16 logic operations, skew. It and the processor take the bus in turns of 64 bus cycles, or in HOG mode it keeps the bus until it is done [23]. |
| Clock | An RP5C15 at `$FFFC21`-`$FFFC3F` with a battery, on the Mega ST, STacy, Mega STE and ST Book [20] [31] [33] [34] [35]. |
| STE video | The palette's fourth bit is above the other three, so ST programs look the same; the running address can be written; the base has a low byte (`$FF820D`); `$FF820F` adds words to each line and `$FF8265` delays the start by pixels [22]. |
| STE sound | 8-bit samples, mono or stereo, read by DMA during horizontal blanking at about 6.25, 12.5, 25 or 50 kHz, from addresses double-buffered at `$FF8900`-`$FF8921`, through filters and an LMC1992 volume and tone chip on a Microwire port at `$FF8922/24` [22] [30]. |
| STE controllers | Two more ports for joysticks, paddles and a light gun at `$FF9200`-`$FF9223` [22]. |
| Mega STE | A cache of two 8K × 8 memories, with its tags in two more and its logic in PALs [31]; a 68881 socket; an 85C30 SCC at `$FF8C81`-`$FF8C87`; a system control unit at `$FF8E01`-`$FF8E0F`; the VME slot at `$A00000`-`$DEFFFF` (24-bit addresses) and `$DF0000`-`$DFFFFF` (16-bit) [25] [35]. |
| Portables | The STacy is an ST with the clock and no blitter [33], and its `$FF827E` turns its LCD and backlight off [35]. The ST Book has monochrome only, held by an LCD controller with its own memory so that video can stop to save power; an IDE disk at `$F00000`; and power control at `$FF827E` [34]. |

### The ROM sets

None may be committed to Retrocore. MAME 0.289 lists all but TOS 2.02 for its `st`, `megast`, `ste` and `megaste`
machines, with national versions beside them; phase 0 fetches the dumps, looks for 2.02's, and records each file's name
and hashes. [35] gives the versions the Mega ST (1.02), STacy (1.04), STE (1.06), Mega STE and ST Book shipped with,
and [30]'s parts list the STE's 1.62; the other pairings are MAME's.

| ROM | Size | Machines | CRC-32 (MAME's) |
| --- | --- | --- | --- |
| Boot ROM (`tos099`) | 16 KB | the first 520STs, with TOS on disk | `cee3c664` |
| TOS 1.00 | 192 KB | 520ST, 1040ST | `d331af30` |
| TOS 1.02 | 192 KB | ST, Mega ST | `d3c32283` |
| TOS 1.04 | 192 KB | ST, Mega ST, STacy | `90f4fbff` |
| TOS 1.06, 1.62 | 256 KB | STE | `a2e25337`, `1c1a4eba` |
| TOS 2.02, 2.05, 2.06 | 256 KB | Mega STE; 2.06 also on the STE in MAME, and in a version of its own, not found, on the ST Book | 2.05: `befac3ab` and `ea2a136d` (two chips); 2.06: `3f2f840f`; 2.02: not in MAME |
| Keyboard (`keyboard.u1`) | 4 KB | all but the ST Book, whose keyboard is phase 0's question | `0296915d` |

## Proposed decisions

1. **The 68000 machines now, the 68030 ones later.** The TT030 and Falcon030 need a 68030 core with its caches and MMU,
   and the Falcon a 56001 signal processor too. Each is a project of its own; nothing here blocks them.
2. **One machine project for all six**, `Retrocore.Machines.AtariST` (`Retrocore.Machines.Atari` is the 8-bit line's),
   with machine ids `atarist` (a 520ST or 1040ST by its memory option), `megast`, `stacy`, `atariste`, `megaste` and
   `stbook`. A model record carries what differs: the memory, the ROM's place and size, the blitter, the clock, the
   STE's video and sound, the Mega STE's speed. The ST is built first: it has the least hardware and the best
   documentation.
3. **One clock drives the video, the memory and the processor.** `StGlue` (the counters, sync, display enable,
   interrupts and bus errors), `StMemoryController` (the banks, the video, DMA and sound addresses) and `StShifter` are
   separate classes, as the chips are, because programs reach the screen by the way they interact. They advance on the
   board's clock, and the bus holds each processor cycle for its slot through the signalled bus's wait clocks. Drawing
   is by the word fetched and the register as it stands then, never by the line. The STE's GSTMCU and GSTShifter are
   the same classes with their additions.
4. **Shared chips go in `Retrocore.Machines.Chips`:** a new `Mk68901`, `Rp5c15` and `Lmc1992`; the YM2149 as a model of
   `Ay38910`, with its 32-step envelope; the WD1772 as a model of `WesternDigitalFloppyDiskController`, with its step
   rates and its motor-on and spin-up status. The blitter and the DMA chip are Atari's and stay in the machine project.
5. **The keyboard runs its own firmware.** Programs load their own code into the keyboard's processor, which a model of
   the protocol can't run. So `Retrocore.Cpu.M6800` gains the HD6301V1: its added instructions, its illegal-instruction
   trap and its own cycle counts [21], and `M6801Microcomputer`, whose ports, timer and serial interface it shares,
   takes its 4 KB ROM at `$F000`.
6. **The debugger learns TOS.** `TRAP #1`, `#2`, `#13` and `#14` and the Line-A words disassemble with the names of
   their GEMDOS, GEM, BIOS, XBIOS and Line-A calls, and the call stack steps through them [9]-[13]. A Line-A word holds
   its call's number, as a Macintosh trap does. After a `TRAP`, a GEMDOS, BIOS or XBIOS call's number is the first word
   on the stack, so the disassembler looks for the instruction that pushed it and a stopped machine reads it; GEM's is
   in registers and a parameter block. The system variables get names in an SDK include. The keyboard's 6301 is a
   thread of its own, as the Adam's 6801s are.
7. **ROMs outside the repository, sources last.** Tests that need TOS read it from `RETROCORE_ATARIST_ROMS`, by default
   `<cache>\atarist-roms\extract`, and are Inconclusive without it; hardware tests use programs written here.
   Byte-identical SDK sources start with the keyboard's 4 KB ROM and the 16 KB boot ROM, which are small. TOS
   itself, 192 KB and up of mostly compiled C, is the last and largest piece, and whether to do it is asked then.
8. **Media.** Floppies as `.ST` (plain sectors) and `.MSA` (compressed) images first, then `.STX` for protected disks
   if its format can be found documented apart from copyleft code. Hard disks are plain block images with Atari's
   partitions, as ACSI targets. A FAT12 and FAT16 volume reader lists and extracts files, and any later MS-DOS machine
   can use it. MAME's `st_flop` and `st_cart` software lists name the dumps.

## Shape in the code base

A new machine project, `Retrocore.Machines.AtariST`, with `StMachine`, `StModel`, `StBus`, `StGlue`,
`StMemoryController`, `StShifter`, `StDma`, `StBlitter`, `StKeyboard`, `StAudio` and `AcsiHostAdapter`, the STE's
`StSampledSound`, `StMicrowire`, `Lmc1992` and `StControllerPorts`, then `MegaSteCache` and `MegaSteControlUnit`, and
`StBookIde`; `StDebugTarget` and `StTraps` in `Retrocore.Hosting`; the chips of decision 4; and the image formats and
FAT volumes in `Retrocore.Media`.

What it reuses:

- **The 68000 core** with its signalled bus: bus errors, autovectored and vectored interrupt acknowledges, wait clocks.
- **`Acia6850`** twice, **`Ay38910`** (its ports exist), **`WesternDigitalFloppyDiskController`** and `FloppyDrive`,
  **`Scc8530`** and `SccSerialPort` for the Mega STE.
- **`M6801Microcomputer`** under the keyboard, and its debugger work from the Adam.
- **The Lisa's and Macintosh's debugger:** 24-bit memory views, `M68000Stepper`, `M68000CallStack` and the trap naming
  of `MacTraps`.
- **`ScsiHardDisk`'s** command handling, where ACSI's six-byte commands are the same.
- **The device model, extension and Desktop**, unchanged in shape. The screen's new video source joins
  `VideoSourceFrameTests`.

What is missing in shared code, beyond the chips:

- **The E clock** that the 6850s and autovectors wait for ([M68000-Lisa.md](M68000-Lisa.md#the-68000)): `StBus` ends
  those cycles in time with E, as `MacBus` does, with a phase that phase 0 still has to settle. For the rest, the
  core has what the machine needs: `BusHeldUntil` for the blitter's and the DMA chip's turns, `DevicesReset` for the
  `RESET` instruction, and `SetInterruptLevel` for an interrupt from a given clock, which decides a raster effect's
  position.
- **FAT volumes,** which phase 7 has.

## Evidence

- **Atari's documents** above, for every part's design and tests.
- **MAME 0.289** (`/usr/local/bin/mame-0.289` in the cloud cache), run as a program with a Lua script like
  `AtariOracle.lua`. It has `st`, `megast`, `ste` and `megaste`, all marked preliminary, and neither portable. It runs
  the keyboard's real firmware, so it is a good oracle for that. Its STE family uses placeholder screen timing, and it
  has no 16 MHz mode, cache, VME slot or hard disk port, so it says nothing about those.
- **Hatari 2.4.1**, a GPL program run unmodified as Ubuntu packages it and never read: the better oracle for the
  Shifter's and GLUE's timing, the blitter, the STE's sound and the Mega STE.
- **Atari's diagnostic cartridge**, if a dump is found: its tests and error codes are documented [27] [30], as the
  Lisa's boot ROM's were.
- **TOS's own startup**: its memory sizing and its peripherals' setup [9].
- **Programs that measure the hardware** on the real machines, with their published results, for what no document
  gives.

## Phases

The chips (phase 1) need nothing from the machines. Each machine phase ends with Atari's TOS at the desktop, and brings
its machine to the extension, Start Machine and the Desktop.

### 0. Fixtures and references

Under the fixture root (`%USERPROFILE%\Retrocore`), never committed to Retrocore, with copies in the private `plans`
repository's `RetroCore/assets`, each folder with a `README.txt` of sources and hashes.

- **`docs/atarist`:** done 2026-12-22. Still to find: the documents listed as [not found](#the-documents).
- **`atarist-roms`:** done 2026-12-22: the ROM sets above, with a `mame` ROM path for the oracle.
- **`atarist-disks`:** TOS on disk for the boot ROM, a language disk, an application of each kind (a word processor, a
  paint program, a MIDI sequencer), a hard disk image with Atari's driver, and hardware test programs.

Then, from the documents and schematics (and measurement programs where they don't say), the timing the machine rests
on. These are the plan's main risk: no Atari document found so far gives them.

Phase 2's first part took readings for the ST where it needed them, each recorded in its class's remarks: the 50 Hz
timing and the clocks of the border tricks as the ST's programmers know them (`StGlue`), one slot's wait for the 68901
and the sound chip, none for the ROM, and E falling at clock 0 (`StBus`). Programs that measure them are still to be
run.

- Which clocks the processor may start a RAM cycle on, so how an instruction's time rounds, and which of the ROM, the
  Shifter, the 68901, the sound chip and the 6850s add waits, and how many; and E's phase, which no document gives.
- GLUE's counters: where sync, blanking and display enable start and end in a line and a frame at 50, 60 and 71 Hz, and
  where in the line it compares them with `$FF820A` and `$FF8260`. The border tricks follow from this.
- When the memory controller loads and steps the video address, and what `$FF8209` reads in the middle of a line.
- How the memory controller maps a bank set to a size it isn't, for the sizing test.
- How the blitter and the DMA chip take the bus, and how long the exchange lasts.
- The LMC1992's commands beyond what the STE's addendum gives [22].
- The ST Book's keyboard and pointing device, from its schematic [36], and whether it has sampled sound, which its
  specification leaves to a configuration switch [34].
- What the packaged Hatari and MAME each run to the desktop.

A question the documents and the hardware's own programs can't answer is taken to Jeremy before an emulator's answer is
used.

### 1. The chips

- `Mk68901`: its interrupt priorities, vectors and end-of-interrupt modes, the timers' delay, event and pulse modes,
  and the serial port [18]. Done, but for the serial port's synchronous format.
- The YM2149's envelope and levels [19]: done, as `Ay38910Model.Ym2149`.
- The WD1772's rates, motor and spin-up [4]: done, as a model of `WesternDigitalFloppyDiskController`. Its two fast step
  rates follow Atari's BIOS documents, which disagree with Western Digital's sheet.
- The HD6301V1 and its 4 KB ROM, checked against Hitachi's tables [21] and by its firmware's traces in MAME: done, as
  `M6800Model.Hd6301V1`; the firmware matches MAME's through its self-tests, up to its first read of the counter.
- `Rp5c15` [20]: done.
- In the 68000 core, the `RESET` signal, interrupt sampling and giving up the bus, from Motorola's manual: done.

### 2. The ST

- The bus with its bus errors and E clock, the memory controller, GLUE, the Shifter and the interrupts: done
  (`Retrocore.Machines.AtariST`), with TOS 1.00, 1.02 and 1.04 from reset to the desktop in color and monochrome.
  Memory's sizes, the borders, the waits and the interrupts have tests. TOS 1.00 loaded from disk by the boot ROM
  waits for a disk image that has it; the boot ROM runs, and asks for the disk.
- The keyboard with its firmware, the mouse and joysticks, the DMA chip and the WD1772, the sound chip and cartridges:
  done. `.ST` and `.MSA` disks read and save (`StDiskFormat`, `MsaFormat`). The serial, printer and MIDI ports, whose
  output goes to files and whose input the host sends: done (`StPorts`).
- `StDebugTarget`, as the Lisa's and Macintosh's, which the clients launch the machine through: done for the 68000's
  registers, memory and breakpoints, the screen, the keys, mouse and joysticks, with game controllers for these, the
  disks and the ports, as `machine` `atarist`.
- The extension's and the Desktop's catalogs, with keys held by their place, the mouse and the keypad's joystick, and a
  project's machine: done.
- With no disk in drive A, TOS tries it for most of a minute before the desktop: 58 seconds, and 59 in MAME 0.289.
- Traces against MAME's from reset to the first disk access, and screens against both oracles', with raster and border
  programs among them. The desktop's screen memory is MAME's, byte for byte, with the three ROMs in low resolution.

### 3. The Mega ST

- The blitter, in shared and HOG modes, the clock, 2 and 4 MB, and the launch's `model`: done. TOS 1.02 and 1.04 draw
  the same screens with the blitter as without it. TOS 1.04 settles what the manual leaves open: where the Y increment
  goes with NFSR, and that the source's X increment has a sign to set even for one word.
- The hard disk port: done. A SCSI disk answers behind an adapter, as Atari's drives had an Adaptec controller behind
  one [5]. Atari's HDX 3.5 formatted and partitioned a blank disk there and HINSTALL put the driver on it, and TOS 1.00,
  1.02 and 1.04 start from it.

### 4. The rest of the debugger

- The keyboard's 6301 as a thread of `StDebugTarget`: done.
- `StTraps` and `SystemVariables.asm`: done, for breakpoints, log messages, the call stack and expressions. The guide's
  address for `_drvbits` is a misprint. The disassembly names a `TRAP`'s call when the instruction before it pushed its
  number. It doesn't name GEM's: a program makes them all through one `TRAP #2`, with the number in memory, so a name
  would be the last call's. A stopped machine names them.
- Programs (`.PRG`, `.APP`, `.TOS`, `.TTP`) loaded with their symbols: done, as TOS 1.04 starts them (`executable`).
  GenST 2.08, run in the machine, settled how the symbols' values count and how its long names are kept.

### 5. The STE

- Its palette, scrolling, writable video address, sampled sound, the LMC1992, the controllers and TOS 1.06 and 1.62:
  done. Both draw the screen that TOS 1.04 draws on the ST. TOS settles two things: a bank set too large repeats after
  its own size, not as the ST's does, and the Microwire data register ends at 0, where the addendum has it end as it
  began. MAME 0.289's `ste` has neither, and waits for the register for ever, so it is no oracle here.
- Left: the light gun, the filters after the sound's converters, how the LMC1992's bass and treble sound, and the
  controller ports' joysticks from the host's keys.
- Readings without a document: writes to the video base's high bytes clear its low one; a scrolled line's extra words
  are read before its others; a line that read none shows from its first pixel; a write to `$FF8264` alone scrolls as
  one to `$FF8265` does; the settings the LMC1992 powers up with; the level of the samples against the YM2149's;
  and one 8.011 MHz clock for all, where the STE's 68000 has 8.021 or 8.054 MHz.

### 6. The Mega STE and the portables

- The Mega STE's 16 MHz mode and cache, the SCC's ports, the control unit, the high-density drive, and the VME slot and
  the 68881 socket as empty: done. TOS 2.05 and 2.06 reach the same desktop, read disks of both densities, start
  Atari's hard disk driver and start programs with their symbols. TOS always waits 80 seconds for a hard disk unless a
  key is pressed; its code has no test for one that answers.
- Readings without a document there: the cache takes memory and the ROM, and is emptied when another master has the
  bus, since the PALs' equations aren't known and TOS never empties it; its register's other bits read as 1s; a
  drive sees a disk's density by its tracks' length; and the switches read as a machine with a high-density drive.
- Left: LocalTalk and synchronous modes on the SCC's ports.
- The STacy: done, with its LCD, the clock and TOS 1.04, which draws the screen it draws on an ST's monochrome monitor.
  Its trackball is wired as the mouse. Left: what bits 3 to 7 of `$FF827E` reach, which its schematic doesn't show.
- The ST Book: not started, for want of its ROM. The Mega STE's TOS 2.06 has the IDE disk's driver, but takes input 7 of
  the 68901 for the monochrome monitor's line, where the ST Book has its power alarms [34] [36], so it would set up
  the wrong screen. MAME has no set for the machine, and archive.org's collections have no dump. What its documents
  settle for the design:
  - `$FF827E` is written: bit 0 turns the LCD controller off, 2 the machine's power, 3 the LCD's bias and 5 the RS-232
    drivers' supply; 4 turns a refresh controller on, 7 is the disk motor's power, and 1, the controller's SHFT output,
    isn't used. That is section 8 of the specification, whose section 10 has 1
    turn the Shifter off, 4 the RS-232 supply, and 5 unused.
  - `$FF9200` reads the switches in its high byte (13 self test, 14 low-speed floppy, 15 DMA sound) and in its low byte
    signals that are 0 when active: 0 the power switch, 1 the lid closed, 2 the clock's alarm, 3 the supply dead, 4 the
    supply low, 5 the modem's wake-up, 7 the expansion bus's. `$FF9210` reads the power's level and `$FF9214` its
    reference.
  - The IDE disk is at `$F00000`-`$F0FFFF`, on the low byte's strobe, with A2 to A4 its register and A5 its second set,
    its data not swapped. Its interrupt joins the floppy controller's. The sound chip's port A resets it with bit 6,
    and sets the floppy's density with bit 7.
  - Interrupt level 7 is the supply dead, and level 3 the expansion bus.

### 7. Media and ROM sources

- **Done:** the files of FAT12 and FAT16 volumes, on floppies and in Atari's partitions, list, copy and change
  (`Retrocore.Media/Fat`), and `.ST` and `.MSA` convert to each other. TOS reads the second of a volume's two allocation
  tables, and writes it seconds before the first, so that one is read here too.
  `retrocore media new` makes formatted floppies, and hard disks with partitions that Atari's driver uses.
- **Done:** `.STX` images of protected disks (`StxFormat`), from Jean Louis-Guérin's description of the format [40],
  which 50 images from archive.org agreed with. 49 of them start on the ST, or ask for the disk that starts; the other is
  a bad copy with two tracks. One game showed that the WD1772 takes its sector register while a command runs, which
  its data sheet only says not to do.
- Readings without a document: a protected track is taken as double density whatever its sectors' lengths; and a
  write to a sector changes its data in the track's image, where that has it whole, but not the CRC there.
  Not kept: that a track a Mega STE formats on a protected disk is high density, unless its sectors are in order.
- **Done:** the keyboard's ROM ([log](../conversions/IntelligentKeyboard.md)) and the first 520STs' boot ROM
  ([log](../conversions/AtariStBootRom.md)) as SDK sources, which an ST starts with when there are no dumps.
- **In progress:** TOS 1.04 as SDK source ([log](../conversions/AtariStTos.md)). The BIOS, GEMDOS, the VDI, the AES's
  start and drawing, and the Desktop are done. Then come the rest of the AES, and the resources with the other data,
  after which an ST starts with TOS without a dump.

### 8. Later

- The 68881 [31] and VME cards.
- The TT030 and Falcon030 [39], once there is a 68030 core.
- EmuTOS as an offered ROM where nobody has a dump: it would be fetched as an unmodified GPL program, never kept or
  built here. That is Jeremy's to decide.
