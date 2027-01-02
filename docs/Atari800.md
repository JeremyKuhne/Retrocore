# The Atari 400, 800, XL and XE

Retrocore's Atari is [`AtariMachine`](../src/Retrocore.Machines.Atari/AtariMachine.cs): a 6502 sharing its bus with
ANTIC, cycle by cycle, with GTIA, POKEY and the PIA, the 400's and 800's memory maps and cartridge slots, the 410
Program Recorder and up to four disk drives on the serial bus. Every ROM the 400 and 800 run—the disk drives' firmware
included—is a documented SDK source, and stepping into the OS, BASIC, or floating-point package on the host 6502 debugs
at its source. This guide covers what it emulates, its ROMs, and how to debug on it. [The backlog](backlog/Atari800.md)
has what is left.

## The machine

| Area | Addresses | Emulated |
| --- | --- | --- |
| RAM | `$0000-$BFFF` | 8 to 48 KB in 8 KB steps: 48 KB on the 800 by default, 16 KB on the 400. A cartridge covers the RAM under it. |
| Right cartridge | `$8000-$9FFF` | The 800's second slot, 8 KB. |
| Left cartridge | `$A000-$BFFF` | 8 KB, or 16 KB from `$8000`; Atari BASIC by default. |
| GTIA | `$D000-$D01F` | Players and missiles, colors and priorities, collisions, the console keys and the triggers. |
| POKEY | `$D200-$D20F` | Four sound channels, the timers, the keyboard and the serial port. |
| PIA | `$D300-$D303` | The joystick ports, and the serial bus's command and motor lines. |
| ANTIC | `$D400-$D40F` | The display list, DMA, WSYNC, VCOUNT and the NMIs. |
| Floating point ROM | `$D800-$DFFF` | The floating point package. |
| OS ROM | `$E000-$FFFF` | The character set and the OS, rev. A, rev. B or the PAL OS. |

**XL and XE.** `AtariMachine` is also a 1200XL, 600XL, 800XL, 65XE or 130XE, given its 16 KB OS and, but for the 1200XL,
its built-in Atari BASIC. They have 64 KB of RAM, under the ROMs
too (the 600XL has 16 KB, or 64 KB expanded), and the PIA's port B, no longer a controller port, switches ROM over it:
bit 0 set, the OS at `$C000-$CFFF` and `$D800-$FFFF`; bit 1 clear, BASIC at `$A000-$BFFF`; bit 7 clear, with the OS's
ROM on, the self-test at `$5000-$57FF`. The 130XE has 64 KB more, of which bits 2 and 3 choose a 16 KB bank for
`$4000-$7FFF`, seen by the CPU while bit 4 is clear and by ANTIC while bit 5 is clear. A write to ROM goes nowhere. A
cartridge goes before BASIC, and GTIA's `TRIG3` reads 1 with one at `$A000`. RESET is a real reset, of the CPU, the PIA
and ANTIC. The 600XL, 800XL and 130XE run MAME's instructions from power-on to BASIC's `READY`, and the 1200XL to its
logo, compared as below (Testing). The 1200XL's two lights, L1 for a disabled keyboard and L2 for the international
characters, show in the debugger (below), and its option jumper J1 is a launch option. The parallel bus isn't emulated.
With no cartridge, disk or tape the 1200XL's OS shows its rainbow logo, where the others start the self-test, which HELP
starts from the logo.

**CPU.** The NMOS 6502 runs at 1.79 MHz (NTSC) or 1.77 MHz (PAL). ANTIC takes whole cycles for its display and memory
refresh DMA, and holds the CPU's RDY line from a write to `WSYNC` until cycle 105, of that line or, for a write on
cycle 104 or later, the next. A read-modify-write instruction writes `WSYNC` twice, and its first write starts the
wait. An IRQ's sequence starts at the earliest three of the CPU's cycles after its request shows, as on most machines;
some take two. The host paces machine time, including DMA, and uses it for timed input. The debugger's `retro/cycles` total,
source-line and call counts and display, video and automation timestamps use CPU cycles, including held reads. During
`WSYNC` the CPU repeats its held read, with the addressed device's read effects.

