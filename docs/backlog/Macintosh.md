# Backlog: the early Macintosh (128K, 512K, Plus and SE)

Status: **phases 2 to 5 started 2026-12-22.** The 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic start the
Finder and run in the debugger, the extension and the Desktop; the [progress](#progress) section has the detail. The
proposed decisions below go ahead as written unless Jeremy changes them; each phase ends in a review.

The original Macintosh (1984) is a 68000 at 7.8336 MHz with 128 KB of memory, 64 KB of ROM, a 512-by-342
black-and-white screen drawn from main memory, a sound generator that also reads main memory, a 6522 VIA for the
keyboard, mouse, clock and sound, a Z8530 SCC for the two serial ports and the mouse's interrupts, and Apple's IWM
driving a single-sided 400K Sony drive [2 Overview] [1 ch. 3]. There is almost no glue beyond that: a few PALs decode
the address space, interleave the video's and the sound's reads of memory with the processor's, and make the clocks [1
ch. 3, "PALs in the classic Macintosh computers"]. The Macintosh 512K (1984) is the same board with 512 KB. The
Macintosh Plus (1986) has 1-4 MB, a 128 KB ROM, the 800K double-sided drive, a SCSI port (an NCR 5380) and a new
keyboard. The Macintosh SE (1987) keeps the 68000 and the screen but replaces the PALs with the BBU (an Apple custom
chip) and the GLU (a programmable logic array), replaces the keyboard and mouse ports with the Apple Desktop Bus, takes
a second internal drive and adds a processor-direct slot; its ROM is 256 KB [1 ch. 3, 4, 8].

Retrocore already has most of what this needs. The 68000 core is complete and conforms to the SingleStepTests suite;
the Lisa brought the 24-bit debugger, the VIA and SCC, Sony GCR tracks, the Sony drive's register model with the 800K
drive's zones, DiskCopy images and the 68000's call stack; and the Lisa already runs Macintosh system software through
MacWorks ([Lisa.md](../Lisa.md)). What is new is the Mac's own glue and timing, the IWM, the 5380,
the real-time clock, the keyboard and ADB, and the machines themselves.

The goal is the Lisa's level of support:

- the 128K, 512K, Plus and SE, each running Apple's ROM to the Finder of the system software it shipped with;
- the keyboards and mice of each (the Plus's and earlier's serial keyboard and keypad, the SE's ADB keyboard and
  mouse), sound, the serial ports, the real-time clock with its parameter RAM kept between runs;
- 400K and 800K floppy disks that save, and SCSI hard disks on the Plus and SE;
- the debugger at the 68000's level with the Toolbox's trap names, the extension, Start Machine and the Desktop;
- the machines designed from Apple's documentation, with MAME run only as an oracle to compare against.

## How it is designed

The project's standing rule: implement from documentation first, not by porting.

1. **The documents come first.** Each part is designed, and its tests written, from Apple's manuals, specifications,
   engineering drawings and schematics and the chip makers' data sheets, listed below and kept in the plans
   repository's `RetroCore/assets/docs/macintosh` (fetched 2026-12-18, each with its text), and from the ROM dumps'
   contents. The design records which document and section each behavior comes from, as this plan does with numbered
   citations: [1 ch. 4] is chapter 4 of document 1. Where the documents leave a question open, it is listed in phase 0
   to be answered from them, or taken to Jeremy before going further.
2. **Permissive emulator code comes only afterwards.** Once a part is designed and its tests exist, permissively
   licensed emulator code for that part may be read to check it or to settle what the documents leave open: MAME's
   Macintosh files checked so far are BSD-3 by their own license lines (`mac128.cpp`, `macrtc.cpp`, `macadb.cpp`,
   `macscsi.cpp`, `egret.cpp`, `machine/iwm.cpp`, `machine/swim1.cpp`, `machine/ncr5380.cpp`, `machine/z80scc.cpp`,
   `machine/6522via.cpp`, `imagedev/floppy.cpp`, `formats/ap_dsk35.cpp`, `bus/adb/adb.cpp` and `bus/mackbd/*`), and
   each other file is checked the same way before it is opened. What such code teaches beyond the documents, and the
   implementation uses, is credited: a THIRD-PARTY-NOTICES entry and a remark on the class. Confirming what the
   documents already say is fact checking and needs no credit. Nothing is ported or translated.
3. **Copyleft code is never read.** Mini vMac and PCE (GPL) and any other GPL, AGPL or LGPL emulator source are not
   opened, and nothing is taken from them. Other emulators (Snow, Clock Signal and the like) have their licenses
   checked from their own files before anything else in them is opened, and a source with no license is treated as
   copyleft.
4. **Oracles are compared by behavior.** MAME runs as a separate program that produces traces, screens and sound to
   compare against. Where it and the documents differ, the documents decide, and the plan records what each says.

### The documents

In the plans repository's `RetroCore/assets/docs/macintosh` unless noted; its `README.txt` gives each one's source,
size and hash. The text beside each scan is OCR, so each number taken from it is checked against the scan.

1. `guide-mac-family-hardware-2e`: *Guide to the Macintosh Family Hardware*, second edition (Apple, 1990): the
   address maps, interrupts, general logic (PALs, BBU, GLU) and real-time clock (ch. 3), the VIA's bits on each model
   (ch. 4), memory and RAM timing (ch. 5), the Plus's mouse and keyboard (ch. 7), ADB (ch. 8), the floppy interfaces
   (ch. 9), serial (ch. 10), SCSI (ch. 11), the built-in display (ch. 12), sound (ch. 13) and the SE's
   processor-direct slot (ch. 14).
2. `inside-macintosh-hardware-1985-02`: *Inside Macintosh*, "The Macintosh Hardware", second draft (Apple, February
   1985): the 128K's and 512K's video, sound, SCC, mouse, keyboard and keypad protocol, disk interface and drive
   registers, real-time clock, VIA, startup and equates.
3. `inside-macintosh-vol1-1984`: *Inside Macintosh* Volume I (1984): the Toolbox, its traps and globals.
4. `inside-macintosh-vol2-1984`: *Inside Macintosh* Volume II (1984): the Memory, Device, Disk, Sound, Serial,
   Vertical Retrace and File Managers, and their traps and globals.
5. `mac-hardware-memory-map-1983-04-13`: *Macintosh Hardware Memory Map*, Burrell Smith and Brian Howard (13 April
   1983): the overlay and normal maps and the device decoding, from the year before release; each address is checked
   against [1] and [2].
