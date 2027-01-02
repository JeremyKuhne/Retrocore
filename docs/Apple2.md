# The Apple II family

Retrocore's Apple II is [`Apple2Machine`](../src/Retrocore.Machines.Apple2/Apple2Machine.cs): one machine for the
Apple II, the II Plus, the IIe, original and enhanced, the IIc and the IIc Plus, chosen by
[`Apple2Model`](../src/Retrocore.Machines.Apple2/Apple2Model.cs).
This guide covers how the models differ, the cards they take, their ROMs and the SDK's sources of them, and how to
debug on each. [DiskII.md](DiskII.md) and [Dos.md](Dos.md) cover the disk controller and DOS.

## The models

| Model | `model` | CPU | ROM | Memory | Notes |
| --- | --- | --- | --- | --- | --- |
| Apple II (1977) | `ii` | 6502 | Integer BASIC and the original or Autostart Monitor, $E000-$FFFF | 16, 32 or 48 KB | `boardRevision` 0 for the first boards' colors |
| Apple II Plus | `iiplus` | 6502 | Applesoft and the Autostart Monitor, $D000-$FFFF | 16, 32 or 48 KB, and a language card in slot 0 | |
| Apple IIe | `iie` | 6502 | Applesoft, the Monitor and the internal firmware, $C100-$FFFF | 64 KB and the extended 80-column card's 64 KB | |
| Enhanced Apple IIe | `iie-enhanced` | 65C02 | As the IIe, enhanced, with MouseText | As the IIe | The default |
| Apple IIc (1984) | `iic` | 65C02 | Applesoft, the Monitor and the ports' firmware, 16 or 32 KB, in one of four versions | 128 KB | A disk drive and [ports](#the-apple-iic) in place of slots |
| Apple IIc Plus (1988) | `iic-plus` | 65C02 at 4 MHz | As the IIc, 32 KB | 128 KB | [A 3.5-inch drive](#the-apple-iic-plus) in place of the IIc's |

They share the 6502 bus, the text, lo-res and hi-res video and its timing, the speaker and the game port, and all but
the IIc and IIc Plus have slots 1 to 7. A launch names the family with `"machine": "apple2"`; launch configurations written for the IIe alone, with
`"machine": "apple2e"` and `model` `enhanced` or `original`, still work.

**What only the IIe, IIc and IIc Plus have.** The IIe adds soft switches at $C000-$C00F and $C011-$C01F, auxiliary memory, 80-column text
and double hi-res, MouseText on the enhanced IIe, lowercase, the Open Apple and Closed Apple keys, and the built-in
firmware at $C100-$CFFF, whose 80-column part answers in slot 3. On the II and II Plus, $C000-$C01F is all keyboard
(any access to $C010-$C01F clears the keyboard strobe), slot 3 takes a card like the others, the keyboard types only
capitals, and the game port's push buttons stand where the Apple keys are.

**The Monitor.** The II's original Monitor resets into the Monitor's `*` prompt; CONTROL-B starts Integer BASIC.
The Autostart Monitor of later IIs and the II Plus boots a disk at power-on, or starts BASIC when there is none, and
returns to BASIC on reset. The original Monitor also has STEP and TRACE and the multiply and divide routines the
Autostart Monitor dropped.

**Video.** The II and II Plus draw text from a 2 KB character generator (7341-0036) with 64 uppercase characters;
the board inverts codes below $40 and flashes those from $40 to $7F. A revision 0 board ignores bit 7 of a hi-res
byte, so it draws black, white, green and violet but not orange and blue (`"boardRevision": 0`). Its text's color
fringes show on **Color TV** (below); other screens draw text without them, as on later boards.

**Composite.** The machine's video is dots, four to a cycle of the color subcarrier, and a set makes color of the
patterns they form. **Color composite**, the default, colors hi-res dots one at a time, except that patterns that go on
for three cycles or more are solid colors. **Color** (`"screen": "color"`) leaves those out, so a filled area is colored
stripes. Text is white and sharp on both. **Color TV** (`"screen": "tv"`) decodes the whole signal as a television of the time did:
edges are softer and have colored fringes. Text has them where the color burst is on, in mixed mode's four lines and on
a revision 0 board, and none on a full screen of text, as the 1979 reference manual describes. Solid areas are the same
colors on all three. The dots, their colors and the burst are the 1979 reference manual's and the IIe technical reference
manual's; how soft **Color TV** is follows from NTSC's bandwidths and hasn't been checked against a real set.

**RGB.** A IIe can drive an RGB monitor through an RGB card in its auxiliary slot, and a IIc or IIc Plus through an adapter on its video connector (`"screen": "rgb"`, or **Color
RGB** in the panel's Screen menu). Without a composite signal there is no color fringing: in hi-res a dot lit beside
another is white, to the run's exact edges; a lone dot is the even dot's violet or blue or the odd dot's green or
orange, as bit 7 of its byte says; and the gap between two lone dots is filled with their color, so a colored area
is solid, not striped. There is no half-dot delay. A line one dot wide, as HPLOT draws, is still colored, since each
of its dots is alone. Text is white on black. Lo-res, double lo-res and double hi-res draw the same 16 colors as on **Color**.

**The RGB card's own modes.** On **Color RGB** a IIe has the modes of Video-7's RGB-SL7, which Apple's and other makers' cards
share. Programs pick them, and the other screens don't show them. With 80 columns off and annunciator 3 off (`$C05E`), 40-column
text and hi-res have two colors a byte, from the same address in auxiliary memory: the high four bits color the lit dots and the
low four the dark ones. Double hi-res has four modes:

| Mode | 80 columns as `$C05F` is accessed, the last two times |
| --- | --- |
| 140 dots a line in 16 colors, as the machine starts | On, on |
| 560 dots in black and white | Off, off |
| Each byte its own: in color with bit 7 set, in black and white without | Off, on |
| 160 dots in 16 colors, two a byte with the low four bits' first | On, off |

Each access counts only after one to `$C05E`. A program that leaves annunciator 3 off shows its next hi-res picture in two colors a
byte, as on a real card. A real card starts with 560 dots, and the firmware's reset moves it on by an access to `$C05F`. Retrocore
starts with 140 and a reset goes back to them, so that programs that don't know the card are in color. A IIc's adapter has all but the
two-color and 160-dot modes. Video-7's patent (US 4,631,692) describes the modes, and the demonstration disk that came with the card
shows them.

**Annunciator 3 and 40 columns.** On a IIe, IIc or IIc Plus, but not on a IIe's **Color RGB**, 40-column hi-res loses its half-dot delay while annunciator 3 is off,
so orange is green and blue is violet, and lo-res draws its color patterns at half the speed, as broken blocks. Jim Sather's
*Understanding the Apple IIe* describes both. That a IIc does the same is assumed.

**Memory.** The II and II Plus came with 16, 32 or 48 KB on the board (`ramKilobytes`). Past it, reads see the
floating bus and writes go nowhere, so BASIC finds the top of memory where the RAM ends.

## The Apple IIc

The IIc (`"model": "iic"`) is an enhanced IIe with 128 KB, 80 columns, a 5.25-inch drive, two serial ports and a connector
for a mouse or a joystick, all built in. Its firmware answers where a card's would, so programs find the serial ports in
slots 1 and 2, the 80-column display in 3 and the disk in 6. Nothing can be added in a slot, so the options that put cards
there are refused.

```json
{ "type": "retrocore", "request": "launch", "name": "Apple IIc", "machine": "apple2", "model": "iic", "disks": ["system.dsk"] }
```

**Its ROM** is one of the four below. `romVersion` chooses the version, by the number that Apple gives it at `$FBBF`. The SDK
[builds each](#roms), and without `romVersion` the newest. Dumps are `341-0265-a.chr`, the character generator, and the version's
file, from MAME's sets, in a folder or in subfolders named for the sets. With dumps, a launch without `romVersion` runs the newest
one that is there.

| `romVersion` | MAME's set | File | What it added |
| --- | --- | --- | --- |
| `255` | `apple2c` | `a2c.128` | The first, 16 KB |
| `0` | `apple2c0` | `3420033a.256` | 32 KB: the UniDisk 3.5, a test of the machine and the Mini-Assembler |
| `3` | `apple2c3` | `342-0445-a.256` | The memory expansion card |
| `4` | `apple2c4` | `3410445b.256` | Corrections to version 3 |

**Starting.** With no disk to start, the ROM stops at *Check Disk Drive.* **Reset** goes from there to BASIC. A launch of a BASIC program does this by itself.

**Disks.** `disks` names the 5.25-inch disks in the built-in drive and the external one, and `diskImage` the built-in drive's
alone. They are WOZ, NIB, `.dsk`, `.do`, `.po` and flux images, with 16 sectors to a track. `PR#7` starts the
external drive's disk with the first ROM.

**The processor** is NCR's 65C02, without Rockwell's bit instructions (`BBR`, `BBS`, `RMB`, `SMB`), `WAI` and `STP`, whose op
codes do nothing here. So source for a IIc is `.cpu 65SC02`, or ca65's `.setcpu "65SC02"`: a launch refuses ca65's `"65C02"`,
which has the bit instructions.

**The mouse** is connected unless `controllerType` puts a `joystick` or a [`koalaPad`](KoalaPad.md) on its connector. A click on the display
captures the pointer, and Escape releases it. Programs reach it as they do the mouse card, in slot 4 with versions 255 and 0
and in slot 7 with 3 and 4.

**The serial ports.** What programs send to port 1 (`PR#1`) goes to `printer`, one of [the printers](Printers.md), or to
a file. Port 2 is for a modem, and what is sent there goes to a file.

**The 80/40 switch** above the keyboard is a setting of the built-in hardware's row in the Machine view, **80/40 switch down**. Programs read
it at `$C060`; it is up, for 80 columns, unless changed.

**The memory expansion card** (`memoryCard`) has 256 KB to 1 MB of RAM. The ROM of version 3 or 4 makes a disk of it in
slot 4, which ProDOS formats as `/RAM4` and DOS 3.3 takes over with `IN#4`. Once it has a system on it, Control-Open
Apple-Reset starts from it. The memory view's `card` bank shows its bytes. A reset leaves them, but restarting the machine
loses them.

**UniDisk 3.5 drives** (`uniDisks`, up to three, or as many as `uniDiskImages` names) are on the disk port, between the computer
and the external 5.25-inch drive. They take 400K or 800K disks as `.po`, `.2mg`, `.hdv`, `.img` or `.dsk` images, as `unidisk1` to
`unidisk3`, and answer in slot 5 with a ROM of version 0, 3 or 4, which starts from the first one when the built-in drive has no
disk. `PR#5` starts it too. Each has a controller that Apple's firmware talks to over the port's lines, and here it answers
SmartPort's calls without its own 65C02: a program that loads a routine into the drive, as some copy programs do, gets an error.

What the machine is built from, and how its documents were read, is in [Apple2cHardware.md](Apple2cHardware.md).

## The Apple IIc Plus

The IIc Plus (`"model": "iic-plus"`) is a [IIc](#the-apple-iic) with a 3.5-inch drive in the case and an accelerator that runs its
65C02 at 4 MHz. What the section above says of the mouse, the serial ports and the memory expansion card holds for it too, the mouse
being in slot 7. It has no 80/40 switch.

```json
{ "type": "retrocore", "request": "launch", "name": "Apple IIc Plus", "machine": "apple2", "model": "iic-plus", "disk35Images": ["system.2mg"] }
```

**Its ROM** is the SDK's build too, or the dumps `341-0625-a.256` and `341-0265-a.chr`, the character generator, from MAME's
`apple2cp` set, where the IIc's are looked for.

**Disks.** `disk35Images` names the 400K or 800K disks in the built-in drive and in up to two external Apple 3.5 Drives, which are
connected when the list has a place for them: `["system.2mg", null]` connects one, empty. `uniDisks` connects UniDisk 3.5
drives as on the IIc, and `disks` names the 5.25-inch disks in two external drives. `diskImage` goes in the first drive of
its size.

The ROM starts from the built-in drive, or else from the first external 3.5-inch drive, or else from the first 5.25-inch one, and
goes to BASIC when it finds no disk. The built-in drive is slot 5's drive 1. The first external one is its drive 2, and the
second, for ProDOS, slot 2's drive 1. The 5.25-inch drives are in slot 6.

**The accelerator** keeps what the processor reads in an 8 KB cache, and runs it at 4 MHz from there. For everything
else the processor waits for the machine's 1 MHz clock. After a program uses the disk or serial ports it runs at 1 MHz for 50 milliseconds, and
after the speaker or the paddles for 5, so that those work as they do on the others. A program can change which parts slow it, through the
firmware. A game that is too fast can be run with `"accelerator": false`, which starts the machine as Escape held down does, at 1 MHz.
**Reset** turns the accelerator on again, unless Escape is held down through it.

## Video and sound on demand

The video's scanner reads a byte of main and of auxiliary memory on every cycle, but nothing sees most of its reads. The
cells it has passed are captured when a switch is about to change, when a write is about to reach the text pages, or the
hi-res pages while hi-res is on, and when the picture or a snapshot is wanted, as [Running devices on demand](OnDemandDevices.md)
describes. A read of the floating bus works out the byte for its cycle. The speaker's clocks are counted, and sounded when
it moves or a block of samples is full; with a Mockingboard in and mixed in they are sounded one at a time, as its level can
change on any. The cards that run with the clock, other than slot 6's drives, are passed over together when there are none.

## Slots and cards

The IIc and IIc Plus have none of these.

| Slot | II and II Plus | IIe |
| --- | --- | --- |
| 0 | The language card or a firmware card, or empty (`slot0`) | Built in: the IIe's language card |
| 1, 2, 5 | Disk II controllers, the mouse card, ProFile cards, the 3.5 disk controller, a Super Serial Card, a Grappler+, SCSI cards or the Z80 SoftCard | The same as the II Plus |
| 3 | A Disk II controller, the mouse card, a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+, SCSI cards, the Videoterm or the Z80 SoftCard | The 80-column firmware |
| 4 | The Mockingboard, a Disk II controller, the mouse card, a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+, SCSI cards or the Z80 SoftCard | The same as the II Plus |
| 6 | The Disk II (`dos`, `diskController: "diskII"`, or with no `diskController`, `diskBootRom` or a floppy `diskImage`), a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+ or a SCSI card | The same as the II Plus |
| 7 | The Retrocore Block Controller (with no `dos`: `diskController: "blockController"`, or, with no `diskController` or `diskBootRom`, a `.po`, `.hdv`, `.2mg` or `.chd` `diskImage`), a Disk II, a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+ or a SCSI card | The same as the II Plus |

**The language card** is 16 KB of RAM at $D000-$FFFF, its first 4 KB in two banks, switched at $C080-$C08F. The II
Plus has one unless `slot0` says otherwise; DOS 3.3's System Master loads the other BASIC into it.

**A firmware card** holds the other model's BASIC and Monitor in 12 KB of ROM: Applesoft and the Autostart Monitor on
a II, Integer BASIC and the original Monitor on a II Plus. Any access to $C080 selects the card's ROM and $C081 the
board's, as DOS 3.3's FP and INT do, and RESET selects what the card's switch says: up (the card) for the Applesoft
card, down (the board) for the Integer card. The ROM is `firmwareCardRoms` when the launch gives it. Otherwise it
follows the board: when the board's ROMs are dumps, the card's are the other model's (`RETROCORE_IIPLUS_ROMS` or
`RETROCORE_II_ROMS`, or the other model's folder beside the board's, as `apple2-roms` lays them out, when it holds
the whole set); when they are the SDK's build, or no whole set is found, the card's are the SDK's build too.

DOS 3.3 ends its boot with two reads of $C081, to leave a language card reading ROM. On a firmware card the same reads
select the board's ROM, so a II with the Applesoft card boots a DOS 3.3 disk into its own Integer BASIC, and FP selects
the card.

**The Z80 SoftCard**, Microsoft's 1980 card, runs CP/M on any model, in any free slot (`Apple2Bus.InstallSoftCard`).
Its Z80 borrows the Apple's memory while the 6502 waits:

- **Switching.** A write anywhere in the card's `$Cn00-$CnFF` hands the bus to the Z80, and the Z80's write to `$En00`
  hands it back. Reads do nothing. The Z80 resumes where it stopped, and RESET turns the card off, so the Z80 starts
  from zero at the next switch.
- **Addresses.** Z80 `$0000-$AFFF` is the Apple's `$1000-$BFFF`; `$B000-$DFFF` is the Apple's `$D000-$FFFF` (ROM, or
  the language card); `$E000` is the I/O page and `$F000` page zero. On the IIe the Z80's accesses go through the
  memory switches, as the 6502's do.
- **Timing.** Two Z80 T-states to each Apple cycle, with no wait states. In each opcode fetch's refresh the waiting
  6502 reads once, at its next opcode's address, as the card lets it; `RefreshesHost` turns that off. A Z80 source
  line's cycle count is in Z80 T-states, as Zilog's timings give them (a `NOP` is 4), and so is a `CALL` or `RST`
  line's latest call: the T-states the Z80 runs, which stop while the 6502 has the bus. A 6502 `JSR` line's call and
  the machine's total are in Apple cycles, which go on while the Z80 has it. The instruction the Z80 goes on with when
  the 6502 gives it the bus back is at a boundary, though its opcode fetch began before WAIT held it: a breakpoint
  there stops, and its line counts that fetch's first T-state and the wait state as well. A 6502 instruction that
  starts beside the Z80 finishing its own is observed as any other, so a `JSR` there counts, and a run stops there
  for a breakpoint, a BASIC or Pascal stop, or a `BRK` with its exception filter on, before the instruction runs.
- **What it lacks.** The card has no ROM or RAM, and nothing decodes the Z80's `IN` and `OUT`. The DIP switches that
  wire the Apple's interrupts to the Z80 are left off, as CP/M expects.
- **CP/M's source.** `Roms/Apple2/SoftCard` has the boot sector and the BIOS of Microsoft's CP/M 2.20 and 2.20B, the 6502's
  half and the Z80's, which assemble to the disks' bytes ([the log](conversions/SoftCard.md)).
- **Switches.** In the Machine view, the card's row opens to two checkboxes: **Address translation** (on, as
  shipped) and **6502 refresh read** (on). The machine state saves them with the card.

CP/M boots from its own disk in slot 6, through the Disk II's firmware. Microsoft's 2.20 and 2.20B (44K) and
Datasoft's 2.23B (63K) all reach `A>`.

**Files on a CP/M disk image** are listed, copied out, added and deleted by the `retrocore` host's `--cpm` command:

```powershell
retrocore --cpm files cpm.dsk [--json]
retrocore --cpm extract cpm.dsk DUMP.ASM dump.asm [--text]
retrocore --cpm add cpm.dsk hello.com [NAME.TYP] [--text] [--overwrite]
retrocore --cpm delete cpm.dsk HELLO.COM
```

It takes a SoftCard's disk, the Apple II's or the [Apple III's](Apple3.md#the-softcard-), as a DOS-order image (`.dsk`
or `.do`); and a Kaypro II's or 4's (`.img`), an Altair's 8-inch disk or Minidisk with CP/M 2.2b's format, a standard 8-inch disk's
sectors, such as the IMSAI's (`.dsk`), and a TRS-80 Model 4's with Montezuma Micro's (changed in a JV3 or DMK image, and
read from the others). A file of a user other than 0 is `3:NAME.TYP`. CP/M keeps whole 128-byte records, so a file comes
out up to 127 bytes longer than it went in; `--text` stops at the text's end (`$1A`) and converts its line endings, each
way, and refuses to add text with a character that is not one byte (Latin-1). A read-only file, which the list marks
with `*`, is neither replaced nor deleted, as in CP/M. The command changes the file on disk, not an image a
running machine has inserted.

**The mouse card** goes in any free slot (`mouse`, or Add Card), one per machine. Its 256-byte firmware (`Mouse.rom.asm`)
is the SDK's own, not Apple's: it has the AppleMouse II's identification bytes ($38 at $Cn05, $18 at $Cn07, $01 and
$20 at $Cn0B-$Cn0C, $D6 at $CnFB) and its routines at the offsets in $Cn12-$Cn19 (`SetMouse`, `ServeMouse`, `ReadMouse`,
`ClearMouse`, `PositionMouse`, `ClampMouse`, `HomeMouse` and `InitializeMouse`: Apple's SETMOUSE ... INITMOUSE), which use the slot's screen holes as Apple documents. Each
routine hands the call to the card through its ports at $C080 plus 16 times the slot, as the Retrocore Block Controller does,
so it runs in any slot. Position starts clamped to 0-1023. Interrupts come as vertical blanking starts: every frame
with mode bit 3, and when the mouse moved or its button changed with bits 1 and 2. After `IN#n`, BASIC's `INPUT X,Y,B`
reads the position and the button (B 1 held, 2 pressed, 3 released, 4 up; negative when a key is waiting); after
`PR#n`, `PRINT CHR$(1)` turns it on and `CHR$(0)` off. In the debugger, a click on the display locks the pointer to it
until Escape, and a strip under the screen says which.

**Apple's mouse firmware** (341-0270-C) is an SDK source too, `Roms/Apple2/Mouse/MouseInterface.asm`, which assembles
byte-identically to the EPROM (`MouseInterfaceSourceTests`). The emulator doesn't run it: it is eight 256-byte banks
switched through $Cn00 by the card's 6821 PIA, passing bytes to a 68705 microcontroller that does the work. It is the
reference the emulator's firmware follows:

| | Apple's card | The emulator's |
| --- | --- | --- |
| Finding the slot | The mouse routines use X = $Cn and Y = $n0 as given; `ServeMouse` writes an RTS at $06 and calls it, so it works with the language card's RAM over the Monitor; BASIC's entries call the Monitor's `SaveRegisters::Return` (IORTS) | The same |
| BASIC input | Writes `+XXXXX,+YYYYY,+BB` into $0200 and returns a RETURN with X = $11, so nothing is echoed; with the mouse off, 0, 0 and B 1 | The same |
| BASIC output | A RETURN does nothing; any other character's low bit turns the mouse on or off, and mode bit 7 marks BASIC | The same |
| BASIC's registers | Keeps A, X and Y for output; input returns X = Y = $11; `ExpansionRomSlot` (MSLOT) is left at $Cn | Keeps Y for input too |
| `ReadMouse` with the mouse off | Changes nothing | The same |
| Pascal entries, $Cn0D-$Cn10 | Error 3, with carry set | The same |
| $Cn1A-$Cn1F | `ReadClampByte` (GetClamp, $Cn1A) reads a clamping bound's byte and `SetInterruptRate` (TimeData, $Cn1C) sets 50 or 60 Hz interrupts, as Apple's Mouse Technical Notes #7 and #2 document; `ShowCopyright` ($Cn1B) prints the copyright message, and `SetVblCounts`, `SetMouseOptions` and `StartTimer` ($Cn1D-$Cn1F) send commands the documents only name, each returning carry clear | Nothing, with carry clear as on Apple's card, keeping A, X and Y |
| Mouse routines' registers | X and Y as given; A not kept; `ServeMouse` returns X = $Cn, Y = $n0 | A, X and Y kept |
| `InitializeMouse` | Waits for vertical blanking; on the II and II Plus clears hi-res page 1 and leaves the display in text, lo-res, page 1 | Returns at once and leaves memory and the display alone |
| Screen holes $0678+n and $06F8+n, and `MouseMode`'s bits 5-7, the bank to return to (its upper nibble reads as the bank times 2) | Its own scratch space (bit 7 is also BASIC's mode) | Not used, but for bit 7 as BASIC's mode |
| Timing | Calls take hundreds of cycles, passing bytes to the microcontroller | About a hundred |

