# The Macintosh Plus's ROM: naming log

`src/Retrocore.Machines.Macintosh/Roms/PlusRom.asm` and the `PlusRom.*.asm` it includes: the Macintosh Plus's 128K ROM,
revision 3 (342-0341-C and 342-0342-B), which the 512K enhanced can also have. The source is **being written from the
ROM's start on**, in the maintained style, a module at a time, and assembles byte for byte to the ROM's first bytes, up
to its `SourceEnd` (`MacPlusRomSourceTests`). `PlusRom.cfg` places it at `$400000` for the editor.

| Module | What it has | Addresses |
| --- | --- | --- |
| `PlusRom.Start.asm` | The ROM's header, the reset, the clock chip, the startup bell, setting up the system and starting from a disk | `$400000` to `$400D75` |
| `PlusRom.SelfTest.asm` | The tests of the ROM and memory, the startup's icons and the exceptions' vectors | `$400D76` to `$401081` |
| `PlusRom.Errors.asm` | The exceptions, system errors and their alerts, and `SysBeep` | `$401082` to `$401451` |
| `PlusRom.Debugger.asm` | The debugger on the screen, and the one at the end of a serial cable | `$401452` to `$4019C9` |
| `PlusRom.Interrupts.asm` | Queues, the interrupts of the VIA and the serial chip, and the vertical blanking | `$4019CA` to `$401C89` |
| `PlusRom.Cursor.asm` | The cursor's routines | `$401C8A` to `$401F49` |
| `PlusRom.Dispatcher.asm` | The trap dispatcher, and reading and changing its tables | `$401F4A` to `$40202F` |
| `PlusRom.Devices.asm` | The Device Manager: calling drivers, their queues, installing and removing them | `$402030` to `$402567` |
| `PlusRom.Keyboard.asm` | The keyboard's driver | `$402568` to `$4026EB` |
| `PlusRom.Events.asm` | The Operating System's event queue | `$4026EC` to `$402851` |
| `PlusRom.FileQueue.asm` | The File Manager's queue, `HFSDispatch`, and asking for a disk | `$402852` to `$402C4F` |
| `PlusRom.Volumes.asm` | The File Manager's volumes: mounting, checking, writing out, ejecting | `$402C50` to `$4035FB` |
| `PlusRom.Directories.asm` | Finding the volume of a call, information about volumes, and working directories | `$4035FC` to `$403DA9` |
| `PlusRom.FlatVolumes.asm` | The volumes of the first Macintoshes' file system | `$403DAA` to `$403FF1` |
| `PlusRom.Files.asm` | Opening, making, renaming, moving and deleting files, and what the disk has about them | `$403FF2` to `$404ECD` |
| `PlusRom.FileData.asm` | Reading and writing files, their marks and ends, and closing them | `$404ECE` to `$4055DF` |
| `PlusRom.Space.asm` | The allocation blocks of both kinds of volume, and the extents | `$4055E0` to `$406043` |
| `PlusRom.Catalog.asm` | A hierarchical volume's catalog | `$406044` to `$4066DB` |
| `PlusRom.Trees.asm` | The B*-trees of the extents' and the catalog's files | `$4066DC` to `$407699` |
| `PlusRom.Caches.asm` | The caches, and reading and writing the disk | `$40769A` to `$407D3F` |
| `PlusRom.ScsiStart.asm` | Loading and starting the SCSI disks' drivers | `$407D40` to `$407E57` |
| `PlusRom.PackedTraps.asm` | The table that the trap dispatcher's tables are made from, from 1 to 5 bytes for each trap | `$407E58` to `$4082C5` |
| `PlusRom.Quickdraw.asm` | QuickDraw's small routines: bits, colors, patterns, the loops that draw a line through a mask, ports and points | `$4082C6` to `$408AB5` |
| `PlusRom.Text.asm` | Drawing and measuring text | `$408AB6` to `$409667` |
| `PlusRom.Lines.asm` | Lines and the pen | `$409668` to `$409E7D` |
| `PlusRom.Rectangles.asm` | Drawing and calculating with rectangles | `$409E7E` to `$40A283` |
| `PlusRom.Images.asm` | Copying images, straight and through a mask | `$40A284` to `$40AC6F` |
| `PlusRom.Curves.asm` | Rounded rectangles, ovals and arcs | `$40AC70` to `$40B78F` |
| `PlusRom.Angles.asm` | Angles and slopes | `$40B790` to `$40B981` |
| `PlusRom.Polygons.asm` | Polygons | `$40B982` to `$40BBF5` |
| `PlusRom.Regions.asm` | Drawing and calculating with regions | `$40BBF6` to `$40C2C5` |
| `PlusRom.RegionEdges.asm` | What regions are made of: combining, sorting and packing their points | `$40C2C6` to `$40C8CB` |
| `PlusRom.ImageCalls.asm` | The traps for images: `CopyBits`, `CopyMask`, `SeedFill`, `CalcMask`, `ScrollRect`, packing | `$40C8CC` to `$40D061` |
| `PlusRom.Stretch.asm` | Copying an image to another size | `$40D062` to `$40D8CF` |
| `PlusRom.Pictures.asm` | Making and drawing pictures | `$40D8D0` to `$40DC17` |
| `PlusRom.Playback.asm` | Doing what a picture has kept, a call at a time | `$40DC18` to `$40E277` |
| `PlusRom.Keeping.asm` | Putting a call in a picture | `$40E278` to `$40E511` |
| `PlusRom.Scaling.asm` | Mapping points and rectangles from one rectangle to another | `$40E512` to `$40E5E3` |
| `PlusRom.Fonts.asm` | The Font Manager's startup and `FMSwapFont` | `$40E5E4` to `$40ECB5` |
| `PlusRom.FontSearch.asm` | Finding a font for a request, and the widths of its characters | `$40ECB6` to `$40F0BF` |
| `PlusRom.FontCalls.asm` | The Font Manager's other traps | `$40F0C0` to `$40F455` |
| `PlusRom.DrawingTypes.asm` | QuickDraw's and the Font Manager's records and codes | |
| `PlusRom.Hardware.asm` | The chips' registers and the memory's top, as equates | |
| `PlusRom.Variables.asm` | The low memory that *Inside Macintosh* doesn't list | |
| `PlusRom.Parameters.asm` | Parameter blocks and codes that programs share | |
| `PlusRom.Traps.asm` | The trap words the ROM uses, and the macro that writes them | |
| `PlusRom.Later.asm` | The routines and tables that the source doesn't have yet, as equates | |