**On demand.** POKEY, the sound, the serial bus, the recorder and the printer run on a cycle only when one of them has
more to do than count, or a register or a line changes ([OnDemandDevices.md](OnDemandDevices.md)). While a tape plays, a
printer is connected or a light pen points at the picture, they run on every cycle. ANTIC and the 810 and 1050 drives
always do, though an idle drive sleeps.

**Video.** ANTIC runs its display list line by line, with every character and map mode, fine scrolling and display
list interrupts; GTIA (or the earlier CTIA) draws the playfield, players and missiles as the beam reaches them. The
frame is 376 by 240, the picture and its overscan. That shows a little more than a television did: players in the left
border beside a wide playfield (Dropzone's title has them), and at the right edge of a wide playfield the bytes ANTIC
picks up from the CPU's bus once its fetches run too late to take it.

**Composite color.** An NTSC machine's composite signal has false colors: high-resolution pixels (GRAPHICS 0 and 8) are half
a color clock wide, so every other column lit shows as a solid color, which many games draw with. **Color composite**, the
default, shows it where six pixels or more alternate, as later sets' adaptive filters do, and leaves text sharp. **Color**
(`"screen": "color"`), a PAL machine's default, shows each pixel in its own color, so such an area is stripes. **Color TV**
(`"screen": "tv"`) takes all fine detail for color, as a set of the time did, so letters are softer and have colored
fringes. [`AtariCompositeVideo`](../src/Retrocore.Machines.Atari/AtariCompositeVideo.cs) works it out
from the signal with the burst levels and delays the Altirra Hardware Reference Manual measured, so the colors are the
model's:

| Model | Even columns | Odd columns |
| --- | --- | --- |
| 400, 800 | green | blue, leaning to violet |
| 400, 800 with a CTIA | blue, leaning to violet | green |
| 1200XL, 600XL, 800XL | purple | green |
| 65XE, 130XE | orange-red | blue |

The CTIA's swap follows what owners reported, not a measurement. Flat areas of a color look as they do on **Color**, as if
the set's color and tint were turned to match, and the false colors are held to a strength that doesn't glare beside them.
The manual measured stronger color on a 400 and 800. PAL has no composite choice yet, as its color works differently. How
much softer **Color TV** is follows from the bandwidths of NTSC's standard (SMPTE 170M) and hasn't been checked against a
real set, here or on the other machines.

ANTIC's playfield fetches come from its DMA clock, as the Altirra Hardware Reference Manual describes it (sections 4.7,
4.11 and 4.12). A write to `DMACTL` or `HSCROL` in the middle of a line moves the playfield's ends, and one that moves
the stop off the clock's rhythm leaves the fetches running into the next line, over the display list's and the players'
own. A mode 8 or 9 line after a scrolled line with a high `HSCROL` is corrupted the same way. Two effects are left out:
mode 8's double-speed pixels during such abnormal fetches, and the lost vertical sync of a high-resolution line on scan
line 247, which here only lets players and missiles go on colliding in vertical blank.

**Keyboard.** The 400's and 800's keys, with SHIFT, CONTROL and the inverse and Atari keys, START, SELECT and OPTION,
BREAK, and SYSTEM RESET, which is an NMI the OS takes as a warm start. The XL and XE add HELP, and the 1200XL F1 to F4,
which move the cursor.

**Controllers.** The four ports take joysticks, pairs of paddles, a light pen or a KoalaPad. A joystick is its port's four PIA lines
and a GTIA trigger. A paddle reads 228 turned all the way counterclockwise down to 1 all the way clockwise, a port with
none in it 228, and its trigger is the port's left or right line. ANTIC latches the beam's place in `PENH` and `PENV`
when a trigger line is pulled low, by a joystick's button or by the light pen as the beam passes it, and the pen's own
button is the port's up line. The pen sees only a lit part of the picture, and its place reads 19 color clocks to the
right, as Atari's OS manual gives the code for the screen's left edge.

**Sound.** POKEY's four channels, the console speaker and a tape's sound track, through the TV.

