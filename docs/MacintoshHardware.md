# The Macintosh's hardware: documents and findings

What Retrocore's [Macintosh models](Macintosh.md) were designed from, and what was found where the documents disagree or
say nothing. A citation such as [1 ch. 4] is chapter 4 of document 1 below. Each part was designed, and its tests
written, from the documents first. MAME ran beside it as a separate program, to compare traces, screens and sound; where
the two differ, the documents decide.

## The documents

In the plans repository's `RetroCore/assets/docs/macintosh` unless noted; its `README.txt` gives each one's source,
size and hash. The text beside each scan is OCR, so a number taken from it has to be checked against the scan.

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
    the characters' dots and the handshake. *Apple ImageWriter II Technical Reference Manual* (Addison-Wesley, 1986) has
    the same of the later printer, and the *ImageWriter II Owner's Guide* where its paper starts.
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

What the documents say, by number and section. [What was found](#what-was-found) takes up what
this leaves open.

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
| Drives | The 400K single-sided drive [12], speed from PWM; the 800K double-sided drive (Plus, SE, 512Ke) [13] with its own speed zones; Sony GCR, 12 sectors a track on the outer tracks down to 8 on the inner, 524-byte sectors whose first 12 bytes are a tag [12] [13]; the Mac's and the IIgs's sector timing differ [14]. The drives' registers, for status and commands, are chosen by CA2, CA1, CA0 and SEL [2] [22]. |
| Real-time clock | Apple's custom chip on PB0-PB2: a 4-byte seconds counter, parameter RAM kept by a battery (20 bytes on the 128K and 512K, 256 bytes on the 512Ke, Plus and SE), a write-protect register, a serial command protocol clocked by software, and a one-second interrupt on CA2 [2 The Real-Time Clock] [1 ch. 3]. |
| Keyboard (128K-Plus) | A serial keyboard on the VIA's CB1 (clock) and CB2 (data): the keyboard clocks every bit both ways, eight 330 µs cycles to the Mac and eight 400 µs cycles from it, after the Mac pulls the data line low; commands Inquiry, Instant, Model Number and Test, and the key transitions; the M0120 keypad sits between the keyboard and the Mac [2 The Keyboard and Keypad] [6] [1 ch. 7]. |
| Mouse (128K-Plus) | Quadrature on the SCC's DCDs and the VIA's PB4-PB5, button on PB3 [2] [1 ch. 7]. |
| ADB (SE) | A transceiver microcontroller, clocked at 3.672 MHz [1 ch. 3] (a General Instrument PIC1654 [27], as [was found](#what-was-found): Apple's documents don't name the part) between the VIA's shift register and the single-wire bus: the VIA drives its state on ST0/ST1 (0 new command, 1 even byte, 2 odd byte, 3 idle (the power-up state), in which it repeats the last Talk, by [28] every 16.7 ms and by its firmware every 10) [28], it raises the ADB interrupt on PB3, and the bus carries Talk, Listen, SendReset and Flush to up to 16 addressed devices with their registers 0-3, service requests and collision detection [1 ch. 8]. The Apple Standard Keyboard and Mouse are the devices [1 ch. 8]. |
| SCSI (Plus, SE) | An NCR 5380 [17] at `$580000`, its registers on A4-A6, with a pseudo-DMA access that the Plus's software paces by polling and the SE's BBU paces with DTACK [1 ch. 3, 11]. |
| Expansion | The SE's 68000 processor-direct slot [1 ch. 14]; nothing on the classic machines beyond the serial ports and the floppy port (where the Hard Disk 20 also attaches [16]). |
| Switches | Reset and the programmer's interrupt switch [1 ch. 3]. |

The SE FDHD is the SE with a SWIM [15] in the IWM's place and drives for 1.4 MB disks; chapter 9 of [1] has their
connection. The Classic is that design with one drive inside, no slot and no brightness knob: the bytes that set a 400K
drive's speed on the first models set its screen's brightness [39]. Its ROM tells the board by a VIA line, PA3, that
reads 0, which only the ROM shows.

## The Macintosh SE/30

[`MacSe30Machine`](../src/Retrocore.Machines.Macintosh/MacSe30Machine.cs) is the SE/30 of 1989: the SE's case, screen,
ports and drives on a board like the Macintosh IIx's, with a [68030](M68030.md) and a 68882 at 15.6672 MHz. The
extension and the desktop app don't offer it yet. [1] describes the board, and the remarks of
[`MacSe30Bus`](../src/Retrocore.Machines.Macintosh/MacSe30Bus.cs) say what each part does and how long it takes. The
rest is from Apple's ROM, version `$97221136`, and the video's declaration ROM, both in MAME's `macse30` set.

What the documents leave open, and where the answer here is from:

- **The video's screen.** [1] has its 64 KB where slot $E's card of a Macintosh II would be, from `$FE000000`. The
  declaration ROM gives the main screen's offset in them, `$8040`, and its interrupt routine ends an interrupt by turning
  PB6 of VIA 1 off and on. The Slot Manager looks for the ROM at the top of the slot's sixteen megabytes and of its first
  one, so it is at the top of each.
- **The vertical blanking interrupt.** The video's own interrupt is a slot's. The system's 60.15 Hz one is a wave that
  VIA 2's timer 1 makes on its PB7, which [1] has connected to VIA 1's CA1. The ROM sets the timer to 6510.
- **The sound chip's registers.** [1] describes what the Apple Sound Chip does, but not its registers. The ROM's startup
  chord, beep and Sound Driver show most of them. The buffers' status and the fine points of the rates and waves are from
  MAME's `asc.cpp`, as the remarks of [`AppleSoundChip`](../src/Retrocore.Machines.Chips/AppleSoundChip.cs) and
  THIRD-PARTY-NOTICES say.
- **Memory of 64 MB.** The ROM has that size only for two banks, and its memory test fails with four 16 MB SIMMs in one.
  So 1, 2, 4, 5, 8, 16, 32 and 128 MB are offered.
- **Times that are guesses.** [1] gives no clocks for the video's memory, or for the end of an access that nothing
  answers. It gives the SCSI transfers' rate but not a byte's time, and only the average time of a VIA's access.

With new parameter memory, whose startup disk is the one at SCSI ID 0, the ROM waits some 20 seconds for that disk to
answer before it goes on to a floppy or asks for one.

## What was found

- **The memory's interleave.** The 1983 prototype's PALs [32], decoded and run with the schematic's counters [7] (the
  plans repository's `docs/macintosh/pals/sim`), give slots of four clocks. Each line's first slot reads the sound's and
  disk speed's word, and on a line that shows, 32 of the slots from clock 8 to clock 260, every other one, read the
  screen's. A 68000 memory cycle ends with the first free slot that starts once the cycle has; a ROM or IWM cycle with
  the first slot of any kind; and an SCC cycle at every other slot's end, at least five clocks on. The VIA's cycles and
  the autovectors' wait for the 68000's E clock instead: 10 to 19 clocks (Motorola's *M68000 User's Manual*, revision 8,
  appendix B, in the plans repository's `docs/m68000`).
- **The address map.** The PALs decode A21-A23. The ROM's chips and the VIA are enabled only with A20 low, and the phase
  bit is driven on D0 with A19 low from `$E00000`. Undecoded addresses still end with DTACK, or VPA from `$E00000`. What
  they read as isn't documented; they read as 1s here.
- **The phase read.** The bit reads 1 when the board's clock and the 68000's are out of step. The ROM adds up three
  reads of `$F00000` and, if the sum is over 1, reads a word from the SCC's read half, which gives the SCC its read and
  write strobes together, its reset, and moves the board's clock. Here the clocks are always in step.
- **The clock.** The seconds answer a second set of commands, `z0010001` to `z0011101`, that *Inside Macintosh* [23]
  doesn't list: the ROMs read them both ways to compare. The 256-byte part has the 20 bytes at `$10`-`$1F` and
  `$08`-`$0B`, as the Plus's ROM and System 6.0.8 use them.
- **Sound.** The schematic's counters [7] load the sound byte, count the 68000's clocks to 255 and stop, and the output
  is high once they have: a 0 is 97 of a line's 352 clocks, and 255 all of them. PB7 holds them clear. PA0-PA2 switch
  resistors in parallel with a fixed one, so volume 0 isn't silent.
- **The keyboard.** The U.S. keyboard's Y sends `$21` [6], not the `$13` of [2]'s figure. Its answer to Model Number,
  which the documents don't give, is `$03`, `$13` with the keypad, and `$0B` from the Plus's, from Apple's firmware in
  MAME: the M0110's Intel 8021 (`ip8021h_2173.bin`) and the Plus's M0110A (`341-0332-a.bin`), 1 KB each. The Plus's says
  that Shift is down before its keypad's `=` too, as [24] has it of all the shifted keys, though [1] names only `+`, `*`
  and `/`. The keyboard takes about 3 ms to start a command there; the documents give no time, and here it is 330 µs.
- **The 400K drive's speed.** The ASG PAL's six-bit register [32] takes from 4 to 44 of a line's 44 steps of eight
  clocks to end the pulse for the ROM's values, and /PWM is low for the rest: 91% of the line at most, one of the two
  duty cycles that the drive's specification gives speeds for [12, 2.17.1]. The speed goes up in a line between them.
  The ROM times the tachometer at two settings and works out the others, so the drive's own two speeds don't matter to
  it.
- **The serial ports' handshake.** The SCC's CTS pin follows the port's handshake input without inversion [2] [7], so a
  ready device, whose line is at a positive voltage, leaves CTS off, and the ROM's driver holds its output while CTS is
  on. The driver compares the SCC's status with the last interrupt's, which starts as `$FF`, so it takes the first
  change on each port for the end of a break and misses it if it is the handshake's, unless the mouse has moved:
  sideways for the modem port, up or down for the printer port. The SE's mouse isn't on the SCC, and its driver held its
  output at an ImageWriter's first change. RTS turns on a port's line driver [2], so what the SCC sends with the pin off
  doesn't leave the port.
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
- **PB6.** The documents say horizontal blanking, and the prototype's PAL gives a bit of its word counter; the documents
  are followed.
- **SCSI disks.** The Plus can't start from a disk that answers a reset with Unit Attention [33], so `ScsiHardDisk` is
  ready at once. The ROM starts only from one with a driver, which Apple's formatting programs put on it. Retrocore
  can't supply one.
- **The Hard Disk 20** is from [16]'s first specification and the driver in the Plus's ROM.
- **The traps' names** are from the appendices of [23], [24] and [25], whose two tables each agree, but for the numbers
  of [25]'s `_SIntInstall` and `_DTInstall`, which neither the ROMs nor System 6.0.8 on these machines have a routine
  for.
- **The low-memory globals.** The 128 KB ROM's own are mostly from `$0B00`, where the 64 KB ROM's system heap starts.
  The SE's Toolbox's trap table is at `$0E00`, and its system heap starts at `$1600`.
- **The volumes** are from [4], [24] and [34], and the partitions' map from [25]. MacBinary II's header is from
  secondary descriptions of [35], and was checked only against Unix's `file`.

## What was compared

- **From reset to where the 128K's ROM first lets interrupts in**, some 928,000 instructions, it runs the same ones as
  in MAME 0.289 (`MacOracleTests`), leaving out its beep's waits for vertical blanking. MAME's machine has no memory
  waits, so the clocks aren't compared: the waits the board gives are checked against the PALs, and those of the VIA's
  cycles against the 68000's manual.
- **The Finder's screens** are the same as MAME's: from the MacWorks XL System Disk on the 128K and 512K, System 1.1,
  4.1 and 6.0.8 on the Plus, 4.1 and 6.0.8 on the SE, and 6.0.8 on the 512K enhanced. So are the 128K's and 512K's
  question marks. The beep has MAME's 602 Hz for the same time.
- **Where MAME's machines differ:** its Plus finds only 512 KB when it has 2.5 MB, where the ROM finds it all here and
  the screen is where [24] has it; and its 512K enhanced finds a SCSI port, which the machine hasn't.
- **Apple's own programs** format and change disks here that other models start from: HD SC Setup, the Finder, the Disk
  Initialization Package and the ROMs' File Managers, whose volumes, tags and deleted files Retrocore's [media
  code](DiskImages.md) is compared with (`MacVolumeTests`, `MacVolumeChangeTests`, `MacTagsTests`,
  `MacDeletedFileTests`).
- **The SE/30** starts System 6.0.8 from a 1.4 MB floppy and from a SCSI hard disk. The Finder's screen and the question
  mark's are the same as MAME's, and so are the startup chord's frequencies. The ROM counts the
  `DBRA`s in a millisecond as it starts: 2,614 here, which is the six clocks each that the 68030's manual has, and 3,929
  in MAME, which is four.
- **The ROMs' sources** assemble to Apple's bytes, but for the startup disk in the Classic's, which is left out, and the
  sums over it. Their logs are those of the [Plus](conversions/MacPlusRom.md), the [128K and
  512K](conversions/Mac64KRom.md) and the [SE, SE FDHD and Classic](conversions/MacSeRom.md).