**The ProFile card** goes in any free slot (`proFiles`, or Add Card), as many as there are slots, each with Apple's
ProFile hard disk cabled to it. The ProFile takes a ProDOS-order image (`.po`, `.hdv` or `.chd`) of up to 65535 blocks,
inserted from the Drives view or the launch; the machine can write to it, and the changes stay in memory. The card's
256-byte firmware (`ProFile.rom.asm`) is the SDK's own, not Apple's: it is a ProDOS block device ($20, $00 and $03 at
$Cn01-$Cn05, its driver's offset at $CnFF), so ProDOS lists it and the startup scan boots it, from the highest slot
first. The firmware talks to the ProFile as Apple's SOS driver does on the Apple III: CMD and BSY handshakes, the
six-byte command, four status bytes and the block, a byte at a time through the card's ports at $C080 plus 16 times the
slot. `ProFileDrive` plays the ProFile's Z8 controller, shared with the [Apple III](Apple3.md#the-profile)'s card and the
Lisa's parallel port.

| Port | What it does |
| --- | --- |
| +0 | Write: a byte to the ProFile |
| +1 | Read: a byte from the ProFile |
| +2 | Read: bit 7 set while BSY is low (ready), bit 0 set when no ProFile answers |
| +3 | Write: clears a parity error (there are none) |
| +4, +5 | Any access: CMD low, CMD high |
| +6, +7 | Any access: the ProFile's reset on, off |
| +8, +9 | Read: the ProFile's size in blocks, for STATUS; Retrocore's own |

The first four are the Apple III card's. Its lines are an addressable latch in its $Cn00 page, which this card keeps for
its firmware, so they are ports here. Apple's ProFile gives its size only in its identification block ($FFFFFF, which
the drive answers), and reading that through the handshakes does not fit in 256 bytes beside the driver, so the card
reports it. FORMAT succeeds and does nothing. A boot that fails, as from a ProFile with no image, goes on with the
Autostart Monitor's startup scan from the next lower slot, as an empty Disk II drive does; with the II's original
Monitor, which has no scan, it stops. The emulated ProFile answers at once, with no seek or rotation time, and
keeps no block tags.