6. `mac-keyboard-spec-1983-11`: *Macintosh Keyboard Specification* (Apple, revision B, November 1983).
7. Schematics, in `schematics/`: the 128K/512K logic board (050-0073-C), the Plus's (050-0159-A, and four sheets),
   one sheet of the SE's logic board and its expanded view, a logic schematic 820-0086-00, and the Apple 3.5 and Sony
   400K drives'; and, beside the other documents, `early-mac-schematics` (logic and video circuits).
8. `iwm-spec-1982`: *IWM Specification* (Apple, 1982).
9. `iwm-343-0041-A-drawing-1984`: the IWM's engineering drawing 343-0041-A (Apple, February 1984).
10. `iwm-undocumented-features`: *IWM: Some Undocumented Features* (Apple, April 1984).
11. `software-control-of-iwm`: *Software Control of the Disk II or IWM Controller* (Apple, May 1984).
12. `sony-400k-disk-699-0285-A-1984-12`: the 400K drive's specification 699-0285-A (Apple, December 1984).
13. `sony-800k-ds-ers-699-0321-1985-08` and `sony-800k-ds-ers-669-0452-A-1986-09`: the 800K double-sided drive's
    external reference specifications (Apple, 1985 and 1986).
14. `mac-v-iigs-sectors`: *Macintosh versus IIgs Sector Sizes and Two-to-One Interleave* (Apple, May 1988).
15. `swim-chip-spec-1987-07` and `swim-chip-users-ref-1988-01`: the SWIM's specification and user's reference
    (Apple, 1987-1988), for the SE FDHD.
16. `hd20-directly-connected-disks-spec-1.2a` and `hd20-software-protocol-1985-03`: the Hard Disk 20 on the floppy
    port (Apple, 1985). The first is the one that was followed.
17. `ncr5380-53c80-design-manual-1986-03`: *NCR 5380-53C80 SCSI Interface Chip Design Manual* (NCR, March 1986).
18. `z8530-scc-technical-manual-1986-09`: *Z8030/Z8530 SCC Technical Manual* (Zilog, September 1986).
19. `r6522`: Rockwell's R6522 data sheet (the 128K's VIA is a Synertek SY6522 by [2], a Rockwell or VTI
    6522 on every classic machine by [1 ch. 4], and an Apple custom version on the SE [1 ch. 4]).
20. `mac-technical-notes-1986` and `mac-technical-notes-1987`: Apple's *Macintosh Technical Notes* for those years.
21. `classic-mac-tech-info-2002` (third party, a secondary source): the analog board's video, sweep and power circuits.
22. `apple-drive-command-and-status-codes` (written from the SWIM3 driver; secondary): the Sony drives' registers.
23. `inside-macintosh-vol3-1985`: *Inside Macintosh* Volume III (1985): its chapter 2, "The Macintosh Hardware",
    supersedes [2].
24. `inside-macintosh-vol4-1986`: *Inside Macintosh* Volume IV (1986): the Plus and 512K enhanced, their 128 KB ROM,
    SCSI Manager, 800K disks, HFS, the new keyboard and the new clock chip.
25. `inside-macintosh-vol5-1986`: *Inside Macintosh* Volume V (1986): the SE and II, the ADB Manager (text only in
    the plans repository; its 127 MB scan is fetched from the URL its README gives).
26. `designing-cards-drivers-mac-ii-se-1987`: *Designing Cards and Drivers for the Macintosh II and Macintosh SE*
    (Apple, 1987): the SE's expansion bus, the 96-pin processor-direct slot.
27. `pic-series-data-manual-1983`: *PIC Series Microcomputer Data Manual* (General Instrument, 1983): the PIC1650
    family, including the PIC1654 (512 × 12 ROM, 32 × 8 RAM).

28. `macse-prototype-developer-manual-1986`: *Freeport (Macintosh SE) Prototype Developer Manual* (Apple, July
    1986): the SE against the Plus, its gate array's address decoding and DTACK timing, the ADB transceiver's states,
    SCSI, the expansion slot.
29. `freeport-supplemental-documentation-1986-12`: *Freeport Supplemental Documentation* (Apple, December 1986): the
    SE's expansion slot signals and timing.
30. `front-desk-bus-rev-3.1-1984-10-29` and `fdb-specification-rev-b-proposal-1985-06-13`: ADB's specification under
    its working name, the Front Desk Bus (Apple, 1984 and 1985): commands, bus timing and modulation.
31. `patents/`: Apple's ADB patents US 4,875,158, 4,910,655, 4,912,627 and 4,918,598 (scans).
32. `pals/`: hardware evidence, not documents: the JEDEC fuse maps of the PALs of a 1983 128K production prototype and
    a 512K prototype, and notes on the Plus's 341-0522-A HAL (third-party, unverified).
33. In `docs/scsi`: `scsi-1-ansi-x3.131-1986`: *Small Computer System Interface (SCSI)*, ANSI X3.131-1986, the
    `apple-scsi-development-package-1.0-1986` (Apple, APDA, 1986): the driver and partition maps, and what the Plus's
    ROM asks of a disk, and the `seagate-st225n-product-manual-1986-02`: the commands of a 20 MB disk of the time.
34. `inside-macintosh-files-ch2`: *Inside Macintosh: Files* (Apple, 1992), chapter 2, "Data Organization on Volumes":
    HFS's B*-trees, catalog and extents.
35. Not in the plans repository: *Macintosh Binary Transfer Format "MacBinary II" Standard Proposal* (1987),
    `mac-binary-ii.txt` in the info-mac archive's `dev/info`. Its mirrors weren't reachable, so the header's offsets are
    from excerpts and secondary descriptions, and are to be checked against it.
36. In `docs/imagewriter`: *Apple ImageWriter User's Manual, Part I: Reference* (Apple, 030-0730-B): the commands,
    the characters' dots and the handshake. The *ImageWriter II Owner's Guide* there tells the later printer's apart.
37. `macintosh-classic-service-manual`: Apple's service procedures for the Macintosh Classic: its parts, memory and
    drives.
38. `macintosh-classic-special-options-z030-4042-a`: Apple's booklet for its owners.
39. `macintosh-classic-developer-note`: *Macintosh Classic Developer Note* (Apple): what its board and its ROM have that
    the SE's don't.

