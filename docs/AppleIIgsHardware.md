# The Apple IIgs's hardware: documents and findings

What Retrocore's [Apple IIgs](AppleIIgs.md) was designed from, and what was found where the documents disagree, are
wrong or say nothing. A citation such as [1 ch. 3] is chapter 3 of document 1 below; the classes of
[`Retrocore.Machines.Apple2gs`](../src/Retrocore.Machines.Apple2gs) and their tests cite the same numbers. Each part
was designed, and its tests written, from the documents first. MAME ran beside it as a separate program, to compare
traces, screens and sound; where the two differ, the documents decide, and the difference is listed here.

## The documents

In the plans repository's `RetroCore/assets/docs/apple2gs` unless noted; its `README.txt` gives each one's source,
size and hash. The text beside each scan is OCR, so a number taken from it has to be checked against the scan.

1. `hardware-reference-2e-1989`: *Apple IIGS Hardware Reference*, second edition (Addison-Wesley, 1989), for the
   original and the 1 MB IIgs: the FPI and Mega II, synchronization, shadowing and the Speed register (ch. 2); the
   memory map, banks `$E0` and `$E1`, the State register and memory expansion (ch. 3); the IIe's video modes, the VGC,
   Super Hi-Res and its interrupts (ch. 4); the Sound GLU and the DOC's registers (ch. 5); ADB, its registers and
   protocol (ch. 6); the disk port and IWM, the serial ports and SCC, the game port and the clock (ch. 7); the slots,
   their firmware choice, DMA and bus timing (ch. 8); the 65C816 (ch. 10).
2. `firmware-reference-1987`: *Apple IIGS Firmware Reference* (Addison-Wesley, 1987), IIGSFR87 in [the
   bibliography](Bibliography.md): the Monitor, video and serial firmware, Disk II support, SmartPort, the
   interrupt handler, the ADB microcontroller's commands (ch. 9), the mouse firmware, ID bytes, the bank `$00` entry
   points, vectors, soft switches, the Control Panel and banks `$E0` and `$E1` (appendixes B-H).
3. `technical-introduction`: *Apple IIGS Technical Introduction* (Apple, 1986): the design and the toolbox's shape.
4. `apple-ii-iigs-technical-notes`: Apple's *Apple II and IIgs Technical Notes*, compiled: among them IIgs #11 (the
   Ensoniq anomaly), #26 (ROM revisions), #30 (errata in the hardware reference), #39 (Mega II video counters) and the
   firmware, SmartPort and toolbox notes.
5. `iwm-controlling-3.5-drive-iigs`: *Controlling the 3.5 Drive Hardware on the Apple IIGS* (Apple, 1994).
6. Schematics, in `schematics/`: the IIgs logic board as three sets of scans (`schematic`, eight sheets;
   `schematic-diagram`; `main-logic-board`), which differ in which revision and sheets they hold;
   and the Disk III's analog board (`apple-iii-disk-analog-board-1980`), a 5.25-inch drive's.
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
13. `toolbox-reference-vol1-2`: chapters of the drafts of the *Apple IIGS Toolbox Reference*'s volumes 1 and 2.
14. `cortland`: Apple's design papers of 1985 and 1986, among them those of the Ensoniq chip, the Control Panel, the
    serial ports, SmartPort and the keyboard microcontroller's commands.
15. `inside-appletalk` and `appleshare-programmers-guide-1990`: AppleTalk's protocols, and the calls that workstations
    make.
16. `apple-numerics-manual-2e-1988`: *Apple Numerics Manual*, second edition (Addison-Wesley, 1988): SANE.
17. `mc1377-datasheet`: Motorola's *MC1377 Color Television RGB to PAL/NTSC Encoder* data sheet (MC1377/D), for the chip
    that makes the composite output.

Shared with the Macintosh, in `RetroCore/assets/docs/macintosh`: the IWM's specification, drawing and notes
(`iwm-spec-1982`, `iwm-343-0041-A-drawing-1984`, `iwm-undocumented-features`, `software-control-of-iwm`); the 800K
drive's specifications and the Apple 3.5 drive's schematic; *Macintosh versus IIgs Sector Sizes*
(`mac-v-iigs-sectors`); the Z8530 SCC technical manual; and the ADB specifications and *Guide to the Macintosh Family
Hardware*'s ADB and clock chapters. In [the bibliography](Bibliography.md): the *Apple IIe Technical Reference Manual*
(IIETRM85), the *Apple IIc Technical Reference Manual* (IICTRM89, for SmartPort and the IWM's Disk II mode) and the
*ProDOS 8 Technical Reference Manual* (P8TRM).

Not found: an Ensoniq 5503 data sheet; the data sheet of the M50741, ROM 03's keyboard microcontroller; a scan of the
hardware reference's first edition, whose errata are Technical Note IIgs #30 [4]; and any internal specification of the
FPI, the CYA, the Mega II or the VGC, whose behavior comes from [1], the technical notes and the schematics.

## Memory and time

- The FPI stretches the processor's clock for a slow cycle rather than holding RDY [1 ch. 2, "Synchronization"], so
  the bus gives each clock its length and the core sees no wait states.
- The 65C816's VDA and VPA, which tell its internal clocks from accesses, are not connected [6, sheet 1], so every
  clock is an access to the address it drives, unless RDY holds it: RDY goes to the FPI's `INVBADR`. These are the
  "false" reads and writes that [2 ch. 2 and 10] warn of in indexed instructions: `STA $C030,X` moves the speaker
  twice, and `STA ($06),Y` to a 6522's timer 1 clears its flag, as Tom Charlesworth's mb-audit finds on real ones. An
  internal clock with a fast RAM address is, all the same, taken to hide a refresh, as in [1 ch. 2]'s 8 percent.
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

## The registers

- Sync, the microcontroller's command `$07`, takes four bytes after it, the modes and the three configuration bytes (ROM
  01, `$FF850D`), and four more in ROM 03's; [2 ch. 9] calls it one byte long. The book says the same of Transmit Two
  Bytes, `$80`-`$BF`, which takes its two bytes after it in both chips.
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