**The Videoterm** goes in slot 3 of a II or II Plus (`videoterm`, or Add Card): Videx's card with 80 columns by 24 rows
and lowercase letters. It has a 6845, 2 KB of memory of its own and version 2.4 of Videx's firmware, which the SDK has as
source, [`Videoterm/`](../src/Retrocore.Machines.Apple2/Roms/Videoterm/VideotermCard.asm), with the normal character set.
`PR#3` turns it on, and then the monitor shows it in place of the Apple's picture, as Videx's Soft Video Switch does: while
the Apple is in full text mode and annunciator 0 is on (`$C059`, which the firmware turns on). A program that shows graphics has the
Apple's own picture, and the card's comes back with the text. `PRINT CHR$(26);1` goes back to 40 columns, as
Control-Reset does on a II Plus.

- **Control-A** at the keyboard turns lowercase on, and off again; it is off at first, and letters are capitals. The II Plus's
  keyboard has only capitals, so the card comes with the wire from the shift key to push button 2 that the manual describes,
  and with lowercase on, letters arrive as they are typed. `@`, `]` and `^` are Shift-P, Shift-M and Shift-N on that keyboard,
  and the firmware takes them for those capitals then: turn lowercase off to type one.
- **Control-O** and **Control-N**, printed, start and end inverse characters, which come from a second character
  generator; Videx's inverse one is installed.
- Printing **Control-L** clears the screen, and **Control-^** (`CHR$(30)`), then the column and the row, each plus 32, moves
  the cursor.
- The firmware has entries for Apple Pascal and for the SoftCard's CP/M, which look for a card in slot 3 as they start. They haven't
  been tried with it here.

| Address | What it does |
| --- | --- |
| `$C0B0`, `$C0B1` | The 6845's address register, and the register it chooses. Address bits 2 and 3 choose which 512 bytes of the card's memory are at `$CC00` |
| `$C300`-`$C3FF` | The card's page |
| `$C800`-`$CBFF` | Its firmware, the last page of which is the card's page again |
| `$CC00`-`$CDFF` | 512 bytes of its memory |

The IIe, IIc and IIgs have 80 columns of their own, and don't take the card. The picture is taken once a frame, so a program
that changes the card's registers in the middle of one shows no split, and the flicker while the 6502 uses the card's memory
isn't drawn.

