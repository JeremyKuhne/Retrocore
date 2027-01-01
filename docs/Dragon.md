# The Dragons

Dragon Data's Dragon 32 of 1982 and Dragon 64 of 1983 follow the same Motorola reference design as Tandy's Color
Computer, so Retrocore runs them as a [`CocoMachine`](../src/Retrocore.Machines.Coco/CocoMachine.cs) on boards of
their own ([`CocoBoard`](../src/Retrocore.Machines.Coco/CocoBoard.cs)). So it does the Dragon 64 that Tano made for
the United States, and Eurohard's Dragon 200 and Spanish 200-E of 1985. This guide covers what differs from the [Color
Computer 1 and 2](Coco.md#the-coco-1-and-2): the rest, from the SAM and the VDG to the joysticks and sound, is theirs.

## Starting one

Start Machine and the Desktop list **Dragon 32**, **Dragon 64**, **Tano Dragon 64**, **Dragon 200** and
**Dragon 200-E**. In a launch each is `"machine": "dragon"`, with a `model`:

| `model` | Machine | MAME's set |
| --- | --- | --- |
| `dragon64`, or none | Dragon 64 | `dragon64`: `d64_1.rom`, `d64_2.rom` |
| `dragon32` | Dragon 32 | `dragon32`: `d32.rom`, or `dragon_data_ltd_1-0.ic18` and `dragon_data_ltd_1-1.ic17` |
| `tano64` | Tano Dragon 64 | `tanodr64`: `tano_1.ic18`, `tano_2.ic17`, or `d64_1.rom` and `d64_2.rom` in older sets |
| `dragon200` | Dragon 200 | `dragon200`: `ic18.rom`, `ic17.rom` |
| `dragon200e` | Dragon 200-E | `dragon200e`: `ic18_v1.4e.ic34`, `ic17_v1.4e.ic37`, and the character ROM `rom26.ic1` |

The set comes from `romDirectory`, `RETROCORE_DRAGON_ROMS` or the cache's `dragon-roms/extract`: the files themselves,
or the set's own folder. Without it the machine runs the [SDK's build](#the-rom-sources) of the same ROMs, and `roms`
chooses, as on the Color Computer.

| Option | On a Dragon |
| --- | --- |
| `ramKilobytes` | On the Dragon 32, 32, the default, or 64. The others have 64. |
| `artifacts` | On the Tano, which is NTSC, as on the Color Computer. |
| `cpu` | `6809`, the default, or `6309`. |
| `cassette`, `fastCassette` | A `.cas` tape or a `.wav` recording, as on the Color Computer. `CLOAD` loads a BASIC program and `CLOADM` machine code; `EXEC` starts one that does not start itself. |
| `cartridge`, `autostart` | A ROM image of up to 16 KB, or a `.dgn` file. |
| `disks` | Up to four `.vdk`, JVC (`.dsk`, `.jvc`), DMK or [HFE](DiskImages.md#hfe-images) images, or [flux captures](DiskImages.md#flux-captures), for DragonDOS's drives 1 to 4. They fit the disk controller. |
| `diskController` | `true` fits it with no disks. It takes the cartridge port, so `cartridge` is refused with it. |
| `dragonDos` | `dragondos`, or `superdos`, the Tano's default: [the controller and its DOS](#disks). |
| `dosRom` | An 8 KB ROM image or `.dgn` file for the controller instead, such as another version of DragonDOS. |
| `sound` | `speaker` or `off`. |

The Color Computer's options for its ROM versions, video chip, RS-232 Pak, Multi-Pak and serial port are refused, as is
`artifacts` on a PAL Dragon. A program's `source` or `program` loads at `$3000` by
default, once BASIC has started, and debugs as on the Color Computer, into the ROMs' sources.

`basic` runs a `.dragonbasic.bas` file, and the [BASIC thread](VSCode.md#the-basic-thread) debugs it.

The keys are the Color Computer's: **Escape** for BREAK, **Home** for CLEAR, and **Ctrl+F12** or **Ctrl+Break** for
RESET. **Ctrl+R** types what BASIC changes between capitals and lowercase with, SHIFT and `0`, or SHIFT and ENTER on the
200-E.

## What differs

| Part | Dragon |
| --- | --- |
| Clock | 0.889 MHz, a sixteenth of 14.218 MHz. That is the Dragon 64's crystal, and MAME's for both; the 32's drawing says 14.32 MHz. The Tano's is the Color Computer's, 0.895 MHz. |
| Field | 312 lines, about 50 a second. The board stops the VDG's clock for 25 lines starting 24 lines after field sync falls, and for 25 more as it rises, and PIA 0 gets no line pulses then. The Tano has the Color Computer's 262. |
| Artifact colors | None but on the Tano: 256-dot graphics show their dots, as artifact colors depend on NTSC. |
| ROM | 16 KB at `$8000-$BFFF`, Microsoft's Extended Color BASIC with other addresses and tokens. |
| Keyboard | The digits are on PIA 0's PA0 and PA1 and the letters on PA2 to PA5, in the Color Computer's columns. |
| RAM strap | PIA 1's PB2 reads low on a Dragon 32. On the others it selects the ROM. |
| Printer | A Centronics port in place of the Color Computer's serial port. |
| Serial port | None on a Dragon 32, and a 6551 at `$FF04-$FF07` on the others. |

**The Dragon 64's board.** Its 6551 takes the addresses where A2 is high in `$FF00-$FF1F`, where a Dragon 32 repeats
PIA 0, and its interrupt drives IRQ. In `$FF20-$FF3F` PIA 1 answers only where A2 is low. PIA 1's PB2 chooses between
two 16 KB ROMs at `$8000`: high, as from reset, the BASIC a Dragon 32 has, with fixes, and low a second one, the same
BASIC to run at `$C000`.

**The 64K mode.** `EXEC 48000`, or `EXEC` alone after power on, copies the second ROM to RAM at `$C000-$FEFF` and runs
it there in the SAM's all-RAM map, with a blue cursor (the 200-E keeps its own), keys that repeat, and 41,241 bytes free. RESET stays in it. A
cartridge's ROM isn't there in this mode.

**The serial port.** `POKE &H3FF,1` sends `LLIST` and `PRINT #-2` to it in place of the printer port, at 1200 baud,
eight bits, no parity and two stop bits until a program changes them: `&HFF07` has the rate, the bits and the stop
bits, and `&HFF06` the parity. It is the `serial` device: **Record to...** names its file, and what the host sends
goes in while the program has DTR on. The ROM turns DTR on only while it waits for a character, and sends with it off.
Rockwell's data book has that stop the 6551's transmitter, and Synertek's has it stop only the receiver and the
interrupts; the board has Synertek's part, and
[`Acia6551.TransmitterNeedsDtr`](../src/Retrocore.Machines.Chips/Acia6551.cs) tells them apart.

**`DLOAD` can't work.** It and `DLOADM` ask the other end for a file and always end in `?IO ERROR`: in all the ROMs,
the Dragon 200-E's too. The code is the Color Computer's, which takes a clear zero flag from the serial input routine
as a timeout. The Dragon's routine, `SERIN`, returns the flags it was called with, and in a block's loop that flag is
clear. With the flag set on the way in, by an instruction patched into empty ROM, the same machine loads a program.

**The Dragon 200-E.** A 4 KB ROM on a small board under the VDG draws its characters, in two sets that PIA 1's PB4 (`GM0`,
the VDG's INT/EXT line) picks. The first, which BASIC starts with, has lowercase, accented letters, `Ñ`, `¡` and `¿`; the
second has the VDG's characters, normal and inverse. `CLS` with a number past 8 changes between them. Semigraphics are
the VDG's, four blocks a character with either set.

The keyboard's matrix is the Dragon's, and BASIC 1.4 reads some keys as others: `Ñ` where `;` was, `;` and `+` where `@`
was, `@` with SHIFT and CLEAR, `¡` and `¿` with SHIFT and the down and right arrows, `ç` with SHIFT and `0`, and `ü` with
SHIFT and BREAK. It starts in capitals. In lowercase, an apostrophe puts an accent on the vowel typed after it, and in
either case two of them type one. An accent before any other key loses that key and those after it, until an apostrophe
or, in lowercase, a vowel. The 64K mode keeps the accent in another byte, which nothing clears, so from the first
apostrophe on every key is lost but the apostrophe and, in lowercase, the vowels. That is the ROM's fault, and MAME's
machine has it too.

Retrocore types them all from the letters themselves, `ñ` or `á`, by a key, a paste or the debug adapter's
`retro/type`. It waits for a blink of the cursor before an accent, since the 32K mode keeps the accent in a byte that
the first blink after the cursor moves overwrites. In capitals it types the vowel without the accent.

**The printer.** PIA 0's port B, which strobes the keyboard's columns, carries the character, PIA 1's PA1 strobes it,
inverted, PB0 is busy and CA1 the acknowledge. `LLIST` and `PRINT #-2` go to the `printer` device: name its file with
**Record to...** in Retro Devices, or connect a printer with the launch's `printer` ([Printers.md](Printers.md)), for
which BASIC waits while it is busy. PA1 shares its port with the DAC, on PA2 to PA7, so on a Dragon 32 `SOUND` and
`PLAY`, whose middle level sets PA1, print stray characters. The later ROMs keep PA1 low, but for `PLAY` after a `V`
command, whose high level sets it. So the board's drawing and the ROM have it, with nothing between them to stop it.

**Cartridges.** A `.dgn` file is a cartridge's ROM after a 16-byte header: `$A1`, a name of eight characters, `$02`,
two zeros, then the load and start addresses, high byte first. No specification was found; that is what the eight in
TOSEC's set of 2012 have, all for `$C000`. A file without the `$A1`, or for another address, is refused.

**Tapes.** The two machines' tapes have the same blocks. More than half of TOSEC's `.cas` files for the Dragon have
had a leader cut to a byte or two, or none, which no ROM could read in real time; the recorder plays whole ones in
their place ([the Color Computer's cassette](Coco.md#the-coco-1-and-2)).

## BASIC in the debugger

The Dragon's ROM is Color and Extended Color BASIC assembled as one, with the same variables on the direct page, stack
frames and statement loop, so the [Color Computer's BASIC thread](Coco.md) serves it.
[`CocoDebugTarget.DragonBasic.cs`](../src/Retrocore.Hosting/CocoDebugTarget.DragonBasic.cs) gives its routines' addresses,
which are the same in every model's ROM. A Dragon 64's 64K mode runs the same code `$4000` higher; the address BASIC
keeps of its command table, at `$0123`, tells which one runs.

**Words.** [`DragonBasicDialect`](../src/Retrocore.Basic/DragonBasicDialect.cs) has the 78 commands from `$80` and 34
functions from `$FF $80`, in the Dragon's own order, so a Color Computer's tokenized program lists as other words here.
DragonDOS and SuperDOS add 26 commands from `$CE` and 7 functions from `$FF $A2`. A controller whose ROM lacks those
words leaves the dialect without them, and so does the 64K mode, which has BASIC's RAM in the DOS's place.

**Errors.** An error stops at `$8344`, or, with a DOS whose routine the error hook at `$0191` jumps to, where that
routine starts, since the DOS's own errors, numbered from 128, go straight there. DragonDOS's `ERROR GOTO` sets bit 7 of
`$0614`; an error in a running program then counts as handled.

## Disks

`dragonDos` picks one of two cartridges. Both have a DOS in 8 KB of ROM at `$C000` and four drives, and the disk formats are
the same: 40 or 80 tracks, on one or two sides, of 18 sectors of 256 bytes. `DSKINIT`, `DIR`, `SAVE`, `LOAD`, `RUN` and
the rest are BASIC's, and `BOOT` starts a disk with its own system.

| `dragonDos` | Controller | ROM |
| --- | --- | --- |
| `dragondos` | Dragon Data's, [`DragonDiskController`](../src/Retrocore.Machines.Coco/DragonDiskController.cs) | DragonDOS 1.0, `ddos10.rom` of MAME's `dragon_fdc` set |
| `superdos` | Tandy's, [`CocoDiskController`](../src/Retrocore.Machines.Coco/CocoDiskController.cs), as the [Color Computer's](Coco.md) | SuperDOS E7T, `sdtandy.rom` of `sdtandy_fdc`, which TOSEC's set calls the Tano's DOS ROM |

The ROMs come from the machine's ROM folder or the set's own folder in it. Without its dump a DOS is built from its source,
[`DragonDos.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonDos.asm) for both. DragonDOS 4.0, SuperDOS E6 and other DOSes
for Dragon Data's controller run with `dosRom`, on the Tano with `"dragonDos": "dragondos"` too, since `dosRom` replaces
only the ROM.

**SuperDOS E7T** is DragonDOS 1.0 changed for Tandy's controller, with many of its mistakes corrected. `CHAIN` keeps the
strings that the first program's variables have, a file's sectors go back to the right part of the map, a directory can
have more than 128 entries in use, `SAVE` with addresses saves the end address's byte too, an `INPUT` in a program
leaves the disk files open, and `DRIVE` no longer skips a character. It takes drive 0 for drive 1, but not in `BACKUP`
or a file's name, and `DIR` waits for a key when the screen is full. A drive number that is not one in a file's name
gives `?LS ERROR`, a mistake of its own.

**Dragon Data's controller.** Its WD2797's command and status, track, sector and data registers are `$FF40-$FF43`, and
a write to `$FF48` sets a latch: bits 0-1 the drive, bit 2 the motors, without which no drive is selected, bit 3 single
density, bit 4 write precompensation, which changes nothing here, and bit 5 lets the end of a command raise NMI. The
board decodes only A2 and A3, so these repeat through `$FF40-$FF5F`. DRQ drives CART, so it comes as PIA 1's CB1 flag or
FIRQ. RESET clears the latch and resets the chip.

**The WD2797.** Unlike the Color Computer's WD1793 it selects the side itself. Bit 1 of a Type II or III command sets it,
and a sector command compares it with the ID field's. Bit 3 of a sector command, the L flag, says how an ID's length code
is read. A length that is not the sector's own ends a read in a CRC error, and leaves one on the disk when it writes; what
such a write would run over in the next sector is kept, which a real drive would not.

**`.vdk` images.** A `dk` header with the tracks, the sides and a name, then the sectors by track, side and number. A
changed disk saves to its image with the header it had, its tracks and sides grown to the disk's, or as `.dsk`, `.jvc` or
`.dmk` ([`VdkFormat`](../src/Retrocore.Media/Trs80/VdkFormat.cs)). The Color Computer reads and saves them too.

The files of its disks are listed, copied, changed and recovered, and blank ones made, [without the
machine](DiskImages.md).

## The ROM sources

The Dragons' ROMs are SDK sources, maintained by hand and byte-identical to the ROMs, which
[`DragonRomSourceTests`](../tests/Retrocore.Tests/DragonRomSourceTests.cs) checks:

- [`DragonBasic.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonBasic.asm) is BASIC. `DRAGON` picks the 32's, the 64's, or the
  200's, which the Tano has too, `RAM64K` the second ROM that the 64K mode runs at `$C000`, and `SPANISH` the
  200-E's version 1.4 of both.
- [`CharacterGenerator.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/CharacterGenerator.asm) is the 200-E's
  character ROM, drawn dot by dot.
- [`DragonDos.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonDos.asm) is DragonDOS 1.0, and SuperDOS
  E7T with `SUPERDOS` 1. It calls BASIC at the addresses in
  [`DragonBasicEntries.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonBasicEntries.asm), which every Dragon's ROM
  shares, but for the sign-on message's in the 200-E.

The debugger shows BASIC's and the DOS's, the 64K mode's in the RAM it runs from. BASIC shares its RAM and hardware names with the Color
Computer's sources, and its labels follow the *Unravelled* books where the code is the Color Computer's. No listing or
list of names of DragonDOS was found, so most of its labels are our own.

**What DragonDOS does, from its code.** Some of it the manual leaves out, or has otherwise:

- `EOF` of a file's name gives 1 when its read position is at the end and 0 before it, the opposite of the manual.
- `CLOSE`, with any number, closes every disk file. So do `RUN`, the cassette's commands and each line typed.
- `DRIVE` skips the character after its number, so in a program it takes a colon more: `DRIVE 2:` at the end of a line,
  or `DRIVE 2::` before another statement.
- `CREATE`, `SAVE` and `COPY` delete the old `BAK` file even when there is no file of the name to become a new one.
- A name's ninth character ends it, unless it starts an extension: the rest, and an extension after it, are ignored.
- `KILL` frees nothing past track 39 of an 80-track disk with two sides: it marks the sector before the map instead.
- `FREAD`'s `FOR` drops the last character of an item that fills its length.
- A disk with two sides that has files on track 20's second side can spoil the first open file's control block.
- The directory goes wrong past 128 entries: those from the 129th on are read from the wrong place, and the search for
  a free one goes wrong once 130 are in use.
- `KILL`, `RENAME`, `PROTECT` and `COPY` take a name with no period to have an extension of three spaces, and one that
  ends in a period to have none. The other commands use `BAS`, `BIN` or `DAT`.
- `VERIFY ON` reads back only the last track of a write that spans several.
- `DSKINIT` and a reset spoil `USR9`'s address.
- `ERL` of a line past 32767 is negative.

### ROMs with symbols and no source

BASIC and DragonDOS have symbol files too, among the Color Computer's
[`Symbols`](../src/Retrocore.Machines.Coco/Roms/Symbols), for the 32, the 64, the 200-E and SuperDOS: the 200's and the
Tano's BASIC shares the 64's. The 64K mode's ROM has files of its own, as it runs at other addresses.
[The Apple II's guide](Apple2.md#roms-with-symbols-and-no-source) says how they work and where a source of your own goes:
here it is `DragonBasic.asm` or `DragonDos.asm`, with the files it includes, in `Sdk\Roms\Coco\Dragon` in Retrocore's
data folder. Both include files of the Color Computer's, in the folder above. `CharacterGenerator.asm` stays, as the 200-E's
character ROM is built from it.

## Sources and checks

*Inside the Dragon* (Smeed and Sommerville, 1983), the *Dragon 64 Supplement* and Dragon Data's drawings SA2120 and CD
41505 are the design's sources. No drawing of the Tano was found: its clock is MAME's, and the rest follows from NTSC.
Nor was one of the 200-E: go4retro traced its character ROM's board from photographs, in [Expanding the MC6847:
Deciphering the Interface, Part 2](https://www.go4retro.com/2024/11/) (2024), and its BASIC has the keys.
[`DragonMachineTests`](../tests/Retrocore.Tests/DragonMachineTests.cs) checks the Dragon 32's board without a ROM, and
BASIC, printing and tapes with one, and [`Dragon64MachineTests`](../tests/Retrocore.Tests/Dragon64MachineTests.cs)
does the others', with the 64K mode and the serial port;
[`CocoOracleTests`](../tests/Retrocore.Tests/CocoOracleTests.cs) compares its screens with MAME's; and
[`DragonDebugTargetTests`](../tests/Retrocore.Tests/DragonDebugTargetTests.cs) covers the launch, and loads a tape and
starts a cartridge from TOSEC's set.
[`Dragon200ETests`](../tests/Retrocore.Tests/Dragon200ETests.cs) checks the 200-E's characters against its ROM and types
its letters.
[`DragonDiskTests`](../tests/Retrocore.Tests/DragonDiskTests.cs) covers the controllers and their DOSes; the disk that
DragonDOS formats and saves to is byte for byte the one MAME's writes (`DragonDiskMatchesMame`). MAME 0.289's
`sdtandy_fdc` ends every SuperDOS disk command in `?NR ERROR`, so SuperDOS is checked only by reading back what it
writes. [`DragonBasicThreadTests`](../tests/Retrocore.Tests/DragonBasicThreadTests.cs) checks the words against the ROMs'
tables, typed lines against the tokenizer, and the BASIC thread in the ROM, in the 64K mode and with both DOSes. The controller is from its circuit diagram and the WD279X-02 data sheet, and `.vdk` from the Dragon Archive. Chuckie Egg and Donkey King load from their tapes, and Chuckie Egg's title screen
and Donkey King's first menu show (2026-12-22, by eye).

## What is open

- The crystal of a Dragon 32: its drawing says 14.32 MHz, and the machine here has the Dragon 64's 14.218 MHz.
- What a PAL Dragon shows for 256-dot graphics, whose artifact colors depend on NTSC. It shows none here.
- Two other disk controllers are not built. Delta DOS has the chip's registers at `$FF40-$FF43` and its latch at `$FF44`;
  Cumana's drawing is in hand, and its ROM has not been looked at.
- OS-9 for the Dragon 64 has not been tried, and FLEX was not found. The Dragon Professional, a Dragon 64 with drives and
  an AY-3-8912 that was never sold, the sound and speech cartridges, and an SDK header for Dragon programs are not built.
- Machines left out: the Dragon 128 (Beta), a prototype with two 6809s and a 6845; the Dragon 64 Plus, Compusense's
  80-column board for the 64, whose registers no document found describes; Tandy's unsold Deluxe Color Computer; and the
  Varix VC-50, a Brazilian clone with no ROM dump. The MC-10 and the Alice are another machine: a 6803, with no SAM or
  PIAs.