`LowMemory.asm` and `LowMemory128KRom.asm`, which the debugger also uses alone, have the documented low memory.

## Sources and citations

- **INSIDEMAC2**: *Inside Macintosh*, Volume II: the entries of a flat volume's directory.
- **INSIDEMAC3**, **INSIDEMAC4**: *Inside Macintosh*, Volumes III and IV: the traps' names and what their routines take
  and return, low memory's names (appendices D and C), the chips' registers and their names (Volume III, chapter 2), the
  parameter blocks, the system startup information, and the volumes' control blocks, what is on the disks, the SCSI
  Manager, and the 128K ROM's QuickDraw and Font Manager.
- **INSIDEMAC5**: Volume V, for the codes in a picture and for low memory.
- *Inside Macintosh*, Volume I, for what QuickDraw's and the Font Manager's traps do and the fields of their records. No
  name is cited from it. Apple's own source of QuickDraw, which the Computer History Museum has, was not looked at.
- **MACTN86**, **MACTN87**: the *Macintosh Technical Notes*, for a few low-memory names that the volumes don't list, and
  note 38 for the commands of the debugger on the screen.
- **GMFH**: the *Guide to the Macintosh Family Hardware*, for `HWCfgFlags`.

No listing of the ROM is at hand. The names of traps, of low memory and of the chips' registers are historical, and
every other name is this source's own.

## How it was done

1. **Tracing the code.** `--disassemble` follows the code from the reset entry, the header's branches, the routines that
   the packed table of traps at `$407E58` leads to, and the entries that scripts find: return addresses passed in a
   register (`LEA [ret,PC],A6` and a branch), handlers stored in vectors and in low memory, and tables of word offsets.
   About 90 KB of the 128 is code, 8 of them in the ROM's resources, which start at `$4176F8`; the rest is data.