**Serial bus.** SIO at 19,200 baud, with the command line, motor control and the proceed and interrupt lines.
The 410 Program Recorder plays and records tapes at 600 baud, as `.cas` files or as WAV recordings of the tape's
sound: its data tones, 5,327 Hz for a 1 and 3,995 Hz for a 0. A stereo recording's data is on its right channel, as on
Atari's own tapes, or on its left when the right is all but silent. With the data on the right, the left is the tape's
sound, unless it is the data too; the sound plays through the TV while the motor runs; set `fastCassette` off to hear
it at its speed. A tape that the recovery journal brings back, and any saved, has only the data. A recording takes at
least 16,000 samples a second. A save writes only the data's tones, so Save doesn't go back over a stereo recording,
whose sound it would lose; Save As writes another file. The `pwm` chunks of a `.cas` file, the pulses of tapes for
turbo recorders, play as the levels a turbo recorder gives, which the OS can't read: it takes the turbo's own loader.
A WAV holds them as a square wave, and those of a recording are read as their lengths, which is all the loader needs:
a stretch of it is taken for turbo by the halves of its pulses, which are longer than the tones'. The disk drives are
810s or 1050s at the hardware level, or drives that answer SIO commands at the command level. An 810 is its own 6507,
6532 and FD1771 running the 810's firmware on a 288 rpm disk; a 1050 its own 6507, 6532 and WD2793 with the 1050's
firmware, which also reads, writes and formats enhanced density (MFM, 26 sectors a track, 1,040 on a disk: 130 KB) and
tells a disk's density when it goes in.
They read and write `.atr` and `.xfd` images, and read `.atx` ones and [flux captures](DiskImages.md#flux-captures). A disk loads with its `.atr`'s lock (bit 0 of the
header's flags, at offset 15, APE's read-only flag; atari800 takes any bit set there), which a save writes back, so
locking or unlocking it is a change to save; an `.xfd` has no header, so its disk loads unlocked. A binary load file
(`.xex`) boots from a disk, or a tape, built for it.

An `.atx` image, or a capture, is a copy-protected disk's: it says where each sector is on its track and how it reads, so the 810 and
1050 find its bad CRCs, its weakly recorded data, which reads differently each time, its deleted, long and missing
sectors, and whichever of a sector's several copies comes under the head next
([`AtxFormat.cs`](../src/Retrocore.Media/Atari/AtxFormat.cs)). A drive at the command level gives the errors, but has no
turning disk, so gives each sector's first good copy. What a program writes stays on the disk, and formatting all of it
makes it an ordinary one. It saves as an `.atr` or `.xfd`, which holds one copy of each numbered sector and says what it lost.
The original disks of Blue Max and Drol boot from their `.atx` images, and not from an `.atr` of the same disk, on an 810
(revision C, and revision B for Blue Max) and on a 1050.

The printer, `P:`, is one on an 850 Interface Module's parallel port, always there and on: `LPRINT` and `LIST "P:"` go
to the file that **Record** names, held until then. As through an 850, an end of line comes out as a carriage return with
no line feed, a second one straight after it as a blank and another, and the OS's double width and sideways lines are
refused. The launch's `printer` puts a printer on the port ([Printers.md](Printers.md)). Each frame's command ends when
the printer has taken its characters, and gives error 139 if that takes 30 seconds.

The 850's four serial ports, `R1:` to `R4:`, are there with the launch's `serialPorts`. **Record** names each one's file,
and what the host sends waits until the program has the port open and concurrent I/O started. The module works at the
level of the serial bus's commands ([`AtariSerialPort.cs`](../src/Retrocore.Machines.Atari/AtariSerialPort.cs)), from
Atari's 850 Field Service Manual, as there is no dump of its ROM here. The `R:` handler it gives the computer is this
project's own, written from the 850 Technical Manual, with its XIO commands, status bytes and errors:
[`SerialHandler.rom.asm`](../src/Retrocore.Machines.Atari/Roms/SerialHandler.rom.asm). It takes about 2 KB at the bottom
of free memory. As with the module, there are two ways to get it: with no disk drive the OS boots it from the module,
posing as `D1:`, and with one the disk has to ask for it, as DOS 2.0S's `AUTORUN.SYS` does. A program written to look
inside Atari's own handler doesn't work with this one. The far end of each line is a ready device, and the module's TEST
command isn't there.