## The keyboard microcontroller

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

## The Apple Desktop Bus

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

## Super Hi-Res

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

## The composite output

- It is the RGB picture, encoded. The Mega II hands the VGC a color number for each dot, the VGC looks up 12 bits of
  red, green and blue, and the resistor networks (H2 to H4) that turn those into the RGB monitor's signals also feed an
  MC1377 encoder (UC2) [1 ch. 4, "Video from the Mega II IC"; 6, `schematic` part 3]. Nothing takes the Mega II's dots to
  the composite output. So, unlike the IIe's, its color doesn't come from the dots: a set starts from the colors that the
  RGB monitor shows, and a screen that decoded the dots as the IIe's **Color composite** does would show what the
  machine doesn't. The IIgs's own **Color composite** is the RGB picture with fine stripes blended
  ([its rules](AppleIIgs.md#the-composite-output)), which is no output's.
- The brightness goes through a delay line alone (L3, L4, C1 to C3, between R18 and R19). By its parts' values it
  passes everything to past 8 MHz, which the color subcarrier is well within. So fine detail in the brightness reaches a
  set as false color, as [1 ch. 4] says of mixed mode's text. [17] has some of this cross-talk as always present.
- The color signal leaves the MC1377, goes through an amplifier (Q2) and back in. The VGC's MONO/COLOR pin turns on a
  transistor (Q1) that shorts the amplifier's input to ground, and so stops the burst too, as [17] adds it before that
  point. It does so for bit 7 of `$C021` and for a screen of text, but not for mixed
  mode [1 ch. 4, "Monochrome/Color register"; 3 ch. 2, "Text with color"]. C17 on the pin charges through R191 for
  about 70 microseconds, a line, before Q1 turns on. How fast the pin brings the color back isn't in the documents. Here
  each line is wholly gray or not.
- [1 ch. 4] and [3] don't say so of Super Hi-Res with the text switch on. It is taken to be in color, as it isn't text.
- A line is 228 cycles of the subcarrier, as both come from one clock, so the false colors stand still from line to line
  and frame to frame.
- The false colors' hues are assumed to be those that the same dots have on the IIe, whose lines of double hi-res and 80
  columns start a quarter of a cycle off the others. The documents don't settle them. They depend on how late the
  brightness is against the burst, and the schematic has only some of that: the color reference inverted by a gate
  (UF9), the amplifier's inversion (Q2) and the delay line's 43 nanoseconds, 56 degrees. The dots' time in the VGC, by
  far the most of it at a quarter of a cycle for each dot, isn't given.
- The burst is 0.6 volts to a white of 1.4 [17, "Composite Video Output"], 43% where the standard has 40%; it is taken
  as the standard's.

## The disk port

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

## Sound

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

## What was compared

- **ROM 01's start** runs the same instructions as in MAME 0.289 up to its first look for a drive on the disk port,
  where MAME has some: over 600,000 of them, leaving out the loops that wait for the microcontroller
  (`Apple2gsOracleTests`).
- **The microcontroller's firmware** runs the same 14,894 instructions from power-up as in MAME, up to the 65C816's
  first command, whose time differs. After that the two follow the same path with different waits.
- **Super Hi-Res**: a test picture of all 16 palettes in each mode is the same as MAME's, but for the 640-pixel lines'
  colors and Color Fill after a line starts with color 0, as above.
- **System disks** (`Apple2gsSystemDiskTests`): ProDOS 8 starts BASIC.SYSTEM on ROMs 00, 01 and 03, System 1.0 its
  Program Launcher on ROM 00, System 3.2 the Finder on ROM 01, and System 6.0.1 the Finder on ROMs 01 and 03. The
  Finders' screens are MAME's, but for the icons of the two empty 5.25-inch drives, which MAME's machine does not show.
- **The ROM's self-test**, which Open Apple, Option and Control-Reset start [4 IIgs #95], ends in `System Good` on ROMs
  00, 01 and 03 (`Apple2gsSelfTestTests`, with `RETROCORE_IIGS_SELF_TEST`). `System Bad` comes with a code whose first
  byte is the number of the test that failed.
- **A 3.5-inch disk's tracks** start near the angles that Apple's formatter leaves them at (`SonyGcrTrack`), which makes
  reading a disk in order a fifth faster than with every track starting at one angle.