2. **Writing a module.** A script writes the module from the disassembly and a file of annotations by address: names,
   comments, and the instructions whose numbers have a meaning. From there the source is maintained by hand.
3. **Checking.** The bytes, against the digest and the dump; the names in `Also:` sections, against the documents' text;
   what routines keep, by running them: from the reset to the search for a disk with Apple's ROM, and to the sad
   Macintosh with the source's own build (`RoutinesKeepWhatTheirSourceSays`); and by typing commands into the ROM's
   debugger, whose memory and registers then change as its source says (`ScreenDebuggerObeysItsCommands`). The File
   Manager's volumes are checked by its calls, on a flat and on a hierarchical disk that start out with something wrong
   (`VolumesKeepWhatTheirSourceSays`). Its files are checked the same way, with files that are made, written, compared,
   moved and deleted, in many pieces and many at once, and the disk is then read by this project's own reader
   (`FilesKeepWhatTheirSourceSays`): every routine of these modules that says what it keeps runs in one of the two
   tests, but for `GetVolumeBlock`. QuickDraw and the Font Manager draw every kind of shape, text, region and image in
   an image of the test's own, then keep the same drawing in a picture and draw it from there, which gives the same
   image (`DrawingKeepsWhatItsSourceSays`): every routine of theirs that says what it keeps runs, but for `MaskAt`, which
   nothing calls. `PushVerbPattern` and `StartRegionMask`, which leave something on the stack for their caller, run
   unchecked. `GetBlock`'s registers aren't checked, as it goes back into its caller before it
   returns.

## Decisions

The drafter's, recorded for the owner's review.

- MP-D1 (2026-12-22). Traps and documented low memory keep *Inside Macintosh*'s names (`NewPtr`, `BufPtr`): they are in
  PascalCase already and are what every book and program for the Macintosh uses. A name in another form becomes
  `Also:`: `VIA` is `ViaAddress`, and the chips' registers are enums (`Via::INTERRUPT_FLAGS` for `vIFR`).
- MP-D2 (2026-12-22). A trap word is written `Trap NewPtr, IN_SYSTEM | CLEAR`, for the manuals' `_NewPtr ,SYS,CLEAR`.
  The names are in the scope `Traps`, as a routine in the ROM can have a name that a trap has too.
- MP-D3 (2026-12-22). The source grows from the ROM's start, so that the debugger can show it, and the tests check it,
  from the first module on. What it uses of the rest is in `PlusRom.Later.asm`, whose equates go as their routines
  arrive.
- MP-D4 (2026-12-22). Low memory that no document lists is named for how the ROM uses it, all through the ROM and not
  only in the modules written so far. A few whose use isn't settled have their address in their name
  (`FileVariable034C`, `Variable0BAC`).

## What the code shows

- The ROM looks for a tester's ROM at `$F80000`: a mark, `$55AAAA55`, and an address to go to, at reset, once memory
  has passed and once the system is set up.
- The self-test's check of the address lines takes the bits that were wrong from memory's first word even when it was
  the other word that was wrong, so that a line that doesn't hold its ones counts as passed.
- The 68020 and the 68010 are looked for at startup, and the 68020's instruction cache is turned on.
- Low memory that belongs to one program, for a switcher of programs, is listed in a table that the startup makes, the
  file system's startup fills in, and nothing else in the ROM uses (`ProgramMemoryTable`).
- The ROM has two debuggers. The programmer's switch first asks for one at the end of a serial cable, at about 9,600
  bits a second, with a protocol that no document at hand describes: the other end can read and write memory, call a
  routine and stop at traps. When nothing answers, the debugger of note 38 comes up on the screen. It needs the alerts'
  table of the System file; before that is read, the switch shows the sad Macintosh.
- The serial debugger has mistakes. A command's byte keeps the high byte of what D0 had, so an error above 255 leaves
  the next command wrong, and stopping at a trap adds `$10` to the high word of an address, which gives `$501128`, not
  one in the ROM.
