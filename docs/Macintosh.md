# The Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic

Retrocore's Macintosh is [`MacintoshMachine`](../src/Retrocore.Machines.Macintosh/MacintoshMachine.cs): Apple's
Macintosh of January 1984, a 68000 at 7.8336 MHz with 128 KB of memory, and the 512K of the same year, the same board
with 512 KB, and the Macintosh Plus of 1986, with 1, 2, 2.5 or 4 MB, a 128 KB ROM and a SCSI port. The 512K enhanced,
also of 1986, is the 512K with the Plus's ROM and floppy drive. The Macintosh SE of 1987 has the Plus's memory and ports
on a new board, with a 256 KB ROM, its keyboard and mouse on the Apple Desktop Bus, and room for a second floppy drive
inside; the SE FDHD of 1989 is the SE with a SWIM, floppy drives for 1.4 MB disks and a ROM for them. The Macintosh
Classic of 1990 is the SE FDHD made smaller and cheaper, with one floppy drive inside, no slot, a screen whose
brightness software sets, and a 512 KB ROM that has [a startup disk](#the-classics-own-disk) in it. Each has a
512-by-342 black-and-white screen, a keyboard and mouse, one floppy drive or more (400K on the 128K and 512K, 1.4 MB on
the SE FDHD and the Classic, 800K on the others), two serial ports, a clock with parameter RAM and a speaker. They run
Apple's ROMs, from dumps you supply or from the SDK's sources, and start the Finder from a System
disk's image, the Plus and the later ones from a SCSI hard disk's too, and all but the 128K from a Hard Disk 20's. This
guide covers launching them, what debugging them shows and what is not modeled. What it says of the SE is so of the SE
FDHD and the Classic too, and what it says of the SE FDHD is so of the Classic, except where that is named.
[Its hardware](MacintoshHardware.md) has the documents it was designed from, what they leave open, and what was
compared.

## Launching

**Retrocore: Start Machine…** in the editor and Start Machine in the desktop app list the Macintosh 128K, the Macintosh
512K, the Macintosh 512K enhanced, the Macintosh Plus, the Macintosh SE, the Macintosh SE FDHD and the Macintosh
Classic, which start as they are, asking for a disk, or with a disk image in the internal drive. A launch configuration
names one with `"machine": "mac128k"`, `"mac512k"`, `"macplus"` or `"macse"`, the 512K enhanced being `"mac512k"` with
`"model": "512ke"`, and the SE FDHD and the Classic `"macse"` with `"model": "fdhd"` and `"model": "classic"`. A
project's target can name any of them as its machine, those three as `mac512ke`, `macsefdhd` and `macclassic`, with
`68000` as its CPU.

The ROMs are the two chips of MAME's `mac128k`, `mac512k`, `mac512ke` or `macplus` set, unzipped, in the folder
`romDirectory` names, else `RETROCORE_MAC_ROMS`, else the cache's `mac-roms/extract` folder, there or in the set's own
folder. The SE's `macse` set has its ROM in one file, `macse.rom`, and the firmware of its Apple Desktop Bus
transceiver, `342s0440-b.bin`; the SE FDHD's `macsefd` set has the same firmware and `be06e171.rom`, and the Classic's
`macclasc` the same firmware and `341-0813__=c=1983-90_apple__japan__910d_d.27c4096_be.ue1`. Without
dumps they run the SDK's build of their ROMs, the SEs and the Classic of both: `roms` `auto`, the default, takes it when
neither `romDirectory` nor `RETROCORE_MAC_ROMS` is set and the cache has no dump, and `sdk` always. The SDK's build of
the Classic's ROM has no [disk](#the-classics-own-disk) in it.

| Set | High bytes | Low bytes |
| --- | --- | --- |
| `mac128k` | `342-0220-a.u6d` | `342-0221-a.u8d` |
| `mac512k` | `342-0220-b.u6d` | `342-0221-b.u8d` |
| `mac512ke` | `342-0341-c.u6d` | `342-0342-b.u8d` |
| `macplus` | `342-0341-c.u6d` | `342-0342-b.u8d` |

| Option | What it does |
| --- | --- |
| `model` | The 512K's: `512k` (the default) or `512ke`, the 512K enhanced. The SE's: `fdhd`, the SE FDHD, or `classic`, the Classic. |
| `ramKilobytes` | The Plus's or SE's memory: 1024 (the default), 2048, 2560 or 4096. |
| `disks` | DiskCopy 4.2 images (`.dc42` or `.image`), raw ones, a disk's sectors alone (`.img` or `.dsk`), or [MOOF](DiskImages.md#woz-and-moof-images-of-35-inch-disks) ones (`.moof`), a disk's own tracks, or [flux captures](DiskImages.md#flux-captures), which are only read, of 400K disks and, on the 512K enhanced, the Plus and the SE, 800K ones, and on the SE FDHD 720K and 1.4 MB ones too: the internal drive's, the external one's, then the SE's second internal one's. A `null` leaves its drive empty. |
| `externalDrive` | Plugs in the external drive; on by default when `disks` has a second entry, else off. |
| `upperDrive` | Puts in the SE's second internal drive, above the first; on by default when `disks` has a third entry, else off. The Classic has no place for it. |
| `hardDisks` | The Plus's or SE's SCSI hard disks, up to seven raw images of their 512-byte blocks (`.img` or `.hda`), or [CHDs](DiskImages.md#chd-images), by their SCSI IDs from 0. A `null` leaves its ID's place empty. Without the option there is one empty place, ID 0. |
| `hd20Disks` | Apple's Hard Disk 20s, on the external drive port of all but the 128K, up to four, or two on the SE: raw images of their 512-byte blocks (`.img` or `.hda`), or [CHDs](DiskImages.md#chd-images), in their order there. A `null` leaves its place empty. Without the option there is one empty place. See [Hard Disk 20](#hard-disk-20). |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed) for the floppy drives, with lower-case values. Fast is the default. |
| `parameterMemory` | A file that keeps the clock chip's parameter RAM (20 bytes, or 256 on the 512K enhanced, the Plus and the SE), the Control Panel's settings, between sessions, as the battery does. It loads at the launch when it exists, and is saved as the session ends and, once the RAM has changed, at the recovery journal's checkpoints. |
| `time` | The clock's date and time to start at, as an ISO 8601 date and time; the host's by default. |
| `printer` | `none` (the default), `imagewriter` or `imagewriter2`: Apple's printer on the printer port; see [Printing](#printing). `printerSpeed`, `printerLayout`, `printerFonts` and `printerPaper` go with it ([Printers](Printers.md)). `imageWriter`, with `true`, is the older way to ask for the first one. |
| `localTalk` | `none` (the default), `computer` or `network`: LocalTalk on the printer port, and what it reaches; see [LocalTalk](#localtalk). Not with a printer. |
| `sound` | `speaker` (the default) or `off`. |
| `bootSeconds` | How long to run before stopping, from the reset entry. When the launch loads a program it is 5 by default, as the ROM tests memory and sets up the system first; on the Plus it is 13, 21, 25 or 37 with 1, 2, 2.5 or 4 MB, and on the 512K enhanced 9, as their ROM's memory test takes about 7 seconds a megabyte; on the SE, whose test is quicker, it is 10, 15, 17.5 or 25; else 0. |
| `screen` | `white` (the default), `green` or `amber`. |

A launch stops where the 68000's reset exception enters the ROM. Its program (`source` or `program`) loads into RAM at
`$010000` by default, where the 64 KB ROMs read a disk's boot blocks to, and the PC is set to that address. The program
runs in supervisor mode on the ROM's own stack: just below it, or with the larger ROMs at the middle of memory.

## The keyboard and the mouse

The host's keys are the Macintosh's by their place on the keyboard, and are down while they are held, so that Shift,
Command and Option work with any key and with the mouse. The layout is the U.S. keyboard's, whatever the host's. Ctrl
is Command, such as Ctrl+Q for Command-Q, and Alt is Option. The SE's Control is Right Ctrl; the models before it have
none, and there both are Command. Where the host's layout has AltGr, Windows sends Left Ctrl with it, which makes it
Command and Option together; Left Alt is Option alone. Caps Lock is a switch. The arrow keys and the keypad, whose
Clear is Num Lock, are the Plus's and the SE's, and Esc is the SE's; on the other models the host's keypad types the
main keys' digits and symbols.

In the editor, a click on the screen captures the mouse, and Esc lets it go, without typing Escape on the SE. In the
desktop app the pointer over the picture moves the Macintosh's. Each dot the pointer moves is a step of the mouse. With
the Control Panel's mouse tracking on, the ROM moves its own pointer further when the mouse goes fast, so in the desktop
app the two can drift apart; pushing against the screen's edge brings them together.
Reset, on the editor's key bar or in the panel the desktop app's keyboard icon opens, presses the reset switch.

## Disks

The drives save to their images: a DiskCopy 4.2 image with the 12 bytes of tags that each sector has, and a raw one
without them, which the Finder doesn't need. A MOOF has the disk's tracks as they are, so a copy-protected disk's too, and
no 720K disk. An image's size, not its name, says that it is raw: 409,600 bytes for a 400K disk, 819,200 for an 800K one, 737,280 for a 720K one and 1,474,560 for a 1.4 MB one. **New Blank Image...** on a
drive makes an empty 400K disk, on the 512K enhanced, the Plus and the SE an 800K one too, and on the SE FDHD also a 1.4
MB one, which the Finder asks to initialize. The Macintosh ejects disks itself,
by its software and not a button: a changed disk it ejects is kept, as `ejected`, until a `save`, `insertAgain` or
`discard` names it (see [Devices](Devices.md)).

A System disk for the 128K or 512K is a 400K disk, with System 1 to 3. The Plus starts from those of the first systems
too, and from 800K ones, up to System 6.0.8 at least, from which the 512K enhanced starts too. The SE starts from 800K
disks, of System 4.1 and 6.0.8. Its ROM waits some 13 seconds for a hard disk before it reads a floppy one, and tries
the upper drive last: the Finder shows some 70 seconds after the power comes on from there.

The SE FDHD starts from 1.4 MB disks too. Its Finder takes about two minutes to initialize one, and shows **Formatting
disk...** and then **Creating Directory...** meanwhile. A 1.4 MB disk's sectors have no tags. The drives of the other
models take no 720K or 1.4 MB disk.

With **Disk speed** at [Skip](Devices.md#media-speed), the ROM's disk driver gets each sector it reads at once, and waits
for neither the heads nor the disk.

### The Classic's own disk

The second half of the Classic's ROM is a read-only disk, *Boot Disk*, with a System and a Finder. To start from it,
hold Command, Option, X and O (Ctrl+Alt+X+O on the host) from a few seconds after the power comes on until the ROM has
looked at them: some 8 seconds after the power comes on with 1 MB of memory, 12.5 with 2 MB and 21.5 with 4 MB. No other
key can be down. The disk is Apple's system software, so only MAME's dump has it: with the SDK's build of the ROM the
keys do nothing, and the Classic starts from floppy and hard disks like the others.

### Files on disks

[`retrocore media`](DiskImages.md) and the desktop app's image explorer list the files on a floppy or hard disk's image
and copy them out, with both of a file's forks, and [change them](DiskImages.md#changing-an-image) too. They also
[make](DiskImages.md#a-new-image) empty 400K, 800K and 1.4 MB disks that the Finder needn't initialize, and
[check and repair](DiskImages.md#checking-and-repairing) a volume.

### SCSI hard disks

A hard disk's image is the whole disk, its blocks from 0: the driver descriptor, the partition map, the driver and then
the volume, as Apple's formatting programs lay them out and other emulators' images have them. An image of a volume
alone doesn't start. With no floppy disk in, the ROM starts from the first hard disk it finds with a driver.

**New Blank Image...** on the SCSI disk's row makes an empty one, of 20 MB or any whole number of megabytes up to 256.
Apple HD SC Setup, on the System 6 Utilities disks, initializes it: the drive answers as a Seagate ST225N, one of
the drives that the program knows. Connect the disk before the Macintosh starts, as with a real one: the ROM looks for
disks only then.

`retrocore media new disk.hda mac-hd Work` makes one with Apple's driver and an empty volume: start with a
system disk in the floppy drive, and put a system on it with Apple's Installer. `--partitions 10M,rest` gives it more
than one volume. `retrocore media partition` adds, deletes, moves and resizes the volumes of such a disk, without the Macintosh
([A hard disk's partitions](DiskImages.md#a-hard-disks-partitions)).

### Hard Disk 20

Apple's first hard disk for the Macintosh, of 1985, goes on the external drive port, where more of them and the external
floppy drive can follow it. Its image is a volume alone, from its boot blocks on, without the driver and the partitions
of a SCSI disk's.

- **The 512K enhanced, the Plus and the SE** have its driver in their ROMs, and start from it with no floppy disk in.
- **The 512K** needs Apple's Hard Disk 20 Startup floppy disk each time it starts: it loads the driver, comes out, and
  the Macintosh goes on from the hard disk when that has a System Folder. The 128K doesn't take the disk.

**New Blank Image...** on the disk's row makes an empty one, of 20 MB or any whole number of megabytes up to 256.
Connect it before the Macintosh starts, and the Finder asks to initialize it some seconds after its desktop appears;
then drag a System Folder to it. The image has no place for the 20 bytes of tags that a block has on the real disk:
reads give 0s.

The disk passes Apple's Hard Disk 20 Test, which is on the startup disk. The commands that only ask about the mechanism,
or adjust it, get the answer that all is well.

## Printing

The launch's `printer` option, or **Printer** among the machine's choices, puts Apple's ImageWriter or ImageWriter II on
the printer port. **Record** on the printer names a PDF, Word or text file, which has every page so far; the
[printers' guide](Printers.md) has more of that, and of the two printers. They are mechanical ones, at their own speed: a
page of draft text takes about a minute, and one in Best or High quality several, unless `printerSpeed` is `full`.

- **The driver.** The System disk needs its printing resource, *Imagewriter*, as Systems 1.1 and 4.1 have it. System
  6 wants the printer picked in the Chooser first: ImageWriter, on the printer port.
- **Room on the disk.** System 4.1 writes a page in Faster or Best quality to the startup disk before it prints it, and
  says that it can't print when there isn't the space. Its own System Tools disk is nearly full.
- **The mouse.** On the models before the SE, move the pointer up or down once before printing, as opening the File menu
  does. The ROM's serial driver takes the first change on the lines that the mouse and the printer share for something
  else, and if that is the printer's first "wait", part of the page is lost.
- **The last sheet** comes out when the paper moves past it. A program that ends without feeding the paper leaves it in
  the printer.

The ImageWriters print their own characters in draft quality and pictures in the others, on paper of 8.5 by 11 inches.
Apple's later drivers, such as System 4.1's, ask the printer which one it is. Only the ImageWriter II prints in color.

## LocalTalk

The launch's `localTalk` option, or **LocalTalk** among the machine's choices, puts Apple's LocalTalk box on the printer
port, with what its cable reaches: `computer` for the other Macintoshes that run on this computer, or `network` for
those on the local network that say the same. AppleTalk's drivers are in the ROM of the 512K enhanced, the Plus and
later; the others take them from the System disk. Turn AppleTalk on in the Chooser or the Control Panel, as the System
has it. Each Macintosh finds its own node number. The Classic's ROM can start it from a server on the network, which is
off as it leaves the factory; no server for that is here.

`network` is LocalTalk over UDP (LToUDP), which other emulators, such as Mini vMac, and bridges to real LocalTalk
networks have too: multicast datagrams to 239.192.76.84, port 1954. That should let them share a network with these, but
hasn't been tried. Some wireless networks don't pass multicast on.

On a real cable a computer has to answer another's request to send within a fifth of a millisecond, which programs over
a network can't. So the box answers its own Macintosh's requests, and a packet for a computer that isn't there is lost
without the driver's error; AppleTalk's protocols send such a packet again.

## The Classic's screen

The Classic has no brightness knob on its case: its Brightness control panel sets the ROM's screen driver, which has 44
levels and keeps the one it starts with in the parameter RAM. With the ROM's own first setting the picture's white is a
light grey, and it is white at the control panel's top. How bright each level was isn't in the documents, so the steps
between are an estimate: Apple's service manual sets the picture tube to 40 foot-lamberts at "Full brightness" and 5 at
"Half", but not which levels those are.

## Debugging

Breakpoints, stepping and the call stack work in the ROM and in RAM, over the 68000's 24-bit addresses, as on the
[Lisa](Lisa.md). Addresses are read as the board decodes them now: until the ROM turns the overlay off, soon after a
reset, the ROM is at 0 and RAM at `$600000`. The SE's overlay ends when the ROM's own addresses are first used.

The Toolbox and the Operating System are called with trap words, `$A000` to `$AFFF`, and the Disassembly view writes
them as *Inside Macintosh*'s macros, with their flags: `_GetNextEvent`, `_NewHandle ,SYS,CLEAR`. A trap is a call: a
step over runs its routine, and the call stack shows the macro with the routine it reached, as `(_GetNextEvent)` after
its name. A step out of a Toolbox routine stops after the word. The ROM's dispatcher calls an Operating System routine
itself, so there the macro is on the dispatcher's frame, and a step out stops in the dispatcher first. A word with
`,AUTOPOP`, which returns to the caller of the routine that holds it, is a jump to its routine, and a step over stops
there. A routine that pulls its return address into a register to drop its arguments, as many of the Toolbox's do, stays
in the call stack until it returns. The names cover the later ROMs' traps too, which an older ROM has only with a system
that adds them, such as one with HFS, and the Macintosh II's, which none of these machines has. The Memory view shows
trap words as data.

A function breakpoint such as `trap GetNextEvent` stops at a trap by its name, and with a log message `{trap}` traces
the calls with their main parameters ([Breakpoints.md](Breakpoints.md#trap-breakpoints)).

The system's low-memory globals, such as `Ticks` at `$016A` and `ResErr` at `$0A60`, have *Inside Macintosh*'s names in
expressions and, once the ROM has turned the overlay off, in the Memory view and its listing, from the SDK's
[`LowMemory.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory.asm). The 512K enhanced, the Plus and the SE have
the 128K ROM's own too, from [`LowMemory128KRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory128KRom.asm),
such as `SysFontFam` at `$0BA6`, and the SE a few more, such as `TimeDBRA` at `$0D00`, from
[`LowMemory256KRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory256KRom.asm).

The Plus's and the 512K enhanced's ROM, revision 3 (and with a switch the Plus's 1 and 2), is there as a native source,
[`PlusRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/PlusRom.asm), all of it ([its
log](conversions/MacPlusRom.md)). The debugger shows it wherever the ROM runs, with its names, lines and breakpoints:
the startup, the ROM's own debuggers, the Operating System's and the Toolbox's managers, QuickDraw, the drivers for the
disks, the sound, the serial ports and AppleTalk, and the packages for floating-point numbers.

So is the 64 KB ROM of the 128K and of the 512K, [`Rom64K.asm`](../src/Retrocore.Machines.Macintosh/Roms/Rom64K.asm),
one source for both ([its log](conversions/Mac64KRom.md)), and that of the SE, of the SE FDHD and of
the Classic, [`SeRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/SeRom.asm), which shares most of its files with the Plus's
([its log](conversions/MacSeRom.md)). The firmware of the SE's Apple Desktop Bus transceiver is one too,
[`AdbTransceiver.asm`](../src/Retrocore.Machines.Macintosh/Roms/AdbTransceiver.asm), though the debugger only shows the
68000's code. The Classic's source leaves out the disk in its ROM, and with Apple's own ROM the debugger
shows it all the same.

Apple's driver for SCSI hard disks, version 7.3.5, is a source as well,
[`ScsiDriver.asm`](../src/Retrocore.Machines.Macintosh/Roms/ScsiDriver.asm) ([its log](conversions/MacScsiDriver.md)).
It is on the disk, not in the ROM, and gives the system a drive for each of the disk's partitions with a file system.

### ROMs with symbols and no source

Without its source a ROM has its names and documentation from a symbol file in
[`Roms/Symbols`](../src/Retrocore.Machines.Macintosh/Roms/Symbols), and the debugger stops in a listing that it writes
from the installed ROM. There is one for the 128K's and 512K's ROM, two for the Plus's three revisions, and one each for
the SE's, the SE FDHD's and the Classic's. The Classic's leaves out its startup disk. Your own source goes in
`Sdk\Roms\Macintosh` in Retrocore's data folder, as `PlusRom.asm`, `Rom64K.asm` or `SeRom.asm`, and comes before the
SDK's. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) says how these files and the listing work.

`Retrocore.Debug --symbols macintosh <folder>` makes the files again after a change to a source.

## What is not modeled

- The two serial ports send to a file or [a terminal](VSCode.md) and take what the host sends, and their
  far end is always ready, but for a [printer's](#printing), which holds the Macintosh while its buffer is full.
- The keyboard's two-key rollover.
- The 800K drive's holding back of its data while the line that sets the 400K drive's speed pulses.
- The format of a disk that the SE FDHD initializes as another kind than it is, such as a 720K disk as an 800K one: what
  is written so is lost as the disk comes out, and the image keeps what it had.
- Cards in the SE's processor-direct slot, which is empty; the Classic has no slot.
- The keyboards' own processors: the keyboards are modeled from their protocols and don't run Apple's firmware. The SE's
  Apple Desktop Bus transceiver runs its own.
- What the Classic's VIA line PA4 does, which selects one of the SE's internal drives: two calls of its screen driver
  set and clear it, and nothing in the documents or the rest of the ROM says for what.
- LocalTalk on the modem port, which Apple's drivers don't use.