**Cartridges.** 8K and 16K cartridges, the 800's right cartridge, and the bank-switched kinds a `.car` header names:
Williams, Express, Diamond, Turbosoft, OSS, SpartaDOS X, Atrax, XEGS and its switchable boards, MegaCart, Atarimax,
SIC!, Phoenix, Blizzard, Ultracart, aDawliah, Corina, Telelink II and Bounty Bob Strikes Back!. Unknown `.car` hardware
is refused. Corina's two boards and Telelink II are known from a raw image too, by their size (1 MB or 512 KB, and 8 KB
of EEPROM at the end) and by its contents. A SpartaDOS X cartridge has a slot on top for another, given as
`pluggedCartridge` or as BASIC, which its `CAR` command starts; Atari BASIC debugs against its source there, but a
BASIC program doesn't debug. A program can erase and write the flash memory of Atarimax's cartridges and of SIC!'s, by
the commands and in the time of the data sheets: AMD's
([`AtariFlashChip`](../src/Retrocore.Machines.Atari/AtariFlashChip.cs)), and Winbond's for the 256 KB SIC!
([`AtariPageFlashChip`](../src/Retrocore.Machines.Atari/AtariPageFlashChip.cs)), whose W29C020 writes 128 bytes at a
time. Cartridges are launch inputs here: their bank state is not saved back, nor is what a program stores in flash
memory or in Corina's or Telelink II's EEPROM, which stays only until the machine is launched again.

## ROMs

The 400 and 800's ROMs, the XL and XE's OS and BASIC and the 810's and 1050's firmware are SDK sources, each assembling
byte-identically to its chip, with `;;` documentation and IntelliSense:

| Source | Covers |
| --- | --- |
| [`Os.asm`](../src/Retrocore.Machines.Atari/Roms/Os.asm) | The OS, `$E000-$FFFF`: rev. B by default, rev. A and the PAL OS as `VERSION` builds; its character set is [`Os/CharacterSet.asm`](../src/Retrocore.Machines.Atari/Roms/Os/CharacterSet.asm). |
| [`FloatingPoint.asm`](../src/Retrocore.Machines.Atari/Roms/FloatingPoint.asm) | The floating point package, `$D800-$DFFF`. |
| [`OsXl.asm`](../src/Retrocore.Machines.Atari/Roms/OsXl.asm) | The XL and XE's OS, `$C000-$FFFF`, with the self-test and the floating point package: revision 2 (the 800XL, 65XE and 130XE) by default; revision 1 (the 600XL), revision 3 (the 800XE and the last 65XEs and 130XEs) and revisions 11 and 10 (the 1200XL, and its first) as `VERSION` builds. |
| [`AtariBasic.asm`](../src/Retrocore.Machines.Atari/Roms/AtariBasic.asm) | Atari BASIC, `$A000-$BFFF`: rev. C by default, rev. B and rev. A as `VERSION` builds. |
| [`Atari810.asm`](../src/Retrocore.Machines.Atari/Roms/Atari810.asm) | The 810 disk drive's firmware: revision C by default, revision B as a `VERSION` build. |
| [`Atari1050.asm`](../src/Retrocore.Machines.Atari/Roms/Atari1050.asm) | The 1050 disk drive's firmware: revision L by default, revisions K, J and H as `VERSION` builds. |

DOS isn't in ROM, but its source is here too: [`Dos2.asm`](../src/Retrocore.Machines.Atari/Roms/Dos2.asm) is DOS 2.0S as
the 810 Master Diskette has it: the boot sectors, the file manager with its names from the listing in *Inside Atari DOS*,
the part of the menu that stays in memory (AUTORUN.SYS, the binary loader and MEM.SAV), and the menu itself, DUP.SYS, at
`$1F0C-$3305`. It assembles byte-identically to the disk's boot sectors, DOS.SYS and DUP.SYS.

