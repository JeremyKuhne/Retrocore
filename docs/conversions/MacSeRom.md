# The Macintosh SE's, SE FDHD's and Classic's ROMs: naming log

`src/Retrocore.Machines.Macintosh/Roms/SeRom.asm` and the files it includes: the Macintosh SE's 256K ROM (MAME's
`macse.rom`), version `$76`. The source has **the whole ROM**, all 262,144 bytes, in the maintained style, and assembles
to it byte for byte (`MacSeRomSourceTests`). `SeRom.cfg` places it at `$400000` for the editor.

With `FDHD_ROM = 1` it assembles to the Macintosh SE FDHD's ROM in the same way (`be06e171.rom`, October 1988), which
has the same version. [That ROM's section](#the-se-fdhds-rom) has what is different.

With `CLASSIC_ROM = 1` as well it is the Macintosh Classic's 512K ROM (1990), but for the startup disk in it.
[Its section](#the-classics-rom) has what is different.

`AdbTransceiver.asm` is the firmware of the SE's other chip with a ROM, the PIC1654 between the VIA and the Apple
Desktop Bus (342S0440-B): 512 words, which `Pic1654.asm` has the instructions for. It is checked in the same way.

The files named `PlusRom` are the [Macintosh Plus's ROM's](MacPlusRom.md) too, with `.if SE_ROM` where the two differ.
Those named `SeRom` are the SE's own.

| Module | What it has | Addresses |
| --- | --- | --- |
| `SeRom.Start.asm` | Reset and startup | `$400000` to `$400FE1` |
| `SeRom.SelfTest.asm` | The startup's wait, the sad Macintosh and the exceptions' vectors | `$400FE2` to `$4012C5` |
| `PlusRom.Errors.asm` | Exceptions and system errors | `$4012C6` to `$401659` |
| `PlusRom.Debugger.asm` | The debuggers | `$40165A` to `$4019E7` |
| `SeRom.Tests.asm` | The self-test and the testers' monitor | `$4019E8` to `$4029EB` |
| `SeRom.Bell.asm` | The bell | `$4029EC` to `$402AB5` |
| `PlusRom.Interrupts.asm` | Queues and interrupts | `$402AB6` to `$402CB5` |
| `PlusRom.Dispatcher.asm` | The trap dispatcher | `$402CB6` to `$402DB3` |
| `PlusRom.Devices.asm` | The Device Manager | `$402DB4` to `$403305` |
| `SeRom.Adb.asm` | The Apple Desktop Bus | `$403306` to `$403EE5` |
| `PlusRom.Events.asm` | The Operating System's Event Manager | `$403EE6` to `$40404B` |
| `SeRom.ScsiStart.asm` | The SCSI disks' drivers | `$40404C` to `$404293` |
| `PlusRom.FileQueue.asm` | The File Manager's queue | `$404294` to `$404697` |
| `PlusRom.Volumes.asm` | Mounting, writing out and ejecting volumes | `$404698` to `$405081` |
| `PlusRom.Directories.asm` | Finding volumes, and working directories | `$405082` to `$405843` |
| `PlusRom.FlatVolumes.asm` | Flat volumes | `$405844` to `$405A8B` |
| `PlusRom.Files.asm` | Finding, opening, making and changing files | `$405A8C` to `$40696F` |
| `PlusRom.FileData.asm` | Reading and writing files | `$406970` to `$40708B` |
| `PlusRom.Space.asm` | The space on a volume | `$40708C` to `$407B11` |
| `PlusRom.Catalog.asm` | A hierarchical volume's catalog | `$407B12` to `$4081A5` |
| `PlusRom.Trees.asm` | The trees of the extents' and the catalog's files | `$4081A6` to `$4091ED` |
| `PlusRom.Caches.asm` | The caches and reading and writing the disk | `$4091EE` to `$409895` |
| `PlusRom.Segments.asm` | The Segment Loader | `$409896` to `$409B75` |
| `PlusRom.Utilities.asm` | The Operating System's utilities | `$409B76` to `$40A3C9` |
| `PlusRom.Memory.asm` | The Memory Manager | `$40A3CA` to `$40B28B` |
| `PlusRom.BlockMove.asm` | Copying bytes | `$40B28C` to `$40B4FB` |
| `PlusRom.ToolEvents.asm` | The Toolbox Event Manager and the list of windows | `$40B4FC` to `$40B87F` |
| `PlusRom.Windows.asm` | The Window Manager | `$40B880` to `$40C853` |
| `PlusRom.Menus.asm` | The Menu Manager | `$40C854` to `$40D345` |
| `PlusRom.Controls.asm` | The Control Manager | `$40D346` to `$40D957` |
| `PlusRom.Resources.asm` | The Resource Manager | `$40D958` to `$40EEC9` |
| `PlusRom.Dialogs.asm` | The Dialog Manager | `$40EECA` to `$40FBB5` |
| `PlusRom.HandleCalls.asm` | Calls that change blocks of data, and the calls of an object's routines | `$40FBB6` to `$40FDF3` |
| `PlusRom.Numbers.asm` | Calculation with fixed point numbers | `$40FDF4` to `$41021B` |
| `PlusRom.Desk.asm` | Desk accessories, and what is made from resources | `$41021C` to `$4106E3` |
| `SeRom.TextEdit.asm` | TextEdit, the calls for editing short texts | `$4106E4` to `$410C3D` |
| `SeRom.TextLines.asm` | TextEdit, the drawing of a text's lines | `$410C3E` to `$411351` |
| `SeRom.TextChanges.asm` | TextEdit, the changes of a text | `$411352` to `$41216D` |
| `SeRom.TextStyles.asm` | TextEdit, the styles of a text | `$41216E` to `$4125F5` |
| `PlusRom.Scrap.asm` | The scrap | `$4125F6` to `$4127D9` |
| `SeRom.Printing.asm` | The Printing Manager's trap | `$4127DA` to `$4129D5` |
| `SeRom.Printer.asm` | The default volume, for the printer's file | `$4129D6` to `$4129FB` |
| `PlusRom.Quickdraw.asm` | QuickDraw's setting up, its drawing ports and what the rest of it uses | `$4129FC` to `$4131EB` |
| `PlusRom.Text.asm` | QuickDraw's text | `$4131EC` to `$413DD7` |
| `PlusRom.Lines.asm` | QuickDraw's pen and lines | `$413DD8` to `$4145ED` |
| `PlusRom.Rectangles.asm` | QuickDraw's rectangles | `$4145EE` to `$4149F3` |
| `PlusRom.Images.asm` | QuickDraw's copying of images and drawing of patterns | `$4149F4` to `$4153DF` |
| `PlusRom.Curves.asm` | QuickDraw's round rectangles, ovals and arcs | `$4153E0` to `$415EFF` |
| `PlusRom.Angles.asm` | QuickDraw's angles | `$415F00` to `$4160F1` |
| `PlusRom.Polygons.asm` | QuickDraw's polygons | `$4160F2` to `$416365` |
| `PlusRom.Regions.asm` | QuickDraw's regions | `$416366` to `$416A35` |
| `PlusRom.RegionEdges.asm` | The lines, edges and points of QuickDraw's regions | `$416A36` to `$416EFD` |
| `PlusRom.AddRegionEdges.asm` | Adding a region to the edges of another | `$416EFE` to `$416F7F` |
| `PlusRom.PackRegion.asm` | Making a region of its edges | `$416F80` to `$417047` |
| `PlusRom.ImageCalls.asm` | QuickDraw's calls for images, masks, scrolling and packed data | `$417048` to `$4177DD` |
| `PlusRom.Stretch.asm` | QuickDraw's copying of images to another size | `$4177DE` to `$41804B` |
| `PlusRom.Pictures.asm` | QuickDraw's calls for pictures | `$41804C` to `$418393` |
| `PlusRom.Playback.asm` | Doing a picture's calls again | `$418394` to `$418A03` |
| `PlusRom.Keeping.asm` | Keeping QuickDraw's calls in a picture | `$418A04` to `$418C9D` |
| `PlusRom.Scaling.asm` | QuickDraw's mapping of points from a rectangle to another | `$418C9E` to `$418D6F` |
| `PlusRom.Cursor.asm` | The cursor | `$418D70` to `$41914F` |
| `SeRom.Fonts.asm` | The Font Manager's work for QuickDraw | `$419150` to `$419831` |
| `SeRom.FontSearch.asm` | The search for a font | `$419832` to `$419D01` |
| `SeRom.FontCalls.asm` | The Font Manager's calls for programs | `$419D02` to `$419FFD` |
| `PlusRom.Packages.asm` | The packages' calls and the dates | `$419FFE` to `$41A19B` |
| `SeRom.Scsi.asm` | The SCSI Manager | `$41A19C` to `$41A95B` |
| `PlusRom.TimeManager.asm` | The timer's tasks, the TimeManager | `$41A95C` to `$41AA9B` |
| `SeRom.PackedTraps.asm` | The traps' routines | `$41AA9C` to `$41AF1B` |
| `SeRom.RomMap.asm` | The resources' map | `$41AF1C` to `$41B119` |
| `PlusRom.ElementaryPackage.asm` | The package for elementary functions | `$41B11A` to `$41C17F` |
| `PlusRom.FloatingPointPackage.asm` | The package for floating-point numbers | `$41C180` to `$41D33F` |
| `PlusRom.DecimalPackage.asm` | The package for numbers as text | `$41D340` to `$41D88D` |
| `SeRom.Makers.asm` | The makers' pictures | `$41D88E` to `$431BA5` |
| `PlusRom.Serial.asm` | Opening and closing the serial drivers | `$431BA6` to `$431F33` |
| `PlusRom.SerialCalls.asm` | The serial drivers' calls and interrupts | `$431F34` to `$4324A1` |
| `SeRom.Atp.asm` | AppleTalk's transactions | `$4324A2` to `$433121` |
| `PlusRom.Mpp.asm` | AppleTalk's calls and datagrams | `$433122` to `$4334F1` |
| `PlusRom.AppleTalkLink.asm` | AppleTalk's packets on the line | `$4334F2` to `$433B33` |
| `PlusRom.MppOpen.asm` | Opening and closing AppleTalk | `$433B34` to `$433F21` |
| `SeRom.Names.asm` | Names in an AppleTalk network | `$433F22` to `$434677` |
| `PlusRom.SonyDriver.asm` | The disk's driver, its calls | `$434678` to `$434F45` |
| `PlusRom.SonyDrives.asm` | The disk's driver, its drives | `$434F46` to `$43561B` |
| `SeRom.DriveIcons.asm` | The disk drives' icons | `$43561C` to `$435ABF` |
| `PlusRom.SonySectors.asm` | The disk's driver, finding and reading sectors | `$435AC0` to `$435E11` |
| `PlusRom.SonyWriting.asm` | The disk's driver, writing sectors | `$435E12` to `$435FAD` |
| `PlusRom.SonyFormatting.asm` | The disk's driver, formatting and verifying | `$435FAE` to `$4363B5` |
| `PlusRom.HardDisk20.asm` | The disk's driver, the Hard Disk 20 | `$4363B6` to `$436C87` |
| `PlusRom.Sound.asm` | The sound's driver | `$436C88` to `$43701F` |
| `SeRom.Xpp.asm` | AppleTalk's sessions with file servers | `$437020` to `$437A27` |
| `SeRom.Buttons.asm` | The buttons' definition procedure | `$437A28` to `$437D51` |
| `SeRom.ScrollBar.asm` | The scroll bars' definition procedure | `$437D52` to `$43824B` |
| `SeRom.KeyMaps.asm` | The keys' codes and characters | `$43824C` to `$43884B` |
| `SeRom.MenuBar.asm` | The menu bar's definition procedure | `$43884C` to `$438DF9` |
| `PlusRom.MenuDefinition.asm` | The menus' definition procedure | `$438DFA` to `$439209` |
| `SeRom.RoundedWindow.asm` | The definition procedure for windows with round corners | `$43920A` to `$4395A3` |
| `PlusRom.WindowDefinition.asm` | The windows' definition procedure | `$4395A4` to `$439C3F` |
| `SeRom.FontsAndCursors.asm` | The cursors and the fonts | `$439C40` to `$43CBA7` |
| `SeRom.End.asm` | The makers' initials and the date | `$43CBA8` to `$43FFFF` |
| `SeRom.Variables.asm` | The low memory that the SE's ROM has where the Plus's has none, or something else | |

The other files for low memory, the hardware, records, codes and trap words are the Plus's, with
`LowMemory256KRom.asm` for the low memory that came with the SE.

## The SE FDHD's ROM

91% of this ROM's bytes are the SE's, at the same places. Outside of the driver only the checksums, the step before the
memory's test and the end differ. The driver goes on after the fonts:

| Module | What it has | Addresses |
| --- | --- | --- |
| `PlusRom.SonyDriver.asm` | The disk's driver, its calls | `$434678` to `$435111` |
| `PlusRom.SonyDrives.asm` | Its drives | `$435112` to `$43586F` |
| `PlusRom.SonyWriting.asm` | Writing sectors on 400K and 800K disks | `$435870` to `$435A17` |
| `SeRom.SwimDrives.asm` | The SWIM, as an IWM and as an ISM | `$435A18` to `$435D93` |
| `SeRom.MfmSectors.asm` | Reading, writing and formatting 720K and 1.4 MB disks | `$435D94` to `$4362EB` |
| `PlusRom.HardDisk20.asm` | The Hard Disk 20 | `$4362EC` to `$436BC5` |
| `SeRom.DriverJumps.asm` | The jumps between the driver's two parts | `$436BC6` to `$436C87` |
| `SeRom.SecondPart.asm` | The makers' initials, and the tables of the driver's second part | `$43CBA8` to `$43D091` |
| `PlusRom.SonySectors.asm` | Finding and reading sectors on 400K and 800K disks | `$43D092` to `$43D3FD` |
| `PlusRom.SonyFormatting.asm` | Formatting and verifying | `$43D3FE` to `$43D87D` |
| `SeRom.DriveIcons.asm` | The drives' icons | `$43D87E` to `$43DD35` |
| `SeRom.End.asm` | A step before the memory's test, the makers' initials and the date | `$43DD36` to `$43FFFF` |

The names of the ISM's registers and modes go by Apple's specification of the SWIM. Those of the driver's later calls are
from what they do, as *Inside Macintosh* doesn't have them.

- From much of one part to the other is more than 32 KB, so they call each other through tables of jumps, each way (`Far`).
- The driver works with an IWM too: it writes to the ISM's phases, and looks if they keep it (`FindSwim`).
- It takes a disk for one of high density by its hole alone. A disk with the hole that is formatted as one of 400 or
  800 KB gives the error -400 (`FindDiskFormat`).
- A disk is formatted by the format that the call names, but the driver only knows whether it is one of high density
  after a read has looked at it. Without a format it stays with GCR or MFM as the disk was, and takes two sides if the
  drive has two heads (`FormatDisk`).
- The status calls 6 and 10 say which formats a drive has, and what it and its controller are (`ListFormats`,
  `GetController`).

## The Classic's ROM

MAME's `macclasc` set has it, in one chip. Its first half is the SE FDHD's ROM changed in place, so that most of what
stayed is at the same addresses: where a change needs room, it goes through a table of jumps to a new part after the
disk driver's. The network's drivers and a part of the startup disk have the place of the
makers' pictures.

| Module | What it has | Addresses |
| --- | --- | --- |
| `SeRom.NetStart.asm` | The driver `.netBOOT`, the network's startup drive | `$41D924` to `$41E309` |
| `SeRom.AppleTalkStart.asm` | The driver `.ATBOOT`, starting from an AppleTalk server | `$41E30A` to `$41EECD` |
| `SeRom.Digest.asm` | The digest of the server's program | `$41EECE` to `$4218A1` |
| `SeRom.StartImage.asm` | The server's program, and AppleTalk's links | `$4218A2` to `$421DEF` |
| `SeRom.CLibrary.asm` | What the programs in C call | `$421DF0` to `$4225E9` |
| `SeRom.ClassicJumps.asm` | The jumps between the new part and the rest | `$43E000` to `$43E03B` |
| `SeRom.Brightness.asm` | The driver `.Screen`, the screen's brightness | `$43E03C` to `$43E1BD` |
| `SeRom.RomDisk.asm` | The driver `.EDisk`, the disk in the ROM | `$43E1BE` to `$43E9F5` |
| `SeRom.BurnIn.asm` | The self-tests for burning in | `$43E9F6` to `$43F747` |
| `SeRom.ClassicStart.asm` | The model, the drivers' opening and the disk driver's changes | `$43F748` to `$43FFFF` |

**What isn't here.** The disk has System 6.0.3 and a Finder, so it is Apple's software like the disk images that the
tests start from, and not the machine's ROM (MSE-D4). `$422924` to `$431B29` and `$440000` to `$47FFFF`, its two parts,
are zeros. The header's sum of the first half and its sums of that half's even and odd bytes go over the first part, so
the source has its own (`CLASSIC_CHECKSUM`). The tests compare everything else with the dump, and the debugger takes
Apple's own ROM for this source as well.

No document that names this code's routines is at hand. Apple's developer note on the Classic has the box number, the
brightness and the ROM's size, and *Inside Macintosh* what the C libraries' routines call.

- The ROM knows the Classic by the VIA's PA3, which reads low there (`FindModel`).
- `.Screen` keeps the brightness in the clock chip, and sets it by the bytes that set the speed of a 400K drive in older
  models. Two of its calls set and clear the VIA's PA4, for which nothing in the ROM has a use (`BrightnessControl`).
- `.EDisk` looks for disks in memory at each 64 KB, and takes blocks packed in three ways: inverted, by `PackBits` in
  rows of 64 bytes, and with a list of the 16 most frequent bytes. One block of the ROM's disk isn't on it, but comes
  from the clock chip: the settings of AppleShare Prep, for the name of a server (`SeRom.RomDisk.asm`).
- With the VIA's PA0 low at a reset and a mark in the clock chip's memory, the ROM tests the board as often as that
  memory says, and leaves the results there (`TestForHours`).
- The network's drivers ask servers of the type "BootServer" for a program and check it by its digest. That is Snefru by
  Ralph Merkle, with one pass where it has at least two, and with the length in each block (`SeRom.Digest.asm`). A
  separate program written from Snefru's description gives the same digest. The start is off as the machine leaves the
  factory.
- The self-test of the SWIM wants one of the parameters back without a bit that it has written, and its next tests all
  of them with every bit. No document says that the chip loses one, so the SWIM here fails this test (`TestSwim`).
- What was left over from the picture that the drivers replaced still fills the space from `$4225EA` to `$422923`.

**How it was checked**, besides the bytes: the tests run the startup, the calls of `.Screen` and `.EDisk`, with the
whole disk read from Apple's ROM, the digest and a round of the self-tests for burning in, and check what the routines
say that they keep (`MacSeRomSourceTests`). The start from a server runs with a server that the tests have, up to the
startup blocks that it sends (`MacLocalTalkTests`). **What comes after that, mounting the server's volume, and starting
over a network card or a later AppleTalk's links are only checked by their bytes and by reading**, and so are the C
libraries' routines for them.

## Sources and citations

They are [the Plus's](MacPlusRom.md#sources-and-citations), and these:

- **INSIDEMAC5**: *Inside Macintosh*, Volume V: the Apple Desktop Bus, TextEdit's styles, the Font Manager, the SCSI
  Manager, the drivers .ATP and .XPP, the menu bar's definition procedure, and low memory's names.
- **GMFH**: the *Guide to the Macintosh Family Hardware*, for the SCSI chip, the Apple Desktop Bus and the lines
  between the VIA and the transceiver.
- **GIPIC83**: General Instrument's data manual for the PIC1654's instructions.

No listing of the ROM is at hand. The names of traps, of low memory and of the chips' registers are historical, and
every other name is this source's own.

## How it was done

1. **Tracing the code**, from the reset, the packed table of traps at `$41AA9C`, the map of the ROM's resources, vectors
   and handlers, as for the Plus's.
2. **Lining it up with the Plus's.** A script lined up the two disassemblies, instruction by instruction, and put the
   differences in the Plus's files where most of a file is the same. The files that differ more were written anew from
   a first draft with the names and comments that carried over. What they have now comes from reading this ROM's code.
3. **Rereading.** Every routine of a shared file that differs in the SE was read again, so that its description holds in
   both builds, or has one for each.
4. **Checking.** The bytes, against the digests and the dumps. Then what routines say that they keep, by running them:
   the startup, from the reset to a disk's program, with a disk that it can't start from, after the settings name a
   drive, and with a wrong byte to the sad Macintosh; the managers, QuickDraw and the drivers as
   [for the Plus](MacPlusRom.md#how-it-was-done), and besides them the calls for texts with several styles, the
   Apple Desktop Bus and a program's own menu bar (`MacSeRomSourceTests`, and the SE's rows in `MacPlusRomSourceTests`
   for the File Manager and the start of System 4.1). They found twelve comments that were right for the Plus's ROM or
   for neither. The transceiver's instructions have a test for each macro (`Pic1654MacroTests`).

   Nearly every routine that says what it keeps is checked there, but for those that the tests list with the reason.
   AppleTalk's drivers open, find a node number, and look up and register names with another Macintosh's
   (`MacLocalTalkTests`); **the rest of AppleTalk is only checked by its bytes and by reading**, and so are the
   printing, the makers' pictures and the testers' monitor.

## Decisions

The drafter's, recorded for the owner's review.

- MSE-D1 (2026-12-23). The two ROMs share a file where most of it is the same, with `.if SE_ROM`, unlike the
  [64K ROM's](Mac64KRom.md#decisions), which has only about a fifth in common with the Plus's. 110,430 of the bytes come
  from shared files. Of the other 151,714, the makers' pictures are 82,712, the cursors and fonts 12,136, and the
  makers' initials 13,400.
- MSE-D2 (2026-12-23). A file that has as much of `.if` as of code is split: TextEdit, the Font Manager, the SCSI
  Manager and the startup are the SE's own. `PlusRom.Scrap.asm`, `.AddRegionEdges`, `.PackRegion` and `.TrapEntries`
  are apart in the Plus's source since then, as the SE has them in another place or needs them alone.
- MSE-D3 (2026-12-23). The transceiver's firmware is a source too, so that the SE runs without any dump.
- MSE-D4 (2026-12-24). The startup disk in the Classic's ROM stays out of the source: it is a disk with Apple's System
  and Finder, not the machine's code. A launch from the SDK's build has no such disk, and one from the dump has it.

## What the code shows

What the [Plus's log](MacPlusRom.md#what-the-code-shows) says of the routines that both ROMs have is mostly true here
too. This is what is only here, or what this ROM has put right.

- The ROM has four photographs of the people who made the machine, a third of its bytes, and a program that shows them.
  Nothing starts it (`ShowMakers`).
- When a tester connects two lines of the VIA, the self-test ends in a monitor that takes commands from the modem port
  (`TestMonitor`). A program can call it, or one of the tests, with a trap that *Inside Macintosh* doesn't list
  (`RunSelfTest`).
- The startup waits for a SCSI disk with the ID 0 for 15 seconds, or as long as a byte of the parameter memory says, and
  the `InternalWait` trap changes that. Its codes 8 and 9 have no routines, but aren't refused:
  they take the code after the table for an offset.
- When a SCSI disk has something to report at the end of a read, the startup is to read once more, but leaves the first
  try's bytes on the stack, and so can't return (`ReadScsiBlocks`).
- The driver .XPP takes a call out of the driver's requests again when a command goes on, though it isn't there any
  more (`TakeXppCall`). Requests that wait are lost.
- The answers to a search for names lose the call's address when a name is kept after one was dropped as a duplicate
  (`AnswerListener`).
- The `SetFractEnable` trap has a routine, but no entry in the trap table. System 4.1 sets it.
- Without room on the stack, `FindCharacterRoutine` gets a block of the wrong size, and gives back a wrong address.
- A drive that can't be read is meant to be left out from then on, but the change isn't stored (`LeaveOutDrive`).
- `GetIndADB` gives 0, and not an error, for a number after the last device.
- TextEdit's styles are an earlier version than *Inside Macintosh*, Volume V, describes: `TEDispatch` has the selectors
  0 to 5 only, and doesn't check for others. With just an insertion point, `TESetStyle` does nothing, so that there is
  no style for what is typed next. It adds to the size only when nothing else is to change, and takes `$0987`, the
  address of the system's font size, for a size of 0, and not the size that is there.
- Pasting styles compares a style from the wrong place on, so that one that the text has already isn't found, and the
  table gets another copy.
- The Menu Manager lets a definition procedure draw the menu bar, the ROM's resource 'MBDF' 0 unless a program names
  another (`InitProcMenu`). But the ROM calls its own all the same.
- The code for the color tables of windows and controls is there, which the Macintosh II has traps for. No trap leads to
  it here.
- `FixRound`, `Frac2Fix`, the order of the Time Manager's writes to the VIA's timer and the corners of a region that is
  added to another's edges are right here, and wrong in the Plus's.
- The Font Manager looks for another font when one isn't there or can't be loaded, up to the system's in the ROM. Two
  steps of that search go wrong: the application's font is taken once more where the system's was found, and the search
  from `SwapFont` uses a frame that isn't there.
- System 4.1 has its own routines for many of the Toolbox's traps on the SE too, and its own definition procedure for
  menus. The managers' test puts the ROM's back.
- The transceiver repeats the last Talk by itself every 10 milliseconds or so while the VIA's lines are idle.