- A routine to send a message to the debugger (`TellDebugger`) has a branch that is always taken, so that no message
  gets there. Nothing calls it.
- The VIA's interrupt handler has a check of the SCSI chip's interrupt at `$580000` that a branch skips.
- The clock's alarm is looked at each second only while the top bit of `SPVolCtl` is set.
- `GetTrapAddress` and `SetTrapAddress` take a number without the new traps' bits as the 64K ROM's did: `$00` to `$4F`,
  `$54` and `$57` are the Operating System's, and the others the Toolbox's.
- Trap `$A833`, which gives the address and the size of the screen, is in no document at hand.
- `HFSDispatch` takes calls that *Inside Macintosh* doesn't list: 0, which gives the text `1.2A`, and 3, 4 and 12 to 15.
  Its calls 16 and 17, which are to lock and unlock a range of a file, do nothing for a volume of the ROM's own.
- The byte at `$349` makes every asynchronous call of the File Manager wait for its end. Nothing in the ROM sets it.
- A call that needs an ejected disk asks for it, then is made again by code that the ROM writes in low memory: the trap
  word and an `RTS`, at `$0B00`.
- The keyboard's driver posts nothing for a key that has no character unless a program asks for it, one key at a time,
  with a byte that no document at hand describes (`NoCharacter`).
- `MountVol` makes room when memory or the table of open files is full: it puts the first of the ROM's volumes that is
  in a drive offline and tries again, as long as there is one.
- A hierarchical volume that wasn't unmounted is checked when it is mounted, and so slower to mount: the root
  directory's name, the counts, the next number and the allocation blocks of every file. Three bits of the volume's
  attributes tell what was put right. A flat volume is checked each time.
- A disk that comes back keeps its volume only if each of its open files is there with the same length. Otherwise it is
  mounted as another volume.
- Writing a volume out for the last time clears the catalog's file in its control block twice. The second time is
  surely meant for the extents' file, whose number stays there.
- The search for a file goes through a list of directories that a program's routine can change, before each search
  (`SetSearchPath`). It isn't made for a call that gives a directory's number.
- `SetVolInfo` takes the date of a volume's last change and then sets it to now.
- A call that isn't of the hierarchical file system gets at most `$7C00` as a volume's blocks.
- `CloseWD` doesn't check that the working directory is in use: for a free one it reads low memory, at `$4C`, as the
  volume's file system.
- An earlier `GetVolInfo`, from before the hierarchical file system, is still there, and nothing calls it.
- `OpenRF` of a resource fork that is open already compares the wrong byte of the flags, so the new entry doesn't get
  the length that the other one has now, but the one on the disk.
- `GetFCBInfo` reads its index as a word, where *Inside Macintosh* has a long.
- `GetFCBInfo` for a reference number (index 0) takes A2 as the volume, where `HFSDispatch` has left the routine's
  address, so that the call gives a wrong volume and `extFSErr`, as if it were for another file system (from reading the
  code). System 4.1 has its own `HFSDispatch`, and a test run with it got the right volume.
- When a changed resource fork on a hierarchical volume is closed or written out, its first block gets a copy of the
  file's name and most of its record in the catalog, in bytes that a resource file leaves for the system. Nothing in the
  ROM reads them.
- A tree's routines leave their return address and the registers on a second stack, and two of them lose their place on
  it after an error, so that the machine goes on at a wrong address: `FindTreeRecord` when it can't get the node where
  the record was the last time, which a test run showed with a wrong number, and `AddTreeRecord` when it can't get a
  node above the one that it has changed, which is from reading the code. `AllocateBits` has the same mistake for an
  error of the disk while it looks for a run of free blocks, also from reading.
- The room that a tree's routine takes there is 4 bytes too short for a record of the levels above the leaves, so that
  `AddTreeRecord` doesn't keep D1 when it splits a node.
- `OpenTree` checks the number of levels by its high byte, so that it takes up to 2,303 where a path has room for 8.
- A file still has a buffer of its own when the program gives one to `Open`, as for the 64K ROM. Its first 10 bytes are
  the caches': which block it has, and whether that has changed. The cache is looked in first.