An XL or XE takes its OS from its MAME set (`a1200xl`, `a600xl`, `a800xl`, `a65xe` or `a130xe`, the last three of which
hold the same chip, or `a800xe` for revision 3) in the same way, and its BASIC as the 800's, or else from the set's own
chip. Without dumps,
the debugger and the tests build the ROMs from these sources. The debugger's launch chooses by `roms`, as for every
machine: `auto` (the default) loads MAME's `a800` or `a800pal` chips (`co12399b.rom`, `co12499b.rom`, `co14599b.rom`,
...) from `romDirectory`, else `RETROCORE_ATARI_ROMS`, else the cache's `atari8-roms/extract` when they load from it,
and otherwise builds them; `sdk` always builds them; `dumps` refuses the launch without them. The folder may be the one
holding `a800` and `a800pal`, or either set's own, beside which the other is found, so one folder serves both video
standards; a folder named by `romDirectory` or the variable must hold the chips, and a chip missing from the cache's
folder, or the wrong size, builds them. Atari BASIC follows them: with the dumps, `basic-revc.rom` (or `-reva`, `-revb`)
in their folder or its `basic` folder when it is there, else its source, which the Machine view's ROM row then says of
BASIC alone; one that is not 8 KB or cannot be read refuses the launch from a folder the launch names and is passed over
for the build in the cache's. The 810's or 1050's firmware is the drive's: MAME's `atari810` or `atari1050` set in a
folder of that name beside the dumps or in the folder they are looked for in, whatever `roms` says, else its source. A
firmware chip that cannot be read, or is not the 810's 2 KB or the 1050's 4 KB, refuses the launch from a folder the launch names and is passed over from the cache's.

### ROMs with symbols and no source

