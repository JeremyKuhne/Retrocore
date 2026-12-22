# The Macintosh 128K, 512K, 512K enhanced and Plus

Retrocore's Macintosh is [`MacintoshMachine`](../src/Retrocore.Machines.Macintosh/MacintoshMachine.cs): Apple's
Macintosh of January 1984, a 68000 at 7.8336 MHz with 128 KB of memory, and the 512K of the same year, the same board
with 512 KB, and the Macintosh Plus of 1986, with 1, 2, 2.5 or 4 MB, a 128 KB ROM and a SCSI port. The 512K enhanced,
also of 1986, is the 512K with the Plus's ROM and floppy drive. Each has a 512-by-342 black-and-white screen, a keyboard
and mouse, one floppy drive or two (400K, and 800K on the Plus and the 512K enhanced), two serial ports, a clock with
parameter RAM and a speaker. They run Apple's ROMs, from dumps you supply, and start the Finder from a System disk's
image, the Plus from a SCSI hard disk's too. This guide covers launching them, what debugging them shows and what is not
modeled. [The plan](backlog/Macintosh.md) has how the machine was worked out from Apple's documents, and what comes
next. The Macintosh SE is built and tested, but can't be launched yet.

## Launching

**Retrocore: Start Machine…** in the editor and Start Machine in the desktop app list the Macintosh 128K, the Macintosh
512K, the Macintosh 512K enhanced and the Macintosh Plus, which start as they are, asking for a disk, or with a disk
image in the internal drive. A launch configuration names one with `"machine": "mac128k"`, `"mac512k"` or `"macplus"`,
the 512K enhanced being `"mac512k"` with `"model": "512ke"`. A project's target can name any of them as its machine,
that one as `mac512ke`, with `68000` as its CPU.

The ROMs are the two chips of MAME's `mac128k`, `mac512k`, `mac512ke` or `macplus` set, unzipped, in the folder
`romDirectory` names, else `RETROCORE_MAC_ROMS`, else the cache's `mac-roms/extract` folder, there or in the set's own
folder. The SDK has no source for them yet, so a launch needs them.

| Set | High bytes | Low bytes |
| --- | --- | --- |
| `mac128k` | `342-0220-a.u6d` | `342-0221-a.u8d` |
| `mac512k` | `342-0220-b.u6d` | `342-0221-b.u8d` |
| `mac512ke` | `342-0341-c.u6d` | `342-0342-b.u8d` |
| `macplus` | `342-0341-c.u6d` | `342-0342-b.u8d` |

| Option | What it does |
| --- | --- |
| `model` | The 512K's: `512k` (the default) or `512ke`, the 512K enhanced. |
| `ramKilobytes` | The Plus's memory: 1024 (the default), 2048, 2560 or 4096. |
| `disks` | DiskCopy 4.2 images (`.dc42` or `.image`), or raw ones, a disk's sectors alone (`.img` or `.dsk`), of 400K disks and, on the Plus and the 512K enhanced, 800K ones: the internal drive's, then the external one's. |
| `externalDrive` | Plugs in the external drive; on by default when `disks` has a second entry, else off. |
| `hardDisks` | The Plus's SCSI hard disks, up to seven raw images of their 512-byte blocks (`.img` or `.hda`), by their SCSI IDs from 0. A `null` leaves its ID's place empty. Without the option there is one empty place, ID 0. |
| `parameterMemory` | A file that keeps the clock chip's parameter RAM (20 bytes, or 256 on the Plus and the 512K enhanced), the Control Panel's settings, between sessions, as the battery does. It loads at the launch when it exists, and is saved as the session ends and, once the RAM has changed, at the recovery journal's checkpoints. |
| `time` | The clock's date and time to start at, as an ISO 8601 date and time; the host's by default. |
| `sound` | `speaker` (the default) or `off`. |
| `bootSeconds` | How long to run before stopping, from the reset entry. When the launch loads a program it is 5 by default, as the ROM tests memory and sets up the system first; on the Plus it is 13, 21, 25 or 37 with 1, 2, 2.5 or 4 MB, and on the 512K enhanced 9, as their ROM's memory test takes about 7 seconds a megabyte; else 0. |
| `screen` | `white` (the default), `green` or `amber`. |

A launch stops where the 68000's reset exception enters the ROM. Its program (`source` or `program`) loads into RAM at
`$010000` by default, where the 64 KB ROMs read a disk's boot blocks to, and the PC is set to that address. The program
runs in supervisor mode on the ROM's own stack: just below it, or with the 128 KB ROM at the middle of memory.

