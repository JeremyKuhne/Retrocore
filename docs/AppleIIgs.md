# The Apple IIgs

Retrocore's Apple IIgs is [`Apple2gsMachine`](../src/Retrocore.Machines.Apple2gs/Apple2gsMachine.cs): a 65C816 at 2.8
MHz with up to 5.125 MB of memory, the Apple IIe's text and graphics in color, Super Hi-Res, the Ensoniq 5503 and the
speaker, the Apple Desktop Bus keyboard and mouse, a disk port with two 3.5-inch and two 5.25-inch drives, two serial
ports and the clock with its battery RAM. It runs Apple's own ROMs, from the SDK's source or from dumps you supply, and
starts ProDOS 8 and Apple's system disks, up to System 6.0.1's Finder. This guide covers launching and debugging it.
[Its hardware](AppleIIgsHardware.md) has the documents it was designed from, what they leave open, and what was compared
with MAME.

## Launching

**Retrocore: Start Machine…** in the editor lists it as Apple IIgs (ROM 01) and Apple IIgs (ROM 03), and Start Machine
in the desktop app as Apple IIgs, with a button for each ROM. They start as they are or with a disk, and in the editor
with a source, a binary program or an Applesoft program too. A launch configuration with `"machine": "apple2gs"` does the same:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Apple IIgs",
    "machine": "apple2gs",
    "diskImage": "${workspaceFolder}/System.Disk.2mg",
    "batteryRam": "${workspaceFolder}/iigs.bram",
    "stopOnEntry": false
}
```

No ROM needs dumps: the SDK has the source of all of ROMs 00, 01 and 03, of the keyboard microcontroller's firmware and
of the character generator. `roms` `auto`, the default, takes the SDK's build when neither `romDirectory` nor
`RETROCORE_IIGS_ROMS` is set and the cache has no dumps, `sdk` always takes it, and `dumps` never does. The dumps are
MAME's sets, unzipped, in the folder `romDirectory` names, else `RETROCORE_IIGS_ROMS`, else the cache's
`apple2gs-roms/extract` folder; each chip may be in that folder or in its set's folder there:

| Chip | `rom01` (`apple2gsr1`) | `rom03` (`apple2gs`) | `rom00` (`apple2gsr0`) |
| --- | --- | --- | --- |
| ROM | `342-0077-b` | `341-0728`, `341-0748` | `342-0077-a` |
| Keyboard microcontroller's firmware | `341s0345.bin` | `341s0632-2.bin` | `341s0345.bin` |
| Character generator | `344s0047.bin` | `344s0047.bin` | `344s0047.bin` |

| Option | What it does |
| --- | --- |
| `model` | The ROM, which chooses the logic board: `rom01` (the default) and `rom00` have 256 KB on the board, and `rom03` 1,152 KB. |
| `ramKilobytes` | The board's memory and a memory expansion card's together. The card has 64 KB banks up to 4 MB, which is the default. |
| `diskImage` | A disk to start from, which goes where it fits: a 5.25-inch disk or an 800K or 400K one in the first drive of its size, and a larger ProDOS disk in the Retrocore Block Controller, which the launch puts in slot 7. |
| `diskController` | `blockController` puts the Retrocore Block Controller in slot 7 for a `diskImage` of any size, or empty with none. |
| `mockingboard` | `true` puts a Mockingboard in slot 4. |
| `proFiles` | ProFile interface cards, each with Apple's ProFile hard disk: an array of `{ "slot": 2, "image": "disk.po" }`, for slots 1 to 7, the image left out for an empty one. |
| `superSerialCards` | Apple's Super Serial Cards, besides the two serial ports: an array of `{ "slot": 2, "mode": "communications", "baud": 1200 }`, for slots 1 to 7, or `{ "slot": 1, "imageWriter": true }` for one with an ImageWriter on it, which prints to a PDF, Word or text file. Add Card also has one with an ImageWriter II. The [Apple II's guide](Apple2.md) describes the card. |
| `grapplerCards` | Orange Micro's Grappler+ parallel printer cards: an array of `{ "slot": 1, "printer": "fx80" }`, for slots 1 to 7, whose `printer` is one of [the printers](Printers.md), `mx80`, `fx80`, `jx80`, `fx850`, `gemini10x`, `ml80`, `ml82a`, `ml83a`, `centronics779` or `dmp100`, or only a kind of printer. The launch's own `printer` goes on the printer port instead. The [Apple II's guide](Apple2.md) describes the card. |
| `scsiCards` | Apple II SCSI Cards with their hard disks: an array of `{ "slot": 7, "disks": ["hard.hda"] }`, for slots 1 to 7. The machine starts from the first disk there is, and GS/OS needs its SCSI drivers on the disk it starts from. The [Apple II's guide](Apple2.md) describes the card. |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed) for the drives. Fast is the default; Skip takes the waits out of transfers from the disk port's 3.5-inch and 5.25-inch drives. |
| `disk35Images` | The disks in the two 3.5-inch drives, slot 5: 400K and 800K disks as `.po`, `.2mg`, `.hdv`, `.img`, `.dsk` or `.woz` images, a [`.woz`](DiskImages.md#woz-and-moof-images-of-35-inch-disks) with a copy-protected disk's own tracks, or [flux captures](DiskImages.md#flux-captures), which are only read. |
| `uniDisks`, `uniDiskImages` | How many UniDisk 3.5 drives are on the disk port besides those, 0 to 4 (as many as there are images, by default), and the disks in them: 400K or 800K disks as `.po`, `.2mg`, `.hdv`, `.img` or `.dsk` images. They are `unidisk1` to `unidisk4`, and slot 5's devices after the port's own drives, so the machine doesn't start from one. GS/OS needs its `UniDisk3.5` driver, which System 6.0.1's 800K startup disk doesn't have, and stops to say so. The [Apple II's guide](Apple2.md#the-apple-iic) says what they don't do. |
| `disks` | The disks in the two 5.25-inch drives, slot 6: `.dsk`, `.do`, `.po`, `.woz` or `.nib` images, or [flux captures](DiskImages.md#flux-captures). |
| `batteryRam` | A file that keeps the Control Panel's settings between sessions, as the battery does. When it exists it is loaded before the power comes on; it is saved as the session ends, and at the recovery journal's checkpoints once it has changed, and when a card goes in or out while the machine is off. Without it the firmware starts from its defaults. |
| `time` | The clock's date and time to start at, as an ISO 8601 date and time; the host's by default. |
| `sound` | `speaker` (the default) or `off`: the speaker and the Ensoniq 5503, in mono. |
| `controllers` | Whether game controllers drive the game port, as on the [Apple II](Apple2.md); on by default. |
| `controllerType` | `joystick` (the default), or `koalaPad` for a [KoalaPad](KoalaPad.md) in the game port, which the pointer over the picture touches. |
| `bootSeconds` | How long the firmware runs before a program loads, 2 seconds by default. |
| `screen` | The monitor: `color` (the default), which is the RGB monitor and **Color RGB** in the **Screen** menu, `composite`, the same with Super Hi-Res's fine stripes blended, `tv`, a color television on the composite output ([below](#the-composite-output)), or a monochrome `white`, `green` or `amber` one. |
| `hiresColors` | Whose colors hi-res has: `iigs` (the default), or `iie`, a IIe's on a composite monitor ([below](#hi-res-colors)) |

The Control Panel's Startup slot decides where the machine starts from, and by default it scans from slot 7 down.
System 6.0.1 takes about 80 seconds of the machine's time to reach the Finder.

## The composite output

The machine has an RGB output and a composite one. **Color RGB**, the default, is the RGB monitor: each pixel in its own
color, with sharp edges. **Color TV** (`"screen": "tv"`) is a color television on the composite output: colors run into
their neighbors, and fine detail in the brightness turns to false colors.

- A screen of text is gray on it, with its background and the border, whatever colors the Control Panel has, and so has
  no fringes. Mixed mode's four lines of text stay in color, and have them.
- Bit 7 of `$C021`, which the Control Panel's Monochrome setting sets, makes the whole picture gray. The RGB monitor
  takes no notice of it.
- Super Hi-Res pictures with 640 pixels across that mix two colors pixel by pixel, as the Finder's desktop does, show
  the color between them. Double hi-res's wider pixels blend in hue, and keep stripes of brightness.

**Color composite** (`"screen": "composite"`) is between them, and is a view of the emulator's own rather than what the
composite output gives. It is **Color RGB**, with text as sharp, but where a Super Hi-Res picture mixes two colors pixel
by pixel over an area wider or taller than a word, it shows the color between them, up to the edge of any icon or text
on it. The other modes are as on **Color RGB**. [The IIe](Apple2.md)'s
**Color composite** works otherwise: its video is dots that a monitor makes color of, where the IIgs turns them into
colors first ([more](AppleIIgsHardware.md#the-composite-output)).

## Hi-res colors

The IIgs shows hi-res in its own green, purple, orange and blue, which are darker than a IIe's on a composite monitor,
the blue most of all. **Hi-res colors** beside the **Screen** menu, or `"hiresColors": "iie"` in a launch, shows hi-res
in the IIe's colors on every screen. Lo-res, double hi-res and Super Hi-Res keep theirs.

## Cards

**Add Card** on an empty slot in the Retro Devices view, or **Add an Expansion** in the desktop app's machine pane, puts in a 16- or
13-sector Disk II controller, a Mockingboard, a ProFile card, an Apple II SCSI Card, a Super Serial Card, with an ImageWriter on it or not, a
Grappler+, with a printer on it or not, or a [3.5 controller with Apple's firmware](Apple2.md#apples-card-in-full), whose two SuperDrives take 720K and
1440K disks too, and **Remove Card** takes it out; the cards are kept with the saved machine. Each slot has built-in firmware too, such as the mouse's in
slot 4 and the 3.5-inch drives' in slot 5, and the Control Panel's Slots setting chooses which of the two the firmware
uses. A card that goes in, as at each launch that has it, sets its slot to Your Card, and one that comes out sets it
back, but for slot 7, whose standard setting is Your Card. The firmware reads the settings only as the power comes on:
a slot that was a card's at the last start uses a card added while the machine runs at once, and another waits for the
next start, for which Control-Open Apple-Reset is not enough. With `batteryRam`, the settings are kept in that file
with the others, so a slot stays the card's in a later launch that has no card there, until the Control Panel changes
it.

## The keyboard and mouse

The keys work by their place on the keyboard and are held while yours are down, so any combination reaches the machine:
Left Alt is Open Apple and Right Alt is Option, with keys and with the mouse, and the keypad is the Apple IIgs's own.
Caps Lock is a switch. The editor's key bar latches Open Apple and Option. A **Control Panel** button, on that bar or in
the panel the desktop app's keyboard icon opens, presses Open Apple-Control-Esc, which Windows can take for itself.
Ctrl+F12 is Control-Reset; with Left Alt it starts the machine again. Pasted text is typed.

Click the screen in the editor to give the machine your mouse until Esc; in the desktop app the pointer over the
picture moves it. The debugger's own requests are `apple2gs/key`, with an Apple Desktop Bus key code as `code` and
`pressed`, or `releaseAll`; and `apple2gs/mouse`, which moves the mouse by `dx` and `dy` of the frame's 704 by 240 dots
and sets its button with `pressed`.

## Debugging

- A source assembles as W65C816 code with `.cpu W65C816` ([NativeAssembly.md](NativeAssembly.md#w65c816-tooling)). A program
  loads at `$2000` in bank 0, or at its own `.org`, once the firmware has set the machine up, and starts as ProDOS 8
  starts one: in emulation mode, with an empty stack.
- An address is six digits, a bank and an offset, and reads as the 65C816 would read it now, under the soft switches.
  The Registers scope has the bank, direct page and emulation registers, and the Disassembly view decodes from the
  program counter with the register widths in force there ([Breakpoints.md](Breakpoints.md#the-disassembly-view)).
- The call stack follows `JSR` and `JSL` and interrupts. A step over a block move finishes it.
- The Disassembly view names the Toolbox's and GS/OS's calls, and a function breakpoint such as `tool NewWindow` or
  `gsos Open` stops at one, or with a log message traces them
  ([Breakpoints.md](Breakpoints.md#toolbox-and-gsos-call-breakpoints)). Stepping over an inline GS/OS call goes past
  its parameters.
- Retrocore Memory names the parts of banks `$E0` and `$E1`: the screens, with the line and byte, and what the
  firmware keeps there, such as the battery RAM's copy at `$E1/02C0`, by Apple's memory map of May 1986. A byte that
  the source of the ROM names, such as `BlinkCount` at `$E1/0145` or, on ROM 01, `SettingBorder` at `$E1/02DC`, has that
  name, and an expression can use it.
- The disk port's drives are `disk35d1`, `disk35d2`, `disk525d1` and `disk525d2`, then `unidisk1` to `unidisk4` for the launch's `uniDisks`, and the ports `serial1` (the printer)
  and `serial2` (the modem) ([Devices.md](Devices.md)). The launch's `printer` puts an ImageWriter or one of the others on port 1
  ([Printers.md](Printers.md)). A 3.5 controller's drives are named by its slot, as
  `slot5disk35d1`. Its own 65C02 isn't a thread here, as it is on the [Apple II](Apple2.md#apples-card-in-full). A
  3.5-inch disk that the machine ejects is kept for you to save.

## Applesoft

The SDK has the source of the ROM's Applesoft II, which is the same in ROM 00, 01 and 03
([`AppleSoft.asm`](../src/Retrocore.Machines.Apple2/Roms/AppleSoft/AppleSoft.asm) with `APPLE2GS` as 1), so the debugger
has a BASIC thread, with breakpoints on lines and statements, steps, GOSUB frames, FOR loops, variables and errors, as
on the [Apple II](Apple2.md), and stopping in the interpreter shows its source. A launch with `basic` loads a `.bas`
file and runs it:

```json
{ "type": "retrocore", "request": "launch", "name": "BASIC", "machine": "apple2gs", "basic": "${workspaceFolder}/program.bas" }
```

With no disk to start from, the firmware stops at **Check startup device!**, and the launch presses Control-Reset, which
goes from there to Applesoft. With a ProDOS 8 disk the program runs under BASIC.SYSTEM.

It is the enhanced IIe's Applesoft with two differences. With 80 columns and 80STORE on and annunciator 3 off, `GR`,
`PLOT`, `HLIN`, `VLIN` and `SCRN(` work in double low resolution, 80 columns across: `PR#3` and `POKE 49246,0` turn it
on. `SCRN(` there loses the lowest bit of the color in an even column, so 9 reads as 8, and in ordinary low resolution
it takes a column up to 79 too. And there is no cassette port: `LOAD`, `SAVE`, `STORE`, `RECALL` and `SHLOAD` jump to
the ampersand vector at `$03F5`.

## The Monitor

The SDK also has the source of the Monitor, `$F800`-`$FFFF` of bank `$FF`, for each ROM
([`Apple2gsMonitor.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMonitor.asm) with `ROM_VERSION` 0, 1 or
3), so the debugger shows its source and knows its names: a breakpoint on `COUT` or `CharacterOut` stops as a program
in bank `$00` prints. The firmware calls some of the same routines in bank `$FF`, where they show their source too.

It has the IIe Monitor's entry points, at the same addresses, but most of the work is in the rest of bank `$FF`: a
routine loads a function's number into Y and goes to `CallFirmware`, which switches to native mode and the fast speed.
[`FirmwareFunctions.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMonitor/FirmwareFunctions.asm) lists the
functions. Their source is
[`Apple2gsFunctions.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFunctions.asm), `$86CC`-`$C0FF` of ROM
00's bank `$FF`, `$86BB`-`$C0FF` of ROM 01's and `$7600`-`$C0FF` of ROM 03's: the Control Panel with its messages, the
dispatcher, the Monitor's commands with the disassembler and the mini-assembler, the text screen, the clock and its
battery-powered memory, the interrupt handler, the startup screen, the mouse firmware and the printing of messages. ROM
01 also has the Toolbox's Scheduler there, and ROM 03 GS/OS's data mover and its calls for the speed and the slots. The
debugger shows it in bank `$FF`. A few more functions are in the 80-column firmware, whose source is there for every
ROM. [Its log](conversions/Apple2gsFunctions.md) lists what the documents do not say, and Apple's bugs.

ROM 03 plays a sound with the names of its makers. That is
[`Apple2gsSamples.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSamples.asm), `$1000`-`$3BFF` of bank
`$FF`.

## The 80-column firmware

The source of the built-in slot 3's firmware, `$C300`-`$C3FF` and `$C800`-`$CFFF` of bank `$FF`, is
[`Apple2gsFirmware.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFirmware.asm), with the same
`ROM_VERSION`. The debugger shows it in both banks too, in bank `$00` while the slot switches show it.

It is the enhanced IIe's firmware made shorter with the 65C816's instructions. It adds a cursor that a program picks by
printing Control-^ and a character, and it takes keys from the Toolbox's Event Manager while that runs. ROM 00 and ROM
01 have the same bytes; ROM 03's differ only in the addresses of the firmware's memory in bank `$E1`.

## The serial firmware

The source of the serial ports' firmware is
[`Apple2gsSerial.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSerial.asm): the ROM pages of slots 1 and 2,
`$C100`-`$C2FF`, which the debugger shows in banks `$00` and `$FF`, and what they call in bank `$FF`, `$4B00`-`$58FF` in
ROM 00, `$4800`-`$55FF` in ROM 01 and `$0000`-`$0F12` in ROM 03. It has BASIC's output, input and terminal mode, the
commands, Pascal's entries, the extended interface, and the buffers that the serial chip's interrupts fill and empty.
[Its log](conversions/Apple2gsSerial.md) lists where it differs from the *Firmware Reference*.

## The 3.5-inch disk firmware

The driver of the 3.5-inch drives, which SmartPort calls, is
[`Apple2gsDisk35.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDisk35.asm): `$6500`-`$73FF` of ROM 00's
bank `$FF`, `$5600`-`$653F` of ROM 01's, and `$3C00`-`$55FF` of ROM 03's. It has the commands, formatting, the hooks and
marks that a program can change, and reading and writing the fields of a track. [Its log](conversions/Apple2gsDisk35.md)
lists where it differs from the *Firmware Reference*.

## The SmartPort firmware

The code for the calls of SmartPort and ProDOS to slot 5 is
[`Apple2gsSmartPort.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSmartPort.asm): `$5900`-`$64FF` of ROM
00's bank `$FF`, `$6540`-`$713F` of ROM 01's, and `$5600`-`$63FF` of ROM 03's. It gives the devices their units, passes
a call to the RAM disk, a ROM disk, the 3.5-inch drives or the bus, sends and receives the bus's packets, and starts
from a disk. [Its log](conversions/Apple2gsSmartPort.md) lists where it differs from the *Firmware Reference*.

## The self-test

The test of the machine, which Open Apple, Option and Control-Reset start, is
[`Apple2gsSelfTest.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSelfTest.asm): `$7400`-`$7FFF` of ROM 00's
bank `$FF`, `$7140`-`$7FFF` of ROM 01's, and `$6400`-`$75FF` of ROM 03's. It has the twelve tests of Apple II technical
note IIgs #95, of which ROM 00 lacks the sound test, and the burn-in that the factory ran them in. [Its
log](conversions/Apple2gsSelfTest.md) lists where it differs from the note.

## The Memory Manager

Tool set 2, which gives out the machine's memory, is
[`Apple2gsMemory.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMemory.asm): `$0000`-`$1BFF` of bank `$FF`
of ROMs 00 and 01, and `$0000`-`$1AE6` of ROM 03's bank `$FC`. The RAM disk that SmartPort uses and the Memory Peeker, a
desk accessory that shows the lists of handles, are there too. [Its log](conversions/Apple2gsMemory.md) lists what the
calls do that the documents do not say.

## AppleTalk

The protocols of the AppleTalk network, which a program calls through `$E11014` and which can start the machine from a
server, are [`Apple2gsAppleTalk.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAppleTalk.asm):
`$1C00`-`$3DFF` of bank `$FF` of ROMs 00 and 01, and `$D8F0`-`$FFFF` of ROM 03's bank `$FD`. [Its
log](conversions/Apple2gsAppleTalk.md) lists what the calls do that the documents do not say, and Apple's bugs. The
calls run on the emulated machine, but it has no other nodes: its ports have no place for a LocalTalk box yet.

## The sound tools

Tool set 8, which plays waves on the sound chip, is
[`Apple2gsSound.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSound.asm): `$3E00`-`$4AFF` of ROM 00's bank
`$FF`, `$3E00`-`$47FF` of ROM 01's, and `$CB53`-`$D6B1` of ROM 03's bank `$FC`. [Its log](conversions/Apple2gsSound.md)
lists the calls that do not do what Apple's documents say.

## The Apple Desktop Bus tools

Tool set 9, for the keyboard, the mouse and other devices of the bus, is
[`Apple2gsAdb.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAdb.asm): `$8000`-`$86CB` of ROM 00's bank
`$FF`, `$8000`-`$86BA` of ROM 01's, and `$D6B2`-`$DBDE` of ROM 03's bank `$FC`. It has the interrupt handlers for the
devices' answers too, and in ROMs 00 and 01 the reset that gives the microcontroller the Control Panel's settings. [Its
log](conversions/Apple2gsAdb.md) lists what the calls do that the documents do not say.

## The Toolbox in bank $FE

The rest of the Toolbox is [`Apple2gsToolbox.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolbox.asm),
all of bank `$FE`: the Tool Locator, which every call goes through, QuickDraw II, the Desk Manager, the Event Manager,
and the Miscellaneous, Integer Math and Text tool sets, and in ROMs 00 and 01 SANE. ROM 00 has the Scheduler there too.
The functions have the names of the *Toolbox Reference*, and the debugger shows them in a program's call. [Its
log](conversions/Apple2gsToolbox.md) lists what the calls do that the documents do not say, Apple's bugs, and which of
them ROM 03 corrected. ROM 03's QuickDraw II has faster ways to draw lines, rectangles and text, which it uses where the
port allows.

## ROM 03's tool sets

ROM 03 has tool sets in banks `$FC` and `$FD` that the other ROMs load from a system disk. In bank `$FC` are
[LineEdit](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsLineEdit.asm), the
[Dialog Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDialogManager.asm), the
[Scrap Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScrapManager.asm), the
[Font Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFontManager.asm) and the
[List Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsListManager.asm), and in bank `$FD` the
[Window Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsWindowManager.asm), the
[Menu Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMenuManager.asm) and the
[Control Manager](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsControlManager.asm). The debugger shows them on
ROM 03. [Their log](conversions/Apple2gsToolSets.md) lists what the calls do that the documents do not say,
and Apple's bugs.

Between them is more of the Toolbox that ROM 01 has in banks `$FE` and `$FF`, or not at all:
[SANE](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSane.asm), the
[Scheduler with the system font](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScheduler.asm), [QuickDraw II's
function table](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolCalls.asm), and the
[Tool Locator's newer calls](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolLocator.asm), with the resources
in the ROM. The Toolbox's log has these.

## The slots' pages

The pages of slots 4 to 7 have their source too,
[`Apple2gsSlots.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSlots.asm): the mouse's calls, the entries of
SmartPort and AppleTalk, and the start from a 5.25-inch disk. The debugger shows them in banks `$00` and `$FF`.
[Their log](conversions/Apple2gsSlots.md) lists where they differ from the *Firmware Reference*.

## The keyboard microcontroller

The keyboard and mouse are run by a microcontroller with a firmware of its own, whose source is
[`Apple2gsMicrocontroller.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMicrocontroller.asm), for the chip
of ROMs 00 and 01 and for ROM 03's. The assembler and the disassembler have its instructions as `.cpu M50740`
([NativeAssembly.md](NativeAssembly.md#melps-740-operands)). It runs beside the 65C816 and is no thread of the
debugger's. [Its log](conversions/Apple2gsMicrocontroller.md) lists the commands that no document has.

While no key is down or waits to be typed, it [runs ahead](OnDemandDevices.md#four-ways-to-do-it) of the 65C816 by up to a
millisecond or so. It stops at the first thing that the machine could see, which then waits for its time.

## The ROMs with symbols and no source

Every part of ROMs 00, 01 and 03 above has a symbol file too, in
[`System/Symbols`](../src/Retrocore.Machines.Apple2/Roms/System/Symbols): `Apple2gsMonitor.IIgs1.asm` is ROM 01's
Monitor. So the debugger has names, documentation and a listing to step in where a source isn't there, as on the other
[Apple IIs](Apple2.md#roms-with-symbols-and-no-source), and a source of your own goes in `Sdk` at the same path as the
SDK's. The files of the W65C816's parts have their bank (`; bank:`), the ranges their source leaves out, such as other parts' (`; gap:`)
and where the immediate operands for A and for X and Y have 16 bits (`; a16:` and `; i16:`). The keyboard
microcontroller's firmware has no symbol file.

## Projects

A [Retrocore project](../sdk/1/README.md) targets it as `apple2gs` (ROM 01) or `apple2gs-rom03`, in the `bare`
environment, with `w65c816`, `65c02` or `6502` as its CPU:

```json
{
  "sdk": "1",
  "cpu": "w65c816",
  "sources": ["main.s"],
  "targets": { "gs": { "machine": "apple2gs", "environment": "bare" } }
}
```

The program loads at `$2000` in bank `$00` and starts in emulation mode, so `w65c816` source starts with `.a8` and
`.i8`, which say so to the assembler ([NativeAssembly.md](NativeAssembly.md#w65c816-tooling)). An instruction with no
long form, such as `STX` or `INC`, takes a label with `a:`, as in `stx a:Count`. The SDK's memory map gives that bank,
so the build checks the program's sections there and the debugger reports writes into what the Monitor keeps. A linker
configuration of the target's own can put the program in another bank, which neither checks. `<machine.inc>`
names the locations it shares with the IIe, its own registers, Super Hi-Res's memory in bank `$E1`, the Toolbox's
dispatcher and the Monitor's routines, which a program calls in emulation mode.

## What is not there yet

- Other machines on an AppleTalk network.
- A `retrocore new` template, the portable `rc_` macros and system-disk environments for its projects.
- Accelerators (the TransWarp GS and the ZipGS), more memory on the expansion card than 4 MB, and MIDI on the serial ports.
