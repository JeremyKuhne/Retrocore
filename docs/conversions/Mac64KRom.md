# The Macintosh 128K's and 512K's ROM: naming log

`src/Retrocore.Machines.Macintosh/Roms/Rom64K.asm` and the `Rom64K.*.asm` it includes: the first Macintoshes' 64K ROM,
version `$69`, as the Macintosh 512K has it (342-0220-B and 342-0221-B) or, with `MODEL` 128, as the first Macintosh
does (342-0220-A and 342-0221-A). The source has the whole ROM, all 65,536 bytes, in the maintained style, and assembles
to both byte for byte (`Mac64KRomSourceTests`). `Rom64K.cfg` places it at `$400000` for the editor. The addresses here
are the 512K's.

| Module | What it has | Addresses |
| --- | --- | --- |
| `Rom64K.Start.asm` | The ROM's header, the reset, setting up the system and starting from a disk | `$400000` to `$400677` |
| `Rom64K.SelfTest.asm` | The self-test | `$400678` to `$400903` |
| `Rom64K.Errors.asm` | System errors | `$400904` to `$400B1F` |
| `Rom64K.Interrupts.asm` | Queues and interrupts | `$400B20` to `$400D37` |
| `Rom64K.Cursor.asm` | The cursor | `$400D38` to `$401017` |
| `Rom64K.Dispatcher.asm` | The trap dispatcher | `$401018` to `$4010C3` |
| `Rom64K.Devices.asm` | The Device Manager | `$4010C4` to `$401521` |
| `Rom64K.Keyboard.asm` | The keyboard driver | `$401522` to `$40168F` |
| `Rom64K.SonyDriver.asm` | The disk's driver, its calls | `$401690` to `$401B3D` |
| `Rom64K.SonyDrives.asm` | The disk's driver, its drives | `$401B3E` to `$40206F` |
| `Rom64K.SonySectors.asm` | The disk's driver, sectors | `$402070` to `$402551` |
| `Rom64K.Serial.asm` | Opening the serial drivers | `$402552` to `$402705` |
| `Rom64K.SerialCalls.asm` | The serial drivers' calls and interrupts | `$402706` to `$402AAF` |
| `Rom64K.Memory.asm` | The Memory Manager | `$402AB0` to `$4033F9` |
| `Rom64K.BlockMove.asm` | Copying bytes | `$4033FA` to `$4034AD` |
| `Rom64K.Sound.asm` | The sound's driver | `$4034AE` to `$40377B` |
| `Rom64K.Events.asm` | The Operating System's Event Manager | `$40377C` to `$4038D3` |
| `Rom64K.FileQueue.asm` | The File Manager's queue | `$4038D4` to `$4039B7` |
| `Rom64K.Volumes.asm` | Mounting, writing out and ejecting volumes | `$4039B8` to `$403EDB` |
| `Rom64K.Files.asm` | Finding, opening, making and changing files | `$403EDC` to `$404449` |
| `Rom64K.FileData.asm` | Reading and writing files | `$40444A` to `$404965` |
| `Rom64K.Space.asm` | The space on a volume | `$404966` to `$404B43` |
| `Rom64K.Segments.asm` | The Segment Loader | `$404B44` to `$404D4B` |
| `Rom64K.Utilities.asm` | The Operating System's utilities | `$404D4C` to `$405099` |
| `Rom64K.PackedTraps.asm` | The table that the trap dispatcher's is made from, a word or a byte for each trap | `$40509A` to `$405339` |
| `Rom64K.Quickdraw.asm` | QuickDraw's setting up, its drawing ports and what the rest of it uses | `$40533A` to `$405C05` |
| `Rom64K.Text.asm` | QuickDraw's text | `$405C06` to `$40670F` |
| `Rom64K.Lines.asm` | QuickDraw's lines and its pen | `$406710` to `$406F1B` |
| `Rom64K.Rectangles.asm` | QuickDraw's rectangles | `$406F1C` to `$407341` |
| `Rom64K.Images.asm` | QuickDraw's drawing of images and patterns | `$407342` to `$407C89` |
| `Rom64K.Curves.asm` | QuickDraw's round rectangles, ovals and arcs | `$407C8A` to `$40882F` |
| `Rom64K.Angles.asm` | QuickDraw's angles | `$408830` to `$408A93` |
| `Rom64K.Polygons.asm` | QuickDraw's polygons | `$408A94` to `$408D17` |
| `Rom64K.Regions.asm` | QuickDraw's regions | `$408D18` to `$409449` |
| `Rom64K.RegionEdges.asm` | The lines, edges and points of QuickDraw's regions | `$40944A` to `$409A1D` |
| `Rom64K.ImageCalls.asm` | QuickDraw's calls for images, scrolling and packed data | `$409A1E` to `$409E2B` |
| `Rom64K.Stretch.asm` | QuickDraw's copying of images to another size | `$409E2C` to `$40A4DB` |
| `Rom64K.Pictures.asm` | QuickDraw's calls for pictures | `$40A4DC` to `$40A80D` |
| `Rom64K.Playback.asm` | Doing a picture's calls again | `$40A80E` to `$40AE83` |
| `Rom64K.Keeping.asm` | Keeping QuickDraw's calls in a picture | `$40AE84` to `$40B135` |
| `Rom64K.Scaling.asm` | QuickDraw's mapping of points from a rectangle to another | `$40B136` to `$40B249` |
| `Rom64K.Fonts.asm` | The Font Manager's work for QuickDraw | `$40B24A` to `$40B413` |
| `Rom64K.FontSearch.asm` | The search for a font | `$40B414` to `$40B5B1` |
| `Rom64K.FontCalls.asm` | The Font Manager's calls for programs | `$40B5B2` to `$40B68F` |
| `Rom64K.ToolEvents.asm` | The Toolbox Event Manager and the list of windows | `$40B690` to `$40B8F5` |
| `Rom64K.Windows.asm` | The Window Manager | `$40B8F6` to `$40C763` |
| `Rom64K.Menus.asm` | The Menu Manager | `$40C764` to `$40D15D` |
| `Rom64K.Controls.asm` | The Control Manager | `$40D15E` to `$40D723` |
| `Rom64K.Resources.asm` | The Resource Manager | `$40D724` to `$40E435` |
| `Rom64K.Dialogs.asm` | The Dialog Manager | `$40E436` to `$40EE31` |
| `Rom64K.HandleCalls.asm` | Calls that change blocks of data | `$40EE32` to `$40EF29` |
| `Rom64K.Desk.asm` | Desk accessories, and what is made from resources | `$40EF2A` to `$40F38F` |
| `Rom64K.TextEdit.asm` | TextEdit, the editing of short texts | `$40F390` to `$40FCE1` |
| `Rom64K.Packages.asm` | The scrap, the packages' calls and the dates | `$40FCE2` to `$40FFFF` |
| `Rom64K.Variables.asm` | The low memory that only this ROM uses, or uses in another way than the Plus's | |

