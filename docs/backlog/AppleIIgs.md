# Backlog: the Apple IIgs

Status: **in progress**, proposed 2026-12-18 and started 2026-12-21. The ROM sets are in the plans repository, and
phases 2 to 8 are done: the machine launches in the debugger, the extension and the Desktop ([its
guide](../AppleIIgs.md)). Phase 9, the ROMs' source, is under way ([Progress](#progress)). The proposed decisions
below go ahead as written unless Jeremy changes them; each phase ends in a review.

The Apple IIgs (1986) is an Apple IIe and a 16-bit computer on one board. A WDC 65C816 runs at 2.8 MHz from fast RAM
and ROM, or at 1 MHz whenever it touches the old machine [1 ch. 2]. Two custom chips split the work: the FPI (Fast
Processor Interface; the CYA on the 1 MB model) owns the fast side, refreshes its RAM and keeps the processor in step
with the slow side, and the Mega II is a whole IIe's logic in one chip: 128 KB of slow RAM in banks `$E0` and `$E1`,
the IIe's video, soft switches and slots [1 ch. 2] [1 ch. 3]. Around them are the VGC (Video Graphics Controller),
which adds Super Hi-Res (320 or 640 pixels a line, 16 palettes of 16 colors out of 4096) [1 ch. 4]; an Ensoniq 5503
DOC (Digital Oscillator Chip) with 32 oscillators and 64 KB of its own sound RAM [1 ch. 5]; a Mitsubishi 50740
microcontroller running the Apple Desktop Bus for the keyboard and mouse [1 ch. 6] [2 ch. 9] [3]; an IWM for 5.25-inch
and 3.5-inch drives on one disk port; a Z8530 SCC for two serial ports and AppleTalk; and a Macintosh clock chip with
256 bytes of battery RAM for the Control Panel's settings [1 ch. 7] [2]. Its 128 KB ROM (256 KB on the 1 MB model)
holds the IIe's firmware, a 65C816 Monitor, the Control Panel, built-in firmware for every slot, and much of the
Toolbox, the IIgs's Macintosh-like library of tool sets [2] [3].