**The Super Serial Card** goes in any free slot (`superSerialCards`, or Add Card), as many as there are slots: Apple's
serial card for a printer, a modem or a terminal, with a 6551 and Apple's own firmware, built from the SDK's
[`SuperSerial/`](../src/Retrocore.Machines.Apple2/Roms/SuperSerial/SuperSerialCard.asm). What it sends goes to a file that
**Record** names, held until then, and it takes what the host **sends**. The firmware sends text as the Apple keeps it,
with bit 7 set; a `.txt` file has it clear, and a `.bin` file has the bytes as they were sent. With an ImageWriter on it
(`imageWriter`, or Add Card's **Printer** and then **ImageWriter**), `PR#1` prints, and Record names a `.pdf`, `.docx` or
`.txt` file for the pages ([Printers.md](Printers.md)). The printer's handshake holds the firmware up while it prints. Add
Card's **Printer** has the **ImageWriter II** too, the later printer with its four-color ribbon; the launch's
`imageWriter` is the first one only. The card's row has the printer's own settings too, printing at full speed and starting
pages at the perforation.

```json
"superSerialCards": [{ "slot": 1, "imageWriter": true }, { "slot": 2, "baud": 1200 }]
```

The card's switches are set for a `mode`. `printer` is the one for slot 1 and with an ImageWriter: 80 columns, not shown
on the screen, and a line feed after each carriage return. `communications` is the one for the other slots: 8 data bits, no
parity, and the card's interrupts connected. Both start at 9600 baud unless `baud` says otherwise, with 1 stop bit, or 2
at 110 baud and slower, as the manual has it. The card's row in the hardware list has the mode, the line feeds and the
interrupts as checkboxes. The interrupts change at once; the firmware reads the others when a program first uses the card
after a reset. Its commands start with Control-I in printer mode and Control-A in communications mode, as the manual has
them: `PRINT CHR$(9);"8B"` changes to 1200 baud, and Control-A T after `IN#2` is terminal mode.

| Port | What it does |
| --- | --- |
| +0, +4 | Read: both blocks of switches at once |
| +1, +5 | Read: SW1, the baud rate in bits 7-4 and the mode in bits 1-0; a switch that is on reads 0 |
| +2, +6 | Read: SW2, and Clear To Send in bit 0 |
| +8 to +B | The 6551's data, status, command and control registers |

The card gives up $C800-$CFFF at any access to $CFxx, not only $CFFF. Characters sent into it wait until it has read the
last one, but in communications mode its firmware, looking for a Control-S from the line while BASIC prints, keeps only
one other character that comes then. To send a program's lines into BASIC without losing any, turn that off first:
Control-A `X D` at the Apple's keyboard after `IN#2`. SW1-7 and SW2-7, which choose the pin for the carrier, are not
there, since what is on the line drives it either way. The switches of its Serial Interface Card emulations can be set
only by code that uses `Apple2SuperSerialCard`. Removing the card closes the file its output goes to, with the sheet that is
still in an ImageWriter.

**The Grappler+** goes in any free slot too (`grapplerCards`, or Add Card): Orange Micro's parallel printer card, whose
commands print the hi-res and text screens. With one of [the printers](Printers.md) on it, `mx80`, `fx80`, `jx80`, `fx850`,
`gemini10x`, `ml80`, `ml82a`, `ml83a`, `centronics779` or `dmp100`, the pages go to a file that **Record** names, as
PDF, Word or text:

```json
"grapplerCards": [{ "slot": 1, "printer": "fx80" }]
```

`"printer": "fx80"` in the launch itself does the same: it brings a Grappler+ in slot 1, or, with `grapplerCards`, goes on
the first card that names no `printer`. `printerSpeed`, `printerLayout`, `printerFonts`, `printerPaper` and `printerDensity` count for the printers on
every card the launch puts in. The Centronics and the DMP-100 print only text: the card has no pictures for
them. The DMP-100 feeds the paper after the card's carriage return and again after its line feed, so lines are twice as
far apart. `PRINT CHR$(9);"K";` leaves the line feeds out of what a program prints, but not out of the text screen that
the `S` commands print. Add Card lists each printer under **Printer**, and puts the card in with it. The card's row has three checkboxes for its printer, for full speed,
for Word documents as printed and for pages that start at the perforation.

A card's `printer` can also be only a kind of printer, with nothing connected: the file then has the characters, the
printer's own commands and the columns of dots, as a printer would get them. The card's switches 2 to 4 choose the kind,
whose graphics commands it sends: `epson` (the default, and what a connected Epson has), `cItoh` (and the NEC 8023),
`star` (which a connected Gemini-10X has), `anadex`, `okidata` (which a connected Microline has), `appleDotMatrix`,
`okidata84`, or `transparent`, which passes everything on, for a letter quality printer. `sevenBits` is switch 1, which
holds bit 7 of the data low. The card's row in the hardware list has the four switches as checkboxes. The pictures for
an Okidata need Oki's Step II graphics, which the Microlines here don't have, so they print text but no pictures of the
screen.

`PR#1` prints, and a command is Control-I, a number if it takes one, and a letter: `PRINT CHR$(9);"80N"` sets lines of 80
characters, and `PRINT CHR$(9);"GD"` prints the hi-res screen at double size. The firmware is the SDK's own, in
[`Grappler/`](../src/Retrocore.Machines.Apple2/Roms/Grappler/GrapplerCard.asm), written from the card's
User's Guide; its header lists the commands. `rom` names a 4 KB dump of Orange Micro's to run instead.

| Access | What it does |
| --- | --- |
| Read +0 to +7 | The interrupt in bit 7, switches 2 to 4 in bits 6-4 (1 is off), and the printer's busy, paper out, select and acknowledge in bits 3-0 |
| Write +0, +4 | Prints the byte; +4 also asks for an interrupt when the printer acknowledges it |
| Write +1 | Selects the ROM's second 2 KB at $C800; reading the card's page selects the first |
| Write +2 | Ends the interrupt |

What the SDK's firmware prints was compared with what Orange Micro's do: with version 3.2 for every kind of
printer, and with 1.1 for text and the C.Itoh. `Apple2GrapplerTests` repeats the comparisons that come out the same. It
differs from 3.2 in these ways:

- A picture that starts at the left edge has no blank line before it, and one as wide as the paper starts at the edge
  instead of 5 characters in. On the Okidatas and the Star its place across the paper differs a little, and the
  Anadex's has 32 bands of dots at normal size, without the original's extra one. `M`'s starts at column 20, as the guide
  says.
- `e`, the double hi-res screen, prints each line of dots once on an Epson or a Star, at the shape and place of the hi-res
  screen, where the original's is twice as high and starts 5 spaces in. The dots are as close as those printers put
  them, so `E` does nothing more there, nor with `*`.
- `D` and `R` do nothing with `S` on every printer, also on the NEC and the ProWriter, where the guide allows them. `M` does
  nothing with `e`.
- On an Apple II or II Plus, which has no double hi-res screen, `e` prints the usual one for BASIC. For Pascal and CP/M the
  firmware takes the machine to be a IIe, so there `e` and `8S` print each byte of the screen twice.
- BASIC's commas past column 40 go to the next column, where the original drops them.
- A line that ends by itself starts the next without a stray space, and the left margin follows a picture at once.
- The carriage return and line feed that end a line have bit 7 clear, also after `H`.
- `V` prints the SDK's name for the firmware, and version 3.2's undocumented `Z` does nothing.

**The Apple II SCSI Card** goes in any free slot (`scsiCards`; not 3 on a IIe), as many as there are slots: Apple's own card, with an
NCR 5380, 8 KB of memory and Apple's 16 KB firmware, and the hard disks on its SCSI bus. The firmware is Apple's
revision C, which the SDK has as source, [`Scsi/`](../src/Retrocore.Machines.Apple2/Roms/Scsi/ScsiProDos.asm): it builds to the
bytes of Apple's ROM, 341-0437-A, and a breakpoint in it stops there. `rom` names a dump to run in its place.

```json
"scsiCards": [{ "slot": 7, "disks": ["hard.hda", null] }]
```

`disks` has up to seven images, for the SCSI IDs from 6 down; a card has two places at least, and a `null` or a missing
one is empty. An image is the whole disk, its 512-byte blocks from block 0 (`.hda`, `.img`, `.hdv` or `.po`), or a
[CHD](DiskImages.md#chd-images) of them. **New Blank Image...** on a disk's row makes an empty one. Put a disk in before
the power comes on: the firmware finds all the disks at once, and then looks for no others, even after a reset.
**Add Card** puts the card in too, with two empty places, and **Remove Card** takes it out.

- **Starting.** The machine starts from the first disk there is, from ID 6 down: from the highest slot at the startup scan
  on an enhanced IIe and a IIgs, and by `PR#7` on the others, whose scan passes by a SmartPort. From a blank disk there it goes on
  with the scan at the next lower slot, or for `PR#7` to BASIC, whose first new line scrolls the firmware's `SCSI BOOT ERR`
  off the top of the screen at once; the card's next disk isn't tried.
- **Volumes.** A disk whose block 0 doesn't start with `ER` is one ProDOS volume. Otherwise the firmware follows Apple's
  partition map from block 1 and takes the ProDOS partitions in the order of the map; other types are passed by. A disk with a
  map and no ProDOS partition shows as one volume, map and all, so don't format it from ProDOS. ProDOS
  has two for a slot, and two more of slot 5's as slot 2's when that has no disk card; ProDOS 2.4 gives the others
  the numbers of free slots. The firmware keeps track of seven volumes.
- **Apple's programs.** The Apple II SCSI Card Utilities, the disk that came with the card, partition and test the
  disks. Version 2.0, the later High-Speed SCSI Card's, asks for that card instead.
- **GS/OS** needs the files SCSI.MANAGER and SCSIHD.DRIVER in SYSTEM/DRIVERS of the disk it starts from, which its
  Installer adds. It takes the same two kinds of disk.

| Port | What it does |
| --- | --- |
| +0 to +7 | The 5380's registers |
| +8 | A byte of data with the 5380's DACK |
| +9 | Read: the switches, one bit for the card's SCSI ID, 7 |
| +A | Write: the banks: bits 0-3 the 1 KB of the ROM at $CC00-$CFFF, bits 4-6 the 1 KB of the memory at $C800-$CBFF |
| +B | Any access: resets the 5380 |
| +E | Read: DRQ in bit 7 |

The slot's page shows the ROM's first 256 bytes, or while bit 3 of the bank is set those of its second half. The disks
are the ones the [Macintosh](Macintosh.md#scsi-hard-disks) has, and answer at once, with no seek or rotation time. The
card is built from its schematic and from what the firmware does with it; the DMA of the later High-Speed SCSI Card isn't
part of it, and a machine with the card can't be captured yet.

**The Retrocore Block Controller** (formerly slot 7's block storage) is Retrocore's own ProDOS block device card,
which a launch's `.po`, `.hdv`, `.2mg` or `.chd` `diskImage` installs in slot 7 (unless `diskController: "diskII"`, or
`diskBootRom` with no `diskController`, asks for the Disk II; `blockController` is its `diskController` value, its
device's id and its saved card). `diskController: "blockController"` with no `diskImage` (and no `dos`) installs it
with its slot empty, for a disk to go in later, as `diskII` does the Disk II. Its 256-byte
firmware (`BlockController.rom.asm`) is a ProDOS block device ($20, $00, $03 and $3C at $C701-$C707, its driver's offset at $C7FF) that reads and writes
whole blocks through three ports: reading $C0F0 performs the command in ProDOS's mailbox at $42-$47 and returns its
error, and $C0F1-$C0F2 give the disk's size in blocks, at most 65535. Its disk goes in and comes out while the machine
runs, from the Drives view (Retrocore Desktop asks to stop the machine first), a saved machine, the recovery journal or the history, as a ProFile's
does: each command finds the slot as it is then. With no disk, every command for drive 1 answers $2F, device off-line
(ProDOS Technical Note #21's error for a drive with no disk in it), and the block count is 0; drive 2 is never there
($28). A boot with no disk goes on with the Monitor's startup scan from slot 6, as a ProFile's does, rather than run what
its failed read left at $0801: it checks the first read, of block 0. A write to a locked disk answers $2B, write protected, at once. The capability byte at
$C7FE says whether the device writes and follows the lock at once too. ProDOS reads that byte as it starts, to install
the driver from its read and status bits; neither its Technical Reference Manual (6.3.1) nor Technical Note #21 has it
read the byte again or use the write bit, so a lock changed while ProDOS runs takes effect at its next write, not its
next start. STATUS reports only the size, as before: the manual does not say that STATUS reports write protection, and
ProDOS learns of it from the write's error. The byte's removable bit stays clear, as the ProFile card's does, for the
same reason.

**The 3.5 disk controller** goes in any free slot (`disk35`, or Add Card), one per machine, and emulates the host-side
SmartPort and ProDOS behavior of Apple's Apple II 3.5 Disk Controller Card (1991, the "SuperDrive card") with two
SuperDrives, `disk35d1` and `disk35d2`, which take 400K and 800K Apple disks and 720K and 1440K MFM disks as `.po`,
`.2mg` (ProDOS order; a locked image is write-protected), `.hdv`, `.img` or 3.5-inch `.dsk` images. `disk35Images` puts
disks in them. `PR#n` or the startup scan boots drive 1, as Apple's card does, so `"disk35": 5` with ProDOS's 800K disk
starts ProDOS, which finds both drives as slot 5's. Its 256-byte firmware (`Disk35.rom.asm`) is the SDK's own: it has
the card's identification ($20, $00, $03 and $00 at $Cn01-$Cn07, $C0 at $CnFB, $BF at $CnFE) and its entries at the
same places (boot at $Cn00, ProDOS at $Cn1C, SmartPort at $Cn1F), and hands each call to the card through its ports at
$C080 plus 16 times the slot, as the mouse card does. Writes change the disks in memory until saved from the Drives
view ([Devices.md](Devices.md)).

**Apple's card's EPROM** (341-0438-A, 32 KB) is an SDK source too, `Roms/Apple2/Disk35/Disk35Controller.asm`, which assembles
byte-identically to the chip (`Apple2Disk35Tests`). `disk35Mode` picks what `disk35` puts in the slot: `simple`, the
default, the card above with its own 256-byte slot ROM; or `hardware`, this EPROM, built from its source, on an emulated
card ([below](#apples-card-in-full)).
The card is two computers: its own 65C02 at 2 MHz with 32 KB of RAM drives a SWIM through its I/O page at $0A00, and
copies the host's code out of the EPROM into the RAM the Apple II sees at $Cn00, $C800-$CBFF (one of 16 banks, latched
through $C080+$n0) and $CC00-$CFFF. The host spins on branches in its slot page whose offsets the card rewrites when it
is ready, and passes each call through the card's page zero. The parts:

| File | ROM | What it is |
| --- | --- | --- |
| `Disk35Host.asm` | $8100-$87FF | The host's slot page, its call, boot and transfer code at $CA00-$CFFF, with 65816 paths for the IIgs |
| `Disk35Diagnostics.asm` | $8800-$8EFF | The diagnostics, which three Control-Ds at boot or `Cn0DG` start |
| `Disk35SelfTest.asm` | $8F00-$99FF | The card's start-up self-test of its EPROM, SWIM and RAM, and the diagnostics' card side |
| `Disk35Card.asm`, `Disk35ZeroPage.asm` | $D000-$FFFF, $8000 | The card's firmware: the commands, the drives, GCR and MFM tracks, the track cache and the SmartPort bus for a UniDisk 3.5 |

It is the reference the `simple` card follows:

| | Apple's card, and `hardware` | `simple` |
| --- | --- | --- |
| Drives | Two Apple 3.5 Drives or SuperDrives, and UniDisk 3.5s on its SmartPort bus, up to four units | Two SuperDrives, always units 1 and 2 |
| Parameter counts, bad commands | The host checks each command's count ($04) and refuses $0C and up ($01) | The same |
| ProDOS | Unit numbers in its slot are units 1-2, in slot 2 units 3-4, elsewhere 5-6; STATUS gives the block count in X and Y and $2B for a write-protected disk; errors other than 0, $2B, $28 and $2F become $27, and $11 becomes $28 | The same |
| Unit 0's STATUS | Code 0: the unit count, 0, then $01 $00 $00 $01 $00 $00; code 1: "APPLE UNIVERSAL 3.5 CONTROLLER" | The same |
| A drive's STATUS | Code 0: $E8, +$10 with a disk, +$04 write-protected or with no disk, +$01 a disk put in or taken out (extended calls only), and the block count; code 3: the DIB, length 8 and "DISK 3.5HD" (an FDHD's), type $01, subtype $C1, version $1010; code 5: the last call's details; others $21 | The same, with code 5 all zero |
| A changed disk | The first extended call after a disk goes in or comes out returns $2E, but STATUS, which reports it in its status byte; standard calls take the change | The same |
| CONTROL | 0 forgets the disk, 4 ejects, 9 and $0A set a format's sides and interleave, $0C-$13 reach into the card's RAM and run code there; a list of $400 bytes or more is $22 | 0 and 4 the same; 9 and $0A checked and ignored; $0C-$13 checked and ignored but $12 (run code), which is $21 |
| FORMAT | Writes and verifies every track, 800K or 1440K by the drive and disk; a failed format ejects the disk | Clears every block |
| X and Y after a failed read | READBLOCK and ProDOS's read leave Y = $02 | 0 |
| Block numbers | READBLOCK and WRITEBLOCK leave out the third byte, so block 65,536 is block 0 | Past the end, $2D |
| READ and WRITE ($08, $09) | A tagged 524-byte block of a 400K disk or an 800K one with 4:1 interleave, $27 on others and at first on a disk not read yet; READ writes to the disk, and a WRITE can overwrite the host's code ([Disk35.md](conversions/Disk35.md)) | A tagged block of any GCR disk, with tags read as zero and not kept |
| Commands $0A and $0B | Choose a format from up to four bytes in the buffer; list the formats a drive can write | $0A checks the bytes as Apple's does and formats every disk as its own kind; $0B is $21 |
| OPEN, CLOSE | $01 | The same |
| Boot | Unit 1's block 0 at $0800; it runs at $0801 with X = $n0 if it starts with $01 and a nonzero byte; otherwise the next slot when the scan brought it, or UNABLE TO BOOT and BASIC | The same |
| Timing | A block from a new track takes a revolution, about 100-150 ms; one cached from the same track, none | Every call at once |
| Diagnostics, $CnFB-$CnFF before the card is ready, the IIgs paths | Present | Not modeled: `Cn0DG` returns |

`Apple2SuperDriveTests.BothCardsAnswerCallsAlike` runs the same calls on both cards and lists every one they answer
differently.

### Apple's card in full

`"disk35Mode": "hardware"`, or Add Card's "3.5 disk controller, Apple's firmware", puts in `Apple2SuperDriveCard`, one
3.5 controller of either kind per machine. It needs no ROM dump. The card's 65C02 runs at two cycles to each of the
host's, and drives a SWIM (`Swim`: the IWM and the ISM) and two SuperDrives (`SonyDrive`), whose tracks are made from
the disk's blocks and read back into them. A disk turns, seeks and formats as fast as it did in the machine's time; as
with any drive, [Fast disk speed](Devices.md#media-speed), the default, runs the machine flat out meanwhile. FORMAT
writes and verifies every track.

- **Memory.** The card's 65C02 sees 32 KB of RAM at $0000, the SWIM at $0A00, the head select at $0A40 and $0A41, the
  light at $0A80 and $0A81, and the EPROM at $8000. The host sees $7B00-$7BFF of it, read-only, at $Cn00; one 1 KB bank
  of $0000-$3FFF at $C800, bank b latched by any access to $C080 plus 16 times the slot plus b; and $7C00-$7FFF at
  $CC00. An access to the card's $Cn page takes the $C800 space, and one to $CFFF gives it up.
- **Reset** restarts the 65C02 and the SWIM and leaves the RAM, so the firmware finishes an eject a reset cut short and
  keeps its units.
- **Diagnostics.** `Cn0DG` in the Monitor runs Apple's diagnostics. On a II or II Plus so do three Control-Ds as the
  card boots; on a IIe the firmware looks for a key held down, which the emulated $C010 does not report.
- **Debugging.** The 65C02 is a thread, "3.5 controller 65C02", in the firmware's source: breakpoints there stop the
  machine, and steps go by the card's instructions. Its memory is the bank `disk35`. The debugger writes its RAM, not
  the SWIM's page or the EPROM.
- **Formats.** An image keeps its size whatever kind its disk is formatted as. A format in the other encoding, GCR or
  MFM, writes tracks that stay until the disk is taken out, and the image keeps its blocks. An 800K disk formatted as
  400K has the blocks of its first side cleared, and a 400K one cannot be formatted as 800K.
- **Not there:** UniDisk 3.5s on the card's SmartPort bus, each of which has a processor of its own. The
  firmware's IIgs paths ($C036's speed, `[dp],Y` transfers) are tested only by ProDOS 8 starting, saving and running a
  program on an Apple IIgs with ROM 01 and 03 (`Apple2gsSlotTests`), not one by one.

The Retrocore activity bar's **Machine** view lists each model's slots, and **Add Card** puts a card in a free one; [Devices.md](Devices.md)
describes the view and its requests. Each launch configuration remembers the cards and disks it last ran with.

## ROMs

The IIe's ROMs, and those of its Disk II cards, come from [the ROM library](Roms.md), unless the launch's `roms` is one
of the three below or it has a `romDirectory`.

The other models' ROMs are their chip dumps or the SDK's build of the same chips, byte-identical to them wherever a program
can read, by [the machines' common rule](Development.md#roms-dumps-or-the-sdks-build). The launch's `roms` option is
`auto` (their default), `sdk` or `dumps`:

- `sdk` builds the ROMs from the SDK's sources, whatever dumps there are.
- Otherwise `romDirectory`, else the model's variable, names a folder that must hold the model's dumps.
- Without either, the model's folder in the cache (`RETROCORE_CACHE`, else `%USERPROFILE%\Retrocore`) is used when the
  model's whole set loads from it. A missing or wrong-sized chip falls back to the SDK's build under `auto`, so
  `apple2-roms` can hold some models' sets and not others; `dumps` refuses the launch instead.

| Model | Variable | Folder in the cache | Chips |
| --- | --- | --- | --- |
| II | `RETROCORE_II_ROMS` | `apple2-roms\APPLE II` | Integer BASIC 341-0001 to 341-0003 and the original Monitor 341-0004; the 7341-0036 character generator and the Autostart Monitor 341-0020 come from an `APPLE II+` folder beside them when they are not there |
| II Plus | `RETROCORE_IIPLUS_ROMS` | `apple2-roms\APPLE II+` | Applesoft 341-0011 to 341-0015, the Autostart Monitor 341-0020 and the 7341-0036 character generator |
| IIe, with one of these three options | `RETROCORE_IIE_ROMS` | `apple2-roms\APPLE IIe` | The CD and EF system ROMs and the video ROM, original or enhanced, side by side |
| IIc, IIc Plus | `RETROCORE_IIC_ROMS` | `apple2c-roms\extract` | [MAME's sets](#the-apple-iic): the 341-0265-A video ROM and one of the IIc's four system ROMs, or [the IIc Plus's](#the-apple-iic-plus). At $C000-$C0FF of the IIc's first bank, which no program can read, the dumps have Apple's copyright text and the build zeros |

Programmer's Aid #1 in the II's D0 socket is the dump (341-0016) in the II's dumps' folder when the board's ROMs are
dumps and it is there, and otherwise the SDK's build; one that is the wrong size or cannot be read refuses the launch
from a folder `romDirectory` or `RETROCORE_II_ROMS` names, and is passed over for the build in the cache's.
`basicSource` chooses the Applesoft source the SDK's build assembles, so it applies only when the ROMs are the SDK's
build.

## The ROM sources

The sources are in [`Roms`](../src/Retrocore.Machines.Apple2/Roms). Each assembles byte-identically to its chips, and
the tests pin every build by digest.

| Source | Builds |
| --- | --- |
| [`Monitor.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Monitor.asm) | `MONITOR` 0: the II's original Monitor (341-0004); 1: the Autostart Monitor (341-0020); 2, the default: the IIe's, with `ENHANCED` choosing the model; 3: the IIc's, with `ROM_VERSION` choosing the ROM by its byte at `$FBBF`: `$FF` (the default), 0, 3, 4, or 5 for the IIc Plus |
| [`Apple2gsMonitor.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMonitor.asm) | The [Apple IIgs](AppleIIgs.md#the-monitor)'s Monitor, `$F800`-`$FFFF` of bank `$FF`: `ROM_VERSION` 0, 1 (the default) or 3 |
| [`Apple2gsFirmware.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFirmware.asm) | The [Apple IIgs](AppleIIgs.md#the-80-column-firmware)'s 80-column firmware, `$C300`-`$C3FF` and `$C800`-`$CFFF` of bank `$FF`: `ROM_VERSION` as the Monitor's |
| [`Apple2gsFunctions.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFunctions.asm) | The functions that the [Apple IIgs](AppleIIgs.md#the-monitor)'s Monitor calls, and the firmware around them, `$86BB`-`$C0FF` of ROM 01's bank `$FF` or `$7600`-`$C0FF` of ROM 03's: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsSamples.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSamples.asm) | The sound of the [Apple IIgs](AppleIIgs.md#the-monitor)'s credits, `$1000`-`$3BFF` of ROM 03's bank `$FF` |
| [`Apple2gsSerial.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSerial.asm) | The [Apple IIgs](AppleIIgs.md#the-serial-firmware)'s serial ports' firmware, `$4800`-`$55FF` of ROM 01's bank `$FF` or `$0000`-`$0F12` of ROM 03's, and `$C100`-`$C2FF`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsDisk35.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDisk35.asm) | The [Apple IIgs](AppleIIgs.md#the-35-inch-disk-firmware)'s 3.5-inch disk firmware, `$5600`-`$653F` of ROM 01's bank `$FF` or `$3C00`-`$55FF` of ROM 03's: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsSmartPort.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSmartPort.asm) | The [Apple IIgs](AppleIIgs.md#the-smartport-firmware)'s SmartPort firmware, `$6540`-`$713F` of ROM 01's bank `$FF` or `$5600`-`$63FF` of ROM 03's: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsSelfTest.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSelfTest.asm) | The [Apple IIgs](AppleIIgs.md#the-self-test)'s self-test, `$7140`-`$7FFF` of ROM 01's bank `$FF` or `$6400`-`$75FF` of ROM 03's: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsMemory.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMemory.asm) | The [Apple IIgs](AppleIIgs.md#the-memory-manager)'s Memory Manager, RAM disk and Memory Peeker, `$0000`-`$1BFF` of ROM 01's bank `$FF` or `$0000`-`$1AE6` of ROM 03's bank `$FC`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsToolbox.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolbox.asm) | The [Apple IIgs](AppleIIgs.md#the-toolbox-in-bank-fe)'s Toolbox in bank `$FE`: the Tool Locator, QuickDraw II, and the Desk, Event, Miscellaneous, Integer Math and Text tools, with SANE in ROM 01's: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsAppleTalk.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAppleTalk.asm) | The [Apple IIgs](AppleIIgs.md#appletalk)'s AppleTalk code, `$1C00`-`$3DFF` of ROM 01's bank `$FF` or `$D8F0`-`$FFFF` of ROM 03's bank `$FD`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsSound.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSound.asm) | The [Apple IIgs](AppleIIgs.md#the-sound-tools)'s sound tools, `$3E00`-`$47FF` of ROM 01's bank `$FF` or `$CB53`-`$D6B1` of ROM 03's bank `$FC`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsAdb.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAdb.asm) | The [Apple IIgs](AppleIIgs.md#the-apple-desktop-bus-tools)'s Apple Desktop Bus tools, `$8000`-`$86BA` of ROM 01's bank `$FF` or `$D6B2`-`$DBDE` of ROM 03's bank `$FC`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsSlots.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSlots.asm) | The [Apple IIgs](AppleIIgs.md#the-slots-pages)'s ROM pages of slots 4 to 7, `$C400`-`$C7FF` of bank `$FF`: `ROM_VERSION` 1 (the default) or 3 |
| [`Apple2gsLineEdit.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsLineEdit.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s LineEdit, `$4765`-`$6655` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsDialogManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDialogManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Dialog Manager, `$6656`-`$9381` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsScrapManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScrapManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Scrap Manager, `$9382`-`$9E1D` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsFontManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFontManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Font Manager, `$9E1E`-`$CB52` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsListManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsListManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s List Manager, `$E701`-`$FAEA` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsWindowManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsWindowManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Window Manager, `$0000`-`$5549` of bank `$FD`: `ROM_VERSION` 3 only |
| [`Apple2gsMenuManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMenuManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Menu Manager, `$554A`-`$901F` of bank `$FD`: `ROM_VERSION` 3 only |
| [`Apple2gsControlManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsControlManager.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Control Manager, `$9020`-`$BFB4` of bank `$FD`: `ROM_VERSION` 3 only |
| [`Apple2gsSane.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSane.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s SANE, `$1AE7`-`$4764` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsScheduler.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScheduler.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s Scheduler, system font and system patches, `$DBDF`-`$E700` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsToolCalls.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolCalls.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s function table of QuickDraw II and calls for resources of code and for the interrupts' state, `$FAEB`-`$FF81` of bank `$FC`: `ROM_VERSION` 3 only |
| [`Apple2gsToolLocator.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolLocator.asm) | The [Apple IIgs](AppleIIgs.md#rom-03s-tool-sets)'s rest of the Tool Locator, and the ROM's resources, `$BFB5`-`$D8EF` of bank `$FD`: `ROM_VERSION` 3 only |
| [`Apple2gsMicrocontroller.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMicrocontroller.asm) | The firmware of the [Apple IIgs](AppleIIgs.md#the-keyboard-microcontroller)'s keyboard microcontroller: `ROM_VERSION` 1 (the default), the 341S0345 of ROMs 00 and 01, or 3, the 341S0632-2 of ROM 03 |
| [`IntegerBasic.asm`](../src/Retrocore.Machines.Apple2/Roms/IntegerBasic/IntegerBasic.asm) | The II's Integer BASIC ROM, $E000-$F7FF (341-0001 to 341-0003), with the floating point, the Mini-Assembler and SWEET16; `FORFIX` 1 for the 1983 DOS 3.3 System Master's INTBASIC, which fixes FOR to shift both bytes of an enclosing loop's token address (the ROM shifts the low byte twice) |
| [`ProgrammersAid.asm`](../src/Retrocore.Machines.Apple2/Roms/ProgrammersAid/ProgrammersAid.asm) | Programmer's Aid #1, $D000-$D7FF (341-0016), the II's D0-socket ROM of Integer BASIC utilities: hi-res graphics, renumber and append, relocate, tape verify, a RAM test and music; `RAMTESTFIX` 1 for the 1983 DOS 3.3 System Master's INTBASIC, whose RAM test prints the bad byte where the chip jumps to $02CB |
| [`AppleSoft.asm`](../src/Retrocore.Machines.Apple2/Roms/AppleSoft/AppleSoft.asm) and its modules | Applesoft II, fully documented in Retrocore's native assembly; shared interpreter and floating-point routines are in [`Microsoft6502Basic`](../src/Retrocore.Basic/Roms/Microsoft6502Basic). `APLPLS` 1 selects the II Plus (341-0011 to 341-0015), whose Applesoft differs from the original IIe only in its last byte; `ENHNCD` selects the enhanced IIe, `APPLE2GS` with it the [Apple IIgs](AppleIIgs.md#applesoft), and `APPLE2C` with it the IIc, 1 for its first ROM, 2 for the three after it and 3 for the IIc Plus. The launch option `basicSource: "macro10"` selects the retained [`applesoft.mac`](../src/Retrocore.Machines.Apple2/Roms/AppleSoft/applesoft.mac) overlay and Microsoft's original source for ROM assembly and debugger mapping. |
| [`CharacterGenerator.asm`](../src/Retrocore.Machines.Apple2/Roms/System/CharacterGenerator.asm) | `IIBOARD` 1: the II and II Plus's 7341-0036; `IIGS` 1: the Apple IIgs's 344S0047, with eight languages' fonts; else the IIe's video ROM, with `ENHANCED` |
| [`Firmware.Original.asm`, `Firmware.Enhanced.asm`](../src/Retrocore.Machines.Apple2/Roms/System) | The IIe's internal firmware, $C100-$CFFF |
| [`Apple2cFirmware.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2cFirmware.asm) | The firmware of the IIc and the IIc Plus, $C100-$CFFF: the serial ports, the 40 and 80-column video firmware, the mouse, the disk's start, the interrupts, and in the later ROMs the mini-assembler, the Monitor's step and trace, and the entries of SmartPort and the memory card. `ROM_VERSION` is the ROM's byte at $FBBF: `$FF` (the default), 0, 3, 4, or 5 for the IIc Plus. From 0 on the ROM has two banks, and this is the first one's |
| [`Apple2cSecondBank.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2cSecondBank.asm) | The second bank of the IIc's ROMs 0 (the default), 3 and 4 and the IIc Plus's, 5, $C100-$FFFF: the interrupts of the mouse and the serial ports, the serial ports' commands, SmartPort for the UniDisk 3.5, the self-test, and AppleTalk in ROM 0 or the memory expansion card as a disk in the others. The IIc Plus's also has the drivers for its 3.5-inch and 5.25-inch drives, the accelerator's calls and a test of the ROM |
| [`BlockController.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/BlockController.rom.asm) | The Retrocore Block Controller's firmware, $C700-$C7FF |
| [`Mouse.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/Mouse.rom.asm) | The emulated mouse card's firmware, $Cn00-$CnFF in any slot |
| [`ProFile.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/ProFile.rom.asm) | The emulated ProFile card's firmware, $Cn00-$CnFF in any slot |
| [`Disk35.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/Disk35.rom.asm) | The emulated 3.5 disk controller's firmware, $Cn00-$CnFF in any slot |
| [`Disk35/Disk35Controller.asm`](../src/Retrocore.Machines.Apple2/Roms/Disk35/Disk35Controller.asm) | Apple's Apple II 3.5 Disk Controller Card EPROM (341-0438-A, 32 KB): the host's slot page and $CA00-$CFFF code, the diagnostics, the card's start-up self-test and its 65C02 firmware |
| [`SuperSerial/SuperSerialCard.asm`](../src/Retrocore.Machines.Apple2/Roms/SuperSerial/SuperSerialCard.asm) | The Super Serial Card's ROM (341-0065-A, 2 KB), which the emulated card runs: $C800-$CEFF, shared with other cards, and $Cn00-$CnFF in any slot |
| [`Grappler/GrapplerCard.asm`](../src/Retrocore.Machines.Apple2/Roms/Grappler/GrapplerCard.asm), [`Grappler/GrapplerBank2.asm`](../src/Retrocore.Machines.Apple2/Roms/Grappler/GrapplerBank2.asm) | The SDK's own firmware for the Grappler+ (4 KB), two banks that both run at $C800-$CFFF; the first 256 bytes are also $Cn00-$CnFF in any slot |
| [`Scsi/`](../src/Retrocore.Machines.Apple2/Roms/Scsi) | The Apple II SCSI Card's ROM, revision C (341-0437-A, 16 KB), which the emulated card runs: sixteen banks of 1 KB that all run at $CC00-$CFFF, a file each but for the two that are the same, `ScsiProDos.asm`; its first 256 bytes are also $Cn00-$CnFF in any slot |
| [`Videoterm/VideotermCard.asm`](../src/Retrocore.Machines.Apple2/Roms/Videoterm/VideotermCard.asm), [`Videoterm/VideotermCharacters.asm`](../src/Retrocore.Machines.Apple2/Roms/Videoterm/VideotermCharacters.asm) | The Videoterm's firmware, version 2.4 for 60 hertz (1 KB), which the emulated card runs: $C800-$CAFF, and the card's page, $C300-$C3FF, which is also at $CB00. And its normal character generator (2 KB) |

Each of the emulated cards' firmware debugs at its source: a breakpoint in it stops there, and the call stack shows its
lines. The mouse, ProFile and 3.5 controller cards' firmware reaches nothing inside itself by an absolute address, so
the same bytes work in any slot, and the debugger maps the source to whichever slot holds the card, its labels (such
as `SetMouse`, `ProFileDriver` or `SmartPortEntry`, and a historical name such as `SETMOUSE`) resolving to that slot's
page. Apple's 3.5 controller EPROM runs only on `Apple2SuperDriveCard`, on its own processor.

Names follow Apple's listings where Apple published them: the Apple II Reference Manual of 1978
([archive.org](https://archive.org/details/Apple_II_Redbook)) for the original Monitor, the Mini-Assembler, SWEET16
and the floating point, and of 1979 ([archive.org](https://archive.org/details/Apple_II_Reference_Manual_1979_Apple))
for the Autostart Monitor. Apple did not publish Integer BASIC's; its names follow Paul R. Santa-Maria's. Programmer's
Aid's follow the listings in its manual of 1978 ([archive.org](https://archive.org/details/programmers-aid-1)).

The DOS 3.3 System Masters' FPBASIC and INTBASIC, the BASIC that HELLO loads into a language card, build from these
sources too: the 1980 masters' are the II Plus's and II's $D000-$FFFF with the Autostart Monitor, and the 1983
master's are $D000-$F7FF, with the IIe's Applesoft and `FORFIX`'s Integer BASIC. The first 2 KB of INTBASIC
($D000-$D7FF) is Programmer's Aid #1, the chip's in 1980 and `RAMTESTFIX`'s in 1983, and $D800-$DFFF holds leftover
Applesoft ROM bytes from the image Apple built it from. `SystemMasterBasicTests` compares them.

### ROMs with symbols and no source

The debugger and the editor work with a ROM whose source is not there, from its **symbol file**. They are in
[`System/Symbols`](../src/Retrocore.Machines.Apple2/Roms/System/Symbols): the IIe's Monitor, internal firmware and
Applesoft, for both models; the II's two Monitors, Integer BASIC and Programmer's Aid #1; the II Plus's Applesoft,
whose names are the original IIe's; and the same parts of the IIc's four ROMs and the IIc Plus's, with the second bank
of those that have one. The [Apple IIgs's](AppleIIgs.md#the-roms-with-symbols-and-no-source) are there too. Versions
whose names are the same share a file. A firmware card's ROM has its own too, if the card is in when the session starts.
Each file is a source of equates alone, with every routine and table's address, documentation and historical names, and
it assembles to nothing. An Apple IIe's chip that [your SDK folder built](Roms.md#building-a-rom) debugs in that folder's
source. Otherwise, the names of a ROM come from the first of these that is there:

1. **Your own source.** Put it in `Sdk` in Retrocore's data folder (`Documents\Retrocore\Sdk`, or in
   `RETROCORE_DATA_FOLDER`), at the path it has in the SDK: `Monitor.asm`, `Firmware.Original.asm`,
   `Firmware.Enhanced.asm`, `Apple2cFirmware.asm` or `Apple2cSecondBank.asm` in `Sdk\Roms\Apple2\System`, or
   `AppleSoft\AppleSoft.asm`, `IntegerBasic\IntegerBasic.asm` or `ProgrammersAid\ProgrammersAid.asm` in
   `Sdk\Roms\Apple2`. It can include the SDK's files, and other files of yours come before them. The debug console
   says that it is in use, and how many of its bytes differ from the installed ROM. If it doesn't assemble, the
   console says why, and the debugger uses the next of these. Integer BASIC's and Programmer's Aid's are for the ROM
   of a II, or of a II or II Plus's firmware card, not for the copies a disk loads into RAM. The editor's links go to
   it. It doesn't change the ROM that is installed. A launch whose `sdkRoms` names another folder doesn't look here.
2. **The SDK's source.**
3. **The symbol file**, if the installed ROM is the one it was made from. Its first line has the ROM's addresses and
   the SHA-256 of its bytes, and further lines have those of other ROMs with the same names. A changed ROM gets no
   names.

From a symbol file and the installed ROM, Retrocore writes a listing, an assembly source with the ROM's instructions and
the symbol file's names and comments. The debugger stops and steps in it, and breakpoints, hovers and go to definition
work there as in any source. It assembles to the ROM's bytes. It is in `Listings` in Retrocore's local data, is read-only,
and is written again when it is missing.

A stop where there is neither source nor a listing opens VS Code's Disassembly view, with the names of the places that
have one.

`Retrocore.Debug --symbols apple2 <folder>` makes the symbol files from the sources. Make them again after a change to one of
those sources; `SymbolFilesFollowTheSources` fails until then. `; data:` lines give the ranges that hold no
instructions, and `; equate:` lines the names that have an address in the ROM but aren't for a statement of its own,
such as the IIc's other bank's. A `; runs:` line gives a range that is copied elsewhere before it runs, such as the
IIc's memory card test, and where; `; label:` lines say where its names are in the ROM. Addresses are in hexadecimal, and values such as flags are in decimal.

## Debugging

Each model is in the Run and Debug dropdown, and **Retrocore: Start Machine…** starts one with a program, a BASIC
file, a disk or a source on a fresh DOS disk, all without a launch.json; the extension guide's
[Starting a machine](VSCode.md#starting-a-machine) explains both. The launch options for the family, besides those every machine has (`source`, `program`, `basic`, `speed` and the
rest, in the [extension guide](VSCode.md)), are below. *With slots* is every model but the [IIc](#the-apple-iic) and [IIc Plus](#the-apple-iic-plus):

| Option | Models | What it does |
| --- | --- | --- |
| `model` | all | `ii`, `iiplus`, `iie`, `iie-enhanced` (the default), `iic` or `iic-plus` |
| `romVersion` | IIc | `auto` (the default), `255`, `0`, `3` or `4`: which of [its ROMs](#the-apple-iic) |
| `accelerator` | IIc Plus | `true` (the default), or `false` to start at 1 MHz (see [its section](#the-apple-iic-plus)) |
| `uniDisks`, `uniDiskImages` | IIc, IIc Plus | How many [UniDisk 3.5 drives](#the-apple-iic) are on the disk port, 0 to 3 (as many as there are images, by default), and the disks in them |
| `memoryCard` | IIc, IIc Plus | 256, 512, 768 or 1024 for a [memory expansion card](#the-apple-iic) of that many kilobytes (0, none, by default) |
| `disks` | IIc, IIc Plus | The 5.25-inch disks in the IIc's built-in drive and its external one, or in the IIc Plus's two external ones |
| `monitor` | II | `original` (the default) or `autostart` |
| `boardRevision` | II | 1 (the default) or 0, the first boards' four hi-res colors |
| `videoterm` | II, II Plus | `true` puts Videx's Videoterm, an 80-column card, in slot 3 (`false` by default) |
| `programmersAid` | II | `true` puts Programmer's Aid #1 in the D0 socket, from the II's dumps' folder when its ROMs are dumps, or the SDK's build (`false` by default) |
| `ramKilobytes` | II, II Plus | 16, 32 or 48 (the default) |
| `slot0` | II, II Plus | `languageCard` (the II Plus's default), `firmwareCard` or `empty` (the II's default) |
| `firmwareCardRoms` | II, II Plus | The other model's dumps for the firmware card |
| `roms` | all | `auto` (the default but on the IIe), `sdk` or `dumps`: whether the ROMs are the model's dumps or the SDK's build (see [ROMs](#roms)). On the IIe also an object that chooses sets and single ROMs from [the ROM library](Roms.md#in-a-launch), which it uses by default |
| `romDirectory` | all | A folder of the model's ROM dumps, in place of its variable and its folder in the cache |
| `mockingboard`, `sound` | all | The Mockingboard in slot 4 of a model with slots (defaulting on when `sound` is `mockingboard`), and what the panel plays (`speaker`, `mockingboard` or `off`; `speaker` by default) |
| `mouse` | with slots | The mouse card in that slot, 1 to 7 (none by default) |
| `disk35`, `disk35Images`, `disk35Mode` | with slots | The 3.5 disk controller in that slot, 1 to 7 (none by default), the disks in its drives 1 and 2, and whether it answers calls itself (`simple`, the default) or runs Apple's firmware (`hardware`) |
| `disk35Images` | IIc Plus | The 3.5-inch disks in the built-in drive and up to two external ones, `null` for an empty one |
| `proFiles` | with slots | ProFile cards, each `{ "slot": 5, "image": "hd.po" }`; the image is optional (none by default) |
| `superSerialCards` | with slots | Super Serial Cards, each `{ "slot": 2, "mode": "communications", "baud": 1200, "imageWriter": false }`; only the slot is required (none by default) |
| `grapplerCards` | with slots | Grappler+ cards, each `{ "slot": 1, "printer": "fx80", "sevenBits": false, "rom": "grappler.bin" }`; only the slot is required, `printer` is one of [the printers](Printers.md) with a parallel port, `mx80`, `fx80`, `jx80`, `fx850`, `gemini10x`, `ml80`, `ml82a`, `ml83a`, `centronics779` or `dmp100`, or a kind of printer, and `rom` is a dump to run instead of the SDK's firmware (none by default) |
| `printer`, `printerSpeed`, `printerLayout`, `printerFonts`, `printerPaper`, `printerDensity` | all | [A printer](Printers.md), `mx80`, `fx80`, `jx80`, `fx850`, `gemini10x`, `ml80`, `ml82a`, `ml83a`, `centronics779` or `dmp100`, on the IIc's and IIc Plus's serial port 1, or on the first Grappler+ that names no printer, or one that it brings in slot 1; and, for that printer and those on every Grappler+ that the launch puts in, `real` (the default) or `full` speed, `flowing` (the default) or `printed` Word documents, pages that start at the `margin` (the default) or the `perforation`, and the Centronics 779's characters to the inch |
| `scsiCards` | with slots | Apple II SCSI Cards, each `{ "slot": 7, "disks": ["hard.hda"], "rom": "341-0437-A.bin" }`; only the slot is required, the disks are images for the SCSI IDs from 6 down (none by default), and `rom` is a dump of the card's ROM to run in place of the SDK's source |
| `screen` | all | The monitor: `composite` (the default: patterns of dots as solid colors), `color` (each hi-res dot in its own color), `tv` (a television, with colored fringes), `rgb` on a IIe, IIc or IIc Plus (a color monitor on an RGB card or adapter, without fringing), or a monochrome `white` (black and white), `green` or `amber` one, which shows each of the 560 dots sharply; the panel's **Screen** menu changes it |
| `diskImage`, `diskController`, `diskSectors` | all, but the IIc has `diskImage` alone, for its built-in drive, and the IIc Plus for its first drive of the disk's size | A disk in slot 6 (`diskII`) or slot 7 (`blockController`, the Retrocore Block Controller, the default for `.po`, `.hdv`, `.2mg` and `.chd` unless `diskBootRom` is given with no `diskController`; with no image and no `dos`, the controller named goes in empty), and 16- or 13-sector Disk II firmware, which by default is what the image needs: 13 for a `.d13`, or a `.woz` or `.nib` of a DOS 3.1 to 3.2.1 disk |
| `diskBootRom`, `diskSequencerRom`, `sequencerLayout` | with slots | Disk II P5/P6 ROM dumps in place of the SDK's ([DiskII.md](DiskII.md)); a `dos` launch's Disk II doesn't use them |
| `dos`, `dosYear` | all | Boot a program from a fresh DOS `3.3` (`1983` or `1980`) or `3.2` disk ([Dos.md](Dos.md)); the IIc and IIc Plus start 3.3 alone, the IIc Plus from its first 5.25-inch drive |
| `diskSpeed` | all | [Normal, Fast or Skip](Devices.md#media-speed) in the display's **Disk speed** control. Fast is the default; Skip takes the waits out of 5.25-inch transfers, and runs the others at Fast. The older `fastDisk` boolean is still accepted. |
| `controllers` | all | Game controllers on the game port (`true` by default), or `false` for none |
| `controllerType` | all | `joystick` (the default), `mouse` for the IIc's and IIc Plus's (their default), or `koalaPad` for a [KoalaPad](KoalaPad.md) in the game port, which the pointer over the picture touches |
| `softCard` | with slots | The Z80 SoftCard in a free slot, 1 to 7 (the manual uses 4); none by default |

**Game controllers** drive the game port on every model. SDL reads Xbox,
PlayStation, Switch Pro and most other controllers, and the first one connected is the Apple joystick:

| Controller | Game port |
| --- | --- |
| Left stick or d-pad, left and right | Paddle 0 (the joystick's X), 0 at the left to 255 at the right |
| Left stick or d-pad, up and down | Paddle 1 (the joystick's Y), 0 at the top to 255 at the bottom |
| A (Cross) | Button 0, with Open Apple |
| B (Circle) | Button 1, with Closed Apple |
| X (Square) | Button 2 |
| A second controller's left stick | Paddles 2 and 3; its A presses button 2 |

The paddles are the game port's 558 timers: accessing $C070-$C07F starts all four, and $C064-$C067 read bit 7 high
until each times out, so the Monitor's PREAD and BASIC's `PDL` count the stick's position. A paddle with no controller
reads 255, as an unconnected one does. The debugger reads controllers whenever the machine runs, even with VS Code in
the background, and lists them in the Machine view's **Game port** row; the launch option `controllers: false`
turns them off.

The debugger maps the SDK's sources onto whatever ROM is running, so stepping into the Monitor, Applesoft or Integer
BASIC shows their source wherever the bytes match. The display panel follows the model: its title, and the key bar's
buttons, which are the Apple keys on the IIe and the game port's buttons 0 and 1 on the II and II Plus.

**The SoftCard's Z80** debugs on its own thread, **SoftCard Z80**, beside the 6502's. Only the CPU with the bus runs,
so a stop is on its thread, and the other thread shows where its CPU waits. Each thread has its own registers, call
stack and disassembly; the Z80's addresses are its own, named in memory references as the `z80` bank, such as
`z80:0x0100` ([Memory.md](Memory.md)). Breakpoints in a `.cpu Z80` source stop the Z80, and `z80:` instruction
breakpoints set in the Disassembly view; a breakpoint at a bare address is the 6502's. A step on a thread runs until
its own CPU has stepped, and the other CPU, if it has the bus meanwhile, runs and stops at its breakpoints. Launching a
`.cpu Z80` source with `softCard` loads it where the Z80's addresses reach (at $0100, the Apple's $1100, unless the
source or `loadAddress` says otherwise) and gives the Z80 the bus at its entry; `sample/softcard/count.asm` is one.
CP/M boots from a `diskImage`, and an instruction breakpoint at `z80:0x0000` stops at the Z80's first instruction.
Data breakpoints watch the Apple's memory, so they see the Z80's accesses there too.

**Applesoft** debugs on its own BASIC thread on every model that runs it: breakpoints and stepping by statement, GOSUBs
in the call stack, variables, arrays, `DEF FN` functions, `FOR` loops and Applesoft expressions, under DOS 3.3 and
under ProDOS's BASIC.SYSTEM alike. The II Plus's Applesoft is the original IIe's but for its last byte.

**Integer BASIC** runs on the II, a II Plus's firmware card, or a language card DOS 3.3's INT loaded, and debugs on
its own BASIC thread as Applesoft does: breakpoints, stepping by statement, GOSUBs in the call stack, its variables,
arrays and strings, its FOR loops, and expressions in its 16-bit arithmetic. The debugger follows whichever BASIC is in
memory. A `basic` launch takes an Integer BASIC file (named `.integer.bas`, or with `REM retrocore integer` as its
first line), with labels if it likes. It is tokenized by the ROM's own matcher run over the ROM's syntax tables in C#
(`IntegerBasicSyntax`), so the program is what typing it would have stored, and a line the grammar refuses is a
`*** SYNTAX ERR` at the place it stopped. **Open as BASIC Listing** opens a CiderPress2 `#fa` file as text, and saving
tokenizes it the same way.

**Apple Pascal** 1.1 and 1.2 boot on a 64K II Plus (the language card holds the interpreter) and on the IIe, and
their programs debug on a Pascal thread, by source line through the compiler's listing: see [Pascal.md](Pascal.md).

## Testing

| Tests | What they check |
| --- | --- |
| `SystemSourceTests`, `AppleSoftTests`, `Apple2SourceTests` | Every Apple II, II Plus and IIe ROM source's digest, the ROMs built from them against the dumps, and each model starting BASIC |
| `Apple2MachineTests`, `Apple2PlusTests`, `Apple2IITests`, `Apple2SlotTests`, `Apple2GamePortTests` | The IIe's soft switches and auxiliary memory, the hardware the II and II Plus lack next to the IIe, slot 0 and peripheral cards, memory sizes, the keyboard, the game port, both Monitors, revision 0, and booting from dumps |
| `Apple2cTests`, `Apple2cDebugTargetTests` | The IIc, and the IIc Plus's launch: each ROM starting, its mouse, serial and disk ports, Apple's diagnostics (from `RETROCORE_IIC_DISKS`), and the launch, its options, stepping through BASIC on each ROM and a DOS disk. Without the dumps they run the SDK's build, which `SystemSourceTests` compares with the dumps |
| `Apple2cPlusTests` | The IIc Plus: its MIG chip and accelerator, its ROM starting from each kind of drive, writing blocks to the 3.5-inch ones and setting the speed, and Apple's tour disk (from `RETROCORE_IIC_DISKS`) |
| `Apple2VideoTests`, `Apple2RgbCardTests`, `Apple2VideoOracleTests`, `Apple2AudioTests`, `Apple2MockingboardTests` | Text, lo-res, hi-res and double hi-res video (including against apple2ts), the RGB card's modes, the speaker and the Mockingboard |
| `Apple2Disk35Tests` | Apple's 3.5 controller EPROM's source against its digest and the dump (from `superdrive-roms` under `RETROCORE_CACHE`, or `RETROCORE_SUPERDRIVE_ROMS`), the emulator's firmware's identification against Apple's slot page, booting through the startup scan and a failed boot, SmartPort and ProDOS calls run on the CPU, and ProDOS 8 booting from A2DeskTop's 800K disk (from `<cache>\Test Media\disks\a2desktop`) |
| `Apple2SuperDriveTests`, `SwimTests` | Apple's 3.5 controller EPROM, built from its source, run on the card's own processor: its self-test, its calls against the `simple` card's, reading, writing and formatting each kind of disk, booting, its diagnostics, a reset, and the host's window on the card's RAM; the SWIM's registers and its switch between the IWM and the ISM |
| `Apple2MouseTests`, `MouseInterfaceSourceTests` | The mouse card's firmware run on each CPU: its identification, routines, screen holes, clamping, interrupts and BASIC's `IN#`/`PR#`; Apple's mouse firmware's source against the EPROM (from `mouse-roms` under `RETROCORE_CACHE`, or `RETROCORE_MOUSE_ROMS`) and its identification against the emulator's |
| `Apple2ProFileTests` | The ProFile card's firmware run on each CPU against the emulated ProFile: STATUS, READ, WRITE, FORMAT and their errors, the startup scan booting it, and ProDOS booting from it with A2DeskTop's first disk (in `<cache>\Test Media\disks\a2desktop`) |
| `Apple2SuperSerialTests`, `SuperSerialSourceTests`, `SuperSerialLaunchTests` | The Super Serial Card's ports and switches, and Apple's firmware printing, reading and taking commands for BASIC and Pascal, with an ImageWriter's handshake; its source against its digest and the ROM (from `apple2-card-roms` under `RETROCORE_CACHE`, or `RETROCORE_APPLE2_CARD_ROMS`); and the launch, saved cards and breakpoints in the firmware |
| `Apple2GrapplerTests`, `GrapplerLaunchTests` | The Grappler+'s ports, banks and interrupt; the SDK's firmware taking the text commands, printing the screens for each kind of printer, read back dot by dot, printing on the pages of each of the printers, and answering Pascal and CP/M, against Orange Micro's ROMs where they are found (from `apple2-card-roms`, as above); and the launch, its printers, saved cards and breakpoints in both banks |
| `Apple2ScsiTests`, `Apple2ScsiSourceTests`, `ScsiLaunchTests` | The Apple II SCSI Card's ports, banks and blocks moved through its bus; its firmware's source against the ROM's digest (and its dump from `apple2-card-roms`, as above); the firmware going on with the startup scan from a blank disk and, with ProDOS 2.4 (from `apple2gs-disks`, or `RETROCORE_IIGS_DISKS`), starting ProDOS from a volume or a partition on the II Plus, both IIes and the IIgs; and the launch, saved cards and breakpoints in the source |
| `Apple2DosTests`, `SystemMasterBasicTests` | DOS 3.3's System Master on the II and II Plus, switching BASIC with FP and INT through the language card and firmware cards, and the System Masters' `FPBASIC` and `INTBASIC` files |
| `Apple2SoftCardTests`, `Apple2CpmTests`, `Apple2SoftCardOracleTests`, `tools/Test-SoftCardDap.mjs` | The SoftCard's switch, translation, clock, refresh read, reset and IIe switches; each SoftCard CP/M disk booting to `A>` and listing its files on the II Plus and the IIe; the Z80's instructions from the first switch to CP/M's prompt against MAME (`tools/SoftCardOracle.lua`); and the Z80 thread through the debug adapter |
| `SoftCardExerciserTests` | ZEXALL and ZEXDOC, the Z80 instruction exercisers, as commands of the SoftCard's CP/M on a II Plus: ZEXALL's short tests, and with `RETROCORE_SOFTCARD_ZEX` set every test of both |
| `CpmDiskTests`, `CpmVolumeTests`, `CpmSystemDiskTests` | CP/M's directory and files on each machine's disk, the `--cpm` command, and CP/M running a program added to its disk |
| `SoftCardSourceTests` | SoftCard CP/M's boot sector, loader and BIOS source, 2.20 and 2.20B, against their digests and the disks, and booting from a disk built with them, with a small program for the CCP and BDOS |
| `IntegerBasicTests`, `IntegerBasicSyntaxTests` | Listing Integer BASIC, and tokenizing with `IntegerBasicSyntax` against the ROM and back |
| `SdkDocumentationTests` | The documentation lint over every source, each Monitor build linted on its own |
| `tools/Test-IIeDap.mjs`, `tools/Test-IIDap.mjs`, `tools/Test-IIPlusDap.mjs`, `tools/Test-IntegerBasicDap.mjs` | Each model and Integer BASIC through the debug adapter, from dumps and from the SDK's ROMs |
| `tools/Test-ProDosBasicDap.mjs` | Applesoft's BASIC thread under ProDOS's BASIC.SYSTEM, which runs statements past `ExecuteStatement` (GONE): breakpoints, stepping, Set Next Statement, errors and interrupts, on the ProDOS 2.4.3 image from `Fetch-M1Dependencies.ps1` |

The tests look for dumps in `RETROCORE_IIE_ROMS`, and in `RETROCORE_IIPLUS_ROMS` and `RETROCORE_II_ROMS` (which default to
`<cache>\apple2-roms\APPLE II+` and `<cache>\apple2-roms\APPLE II` under `RETROCORE_CACHE`, `%USERPROFILE%\Retrocore` by
default); the DAP scripts leave finding them to the debug host, asking for `roms: "dumps"` or `"sdk"` where a check
needs one kind. Without them the tests that run a II or II Plus take the SDK's builds, the comparisons with the dumps
are inconclusive, and the SDK's builds are still checked by digest. The CP/M disks are looked for in
`RETROCORE_SOFTCARD_DISKS` (or `softcard-disks` in
[`Test Media`](Development.md#external-files)), and the MAME comparison wants a II Plus ROM path in `apple2-roms\mame`.
