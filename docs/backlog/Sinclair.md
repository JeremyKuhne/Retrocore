# Backlog: more Sinclair machines, clones and relatives

Status: **proposed 2026-12-27.** Nothing here is built. Jeremy asked for a plan for the other machines of Sinclair
Research, and for related clones and derivatives. The [proposed decisions](#proposed-decisions) go ahead as written
unless he changes them. He has decided that [ROMs under the GPL](#roms-and-licenses) get SDK sources too.

The [ZX Spectrums](../Spectrum.md) are done: 16K, 48K, 128, +2, +2A and +3. That leaves two computers of Sinclair
Research's own, or three with the ZX80, and many that others built from its designs, with a license or without one.

**The recommendation:** the ZX81 with the ZX80 first, then the Interface 1 with its Microdrives, then the QL. After
Sinclair's own come the Timex machines, the clones that are nearly free, the Pentagon and Scorpion, and last the
relatives that are machines of their own: the Jupiter Ace, SAM Coupé, Cambridge Z88 and Sinclair PC200.

## The machines

"Size" compares the work with what exists: *small* is a model of a machine that is there, *medium* a new board of
known parts, *large* a board that needs new chips or a processor too.

| Step | Machines | What they are | Size |
| --- | --- | --- | --- |
| [1](#step-1-the-zx81-and-zx80) | ZX81, ZX80, Timex Sinclair 1000 and 1500 | Sinclair's first computers with BASIC, and Timex's ZX81s for the United States | Medium |
| [2](#step-2-the-interface-1-and-microdrives) | ZX Interface 1 and Microdrives | The Spectrum's tape cartridges, serial port and network. The QL's cartridges are close to them | Medium |
| [3](#step-3-the-ql) | Sinclair QL | A 68008 with QDOS, SuperBASIC and two Microdrives | Large |
| [4](#step-4-the-timex-spectrums) | TS2068, TC2048, TC2068, Unipolbrit 2086 | Timex's Spectrums, with more screen modes, for the United States, Portugal and Poland | Medium |
| [5](#step-5-the-zx81s-clones) | TK85, Ringo R-470, PC 8300, Lambda 8300 | The ZX81 from Brazil and Hong Kong | Small |
| [6](#step-6-the-spectrums-near-copies) | TK90X, TK95, Inves Spectrum+, HC 85 to 91, Didaktik Gama and M, others | The 48K from Brazil, Spain, Romania, Czechoslovakia and elsewhere | Small each |
| [7](#step-7-the-pentagon-and-scorpion) | Beta 128 disk interface, Pentagon 128, Scorpion ZS 256 | The 128 from Russia, with TR-DOS disks | Medium |
| [8](#step-8-the-relatives) | Jupiter Ace | A Forth computer by two of the Spectrum's designers | Small |
| 8 | SAM Coupé | A Z80B with its own video chip, which can run many 48K programs | Large |
| 8 | Cambridge Z88 | Clive Sinclair's portable of 1988 | Large |
| 8 | Sinclair PC200, Amstrad PC20 | An Amstrad PC compatible with Sinclair's name on it | Medium |

### Left for later, or left out

| Machine | Why |
| --- | --- |
| ICL One Per Desk, Merlin Tonto | A QL relative with a telephone, a modem and an 8051. ROM images and a technical description exist [9] [10], but MAME's `tonto` is the only oracle and there's no schematic in hand. Think again after the QL |
| CST Thor, and QL accelerator and disk cards | ROMs are in the QL collection [9]. After the QL, one at a time if wanted |
| MK14 | Science of Cambridge's board, from before Sinclair Research: a keypad, digits and 512 bytes of monitor, on National's SC/MP, which nothing else here uses. Its manual and ROM exist |
| Spanish 128, other languages' ROMs | Not machines but ROMs for models that exist. Add with step 6 if wanted |
| Elwro 800 Junior, CoBra, Didaktik Kompakt, HC 2000, Byte, Profi, ATM Turbo, Kay, Quorum, Sprinter | Spectrums with boards of their own. No maker's document was found for them yet |
| ZX Spectrum Next, ZX-Uno, Harlequin, Chloe, ZX Evolution, TS-Conf | Modern designs, still changing, not machines of the period |

## What is there to build on

| Part | Used by | State |
| --- | --- | --- |
| Z80, to the T-state, with WAIT, NMI and the refresh address | All but the QL and PC200 | Done. The ZX81's display takes its dots, and its interrupt, from the refresh address, which no machine here does yet |
| `SpectrumBus`, `SpectrumUla`, `SpectrumTiming` | Steps 2, 4, 6 and 7 | Done. The timing is a table of clock, line, frame, picture start and interrupt length, so a clone with a ULA like Sinclair's is a row in it. One without waits needs a new kind of row |
| `.tzx`, with its generalized data block, `.tap` and recordings | All with tapes | Done. Most of the files in MAME's ZX81 list are `.tzx` |
| AY-3-8912 | Steps 4 and 7 | Done |
| WD1793 family | Step 7, and the SAM Coupé | Done |
| 68000 | Step 3 | Done, but not the 68008: its bus is 8 bits wide, so a word takes two bus cycles |
| 8086, MC6845, 8237, 8253, 8259, NS8250 and the PC's disks | PC200 | Done |
| Intel 8049 | Step 3 | New. A test has an interpreter for its small relative, the 8021 |
| SAA1099 | SAM Coupé | New |

## Step 1: the ZX81 and ZX80

One project, `Retrocore.Machines.Zx81`, and one launch, `"machine": "zx81"`, with models `zx81` (the default), `zx80`,
`ts1000` and `ts1500`.

**The hard part is the picture.** These machines have no video chip. The Z80 runs the display file as if it were a
program, in the copy of RAM above `$8000`: the board shows the Z80 a `NOP` for each character and takes the byte
itself. It then reads the character's dots at the refresh address. The refresh address also ends each line with an
interrupt. A ZX80, or a ZX81 in FAST mode, has no picture while it computes. In SLOW mode, the ZX81 counts the
border's lines with an NMI for each, and runs the program between them; its ROM's NMI routine at `$0066` does the
counting [1].

So the board is made to the T-state, on the core's own bus cycles, and the picture comes out of what the Z80 does. It
isn't drawn from the display file, as programs with high-resolution graphics change how the lines are read.

| Model | Differs in | ROM against the ZX81's |
| --- | --- | --- |
| `zx81` | 1 KB, and RAM packs of 16 KB | Three versions in MAME's set. The second and third differ from each other in 7 bytes, and from the first in over 3,800 places |
| `ts1000` | 2 KB, 60 Hz | The second version, byte for byte |
| `ts1500` | 16 KB inside, 60 Hz | 62 bytes from the second version |
| `zx80` | 1 KB, no NMI, a 4 KB ROM with integer BASIC | Its own |

Also in this step: `.p` and `.o` files (a program as the machine saves it), tapes both ways, the ZX Printer if its
document is found, typing with the keyboard's whole words as on the Spectrum, the ZX80's and ZX81's character sets,
Start Machine and Desktop entries under Sinclair, and `docs/Zx81.md`. BASIC debugging for the ZX81 is a pull request
of its own after that.

**Done when** the four models start with their ROMs; the ZX81 matches MAME's `zx81` by instruction and picture in FAST
and SLOW, as the Spectrum does; a tape saved here loads here; and a sample of MAME's `zx81_cass` list, including a
high-resolution program, runs.

## Step 2: the Interface 1 and Microdrives

An option of the 48K and 128 Spectrums, `"interface1": true`, with `microdrives` for up to eight cartridges as `.mdr`
images. Its 8 KB ROM takes the place of the Spectrum's when the Z80 fetches at certain addresses. It has three ports,
`$E7`, `$EF` and `$F7` [2], for the cartridges, the serial port and the network. A serial printer comes with the
serial port; the network can wait.

It comes before the QL because the QL's cartridges are the same kind of endless tape, with their own format, and
because it fills the largest gap in the Spectrum that Sinclair itself sold. MAME has a software list of 73 cartridges,
`spectrum_microdrive`.

**Done when** the ROM formats, saves, lists and loads a cartridge, changed cartridges save by the media rules, and a
sample of the list loads.

## Step 3: the QL

`Retrocore.Machines.Ql`, launched as `"machine": "ql"`. From the service manual [3], by its section numbers:

| Part | What it does | Here |
| --- | --- | --- |
| 68008 at 7.5 MHz (3.7) | The processor | The 68000 with an 8-bit bus: new |
| ZX8301 (6.1) | Picture from RAM, clock, address decoding, RAM refresh. It has priority over the processor for the RAM (5.2.4) | New |
| ZX8302 (6.2) | Clock and date, interrupts, serial sending, the network, the Microdrives, and the link to the 8049 | New |
| 8049 at 11 MHz | Keyboard, joysticks, sound and serial receiving | New |
| Memory (5.1) | 48 KB of ROM from `$00000`, room for a cartridge's at `$0C000`, and 128 KB of RAM at `$20000` | New |

The manual says that the cartridge has 32 KB there, but its addresses, `$C000` to `$FFFF`, are 16 KB. It says that the
ZX8301 goes first at the RAM, but not how long the processor waits, so that is [measured](#questions-to-settle-first).

The order inside the step, a pull request or two each:

1. The 68008, as a bus width of the 68000 core, checked against the 68000's own tests by result and against Motorola's
   timing tables by clock. The Macintoshes, Lisa, and Atari STs share that core, so their speed is measured before and
   after.
2. The board with its ROM, picture and RAM. The 8049 runs its own ROM, as other machines' keyboard processors do here,
   so the core for it comes with this.
3. Microdrives (`.mdv`), then the serial ports.
4. The debugger, SuperBASIC as a language, Start Machine and Desktop, and `docs/Ql.md`.
5. The most usual disk interface and RAM expansion, as most QL software after 1985 came on disks. Which card is chosen
   then, from the ones whose ROM and manual are in the collection [9].

**Done when** the machine reaches the SuperBASIC prompt, runs a program, loads one of Psion's from a cartridge, and
matches MAME's `ql` as far as MAME is right.

## Step 4: the Timex Spectrums

More models of `"machine": "spectrum"`, as `SpectrumBus` and the picture are shared. The TS2068 has its maker's
technical manual [4], which gives the clock, the lines and the frame, but not which T-states wait or how long after
the interrupt the picture starts:

- The Z80 runs at 3.528 MHz, a quarter of the 14.112 MHz crystal. Its clock stops when it wants the video's 16 KB at
  the same time as the video does. A line is 15.75 kHz and a frame 262 lines, so 224 T-states to a line.
- The memory is in eight pieces of 8 KB, each from HOME, the cartridge (DOCK) or the extension ROM (EXROM), by port
  `$F4`.
- Port `$FF` chooses the picture: the normal one, a second screen, a color for each 8 by 1 dots, or 512 by 192 dots.
- The AY-3-8912 is at `$F5` and `$F6`, not at the 128's ports, and two joysticks are on it.

| Model | What it is | ROM |
| --- | --- | --- |
| `ts2068` | The United States', 60 Hz | 16 KB and 8 KB of its own |
| `tc2048` | Portugal's, 50 Hz: a 48K with Timex's picture and a Kempston port | The 48K's but for 7 bytes |
| `tc2068` | Portugal's TS2068, 50 Hz | The TS2068's [2] |
| `uk2086` | Poland's TC2068 | The TS2068's but for 52 bytes of the first ROM |

`tc2048` goes first, as the smallest. Cartridges are `.dck` images; MAME's `timex_dock` list has 33.

**Done when** each model starts and matches MAME's where MAME has it (`ts2068`, `tc2048`, `uk2086`; there's no
`tc2068`), a cartridge starts on the TS2068, and a program in each screen mode shows the right picture.

## Step 5: the ZX81's clones

| Model | Maker | ROM against the ZX81's second version |
| --- | --- | --- |
| `tk85` | Microdigital, Brazil | 13 bytes differ in the first 8 KB, with 2 KB more after it |
| `ringo470` | Ritas do Brasil | 869 bytes differ |
| `pc8300` | Not checked yet; from the Lambda's family by its name | 1,321 bytes differ, with 512 bytes of characters |
| `lambda` | Lambda Electronics, Hong Kong, sold also as the Power 3000 | Its own ROM: other BASIC words and sound |

The first three should be close to data on step 1's machine. The Lambda has a manual [5] and needs its keyboard and
sound worked out. Schematics of the Brazilian boards are said to be in a book by Délio Santos Lima [6].

**Done when** each starts, types and loads a tape, and matches MAME's machine of the same name.

## Step 6: the Spectrum's near copies

How far each ROM in MAME's sets is from the 48K's, comparing the 16,384 bytes place by place. A byte put in early
moves the rest, so a high count can still be a small change:

| Machine | From | Bytes that differ |
| --- | --- | --- |
| Orizon, CIP-03, HC 85 and 90, HC 91, Jet | Romania | 21, 24, 27, 50 and 51 |
| Didaktik M (1991), Gama (1987), M (1993) | Czechoslovakia | 536, 924 and 1,198 |
| Inves Spectrum+ | Investrónica, Spain | 1,761 |
| TK90X, TK95 | Microdigital, Brazil | 1,980 each, and 20 between the two |

So the ROMs aren't the work: the boards' timing is. The Inves is said to have no waits at all, and other makers' ULAs
have timings that no document in hand gives. A clone comes in only when a document or a measurement of a real one says
how it differs. MAME has these machines in a GPL file, so it can be run beside them but not read. Order: the Inves and
the TK90X with the TK95, which had their own chips and sold with their maker's name in their country, then the
Didaktik M and Gama, then the Romanian ones.

One more model comes with these: the 60 Hz Spectrum sold in Chile. The Sinclair Wiki has its timing as measured on a
real one: 3.5275 MHz, 264 lines of 224 T-states, and the first wait at T-state 8959 [2].

**Done when** each has a cited timing, starts, and runs a test program whose border effects match that timing.

## Step 7: the Pentagon and Scorpion

1. **The Beta 128 disk interface**, as a card for the 48K and 128: a WD1793, a ROM with TR-DOS, up to four drives, and
   `.trd` and `.scl` images. It is useful without the clones; MAME's `spectrum_betadisc_flop` list has 94 disks.
2. **The Pentagon 128**, a 128 with the Beta interface built in and no waits. An article in the disk magazine
   [*Oberon* 3](https://zxart.ee/eng/software/pressa/disk-magazine/oberon-03/zhelezo1) gives 71,680 T-states a frame,
   320 lines of 224.
3. **The Scorpion ZS 256**, with 256 KB and a ROM monitor. The same article estimates 312 lines of 224; its boards are
   said to differ.

These boards were built by many hands from passed-on schematics. **No first-hand document for either board was found
on the sites this project can reach**, only that article and forum posts, both seen only as search results, so the
schematics come first. AGENTS.md asks for the owner's word before an emulator is read for a board without documents.
MAME's `pentagon.cpp`, `scorpion.cpp` and `beta128.cpp` have a BSD-3-Clause license.

**Done when** TR-DOS formats, saves and loads, a sample of the disk list starts, and the timing agrees with a program
known to need a Pentagon.

## Step 8: the relatives

Each gets a plan of its own when its turn comes, the PC200 as a model of the IBM PC's machine, in the order that seems
best now:

- **Jupiter Ace.** The smallest: a Z80, 8 KB of ROM with Forth, 3 KB of RAM and a character display from RAM. The
  manual is at hand, MAME's `jupace` is the oracle, and `jupace_cass` has 129 tapes. It could be done at any time.
  Forth as a debugger language would be new here.
- **Sinclair PC200 and Amstrad PC20.** An 8086 at 8 MHz, 512 KB, CGA and MDA, two ISA slots. The IBM PC parts cover
  most of it. Its documents are thin: no service manual was found, so Amstrad's PC1512 manual and John Elliott's notes
  [7] are the start. MAME's `pc200` is the oracle. The Amstrad PC1512 is the better-known machine and would share the
  work.
- **Cambridge Z88.** A CMOS Z80, a gate array called Blink, a wide LCD and slots for cards. The *Developers' Notes*
  [8] document it for programmers, with the Blink's registers.
- **SAM Coupé.** A Z80B at 6 MHz, a gate array with four screen modes, a six-voice SAA1099 and a WD1772-type disk
  controller (the wiki [2] says VL1779; the technical manual decides). Its technical manual exists on sites that this
  project's network settings don't allow yet.

## ROMs and licenses

What was found, all but Minerva's from what others report rather than from the owners' own papers:

| ROMs | What is said about them |
| --- | --- |
| Spectrum ROMs in clones | Amstrad's permission covers its own code, also modified, in emulators. The clone maker's changes aren't Amstrad's to give |
| ZX80, ZX81 | Nine Tiles has the rights, and "permits distribution under the GNU GPL" by World of Spectrum's [*Sinclair BASIC* page](https://worldofspectrum.net/legacy-info/sinclair-basic/) |
| Interface 1 | Sinclair Research kept the rights and "has not stated its position, but has not sought to prevent distribution" (the same page) |
| Timex 2000 series | Timex "permits distribution" (the same page) |
| QL | The QL collection's keeper says that its Sinclair ROMs aren't licensed for use in North America without asking the holder there [9] |
| Minerva, a later QL ROM | Its source has the GPL, version 2 or later, by its own copyright file [9] |
| SAM Coupé | Its author, Andrew Wright, allowed distribution, later under the GPL, by the Sinclair Wiki [2] |
| Z88 | The later OZ versions are GPL, by their project. The first ones weren't checked |

The machines themselves run dumps from the user's own folder, as every machine here can, so no step waits for a source.

**SDK sources for ROMs under the GPL: yes** (Jeremy, 2026-12-27: "Yes, write sources for them too"). He was asked about
the ROMs reported to be under the GPL, and told that MIT-licensed Retrocore would then carry sources that may have to
be under the GPL. That covers the ZX80, the ZX81, the SAM Coupé and the Z88's later ROMs, and the TS1000, TS1500 and
the ZX81 clones but the Lambda, whose ROMs are the ZX81's or changed from it. So every ROM of a machine in steps 1 to 8
gets a source, as [ConvertingSources.md](../ConvertingSources.md) says.

How those sources are carried, as Claude proposes it:

- **They are written from the ROM's own bytes**, with names and facts from published books, as most other ROM
  sources are. GPL source files, such as OZ's or an emulator's, are still never read: the decision is about what
  Retrocore carries, not about what it is made from.
- **They stay apart from the MIT code:** in a folder of their own, with the GPL's text beside them, a notice in each
  file, and an entry in THIRD-PARTY-NOTICES.
- **The terms are settled before the first one lands**, in [question 3](#questions-to-settle-first): which version of
  the GPL, from whom, and what it asks of an SDK that ships such a source, and of a program that includes it.
- **AGENTS.md needs an exception first.** It says that nothing may go into Retrocore that would need the MIT license to
  change. That is Jeremy's rule, so its new wording is for him to approve.
- **Minerva is left out**, as no step here plans to run it. If the QL does later, it gets a source like the others.

**Which emulator sources may be read**, after the design from documents, by each file's first lines on 2026-12-27:

| MAME file | License |
| --- | --- |
| `sinclair/ql.cpp`, `zx8301.cpp`, `zx8302.cpp`, `pentagon.cpp`, `scorpion.cpp`; `cantab/jupace.cpp`; `amstrad/amstr_pc.cpp` (the PC200) and `pc1512.cpp`; the Interface 1, Beta 128, Microdrive, SAA1099 and MCS-48 devices | BSD-3-Clause |
| `sinclair/zx.cpp` (ZX80, ZX81 and clones), `spectrum.cpp`, `spectrum_v.cpp`, `spec128.cpp`, `timex.cpp`; `samcoupe/samcoupe.cpp`; `sinclair/z88.cpp`; `formats/zx81_p.cpp` | GPL-2.0+: never read, only run |

## Proposed decisions

1. **Sinclair Research's own machines first**, then licensed ones, then clones, then relatives, in the steps above.
   The Jupiter Ace is small enough to move forward whenever that suits.
2. **Models, not machines, where the board is shared:** Timex's Spectrums and the clones are models of `spectrum`; the
   ZX80, Timex's ZX81s and the ZX81 clones are models of `zx81`. The QL and each relative get a project of their own,
   but for the PC200, a model of the IBM PC's.
3. **A clone needs a reason.** It comes in for software, hardware or a ROM that behaves differently, not only for a
   name. The Romanian models whose ROMs differ from the 48K's by 21 to 51 bytes could be one entry.
4. **Every clone's difference has a source**, as AGENTS.md asks. A clone whose timing nobody documented, or measured
   on a real one, waits. The Timex machines don't: their manual gives most of it, and the rest is measured by running
   programs in MAME, as for the 48K.
5. **The QL's 68008 is part of the 68000 core**, not a wrapper, if its speed costs the other machines nothing
   measurable.
6. **In Start Machine and the Desktop**, all go in the Sinclair group, with their makers' names as search words, as
   the Color Computer's clones have. The PC200 goes with the IBM PCs, and the Jupiter Ace, Z88 and SAM Coupé under
   Other makers.
7. **No Copilot reviews; each step goes through the review cycle,** and ends with its facts in a guide. This document
   loses each step as it is finished, and goes when the last one is.

## Questions to settle first

Before a step starts, not before this plan is accepted. Question 3 only has to be settled before
the source of a ROM under the GPL lands:

1. **Step 1:** a schematic or service document for the ZX81 and ZX80. The ROM's disassembly [1] tells what the ROM
   does, not when the board does it. Délio Santos Lima's book [6] has a schematic of the ZX80 in its appendix 2;
   whether the scan can be read, and whether it has the ZX81's too, is to be seen. If none gives the line and frame
   timing, it's measured by running programs in MAME, as the 48K's was.
2. **Step 1:** a description of `.p` and `.o` files that doesn't come from GPL code.
3. **Step 1, before the first ZX80 or ZX81 ROM source:** Nine Tiles' GPL statement in its own words, with the
   GPL's version, and what those terms ask of the SDK. The post on comp.sys.sinclair that seems to have the statement
   is on Google Groups, which the network settings don't allow. The SAM Coupé's and Z88's ROMs need the same in step 8.
4. **Step 3:** how long the 68008 waits for the ZX8301, line by line. Measured in MAME, unless the collection's
   documents on the ZX8301 [9] tell. MAME may not model it.
5. **Step 3:** whether the core's 8-bit bus slows the 68000's machines, and which of the QL's several ROM versions is
   the default.
6. **Step 4:** which T-states wait on the Timex machines, and the lines and frame of the 50 Hz ones, which the FAQ's
   Timex reference [4] calls unknown or untested.
7. **Step 6:** the timing of the TK90X's and the Inves's chips.
8. **Step 7:** schematics of a Pentagon and a Scorpion. A good source has to come from outside the allowed sites, or
   from Jeremy.

## Documents and dumps

None of these is in the plans repository yet. Each step begins by copying its own there, with a `README.txt` of
sources, as the Spectrum's were. All were found on 2026-12-27; the archive.org names are what follows
`archive.org/details/`.

1. Ian Logan and Frank O'Hara, *The Complete Timex TS1000/Sinclair ZX81 ROM Disassembly* (Melbourne House, 1982):
   `complete-timex-ts1000-sinclair-zx81-rom-disassembly`. For names and facts, as the Spectrum's book was. Also the
   ZX80's manual, `manualzilla-id-5988181`.
2. The [Sinclair Wiki](https://sinclair.wiki.zxnet.co.uk/wiki/Main_Page): the pages *ZX Interface 1*, *Timex 2000
   series*, *NTSC Spectrum*, *ROM images* (with checksums) and *SAM Coupé*.
3. *Sinclair QL Service Manual*: `manualzilla-id-7366667`, with a better scan and the software writers' *Technical
   Guide* (`qltm.pdf`) in `SinclairQLHomepage`, folder `docs/manuals`.
4. *Timex Sinclair 2068 Technical Manual*, second edition (Time Designs, 1986): `manualzilla-id-5878266`; the
   schematic is in `TimexSinclair2068Manuals`. Also the [Timex
   reference](https://worldofspectrum.org/faq/reference/tmxreference.htm) of the comp.sys.sinclair FAQ.
5. *Your Computer* manual, for the Lambda 8300: `your-computer8300-manual`.
6. Délio Santos Lima, *Hardware Sinclair*: `hardware-sinclair`, on the TK82C, NE-Z8000, TK83, TK85, CP 200, Ringo and
   AS-1000.
7. *Amstrad PC1512 Service Manual*: `amstrad-pc1512-pc-mm-pc-cm-service-manual`; John Elliott's [Amstrad XT
   pages](https://seasip.info/AmstradXT).
8. [*Z88 Developers' Notes*](https://worldofspectrum.org/z88forever/dn327/index.htm) 3.2, and the user guide,
   `aa153-Z88_User_Guide`.
9. A copy of Dilwyn Jones's QL pages, `SinclairQLHomepage`: ROMs in `qlrom`, with the 8049's, Minerva's source and the
   One Per Desk's ROMs (`iclopdroms.zip`); documents on the ZX8301 and the boards in `docs/hardware`. It also has
   disassemblies of the QL's and 8049's ROMs, whose licenses need checking before they are read.
10. Murray McCabe's *OPD Technical Information* (1990), in `docs/hardware/OPD Technical Project Info.zip` of [9].
11. The Jupiter Ace's manual, `Jupiter_Ace_Users_Manual_1982_Jupiter_Cantab`, and the Beta disk interface's,
    `beta-disk-interface-user-manual`.

**ROMs.** MAME's sets for every machine in steps 1 to 8 are in `mame-roms-non-merged`, where the Spectrum's came from,
but for a `tc2068`. The byte counts above come from those sets.

**Software.** MAME's lists: `zx81_cass` (852 programs), `zx80_cass` (6), `spectrum_microdrive` (73),
`spectrum_betadisc_flop` (94), `timex_dock` (33), `jupace_cass` (129), `samcoupe_flop` (50) and `z88_cart` (31). For
the QL there are only 13 in all, in `ql_cart` (3), `ql_flop` (5) and `ql_cass` (5), so its software has to come from
its users' collection [9].