## The keyboard and the mouse

Letters, digits and symbols type the U.S. keyboard's keys, and Enter, Backspace and Tab its Return, Backspace and Tab.
The Macintosh has no Control key and no Escape: Ctrl with a letter types Command with it, such as Ctrl+Q for Command-Q.
The arrow keys are the Plus's; the other models' keyboard has none. The Plus's keypad isn't reached from the host's
keyboard, whose own keypad types the digits and symbols of the main keys. Typing presses Shift and Command only with a
character, so they can't be held while the mouse is clicked, and Option isn't reached yet.

In the editor, a click on the screen captures the mouse, and Esc lets it go. In the desktop app the pointer over the
picture moves the Macintosh's. Each dot the pointer moves is a step of the mouse. With the Control Panel's mouse
tracking on, the ROM moves its own pointer further when the mouse goes fast, so in the desktop app the two can drift
apart; pushing against the screen's edge brings them together. The key bar's Reset presses the reset switch.

## Disks

The drives save to their images: a DiskCopy 4.2 image with the 12 bytes of tags that each sector has, and a raw one
without them, which the Finder doesn't need. An image's size, not its name, says that it is raw: 409,600 bytes for a 400K
disk and 819,200 for an 800K one. **New Blank Image...** on a drive makes an empty 400K disk, or on the Plus and
the 512K enhanced an 800K one too, which the Finder asks to initialize. The Macintosh ejects disks itself, by its
software and not a button: a changed disk it ejects is kept, as `ejected`, until a `save`, `insertAgain` or `discard`
names it (see [Devices](Devices.md)).

A System disk for the 128K or 512K is a 400K disk, with System 1 to 3. The Plus starts from those of the first systems
too, and from 800K ones, up to System 6.0.8 at least, from which the 512K enhanced starts too.

### SCSI hard disks

A hard disk's image is the whole disk, its blocks from 0: the driver descriptor, the partition map, the driver and then
the volume, as Apple's formatting programs lay them out and other emulators' images have them. An image of a volume
alone doesn't start. With no floppy disk in, the ROM starts from the first hard disk it finds with a driver.

**New Blank Image...** on the SCSI disk's row makes an empty one, of 20 MB or any whole number of megabytes up to 256.
Apple HD SC Setup, on the System 6 Utilities disks, initializes it: the drive answers as a Seagate ST225N, one of
the drives that the program knows. Connect the disk before the Macintosh starts, as with a real one: the ROM looks for
disks only then.

## Debugging

Breakpoints, stepping and the call stack work in the ROM and in RAM, over the 68000's 24-bit addresses, as on the
[Lisa](Lisa.md). Addresses are read as the board decodes them now: until the ROM turns the overlay off, soon after a
reset, the ROM is at 0 and RAM at `$600000`.

The Toolbox and the Operating System are called with trap words, `$A000` to `$AFFF`, and the Disassembly view writes
them as *Inside Macintosh*'s macros, with their flags: `_GetNextEvent`, `_NewHandle ,SYS,CLEAR`. A trap is a call: a
step over runs its routine, and the call stack shows the macro with the routine it reached, as `(_GetNextEvent)` after
its name. A step out of a Toolbox routine stops after the word. The ROM's dispatcher calls an Operating System routine
itself, so there the macro is on the dispatcher's frame, and a step out stops in the dispatcher first. A word with
`,AUTOPOP`, which returns to the caller of the routine that holds it, is a jump to its routine, and a step over stops
there. A routine that pulls its return address into a register to drop its arguments, as many of the Toolbox's do, stays
in the call stack until it returns. The names cover the 128K ROM's traps too, which the 64 KB ROMs have only with
a system that adds them, such as one with HFS. The Memory view shows trap words as data.

The system's low-memory globals, such as `Ticks` at `$016A` and `ResErr` at `$0A60`, have *Inside Macintosh*'s names in
expressions and, once the ROM has turned the overlay off, in the Memory view and its listing, from the SDK's
[`LowMemory.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory.asm). The Plus and the 512K enhanced have the 128K
ROM's own too, from [`LowMemory128KRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory128KRom.asm), such as
`SysFontFam` at `$0BA6`.

## What is not modeled

- The two serial ports send to a file and take what the host sends, and their far end is always ready.
- The keyboard's two-key rollover.