Retrocore already has much of this. The W65C816 core executes all 256 opcodes in its own software-model tests, and
runs SingleStepTests' 65816 fixtures where a developer supplies them (five groups by default, the rest chosen by
`RETROCORE_W65C816_OPCODES`, with documented differences: [Development.md](../Development.md#external-files)), the
debugger steps it and disassembles mapped program banks, and native assembly supports it. The Apple II machine has the
IIe's memory, soft switches, video and timing, Disk II, the mouse card, ProFile, the 3.5 controller and the
Mockingboard. The real 3.5 controller's EPROM, an SDK source, has "65816 paths for the IIgs"
([Apple2.md](../Apple2.md)), which `Apple2gsSlotTests` exercises. The [Macintosh
plan](Macintosh.md) proposes the IWM, the Sony 3.5-inch drive in `Chips`, the Macintosh clock chip and ADB devices;
the IIgs needs the same parts and shares them. What is new is the FPI and Mega II's memory map, shadowing and timing,
Super Hi-Res, the DOC, the ADB microcontroller (and a 740-family core to run its firmware), and the machine.

The goal is the Apple IIe's and the Lisa's level of support:

- the IIgs with ROM 01 (the most common), then ROM 03 (the 1 MB model), running Apple's ROM to the Control Panel,
  Applesoft and the boot scan;
- ProDOS 8 and the IIe's software in emulation mode at 1 MHz and at 2.8 MHz; GS/OS System 6.0.1 to the Finder;
- Super Hi-Res, the DOC's sound, the ADB keyboard and mouse, the clock with its battery RAM kept between runs;
- 5.25-inch and 3.5-inch disks that save, and the existing cards (Disk II, ProFile, the Retrocore Block Controller,
  the Mockingboard, the 3.5 controller) in its slots;
- the debugger at the 65C816's level with the Toolbox's and GS/OS's call names, the extension, Start Machine and the
  Desktop;
- the machine designed from Apple's documentation, with MAME run only as an oracle to compare against.

## How it is designed

The project's standing rule: implement from documentation first, not by porting ([AGENTS.md](../../AGENTS.md)).

1. **The documents come first.** Each part is designed, and its tests written, from Apple's manuals, technical notes
   and schematics and the chip makers' data sheets, listed below and kept in the plans repository's
   `RetroCore/assets/docs/apple2gs` (fetched 2026-12-18, each with its text), and from the ROM dumps' contents. The
   design records which document and section each behavior comes from, as this plan does with numbered citations: [1
   ch. 3] is chapter 3 of document 1. Where the documents leave a question open, it is listed in phase 0 to be
   answered from them, or taken to Jeremy before going further.
2. **Permissive emulator code comes only afterwards.** Once a part is designed and its tests exist, permissively
   licensed emulator code for that part may be read to check it or to settle what the documents leave open. MAME's
   IIgs files checked so far are BSD-3 by their own license lines (`mame/apple/apple2gs.cpp`,
   `mame/apple/apple2video.cpp`, `mame/apple/macrtc.cpp`, `devices/sound/es5503.cpp`, `devices/cpu/m6502/m740.cpp`,
   `devices/cpu/m6502/m5074x.cpp`, `devices/machine/iwm.cpp`, `devices/machine/z80scc.cpp`,
   `devices/bus/a2bus/a2bus.cpp`, `devices/cpu/g65816/g65816.cpp`); Clemens (Sam Kusin's IIgs emulator) is MIT by its
   repository's license. Each other file is checked the same way before it is opened. What such code teaches beyond
   the documents, and the implementation uses, is credited: a THIRD-PARTY-NOTICES entry and a remark on the class.
   Confirming what the documents already say is fact checking and needs no credit. Nothing is ported or translated.
3. **Copyleft code is never read.** KEGS and GSplus (GPL) and any other GPL, AGPL or LGPL emulator source are not
   opened, and nothing is taken from them. A source with no license is treated as copyleft.
4. **Oracles are compared by behavior.** MAME runs as a separate program that produces traces, screens and sound to
   compare against. Where it and the documents differ, the documents decide, and the plan records what each says.

### The documents

In the plans repository's `RetroCore/assets/docs/apple2gs` unless noted; its `README.txt` gives each one's source,
size and hash. The text beside each scan is OCR, so each number taken from it is checked against the scan.

1. `hardware-reference-2e-1989`: *Apple IIGS Hardware Reference*, second edition (Addison-Wesley, 1989), for the
   original and the 1 MB IIgs: the FPI and Mega II, synchronization, shadowing and the Speed register (ch. 2); the
   memory map, banks `$E0` and `$E1`, the State register and memory expansion (ch. 3); the IIe's video modes, the VGC,
   Super Hi-Res and its interrupts (ch. 4); the Sound GLU and the DOC's registers (ch. 5); ADB, its registers and
   protocol (ch. 6); the disk port and IWM, the serial ports and SCC, the game port and the clock (ch. 7); the slots,
   their firmware choice, DMA and bus timing (ch. 8); the 65C816 (ch. 10).
2. `firmware-reference-1987`: *Apple IIGS Firmware Reference* (Addison-Wesley, 1987), IIGSFR87 in [the
   bibliography](../Bibliography.md): the Monitor, video and serial firmware, Disk II support, SmartPort, the
   interrupt handler, the ADB microcontroller's commands (ch. 9), the mouse firmware, ID bytes, the bank `$00` entry
   points, vectors, soft switches, the Control Panel and banks `$E0` and `$E1` (appendixes B-H).
3. `technical-introduction`: *Apple IIGS Technical Introduction* (Apple, 1986): the design and the toolbox's shape.
4. `apple-ii-iigs-technical-notes`: Apple's *Apple II and IIgs Technical Notes*, compiled: among them IIgs #11 (the
   Ensoniq anomaly), #26 (ROM revisions), #30 (errata in the hardware reference), #39 (Mega II video counters) and the
   firmware, SmartPort and toolbox notes.
5. `iwm-controlling-3.5-drive-iigs`: *Controlling the 3.5 Drive Hardware on the Apple IIGS* (Apple, 1994).
6. Schematics, in `schematics/`: the IIgs logic board as three sets of scans (`schematic`, eight sheets;
   `schematic-diagram`; `main-logic-board`), which differ in which revision and sheets they hold (phase 0 sorts them
   out); and the Disk III's analog board (`apple-iii-disk-analog-board-1980`), a 5.25-inch drive's.
7. `programming-the-65816`: *Programming the 65816*, Eyes and Lichty (WDC/Prentice Hall, 1986), beside WDC's W65C816S
   data sheet the core was built from.
8. `gs-os-reference-vol1`: *GS/OS Reference* volume 1 (Apple, 1988): GS/OS's calls, for the debugger's names.
9. `toolbox-reference-vol3`: *Apple IIGS Toolbox Reference* volume 3 (Apple, 1989): the tool sets added for System 5
   and 6, and the updates to those in volumes 1 and 2.
10. `mitsubishi-single-chip-microcomputers-1984`: Mitsubishi's *Single-Chip Microcomputers* data book (1984), with the
    M50740-XXXSP's data sheet, the ADB microcontroller of ROM 00 and 01.
11. `mitsubishi-740-series-software-manual-1989`: Mitsubishi's *Series 740 Software User's Manual* (1989): the 740
    family's instruction set, a superset of the 6502's.
12. `toolbox-quick-reference-c-1989`: *Apple IIGS C Toolbox Quick Reference* (Apple, 1989): the names and numbers of the
    tool sets' calls, those of the *Toolbox Reference*'s volumes 1 and 2 with them.

Shared with the Macintosh plan, in `RetroCore/assets/docs/macintosh`: the IWM's specification, drawing and notes
(`iwm-spec-1982`, `iwm-343-0041-A-drawing-1984`, `iwm-undocumented-features`, `software-control-of-iwm`); the 800K
drive's specifications and the Apple 3.5 drive's schematic; *Macintosh versus IIgs Sector Sizes*
(`mac-v-iigs-sectors`); the Z8530 SCC technical manual; and the ADB specifications and *Guide to the Macintosh Family
Hardware*'s ADB and clock chapters. Already in the bibliography: the *Apple IIe Technical Reference Manual*
(IIETRM85), the *Apple IIc Technical Reference Manual* (IICTRM89, for SmartPort and the IWM's Disk II mode) and the
*ProDOS 8 Technical Reference Manual* (P8TRM).

Not found yet (searched 2026-12-18: archive.org, Bitsavers): an Ensoniq 5503 data sheet (copies exist on hosts this
environment can't reach; [1 ch. 5] documents every register, so it is a check, not a blocker); the *Apple IIGS Toolbox
Reference* volumes 1 and 2; the *ProDOS 16 Reference* other than a 119 MB scan; the M50741's data sheet (the ROM 03
microcontroller); a scan of the hardware reference's first edition (1987; both archive.org scans found are the second,
whose errata are Technical Note IIgs #30 [4]); and any internal specification of the FPI, CYA, Mega II or VGC, whose
behavior comes from [1], the technical notes and the schematics. Phase 0 looks again.

## The hardware

From the documents above, cited by number and chapter. Phase 0 answers the questions this leaves open.

| Part | What it is |
| --- | --- |
| CPU | A 65C816 at 2.8 MHz ("fast") or 1.024 MHz ("slow"), chosen by the Speed register at `$C036` [1 ch. 2] [1 ch. 10]. Fast cycles run from fast RAM and ROM; RAM refresh costs fast programs about 8 percent, ROM runs at full speed [1 ch. 2]. An access to the Mega II's side (most of the I/O space, banks `$E0` and `$E1`, a shadowed write, a slot) is a slow cycle synchronized to the Mega II's 1 MHz clock, whatever the speed [1 ch. 2, "Synchronization"]. The FPI's own registers (Speed, Shadow, DMA) run fast, the State and Slot registers are written slow and read fast, and reads of the interrupt vectors in ROM don't slow the machine [1 ch. 2]. The Speed register also holds the disk motors' slow-down bits, which watch slots 4-7's motor switches [1 ch. 2]. |
| Memory map | 24-bit addresses in 64 KB banks. Fast RAM from bank `$00`: 128 KB (banks `$00`-`$01`) of the original's 256 KB, 1 MB (banks `$00`-`$0F`) on the 1 MB model, and up to 4 MB more on a memory expansion card in its own slot [1 ch. 1] [1 ch. 2] (the slot decodes 8 MB, banks to `$7F`, which [1 ch. 3] calls possible but not practical). Banks `$E0` and `$E1` are the Mega II's slow RAM, the IIe's main and auxiliary memory, with the text, hi-res and Super Hi-Res buffers [1 ch. 3]. ROM at the top: banks `$FE`-`$FF` (128 KB) or `$FC`-`$FF` (256 KB) [1 ch. 3] [4 IIgs #26]. Banks `$00` and `$01` behave as the IIe's main and auxiliary memory, with the language card, `$C000`-`$CFFF` I/O and the IIe's switches, which banks `$E0` and `$E1` follow too [1 ch. 3]. |
| Shadowing | Writes to bank `$00` or `$01` video pages (text, hi-res, double hi-res, Super Hi-Res) are copied to `$E0`/`$E1` as slow cycles, page by page, by the Shadow register at `$C035`; bit 4 of the Speed register extends shadowing to every even and odd bank [1 ch. 2] [1 ch. 3]. Reads are never shadowed. The State register at `$C068` packs the IIe's memory switches into one byte [1 ch. 3]. |
| Video | The Mega II draws the IIe's modes (40- and 80-column text, lo-res, hi-res, double hi-res) from banks `$E0` and `$E1`, with colored text and border (`$C022`, `$C034`) and a monochrome switch (`$C021`) [1 ch. 4]. The VGC adds Super Hi-Res from bank `$E1` `$2000`-`$9FFF`: 200 lines of 320 or 640 pixels, a scan-line control byte per line (`$9D00`-`$9DC7`: 320/640, interrupt, fill mode, palette), 16 palettes of 16 12-bit colors (`$9E00`-`$9FFF`), dithered 640 mode, fill mode; the New-Video register at `$C029` turns it on [1 ch. 4]. The VGC interrupts on a scan line and once a second (`$C023`, cleared at `$C032`) [1 ch. 4]. Vertical and horizontal counters read at `$C02E`/`$C02F`; the IIe's frame timing (65 horizontal states a line, 262 lines) stays [4 IIgs #39]. |
| Sound | The speaker at `$C030` as on the IIe, and the DOC: 32 oscillators reading 8-bit samples from 64 KB of dedicated RAM, each with frequency, volume, wavetable pointer and size, resolution, modes (free-run, one-shot, sync, swap) and an interrupt, the oscillator enable and interrupt registers, and an A/D input [1 ch. 5]. The CPU reaches the DOC and its RAM only through the Sound GLU: control at `$C03C` (volume, DOC or RAM, auto-increment, busy), data at `$C03D`, address at `$C03E`-`$C03F`; a read returns the previous read's byte [1 ch. 5]. The DOC scans its oscillators at 894.886 kHz (a 7.159 MHz clock divided by 8), about 26 kHz each with 32 enabled if each scan adds two refresh slots as the 5503 is understood to; both to confirm in phase 0 [1 ch. 5]. |
| ADB | The 50740 microcontroller runs the bus and presents the IIe's keyboard: keyboard data and strobe at `$C000`/`$C010`, modifiers at `$C025`, mouse data at `$C024`, its command/data register at `$C026` and status at `$C027` [1 ch. 6] [2 ch. 9]. The ROM sends it commands (set modes, read and write its RAM, sync, keyboard language, Listen and Talk to devices, flush) [2 ch. 9]. On the bus, Talk, Listen, SendReset and Flush to up to 16 devices, each with registers 0-3, service requests and collision detection [1 ch. 6]. ROM 03's 1 MB board has a redesigned microcontroller, its RAM and ROM expanded (ROM to 4 KB; the RAM's size is read from the scan in phase 0), whose firmware adds sticky keys and the keyboard mouse, and which supports only ADB keyboards, not the keyboard of an upgraded IIe (to confirm from the scan in phase 0) [1 ch. 1] [1 ch. 6]. On earlier ROMs the system software provides those features instead [4 IIgs #91]; Mitsubishi's development boards list the M50740 beside an M50741 [10], the name MAME gives this part. |
| Disk port | The IWM at `$C0E0`-`$C0EF` (slot 6's I/O), with the Disk Interface register at `$C031` choosing 3.5-inch drives and their head and the drives' select lines [1 ch. 7] [5]. 5.25-inch drives through the IWM's Disk II-compatible mode; Apple 3.5 drives (800K, Sony GCR, the IIgs's own sector timing [mac-v-iigs-sectors]) through its fast mode; UniDisk 3.5 and other SmartPort devices on the same port [1 ch. 7] [2 ch. 7]. |
| Serial | A Z8530 SCC at `$C038`-`$C03B` (command and data of channels B and A), its two ports the printer (slot 1) and modem (slot 2) ports, and AppleTalk on either [1 ch. 7]. |
| Clock | The Macintosh clock chip, with 256 bytes of battery RAM, reached through `$C033` (data) and `$C034` (control, which also holds the border color) [1 ch. 7] [2]. Its one-second signal interrupts [2 ch. 8]. |
| Interrupts | One /IRQ: the VGC, the DOC, the ADB microcontroller, the SCC, the Mega II's vertical-blanking and quarter-second interrupts (`$C041`, `$C046`, `$C047`), the clock and the slots; the firmware's handler sorts them out and passes the rest to the IIe's vector [2 ch. 8]. |
| Slots | Seven slots, each with the IIe's `$C0n0`, `$Cn00` and `$C800` spaces, and slot 3 the 80-column firmware. The Slot register at `$C02D` chooses, for slots 1, 2, 4, 5, 6 and 7, a card or the built-in firmware: printer, modem, mouse, SmartPort, Disk II and AppleTalk [1 ch. 8] [2]. The Control Panel sets it, from battery RAM [2 App. G]. The slots run at 1 MHz, and a slot's disk motor can slow the machine through the Speed register's bits [1 ch. 2]. A memory expansion slot is separate [1 ch. 3]. Cards can do DMA, within limits phase 0 reads from [1 ch. 8]. |
| Game port | The IIe's paddles and buttons [1 ch. 7]. |

### The ROM sets

None may be committed. Phase 0 fetches dumps (MAME's sets are one source; it names its files and hashes, as below) and
records their file names and hashes in the plans repository's `RetroCore/assets/apple2gs-roms`.

| Machine | ROM | Files (MAME's names) |
| --- | --- | --- |
| ROM 00 (1986) | 128 KB | `342-0077-a` |
| ROM 01 (1987) | 128 KB | `342-0077-b` |
| ROM 03 (1989, 1 MB) | 256 KB | `341-0728` (`$FC`-`$FD`), `341-0748` (`$FE`-`$FF`) |
| ADB microcontroller, ROM 00 and 01 | 3 KB (M50740) | `341s0345.bin` |
| ADB microcontroller, ROM 03 | 4 KB (M50741) | `341s0632-2.bin` |
| Mega II character generator | 16 KB | `344s0047.bin` (read out through the Mega II's test registers, by MAME's note) |

## Proposed decisions

1. **A machine project of its own, reusing the Apple II's parts.** `Retrocore.Machines.Apple2gs`, machine id
   `apple2gs`, with `rom` `01` (the default), `03` and `00`. The IIgs is not an `Apple2Model`: its processor, bus
   width, memory map and timing all differ from `Apple2Bus`'s 6502 at 1 MHz. It reuses the Apple II project's parts
   instead: the IIe's video modes from `Apple2Video`, the soft switches' and language card's rules, the cards
   (`DiskIIController`, `Apple2ProFileCard`, `RetrocoreBlockController`, `Mockingboard`, `Apple2Disk35Card`), the game
   port and the speaker. Where those are fields and branches inside `Apple2Bus`, they move behind small shared types
   first (decision 6), keeping the IIe's tests and timing as they are.
2. **The bus is the FPI and the Mega II over one clock.** `Apple2gsBus` decodes the 24-bit map, banks `$E0`/`$E1`, the
   language card and I/O in banks `$00`, `$01`, `$E0` and `$E1`, shadowing, the Speed, Shadow, State and Slot
   registers and ROM, and ends each 65C816 cycle as fast or slow, as [1 ch. 2] and the schematics' timing give it:
   fast cycles at the FPI's rate with refresh stalls, slow cycles waiting for the Mega II's next 1 MHz cycle. The
   W65C816 core already runs a clock at a time on a signalled bus with its cycle qualifiers (VPA, VDA), which is what
   the FPI looks at; the bus stretches the processor's clock to model the wait. A program's speed then differs in
   ROM, fast RAM and slow RAM as on the machine.
3. **Chips are shared, in `Retrocore.Machines.Chips`.** With the Macintosh plan: `Iwm` (from the IWM documents, with
   the IIgs's Disk Interface register outside it), the Sony 3.5 drive (`SonyDrive`, moved from `LisaSonyDrive`), the
   Macintosh clock chip with 256 bytes of battery RAM (the Mac plan's `MacRealTimeClock`), and `Scc8530`. New:
   `Es5503` (the DOC, from [1 ch. 5] and the technical notes) and the Sound GLU; `Vgc` (Super Hi-Res and its
   interrupts). Whichever plan reaches a shared chip first builds it, with both machines' cases in its tests.
4. **The ADB microcontroller runs its firmware.** The keyboard's typing and repeat, the ROM's commands and, on ROM 03,
   sticky keys and the keyboard mouse are all in the microcontroller's firmware, and the ROM depends on its timing, so
   it runs the 3 KB dump (4 KB on ROM 03) on a new 740-family core built from Mitsubishi's documents [10] [11], as the
   Lisa's COP421 and the Adam's 6801 run their firmware. The 740 is a 6502 with more instructions (bit set, clear and
   test, the T flag, `LDM`, `TST`, `RRF`, `MUL`/`DIV` on some parts, `STP`/`WIT`) and its own timers and ports, so the
   core is its own project (`Retrocore.Cpu.M740`) that borrows the M6502 project's shape. The ADB keyboard and mouse
   are modeled as devices on the bus from [1 ch. 6], shared with the Macintosh SE's. If phase 0 finds the dumps can't
   be had, the microcontroller is modeled from its documented command set [2 ch. 9] instead.
5. **The IWM's two disk worlds.** 5.25-inch drives reuse the existing `DiskIIDrive` with nibble and WOZ images, behind
   the IWM's Disk II mode (built-in slot 6); 3.5-inch drives reuse the Sony drive and GCR tracks (built-in slot 5,
   SmartPort, with the IIgs's 2:1 interleave [mac-v-iigs-sectors]). The ROM's own SmartPort and Disk II firmware runs
   unchanged; nothing is patched.
6. **Shared Apple II types come out of `Apple2Bus` first.** A slot interface (`IApple2SlotCard`: `$C0n0` I/O, `$Cn00`
   ROM, `$C800` expansion ROM, reset, tick, interrupt) that the existing cards implement and both buses host; the
   IIe's memory switches as a type both buses use; `Apple2Video`'s IIe-mode drawing able to read from the Mega II's
   two banks. This is groundwork with its own PR and the IIe's existing tests as the check (phase 1).
7. **ROMs outside the repository, sources later.** Tests that need Apple's ROMs read them from `RETROCORE_IIGS_ROMS`
   and are Inconclusive without it; hardware tests use synthetic 65C816 programs written here, assembled with the
   native assembler's `.cpu W65C816`. The IIgs ROM is 128-256 KB, mostly 65C816 Toolbox code, so its SDK source is a
   late phase of its own (phase 9). Bank `$FF`'s `$C100`-`$FFFF` is the IIe's firmware, Applesoft and Monitor revised;
   phase 0 measures how much of it matches the SDK's existing IIe sources byte for byte, which sets where that phase
   starts. Once a ROM has a source, the launch and the tests take the SDK's build when the dump is missing, as every
   other machine's do.
8. **The debugger learns the Toolbox and GS/OS.** A `JSL $E10000` with X holding a tool set and function disassembles
   and steps as the tool's name (from the Toolbox Reference [9] and the quick reference [12]), a `JSL $E100A8` as
   the GS/OS or ProDOS 16 call it names [8], and the call stack steps through the dispatcher; banks `$E0` and `$E1`
   get the firmware's names [2 App. D, H]. Names come from Apple's documents; Dave Lyons's Nifty List, already noted in
   [StaticAnalysis.md](StaticAnalysis.md), is used only once its license is checked.
9. **Media and software.** 3.5-inch disks as `.2mg` and `.po` (existing) and WOZ 2 for copy-protected 3.5-inch disks;
   5.25-inch as today. System software from Apple's own free release of System 6.0.1, with its provenance recorded in
   phase 0, and earlier System Disks (1.x-5.x) from preserved originals. The battery RAM is saved as a machine file,
   as the Mac plan saves its parameter RAM.

## Shape in the code base

A new machine project, `Retrocore.Machines.Apple2gs`, with `Apple2gsMachine`, `Apple2gsRom` (the ROM revision and what
differs), `Apple2gsBus` (FPI or CYA and Mega II), `MegaII` (the IIe side: switches, slow RAM, interrupts, counters),
`Vgc`, `SoundGlu`, `AdbGlu` (the `$C024`-`$C027` interface to the microcontroller), `AdbMicrocontroller`,
`DiskInterface` (`$C031`), `Apple2gsSlots` and `Apple2gsDebugTarget`; in `Retrocore.Machines.Chips`, `Es5503`, `Iwm`,
`SonyDrive`, `MacRealTimeClock` and the ADB bus with `AdbKeyboard` and `AdbMouse` (with the Mac plan); a new CPU
project `Retrocore.Cpu.M740`.

What it reuses:

- **The W65C816 core** (`Retrocore.Cpu.W65C816`) and its debugger support (stepping, banked frames, mapped program
  banks, width inference); the core is `internal` today, so phase 1 gives the machine what it needs from it.
- **The Apple II project's** video, cards, game port, speaker, Disk II drive and images, ProDOS block devices, the
  mouse protocol's names, and its launch, Machine view and Desktop pieces.
- **`Scc8530`** and, from the Mac plan, `Iwm`, `SonyDrive`, the clock chip and ADB devices.
- **The device model, extension and Desktop**, unchanged in shape: catalog entries, key maps (Open Apple, Option,
  Command), icons.

What is missing:

- the FPI's and Mega II's map, shadowing and timing; the Speed, Shadow, State, Slot and New-Video registers;
- the VGC and Super Hi-Res; colored text and border;
- the DOC and the Sound GLU;
- the 740 core and the ADB microcontroller; the ADB keyboard and mouse;
- the IWM's Disk II and 3.5-inch modes behind the Disk Interface register;
- the clock chip and its battery RAM file;
- the Toolbox's and GS/OS's call names in the debugger.

## Evidence

- **Apple's documents** above, for every part's design and tests, each behavior recorded with the document and section
  it comes from.
- **MAME** (the cloud cache's 0.289, `/usr/local/bin/mame-0.289`, which has `apple2gs` (ROM 03), `apple2gsr1` and
  `apple2gsr0`) as the trace, screen and sound oracle, run as a program with a Lua script like the Lisa's
  `LisaOracle.lua` that logs each instruction from reset with its bank and the cycle count, and the frames. Where MAME
  and the documents differ, the documents win and the plan records what each says.
- **The ROM's own self-test**, which Open Apple, Option and Control-Reset start [4 IIgs #95]: twelve tests, of the ROM,
  the RAM, the soft switches, the RAM's addressing, the speeds, the serial ports, the clock, the battery RAM, the Apple
  Desktop Bus, shadowing, the interrupts and the sound chip. It ends in `System Good`, or in `System Bad` and a code
  whose first byte is the test's number.
- **The IIe's software.** ProDOS 8 and the IIe's existing disk set (the same ones Retrocore's IIe boots) are a
  known-good set for the IIe side, in emulation mode at both speeds.
- **System software and Apple's demos**: System 6.0.1 to the Finder; and MAME's `apple2gs` software lists, each list's
  license checked from its own file before it is used as a list of dumps.
- **SingleStepTests** for the 65C816: every opcode group run through `RETROCORE_W65C816_OPCODES`, with the fixtures
  supplied, before the machine relies on the core. For the 740, synthetic programs from the instruction tables [11],
  and the ADB firmware's own behavior.

## Progress

- **ROM sets** (phase 0, 2026-12-21): MAME 0.289's `apple2gs`, `apple2gsr1` and `apple2gsr0`, which MAME verifies, in
  the plans repository's `RetroCore/assets/apple2gs-roms`.
- **Memory and time** (phase 2): `Apple2gsBus`, `MegaII`, `Apple2gsClock` and a machine that steps the 65C816 on them.
  Phase 2 starts before the rest of phases 0 and 1, whose parts it does not need; the shared slot-card interface came
  with the slots (phase 6).
- **Registers and interrupts** (phase 2): the ADB GLU (`AdbGlu`) with a stand-in for the keyboard microcontroller that
  answers its commands (`AdbStandIn`), the VGC's and the Mega II's interrupts, the clock chip (`MacRealTimeClock`) and
  the IWM's registers (`Iwm`), both in `Chips` for the Macintosh too. ROM 00, 01 and 03 each run from reset to "Check
  startup device!" (`Apple2gsMachineTests`). ROM 01 runs the same instructions as in MAME up to its first
  look for a drive on the disk port, where MAME has some: over 600,000 of them, leaving out the loops that wait for the
  microcontroller (`Apple2gsOracleTests`).
- **Video, speaker and game port** (phase 2): the IIe's modes in the VGC's colors with its border and the character
  generator's eight languages (`Apple2gsVideo`), drawn by the line renderer now shared with the IIe
  (`Apple2LineRenderer`), the speaker, the paddles and buttons, and the interfaces every machine gives its hosts. On ROM
  00, 01 and 03 Applesoft runs at its prompt, the Monitor lists 65C816 code, and the Desk Manager's interrupt, which the
  tests give in the microcontroller's place, opens the Control Panel (`Apple2gsMachineTests`).
- **The 740 core** (phase 1): `Retrocore.Cpu.M740`, the processor by [11]'s timing diagrams, each instruction's cycles
  and each addressing mode's bus accesses tested against them, and the M50740 by [10]. Apple's two firmwares, 3 KB and
  4 KB, disassemble from their reset vectors with no undefined instruction, `STP` or `RTI`.
- **ADB** (phase 3): the M50740 running Apple's firmware behind the ADB GLU (`AdbMicrocontroller`), and the Apple
  Desktop Bus with its keyboard and mouse at the level of the line's timing (`AdbBus`, `AdbKeyboard` and `AdbMouse` in
  `Chips`, for the Macintosh too). On ROM 00, 01 and 03 every character can be typed, a held key repeats, Control-Reset
  resets the machine and Control-Command-Escape opens the Desk Manager; the mouse's movement reaches `$C024`
  (`Apple2gsAdbTests`, `AdbDeviceTests`). Without the firmware's dump, the stand-in of phase 2 takes typed keys. From
  power-up the firmware runs the same 14,894 instructions as in MAME, up to the 65C816's first command, whose time
  differs; after that the two follow the same path with different waits.

- **Super Hi-Res** (phase 4): 320 and 640 pixels, palettes, Color Fill, line by line, with the scan-line interrupt
  (`Apple2gsVideo`, `Vgc`). A test picture of all 16 palettes in each mode is the same as MAME's, but for the 640-pixel
  lines' colors (below) and Color Fill after a line starts with color 0. The interrupt's status is set in the same
  blanking as in MAME.
- **Sound** (phase 5): the DOC (`Es5503` in `Chips`) and the Sound GLU (`SoundGlu`), its interrupt, and its sound mixed
  with the speaker's by the schematic's resistors, both under the GLU's volume (`Es5503Tests`, `Apple2gsDeviceTests`).
- **Drives** (phase 6): the IWM's reading and writing (`Iwm`), the 800K drive (`SonyDrive`), both in `Chips` for the
  Macintosh too, and the disk port with two 5.25-inch drives, the Disk II's own (`DiskIIDrive`), and two 3.5-inch ones
  (`DiskPort`). ROM 00, 01 and 03 each start a 5.25-inch disk and a 3.5-inch one, and the SmartPort of ROM 01 and 03
  formats a 3.5-inch disk, writes a block and reads it back (`IwmTests`, `SonyDriveTests`, `Apple2gsDiskTests`).
- **System software** (phase 6, `Apple2gsSystemDiskTests`): ProDOS 8 starts BASIC.SYSTEM from a 5.25-inch and a
  3.5-inch disk on ROM 00, 01 and 03, where BASIC saves a program and runs it from the disk. System 1.0 starts its
  Program Launcher on ROM 00, System 3.2 the Finder on ROM 01, and System 6.0.1 the Finder on ROM 01 and 03, in about
  80 seconds of the machine's time. The Finders' screens are MAME's, but for the icons of the two empty 5.25-inch
  drives, which MAME's machine does not show. A 3.5-inch disk's tracks start near the angles that Apple's
  formatter leaves them at (`SonyGcrTrack`), which makes reading a disk in order a fifth faster than with every track
  starting at one angle.
- **The slots** (phase 6): the IIe's cards share an interface (`IApple2SlotCard`), and `Apple2gsSlots` holds the Disk
  II, the ProFile, the Retrocore Block Controller, the Mockingboard and the 3.5 controller that runs Apple's firmware.
  The startup scan finds each of the four with a disk, and ProDOS 8 runs from it (`Apple2gsSlotTests`). The mouse card
  and the 3.5 controller with Retrocore's own firmware stand in for devices that the IIgs has built in, and the
  SoftCard needs the IIe's bus, so those stay with the IIe. `Apple2gsBatteryRam` gives a slot to its card as the
  Control Panel does. The other half of decision 6 is not done: each bus still has its own memory switches, as the
  IIgs's follow the rules of the Mega II and the FPI.
- **Serial ports** (phase 7): the SCC (`Scc8530`) with the schematic's clocks, and its two ports, whose class
  (`SccSerialPort`, in `Chips` too) the Lisa shares. The firmware prints on port 1 at 9600 bits a second with `PR#1`
  and takes what comes in at port 2 as typed with `IN#2`, on ROM 00, 01 and 03 (`Apple2gsSerialTests`).
- **The self-test** passes on ROM 00, 01 and 03 (`Apple2gsSelfTestTests`, with `RETROCORE_IIGS_SELF_TEST`).
- **The launch** (phase 8): `Apple2gsDebugTarget`, with the disk port's drives as media, the battery RAM in its own file
  (`BatteryRamFile`, which the Lisa's parameter memory shares) and the clock's time; both Start Machine catalogs, with
  ROM 01 and ROM 03; and the display's keys, held by their place on the keyboard, and its mouse
  (`Apple2gsDebugTargetTests`, `DesktopApple2gsTests`, `tools/Test-AppleIIgsDap.mjs`). System 6.0.1 was run to the
  Finder in a debugging session by hand.

- **The Toolbox's and GS/OS's calls** (decision 8) have their names in the Disassembly view, breakpoints and log
  messages (`ToolboxCalls`, `GsOsCalls`), with the vectors at the start of bank `$E1`
  ([Breakpoints.md](../Breakpoints.md#toolbox-and-gsos-call-breakpoints)). The copy of [8] ends before its appendix A,
  so the calls as ProDOS 16 took them show without their parameters.

- **Projects** target it as `apple2gs` and `apple2gs-rom03`, in the `bare` environment: the `w65c816` CPU, the memory
  map of bank `$00`, and a `<machine.inc>` of its registers, Super Hi-Res's memory and the Monitor's routines, with [2
  App. C and E]'s names, which `ProjectLaunchTests` calls with ROM 01 and ROM 03, all but `KEYIN`
  ([AppleIIgs.md](../AppleIIgs.md#projects)).
- **Cards from the launch and Add Card** (phase 8): a card's slot is set to it in the battery RAM, whose standard
  settings, before the firmware has written any, come from a second machine with the same ROMs that runs until it has
  written them ([AppleIIgs.md](../AppleIIgs.md#cards)).
- **AppleSoft** (phase 8, and the first of phase 9's sources): the SDK's source builds bank `$FF`'s `$D000`-`$F7FF`,
  which is the same in ROM 00, 01 and 03, with `APPLE2GS` (`AppleSoftTests`), and the debugger steps programs with it
  (`Apple2gsBasicTests`). It is the enhanced IIe's but for double low resolution, written from the ROM's bytes, and the
  cassette's statements, which go to the ampersand vector ([AppleIIgs.md](../AppleIIgs.md#applesoft)).
- **The Monitor** (phase 9): `Apple2gsMonitor.asm` builds bank `$FF`'s `$F800`-`$FFFF` of ROM 00, 01 and 03
  (`Apple2gsSourceTests`). It shares the IIe Monitor's lo-res graphics, which are the same bytes, and page zero; the
  rest is written from the ROMs' bytes with [2 ch. 3 and App. C]'s names and contracts
  ([its log](../conversions/Apple2gsMonitor.md)). The debugger maps it in banks `$00` and `$FF`.
- **The 80-column firmware** (phase 9): `Apple2gsFirmware.asm` builds bank `$FF`'s `$C300`-`$C3FF` and `$C800`-`$CFFF`
  of the three ROMs, the enhanced IIe's firmware with a program's own cursor and the Event Manager's keys
  ([its log](../conversions/Apple2gsFirmware.md)). The debugger maps it in both banks too.
- **The Monitor's functions** (phase 9): `Apple2gsFunctions.asm` builds bank `$FF`'s `$86BB`-`$C0FF` of ROM 01 and
  `$7600`-`$C0FF` of ROM 03 ([its log](../conversions/Apple2gsFunctions.md)), with the Control Panel, the mouse
  firmware, the settings, the clock and the interrupt handler, and the debugger maps it in that bank.
  `Apple2gsFunctionTests` calls ROM 03's data mover and its calls for the speed and the slots, and types the Monitor's
  commands. ROM 03's bank `$FF` is complete with it and the sound of the credits, `Apple2gsSamples.asm`.
- **The serial firmware** (phase 9): `Apple2gsSerial.asm` builds ROM 01's bank `$FF`, `$4800`-`$55FF`, ROM 03's,
  `$0000`-`$0F12`, and `$C100`-`$C2FF` of both ([its log](../conversions/Apple2gsSerial.md));
  `Apple2gsSerialFirmwareTests` calls it on the three ROMs.
- **The slots' pages** (phase 9): `Apple2gsSlots.asm` builds bank `$FF`'s `$C400`-`$C7FF` of ROMs 01 and 03 ([its
  log](../conversions/Apple2gsSlots.md)); `Apple2gsMouseFirmwareTests` and `Apple2gsSlotFirmwareTests` call them.
- **The 3.5-inch disk firmware** (phase 9): `Apple2gsDisk35.asm` builds bank `$FF`'s `$5600`-`$653F` of ROM 01 and
  `$3C00`-`$55FF` of ROM 03 ([its log](../conversions/Apple2gsDisk35.md)); `Apple2gsDisk35FirmwareTests` calls it on
  the three ROMs.
- **SmartPort's firmware** (phase 9): `Apple2gsSmartPort.asm` builds bank `$FF`'s `$6540`-`$713F` of ROM 01 and
  `$5600`-`$63FF` of ROM 03 ([its log](../conversions/Apple2gsSmartPort.md)); `Apple2gsSmartPortFirmwareTests` calls it
  on the three ROMs.
- **The self-test's source** (phase 9): `Apple2gsSelfTest.asm` builds bank `$FF`'s `$7140`-`$7FFF` of ROM 01 and
  `$6400`-`$75FF` of ROM 03 ([its log](../conversions/Apple2gsSelfTest.md)); `Apple2gsSelfTestTests` runs it on the
  three ROMs.
- **The Apple Desktop Bus tools** (phase 9): `Apple2gsAdb.asm` builds bank `$FF`'s `$8000`-`$86BA` of ROM 01 and bank
  `$FC`'s `$D6B2`-`$DBDE` of ROM 03 ([its log](../conversions/Apple2gsAdb.md)); `Apple2gsAdbToolTests` calls them on the
  three ROMs.
- **The Memory Manager's source** (phase 9), with the RAM disk and the Memory Peeker: `Apple2gsMemory.asm` builds bank
  `$FF`'s `$0000`-`$1BFF` of ROM 01 and bank `$FC`'s `$0000`-`$1AE6` of ROM 03 ([its
  log](../conversions/Apple2gsMemory.md)); `Apple2gsMemoryToolTests` calls the tools on the three ROMs.
- **The sound tools' source** (phase 9): `Apple2gsSound.asm` builds bank `$FF`'s `$3E00`-`$47FF` of ROM 01 and bank
  `$FC`'s `$CB53`-`$D6B1` of ROM 03 ([its log](../conversions/Apple2gsSound.md)); `Apple2gsSoundToolTests` calls them on
  the three ROMs.
- **AppleTalk's source** (phase 9): `Apple2gsAppleTalk.asm` builds bank `$FF`'s `$1C00`-`$3DFF` of ROM 01 and bank
  `$FD`'s `$D8F0`-`$FFFF` of ROM 03 ([its log](../conversions/Apple2gsAppleTalk.md)); `Apple2gsAppleTalkTests` makes
  most of the calls on the three ROMs. ROM 01's bank `$FF` is complete with it.
- **The Toolbox's source** (phase 9): `Apple2gsToolbox.asm` builds all of bank `$FE` of ROMs 01 and 03 ([its
  log](../conversions/Apple2gsToolbox.md)), and `Apple2gsSane.asm`, `Apple2gsScheduler.asm`, `Apple2gsToolCalls.asm`
  and `Apple2gsToolLocator.asm` the parts of the Toolbox that ROM 03 has in banks
  `$FC` and `$FD`; `Apple2gsToolboxTests` calls
  functions of each tool set on the three ROMs. The source of ROMs 01 and 03 is complete with it.
- **ROM 03's tool sets** (phase 9): `Apple2gsLineEdit.asm`, `Apple2gsDialogManager.asm`, `Apple2gsScrapManager.asm`,
  `Apple2gsFontManager.asm` and `Apple2gsListManager.asm` build their parts of ROM 03's bank `$FC`, and
  `Apple2gsWindowManager.asm`, `Apple2gsMenuManager.asm` and `Apple2gsControlManager.asm` theirs of bank `$FD` ([their
  log](../conversions/Apple2gsToolSets.md)); `Apple2gsToolSetTests` starts and calls them on ROM 03.

Phases 2 to 7 are complete; `Apple2gsMouseFirmwareTests` calls the mouse firmware from AppleSoft and from machine code.
Phase 8 is complete: Retrocore Memory names the firmware's memory in banks `$E0` and `$E1` (`Apple2gsRegions`, and the
constants of the ROMs' sources), and **Add Card** puts the 3.5 controller with Apple's firmware in a slot, its drives
named by the slot.

What the documents and MAME said to phase 0's questions about memory:

- The FPI stretches the processor's clock for a slow cycle rather than holding RDY [1 ch. 2, "Synchronization"], so
  the bus gives each clock its length and the core sees no wait states.
- [1 ch. 3, Table 3-2] has bits 7 and 2 of the State register reversed; [4 IIgs #30] corrects it.
- `$C019` is set during blanking, the opposite of the IIe [4 IIgs #40].
- A full 1 MB or 4 MB card repeats in the banks above it [1 ch. 3, Figure 3-9].
- [1 ch. 2, "I/O space addresses"] has instruction reads of the slots' firmware slow; [4 IIgs #68] says internal ROM
  runs at the fast speed, and is followed.
- The documents don't say what a bank with no memory reads, or whether ALTZP moves `$D000`-`$FFFF` once the language
  card is inhibited. Ours reads the bank's number, and ALTZP moves only the first two pages; MAME, asked with a script,
  does the same.
- With bit 0 of New-Video clear, a write to bank `$E1` goes where the switches say [1 ch. 2, "Mega II auxiliary memory
  bank access"]; MAME writes bank `$E1` anyway. The document decides.
- A reset clears the Speed register, but for the 1 MB board's power-on bit [1 ch. 2]; MAME's reads `$80` after
  one. The document decides.
- The dump `341-0748` has its two 64 KB banks the other way about: bank `$FF`, with the vectors, is its first half.
- Still open: the refresh's exact period, and which cycle of a line is the long one.

What the ROMs and MAME said about the registers:

- Sync, the microcontroller's command `$07`, takes four bytes after it, the modes and the three configuration bytes
  (ROM 01, `$FF850D`); [2 ch. 9] calls it one byte long. The book says the same of Transmit Two Bytes,
  `$80`-`$BF`, which is taken to be followed by its two bytes.
- Bit 5 of `$C034` keeps the clock chip enabled for a transfer's next byte [2 App. E], and ROM 01 clears it at the end
  (`$FF7BDA`); [1 ch. 7, Table 7-16] has it the other way about.
- Reading `$C011`-`$C01F` leaves the key's strobe alone, as on the IIe; [1 ch. 6, Table 6-4] has it cleared.
- MAME's run of the microcontroller's firmware answers the character sets as 0 to 7 and the layouts as 0 to 9, and
  keeps its RAM through Sync. The stand-in does the same.
- The clock chip's 256-byte battery RAM takes two command bytes, `z0111aaa` and `0aaaaa00` (ROM 01, `$FF7BB5`); the
  manuals give only the first 20 bytes' commands.
- [2 ch. 8] has the quarter-second interrupt every 0.26667 second, which is 16 vertical blankings.
- The character generator's dump holds eight sets of 256 characters, one for each of `$C02B`'s languages [2 App. E] in
  their order, with a lit dot's bit set, the opposite of the IIe's ROMs.
- The documents don't give the border's size. The frame is 704 by 240, with 32 pixels and 20 lines around Super
  Hi-Res's 640 by 200; the IIe's 560 dots, as wide on the monitor, are shown one to a pixel in the middle.

What the documents said about the 740:

- [11, p. 44]'s flag list has `BRK` leave I and set D; its operation and [10, p. 3-27] have it set I and leave D, and
  are followed.
- [11]'s Appendix 2 gives `STY` absolute 6 cycles; its own page (95), its timing diagram and [10] give it 5, which is
  followed.
- The prescalers divide by their latch plus 2 [10, p. 3-9]. The timers divide by theirs plus 1, reloading on the count
  after 0 [10, p. 3-9]; MAME's reload as they reach it. The document decides.
- The M50741's data sheet is still not found. Its firmware uses the M50740's RAM, ports and timers, and its vectors have
  the three address bits above the chip's 13 set (from disassembling the dump).
- The IIgs clocks the microcontroller with the 3.58 MHz color reference, so its cycle is sixteen periods of the 14.31818
  MHz clock; its INT pin is the vertical blanking, and the bus is on port 2's bit 7 and CNTR, pulled low by port 3's
  bit 3 (logic board schematic, sheet 5).

What the documents and Apple's firmware said about ADB:

- The ADB GLU's registers on the microcontroller's side are in no document. The firmware gives them: port 2's low four
  bits choose one and bit 4 strobes it. It writes the key at 0, the mouse's X at 2 and Y at 3, whether a key is down at
  5, the modifiers at 6 and data at 7, and reads the command at 1 and the registers' flags at 4.
- The mouse's X is the half that `$C024` gives first: ROM 01 reads it so (`$FFC4D2`), as [2 ch. 10] has it.
- [1 ch. 6] has the SendReset command reset all devices under "Send Reset" and in Table 6-9, but one device under
  "Commands" and "Global Reset"; the Macintosh books and Apple's 1985 specification know only the first.
- Bit 14 of a mouse's register 3 is set, as the Macintosh books have a device with no use for it; [1 ch. 6, Table 6-12]
  gives only its use in the keyboard.
- A Flush has the keyboard send the keys that are down again, by Apple's keyboard specification (in
  `freeport-supplemental-documentation-1986-12`, 6.9). The firmware clears its own record of the modifiers before it
  sends a Flush, and so learns them again.
- [1 ch. 6] calls bit 12 of a device's register 3 the service request's enable in one place and bit 13 in Table 6-12;
  bit 13 is right, as in the 1985 specification's figure.
- As it starts, the firmware fills the mouse's registers, so `$C027` shows a movement waiting before there is one.

What the documents and MAME said about Super Hi-Res:

- A scan line begins, and its interrupt comes, at the start of the right border of the line above it [1 ch. 4, Figure
  4-2], which is the first of its 65 cycles. MAME has the interrupt a few cycles later in the same blanking, from tests
  of the hardware that its source mentions.
- In a byte of four 640-mode pixels the first takes colors 8 to 11 of the palette, the second 12 to 15, the third 0 to 3
  and the fourth 4 to 7 [1 ch. 4, Table 4-21]. MAME 0.289 has 0 to 3 first. The book is followed; the standard color
  table [4 IIgs #63, Table 2] repeats after eight colors, so software that uses it looks the same either way.
- Color Fill on a line whose first pixel is color 0 gives "an undetermined color" [1 ch. 4]. MAME's source has a table
  of which, from tests of the hardware that it credits to John Brooks. This model starts with color 0.
- MAME's machine clears the scan-line interrupt's status when a program reads `$C02E` or `$C02F`, which no document
  here says. Not modeled.
- [1 ch. 4, Table 4-17] has the buffer linear while Super Hi-Res is on, or bit 6 of the New-Video register is set, and
  mapped as the IIe's memory otherwise, without saying where in the RAM each puts a byte. So a picture written with both
  bits clear may be out of order once Super Hi-Res is on; here the two maps are the same.
- [1 ch. 4] has the palettes in bank `$E0` on page 95 and in `$E1` in Figure 4-18 and on page 91. `$E1` is right: the
  ROM and MAME have them there.

What the documents and the ROM said about the disk port:

- `iwm-spec-1982` has the chip take the last byte written in the first half of a cell, timed by its Q3 input from when
  writing starts. Cells timed from each byte give the same bits for a program that writes one every 32 cycles, and are
  what is modeled.
- In asynchronous mode the data register clears 14 clocks after it is read. The specification doesn't say what becomes
  of a byte that comes within them; here it stays.
- The drive's line for a switched disk is not in Sony's specification (`sony-800k-ds-ers-699-0321-1985-08`), which has
  the ejection's progress there. [5] gives the line, but the firmware of Apple's 3.5 controller has the level the other
  way about: 1 once a disk goes in or out. The firmware is followed.
- Disabling Sony's drive stops its motor (`sony-800k-ds-ers-669-0452-A-1986-09`, 3.2.4.3), and the ROM disables it after
  every block with the IWM's timer off. The Apple 3.5 Drive's own chip, the DSIC, keeps it enabled for a second more
  (`apple-3.5-drive-schematic`); without that, each block waits for the motor. In Apple's 1985 schematic of the chip, a
  second that has begun goes on when the drive is selected again; in Sony's gate array it starts afresh, which is
  followed.
- A sector that the IIgs formats is 792 bytes long (`mac-v-iigs-sectors`), so the tracks are laid out with their spare
  bits shared between the sectors.
- The IWM's cell is 14 or 28 of its 7.16 MHz clocks, 1.96 or 3.91 microseconds, a little shorter than the 2 and 4 of
  the disks. Each cell written still takes one of the disk's, so a track holds as many as it did.

What the documents, the ROM and MAME said about sound:

- [Toolbox Reference vol. 3, ch. 47] describes the DOC's registers and modes, which no data sheet at hand does.
- The Oscillator Enable register holds one less than the number of oscillators, doubled: ROM 01 writes `$3E` for 32
  (`$FF3ECD`). [1 ch. 5] has twice the number, up to 64, and the Toolbox Reference 0 to 31.
- A 0 sample halts an oscillator in any mode [1 ch. 5]. The Toolbox Reference has a free-running one interrupt at a 0,
  without saying that it halts, but also warns that a 0 halts the Note Synthesizer's timer, which runs free.
- An oscillator starts at its table's first byte [1 ch. 5], so its first service adds no frequency, though Figure 5-8's
  adder comes before the address.
- The gap that [4 IIgs #11] describes, when the odd oscillator of a swapping pair hands over to the even one, follows
  from serving them in order.
- Table 5-5 has sync mode halt at the end, where the text has the pair start its tables again together. MAME has it go
  on, and so does this model, as a halted pair would have nothing to synchronize. MAME has an even oscillator start the
  one below it again; the book's pairs, an even one and the one above it, are followed.
- Sync mode with amplitude modulation is only named by the Toolbox Reference. MAME has an odd oscillator set the volume
  of the next one up. Not modeled.
- The ROM clears the interrupts by reading the interrupt register 35 times (`$FF7F6F`), so a read clears one. Its
  handler (`$FFB915`) reads the register twice for one interrupt, as the GLU gives a byte one read late, and loses what
  the second read fetches. No document says why that is never another oscillator's interrupt. Here none shows for six
  services after a read that clears one. At the fast speed the 35 reads come closer together than that, so they clear
  only some of 32 waiting interrupts.
- A 256-byte table sounds at the book's frequency here: 164.7 Hz for `$0334`, with all 32 oscillators enabled. MAME
  0.289 gives 165.3 Hz, as it takes one byte less than the table off when it wraps.
- The volume works the amplifier's control pin through four resistors [6, sheet 8], for the speaker too. The control's
  curve is in no document here, so its 16 steps are taken as equal.

## Phases

The groundwork (phase 1) and the chips need nothing from the machine. Each machine phase ends with a review and a
comparison against MAME.

### 0. Fixtures and references

Under the fixture root (`%USERPROFILE%\Retrocore`), never committed to Retrocore, with copies in the private `plans`
repository's `RetroCore/assets`, each folder with a `README.txt` of sources and hashes.

- **`docs/apple2gs`:** fetched 2026-12-18: the documents [listed above](#the-documents), with their text. Still to
  find: the ones listed after them.
- **`apple2gs-roms`:** the ROM sets above, with a `mame` ROM path for the oracle.
- **`apple2gs-disks`:** System 6.0.1 (800K), a System Disk 1.x and 3.x/4.x for ROM 00/01, ProDOS 8 on 3.5-inch and
  5.25-inch disks, Apple's IIgs demo disks, and a few programs that lean on the hardware (Super Hi-Res paint, a DOC
  music program).

Then, from the documents (and the dumps where they hold the answer):

- The exact fast and slow cycle timing: the FPI's clock, the refresh's period and stall, how a slow cycle lines up
  with the Mega II's cycle and how long the 65C816 waits, from [1 ch. 2] [1 ch. 8 timing] and the schematics [6].
- The memory map's details: ROM 01's on-board fast RAM banks, bank wrapping, what a read of nonexistent memory
  returns, the language card in banks `$00`/`$01`/`$E0`/`$E1`, `$C071`-`$C07F`'s ROM vectors, and which I/O addresses
  are fast [1 ch. 3] [2 App. E].
- Shadowing's exact pages and the "inhibit I/O and language card" bit [1 ch. 2-3].
- The DOC's clock, its oscillators' scan time and sample rate, and the Ensoniq anomaly [1 ch. 5] [4 IIgs #11].
- The 50740: confirm the dump is 3 KB of its ROM with the vectors where [10] puts them, its timers and ports, and how
  the ADB GLU's registers meet its ports; find the M50741's data sheet.
- The clock chip: that the IIgs's is the Mac's 256-byte part [2], so one model serves both.
- The VGC's interrupts' exact moments, and Super Hi-Res's line timing against the Mega II's [1 ch. 4] [4 IIgs #39].
- The Control Panel's battery RAM layout [2 App. G].
- Whether MAME's `apple2gsr1` and `apple2gs` reach the Finder of System 6.0.1 and pass the self-test (their status is
  the oracle's limit).

### 1. Groundwork

- The slot-card interface and the IIe's memory switches as shared types, with the existing cards moved onto them; the
  IIe's tests green with no change in timing (decision 6).
- The W65C816 core made usable by a machine: its internals open to the machine project, slow cycles by stretching the
  clock, interrupts, the stepper and debug target pieces a machine needs.
- `Retrocore.Cpu.M740`: the 740 instruction set and timing [11], with its tests; then the M50740's timers, ports and
  interrupts [10].
- `Es5503` and the Sound GLU, tested from [1 ch. 5]'s register tables with synthetic wavetables.
- The shared chips from decision 3 if the Mac plan has not built them: `Iwm`, `SonyDrive`, the clock chip.

### 2. The core machine

- `Apple2gsBus` and `MegaII`: the map, slow and fast cycles, shadowing, the Speed, Shadow, State and Slot registers,
  the IIe's switches, ROM 01, the IIe video modes, the speaker, the game port, interrupts.
- ROM 01 from reset to the Control Panel and the boot scan's "Check startup device", with the keyboard through a
  temporary stand-in for the keyboard microcontroller; traces compared with MAME's from reset.
- Applesoft at the `]` prompt; the Monitor's `*`, its 65C816 extensions; at 1 MHz and 2.8 MHz.

### 3. ADB

- The 50740 running its firmware behind `AdbGlu`; the ADB bus, keyboard and mouse; the ROM's commands; typing, repeat,
  Control-Reset, Control-Open Apple-Escape to the Desk Manager [2 ch. 8] (its keys read from the scan); the mouse
  firmware.

### 4. Super Hi-Res

- The VGC: Super Hi-Res in both modes with fill and dithering, colored text and border, the scan-line and one-second
  interrupts; the Desktop's screen size for the border.

### 5. Sound

- The DOC and Sound GLU in the machine, its interrupt, mixed with the speaker; checked against MAME's audio.

### 6. Disks and slots

- The IWM in Disk II mode with 5.25-inch drives (built-in slot 6), then 3.5-inch drives (built-in slot 5) with
  SmartPort; ProDOS 8 from both; the existing cards in slots; then System 6.0.1 to the Finder.
- The self-test passing on ROM 01.

### 7. The rest of the board

- The clock and its battery RAM saved with the machine; the SCC's ports on `ISerialLine` (a terminal, a printer);
  AppleTalk left off (the Control Panel's choice).

### 8. The debugger and the tools

- `Apple2gsDebugTarget`: the 65C816's registers, memory through the bus without side effects (banks, shadowing, slow
  RAM), the call stack, the media slots that snapshot, lock and save.
- Tool and GS/OS call names (decision 8); the extension, Start Machine, the Desktop with the IIgs keyboard.
- ROM 03 (the 1 MB model, the M50741 and its firmware) and ROM 00.

### 9. ROM sources

- ROM 01's 128 KB as native 65C816 source, byte-identical, with the Firmware Reference's and Toolbox References'
  names, starting where the IIe's sources already cover bank `$FF` and converting module by module; then ROM 03's
  additions. Each lets the machine launch and test without dumps.

### 10. Later

- Accelerators (Applied Engineering's TransWarp GS, the ZipGS), more RAM on the expansion card, the Apple II
  Workstation Card and Apple IIe Card for comparison, MIDI on the serial ports, the Apple 3.5 controller's IIgs paths
  ([Apple2.md](../Apple2.md#apples-card-in-full)), UniDisk 3.5s, AppleTalk, the ImageWriter II.