Not found (searched December 2026: archive.org, Bitsavers, vintageapple.org): the *Macintosh Family Hardware
Reference* (1988; archive.org lends it only, and [1] supersedes it), and any specification of the real-time clock chip
beyond the command descriptions in [2] [23] [1 ch. 3] (and the 256-byte part's in [24]). The keyboards' and
keypad's protocol is in [6] [1 ch. 7] [23].

## The hardware

From the documents above, cited by number and section. Phase 0 answers the questions this table leaves open.

| Part | What it is |
| --- | --- |
| CPU | A 68000 at 7.8336 MHz on every model [2] [1 ch. 3]; the PALs (the SE's BBU) generate it and the SCC's 3.672 MHz clock [1 ch. 3]. |
| Address map (128K, 512K, Plus) | Four 4 MB quarters: RAM from 0, ROM at `$400000` (`romStart`), the SCC (`$9FFFF8` read base, `$BFFFF9` write base), the IWM (`dBase`) and the VIA (`vBase` `$EFE1FE`, its registers every `$200`) [2 Summary]; each device repeats through its block [2 Overview]. The Plus adds the 5380 at `$580000` [1 Fig. 3-2]. At reset the overlay maps ROM at 0 (`$000000`-`$01FFFF`) until the VIA's vOverlay bit is cleared [1 ch. 3]. Everything below `$E00000` ends with DTACK, everything above with VPA (the VIA, an E-clock part, and the interrupt autovectors at `$FFFFF0`-`$FFFFFF`), and no access ever bus-errors [1 ch. 3]. A read in `$F00000`-`$F7FFFF` is the "phase read" the startup code uses to check the clocks' phase, which a word access to the SCC shifts [1 ch. 3]. |
| Address map (SE) | The overlay covers `$000000`-`$03FFFF` and ends at the first access to `$400000`-`$5FFFFF`, not by a VIA bit; the BBU withholds DTACK in SCSI pseudo-DMA until the 5380's DRQ, lets a processor-direct-slot card stretch it, and asserts a bus error once DTACK has been held off 265 ms after AS, certainly by 284 ms [28] [1 ch. 3, "Address map for the Macintosh SE computer"]. DTACK falls on 4-clock slots; RAM only on 8-clock boundaries, held off until a video or sound fetch ends; the SCC's DTACK 8 clocks later, and a second SCC access held off 36 cycles after the first one ends [28]. |
| Interrupts | Level 1 the VIA, level 2 the SCC, and the programmer's interrupt switch higher, each autovectored (vectors `$19`-`$1F`) [1 Table 3-1]. The PALs drop the VIA's /IPL0 while the SCC asserts /IPL1, so level 3 (VIA and SCC) appears only briefly before becoming level 2 [1 Table 3-1, note]; the SE's BBU does the same [1 ch. 3]. On the SE the 5380's IRQ joins level 1, masked by the VIA's PB6 [1 Table 3-2, Table 4-12]. |
| RAM | 128 KB or 512 KB (128K, 512K), 1-4 MB in SIMMs (Plus, SE) [1 ch. 5]. The video's and the sound's reads share it with the processor: during a line's active part every other RAM access is the video's (classic) or one long-word access in four (SE), and the access just before each line is the sound's and the disk speed's; RAM's average access rate for the processor is about 6 MHz on the 128K [2 Overview], 2.56 MB/s on the Plus and 3.22 MB/s on the SE [1 ch. 5]. ROM is never shared [2]. |
| ROM | 64 KB (128K, 512K), 128 KB (512Ke, Plus), 256 KB (SE), two byte-wide chips on the 68000's high and low bytes [1 ch. 5]. |
| Video | 512 × 342, one bit a pixel, a 0 white; pixels at 15.6672 MHz, 512 visible and 192 blanked a line (44.93 µs, 22.25 kHz), 342 lines and 28 blanked a frame (60.15 Hz); a 21,888-byte buffer read 32 words a line, bit 15 leftmost [2 The Video Interface]. Two buffers: main at `$1A700` and alternate at `$12700` on the 128K, `$60000` higher on the 512K, at the top of memory on the others; PA6 (vPage2) picks [2] [1 Table 4-2]. Vertical blanking interrupts through the VIA's CA1 [2]; the classic machines' PB6 (vH4) reads horizontal blanking [1 Table 4-11]. |
| Sound | One word of the sound buffer is read each line (370 a frame, including the "virtual" lines of vertical blanking); its high byte is a pulse width, filtered and attenuated by PA0-PA2 (vSound), and PB7 (vSndEnb) turns it off, which timer 1's square-wave output can toggle for a tone [2 The Sound Generator] [1 ch. 13]. Main buffer at `$1FD00` (128K), alternate at `$1A100`, chosen by PA3 (vSndPg2) [2]; the SE has no alternate sound buffer (PA3 is vSync) [1 Table 4-3]. |
| Disk speed | Each sound word's low byte is a PWM value for the 400K drive's motor speed, so the 400K drive turns at the speed the software writes [2] [1 ch. 3]. The 800K drive sets its own speed per zone, but on 699-0326 units its read data is gated by the PWM line and is invalid within 5 ms of PWM pulses starting [13 3.4.9]. |
| VIA | One 6522 at `vBase`, clocked at the 68000's E clock, 783.36 kHz [1 ch. 4], 1.2766 µs a count [2]. Port A (classic): PA7 SCC wait/request (both channels wire-ORed), PA6 vPage2, PA5 the drives' SEL line, PA4 vOverlay, PA3 vSndPg2, PA0-PA2 volume [1 Table 4-2]; the SE's PA4 picks the upper or lower internal drive and PA3 is vSync [1 Table 4-3]. Port B (classic): PB7 vSndEnb, PB6 vH4, PB5/PB4 the mouse's Y2 and X2, PB3 the mouse button, PB2-PB0 the clock's enable, clock and data [1 Table 4-11]; the SE's PB6 masks the 5380's IRQ, PB4-PB5 are the ADB state lines ST0/ST1 and PB3 is the ADB interrupt [1 Table 4-12]. The shift register talks to the keyboard (classic) or the ADB transceiver (SE) on CB1/CB2 [2] [1 ch. 7-8]. CA1 is vertical blanking, CA2 the clock's one-second interrupt [2]. |
| SCC | A Z8530 at `$9FFFF8`/`$BFFFF9`, its PCLK and both RTxC at 3.672 MHz [2]; port A (modem) has the higher interrupt priority [2]. The mouse's X1 and Y1 drive the DCDs of channels A and B, interrupting on each edge, with X2 and Y2 on the VIA giving the direction [2 The Mouse]. W/REQ of both channels reaches PA7 for polled serial during disk I/O [1 ch. 4]. |
| IWM | The Integrated Woz Machine [8] [9]: the Disk II's state machine in one chip with a mode register (latch mode, asynchronous mode, 7 MHz or 8 MHz clock, timer), at `dBase` with its 16 switches on odd addresses `$200` apart [2 The Disk Interface]. Its CA0-CA2 and LSTRB, with the VIA's SEL, select and strobe the drive's registers [2] [12]. The SE picks one of two internal drives with PA4, through the GLU's drive enables [1 ch. 3] (ch. 4 says the BBU's). |
| Drives | The 400K single-sided drive [12], speed from PWM; the 800K double-sided drive (Plus, SE, 512Ke) [13] with its own speed zones; Sony GCR, 12 sectors a track on the outer tracks down to 8 on the inner, 524-byte sectors whose first 12 bytes are a tag [12] [13]; the Mac's and the IIgs's sector timing differ [14]. The registers (status and commands by CA2, CA1, CA0 and SEL) are the ones `LisaSonyDrive` already models [2] [22]. |
| Real-time clock | Apple's custom chip on PB0-PB2: a 4-byte seconds counter, parameter RAM kept by a battery (20 bytes on the 128K and 512K, 256 bytes on the 512Ke, Plus and SE), a write-protect register, a serial command protocol clocked by software, and a one-second interrupt on CA2 [2 The Real-Time Clock] [1 ch. 3]. |
| Keyboard (128K-Plus) | A serial keyboard on the VIA's CB1 (clock) and CB2 (data): the keyboard clocks every bit both ways, eight 330 µs cycles to the Mac and eight 400 µs cycles from it, after the Mac pulls the data line low; commands Inquiry, Instant, Model Number and Test, and the key transitions; the M0120 keypad sits between the keyboard and the Mac [2 The Keyboard and Keypad] [6] [1 ch. 7]. |
| Mouse (128K-Plus) | Quadrature on the SCC's DCDs and the VIA's PB4-PB5, button on PB3 [2] [1 ch. 7]. |
| ADB (SE) | A transceiver microcontroller, clocked at 3.672 MHz [1 ch. 3] (a General Instrument PIC1654 [27], as [phase 0 found](#what-phase-0-found): Apple's documents don't name the part) between the VIA's shift register and the single-wire bus: the VIA drives its state on ST0/ST1 (0 new command, 1 even byte, 2 odd byte, 3 idle (the power-up state), in which it repeats the last Talk, by [28] every 16.7 ms and by its firmware every 10) [28], it raises the ADB interrupt on PB3, and the bus carries Talk, Listen, SendReset and Flush to up to 16 addressed devices with their registers 0-3, service requests and collision detection [1 ch. 8]. The Apple Standard Keyboard and Mouse are the devices [1 ch. 8]. |
| SCSI (Plus, SE) | An NCR 5380 [17] at `$580000`, its registers on A4-A6, with a pseudo-DMA access that the Plus's software paces by polling and the SE's BBU paces with DTACK [1 ch. 3, 11]. |
| Expansion | The SE's 68000 processor-direct slot [1 ch. 14]; nothing on the classic machines beyond the serial ports and the floppy port (where the Hard Disk 20 also attaches [16]). |
| Switches | Reset and the programmer's interrupt switch [1 ch. 3]. |

### The ROM sets

None may be committed. Phase 0 fetches dumps (MAME's sets are one source; it names its files and hashes, as below) and
records their file names and hashes in the plans repository's `RetroCore/assets/mac-roms`.

| Machine | ROM | Files (MAME's names) |
| --- | --- | --- |
| 128K | 64 KB | `342-0220-a.u6d`, `342-0221-a.u8d` |
| 512K | 64 KB | `342-0220-b.u6d`, `342-0221-b.u8d` |
| 512Ke, Plus | 128 KB (revisions 1-3) | `342-0341-a/b/c.u6d`, `342-0342-a/b.u8d` |
| SE | 256 KB | `macse.rom` |
| M0110 keyboard | 1 KB (Intel 8021) | `ip8021h_2173.bin` |
| M0110A keyboard | 1 KB | `341-0332-a.bin` |
| SE's ADB transceiver | 1 KB (PIC1654S) | `342s0440-b.bin` |

## Proposed decisions

1. **One machine project for all four.** `Retrocore.Machines.Macintosh`, with machine ids `mac128k`, `mac512k`,
   `macplus` and `macse`, and the 512Ke (the 512K with the Plus's ROM and an 800K drive) as an option of `mac512k`. A
   model record carries what differs: the RAM sizes, the ROM, the drive kinds, the clock's parameter RAM size,
   keyboard or ADB, SCSI, and the glue
   (the PALs' map or the BBU's). The 128K is built first: it has the least hardware and the best documentation [2].
2. **The glue is one bus class over one timing model.** `MacBus` decodes each model's map above and ends each cycle
   as the hardware does (DTACK, VPA, the SE's wait for DRQ and its bus error). One
   `MacVideo` counts pixels, lines and frames, fetches the video's, the sound's and the disk speed's words, and gives
   the processor the RAM slots it doesn't use, as wait clocks on the signalled bus (`ISignaledBus`, `BusResponse`),
   so a program's timing in RAM differs from its timing in ROM as on the machine [2] [1 ch. 5]. The phase read and
   the SCC's phase shift are kept as documented, with the clocks always in phase.
3. **Chips are shared, in `Retrocore.Machines.Chips`.** The existing `Via6522` and `Scc8530` (which gains what the Mac
   uses and it lacked: the status-modified vector in RR2 and W/REQ, now built [18]; its DCD interrupts, which the
   mouse uses, already exist); a new `Iwm` from the IWM specification and drawing [8] [9] [10] [11], which the SWIM of
   the 3.5 controller's hardware mode ([Apple2.md](../Apple2.md#apples-card-in-full)) contains and a later IIc also needs;
   `SonyDrive`, moved from `LisaSonyDrive` (which has the 400K drive's speed byte and the 800K drive's zones and sides)
   and given the Mac's source of the 400K drive's speed, the PWM value from RAM [12] [13]; a new `Ncr5380` with a
   `ScsiBus` and a SCSI hard disk over `IBlockDevice` [17] [33]; and a new `MacRealTimeClock` [2] [1 ch. 3].
4. **Keyboards at the protocol level; the ADB transceiver runs its firmware.** The serial keyboards and keypad are
   modeled from their protocol [2] [6] [1 ch. 7], which is all the Mac sees of them; their 8021 firmware is not run.
   The SE's ADB transceiver sits between the ROM's ADB Manager and the bus with timing the ROM depends on, so it runs
   its 1 KB firmware on a new PIC1654S core built from GI's data manual [27], as the Lisa's COP421 runs its firmware;
   if phase 0 finds the part is not a PIC1654, the transceiver is modeled from the ADB chapters and specifications
   [1 ch. 8] [25] [28] [30]. The ADB keyboard and mouse are modeled as devices from the same chapters.
5. **The 68000 debugger learns the Toolbox.** Line-A instructions disassemble with their trap names, the call stack
   steps through a trap's dispatch, and a step over a trap stops after it, with the names from *Inside Macintosh* [3]
   [4] [23] [24] [25]. The low-memory globals get names in memory views.
6. **ROMs outside the repository, sources later.** Tests that need Apple's ROMs read them from `RETROCORE_MAC_ROMS`,
   as the Lisa's read `RETROCORE_LISA_ROMS`, and are Inconclusive without it; hardware tests use synthetic programs
   written here. The Mac's ROMs are 64-256 KB of Toolbox, far larger than the Lisa's boot ROM, so their SDK sources
   (byte-identical native source with *Inside Macintosh*'s names, as the Lisa's `BootRom.asm` is) are a late phase of
   their own (phase 7), starting with the Plus's ROM, which also runs the 512Ke. Once a ROM has a source, the launch
   and the tests take the SDK's build when the dump is missing, as every other machine's do.
7. **Media.** 400K and 800K disks as DiskCopy 4.2 images (`DiskCopyCodec` exists) and raw sector images; SCSI disks as
   raw images with Apple's partition map; the MFS (400K) and HFS volume formats read, and their files changed
   (phase 6). System software comes from Apple's own releases, with their provenance recorded in phase 0.

## Shape in the code base

A new machine project, `Retrocore.Machines.Macintosh`, with `MacintoshMachine`, `MacModel`, `MacBus`,
`MacVideo` (video, sound and disk-speed fetches), `MacAudio`, `MacKeyboard` (the serial protocol), `MacMouse` and
`AdbTransceiver`; `MacDebugTarget` in `Retrocore.Hosting`; in `Retrocore.Machines.Chips`, `Iwm`, `SonyDrive`,
`Ncr5380`, `ScsiBus`, `ScsiHardDisk`, `MacRealTimeClock` and, shared with the IIgs, `AdbKeyboard` and `AdbMouse`; and,
for the SE's transceiver, the CPU project `Retrocore.Cpu.Pic1650`.

What it reuses:

- **The 68000 core** (`Retrocore.Cpu.M68000`) with its signalled bus, autovectored interrupts and VPA cycles, as the
  Lisa uses them.
- **`Via6522`** (its shift register in the external-clock modes for the keyboard) and **`Scc8530`**.
- **`LisaSonyDrive`'s register model, speeds and sides, `SonyGcrTrack`, `DiskCopyImage` (with its 12-byte tags) and
  `DiskCopyCodec`.**
- **The Lisa's debugger work:** 24-bit memory views, `M68000Stepper` and `M68000CallStack`, the debug target's shape
  (`LisaDebugTarget`), the desktop window's mouse and screen, ejecting slots.
- **The device model, extension and Desktop**, unchanged in shape: catalog entries, key maps and icons for each model.

## Evidence

- **Apple's documents** above, for every part's design and tests, each behavior recorded with the document and
  section it comes from.
- **MAME** (the cloud cache's 0.289, `/usr/local/bin/mame-0.289`, which has `mac128k`, `mac512k`, `mac512ke`,
  `macplus`, `macse` and `macsefd`) as the trace and screen oracle, run as a program with a Lua script like
  `LisaOracle.lua` that logs each instruction from reset, and the frames, to compare against. Where MAME and the
  documents differ, the documents win and the plan records what each says.
- **The ROMs' own startup.** The ROMs show a sad Mac when startup fails [2 System Startup] [20]; where its codes are
  documented (phase 0 looks), they say what failed, as the Lisa's boot ROM's error codes did.
- **The Lisa's MacWorks runs.** The same system disks the Lisa runs under MacWorks (in the plans repository's
  `lisa-disks/macworks`) are a known-good set.
- **Disk images and system software**: Apple's releases (System 1.x-3.x for the 128K and 512K, System 3.x-6.x for
  the Plus and SE), and MAME's Macintosh software lists, each list's license checked from its own file before it is
  used as a list of dumps.

## Progress

- **The 128K's and 512K's board** (phases 0 and 2): `MacintoshMachine` with `MacBus`, `MacVideo`, `MacModel`
  and the real-time clock's 20-byte part. Apple's ROMs for both test the machine and reach the disk with the blinking
  question mark, whose two screens are the same as MAME's (`MacintoshMachineTests`). From reset to where the 128K's
  ROM first lets interrupts in, some 928,000 instructions, it runs the same ones as in MAME (`MacOracleTests`),
  leaving out its beep's waits for vertical blanking. MAME's machine has no memory waits, so the clocks aren't
  compared: the waits the board gives are checked against the PALs, and those of the VIA's cycles against the 68000's
  manual.
- **Sound, the keyboard, the keypad and the mouse** (phase 2): `MacAudio`, `MacKeyboard` and `MacMouse`. With Apple's
  ROM, the beep is MAME's 602 Hz for the same time, the keys, the button and the pointer reach low memory, and the
  keyboard's model, `$03`, is what Apple's own keyboard firmware gives in MAME.
- **The 400K drives** (phases 1 and 2): `SonyDrive` as the 400K drive, `MacDrives` on the IWM and `MacDiskSpeed`, with
  the disks as DiskCopy images, whose tags the Mac uses. Apple's ROMs start the Finder of the MacWorks XL System Disk
  on both models, with the same screen as MAME's, and the Finder initializes a blank disk in the external drive
  (`MacDrivesTests`).
- **The SCC's vector** (phase 1): RR2 read on channel B has the interrupt's status, high or low.
- **The serial ports** (phases 1 and 2): `SccSerialPort`, shared with the Lisa and the IIgs, on both channels, and
  the SCC's W/REQ as a request, on PA7. The ROM's serial driver, called by a program on a test disk, sends and receives
  at the 9600 baud setting (9,562.5) on each port and holds its output for the CTS handshake (`MacSerialPortsTests`).
- **The debugger's launch** (phase 5): `MacDebugTarget`, for a launch's `machine` of `mac128k`, `mac512k`, `macplus` or
  `macse`, with the `model` (`512ke`), `ramKilobytes`, `hardDisks`, `hd20Disks`, `disks`, `externalDrive`,
  `upperDrive`, `parameterMemory`, `time`, `imageWriter`, `localTalk` and `sound` options, breakpoints and the call
  stack in the ROM and RAM, and programs loaded once the ROM has set up the system (`MacDebugTargetTests`).
- **The Hard Disk 20** (phase 8): `MacHardDisk20`, on the external drive port of all but the 128K, with others and the
  floppy drive after it, from [16] and the driver in the Plus's ROM. The Finder initializes it, the 512K enhanced, the
  Plus and the SE start from it, and the 512K does with Apple's startup disk, whose test of the drive it passes
  (`MacHardDisk20Tests`).
- **The SE FDHD** (phase 8): the SE with `Swim` [15] in the IWM's place and `SonyDrive`'s SuperDrives, both made for the
  Apple II's 3.5 disk controller; chapter 9 of [1] has their connection. It is a `model` of `macse`, `fdhd`, on
  MAME's `macsefd` set or the SDK's build of its ROM, 91% of which is the SE's. The ROM starts System 6.0.8 from 800K
  and 1.4 MB disks and from a Hard Disk 20, and the Finder initializes a 1.4 MB disk and copies a System Folder to it
  (`MacSEFdhdTests`).
- **The Macintosh Classic** (phase 8): another `model` of `macse`, `classic`, on MAME's `macclasc` set or the
  SDK's build of its ROM. Its board is the
  SE's design with the SWIM, one drive inside and no slot [39]. The ROM tells it by a VIA line, PA3, that reads 0. The
  bytes that set a 400K drive's speed on the first models set the screen's brightness [39]. The ROM starts System 6.0.8
  from 800K and 1.4 MB disks, and the disk that is in the ROM with Command, Option, X and O held (`MacClassicTests`).
- **The traps' names** (phase 5): `MacTraps`, from *Inside Macintosh* III's, IV's and V's appendices [23] [24] [25],
  whose two tables each agree, but for the numbers of V's `_SIntInstall` and `_DTInstall`, which neither the ROMs nor
  System 6.0.8 on these machines have a routine for. The Disassembly view writes trap words as macros, and the call
  stack takes one as a call that returns after it and names the routine it reached. A routine that returns through an
  address register, as Pascal's do, is followed until it returns. Breakpoints and log messages name traps too
  ([Breakpoints.md](../Breakpoints.md#trap-breakpoints)) (`MacTrapsTests`, `M68000CallStackTests`,
  `MacDebugTargetTests`).
- **The low-memory globals' names** (phase 5): `LowMemory.asm` in the SDK, from the same volumes' appendices, 142 names
  that the Memory view, its listing and expressions use (`MacDebugTargetTests`). `LowMemory128KRom.asm` has the 128K
  ROM's own, most of them from `$0B00`, where the 64K ROM's system heap starts, and `LowMemory256KRom.asm` the ones of
  [25]'s appendix D that only the SE's ROM or its systems keep. The SE's Toolbox's trap table is at `$0E00`, and its
  system heap starts at `$1600`.
- **The SCSI chips** (phase 1): `Ncr5380`, `ScsiBus` and `ScsiHardDisk`, which has the ST225N's commands and is ready
  at once: Apple's package [33] says that the Plus can't start from a disk that answers a reset with Unit Attention
  (`Ncr5380Tests`, `ScsiHardDiskTests`).
- **The Plus's board** (phase 3): `MacModel.MacPlus` on `MacBus`, with 1, 2, 2.5 or 4 MB, the 128K ROM, the 5380,
  the 800K drives and the clock with 256 bytes. Apple's ROM (revision 3) starts the Finder of System 1.1 from a 400K
  disk and of Systems 4.1 and 6.0.8 from 800K ones, with MAME's screens. Apple's HD SC Setup initializes a hard disk,
  the Finder copies a System Folder to it, and the ROM starts from it (`MacPlusTests`). The debugger's launch takes
  its memory size and its hard disks' images, and raw floppy images. Its keyboard has the keypad and the arrow keys
  built in, with the codes of [1]'s Figure 7-6. With 2.5 MB the ROM finds it all, and the screen is where [24] has it;
  in MAME's machine the ROM finds only 512 KB then.
- **The 512Ke** (phase 3): `MacModel.Mac512KEnhanced`, `mac512k` with the `model` option of `512ke`. Its ROM starts the
  Finder of System 6.0.8 with MAME's screen and finds no SCSI port, where in MAME's machine it finds one.
- **The SE** (phase 4): `MacModel.MacSE` on `MacBus`, with the BBU's map and cycles, the ADB transceiver running its
  firmware (`AdbTransceiver` on `Pic1654Processor`), the ADB keyboard and mouse, and a place for the second internal
  drive. Apple's ROM starts the Finder of Systems 4.1 and 6.0.8 from 800K disks with MAME's screens, from the upper
  drive too, and from the hard disk that HD SC Setup made on the Plus; the Finder writes the disk; and the keys, the
  button and the pointer reach low memory (`MacSETests`, `AdbTransceiverTests`, `Pic1654ProcessorTests`,
  `MacPlusTests`). Its processor-direct slot is empty.
- **The volumes** (phase 6): MFS and HFS in `Retrocore.Media/Macintosh`, read and changed, from *Inside Macintosh*
  Volumes II [4], IV [24] and V [25], the last for the partitions' map, and *Files* [34] for the trees' header records.
  An exact copy is MacBinary II [35], whose header Unix's `file` reads. Every file on Apple's System 1.1, 4.1 and 6.0.8
  disks reads, with each resource fork's header leading to its map (`MacVolumeTests`), as does the hard disk that HD SC
  Setup and the Finder wrote (`MacPlusTests`). Hundreds of changes in any order leave every table right, and the 512K,
  the Plus and the SE start from disks that were changed: Apple's File Manager reads the new files, and what it then
  writes and deletes among them is right too (`MacVolumeChangeTests`). A new disk has the same tables as the Systems'
  own Disk Initialization Package writes.
- **LocalTalk** (phase 8): the SCC's SDLC mode in `Scc8530`, from Zilog's manual, and `LocalTalkBox`, which other
  machines can use, on the printer port, with a cable over UDP in LToUDP's format (`LocalTalkUdpCable`). The `.MPP`
  drivers in the ROMs of the Plus, the SE and the Classic open, two that want the same node number get their own, and
  they find each other's names. The Classic's ROM starts from a server that the tests have (`Scc8530SdlcTests`,
  `LocalTalkBoxTests`, `MacLocalTalkTests`).
- **The ImageWriter** (phase 6): `ImageWriter`, a chip-level device of `Retrocore.Machines.Chips` that other machines
  can use, from Apple's *ImageWriter User's Manual, Part I: Reference* [36]: its commands, its speed, its handshake, and
  its characters read dot by dot from appendix D. MacWrite of 1984 prints on it in each quality, and so does the
  TeachText of System 4.1, whose Read Me is a test (`ImageWriterTests`, `MacPrintingTests`).
- **The Plus's ROM as source** (phase 7): `PlusRom.asm` has the whole ROM, byte for byte. The debugger maps it over the
  running ROM, and the tests check what its routines keep as they run (`MacPlusRomSourceTests`,
  `MacPlusRomSourceManagerTests`, `MacPlusRomSourceNumberTests`). The tests of the Plus and the 512Ke run with its
  build when there is no dump. Its [log](../conversions/MacPlusRom.md) has the method and the decisions.
- **The 128K's and 512K's ROM as source** (phase 7): `Rom64K.asm` has all of both, byte for byte, checked and used in the
  same way (`Mac64KRomSourceTests`; [log](../conversions/Mac64KRom.md)).
- **The SE's and SE FDHD's ROMs as source** (phases 7 and 8): `SeRom.asm` has all of both, and `AdbTransceiver.asm` its transceiver's
  firmware, byte for byte, checked and used in the same way (`MacSeRomSourceTests`;
  [log](../conversions/MacSeRom.md)). With it, both run without dumps.
- **The Classic's ROM as source** (phase 8): `SeRom.asm` with `CLASSIC_ROM` has it but for the startup disk in it, which
  is Apple's system software, and the sums over that. It launches without a dump, only that disk needs one
  (`MacSeRomSourceTests`, `MacClassicTests`; [log](../conversions/MacSeRom.md#the-classics-rom)).
- **The clients:** every model is in the extension's and the Desktop's catalogs and can be a project's machine, with
  the mouse, and the keys held by their place, by their Apple Desktop Bus codes on every model
  ([guide](../Macintosh.md)).

### What phase 0 found

- **The memory's interleave.** The 1983 prototype's PALs [32], decoded and run with the schematic's counters [7] (the
  plans repository's `docs/macintosh/pals/sim`), give slots of four clocks. Each line's first slot reads the sound's
  and disk speed's word, and on a line that shows, 32 of the slots from clock 8 to clock 260, every other one, read the
  screen's. A 68000 memory cycle ends with the first free slot that starts once the cycle has; a ROM or IWM cycle with
  the first slot of any kind; and an SCC cycle at every other slot's end, at least five clocks on. The VIA's cycles and
  the autovectors' wait for the 68000's E clock instead: 10 to 19 clocks (Motorola's *M68000 User's Manual*, revision 8,
  appendix B, in the plans repository's `docs/m68000`).
- **The address map.** The PALs decode A21-A23. The ROM's chips and the VIA are enabled only with A20 low, and the
  phase bit is driven on D0 with A19 low from `$E00000`. Undecoded addresses still end with DTACK, or VPA from
  `$E00000`. What they read as isn't documented; they read as 1s here.
- **The phase read.** The bit reads 1 when the board's clock and the 68000's are out of step. The ROM adds up three
  reads of `$F00000` and, if the sum is over 1, reads a word from the SCC's read half, which gives the SCC its read and
  write strobes together, its reset, and moves the board's clock. Here the clocks are always in step.
- **The clock.** The seconds answer a second set of commands, `z0010001` to `z0011101`, that *Inside Macintosh* [23]
  doesn't list: the ROMs read them both ways to compare. Where the 20 bytes lie in the 256-byte part is still open.
- **Sound.** The schematic's counters [7] load the sound byte, count the 68000's clocks to 255 and stop, and the output
  is high once they have: a 0 is 97 of a line's 352 clocks, and 255 all of them. PB7 holds them clear. PA0-PA2 switch
  resistors in parallel with a fixed one, so volume 0 isn't silent.
- **The keyboard.** The U.S. keyboard's Y sends `$21` [6], not the `$13` of [2]'s figure. Its answer to Model Number,
  which the documents don't give, is `$03`, `$13` with the keypad, and `$0B` from the Plus's, from Apple's firmware in
  MAME. The Plus's says that Shift is down before its keypad's `=` too, as [24] has it of
  all the shifted keys, though [1] names only `+`, `*` and `/`. The keyboard takes about 3 ms to start a command
  there; the documents give no time, and here it is 330 µs.
- **The 400K drive's speed.** The ASG PAL's six-bit register [32] takes from 4 to 44 of a line's 44 steps of eight
  clocks to end the pulse for the ROM's values, and /PWM is low for the rest: 91% of the line at most, one of the two
  duty cycles that the drive's specification gives speeds for [12, 2.17.1]. The speed goes up in a line between them.
  The ROM times the tachometer at two settings and works out the others, so the drive's own two speeds don't matter to
  it.
- **The serial ports' handshake.** The SCC's CTS pin follows the port's handshake input without inversion [2] [7], so a
  ready device, whose line is at a positive voltage, leaves CTS off, and the ROM's driver holds its output while CTS is
  on. The driver compares the SCC's status with the last interrupt's, which starts as `$FF`, so it takes the first
  change on each port for the end of a break and misses it if it is the handshake's, unless the mouse has moved:
  sideways for the modem port, up or down for the printer port. The SE's mouse isn't on the SCC, and its driver held
  its output at an ImageWriter's first change. RTS turns on a port's line driver [2], so what the SCC sends with the pin
  off doesn't leave the port.
- **The SE's cycles.** The clocks of [28]'s timing are the 15.6672 MHz clock's, two to one of the 68000's: only so does
  its RAM, a slot in four of a line's taken by the screen, give the 3.22 MB a second of [1 ch. 5]. A SCSI transfer waits
  for DRQ and nothing else; here a disk's byte is there at once or never.
- **The SE's IWM** runs at 15.6672 MHz, twice its rate on the others [1 Figure 9-6]: the ROM sets its mode for slow
  cells, which at that rate are the drive's 2 µs.
- **The ADB transceiver** is a PIC1654: its dump is 512 12-bit words, low byte first, and runs with the state on RA0 and
  RA1, the bus out, inverted, on RA2 and in on RA3, and the VIA's clock, data and interrupt on RB2, RB3 and RB4. At an
  eighth of its 3.672 MHz clock a cycle, its bits on the bus take 100 µs, [1 ch. 8]'s time. The host has to leave the
  VIA alone for some 200 clocks after the shift register's interrupt, as the clock's last rise comes after it.
- **The SE's SCC** is taken to run at 3.672 MHz, as [1 ch. 3] has it, where MAME's runs at 7.8336.
- **PB6.** The documents say horizontal blanking, and the prototype's PAL gives a bit of its word counter; the
  documents are followed.

## Phases

The chips (phase 1) need nothing from the machines. Each machine phase ends with Apple's ROM at the Finder.

### 0. Fixtures and references

Under the fixture root (`%USERPROFILE%\Retrocore`), never committed to Retrocore, with copies in the private `plans`
repository's `RetroCore/assets`, each folder with a `README.txt` of sources and hashes.

- **`docs/macintosh`:** fetched 2026-12-18: the documents [listed above](#the-documents), with their text. Still to
  find: the ones listed after them.
- **`mac-roms`:** the ROM sets above, with a `mame` ROM path for the oracle.
- **`mac-disks`:** the system software for each model (400K and 800K), a few applications (MacPaint, MacWrite), Apple's
  own disk tools, and a SCSI hard disk image with a driver.

Then, from the documents (and the dumps where they hold the answer):

- The exact RAM interleave: which 68000 cycles meet a video or sound slot and how many clocks each waits, from
  [1 ch. 5], the schematics [7] and the PALs (the 1983 prototypes' JEDEC fuse maps [32], decoded to equations,
  checked against the production board's schematic). The same for the SE's long-word video fetch.
- The phase read: what it returns, and whether the ROM ever finds the clocks out of phase.
- The address maps' exact decoding and repeats (Figures 3-1 to 3-3 of [1] are unreadable in the OCR and are read from
  the scan), and what a read of an unassigned address returns.
- The real-time clock's commands, write protect and test register, and how the 256-byte part addresses its parameter
  RAM (no chip specification has been found: from [1 ch. 3] [23] [24] and the ROMs' own clock code).
- The SCC: which vector modes the ROM uses.
- Whether MAME's `mac128k`, `mac512k`, `macplus` and `macse` each reach the Finder (their status is the oracle's
  limit), and which system versions boot on each.

### 1. The chips

- `Iwm`: its switches, mode register, latch and asynchronous modes, read and write shift registers, handshake and
  status registers, the clock speed and timer bits [8] [9] [10] [11]; tested from the specification's tables and with
  a GCR track read and written back through it.
- `SonyDrive`: moved out of the Lisa with its registers, speeds and sides, and given the 400K drive's speed from a PWM
  value [12] [13]; the Lisa keeps its behavior (its tests stay green).
- `Scc8530`: the status-modified vector (WR9's VIS and status high/low) and W/REQ, both built [18].
- `MacRealTimeClock`: the command protocol, seconds, parameter RAM, write protect and the one-second interrupt [2]
  [1 ch. 3], with its parameter RAM saved as a machine file.
- `Ncr5380`, `ScsiBus` and `ScsiHardDisk`: arbitration, selection, the phases, the DMA mode and the commands a Mac's
  driver sends (Inquiry, Read, Write, Read Capacity, Mode Sense, Format), all built [17] [33].

### 2. The 128K and 512K

- `MacBus` with the overlay, RAM, ROM, the VIA, SCC and IWM in their blocks, VPA above `$E00000` and the
  autovectors; `MacVideo` with the RAM interleave, the sound and disk-speed fetches, and the screen; the keyboard and
  keypad, the mouse, the clock, sound, and the reset and interrupt switches.
- The 128K's ROM to its "?" disk, then System 1.1 or 2.0 to the Finder from a 400K disk, MacPaint and MacWrite; the
  512K the same with System 3.2. Traces compared with MAME's from reset to the first disk access.
- The machines in the extension, Start Machine and the Desktop, with the screen, the mouse and the keyboard.

### 3. The Plus (and the 512Ke)

- The 128 KB ROM, 1-4 MB of RAM, the 800K drive, the M0110A keyboard, and the 5380 with a SCSI hard disk.
- System 3.2 to 6.0.8 from 800K disks, then from a SCSI disk; the 512Ke as `mac512k` with the Plus's ROM.

### 4. The SE

- The BBU's map, the overlay's end, the bus error, the SCSI handshake and the second internal drive, built.
- ADB: the transceiver (decision 4), the keyboard and mouse; System 4.x to 6.0.8 and a SCSI disk to the Finder, built.

### 5. The debugger

- `MacDebugTarget` as the Lisa's: the 68000's registers, memory through the bus without side effects, the call stack,
  the devices' media slots (two floppy drives, SCSI disks) that snapshot, lock and save. Built.
- Trap names in the disassembler and call stack, and low-memory globals' names, built [3] [4].
- Breakpoints on a trap by name, and `{trap}` in log messages, built.

### 6. Media and software

- MFS and HFS volumes read, and their files changed, on partitioned disks too, and raw and DiskCopy images converted,
  with the map, the check, the repairs and the new 400K, 800K and 1.4 MB disks that other systems' have, built. The
  blocks of a DiskCopy image that change get new tags, and deleted files are recovered by those and by what the
  catalog has left of them.
- A blank SCSI image needs no partitions: Apple's HD SC Setup makes them, with its driver, which a machine starts from
  and Retrocore cannot supply.
- The serial ports in the clients as more than files, built: a terminal, and an ImageWriter on the printer port.

### 7. ROM sources

Done: the ROM of every model is there as native source, byte for byte but for the Classic's startup disk (see the
progress above), and with a switch the Plus's revisions 1 and 2, which a launch doesn't offer.

### 8. Later

- The 68000 processor-direct slot's cards.
- The gate that keeps the read data of a 699-0326 drive, an 800K one, back while /PWM pulses [13 3.4.9]: only software
  that drives it as a 400K one would see it.
- The keyboards' 8021 firmware on an MCS-48 core, if the protocol model ever falls short.
