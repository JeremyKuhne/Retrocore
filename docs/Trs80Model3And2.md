# The TRS-80 Model III, 4 and 4P, and the Model II, 12 and 16

Retrocore runs the TRS-80's other Z80 machines beside the [Model I](Trs80ModelI.md):

- [`Trs80Model3Machine`](../src/Retrocore.Machines.Trs80/Trs80Model3Machine.cs): the **Model III**, the **Model 4**
  and the **Model 4P**, which share the Model III's ports, keyboard and disk controller;
- [`Trs80Model2Machine`](../src/Retrocore.Machines.Trs80/Trs80Model2Machine.cs): the **Model II** and **Model 12**,
  and the Z80 side of the **Model 16, 16B and Tandy 6000**.

The SDK has native sources for every ROM these machines run with a known good dump, byte-identical to the chips
(see [ROMs](#roms)), so stepping into a ROM debugs at its source whether built from the SDK or loaded from a matching
dump. The real ROMs boot to their prompts, and the Model III, 4 and 4P and the Model II boot their DOSes from disk
images (see [DOSes](#doses)). See [What is not done yet](#what-is-not-done-yet). The Model II's keyboard has its own
processor and ROM (MAME's `65-1991.z4`), which are not run here: the emulated keyboard follows its ROM's scan a row at
a time, sending the codes and keeping the timing the ROM gives, REPEAT among them ([the keyboard](#the-keyboard)).

## The Model III, 4 and 4P

| Area | Model III | Model 4 |
| --- | --- | --- |
| CPU | Z80 at 2.03 MHz | 2.03 MHz, or 4.06 MHz with port `$EC` bit 6 |
| ROM | 14K at `$0000`-`$37FF` | The same, in maps 0 and 1. The 4P's is a 4K boot ROM that port `$9C` bit 0 switches out. |
| RAM | 16, 32 or 48K from `$4000` | 64 or 128K; with 128K, port `$84` swaps a 32K half of the second 64K into either half of the address space. |
| Keyboard | `$3800`-`$3BFF`, the Model I's matrix plus the right SHIFT | Plus CTRL, CAPS and F1-F3; at `$F400` in map 2. |
| Video | 1K at `$3C00`: 64x16 (or 32x16) characters of 8x12 | 2K: 64x16 through a 1K page (port `$84` bit 7), or 80x24 (or 40x24) of 8x10 from the 6845's start address; all 2K at `$F800` in map 2. |

The Model 4's memory maps (port `$84` bits 0-1) are 0, the Model III's; 1, which writes RAM under the ROM; 2, RAM to
`$F3FF` with the keyboard at `$F400` and video at `$F800`; and 3, all RAM.

Video stays at 60 frames a second at either CPU speed: 33,792 CPU T-states per frame at 2.02752 MHz, or 67,584 at
4.05504 MHz. `IVideoSource.CyclesPerFrame` follows the selected CPU speed; the beam's `CycleInFrame` still counts
device ticks at 2.02752 MHz. A Model III ignores the fast bit.

The ports are:

| Port | Read | Write |
| --- | --- | --- |
| `$E0`-`$E3` | Interrupt status, active low: bit 0 the tape's signal rose, 1 it fell, 2 the clock | Interrupt mask |
| `$E4`-`$E7` | NMI status, active low: bit 7 the controller's INTRQ, 6 the motor timeout, 5 the reset button | NMI mask: bit 7 INTRQ, bit 6 the motor timeout |
| `$E8`-`$EB` | `$FF`: no RS-232 board, which the ROM's set-up takes as none fitted | |
| `$EC`-`$EF` | Acknowledges the clock | Bit 1 cassette motor, 2 wide characters, 3 alternate characters, 6 the Model 4's 4 MHz |
| `$F0`-`$F3` | The FD1793 | The FD1793 |
| `$F4`-`$F7` | | Drive select: bits 0-3 the drive, 4 the side, 6 wait, 7 double density |
| `$F8`-`$FB` | Printer status: bit 7 busy, 6 out of paper, 5 selected, 4 no fault | Printer, the `printer` device, or the launch's `printer` ([Printers.md](Printers.md)) |
| `$FC`-`$FF` | Cassette: bit 7 the 500 baud latch, bit 0 the 1500 baud signal's level; acknowledges the edge interrupts | Cassette output |
| `$84`-`$87` | | Model 4: the memory map, 80x24, inverse video, paging and the video page |
| `$88`-`$89` | | Model 4: the 6845 (only the start address changes the picture) |
| `$90`-`$93` | | Model 4: the speaker |
| `$9C`-`$9F` | | Model 4P: the boot ROM |

**Interrupts.** The real-time clock divides the 60 Hz vertical sync by two, interrupting 30 times a second; a Model 4
or 4P at 4 MHz takes every vertical sync, 60 times a second, as their technical references say ("Real Time Clock":
FAST stops the divider). The interrupt latches only while `$E0` bit 2 enables it, as the 4P's reference describes, and
holds until a read of `$EC`-`$EF`; reading `$E0` leaves it. The Model 4 ROM, written for the Model III, counts 30 to
a second, so at 4 MHz its `TIME$` counts two seconds for each real second. The disk controller's INTRQ and the
drives' motor timeout raise an NMI where `$E4` enables them. The reset button raises the NMI whatever the mask, with
`$E4` bit 5 showing why.

**The Model 4's function keys.** Its ROM returns the codes at `FKEY1`, `FKEY2` and `FKEY3` (`$41EB`, `$41EC` and
`$41F3`) for F1, F2 and F3, which it sets to `$60` (`` ` ``), `$1B` (escape) and `$08` (backspace); shift changes
none of them. `$60` is also shift-@'s code, so F1 pauses a running BASIC program, as shift-@ does, until the next key,
which `INKEY$` then gets.

**Disks.** The FD1793 is the Model I's controller in WD179x mode: both densities, 179x step rates and record types. A
drive select with bit 6 set holds the Z80 in WAIT until the controller asks for data or finishes, as Model III DOSes use
for double density. Either ends the wait until drive select sets it again, so the NMI handler's read of the status after
INTRQ, which clears INTRQ, is not held: the ROM's boot reads the boot sector this way. A wait that neither ends is over
after 1,024 µs, by the disk board's watchdog timer (M3TR, "Wait State Generation and WAITIMOUT Logic"); LDOS's sector
read runs into it after an error. Selecting a drive runs the motors for 3 seconds. Four drives take JV1, JV3, DMK, IMD,
HFE, Teledisk (TD0), A2R, SCP or KryoFlux images (see [Disk images](#disk-images)).

**Cassette.** Tapes play and record from CAS images through port `$FF`, with the motor on port `$EC` bit 1, at either
speed `Cass?` offers. At 500 baud (L) each bit is a clock pulse and maybe a data pulse, which latch port `$FF` bit 7,
as on the Model I. At 1500 baud (H) each bit is one cycle of a square wave, short for a 1 and long for a 0: its edges
interrupt through port `$E0` bits 0 and 1 when the mask enables them, port `$FF` bit 0 reads its level, and reading
port `$FF` acknowledges them. A tape that opens with `$55`, the 1500 baud leader, plays at 1500 baud, its bytes after
the `$7F` sync byte each with an implied start bit, and a recording that holds the leader and sync byte is saved that
way; this is the usual high-speed CAS layout. A recording is a changed tape, saved to its CAS file and kept in the
recovery journal as the Model I's is ([Trs80ModelI.md](Trs80ModelI.md)).
The Model 4P has no cassette port.

## The Model II, 12 and 16

| Area | Addresses or ports | Emulated |
| --- | --- | --- |
| Boot ROM | `$0000`-`$07FF` | 2K, over RAM until port `$F9` bit 0 is cleared. |
| RAM | `$0000`-`$7FFF`, and a bank at `$8000` | 32 to 512K in 32K banks: the first always low, and port `$FF` bits 0-3 choose the bank above (0 is none). |
| Video | `$F800`-`$FFFF` | 2K of video RAM, while port `$FF` bit 7 maps it; a 6845 at `$FC`-`$FD` shows 80x24 (or 40x24 with bit 4), with bit 7 of a code inverse and the 6845's cursor. Bit 6 blanks it. Its registers keep the bits the 6845 keeps, and R12-R17 read back, as on Hitachi's HD6845S rather than Motorola's; R16 and R17, the light pen, read 0, as nothing strobes it. |
| Keyboard | `$FC` | The keyboard's codes, latched; the latch raises the CTC's channel 3 trigger. |
| Clock | `$FE` | Every other vertical sync latches its interrupt, 30 times a second, and reading `$FE` clears the latch; `$FF` bit 5 only gates the latch onto the NMI line, so enabling it again does not repeat a tick that was acknowledged, and takes one that came while it was off (the Technical Reference Manual's RTC and NMIRQ* logic). |
| PIO | `$E0`-`$E3` | Port A reads the disk controller's INTRQ (bit 0), a two-sided disk (bit 1) and a door opened since the drive was last selected (bit 2), each 1 when true, as the Technical Reference Manual's Table 7 gives them, and of the printer whether it is busy (bit 7), out of paper (bit 6), not selected (bit 5) or has a fault (bit 4). The table has bit 4 the other way round, but TRSDOS 1.2 and 2.0 and LS-DOS 6.3.1 take a 1 there as an error. Each drive latches its [disk change](#disk-change) as a disk goes in or comes out, shows it while selected, and clears it as it is deselected with a disk in; port B is the printer, the `printer` device or the launch's `printer` ([Printers.md](Printers.md)), and the end of its acknowledge pulse interrupts. In bit control mode a port interrupts only when its inputs make its condition go from false to true, as Zilog's [Z80-PIO Technical Manual](https://archive.org/details/Zilog_Z80-PIO_Technical_Manual) (1977, section 5.4) gives it, not when a control word is written while the condition already holds. |
| FD1791 | `$E4`-`$E7`, drive select `$EF` | 8-inch drives at 360 rpm, both densities. Drive select: bits 0-3 the drive (active low), bit 6 clear side 1, bit 7 double density. |
| CTC | `$F0`-`$F3` | Four counter/timer channels in timer and counter modes. |
| SIO | `$F4`-`$F7` | Two serial channels, A's data at `$F4` and control at `$F6`, B's at `$F5` and `$F7`, as the Technical Reference Manual's port address allocation gives them, whose sending the `serialA` and `serialB` devices take; nothing is received. |
| Hard disk board | `$C0`-`$CF` | Not fitted: the ports read zero, which the boot ROMs that boot from a hard disk take as no board. |
| DMA | `$F8` | A Z80 DMA, ready on the disk controller's DRQ: memory and I/O ports, transfers, searches and both, end-of-block and match interrupts, and auto restart. It takes the bus from the Z80 and moves each byte in read and write cycles of its own, in byte, burst or continuous mode ([bus timing](#bus-timing-and-reti)). A search only reads its source and writes nothing; a search compares each byte with the match byte, ignoring the bits the mask sets, and can stop on a match. With status affecting the vector, an interrupt's vector has bits 1-2 set to its cause, 01 a match and 10 the end of a block, as Zilog's DMA gives them. |

The peripherals interrupt in mode 2 through the Z80 daisy chain, from the CTC through the SIO and DMA to the PIO: the
requesting device puts its vector on the bus, and holds off the devices after it until its routine returns with
`RETI`, which the machine sees in the opcodes the Z80 fetches. That includes the opcode an NMI's response fetches and
ignores: an NMI taken before an `ED`-prefixed instruction, whose handler starts with `LD C,L` (`$4D`), reads as
`RETI`. The chips' manuals describe their decoding that way, but no trace of the chips confirms it
([bus timing](#bus-timing-and-reti)).

The Model 16, 16B and Tandy 6000 add a 68000 board, which is not emulated: they run what a Model II or 12 runs, such as
TRSDOS-II, and not TRS-XENIX. The Model 16's TRSDOS-II 4.2 boots here with 512K (`ramKilobytes` 512), not 64K.

### Disk change

Port A's bit 2 is the selected drive's disk change signal (`DSKCHG*` on the drive cable, active low, which the board
inverts). The [Model II Technical Reference Manual](https://archive.org/details/Model_II_Technical_Reference_Manual_1980_Radio_Shack)'s
Table 7 says it "indicates that the selected drive has had its door opened since it was last selected". The drive
keeps it: Shugart's
[SA800/801](https://archive.org/details/SA800-801_Diskette_Drive_OEM_Manual_1977_Shugart) (section 7.10) and
[SA850/851](https://archive.org/details/bitsavers_shugartSA8ManualNov80_3348887) (section 7.8) OEM manuals give the
line true "when Drive Select is activated if while deselected the drive has gone from a Ready to a Not Ready (Door
Open) condition", reset "on the true to false transition of Drive Select if the drive has gone Ready". So here:

- Putting a disk in a drive or taking it out, from the Drives view, the debugger's media actions or a launch, latches
  that drive's signal; ejecting from an empty drive does nothing.
- Port A shows only the selected drive's signal.
- Selecting another drive, or none, clears the signal of the drive deselected when it has a disk in, as Shugart's
  drives reset it only "if the drive has gone Ready"; a drive left empty keeps it. Writing the select again for the
  same drive is no deselect, as on the board's latch.

Two cases follow the Technical Reference Manual's door-opened wording rather than Shugart's rule (a drive going from
Ready to Not Ready while deselected): a disk swapped while its drive is selected is latched, where a Shugart drive latches
only while deselected (and a real swap takes long enough for the drive to read not ready meanwhile), and a disk put
into an empty drive is latched, where a Shugart drive, already not ready, would not latch. Which the Model II's drives
do is unchecked.

TRSDOS 1.2 reads the bit before each access (its routine at `$0CF5`): set, it restores the drive, reads the disk's
description from track 0 again, and then deselects every drive (`$4F` to `$EF`), which clears the signal. With a disk
swapped in drive 1 between two `DIR :1` listings, it restores drive 1 before the second, where with the same disk left
in it seeks straight to the directory (`Trs80Model2RomTests.NoticesASwappedDisk`). TRSDOS 2.0a and 2.0b restore before
each listing either way. The boot ROMs never read the bit. Version 5 selects each drive in turn, then none, before it
boots from drive 0, so a disk put in drive 0 before the boot reads as unchanged by the time the DOS starts; versions 1,
2 and 3 deselect only after an error, so with them the DOS's first access to drive 0 sees it changed, as for a disk put
in while the ROM asks for one, and TRSDOS 1.2 reads its description again then.

### The keyboard

The keyboard has its own processor, an Intel 8021 with the ROM `65-1991` (MAME's `65-1991.z4`). It scans twelve rows
of eight keys and sends each key's code to the main board a bit at a time; the board latches it for port `$FC`.
`Trs80Model2Keyboard` does what the ROM does without running the 8021: it reads a row at a time, at the cycles the
ROM's instructions take, and keeps the ROM's state, so the codes and the cycles they latch on match the ROM's, which
`Trs80Model2KeyboardTests.HeldKeysMatchTheKeyboardRom` checks by running the ROM on an 8021 with its cycles counted.
MAME does not run the 8021: its `trs80m2kb` device is disabled, and MAME's generic keyboard latches each typed
character's ASCII directly, so it is no check on the codes.

Keys come two ways. The screen holds the Model II's keys down on the matrix while the host's are, by their place on
the keyboard (the debugger's `trs80m2/key` request, with a key's name, such as `A`, `ENTER` or `REPEAT`, and whether it
is down), so the scan finds them as it finds real keys. A key goes up only on the session it went down on: when the
screen moves to another debug session, or closes, the keys held on the one it leaves are let go there (`releaseAll`),
and the screen's Repeat button comes up; a screen showing another machine sends no Model II keys. Text pasted, typed
by the debugger or by a launch's keys arrives as codes, each a key pressed and let go once the program has taken the
one before, so none is dropped.

The ROM looks a key's code up in one of four tables, at `$200`, `$280`, `$300` and `$380`, by the key's position:

| Held | Table | Letters | Other main keys |
| --- | --- | --- | --- |
| Nothing | `$200` | lowercase | their own code: `1`, `-`, `{`, ... |
| CAPS on | `$280` | uppercase, with bit 7 set | their own code with bit 7 set |
| SHIFT, or LOCK on | `$300` | uppercase | the shifted code: `!`, `_`, `[`, ... |
| CTRL | `$380` | `$01`-`$1A` | the shifted code with bit 7 set, but `\|`, `\`, `~` and DEL for 0, 9, 6 and - |

CTRL comes first, then SHIFT or LOCK, then CAPS. The keypad, SPACE, BREAK `$03`, BACKSPACE `$08`, TAB `$09`,
ENTER `$0D`, ESC `$1B`, the arrows `$1C`-`$1F` (left, right, up, down), HOLD `$00`, and F1 and F2 `$01` and `$02`
send the same code whatever is held. Each press of CAPS turns it on or off; LOCK stays on until a SHIFT is pressed.
The brackets' keys send `{` and `}` alone and `[` and `]` with SHIFT. Every code from `$00` to `$7F` has a key but
`` ` `` (`$60`), which no table holds, so typing it does nothing. TRSDOS 1.2 and 2.0 clear bit 7 of every code they
read, so to them CAPS gives uppercase letters and the plain digits and punctuation.

The keyboard keeps up to seven codes in an eight-place ring and sends one at the end of each scan of its keys, once the
program has taken the last; the board latches it about 3 ms later. The 8021's cycle is 10 µs (30 of its clocks, about 3
MHz from an inductor across its crystal inputs, so not exact), and a scan in which no key changes takes 377 cycles,
3.77 ms, 85 more every third time it ages its list of the keys just pressed. Sending adds 294 cycles. A program that
takes each code at once gets one about every 6.7 ms. A key other than a modifier going down puts its code in the
ring and holds back the send at the end of that scan. A key let go while it is still on the list of the last eight
pressed is not seen to go up until the list ages it out, a pushed `$FF` every third aging call, so a key pressed again
less than about 60 to 85 ms after it first went down sends once (longer in about the first 0.2 s after power-on,
before the list first ages). More than seven codes waiting drops the rest.

Its first scan ends 5.6 ms after power-on and sends `$FF`: the ROM never sets its ring's tail, which its reset fills
with `$FF` like the rest of its RAM, so the ring reads as holding the `$FF` at its last place. The board latches it
8.6 ms after power-on. Every version of the boot ROM drops it unread as it waits for the drives (`SETTLE`, reading
`$FC` while the keyboard has a code), about 0.68 s after power-on, so no DOS sees it: TRSDOS 1.2, 2.0a and 2.0b,
TRSDOS-II 4.2 and LS-DOS 6.3.1 boot and list their directories as they did without it, TRSDOS and TRSDOS-II still
write a file, and all of them still match MAME, which sends none, through their directory listings. The reset switch
here resets the Z80 and its board, not the keyboard, so the keyboard sends it once, at power-on.

The keyboard does not repeat a held key on its own. Holding REPEAT with the last key pressed still down starts the
8021's timer at `$40`, counting every 32 cycles, and each end of a scan that finds it overflowed (192 counts, 61 ms)
sends the last code sent again: the first about 61 ms after the key's own, then about every 64 ms. While the latch is
full the code goes into the ring instead. It is the last code sent, not the key's, so with the latch left full since
power-on REPEAT sends `$FF`. With REPEAT down and the last key up, the ROM's end of a scan adds its flags to themselves
where it means to copy them (`ADDC A,R2` at `$00E1` rather than `MOV A,R2`, one bit apart, which a bad dump could
also explain, though there is no second dump to check), and this keyboard does the same: REPEAT with
SHIFT turns LOCK on, which stays on until a SHIFT is pressed again; with CAPS on, keys pressed while REPEAT is down
come from the shifted table; and with CTRL the flag that the last key is down comes on, so the last code repeats with
no key down, and later with REPEAT alone, until a key is pressed and let go. On the screen, Alt and the Repeat button
hold REPEAT. `Trs80Model2KeyboardTests` checks the table against the ROM, the codes typed and left out, the timing,
and held keys, REPEAT among them, against the ROM run on an 8021.

### Bus timing and RETI

The DMA asks for the bus with BUSREQ, which the Z80 samples on the last clock of every machine cycle, not only at the
end of an instruction; on the next clock it floats its address and data buses, MREQ, IORQ, RD and WR, but not M1, and
BUSACK answers (Zilog's
[Z80 CPU User Manual](https://archive.org/details/bitsavers_zilogz80UMCPUUserManual2004_1942140),
UM008004-1204: BUSACK and BUSREQ, page 8, and the Bus Request/Acknowledge Cycle, pages 15-16 and Figure 8). The DMA
then reads and writes in cycles of its own, three T-states for memory and four for I/O or as many as its timing bytes
give. In byte mode it gives the bus back after each byte, in burst mode when RDY goes inactive, and in continuous mode
it keeps the bus, idling while RDY is inactive, until the block ends or a match stops it (Zilog's
[Z80 CPU Peripherals User Manual](https://archive.org/details/bitsavers_zilogz80UMipheralsUsersManual2001_2401861),
UM008101-0601: the DMA's byte, burst and continuous modes, Figures 21-23, and its bus request and release, Figures
65-69, where "M1 is not tristated").

The board adds a wait state to every M1 fetch, for its 200 ns RAM, and to every memory access while the boot ROM, a
300 ns part, is enabled (Radio Shack's
[Model II Technical Reference Manual](https://archive.org/details/Model_II_Technical_Reference_Manual_1980_Radio_Shack_a),
Wait State Generation Logic, page 20), and the machine asserts WAIT for those T-states as its wait logic does. So
`RETI` in RAM takes 16 T-states, one more in each of its two opcode fetches, and in the boot ROM `LD A,[nn]` takes 17,
one more in each of its four memory cycles. A halted Z80's and an NMI's fetches are M1 cycles too, and wait; an
interrupt acknowledge, M1 with IORQ instead of MREQ, and I/O cycles do not. The stretched T-states run the devices, the
DMA among them, and count in the debugger's cycles. Whether MAME's `trs80m2` inserts these waits is unchecked.

The DMA moves one byte more than its block length, and a length of 0 moves 2^16 + 1 (the peripherals manual: the
DMA's Write Register Group, Block Length, after Figure 40). At the block's end its byte counter reads the length, the
source's address counter is past the last byte read and the destination's at the last byte written, as Table 11 gives
them for a transfer (Address and Byte Counting, page 76); Continue goes on from there.

So with Zilog's own cycles, a byte of a sector in byte mode takes the bus for 11 T-states: three from BUSACK to the
first cycle, as the manual's Figure 65 and its text have it, four to read the disk controller, three to write memory,
and one in which the Z80 takes the bus back. Table 17 counts 13 for the same transfer, two more before the first cycle,
and no trace of a real board has settled which is right. Between two bytes in byte mode the Z80 runs at least one
machine cycle. It gives up the bus after any of the machine cycles that its core has, which don't always end where the
chip's do ([`IsBusReleased`](../src/Retrocore.Cpu.Z80/Z80Processor.cs)). The DMA's cycles have no wait states here. Its
CE/WAIT pin takes them only if the program sets WR5's bit 4, and whether the board drives it then is open.
`Z80PeripheralBusTests` checks the T-states of each mode.

The CTC, SIO, PIO and DMA end a service when they see `ED` and then `4D` fetched as opcodes, not when the CPU
executes RETI. The CTC "decodes the two-byte RETI code internally", and in a chain "IEI becomes active on the chip
currently under service when an EDH Op Code is decoded. If the following Op Code is 4dh, the peripheral being
serviced is re-initialized" (the peripherals manual: the CTC's Return from Interrupt Cycle, page 29 and Figure 13;
the SIO's, page 307, says the same). The PIO decodes RETI "directly from the CPU data bus" (PIO Architecture, page
179), and while a request waits unacknowledged it forces IEO high for one M1 cycle after an `ED` (Interrupt
Servicing, page 197). The DMA expects "ED, 4D present on the data bus accompanied by M1", which another CPU can fake
by writing the two bytes to a phantom device that gates M1 (Interrupt Request, Acknowledge, and Return, page 147 and
Figure 57). An interrupt's acknowledgment is M1 with IORQ, not a memory read (the CPU manual: IORQ and M1, page 9).

The machine's snooper follows that description literally: it pairs a fetch of `ED` with the next opcode fetch,
whatever instructions they belong to. The manuals do not say whether the chips do more, such as skipping the byte
after a prefix or forgetting an `ED` at an acknowledgment, so wherever an `ED` and a `4D` are not one RETI, what the
snooper does is unverified. `Z80PeripheralBusTests` pins each row, what the CPU does and what the snooper does, the
same on the Model II and the Kaypro:

| Bytes | The CPU | The snooper |
| --- | --- | --- |
| `ED 4D` | RETI | Ends the highest-priority service, on the fetch of `4D`. |
| `ED 45`, `ED 5D` | RETN, and an undocumented RETN | Ends none. |
| `ED ED 4D` | An undefined `ED` instruction, which does nothing, then `LD C,L` | Ends one. |
| `CB ED 4D` | `SET 5,L`, then `LD C,L` | Ends one. |
| `DD ED 4D` | RETI, ignoring the `DD` | Ends one. |
| `3E ED 4D` | `LD A,$ED`, then `LD C,L` | Ends none: the `ED` is an operand, not an opcode fetch. |
| `DD CB 00 ED 4D` | `SET 5,(IX+0)`, copied to L, then `LD C,L` | Ends none: the fourth byte of `DD CB` is not fetched in M1. |
| `ED ED`, then an interrupt with vector `$4D` whose handler starts `LD C,L` | The interrupt, then `LD C,L` | Ends none at the acknowledgment, then the new service at the handler's `4D`. |

[MAME's Z80](https://github.com/mamedev/mame/blob/master/src/devices/cpu/z80/z80.lst), written independently, takes
the CPU's side instead: it tells the daisy chain of a RETI when it executes `ED 4D`, or the undocumented `ED 5D`,
`ED 6D` or `ED 7D`, passing the two bytes to the device in service through
[`z80daisy_decode`](https://github.com/mamedev/mame/blob/master/src/devices/machine/z80daisy.cpp). It would end no
service in the `ED ED 4D`, `CB ED 4D` and acknowledgment rows or at an NMI's fetch, and would end one for `ED 5D`,
so it is no evidence of the chips either. Settling these cases needs a logic analyzer's trace of the chips' M1, RD,
IORQ, data, IEI and IEO lines on such sequences.

## Disk images

These machines, like the Model I, read nine formats, by extension or, for `.dsk`, by contents:

| Format | Notes |
| --- | --- |
| JV1 | Single-density 10-sector tracks, as the Model I's DOSes use. |
| JV3 | Sector tables with density, side and record type per sector. |
| DMK | Raw tracks with their ID marks' offsets, single and double density. |
| IMD | ImageDisk, the usual format for Model II disks: FM and MFM, compressed, deleted and bad sectors. |
| HFE | The bits of each track, for the HxC floppy emulators and Goteks ([HFE images](DiskImages.md#hfe-images)). |
| TD0 | Teledisk, read only: normal (`TD`) and packed with Teledisk 2's advanced compression (`td`), its comment, raw, pattern and run-length sectors, FM and MFM, deleted and bad sectors. A sector skipped as unused or with no data field is left off its track, and one Teledisk read twice over a turn is kept once. A disk read from one saves as another format, such as IMD. |
| A2R | Applesauce flux captures, versions 2 and 3, read only (see below). A disk read from one saves as another format, such as DMK. |
| SCP | SuperCard Pro flux captures, read only (see below), saved as another format in the same way. |
| KryoFlux | A file for each track, named as `track00.0.raw` is, read only and saved in the same way. Any one of them opens the disk ([Flux captures](DiskImages.md#flux-captures)). |

A changed disk saves to its image in its own format, but for a Teledisk, A2R, SCP or KryoFlux image, which is read only.
Any disk saves as DMK or HFE, and as JV3 or IMD, and on the Model III and 4 as JV1 (`.dsk`, `.jv1`), where it fits
([Devices.md](Devices.md#the-debug-protocol)). A DMK or IMD image keeps its layout: its tracks, gaps and ID offsets, or
its comment, modes and compression, so an unchanged disk saves byte for byte, as it does to an HFE image. A new IMD
image is at 250 kbps, or at 500 kbps, an 8-inch drive's, when a track holds more than a 5¼-inch track does.

An A2R image holds the times between flux transitions, several revolutions of each track, as an Applesauce read the disk
(the [A2R 2.x](https://applesaucefdc.com/a2r2-reference/) and [3.x](https://applesaucefdc.com/a2r/) references). An SCP
image holds the same from a SuperCard Pro, or from another program that writes its format (its
[specification](https://www.cbmstuff.com/downloads/scp/scp_image_specs.txt)), and a KryoFlux stream too (its
[documentation](https://www.kryoflux.com/download/kryoflux_stream_protocol_rev1.1.pdf)). `FluxDisk` finds in each what a
Western Digital controller reads, as the FD1771 and FD179x data sheets define it: FM and MFM address marks, ID fields
and data fields with their CRCs, in FM at 4 and 2 microsecond cells and MFM at 2 and 1, so a track may mix densities. A
sector is the first copy, in any revolution, whose data CRC matched; when none did, the data most revolutions read, with
a CRC error. An ID field no revolution read with a good CRC, or with no data field after it, is left out. A drive
stepped in quarter tracks, an Apple drive's, gives each whole track; captures between tracks are skipped. A 40-track
disk captured by an 80-track drive at every step gives its 40 tracks. Real captures that have been read whole are an A2R
image of LDOS 5.3.1's single-density Model I disk, from an Apple drive (`Trs80RomTests.LdosBootsFromAnA2rFluxImage`),
and SCP images of a Model III CP/M disk, two Atari ST disks and a Color Computer FLEX disk with a single-density track;
one of the Atari ST's and the FLEX disk agree with their sector images
(`ScpImageTests.RealCapturesMatchTheirSectorImages`, when the captures are in the cache). Version 3 A2R images are
tested only on flux built from the documents, and 8-inch images of any format too. KryoFlux streams of two Atari ST
disks hold the same as the sector images that its own software made
(`KryoFluxImageTests.RealCapturesMatchTheirSectorImages`, when they are in the cache), and those of a 40-track PC disk
have been seen to list its files. An SCP image of a hard disk or a tape is refused.

## DOSes

These boot from drive 0, take the date and list their directories, on the SDK's ROMs (`BootsItsDos` in
`Trs80Model3RomTests`, and for the Model II in `Trs80Model2RomTests`, with LS-DOS 6.3.1's in
`Trs80Model2Tests.BootsLsDos`). Each writes a file that its image, saved back, boots with and lists (`DosSavesAFile` in
each). TRSDOS-II 4.2 boots with 512K (`Trs80Model2RomTests.BootsTrsdosII`) and writes a file too; its Teledisk image is
only read, so the disk saves as IMD (`Trs80Model2RomTests.TrsdosIISavesAFile`). The images are not in the repository:
the test reads them from `trs80-disks` among the [external files](Development.md#external-files) and is
inconclusive without them. They are from the Internet Archive.

| Machine | DOS | File | Internet Archive item | SHA-256 |
| --- | --- | --- | --- | --- |
| Model III | TRSDOS 1.3 | `TRSDOS13.dmk` | `model-iii-trsdos-disk-operating-system-and-basic-interpreter-v-01.03.00-1980` | `e3b191b4…` |
| Model III | TRSDOS 1.3 | `TRSDOS13.imd`, the same item's IMD copy | as above | `c58adf34…` |
| Model III | LDOS 5.1.3 (SMAL-LDOS) | `LDOS513.dsk` (JV3) | `os-m-3-smal-ldosv-513` | `7407ac56…` |
| Model 4 | TRSDOS 6.0.0 | `TRSDOS60.dmk` | `model-4-trsdos-and-basic-interpreter-v-6.0-1983` | `710543cd…` |
| Model 4 | TRSDOS 6.0.0 | `TRSDOS60.imd`, the same item's IMD copy | as above | `99df9574…` |
| Model 4 and 4P | TRSDOS 6.2.0 | `TRSDOS62.imd` (`T80M4DOS.IMD`) | `cpm22_202207` | `bed5f992…` |
| Model 4 and 4P | LS-DOS 6.3.0 level J | `LSDOS63J.dsk` (JV3, `ldos63j.dsk`) | `cpm22_202207` | `c419e101…` |

The item names are the download pages' last path segment, `https://archive.org/details/<item>`. The same item
`cpm22_202207` has the Model 4's CP/M 2.2 (Montezuma Micro, BIOS 2.32), `cpm22.dsk` (JV3, SHA-256 `db4dc076…`), which
is kept in `model4-cpm`: `CpmSystemDiskTests` boots it and runs a program added to it, and the SDK's `cpm` environment
builds on it.

The Model II's DOSes are not among those items. They are in MAME's `trs80m2` software list, in the Internet Archive item
`MAME_0.202_Software_List_ROMs_merged`, as `trs80m2.zip` (SHA-256 `813f8840…`). That holds a zip for each entry, named
below with the file in it. The fixtures keep them under new names. TRSDOS 1.2, 2.0a and 2.0b boot, take the date and
time and list their directories (`Trs80Model2RomTests.BootsItsDos`), and match MAME 0.289 through the listing
(`Trs80Model3OracleTests.Model2DosMatchesMame`). Each copies a file on its one disk with `COPY HERZ50:0 TO SAVED:0` (on
2.0 `LPII` in place of `HERZ50`; 2.0 asks for the source and destination disks in turn), and the image saved back boots
and lists it (`Trs80Model2RomTests.DosSavesAFile`). TRSDOS checks each sector it writes by reading it back through a DMA
search, with port A at its own code; while the DMA wrote what a search read, that overwrote TRSDOS's seek routine, and
the copy stopped with `ERROR 128`, where MAME 0.289's, given the same keys by hand, finishes. LS-DOS 6.3.1 boots, takes
the date and lists its directory (`Trs80Model2Tests.BootsLsDos`), and matches MAME 0.289 through the listing
(`Trs80Model3OracleTests.Model2LsDosMatchesMame`), which runs it in MAME from an IMD copy. It dumps memory to a new
file with `DUMP SAVED/CMD (START=X'7000',END=X'70FF',TRA=X'7000')`, and the DMK image saved back keeps its length,
header and every track's IDAM pointers, and boots and lists it (`Trs80Model2RomTests.DosSavesAFile`); MAME 0.289, given
the same keys, lists the file the same way (`Model2LsDosMatchesMame`, its second row). TRSDOS-II 4.2 is a Teledisk
image, which reads whole (`TelediskTests.ReadsTrsdosII`) and boots with 512K, takes the date and time and lists its
directory (`Trs80Model2RomTests.BootsTrsdosII`). Its `BOOT16` loads the Model 16's 68000 program, `Program Loaded`, and
then stops with `*** 68000 Memory Fault at Page Address = 00000000 *** Boot ABORTED`, as there is no 68000 board, here
or in MAME's `trs80m2`; TRSDOS-II carries on to its prompt. It matches MAME 0.289 through its listing, but for the time
in the heading (`Trs80Model3OracleTests.Model2TrsdosIIMatchesMame`), with MAME reading an IMD copy of the image, as MAME
refuses the Teledisk image itself ([Comparing with MAME](#comparing-with-mame)). It copies a file on its one disk with
`COPY BIGBEN:0 TO SAVED:0`, asking for the source and destination disks in turn as TRSDOS 2.0 does; MAME 0.289's does
the same with the same keys. A Teledisk image is only read, so saving the disk back to it answers `readOnly`; saved as
IMD, it boots and lists the file (`Trs80Model2RomTests.TrsdosIISavesAFile`). It puts its stack in bank 15, the last 32K
bank, so with 64K it stops after `Loading`, here and in MAME ([below](#trsdos-ii-and-bank-15)).

Each of the Model III's and 4's DOSes writes a file, `SAVED/CMD`, and the image the disk is saved to boots and lists
it (`Trs80Model3RomTests.DosSavesAFile`). TRSDOS 1.3, 6.0 and 6.2 and LS-DOS 6.3 dump memory to it, and SMAL-LDOS,
which has no `DUMP`, copies a file to it. TRSDOS 1.3's `DUMP` takes its addresses as bare hexadecimal,
`DUMP SAVED/CMD (START=7000,END=70FF,TRA=7000)`. Given TRSDOS 6's `X'7000'` it stops with `ERROR 11`, which its
manual lists as an illegal command parameter
([Model III Disk System Owner's Manual](https://archive.org/details/Model_3_Disk_System_Owners_Manual_1980_Tandy_a),
`DUMP` and the error codes), and writes nothing (`Trs80Model3RomTests.Trsdos13DumpRejectsHexNotation`).
TRSDOS 1.3's `COPY` from drive 0 to drive 0 copies with one disk, asking for the source and destination disks in turn,
and finishes once each prompt is answered with ENTER. In MAME 0.289's `trs80m3`, checked by hand, `DUMP` gives the
same `ERROR 11` and `COPY` asks for the same disks: no test runs TRSDOS 1.3's `COPY`, nor does an oracle test run
`DUMP` or `COPY`.

Retrocore reads, changes and makes disks of TRSDOS 1.2 and 2.0 outside the machine
([DiskImages.md](DiskImages.md)). An empty one has the same bytes as `FORMAT` puts on it, but for Tandy's programs on
track 0, the notice in the last sector of TRSDOS 2.0's tracks, and the dates
(`Trs80Model2RomTests.FormatMakesTheSameDisk`), and TRSDOS and its BASIC list, run, delete and save files on it
(`TrsdosUsesWhatIsWritten`).

TRSDOS's boot code checks the machine before it loads the DOS. One check copies 80 bytes to video RAM with the DMA,
interrupting at the block's end with status affecting the vector, and waits for the routine at that vector; a vector
naming another cause shows `BOOT ERROR DM 23`. In TRSDOS 1.2's boot code, as loaded at `$1400`, `DM` names the DMA
test (the codes are at `$171B`: `LM`, `HM`, `DM`, `PI`) and `23` is the code it returns at `$15C5` when the routine's
flag is not set.

| Machine | DOS | File | In `trs80m2.zip` | SHA-256 |
| --- | --- | --- | --- | --- |
| Model II | TRSDOS 1.2 | `M2TRSDOS12.imd` | `tdos12.zip`: `trsdos12.imd` | `f5974034…` |
| Model II | TRSDOS 2.0a | `M2TRSDOS20A.imd` | `tdos12.zip`: `tdos20/tdos20a.imd` | `d1ff42e4…` |
| Model II | TRSDOS 2.0b | `M2TRSDOS20B.imd` | `tdos12.zip`: `tdos20/tdos20b.imd` | `33128ef8…` |
| Model II | TRSDOS 2.0's calculator disk, not a DOS | `M2TDOSCALC.imd` | `tdos12.zip`: `tdos20/tdoscalc.imd` | `87baf052…` |
| Model 16 | TRSDOS-II 4.2 | `M16TRSDOS42.td0` (Teledisk) | `tdos12.zip`: `tdos42/tr16sys.td0` | `d46c1c43…` |
| Model II | LS-DOS 6.3.1 | `M2LSDOS631.dmk` | `lsdos631.zip`: `l2-631a.dmk` | `1870918f…` |

### TRSDOS-II and bank 15

After `Loading`, TRSDOS-II 4.2's routine at `$1549` selects bank 15 for the upper 32K (port `$FF`), writes `$03` to
port `$DF` and `$80` to port `$DE`, and sets the stack to `$C000`. With 64K nothing answers in bank 15: a push is lost
and a pop reads back `$FF`s, so the first `RET` from that stack, at `$1885` after the `CALL` at `$1952`, goes to
`$FFFF`, where this machine reads `$FF` (`RST 38`) and runs into `$0038`. MAME reads the empty bank as `$00`, so its
`RET` would go to `$0000`; where it then stops is untraced.

Before that, at `$1E29`, the loader tests bank 15. When it does not answer as RAM, the loader steps `$DF` through 7, 11
and on, at most 8 times, with `$DE` at `$84` for each test and `$86` after it, keeps the value before the first that
fails (or the last tried), and copies it to `$1566`, the operand of the routine's `LD A,$03`. With 512K bank 15 answers
and the probe is skipped.

Ports `$DE` and `$DF` are the Model 16's 68000 board's latches, and there is no board here. MAME's `trs80m16` labels
`$DF`'s bits A15-A22 and `$DE`'s bit 7 A14 but never maps the window they choose, and its `$DE` also drives the 68000's
HALT and RESET (bits 2 and 3, which `$80` releases), with the 68000 itself disabled. How a Model 16 lays out bank 15 and
the board's RAM is unchecked, as is what a real Model II's bus returns for memory that nothing answers.

## Typed and pasted text

Text typed or pasted through the debugger (the display panel's paste and the debug protocol's key requests) is pressed
as the running ROM reads the keys. On the Model I, III, 4 and 4P that is `Trs80Keyboard.Type`'s work, and each key
waits, for at most 10 seconds, until the program reads its row again after the last one, as BASIC doesn't while it
stores a line. Under Level II on the Model III and 4, and the DOSes of the Model III, 4 and 4P, text comes out as
written except that a lowercase letter comes out in uppercase while caps lock is on, and Level II and the Model III's
DOSes read `^` as `[`, Level II's exponent sign, and leave out a few characters ([below](#typed-symbols)). There an
uppercase letter is typed as its key with shift and a lowercase letter as its key alone, as MAME types them; ` is
shift and @. That is how their Level II ROM and their DOSes read the keys:

| Running | Caps lock at start | Letter alone | Shift and letter |
| --- | --- | --- | --- |
| Level II on the Model III and 4 ([`KBTAB`](../src/Retrocore.Machines.Trs80/Roms/Model3.asm)), TRSDOS 1.3, LDOS 5.1.3 | on | uppercase | uppercase |
| TRSDOS 6.0 and 6.2, LS-DOS 6.3 (4 and 4P) | off | lowercase | uppercase |

Turning caps lock off (shift and 0, or the Model 4's CAPS) makes the letter alone lowercase; turning it on makes it
uppercase. Shift and a letter is uppercase in every case, so an uppercase letter always comes out as written. A
lowercase letter comes out in uppercase while caps lock is on, since no key then gives lowercase: Level II's table
has uppercase in both its shift lock quarters, and the Model 4's shift cancels shift lock to reach its uppercase
shifted quarter. The lock's state is in each DOS's own memory, so the keyboard does not follow it. The DOSes'
behavior was found by booting each image here, and the comparison with MAME agrees with it.

Level II on the Model I reads a letter alone as uppercase and with shift as lowercase, so there a lowercase letter is
typed with shift. Level I, on the Model III or the Model I, reads shift and a letter as its control code, so there
every letter is typed as its key alone and comes out in uppercase, and ` has no key. The Model II types the codes as
written, those its keyboard sends: every ASCII code but `` ` ``, and the codes with bit 7 set that CAPS and CTRL give
([the keyboard](#the-keyboard)).

### Typed symbols

Level II's exponent sign is code `$5B`, the up arrow's key, which the Model I shows as an arrow and the Model III and
4 as `[`. So under Level II, and the Model III's DOSes, `^` and `[` are both typed as the up arrow, and a pasted
program's powers work with either. `\`, `]`, `_`, `{`, `|`, `}` and `~`, which Level II's keyboard driver has no key
for, are left out there. Level I reads shift and the up, down, left and right arrows as `[`, `\`, `]` and `^`
(`KEY_SPECIAL_CODES` in [`Level1.asm`](../src/Retrocore.Machines.Trs80/Roms/Level1.asm)), so they are typed so. The
systems that run in the Model 4's own memory maps have more of them on keys pressed together, with the first down
before the second, and Retrocore types them so:

| Running | `[` | `\` | `]` | `^` | `_` | Others |
| --- | --- | --- | --- | --- | --- | --- |
| TRSDOS 6 and LS-DOS (4 and 4P) | CLEAR `,` | CLEAR `/` | CLEAR `.` | CLEAR `;` | CLEAR ENTER | `{`, `\|`, `}` and `~`: CLEAR, then SHIFT with `,`, `/`, `.` and `;` |
| Montezuma Micro's CP/M 2.2 | CTRL 8 | CTRL `/` | CTRL 9 | CTRL 5 | CTRL `-` | `` ` `` CTRL 7, `{` CTRL `,`, `\|` CTRL 1, `}` CTRL `.`, `~` CTRL 3 |

The *TRS-80 Model 4 Disk System Owner's Manual* gives `^`, and the CP/M manual's section 5 all of its own; the rest
were found by pressing the keys in TRSDOS 6's BASIC. CP/M is known by its jumps at `$0000` and `$0005`.

## ROMs

The SDK's sources, in [`src/Retrocore.Machines.Trs80/Roms`](../src/Retrocore.Machines.Trs80/Roms), are maintained by
hand and assemble byte-identically to each chip they cover:

| Source | ROM |
| --- | --- |
| [`Model3.asm`](../src/Retrocore.Machines.Trs80/Roms/Model3.asm) | The Model III's 14K ROM (`ROMC` `'C'` or `'B'` for ROM C's revision) and the Model 4's (`MODEL = 4`). It includes [`Level2.asm`](../src/Retrocore.Machines.Trs80/Roms/Level2.asm), whose `MODEL` blocks hold the Model III's changes to Level II, and [`Model3Equates.asm`](../src/Retrocore.Machines.Trs80/Roms/Model3Equates.asm). |
| [`Level1.asm`](../src/Retrocore.Machines.Trs80/Roms/Level1.asm) | With `MODEL = 3`, the Model III's Level I ROM (`8040032`): the Model I's Level I with `LPRINT` and `LLIST`, the Model III's ports and NMI, and its restarts moved. |
| [`Model4PBoot.asm`](../src/Retrocore.Machines.Trs80/Roms/Model4PBoot.asm) | The 4P's boot ROM. |
| [`Model2Boot.asm`](../src/Retrocore.Machines.Trs80/Roms/Model2Boot.asm) | The Model II's boot ROMs: `VERSION` 1 (`8043216`), 2 (`8047316`), 3 (`cpu_2119`, or `cpu_11be` with `FILL_11BE`) and 5 (`u54`). Version 4 (`cpu_fc86`) has no source, as no good dump of it is known. |
| [`Model3CharacterGenerator.asm`](../src/Retrocore.Machines.Trs80/Roms/Model3CharacterGenerator.asm) | The Model III's and Model 4's character generator, and with `MODEL4P` the 4P's. |
| [`Model2CharacterGenerator.asm`](../src/Retrocore.Machines.Trs80/Roms/Model2CharacterGenerator.asm) | The Model II's character generator. |

The SDK builds what a launch runs when you have no ROMs of your own: the Model III's revision C ROM (or with `"rom": "level1"` its
Level I ROM), the Model 4's, the 4P's boot ROM and the Model II's newest boot ROM (version 5). `sdkRoms` names another
copy of the sources.

### Level I

A Model III with `"rom": "level1"` runs Level I BASIC from its 4K ROM, the ROM space above it empty, with
250 baud tapes (`CSAVE` and `CLOAD`) and `LPRINT` and `LLIST` on the printer. It has the BASIC thread, as Level I on
the [Model I](Trs80ModelI.md#debugging) does, from the symbols of `Level1.asm`'s Model III build, and its `basic`
launch runs a `.level1.bas` file. Neither ROM reads the other's tapes; a tape recorded for the other one still goes in, and the debug
console and the Drives view say so, as on the [Model I](Trs80ModelI.md#the-machine). The Model 4 has only the Model III
ROM, so its warning for a Level I tape names the machines that play one.

The ROMs come from [the ROM library](Roms.md): from your own places, or the SDK's build. With `roms` as text, a
`romDirectory` or a `bootRom`, they are MAME's dumps or that build by the [Model I's older rule](Trs80ModelI.md#roms):
`roms` (`auto`, `sdk` or `dumps`), then `romDirectory`, else `RETROCORE_TRS80_ROMS`, else the cache's
`trs80-roms\extract`. The SDK's builds are byte-identical to the Model III's revision C ROM, the Model 4's, the 4P's,
`u54.u11` and the character generators. The dumps are under MAME's names, in the folder or its `trs80m3`,
`trs80m4`, `trs80m4p`, `trs80m2` or `trs80m16` folder:

| Machine | System ROM | Character generator |
| --- | --- | --- |
| Model III | `8041364.u104`, `8040332.u105` and `8040316c.u106` (or `8040316b.u106`), or one 14K `trs80m3.rom`; Level I's is `8040032.u104` | `8044316a.u36` |
| Model 4 | `trs80m4.rom`, or the Model III's in a folder `romDirectory` or `RETROCORE_TRS80_ROMS` names | `8044316a.u36` |
| Model 4P | `8075332.u69` | `8049007.u103` |
| Model II, 12, 16 | The newest of `u54.u11`, `cpu_fc86.u11`, `cpu_2119.u11`, `cpu_11be.u11`, `8047316.u11` and `8043216.u11`, or the one `bootRom` names | `8043316.u9` |

A launch with a ROM directory, or `RETROCORE_TRS80_ROMS`, that lacks the machine's system ROM, or holds a part or a
character generator of the wrong size, fails and names the file. Under `auto` the cache's folder in that state gives
the SDK's build instead, so one folder can hold some machines' sets and not others; it serves a Model 4 only its own
`trs80m4.rom`, as the Model III's parts are not the Model 4's ROM. A character generator missing from the dumps'
folder is built from its source. `bootRom` names a dump, so it needs the dumps.

Each of these ROMs has a symbol file too, for the debugger to use where its source isn't there:
[ROMs with symbols and no source](Trs80ModelI.md#roms-with-symbols-and-no-source).

## Debugging

The machines are in the Run and Debug dropdown and **Retrocore: Start Machine…**. Launch configurations name
`"machine": "trs80-model3"` with `"model"` `3`, `4` or `4p` (`"trs80-model4"` is the Model 4), or
`"machine": "trs80-model2"` with `"model"` `2`, `12` or `16`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Model 4: TRSDOS 6",
    "machine": "trs80-model3",
    "model": "4",
    "disks": ["${workspaceFolder}/disks/trsdos6.dsk"]
}
```

The options are `roms`, `romDirectory`, `sdkRoms`, `rom` (Model III: `level2`, the default, or `level1`), `ramKilobytes`, `disks`, `diskController` (the Model III family's; on when disks are
given), `cassette` and `fastCassette` (Model III and 4), `fastDisk` (Model II: flat out while the controller works),
`bootRom` (Model II), `bootSeconds`, `screen` (`white`, the Model III family's default, `green`, the Model II's, or `amber`) and `speed`. A `source` or `program` loads at `$7000`.

The Model III's **ROM**, the Model III ROM or Level I BASIC, is a setting in Start Machine's options and the Machine
view, as the Model I's is ([Debugging](Trs80ModelI.md#debugging)): changed while off, the tape and memory (16, 32 or
48 KB under either ROM) stay, and Level I takes out the disks and the disk controller; while it runs, the ROM row
starts the machine again with the other ROM, after asking.

The display panel types the Model I's keys on the Model III family (Esc is BREAK, Home is CLEAR). On the Model II it
holds the keys down on the keyboard's matrix while the host's keys are down, by their place on the keyboard (Esc is
BREAK, Caps Lock is CAPS, and Alt or the Repeat button is REPEAT), types the character of a key with no place there,
and, while the Ctrl button is latched, the next key's character as a control character; it has buttons for BREAK,
HOLD, F1 and F2 ([the keyboard](#the-keyboard)). **Machine reset** stops at
`$0066` on the Model III family, whose reset button raises the NMI, and at `$0000` on the Model II, whose reset switch
resets the Z80. The **Drives** view shows the cassette and drives.

The call stack, registers, ports, memory and breakpoints work as on the Model I. When the running ROM is one the SDK's
sources build (whether from the sources or a dump), its source debugs as a ROM module, so stepping into the ROM shows
`Model3.asm`, `Level2.asm`, `Model4PBoot.asm`, `Model2Boot.asm` or `Level1.asm`. The Model III's and Model 4's BASIC is
Level II's, at Level II's addresses, so they have the BASIC thread as the Model I has; with `rom` `level1`, the Model III
has Level I's, as [above](#level-i).

## Testing

| Test | Checks |
| --- | --- |
| `Trs80Model3Tests` | The Model III's map, clock interrupt and its mask, keyboard and NMI; the clock's 30 and 60 Hz; typed letters' keys, with shift for uppercase, and on Level I without shift; the Model 4's maps, paging, speed and 80x24; the 4P's boot ROM; the FD1793 with wait and NMI, INTRQ ending the wait; the cassette motor. |
| `Trs80RomSourceTests` | Each source builds to its ROM's SHA-256, and with the dumps, byte for byte. |
| `Trs80Model3RomTests` | The real ROMs, built from source: the Model III and Model 4 boot through `Cass?` and `Memory Size?` to BASIC and run a statement; the 4P, with no disk, says the drive is not ready; versions 1, 2, 3 and 5 of the Model II's boot ROM ask for a diskette; the Model 4 ROM's clock counting the interrupts at 2 and 4 MHz; the Model 4's function keys' codes, with and without shift; `CSAVE` and `CLOAD` at 1500 and 500 baud, a hand-written 1500 baud CAS image loading; Level I booting to `READY`, taking a statement typed in lowercase, and saving and loading at 250 baud; and, with the [DOS images](#doses), each DOS booting to its prompt and listing its directory, and the Model 4's DOSes showing typed text in the case it was typed. |
| `Trs80Model2Tests` | Banked RAM; the board's wait states in opcode fetches, and in every memory access under the boot ROM; the CTC's mode 2 keyboard interrupt with `RETI`, and an NMI's ignored fetch reading as `RETI`; the clock NMI, and its latch that enabling does not repeat; the 6845; the DMA reading a sector, and its end-of-block vector with and without status affecting it; the PIO showing a two-sided disk and a disk change; IMD and DMK images. |
| `Trs80Model2KeyboardTests` | The keys' codes alone, with CAPS, SHIFT and CTRL against the keyboard ROM's tables (with the `trs80m2` set); the codes typed and those no key sends; the `$FF` at power-on; a code sent at the end of a scan once the last is taken, and latched about 3 ms later; the aging every third call lengthening the scan; REPEAT sending the last code again, with CTRL with no key down, and a typed code stopping it; keys found by name; and keys held, tapped, rolled over, held with REPEAT, SHIFT, CAPS and CTRL and with the latch full, the codes and the cycles they latch on against the ROM run on an 8021 (with the `trs80m2` set). |
| `Trs80Model2RomTests` | The boot ROM, built from source, booting TRSDOS 1.2, 2.0a and 2.0b from the [DOS images](#doses), taking the date and time and listing their directories, and each copying a file that its image, saved back, boots with and lists; LS-DOS 6.3.1 dumping memory to a file that its DMK image, saved back, boots with and lists; TRSDOS 1.2 noticing a disk swapped in drive 1 by its disk change signal; and TRSDOS-II 4.2, with 512K, from its Teledisk image, taking the date and time and listing its directory, and copying a file that the disk, saved as IMD, boots with and lists. |
| `TelediskTests` | Teledisk images built in the test, normal and packed (by `LzhufCompressor`, a port of LZHUF.C's compressor), with every sector encoding and flag, the comment, damaged images refused, finding one by its contents and saving it as IMD; and TRSDOS-II 4.2's image read whole, pinned by digest, when it is in `trs80-disks`. |
| `Z80PeripheralBusTests` | On the Model II and the Kaypro, which opcode fetches of `ED` and `4D` end an interrupt's service, beside what the CPU does with them, and that an acknowledgment's vector does not; the T-states in which the Model II's DMA takes the bus, moves its bytes and gives it back in each mode, and its block length and counters, a length of 0 moving 65,537 bytes ([bus timing](#bus-timing-and-reti)); a search writing nothing, and a search and transfer stopping on a match, its vector giving the cause. |
| `Trs80Model3OracleTests` | Against MAME 0.289, video RAM cell for cell after the same keystrokes on the same ROMs: Model III and Model 4 BASIC running a program; the Model 4's function keys and its clock's count at 2 MHz; with the [DOS images](#doses), TRSDOS 1.3 and 6.0 from their DMK and IMD images, LDOS 5.1.3, TRSDOS 6.2 and LS-DOS 6.3 booting, taking the date and listing their directories; the Model II's boot ROMs, versions 1, 2, 3 and 5, asking for a diskette; and TRSDOS 1.2, 2.0a and 2.0b, LS-DOS 6.3.1 and, with 512K, TRSDOS-II 4.2 on the Model II booting, taking the date and listing their directories, LS-DOS 6.3.1 also after writing a file. See [Comparing with MAME](#comparing-with-mame). |
| [`tools/Test-Trs80Model3Dap.mjs`](../tools/Test-Trs80Model3Dap.mjs) | Each machine launching from stand-in dumps it writes, and the Model III and II from the SDK's sources, with source in the stack trace; the missing-dump error, threads, hardware rows, and the Model II's reset stop. |

## Comparing with MAME

`Trs80Model3OracleTests` runs MAME with [`tools/Trs80Model3Oracle.lua`](../tools/Trs80Model3Oracle.lua). The script
types the same keystrokes at the same emulated seconds and dumps the screen's video RAM, from MAME's `:videoram` or
`:video_ram` share. The machine here runs the SDK's builds of the same ROMs over the same devices' time, counting 2 MHz
T-states while the Model 4 runs at 4 MHz. The screens must then match, cell for cell. MAME comes from `RETROCORE_MAME`,
`mame/mame` or `mame/mame.exe` in the external data folder, or a Linux package's (`apt install mame` puts it in
`/usr/games`). The tests target MAME 0.289; Ubuntu 24.04's package is 0.264, which passes all but the DMK images' tests
and the Model II's LS-DOS, which in 0.264 has not asked for the date by the time it is typed. Retrocore's cloud
environment's setup script unpacks MAME 0.289's package, with its libraries, from Ubuntu's `stonking` release archive as
`/usr/local/bin/mame-0.289`, in `RETROCORE_MAME`. Its ROM sets, `trs80m3`, `trs80m4` and `trs80m2`, are in
`trs80-roms/mame`. Without its set the Model 4's tests build MAME's `trs80m4` set from the SDK's sources, after checking
that the builds have the SHA-1s MAME lists for it (`mame -listroms trs80m4`), and the others are inconclusive.

What the comparison has to allow for:

- **Drives.** MAME's Model III and 4 drives are a configuration switch, off by default: its controller then reads
  `$FF` and the ROM starts BASIC. The DOS tests turn the switch on. The BASIC tests run without the controller here.
  With the switch on and drive 0 empty, MAME's ROM waits at `Diskette?`, as this one does. MAME's `trs80m3` has two
  drives and the Model III here four, so TRSDOS 1.3's banner shows `Number of Drives = 2` there and `4` here; the
  comparison's last screen, after `DIR`, no longer shows the banner.
- **Images.** TRSDOS 1.3 and 6.0 run from both their DMK images and their IMD copies. MAME 0.264 does not read the
  DMK images, so with it the two DMK tests fail, and only the IMD copies' tests cover those DOSes.
- **Keys.** MAME types an uppercase letter with shift and a lowercase one without, as `Trs80Keyboard.Type` does for
  Level II on the Model III and 4 and the DOSes ([Typed and pasted text](#typed-and-pasted-text)), so both press
  the same keys. Where they differed, TRSDOS 6.0, which starts with caps lock off, echoed `dir` here and `DIR` in
  MAME.
- **Keys MAME cannot type.** A script entry `@port,field,state` presses (1) or releases (0) a key by MAME's port and
  field names, such as `@:LINE7,F1,1`, for the function and shift keys.
- **Time.** The script compares MAME's time, whole seconds and attoseconds, with each time as an attotime
  (`emu.attotime.from_double`). `machine.time.seconds` is only the whole seconds, and `machine.time:as_double()`
  rounds a frame just short of a second, such as the PET's at 2.999999999999999880, up to it, a frame early.
  It logs when each entry fired, and every comparison checks that each one fired within 0.025 s, a frame and a
  margin, after its time (`MameSchedule.ShouldHaveFiredOnTime`). `MameSchedule` writes the times in plain decimal
  and refuses a `|` in an entry's text, which the script would split.
- **The Model 4's clock at 4 MHz.** MAME, 0.264 and 0.289 alike, keeps it at 30 Hz, where the technical references
  give 60 Hz: its clock interrupt is periodic, at 20.2752 MHz / 10 / 67584, whatever the CPU's speed. So the
  clock's count is compared at 2 MHz only. The Model 4 DOSes run at 4 MHz, so their comparisons run with the two
  clocks at different rates; their screens after `DIR` show no time, but the cursor's blink, which the clock drives,
  may be in a different phase.
- **The cursor.** A DOS blinks its cursor, so one cell may differ, where one side shows a space, and only where the
  cursor waits, after everything else on the screen.
- **The Model 4's screen.** The first 1,920 bytes of its 2K of video RAM, the 80 by 24 screen while the 6845 starts
  at 0 as these DOSes leave it, are compared in either mode, so the cells compared, and the search for the text that
  shows MAME got through the script, do not depend on this side's 64 or 80 column switch. Past them, a DOS's
  leftovers differ.
- **MAME's settings.** MAME runs with `-noreadconfig`, so no `mame.ini` or machine's `.ini`, such as one choosing
  another BIOS, changes the run.
- **The Model II's wait states.** The board's wait in each opcode fetch, and in each memory access under the boot
  ROM, slows its code here ([bus timing](#bus-timing-and-reti)); whether MAME's `trs80m2` inserts them is unchecked,
  so the screens it compares may come at different times.
- **The Model II's boot ROM** is chosen by MAME's BIOS name: `c8ff`, `2bff`, `2119` and `9733` for versions 1, 2, 3
  and 5.
- **The Model II's port A in MAME.** MAME's `trs80m2` reads the drive's two-sided and disk change signals into the
  PIO's port A as the drive gives them, active low, where the Technical Reference Manual's Table 7 (port `E0H`) gives
  1 for a two-sided diskette and 1 for a door opened since the drive was last selected. So in MAME a single-sided
  diskette reads as two-sided and every drive as opened. TRSDOS 1.2 then restores the drive before each access that
  checks it (its routine at `$0CF5`, whose `IN` at `$0D19` reads port A, takes bit 2 set as a changed disk), 17 times
  in its first 30 seconds where it does so once here, so it asked for the date after about 30 seconds, where it asks
  here after about 16, and was as slow to list its directory. The script corrects MAME (`RETRO_FLIP`, `E0,06`) on
  every Model II run with a disk (an empty drive reads 0 for both in MAME, as one that has held no disk does here),
  and MAME's TRSDOS 1.2 then asks for the date after about 17 seconds. LS-DOS 6.3.1 lists its directory either way.
  The correction only inverts MAME's line, so bit 2 reads 1 for a changed disk on both sides; this side's latch clears
  as the drive is deselected ([Disk change](#disk-change)), and what clears MAME's is unchecked. The comparisons with
  a disk swap none and run version 5 of the boot ROM, so this side's latch is clear by the time the DOS starts.
- **The Model II's clock in MAME.** MAME raises the clock's NMI whenever `$FF` enables it while the divided vertical
  sync is high, though reading `$FE` acknowledged that tick, where the Technical Reference Manual's RTC and NMIRQ* logic
  latches each tick and only gates the latch with `$FF` bit 5. TRSDOS enables it again around its disk accesses as it
  starts, so MAME's clock gains two or three seconds there. The seconds of the time in TRSDOS's directory heading may
  differ; the comparison takes them from MAME's, once both show a time in the same place. TRSDOS-II writes `$FF`
  hundreds of times a second as it boots and runs `BOOT16`, and MAME 0.289 then reads `$FE` up to about 280 times a
  second, where 30 ticks come (counted with a Lua tap; it reads it 30 times in a quiet second), and gains over a minute:
  its listing's heading showed `12.01.41` where this side's showed `12.00.24`, 24 seconds after the time was set. MAME
  0.264's, run by hand, showed `12.01.44`. So the TRSDOS-II comparison checks the heading's time here against the time
  since the clock was set and takes the whole time from MAME's.
- **The Model II's clock's phase in MAME.** MAME 0.289's `trs80m2` leaves the divider that halves the vertical sync
  uninitialized: its saved item `m_rtc_int` starts as 0 in some runs and as 526, 32,759 or the like in others. So the
  clock's phase, and with it whether the NMI comes as `$FF` first enables the clock, differs from run to run, and
  LS-DOS 6.3.1 boots in one phase (5 runs of 5 from 0) and hangs before it asks for the date in the other (5 of 5 from
  1). The script starts it at 0 (`RETRO_CLEAR`), as this side's starts.
- **The Model II's keys** are each typed at their own time, a tenth of a second apart, as MAME's natural keyboard
  would type the string, so the date and time are set at the same moment on both sides.
- **The Model II's LS-DOS image.** MAME's `trs80m2` reads no DMK image (its software list marks `lsdos631`
  unsupported), so MAME runs an IMD copy of `M2LSDOS631.dmk` that the media library writes, and this side the DMK
  image.
- **TRSDOS-II's image.** MAME 0.264 and 0.289 refuse `M16TRSDOS42.td0` for cylinder 72 side 1
  (`Incorrect layout on track 72 head 1`), which Teledisk listed over more than one turn, so MAME runs an IMD copy that
  the media library writes from the image as read here, with `-ramsize 512K`, and this side the Teledisk image.

## What is not done yet

- **The Model II's boot ROM version 4**, MAME's `cpu_fc86` of 1982-11-18, which MAME lists with no good dump known,
  so `Model2Boot.asm` has no source for it.
- **The Model II's bus timing**: what the chips do with an `ED` and a `4D` that are not one RETI
  ([bus timing](#bus-timing-and-reti)), and the DMA's interrupt on RDY, its pulse output and wait states in its cycles.
- **The RS-232 ports**, the Model 4's sound beyond the speaker bit, its hi-res graphics board and hard disks, and the
  Model II's hard disks and serial devices.
- **The Model 16's 68000.**
- **Comparing TRSDOS 1.3's banner with MAME**, whose Model III has two drives where this one has four
  ([Comparing with MAME](#comparing-with-mame)).