- Once the extents' file has grown, `AddExtents` returns a wrong number for the bytes that it has set aside, which
  `Allocate` gives to the program (from reading the code).
- `TransferBlocks` returns with the zero flag set when the driver tells that there is no disk, so that `GetCacheBlock`
  takes the block for read (from reading the code).
- Closing a changed file goes by the reference number in the parameter block, which a call of `UnmountVol` doesn't have
  (from reading the code).
- The next five are from reading the code. For a name that ends by going up (`::`), `FindFile` gives the directory that
  it went up from as the one that the file is in. `GetCatInfo` tells it as the parent, and `Delete` and `Rename` check
  one directory and change the other.
- `Read` and `SetFPos` with a place before the file's start return an error, but leave the file's mark there.
- A write that starts after the file's last block, and in the middle of one, leaves what the cache's buffer had in the
  part of that block before the start.
- `RemoveTreeRecord` keeps the high word of its caller's D3 in the number of the root's node that it frees when a tree
  loses a level, so that the node may stay marked as used. When it can't read a node it clears a bit of memory at A1.
- `OpenWD`, `GetWDInfo` and the call to change the default directory, when they don't wait for the queue, may use the
  volume of the last call's search: they don't note their trap word, by which a call with a directory's number has no
  search.
- `Rename` with a volume's name as the new one renames the volume, also when the old name goes on to a file.
- `FlushTree` returns the file's place in the table as an error when the volume's disk isn't in a drive.
- Writing out a cache doesn't stop at an error of the disk and doesn't tell it.
- System 4.1 and System 6.0.8 have their own `FindBlocks` and `TakeCatalogWork`. The tests put the ROM's back.
- A SCSI disk's driver gets the start of the disk's second block, where the partitions' map is, and a long of the first
  block in D7, which *Inside Macintosh* calls unused. Only 256 bytes of each of the two blocks are read.
- `FlushEvents` also has the widths of a font's characters looked up again (`LastExtraSpace`).
- The packed table gives most traps' routines by their distance from the one before, in a byte or two, so that 1,134
  bytes make the 3,072 of the trap dispatcher's tables.
- A routine that nothing calls draws an icon at the top left of the screen that says "Stolen from Apple Computer", and
  never returns (`ShowStolen`). It is between two parts of the routine that draws pictures.
- `FontMetrics` divides a font's measures by the scale where `GetFontInfo` multiplies by it: for Geneva at 7 points,
  which the ROM makes from the font for 14, it gives an ascent of 28, and `GetFontInfo` 7. System 4.1 has its own
  `FontMetrics`, which gives 7 (a test run with each).
- System 4.1 also has its own `DrawPicture`, `StdGetPic`, `SectRect`, `MeasureText`, `FMSwapFont`, `InitFonts`,
  `GetFontName`, `RealFont`, `SetFontLock` and `SetFScaleDisable`. The test puts the ROM's back.
- The rest of this list is from reading the code. A character that a font doesn't have, when it has no missing symbol
  either, isn't counted by the loop of `DrawTextRun`.
- `OpenPicture` leaves the pen hidden when there is no memory for the picture.
- For a destination that is wider than about 2,000 points, `StretchBits` leaves a high byte in D0 that the routines for
  one and a half, two and three times the width take as part of the first byte's place in their tables, so that the
  line starts with wrong points.
- A device's driver gets the address of the font request, where *Inside Macintosh* says that it gets the answer's, to
  change it.
- Leaning text moves one line more than its buffer has, above the image.
- When `SwapFont` has no memory for another table of widths, it takes the 0 of an empty entry in its list as a table's
  handle.
- `SearchFamily` leaves A1 as the last trap left it when a family has the size, but no font of it with any of the
  asked style.
- With scaling on, the factor by which a table's widths are larger than the font's is stored wrong, but nothing in the
  ROM uses it. The size that a table says it was made from (`WidthTable::SIZE_FOUND`) has the font's number in it when
  the font has no family.
- The table for the screen gives an italic letter no more room, where *Inside Macintosh* says 1 point.
- There are 78 bytes that nothing uses in the middle of the Font Manager, at `$40F072`.
