# The TRS-80 Color Computer

Retrocore's Color Computer is [`CocoMachine`](../src/Retrocore.Machines.Coco/CocoMachine.cs): a cycle-exact
6809E with the CoCo 1, 2 or 3's memory map, video, keyboard, joysticks, cassette, sound and cartridge port, and
optionally the disk controller cartridge. The three Color Computers and their clones are variants of one machine, chosen by
[`CocoConfiguration`](../src/Retrocore.Machines.Coco/CocoConfiguration.cs)'s `Model`. This guide covers what it
emulates, its ROMs, and how to debug on it. The machine class runs the
[Dragon](Dragon.md) too, and [the clones](#the-clones) are Brazilian and Mexican.

## The machine

### The CoCo 1 and 2

| Area | Addresses | Emulated |
| --- | --- | --- |
| RAM | `$0000-$7FFF` | 4, 16, 32 or 64 KB through the SAM; 64 KB machines page the upper 32 KB in with P1, or map it all with map type 1. |
| Extended Color BASIC | `$8000-$9FFF` | 1.0 or 1.1, or nothing. |
| Color BASIC | `$A000-$BFFF` | 1.0 to 1.3. |
| Cartridge | `$C000-$FEFF` | A ROM pack of up to 16 KB, Disk Extended Color BASIC, or the RS-232 Pak's 4 KB terminal ROM, repeating: the pak in the port, or in a Multi-Pak the one CTS selects. |
| PIA 0 | `$FF00-$FF1F` | Keyboard rows and columns, the joystick comparator, HS and FS, and IRQ. |
| PIA 1 | `$FF20-$FF3F` | The 6-bit DAC, cassette in and motor, single-bit sound, RAM size strap, VDG mode, the cartridge's CART line, and FIRQ. |
| Disk controller | `$FF40-$FF5F` | The drive control register and the WD1793, through the port's SCS. |
| RS-232 Pak | `$FF68-$FF6B` | The 6551 ACIA, when `rs232Pak` fits it. |
| Multi-Pak | `$FF7F`, `$FF9F` | Its slot-select register, when a Multi-Pak is in the port (`$FF9F` on a CoCo 1 or 2 only). |
| SAM | `$FFC0-$FFDF` | Video mode and offset, page, rate (0.89 or 1.79 MHz), memory size and map type. |
| Vectors | `$FFE0-$FFFF` | Color BASIC's last 32 bytes. |

**CPU.** The 6809E runs at 0.894886 MHz, a sixteenth of the 14.31818 MHz crystal, or twice that in the SAM's
fast rates. It passes the pinned MC6809 functional, cycle-count and interrupt programs, and has the undocumented
opcodes, postbytes and transfers the [6809 references](M6809.md#the-6809) describe. The `cpu` option puts a
Hitachi 6309E in its place, as many owners did: BASIC runs on it cycle for cycle as on the 6809, and programs can use
its added registers, instructions and faster native mode ([the 6309](M6809.md#the-hitachi-6309)).

Desktop and debugger pacing use accumulated eight-crystal-period machine ticks, not CPU cycles. Slow cycles
take two ticks, fast cycles one, and address-dependent execution counts each access at its own rate. RESET
keeps this elapsed clock. Debugger stepping, cycle budgets, traces and cycle counts remain CPU cycles.

**Video.** The MC6847 VDG, or the MC6847T1 with true lowercase (the CoCo 2B's chip, `LowercaseVdg`), draws text,
semigraphics 4 and 6, and the eight graphics modes, line by line as the beam reaches them. Two-color 256-dot
graphics show composite artifact colors, blue-red by default. The frame is 320x240, the 256x192 picture in its
border.

**Composite.** **Screen**'s **Color**, the default, looks artifact colors up a pair of dots at a time. **Color
composite** (`"screen": "composite"`) decodes the signal instead, taking only patterns that go on for three cycles of
the color subcarrier for color, so letters drawn in PMODE 4 are sharp and buff. **Color TV** (`"screen": "tv"`) takes
all fine detail for color, as a television of the time did, so text has colored fringes. Both follow the `artifacts`
order, and on a CoCo 3 its burst phase and monochrome bits. **Color composite**'s red and blue are **Color**'s;
**Color TV**'s are the signal's, whose red is darker, as lit and dark dots alternate evenly either way round and so
are equally bright. An RGB monitor, a PAL or PAL-M machine and `artifacts` `none` have neither. The dots' width is the
MC6847 data sheet's: a dot for each half of the VDG's clock, which is the subcarrier's; how soft **Color TV** is
follows from NTSC's bandwidths and hasn't been checked against a real set.

**Sound.** The DAC, the cassette and the single-bit output, through the analog multiplexer as PIA 0's CA2 and
CB2 select, while PIA 1's CB2 enables sound.

**Cassette.** `.cas` tapes play and record at 1500 baud. A recording is cut into blocks at each leader so that it reads
back as the tape it would have made. It is a changed tape, saved to its CAS file and kept in the recovery journal as the
Model I's is ([Trs80ModelI.md](Trs80ModelI.md)); the recorder adds each byte as it completes. A `.cas` plays half a
second of silence before each leader, after the trailer that ends the block before it, where CSAVE stops the motor.
Many `.cas` files have had their leaders cut to a few bytes or none, which Color BASIC cannot read in real time: it stops the
motor after the name block, and the data would pass before it listens again. So where Color BASIC writes a leader of 128
`$55` bytes, before a name block, after one, and before each block of a file with gaps, and the file has fewer, the
recorder plays the rest too, with the trailer before it where that is gone. The file and the tape's position do not change.

`.wav` recordings play as sound, on every model. A WAV file is read whatever its name: PCM of 8, 16, 24 or 32 bits or
32-bit float, mono or stereo (the channel with the most signal plays), at any rate
([`WaveFile`](../src/Retrocore.Media/WaveFile.cs)). Its samples reach PA0 through the cassette input's circuit
([`WaveTape.Levels`](../src/Retrocore.Media/WaveTape.cs)): the coupling capacitor, a high-pass filter at
about 40 Hz that takes away a DC offset, then the comparator, with hysteresis of an eighth of the recent peak (at least
about 1% of full scale) against noise. Color BASIC times the cycles itself, as on a real recorder, so it reads through
noise, an offset, an upside-down signal, a quiet one and speed wander; the ROM's own limits allow about 10% fast or
slow, past which the first bit of a byte, timed after the ROM's work between bytes, misreads. The recording moves only
while PIA 1's CA2 closes the motor relay, and stays where CLOAD stopped it. `fastCassette` runs the machine as fast as
it can while the recording plays, as with a `.cas`: the ROM reads the sound at its own speed in emulated time, so a
recording loads fast without decoding its blocks.

Playing never changes a recording. A tape saves as `.cas` or as `.wav`, and a recording saves as the WAV file it is or
as `.cas` ([`CocoTapeCodec`](../src/Retrocore.Machines.Coco/CocoTapeCodec.cs)). A `.cas` written as `.wav` is the square
wave PA0 reads, at 44.1 kHz, with silence where the motor stops and an edge that ends the last cycle, which loads on a
real CoCo or another emulator. A recording written as `.cas` is the blocks the recorder reads from it through the same
comparator, so that save lists a loss (the sound, and anything between the blocks), which Save As asks to accept, and
leaves the recording changed against the `.cas`, which the recovery journal keeps. Recording into a `.wav` path records
the tape as a `.cas` does and writes it as that sound; recording the DAC's raw samples was not added, since the recorder
already reads back everything Color BASIC writes, and the sound written from those bytes loads the same.

**Cartridges.** A ROM pack starts itself through CART, as games do, unless `autostart` is false. Start Machine
offers `.ccc` and `.rom` images on every CoCo model. ROM packs are launch inputs here; no save-back is implied.
The disk controller and RS-232 Pak are hardware paks, not ROM-only cartridges.

**Serial ports.** See [Serial ports](#serial-ports) below.

### The CoCo 3

The GIME replaces the SAM and VDG. Its MMU maps 128 or 512 KB in 8 KB blocks, with two task registers, and the 32 KB ROM
holds Color BASIC, Extended Color BASIC 2.0 and the CoCo 3's additions. The GIME's registers at `$FF90-$FFBF` set the
MMU, ROM map, constant RAM page, palette, timer and its IRQ and FIRQ sources (timer, borders, keyboard and cartridge).
Its field is 263 lines, one more than the VDG's, before field sync, which falls in line 245 and rises in line 249, each
at the vertical border interrupt's point. Its video draws the CoCo 1 and 2's modes in compatible mode, and 32, 40 and
80-column text with attributes and 16-color graphics up to 640 dots in its own, on a composite monitor or the CM-8 RGB
monitor (`RgbMonitor`).

**The GIME's interrupts and timer** follow MAME's `gime.cpp` and `coco3.cpp`. Each source pends in `$FF92` (IRQ),
`$FF93` (FIRQ) or both as they enable it, whatever INIT0 says; INIT0's IEN and FEN only let the pending ones reach the
CPU, beside PIA 0's IRQ and PIA 1's FIRQ. Reading `$FF92` or `$FF93` returns its pending sources and clears them, and
writing one clears those it no longer enables. The horizontal border interrupt fires as each line starts, when HS rises;
the vertical border 21 units (about 12 µs) into the first line of the bottom border, or 13 in the 40 and 80-column
widths; the keyboard as PIA 0's seven rows, seen as one line, first go low (a key in a column port B strobes, or a
joystick button), as the GIME's pins see them, where MAME fires as the first key goes down and as the last comes up,
whatever is strobed; the cartridge on each rising CART edge a ROM pack gives, and as the RS-232 Pak pulls CART
low; and the serial bit as the serial I/O port's input falls, at each start bit ([Serial ports](#serial-ports)). The
timer loads its 12-bit value when `$FF94` is written or INIT1's input select changes, and counts from the next
cycle: lines (63.7 µs) or 279 ns ticks, two each fast cycle. It underflows after the value plus two counts on the
1986 GIME and plus one on the 1987 GIME
(`GimeRevision`, the `gime` option; MAME has only the 1986 GIME, its 1987 count in a branch it never takes), interrupts,
toggles the blink and reloads; zero stops it, and then changing its enable in `$FF92` or `$FF93` raises it. The slow
input counts the lines as they start, so a load's first count comes at the next line's start wherever in its line the
load fell, unless the load's own cycle reaches it, and then at the line after. Tandy's
[service manual](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Color%20Computer%203%20Service%20Manual%20(Tandy).pdf)
(SHA-256 `5c4c82d1b825daacf861be097d93d0a0eff78fbdf394234d4adb06df0cfd3c29`) says "The input clock is either
14 MHz or horizontal sync, as selected by TINS" (page 12). MAME's slow timer instead runs in line lengths from the
write; neither its comments nor its history cite a measurement for that. Which edge of horizontal sync counts, and
whether a load near it gains or loses a count, are unmeasured.

The GIME's video follows MAME's `gime.cpp`. Its wide modes (40 and 80 columns, 20, 40, 80 and 160 bytes a row) are
640 dots across and the others 512, centered like the compatible modes; two colors at 128 or 160 bytes a row show as
four. The lines-per-field bits start the body after 25, 23 or 8 lines of border and end it after 192, 200 or 225;
their fourth setting ends neither, so a field begun in it is all border and a body it is set in runs on to the
vertical retrace at line 244. `$FF9C` starts the GIME's own modes' first row at its line; `$FF9F`'s offset wraps
within each row's 256 bytes. A blinking character's blank half hides its underline. The compatible mode's border is
green or white in graphics, as the color set selects. On composite, `$FF98`'s burst phase bit shifts every hue and
its monochrome bit shows grays. Two-color graphics whose dots are half a color cycle, the compatible mode's 256 dots
and the GIME's 256 and 320, show artifact colors on composite, each pair of dots colored from itself and its
neighbors between the mode's dark and lit palette entries by MAME's MC6847 artifacter. MAME artifacts only the
compatible mode, and on RGB too; the GIME's modes, the burst phase swap, the monochrome cutoff and composite alone
are Retrocore's. `artifacts` sets their order; `$FF98`'s burst phase bit, which the ROM sets as the alternate color
set when F1 is held at reset, swaps it, and the monochrome bit turns them off. Four colors at 256 and 320 dots show
their dots. When the SAM's and the VDG's modes disagree, the SAM sets the row's bytes and the VDG how they are drawn,
as the GIME does.

The GIME's 512 and 640-dot graphics in two and four colors, whose dots are a quarter of a color cycle (14.318 MHz,
four times the burst), show artifact colors on composite too, as the Apple II's double hi-res does: each dot shows
the decode of four, from the dot before it to the two after, each adding its palette color weighted channel by
channel by the phase it falls on. That a real CoCo 3 shows colors here rests on its circuit: the
[service manual](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Color%20Computer%203%20Service%20Manual%20(Tandy).pdf)
(Tandy, from the Color Computer Archive; SHA-256 `5c4c82d1b825daacf861be097d93d0a0eff78fbdf394234d4adb06df0cfd3c29`)
has the GIME make the composite signal itself (section 1.2), and its NTSC schematic (page 103) drives the jack
through a 10 Ω resistor (R68) and an emitter follower (Q3, a 2SC945) with only 39 pF (C37) to ground, no luma trap
or chroma filter, so a pattern repeating every four dots reaches the monitor at the burst's frequency. Programs rely
on it: John Kowalski's
[Coco 3 Composite Artifact Color Slideshow](https://colorcomputerarchive.com/repo/Disks/Demos/Coco%203%20Composite%20Artifact%20Color%20Slideshow%20%28John%20Kowalski%29%20%28Coco%203%29.zip)
(SHA-256 `6597e159172c7f2a70315667dadb5e1eef2652c1b8cc42960dd9b6b3b3484bd6`) shows its pictures in the 640-dot
four-color mode in four grays (its `LOADER.BAS` sets `$FF99` to `$3D` and the palette to 0, 16, 32 and 63), which
`Coco3VideoTests` sets up the same way.

Neither MAME nor a capture of a real CoCo 3 gives the colors, so they are Retrocore's NTSC decode, not a
measurement: each dot adds a share of its luma and a chroma vector a quarter turn behind the dot before's, anchored
so that two lit dots then two dark, starting a multiple of four dots into the 640, the same signal as a 256-dot lit
then dark, take the 256-dot blue, and two dark then two lit the red; as those two differ in luma, in that order the
dots in the second half of a cycle carry more of it (0.296 in YUV's Y) than those in the first (0.204). The four
weights are `Coco3Video`'s `QuarterArtifactFactors`, the one table to change should a capture show other colors.
Grays carry no chroma of their own, so decode as the signal they make; colored entries, whose own chroma the decode
does not separate, mix channel by channel as the 256-dot artifacter mixes its dark and lit colors, and a solid run
of any entry keeps its color. The 512 dots are as wide as the 640 and start 64 dots, a whole number of cycles, into
them, so take the same colors. The burst phase bit and the artifacts option swap the order, and the monochrome bit
turns them off, as at 256 dots.

Scanned video captures each line's border and palette as the beam starts it, and its picture as the picture starts: 46
VDG clocks (23 time units) after HS rises in the GIME's narrow modes, 30 in its wide ones and 33 in the compatible
mode. So the GIME's graphics bit, lines per row, resolution and horizontal offset, the VDG's other mode bits, the
SAM's mode and the bytes the line shows change the line when a write's cycle ends by then, and the next line when
later. MAME's `gime.cpp` takes `$FF98`'s graphics bit, `$FF99`'s resolution and `$FF9F` there too, as it records the
line before any later change to them; in the GIME's modes it takes the lines per row as its first recording of the
line's picture finds them, and in the compatible mode the lines per row, the VDG's other mode bits and the SAM's mode
as each recording finds them, each at the line's end unless a write recorded the line sooner. Taking those at the
picture's start is a simplification, as is the compatible mode's border taking the VDG's mode the picture does.
`$FF98`'s burst phase and monochrome bits are taken as the line starts, with its color burst, where MAME applies them
to the whole frame. The video base (`$FF9D-$FF9E`) is latched as each field starts, as MAME's `new_frame` latches it.
A write within a line that changes a palette entry, the border (`$FF9A`) in the GIME's modes, or the color set (CSS)
in the compatible mode shows from the dot the beam has reached as the write's cycle ends, so mid-line palette splits
show where they happen, as in MAME, which places the border and color set at the dot too, but a palette change at the
start of the byte being fetched; a line keeps up to 32. The frame shows the beam's lines from four before the field's
first to the retrace at line 244.
Unscanned rendering builds a field from the current registers, memory and palette. Captured lines are replaced as
the next field scans them.

### The cartridge port and the Multi-Pak

The cartridge port ([`CocoBus.CartridgePort`](../src/Retrocore.Machines.Coco/CocoBus.cs)) holds one pak
([`CocoPak`](../src/Retrocore.Machines.Coco/CocoPak.cs)): a ROM pack, the disk controller, the RS-232 Pak, or a
Multi-Pak with up to four of them. The port gives a pak the whole bus, CTS for its ROM at `$C000-$FEFF`, SCS for
`$FF40-$FF5F`, and RESET; a pak drives CART (PIA 1's CB1, and on a CoCo 3 the GIME's cartridge interrupt on each rise of
a ROM pack's Q, or as the RS-232 Pak's CART falls), and the disk controller NMI and HALT. A pak that decodes its own
addresses, as the RS-232 Pak does `$FF68-$FF6B`, needs no SCS. The CoCo 1 and 2 pass the port `$FF40-$FF9F`, and the
CoCo 3, whose GIME has `$FF90-$FFBF`, `$FF40-$FF8F`, as MAME's `coco3.cpp` maps it. CART that nothing drives, as with
the disk controller or a pack that does not start itself, stays where it was.

**The Multi-Pak Interface** (26-3024, [`CocoMultiPak`](../src/Retrocore.Machines.Coco/CocoMultiPak.cs)) has four
slots, numbered 1 to 4 from the front as its owner's manual numbers them. As its service manual's theory of operation
has it, every line of the port goes to all four slots but SCS, CTS and CART: a 74LS139 sends SCS to the slot named by
bits 0-1 of the slot-select register and CTS to the slot named by bits 4-5, and a 74LS153 passes CART from that CTS
slot alone. NMI and HALT come from every slot, and so does a pak that decodes its own addresses, since the data buffer
passes `$FF40-$FF9F` from all of them: the RS-232 Pak answers `$FF68` from any slot.

| Behaviour | Source |
| --- | --- |
| SCS, CTS and CART switched; every other line to all slots; CART from the CTS slot alone. | Service manual, *Slot selection*; MAME's `coco_multi.cpp`. |
| Bits 0-1 select SCS's slot and bits 4-5 CTS's and CART's; bits 2, 3, 6 and 7 do nothing. | Service manual, *Slot selection*; MAME. |
| The switch (S2) selects at power-on and RESET; `$FF7F` then reads 204, 221, 238 or 255 for slots 1-4. | Service manual, *Preliminary/final logic checkout*, which numbers the slots 0-3; MAME. |
| The first write latches all eight bits and disables the switch until RESET; the latch reads back all eight. | Service manual, *Slot selection* and the checkout's POKE/PEEK of 0, 255, 85 and 170. MAME reads back bits 2, 3, 6 and 7 set. |
| A switch moved before software writes the register selects at once. | MAME; the owner's manual, which says to press RESET when the selection does not change at once. |
| `POKE 65407` 0, 17, 34 and 51 select slots 1 to 4 for both. | Owner's manual, *Selecting a Program Pak slot via software*; service manual. |
| The register answers `$FF9F` as well as `$FF7F` on a CoCo 1 or 2. | Service manual (the PAL's LOADREG and ENREAD, and the checkout's PEEK of 65439). MAME decodes `$FF7F` alone and notes Tandy's upgrade for the CoCo 3, whose GIME is at `$FF9F`. |
| NMI and HALT from every slot. | MAME (they always propagate); the service manual switches only SCS, CTS and CART. |
| Any pak in any slot, and the disk controller suggested for slot 4. | Service manual, *Introduction* (any module in any slot); owner's manual, *Using the Multi-Pak Interface*. MAME offers the disk controller in slot 4 alone. |

On a CoCo 3 the bus passes the port `$FF40-$FF8F` only, so `$FF9F` is the GIME's, as a Multi-Pak with the PAL Tandy
fitted for the CoCo 3 has it; a 26-3024 with its original PAL would also latch the GIME's `$FF9F` writes, which is not
emulated (nor in MAME). The Multi-Pak takes one disk controller and one RS-232 Pak, since two paks would both answer
`$FF68` and the machine's drives are one controller's, and up to four ROM packs. Its own power, which ROM packs draw on,
is not emulated.

A ROM pack that starts itself does so through the switch: when the switch has its slot at power-on or RESET, or when
software selects it, as Color BASIC takes CART's edges on FIRQ and starts the pack. The disk controller and the RS-232
Pak do not tie CART to Q to start themselves, so, as the service manual says, a program in their ROMs needs
`EXEC &HC000` when another slot was selected at power-on. Since the switch selects one slot for both SCS and CTS, a
disk controller beside a selected ROM pack has no SCS, and its registers do not answer, until software selects its
slot for SCS: with the pack in slot 3 and the controller in slot 4, `POKE 65407,35` (`$23`) keeps CTS on slot 3 and
gives SCS to slot 4.

A launch fits the slots and sets the switch with `multiPak` ([Debugging](#debugging)), or puts two or more of
`cartridge`, `diskController` and `rs232Pak` in a Multi-Pak itself.

An implicit layout keeps saved ROMs in its other slots. A null `disks` entry requests no disk controller, even when
`diskController` is omitted; an explicit layout needs one only for a non-null path. A ROM filename literally
`diskController` or `rs232Pak` uses the `{ "path": ... }` slot form when copied into an implicit layout, so it is not
read as a hardware pak.

The Drives view lists the direct cartridge slot, or all four Multi-Pak slots, even when empty. ROM packs can be
inserted, replaced or ejected there; a failed candidate leaves the old pack in place. The direct port and the
CTS-selected Multi-Pak slot say **reset to start** after a change, while an unselected slot can change without reset.
The disk controller and RS-232 Pak are launch-only: their slots say so and never offer a ROM replacement. The
cartridge's image is not saved back. A live replacement keeps the outgoing pack's `autostart` choice unless the
request names another; a launch's `autostart` is the default for an empty slot.

The references, downloaded on 2026-12-05 and not committed:

| Reference | SHA-256 |
| --- | --- |
| [Multi-Pak Interface Service Manual (26-3024)](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Multi-Pak%20Interface%20Service%20Manual%20(26-3024)%20(Tandy).pdf) | `31f9892da71040e7b467cc535b618bd4317de18cb8ec2059a1ede8989112c132` |
| [Multi-Pak Interface Owners Manual](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Multi-Pak%20Interface%20Owners%20Manual%20(Tandy).pdf) | `79e6bba3988c24cae732668b88f9226155a4bf33606a4719583cea99d92d65a0` |
| MAME's [`coco_multi.cpp`](https://github.com/mamedev/mame/blob/888b5d7cf32fef8bd39f9ab4e559f327f6746f2d/src/devices/bus/coco/coco_multi.cpp), at `888b5d7` | `a43a93d5009227c7c21cf59315ef8879300ed8fc72c42f13312711ae032ae701` |

### The disk controller

The disk controller cartridge (`CocoDiskController`) holds Disk Extended Color BASIC 1.0 or 1.1 in its ROM, a WD1793 and
four drives. `$FF40` selects the drive, side, motor and density, and lets the WD1793's INTRQ drive NMI and its DRQ
release HALT, which Disk BASIC uses to move each sector's bytes. Disks are JVC images (`.dsk`, `.jvc`): 35 tracks of 18
256-byte sectors, with an optional header for other geometries; the Dragon's `.vdk` images;
[HFE](DiskImages.md#hfe-images) images; or DMK images (`.dmk`, or a `.dsk` whose DMK header gives its length); or [flux
captures](DiskImages.md#flux-captures), which are only read. A headerless image of an OS-9 disk has the two sides its
identification sector gives ([OS-9](#os-9)). A changed disk saves to its image, keeping a JVC's header, or as `.dsk`,
`.vdk`, `.jvc`, `.dmk` or `.hfe` ([Devices.md](Devices.md#the-debug-protocol)). The implementation is shared with the
TRS-80's code, but the CoCo always uses the 179x command model, not the Model I's single-density FD1771.

The [26-3022 service manual](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Color%20Computer%20Disk%20Interface%20Service%20Manual%20(Cat.%2026-3022)%20(Tandy).pdf)
specifies a WD1793 clocked at 1 MHz. Control bit 5 selects FM when clear and MFM when set (the chip's DDEN input
has the opposite polarity); it also gates INTRQ to NMI. It does not select a different chip. The
[FD179x data sheet](https://archive.org/details/Western_Digital_FD179X_Data_Sheets_19xx_Western_Digital)
specifies 6, 12, 20 and 30 ms Type I step rates at 1 MHz in either density, and a five-index-pulse ID search
timeout. Sector bytes arrive every 64 microseconds in FM and 32 in MFM. Write-sector bit 0 selects `$FB` or
the deleted mark `$F8`; read-sector status bit 5 reports a deleted mark.

Later cartridges, including the FD-502, use a WD1773;
[MAME's independently authored CoCo controller](https://github.com/mamedev/mame/blob/master/src/devices/bus/coco/coco_fdc.cpp)
also documents both chips and the density/NMI/HALT wiring. Retrocore uses the shared 179x command model, not a
separate cycle-complete WD1773 implementation, with a sector-level model and approximate head settling and rotation.

READY is tied true, as in MAME's controller: a read or write is taken with no drive selected, no disk or the motor
stopped, and waits for a disk to turn; then it finds the sector or gives up after five index pulses. A force interrupt
ends it at any time. Disk BASIC times it out itself, so an empty drive is an I/O error. OS-9 Level One's driver depends
on READY: it writes the command, then selects the drive. With an empty drive it hangs, on MAME too: it gives up on the
data without ending the command, then waits for the controller to finish it. The write protect input is read as the
command arrives, so a drive selected later with a protected disk takes the write's bytes and does not write them.
[`CocoDiskTests`](../tests/Retrocore.Tests/CocoDiskTests.cs) checks this, the density-dependent transfers,
record marks, step-rate command boundaries and fifth-index timeout without external ROMs.

### OS-9

Microware's OS-9 runs from its own disks, which Retrocore does not supply: Level One on a CoCo 1, 2 or 3 with 64 KB,
and Level Two on a CoCo 3. Put the system disk in drive 0 and type `DOS`, which Disk BASIC 1.1 has and 1.0 does not;
it loads the boot from track 34. Either processor runs them. OS-9 reads the keyboard on its clock's interrupt, which
disk transfers mask, so keys typed during one are lost; wait for the prompt.

OS-9 disks may have 40 or 80 tracks and two sides, and their images usually have no header. Some archives name them
`.os9`; rename one to `.dsk` for a drive's file picker to offer it. The disk's first sector, the identification sector
the *OS-9 Technical Reference* describes, gives the disk's sectors (`DD.TOT`), sides (bit 0 of `DD.FMT`) and sectors per
track (`DD.SPT`). A headerless image is read with two sides when they are two sides of 18 sectors and the whole file, and
saves back without a header. The [media commands and window](DiskImages.md) make OS-9 disks and change their files.

[`CocoOs9Tests`](../tests/Retrocore.Tests/CocoOs9Tests.cs) boots Level One 2.00.00, Level Two 2.00.01 and
Multi-Vue's disk, and lists, writes, formats and opens a window; it needs the disks. The screens of Level One's
commands and of a Level Two window were the same on MAME 0.289 (2026-12-22, by eye).

### Serial ports

**The serial I/O port** (the four-pin DIN, [`CocoSerialPort`](../src/Retrocore.Machines.Coco/CocoSerialPort.cs)) is
driven bit by bit, as [MAME's `coco.cpp`](https://github.com/mamedev/mame/blob/master/src/mame/trs/coco.cpp) wires it:
PIA 1's PA1 sends and PB0 receives, at TTL levels where 1 is the idle mark. Color BASIC's `PRINT #-2` and `LLIST` time
each bit in a loop at the rate in `LPTBTD` (`$95-$96`): 600 baud from power on (88, or 87 in Color BASIC 1.0 and 1.1),
1200 with 41 poked into `$96`. What PA1 sends is read as a receiver at the other end would read it, at the launch's
`serialBaud` (600 by default): a fall starts a character, each bit is sampled in its middle, and a character whose stop
bit is a 0 is dropped. Color BASIC 1.0 sends seven data bits, so a receiver of eight sees bit 7 set. The characters go
to the `serial` device's file (Record).

What PB0 reads is the cable's (`serialCable`). `printer`, the default, is a serial printer's busy line, ready
(0) with no printer there: Color BASIC waits for it after each character (1.2 and later before each one too), so on a
real machine with nothing there it waits for ever. The launch's `printer` puts one there, whose busy line it then
is ([Printers.md](Printers.md)). `line` is another computer's or a modem's data, idle at a mark: characters given to the
port's `Receive` (its `ISerialLine`) arrive as start, data and stop bits at `serialBaud`, for a 6809 loop that samples
PB0 to read. On the CoCo 3, each fall of PB0 (a start bit) raises the GIME's serial interrupt (EI2, bit 2 of `$FF92` and
`$FF93`). The carrier detect pin, PIA 1's CA1, is not driven.

**The Deluxe RS-232 Program Pak** (26-2226, [`CocoRs232Pak`](../src/Retrocore.Machines.Coco/CocoRs232Pak.cs)), with
`rs232Pak`, is a 6551 ACIA (the shared [`Acia6551`](../src/Retrocore.Machines.Chips/Acia6551.cs)) with a 1.8432 MHz
crystal at `$FF68-$FF6B`, as [MAME's
`coco_rs232.cpp`](https://github.com/mamedev/mame/blob/master/src/devices/bus/coco/coco_rs232.cpp) has it. It clocks
characters at its programmed baud rate. As the pak's schematic has it, CART is the ACIA's IRQ, active low, with a
pull-up on the pak: CART is high while the pak is fitted and low while the ACIA interrupts. PIA 1's CB1 sees the fall
on the falling edge the terminal ROM sets (`$35`), so its FIRQ comes as the interrupt starts, and on a CoCo 3 the GIME's
cartridge interrupt is raised as CART falls. MAME's `coco_rs232` differs: it drives CART high while the ACIA
interrupts, so there the ROM's FIRQ comes only as the interrupt ends, and the terminal gets characters from its SWI
calls instead; Retrocore's model of that showed it losing characters of a burst at 19200 baud. The pak is fitted from
power on; fitted while BASIC runs, its pull-up's rise sets CB1's flag on the rising edge BASIC sets, so BASIC's FIRQ
goes to `$C000`, as plugging in a cartridge would. Its modem inputs are held active.
RESET resets the ACIA: its command and control registers clear, and a character it was sending or had received unread
is dropped. The pak decodes its own addresses rather than the
cartridge port's SCS (`$FF40-$FF5F`), which is how it works in a [Multi-Pak](#the-cartridge-port-and-the-multi-pak)
beside the disk controller: its ACIA answers from any slot, but its CART reaches PIA 1 only while its slot is the CTS
slot. What it sends goes to the `rs232` device's file.

The pak's 4 KB terminal ROM is the SDK source [`Rs232Pak.asm`](../src/Retrocore.Machines.Coco/Roms/Rs232Pak.asm),
or its dump when that is with the other dumps (see [ROMs](#roms)). The ROM is selected by the port's CTS alone and
takes twelve address lines, the CPU's higher ones not decoded, so it repeats across `$C000-$FEFF`, as in MAME. It
does not start itself: CART is the ACIA's interrupt, not Q, and the ACIA comes out of reset with its interrupts off,
so nothing pulls CART low and BASIC comes up. (Once a program turns the ACIA's interrupts on under BASIC, which sets
CB1 for the rising edge, CART's rise as an interrupt ends sends BASIC's FIRQ handler through `CARTST` to `$C000`, the
ROM's start.) As the [pak's
manual](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Deluxe%20RS-232%20Operation%20Manual%20%28Tandy%29.pdf)
says, `EXEC &HC000` brings up its Protocol Menu, from which BREAK starts the terminal. In a Multi-Pak, its ROM and CART
are the computer's while its slot is the CTS slot.

The terminal is a VIDTEX-style terminal for CompuServe and the like. It takes a work area and a receive buffer of at
least 512 bytes from BASIC's string space, keeps eight text pages of 512 bytes from `$0400` to review
(the down arrow is its control key, with `;` the review), takes a host's escape codes and its DLE B packets, which
can ask for, send or show a page, and prints what it receives through the serial I/O port. Its BASIC transfers go
through BASIC's console hooks and a reset, so BASIC starts warm and types LLIST, or takes what arrives as typing.

Both ports take characters from the host: `retro/device`'s `send`, with text or a file
([Devices.md](Devices.md#the-debug-protocol)), queues them at the far end of the port's line. In the extension, a port's
**Open Serial Terminal** (its row in the Drives view, or the Command Palette) opens a VS Code terminal on it: what is
typed or pasted goes in, Enter as CR, and what the port sends shows; **Send File...** sends a file. From the Command
Palette it opens the one port that takes typing, such as the RS-232 Pak's when the serial I/O port is on a printer's
cable, or asks, listing the ports that take typing first, the pak first among them. The serial I/O port takes them only
on a line's cable (`serialCable` `line`); on a printer's, which carries nothing to PB0, a send is refused. It sends them
to PB0 one after another at `serialBaud`, as a line without flow control would, so a program that does not keep up loses
them, as on the real machine. The pak's far end ([`SerialSender`](../src/Retrocore.Machines.Chips/SerialSender.cs),
shared with the Altair's terminal) gives the 6551 each character a character time after the last, at the rate and format
the ACIA is programmed for, and only once its receive register is empty, as a line with flow control would: what the
host sends waits until a program turns the receiver on, and the terminal never overruns, even at 19200 baud. A reset
leaves what waits at either far end, as the button does not reach the other end of a cable. Neither port's carrier
detect needs driving: the pak's DCD and DSR are held active, and nothing in Color BASIC or the pak's ROM reads PIA 1's
CA1.

### The clones

Four makers in Brazil and the makers of Mexico's Micro-SEP school computers built Color Computers of their own. Each is a
`model` here, with its board's differences in [`CocoBoard`](../src/Retrocore.Machines.Coco/CocoBoard.cs). The years are
MAME's:

| Model | Machine | RAM | BASIC | Disk BASIC, by default |
| --- | --- | --- | --- | --- |
| `cp400` | Prológica CP 400, 1983 | 64 KB, or 16 | Color 1.1 and Extended 1.1, `PROLOGICA 1984` | The CP 450's, from 1.1, with a word more: `SO08` starts a system disk on a Z80 board, which Retrocore doesn't have |
| `mx1600` | Dynacom MX-1600, 1984 | 64 KB | Color 1.2 and Extended 1.1 | Tandy's 1.1 |
| `color64` | LZ Color 64, 1983 | 64 KB | Color 1.1 and Extended 1.0 | Tandy's 1.1 |
| `cd6809` | Codimex CD-6809, 1983 | 64 KB, or 16 | Color 1.1 and Extended 1.0, the 1984 set | A. J. Flexser's ADOS with Codimex's messages, which has `DOS` and nine more: `AUTO`, `RAM`, `ROM`, `CAT`, `SCAN`, `DISABLE`, `MON`, `PRT` and `PEEP` |
| `microsep1600` | Micro-SEP 1600, 1987 | 64 KB | Color 1.2 and Extended 1.1, with Spanish words | Tandy's 1.1 |
| `microsep3` | Micro-SEP Model 3, 1987, a CoCo 3 | 128 KB, or 512 | The CoCo 3's ROM with Spanish messages | Tandy's 1.1 |

The lines, map and keyboard are the Color Computer's: Prológica's technical manual and drawing of the CP 400, and
Codimex's drawings of the CD-6809, show them. No drawing was found of the others. A clone's ROMs have Tandy's code at
Tandy's addresses, apart from their messages and a few patches. Their BASIC debugs against their own build of the SDK's sources.

**PAL-M.** Brazil's television has NTSC's lines and field rate and nearly its subcarrier, and codes color as PAL does. The timing is the CoCo's.
What two-color graphics show on a PAL-M set is not known, so `artifacts` is `none` by default on the Brazilian machines;
`blue-red` or `red-blue` gives them NTSC's. The Color 64's manual does not name its standard, which is taken to be PAL-M.

**The CD-6809's Disk BASIC** is ADOS as A. J. Flexser made it in 1984, from Disk BASIC 1.0, with Codimex's messages. Its
disks have 40 tracks, so 78 granules, `VERIFY` starts on, every drive steps at the slowest rate and the printer runs at 9600
baud. Random files still stop at 612 sectors, a 35-track disk's. In direct mode a slash edits the last line again, the down
arrow held with a letter types a command, which `Ados.asm` lists as they are not the ones in SpectroSystems' manual, and a
file's name may be in small letters.

**The Micro-SEP 1600's Spanish BASIC** is a third ROM, at `$F000-$FEFF`, whose place a cartridge's ROM does not get. Extended
BASIC's start-up jumps to it, and it puts Spanish words in place of BASIC's for the same tokens (`DESDE` for `FOR`, `IMPRIM`
for `PRINT`, `CORRER` for `RUN`), adds `MIENTRAS`, `REPETIR`, `MFIN`, `HASTA`, `HACER`, `REL`, `CJUNTAR`, `EVAL` and
`BOTON`, and gives messages in Spanish. The debugger lists, writes and evaluates a program in those words, except `EVAL`
and `BOTON`, and names errors by Color BASIC's letters, as `?SN ERROR`. A jump to a named
label is not resolved in a program in them, which uses line numbers. With Tandy's disk controller fitted, Disk BASIC's
start-up puts the English words back, on MAME too, and the debugger follows; `EXEC &HF000` brings the Spanish ones
back, which the debugger does not follow. At the keyboard the down arrow starts moving the cursor with `I`, `J`, `K` and `M`, with `N` and `U` scrolling back and
forward through sixteen lines that have left the screen, until the down arrow again, and the right arrow copies the
character under it. On a graphics page, printing `CHR$(27)` draws the text after it there up to the line's end. The editor's Color BASIC does not know the Spanish words.

They run on MAME's `cp400`, `mx1600`, `lzcolor64`, `cd6809`, `ms1600` and `msm3` sets, with `cp450_fdc` and `cd6809_fdc` for
the disk controllers, from `romDirectory`, `RETROCORE_COCO_CLONE_ROMS` or the cache's `coco-clone-roms/extract`, each set in
the folder itself or one of its name. Without them the SDK's sources build their BASIC, by the launch's
`roms` as for the Color Computers, and the CP 450's and Codimex's Disk BASIC. `diskBasic` picks Tandy's for either. The SDK's projects build machine-language programs for them, `bare`.

## ROMs

Every ROM the three Color Computers run is an SDK source, maintained by hand and byte-identical to the ROM. So are the
clones': they are
[conditions](../src/Retrocore.Machines.Coco/Roms/CloneEquates.asm) in the same sources, and
[`SpanishBasic.asm`](../src/Retrocore.Machines.Coco/Roms/SpanishBasic.asm) for the Micro-SEP 1600's third ROM and
[`Cp450.asm`](../src/Retrocore.Machines.Coco/Roms/Cp450.asm) and [`Ados.asm`](../src/Retrocore.Machines.Coco/Roms/Ados.asm)
for what the CP 450's and the CD-6809's Disk BASIC add. The
versions are Color BASIC 1.0 to 1.3,
Extended Color BASIC 1.0 and 1.1, Disk Extended Color BASIC 1.0 and 1.1, the CoCo 3's 32 KB ROM, and the RS-232 Pak's
4 KB terminal ROM, [`ColorBasic.asm`](../src/Retrocore.Machines.Coco/Roms/ColorBasic.asm),
[`ExtendedBasic.asm`](../src/Retrocore.Machines.Coco/Roms/ExtendedBasic.asm),
[`DiskBasic.asm`](../src/Retrocore.Machines.Coco/Roms/DiskBasic.asm),
[`Coco3.asm`](../src/Retrocore.Machines.Coco/Roms/Coco3.asm) and
[`Rs232Pak.asm`](../src/Retrocore.Machines.Coco/Roms/Rs232Pak.asm). The pak's source is in the maintained style
([conversion log](conversions/Rs232Pak.md)); the BASICs' are not yet.
They share the RAM, hardware, token and error names in
`ColorBasicEquates.asm`, `ExtendedBasicEquates.asm`, `DiskBasicEquates.asm` and `Coco3Equates.asm`, and each names
the routines it calls in the others through `ColorBasicEntries.asm`, `ExtendedBasicEntries.asm` and
`Coco3Entries.asm`. The BASICs' labels follow Spectral Associates' *Unravelled* books (Color, Extended, Disk and Super
Extended BASIC), which [computerarcheology.com](https://www.computerarcheology.com/CoCo) has as PDFs.

The CoCo 3's ROM is Extended Color BASIC 1.1 and Color BASIC 1.2 with the CoCo 3's patches, which the two sources
apply when `COCO3` is set, with `Coco3.asm` on top: the start-up and Super Extended Color BASIC at `$C000-$FDFF`. The
patches in place give Extended BASIC 2.0's sign-on, send RESET to the start-up, replace the CoCo 2's RAM test and
memory size setting, which the GIME's MMU makes unneeded, drop the quick keyboard check, and point the interrupt
vectors at the GIME's constant page. The
start-up copies the ROM into RAM and patches the copy further, from the table in `Coco3.asm`, so that crunching,
listing, the command loop, errors, BREAK and the screen's output reach Super Extended BASIC; BASIC then runs in
RAM. The debugger follows: on a CoCo 3 the three sources apply wherever their bytes are, and the patched places show
the patches' source.

Debugging steps into these sources wherever the BASICs run, and into `Rs232Pak.asm` while the pak's ROM has the
slot—whether the three Color Computers' ROMs (disk controller and pak included) are built from the SDK sources or loaded from
matching dumps under MAME's names. The launch's `roms` option chooses, by [the machines' common
rule](Development.md#roms-dumps-or-the-sdks-build): `sdk` builds them; otherwise `romDirectory`, else
`RETROCORE_COCO_ROMS`, names a folder that must hold the dumps, in the folder itself or its `coco`, `coco2b`, `coco3`,
`coco_fdc` and `coco_rs232` folders; without either, the cache's `coco-roms/extract` (under `RETROCORE_CACHE` or
`~/Retrocore`) is used when the model's dumps load from it, and otherwise `auto` (the default) builds them and `dumps`
refuses the launch. A blank `romDirectory`, as `${env:RETROCORE_COCO_ROMS}` gives when the variable is not set, names no
dumps. The disk controller's Disk BASIC and the pak's terminal ROM are cartridges: each is its dump when it is in the
folder the dumps are looked for in, whatever `roms` says, and otherwise built from its source. A cartridge's dump that
is the wrong size or cannot be read refuses the launch from a folder `romDirectory` or `RETROCORE_COCO_ROMS` names, and
is passed over for the build in the cache's folder.

| Model | Files |
| --- | --- |
| CoCo 1 and 2 | `bas10.rom` to `bas13.rom`, `extbas10.rom` and `extbas11.rom` |
| CoCo 3 | `coco3.rom` |
| Disk controller | `disk10.rom` and `disk11.rom` |
| RS-232 Pak, with `rs232Pak` | `deluxe_rs-232_program_pak_1983_26-2226_tandy.rom`; without it the pak's ROM is built from `Rs232Pak.asm` |

### ROMs with symbols and no source

Each version of the Color Computers' and the clones' ROMs, and of the RS-232 Pak's, has a symbol file in
[`Symbols`](../src/Retrocore.Machines.Coco/Roms/Symbols), which the debugger and the editor use when the source isn't there.
[The Apple II's guide](Apple2.md#roms-with-symbols-and-no-source) says how they work and where a source of your own goes:
here it is `ColorBasic.asm`, `ExtendedBasic.asm`, `DiskBasic.asm`, `Coco3.asm`, `SpanishBasic.asm` or `Rs232Pak.asm`,
with the files it includes, in `Sdk\Roms\Coco` in Retrocore's data folder. The ROMs then come from dumps in `romDirectory`.

ROMs with the same names at the same addresses share a file, as Color BASIC 1.2 and 1.3 do, or the CP 400's, the Color
64's and the CD-6809's with 1.1. The CoCo 3's ROM has a file for each of its three parts. Its patches are listed at the addresses in RAM that they
go to, as the BASICs run there.

`Retrocore.Debug --symbols coco <folder>` makes the files again after a change to a source, the
[Dragons'](Dragon.md#roms-with-symbols-and-no-source) too.

## Debugging

The three models and the clones are in the Run and Debug dropdown, and **Retrocore: Start Machine…** starts them with a program,
a tape or a disk. Launch configurations take `"machine": "coco"` and a `model`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Color Computer: 6809 sample",
    "machine": "coco",
    "model": "coco2",
    "source": "${workspaceFolder}/sample/coco/hello.asm",
    "stopOnEntry": true
}
```

BASIC runs for `bootSeconds` (two seconds by default) before the program loads at `$3000`, so the screen and
Color BASIC's RAM hooks are in place for [the sample](../sample/coco/hello.asm)'s `JSR [CHROUT]`.

The options are:

- `model`: `coco1`, `coco2` (the default) or `coco3`, or [a clone's](#the-clones), `cp400`, `mx1600`, `color64`, `cd6809`,
  `microsep1600` or `microsep3`, which leaves out `colorBasic` and `extendedBasic`;
- `ramKilobytes`: 4, 16, 32 or 64 on a CoCo 1 or 2 (16 on a CoCo 1 and 64 on a CoCo 2 by default), 128 (the
  default) or 512 on a CoCo 3;
- `colorBasic` (`1.0` to `1.3`, `1.2` by default) and `extendedBasic` (`1.0`, `1.1`, the default, or `none`) on a CoCo
  1 or 2; without dumps, both are built from the sources;
- `sdkRoms`: the folder of the ROM sources, such as the repository's, so breakpoints set there bind;
- `lowercase`: the MC6847T1 VDG on a CoCo 1 or 2;
- `artifacts`: `blue-red` (the default but on a Brazilian clone), `red-blue` or `none`; on a CoCo 3, on the composite monitor, with
  `$FF98`'s burst phase bit clear;
- `monitor`: `composite` (the default) or `rgb` on a CoCo 3;
- `screen`: `color` (the default), `white`, `green` or `amber`, and `composite` or `tv` on an NTSC machine whose
  composite monitor shows artifact colors;
- `gime`: `1986` (the default, MAME's) or `1987` on a CoCo 3, whose timers differ by one count;
- `cpu`: `6809` (the default) or `6309`; a project target whose `cpu`, its own or its project's, is `6309`
  has the 6309 without this option;
- `cartridge` and `autostart`: a `.ccc` or `.rom` ROM pack image; Start Machine offers both, and `autostart` defaults
  to true. It is fitted at launch; live hot-swap is not implemented here;
- `diskController` (on by default when a non-null disk path is given), `diskBasic` (`1.0` or `1.1`, `1.1` by default; without
  dumps, built from the source) and `disks`, JVC, VDK, DMK or HFE images or flux captures for drives 0-3;
- `multiPak`: the [Multi-Pak](#the-cartridge-port-and-the-multi-pak), `{ "slots": [...], "switch": 1-4 }`, in place of
  `cartridge`, `diskController` and `rs232Pak`. Each of `slots`, slot 1 (the front) to 4, is `null` (empty),
  `"diskController"`, `"rs232Pak"`, or a ROM pack: its path, or `{ "path": ..., "autostart": false }` (`autostart` is
  the launch's by default, else true). Missing slots are empty; `switch` is 4 by default. It takes one disk controller,
  which takes `diskBasic` and `disks`, and one RS-232 Pak. The Machine view shows the Multi-Pak's switch and selection,
  as they are while it runs, and each slot, the disk controller's with its drives;
- without `multiPak`, two or more of `cartridge`, `diskController` and `rs232Pak` go in a Multi-Pak: the RS-232 Pak in slot 1, the ROM pack
  in slot 3 and the disk controller in slot 4, with the switch on the ROM pack's slot, or else the disk controller's
  (beside a ROM pack, the controller's registers answer once software gives its slot SCS);
- `cassette`, a `.cas` tape or a `.wav` recording, and `fastCassette` (on by default);
- `controllerType`, on the Color Computers: `joystick` (the default), or `koalaPad` for Radio Shack's TRS-80 Touch Pad, a
  [KoalaPad](KoalaPad.md), as the right joystick, which the pointer over the picture touches;
- `sound`: `speaker` (the default) or `off`;
- `speed`: `1` (the default) runs at real machine speed (0.895 or 1.79 MHz as the guest selects), `2`, `4` or `8` that many times as fast, and `"max"` as fast as
  possible.

The panel's key bar has **Break** (Esc), **Clear** (Home) and **Reset** (Ctrl+F12 or Ctrl+Break), which restarts
the CPU through its reset vector; Color BASIC starts again with the program kept. **Ctrl+R** is SHIFT with `0`, which
changes between capitals and lowercase. **Machine reset** stops at the
first instruction after it. The Drives view shows the cassette and the drives, and inserts, records and
ejects media, as on the Model I; `retro/media` takes the same requests.

**What the debugger knows about the 6809 and 6309.**

- The call stack follows `JSR`, `BSR`, `LBSR`, the three `SWI`s and interrupts on the S stack, checking each
  frame's return address, so a routine that drops its return address ends its frame.
- The Variables view lists A, B, D, X, Y, U, S, DP, CC and PC, and the **Direct page** memory scope.
- On a 6309 it lists E, F, W, Q, V and MD too, and the disassembly has the 6309's instructions. The call stack follows
  native mode's fourteen-byte interrupt frames, and lists the instruction that trapped, undefined or dividing by zero, as
  its handler's caller. The trap's vector, `$FFF0`, always reads the ROM, whose authors had no 6309: no ROM has a handler
  there. After an interrupt a `TFM` goes on from where it was, as an instruction of its own, so a breakpoint on it
  stops again.
- Step over steps over calls, including `JSR` indexed, and step out stops when the stack returns to the caller.
- While the disk controller holds HALT, or the CPU waits in `SYNC` or `CWAI`, it is between instructions;
  breakpoints are checked when it goes on.

Color BASIC programs have the BASIC thread, the program document and `basic` launches on every model, as
AppleSoft and Level II do; the [extension guide](VSCode.md#basic-programs) describes them. Statements
start at `GONE2`, which Color BASIC's loop calls, and so do the loops Extended BASIC and Disk BASIC 1.1 put in its
place, so a statement breakpoint there holds whichever BASICs are fitted. IF jumps there too, to run what follows
THEN, which is part of the IF statement, or ELSE, which starts the statement CRUNCH makes of `:ELSE`; and Extended
BASIC's loop runs CLOAD and CSAVE without it, so those start at `XVEC20_CLOAD` and `XVEC20_CSAVE`. The program is
tokenized as the fitted ROMs crunch it: a word only Extended or Disk BASIC knows stays as letters without that ROM. A
GOSUB takes seven bytes of BASIC's stack: its token, line and text pointer over the statement loop's return, which
RETURN returns through.

The CoCo 3 copies its ROM into the RAM under it at start-up, patches the copy and switches the ROM out, so its BASIC
thread uses the CoCo 3 build's addresses of `ColorBasic.asm` and `ExtendedBasic.asm`, which the copy keeps; while
BASIC's own memory map is in place, that RAM is the interpreter. Super Extended BASIC's patch to CRUNCH puts its
commands at `$E2` to `$F8` and its functions at `$FF $A9` to `$FF $AD`, after Disk BASIC's tokens whether or not Disk
BASIC is fitted, and the tokenizer does the same. Its patch to ERROR sends an error in a running program to ON ERR's
line, so that error is handled; ?HR and ?HP are its own errors. Putting BASIC at its prompt, as writing a program
does, turns ON ERR and ON BRK off, as its `RSTSTK20` does. A missing ON ERR or ON BRK line raises ?UL ERROR in the line
that set it, from `ONTRAP_UL` past ERROR's hook, so ON ERR cannot take it; the BASIC thread stops for it there, at
`ONTRAP_UL_RAISE`, as an error no handler takes. No other path in Color, Extended, Disk or Super Extended BASIC
raises an error past ERROR's entry: the others that jump into it, from Extended and Disk BASIC's error hooks and from
`ERROR20`, run after the entry the debugger stops at.

## Testing

| Test | Checks |
| --- | --- |
| `CocoMachineTests` | Each Color BASIC and Extended Color BASIC pairing boots, runs typed lines and counts TIMER; the CoCo 3 boots and changes width. |
| `Coco6309Tests` | With a 6309: BASIC's start and a typed line cycle for cycle as with the 6809 on each model, native mode's block transfers interrupted by the GIME's timer, its interrupt and trap frames in the call stack, and the `cpu` option. |
| `CocoVideoTests`, `Coco3VideoTests` | The VDG's and GIME's modes, pixel by pixel. |
| `CocoGimeTests` | The GIME's timer on both revisions count by count at each input, what loads and stops it; each interrupt source's line and unit; acknowledging by reading and by disabling; INIT0's gates and the PIAs' lines; the unreadable bits; the MMU, constant page and ROM map; and a 6809 program taking the timer on IRQ and the border on FIRQ. |
| `CocoTimingTests` | Slow, fast and address-dependent machine time, mixed-speed field boundaries, audio rate, and debugger pacing without changing CPU cycle counts. |
| `CocoPeripheralTests` | A cassette round trip, joysticks, sound and a ROM pack. |
| `CocoWaveTapeTests` | Recordings made from known `.cas` tapes, as sine waves at 11-48 kHz, 8 and 16 bits, mono and stereo, loading through CLOADM and CLOAD on a CoCo 2 and 3; speed, wander, DC offset, noise, inversion and low volume; the motor; converting both ways; and the debug host inserting, saving and recording `.wav`. |
| `CocoMultiPakTests` | The Multi-Pak's switch and slot-select register at `$FF7F` and `$FF9F` (and the CoCo 3 leaving `$FF9F` to the GIME), `POKE 65407` selecting each slot's ROM, CART from the CTS slot alone, SCS to its slot and HALT from any, Disk BASIC saving and loading with the RS-232 Pak interrupting from another slot, a ROM pack starting itself through the switch at power-on, by software and at RESET, and the launch's `multiPak` option, its errors and its Machine view rows. |
| `CocoSerialTests` | The serial I/O port bit by bit, the RS-232 Pak's ACIA, CART and RESET, its ROM's place in the cartridge slot, its terminal started by `EXEC &HC000`, sending and receiving, what the host sends reaching the terminal at 300 and 19200 baud and a 6809 loop on the serial I/O port, its ROM built from the source when the dump is missing, and the debugger mapping it to `Rs232Pak.asm`. |
| `SerialInputProtocolTests` | `retro/device`'s `send`, `stopSending` and `watch` on both ports: text and its line endings, files as bytes and as text, characters left out, what waits and drains, the printer's cable refusing, and a 6809 program's output through the pak as `retro/serial` events, echoing what the host sends. |
| `CocoDiskTests` | DSKINI, SAVE, DIR and LOAD on a CoCo 2 and 3, the controller's READY, and JVC images, OS-9's two-sided ones included. |
| `CocoOs9Tests` | OS-9 Level One on a CoCo 2 and Level Two on a CoCo 3, each booting and running commands with either processor; and Level Two writing files, formatting, opening a window and booting a two-sided disk. They need the OS-9 disks (`coco-os9`). |
| `FloppyMediaSaveTests` | Floppy writes counted; DMK holding every kind of sector; what JV1, JV3 and JVC list as lost; a JVC header kept; saving through the host; and Disk BASIC's SAVE saved as JVC and DMK, pinned by digest, loading and running again. |
| `BasicConformanceTests`, `BasicTokenizerTests` | Color BASIC lines typed on a CoCo 2, and Super Extended BASIC lines on a CoCo 3, from the SDK's sources are stored as the library tokenizes them, with and without Disk BASIC; the keyword tables match the three ROMs' and `Coco3.asm`'s. |
| `CocoBasicThreadTests` | The CoCo 3's BASIC thread: statement starts in its ROM's copy in RAM, errors ON ERR takes, ON ERR and ON BRK turned off at the prompt, and ?HR ERROR. |
| `CocoRomSourceTests` | The Color, Extended and Disk BASIC sources, the CoCo 3's ROM and the RS-232 Pak's, by digest for each version and against the dumps, and machines booting from them, saving and loading a program on disk, and the CoCo 3 drawing on its hi-res screen. |
| `CocoCloneTests` (Conformance) | Each clone launching by its model, its options and what it refuses; its reserved words against its ROMs' tables; Spanish lines typed on the Micro-SEP 1600 stored as the library tokenizes them; a program CSAVE wrote on a CoCo 2 loading and running; statements and errors on the BASIC thread, and `basic` launches; and the Micro-SEP 1600's ROM over a cartridge's. |
| `CocoOracleTests` (Conformance) | The same keystrokes on our machine and on MAME, through [`tools/Trs80Oracle.lua`](../tools/Trs80Oracle.lua): screens and programs on the CoCo 2, 2B and 3 and the clones, the CoCo 3's timer and border interrupts counted in a field (MAME 0.289 and older count 262 lines in the GIME's field, one fewer than Retrocore, and the test allows for it), and a Disk BASIC SAVE's disk image byte for byte, the clones' own Disk BASICs' too. |
| [`tools/Test-CocoDap.mjs`](../tools/Test-CocoDap.mjs) | The debugger end to end: stepping from the sample into `ColorBasic.asm` and through the console out hook into `ExtendedBasic.asm`, or with a disk into `DiskBasic.asm`, and on a CoCo 3 into its `ColorBasic.asm` and on into a patch in `Coco3.asm`, which then switches to 80 columns, and Color BASIC files on the BASIC thread (stepping, a GOSUB's frame, variables and loops, STOP and CONT, the program as text, stepping to an ELSE and Set Next Statement), and on a CoCo 3's Super Extended BASIC (WIDTH 40, stepping, a GOSUB's frame, variables, and errors ON ERR takes and does not); then Disk BASIC saving and listing a program, a breakpoint in the sample with its call stack and step out, text sent into the RS-232 Pak's terminal (`EXEC &HC000`) and into a 6809 loop on the serial I/O port, and the CoCo 3 at 80 columns, on the dumps when they are there and otherwise on the sources. |

The machine, disk, video and peripheral tests and the DAP script run on the dumps when they are there and otherwise
on the ROMs built from the sources, so they need nothing external. Only the comparisons with the dumps and with MAME
are inconclusive without them.

The [MAME 0.264 ROM sets on archive.org](https://archive.org/download/mame-0.264-roms-non-merged/) hold the
dumps under these names, in `coco.zip`, `coco2b.zip`, `coco3.zip`, `coco_fdc.zip` and `coco_rs232.zip`; MAME 0.289 is the oracle. The GIME's 263-line field
follows MAME's raster timing (2026-11-02), which comes after 0.289, so the CoCo 3's timer and border comparison takes
0.289's 262 lines as 263.