The files for low memory, the hardware, records, codes and trap words are the ones that the
[Plus's source](MacPlusRom.md) has: `LowMemory.asm`, and `PlusRom.Variables.asm`, `.Hardware`, `.Parameters`,
`.DrawingTypes`, `.ToolboxTypes` and `.Traps`.

## Sources and citations

They are [the Plus's](MacPlusRom.md#sources-and-citations), but for Volume IV of *Inside Macintosh*, which is
about the Macintosh Plus and the 512K enhanced; only the names of some results and of a permission are cited from it. No
listing of the ROM is at hand, and Apple's own source of QuickDraw, which the Computer History Museum has, was not
looked at.

## How it was done

1. **Tracing the code**, from the reset, the packed table of traps at `$40509A`, vectors and handlers, as for the
   Plus's.
2. **Lining it up with the Plus's.** The Plus's ROM grew out of this one, so its source gave the first draft: a script
   lined up the two disassemblies, instruction by instruction, and carried names, comments and constants over to the
   code that is the same, some 72% of the instructions. The rest was read and written from this ROM's code. The file
   system is the least alike: this ROM has flat volumes only, without the caches, trees and extents.
3. **Checking.** The bytes, against the digests and the dumps. Then what routines say that they keep, by running them
   with the Plus's own tests, on a Macintosh 512K: from the reset to the search for a disk, and with a wrong byte to the
   sad Macintosh; System 1.1's start; the File Manager's volumes and files; QuickDraw's drawing, and the same drawing
   from a picture; the Toolbox's and the Memory Manager's calls from a program; and the drivers for the sound, the
   serial ports and the disks (`Mac64KRomSourceTests` and the rows for the 512K in `MacPlusRomSourceTests`). They found
   comments that were right for the Plus's ROM and not for this one.

   Nearly every routine that says what it keeps is checked there. Those of the system errors' alerts and of the trap
   dispatcher, and most of the cursor's, aren't, nor are those that the tests list. Twelve that read and write a
   volume's blocks and look through its directory aren't checked, as they go back into their caller's caller while the
   disk is read, and end in an interrupt. `WaitWithTimer`, `MoveHeads`, `FindTrack0` and `FindSpeeds` wait with a
   timer's interrupt or go back to another place than they were called from. The differences of the 128K's ROM are only
   checked from the reset to the search for a disk, as the tests' own program needs more memory than it has.

## Decisions

The drafter's, recorded for the owner's review.

- M64-D1 (2026-12-23). One source for both ROMs, with `MODEL`, as they differ in 57 bytes.
- M64-D2 (2026-12-23). Its own files, and not conditions in the Plus's: only about a fifth of the code is in routines
  that are the same in both, and the modules' order differs. A routine that both ROMs have has the same name in both,
  and what is the same in it has the same comment.
- M64-D3 (2026-12-23). The definitions are shared, under the Plus's file names, since neither ROM's needs differ there.

## What the code shows

What the [Plus's log](MacPlusRom.md#what-the-code-shows) says of the routines that both ROMs have is mostly true here
too. This is what is only here, or what the Plus's ROM has put right.

- The 128K's ROM and the 512K's differ in the checksum, in how the disk's driver looks for track 0 (the first takes a
  step inward before it goes outward, 82 steps at most and not 80, doesn't see that the drive is off when it checks
  the IWM's mode, and goes on to the track that it wants right away), and in the clock's routine, which in the first
  lets the serial chip's interrupt in while it talks to the clock chip.
- `FlushVol` and `UnmountVol` are meant to clear the rest of the last block of a volume's map, but the test is the wrong
  way round. What the buffer had stays there, and if the map ends just with its block, the 32 KB before the
  buffer's start and those after it are cleared, all but that block.
- `Eject` without such a volume takes the number for a drive's. So with a name that has no letters, which is a bad one,
  it writes nothing out, still ejects the disk of the drive with that number, and gives no error (a test run showed it).
- `Allocate` on a volume without any free block takes the block 0 for a free one: the file's last block then counts as
  free, an entry is written 32 KB after the map's start, and the volume has 65,535 free blocks.
- `LoadSeg` is meant to leave a segment's entries alone if they are jumps already, but looks at the word after the
  instruction, and so always sets them.
- `LodeScrap` makes the scrap's block and says that it is in memory, but reads no bytes of the file. The Plus's ROM puts
  this right.
- `SetFontLock` frees the last font at once, where the Plus's only lets its memory be taken.
- A resource whose length has bit 15 set, as 32,768 bytes, is written with a length of 0.
- `RectInRgn` can give a wrong answer for a rectangle far from column 0.
- `TextBox` doesn't check that it got memory for the text.
- `GetVolInfo` leaves the bit that files are open in the volume's own attributes.
- `Close` for the disk's driver marks it as closed, though it goes on working. The Plus's returns an error.
- `CopyBits` with a region keeps the picture's code for an image without one, `$90` and not `$91`, so that the picture's
  drawing takes the region's data for the image's.
- `ClearScreen` clears two lines more than the screen has.
- `AddResMenu` and `InsertResMenu`, if all of the resources' names are left out, go on with what the caller had in A4.
- `UpdateResFile`, when it makes a file without any resource left shorter, changes the data's length by what the caller
  had in D7.
- `OpenResFile`, when it reads a file's map, leaves resources to be loaded, whatever `SetResLoad` had asked for.
- TextEdit starts the next line at the text's start if not even one character fits in a line.
- The drivers' completion routines may change more registers than *Inside Macintosh* lets them: the File Manager's own
  goes on with the call that waits.
- `FlushEvents` takes all of the kinds that it is asked for. The Plus's leaves those that a variable tells it to.
- There is no debugger in the ROM, no disk formatting in the disk's driver, and no control calls of the serial drivers
  above 12.