Each OS, Atari BASIC, the floating point package and the 810's and 1050's firmware have symbol files in
[`Symbols`](../src/Retrocore.Machines.Atari/Roms/Symbols), which the debugger and the editor use when the source isn't
there. [The Apple II's guide](Apple2.md#roms-with-symbols-and-no-source) says how they work and where a source of your own
goes: here it is the table's file name, such as `OsXl.asm`, in `Sdk\Roms\Atari` in Retrocore's data folder. The ROMs then
come from dumps in `romDirectory`. `OsEquates.asm` stays, as the OS's, BASIC's and the floating
point package's symbol files include it. The XL's self-test is listed at `$5000`, where it runs. With a ROM that isn't one
of the table's, a source of your own is used only if it builds exactly that ROM, and the console says nothing when it
doesn't.

`Retrocore.Debug --symbols atari <folder>` makes the files again after a change to a source.

## Debugging

Launch with `"machine": "atari800"`. The options:

| Option | Values |
| --- | --- |
| `model` | `atari800` (the default), `atari400`, `atari1200xl`, `atari600xl`, `atari800xl`, `atari65xe` or `atari130xe`. |
| `video` | `ntsc` (the default) or `pal`, on which the 400 and 800 run the PAL OS. |
| `os` | On the 400 and 800, `b` (the default) or `a`; on the 1200XL, `11` (the default) or `10`, its first; on the 65XE and 130XE, `2` (the default) or `3`, the last ones'. |
| `chip` | `gtia` (the default) or, on the 400 and 800, `ctia`. |
| `ramKilobytes` | 8 to 48 in 8 KB steps on the 400 and 800; 16 (the default) or 64 on the 600XL. |
| `basicCartridge` | `c` (the default), `b`, `a` or `none`: Atari BASIC's revision in the left slot, or built in the XL and XE but for the 1200XL (`b` by default on the 600XL and 800XL), where `none` starts with it off. |
| `cartridge`, `rightCartridge` | A cartridge image for the left slot, which then holds no BASIC (or an XL's or XE's one slot, over its BASIC), or the 800's right slot (an 8 KB `.rom`, or a `.car` of the right-slot type). |
| `pluggedCartridge` | A cartridge image for the slot on top of a SpartaDOS X `cartridge`. On the 400, 800 and 1200XL, `basicCartridge` puts Atari BASIC there. |
| `diskDrives`, `diskDrive` | 0 to 4 drives, by default as many as `disks` names, or 1 for an `executable`; `atari810` (the default), `atari1050` or `sio`. |
| `disks` | `.atr`, `.xfd` and `.atx` images, [flux captures](DiskImages.md#flux-captures), or an `.xex`, for D1: to D4:. |
| `executable` | An `.xex`, which boots from drive 1, with an XL's or XE's built-in BASIC off unless `basicCartridge` says. |
| `cassette` | A `.cas` tape, a `.wav` recording of one, or an `.xex` on a tape that boots it. |
| `boot` | Whether the machine boots the `cassette` when it is powered on, as holding START and then pressing RETURN does; off by default. |
| `serialPorts` | Whether the 850's serial ports, `R1:` to `R4:`, are there; off by default, as their handler takes memory. |
| `selfTestJumper` | On the 1200XL, whether the jumper J1 is on: the OS then goes to its self-test when its power-up test fails, which it always does (`OsXl/Reset.asm`). A program then loads over the self-test. |
| `controllerType` | What the controller ports hold: `joystick` (the default), `paddles`, `lightPen` or `koalaPad`. |
| `controllers` | Whether game controllers drive the ports; on by default. |
| `screen` | `composite` (the default), `color` or `tv` on NTSC, `color` on PAL, or `white`, `green` or `amber` on both. |
| `sound` | `speaker` (the default) or `off`. |
| `fastCassette` | Whether the machine runs flat out while the tape moves; on by default. |
| `roms` | `auto` (the default), `sdk` or `dumps`: the ROMs' dumps or the SDK's build, as above. |
| `romDirectory` | The dumps' folder, in place of `RETROCORE_ATARI_ROMS` and the cache's. |

**The XL's and XE's BASIC.** With `basicCartridge` `none` and no cartridge the debug host holds OPTION for the first
half second each time it powers the machine on, as a person does to run without BASIC, on all but the 1200XL, whose
BASIC is a cartridge as on the 400 and 800. With nothing to boot, the OS then runs its self-test, or the 1200XL its
logo.

A 6502 `source` or `program` loads once the OS and BASIC have run for two seconds, so CIO and the screen are set up:
[`sample/atari/hello.asm`](../sample/atari/hello.asm) prints through CIO.

The OS, the floating point package and the cartridges are memory areas of their own, so `Os.asm`'s,
`FloatingPoint.asm`'s and `AtariBasic.asm`'s breakpoints stop only where their ROM is, and a cartridge's only while it
is in its slot. A dump that isn't one of the sources' builds debugs without them.

**The display list.** The Variables view's Chips scope, on the 6502's top frame, has ANTIC's registers, most of which a
program can only write, and the display list as ANTIC reads it: a row an instruction, with its address, the scan line it
starts on, its mode and the GRAPHICS mode that uses it, the screen memory it reads, its scrolling and interrupt, and the
one running. The scan lines and screen memory are worked out from `VSCROL` and `DMACTL` as they
are at the stop.

The scope's PIA has the ports and what they drive: the cassette's motor, the command line, the XL's and XE's memory
switches and the 1200XL's lights.

**The drives.** Each 810's and 1050's 6507 is a thread beside the computer's, `Drive 1 6507` and so on, with its
registers, a call stack, its own memory (`drive1:0x0180` in the memory view) and its firmware's source. They all run at
once: a breakpoint in `Atari810.asm` or `Atari1050.asm` stops the machine when any of the drives reaches it, with the 6502
wherever it is, in the middle of an instruction if need be, and stepping a drive's thread runs the whole machine until its
instruction ends. A drive with its motor off and no command waiting only goes around its firmware's idle loop, so the
emulation counts its cycles without running them, and catches up when something changes or the debugger looks: its
registers, memory and timing are the same. While any breakpoint is set, though, the drives run every cycle, so that one in
the loop still stops. A `sio` drive has no processor.

**DOS.** Once a disk has booted DOS 2.0S, it debugs at `Dos2.asm`'s lines, the menu too while it is in memory, and a
breakpoint there can be set before the boot. A line applies only where memory holds its bytes, so another DOS shows its
own disassembly, except where its bytes are the same.

**Atari BASIC.** A `basic` file (`.atari.bas`, or a `.bas` whose first line is `REM retrocore atari`) loads into BASIC's
tables and RUNs, on the BASIC thread, as for the other BASICs: breakpoints on lines, stepping by statement, GOSUBs in
the call stack, and the variables, arrays and FOR loops read from the variable value table and the run-time stack.
The dialect tokenizes as the ROM does, by its own syntax tables (see
[`AtariBasicSyntax`](../src/Retrocore.Basic/AtariBasicSyntax.cs)), so the program in memory is byte for byte what typing
it would make, its variables numbered in the order the file names them. LIST's spacing and FASC's numbers are the ROM's.
An error stops at its statement with its number and message, unless TRAP takes it.

**Keys.** The display panel types ATASCII: Backspace is BACK S, Home CLEAR, and the arrows are the cursor keys. Its
buttons hold START, SELECT, OPTION, BREAK and SYSTEM RESET, and the XL's and XE's HELP, for a tenth of a second; F1 is
HELP in the Desktop. The debugger's reset (Ctrl+F12) powers the machine off and on.

**Controllers.** Without a light pen or a KoalaPad, the first game controller is in port 1, the second in port 2 and so on. As a
joystick, its left stick or d-pad is the stick, and any of A, B, X and Y the trigger. As paddles, its left stick turns
the left one, whose trigger is A, X or the left shoulder button, and its right stick the right one, whose trigger is B,
Y or the right shoulder button. With `lightPen`, the pointer over the display's picture is the pen, in port 1, and its
left button the pen's; game controllers are joysticks from port 2 on. With `koalaPad`, the pointer is the stylus on a
[KoalaPad](KoalaPad.md) in port 1, and game controllers again start from port 2. The key bar's **Joystick** makes the numeric
keypad a joystick, in port 1 (but for a KoalaPad there) and then port 2: 8, 2, 4 and 6 push it (7, 9, 1 and 3 diagonally), and 0, 5 or the keypad's
Enter fire; in the Desktop the arrow keys push it and Ctrl fires too. The debug host's requests for these are `retro/joystick` (a `port` from 1 to 4, or to 2 on an XL or XE, and `up`, `down`, `left`,
`right` and `fire`) and `atari/pen` (`x` and `y`, each from 0 to 1 across and down the picture, or `lifted`, and
`pressed`).

## Testing

`AtariMachineTests`, `AtariControllerTests`, `PokeyTests`, `AtariTimingTests`, `AtariDiskTests`, `Atari810Tests`,
`Atari1050Tests`, `AtariTapeTests` and `AtariCartridgeTests` cover the 400 and 800, on MAME's `a800` set and Atari
BASIC's cartridges when they are there and otherwise on the SDK's builds of the OS, the floating point package, the
drives' firmware and BASIC. `AtariXlTests` covers the XL and XE, on their dumps or else the SDK's builds.
`AtariFlashTests` and `AtariPageFlashTests` check the flash memory chips by their data sheets. `AtariOsSourceTests`,
`AtariXlOsSourceTests`, `AtariFloatingPointSourceTests`, `AtariBasicSourceTests`, `Atari810SourceTests` and
`Atari1050SourceTests` pin each source's builds by digest, compare them with dumps when they
are there, and lint them; all but `AtariXlOsSourceTests` and `Atari1050SourceTests` run the machine on their builds (the
OS's with the floating point dump).
`AtariDosSourceTests` pins `Dos2.asm`'s bytes and lints it, and with the master disk compares it and debugs the DOS it
boots.
`AtariBasicDialectTests` checks the dialect against the ROM running on the machine. `AtariOracleTests` compares traces
with MAME's when it finds MAME (`RETROCORE_MAME`, or `<cache>\mame\mame.exe`), leaving out interrupts, repeats of a
waiting loop and what timed registers read.

[`tools/Test-AtariDap.mjs`](../tools/Test-AtariDap.mjs) runs the debugger with nothing external: on the SDK's sources
(`roms` `sdk`), an Atari BASIC file on the BASIC thread and breakpoints in `AtariBasic/Execution.asm` and
`Os/Editor.asm`; then, on the ROMs the debug host chooses, an `.xex`, a disk booted through the 810 and the 1050,
and the 6502 sample.
