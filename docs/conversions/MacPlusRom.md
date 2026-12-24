# The Macintosh Plus's ROM: naming log

`src/Retrocore.Machines.Macintosh/Roms/PlusRom.asm` and the `PlusRom.*.asm` it includes: the Macintosh Plus's 128K ROM,
revision 3 (342-0341-C and 342-0342-B), which the 512K enhanced can also have, or with `REVISION` 1 or 2 one of the two
before it (342-0342-A with 342-0341-A or 342-0341-B), which differ in 33 and 31 bytes. The source has **the whole ROM**,
all 131,072 bytes, in the maintained style, and assembles to it byte for byte (`MacPlusRomSourceTests`). `PlusRom.cfg`
places it at `$400000` for the editor. The addresses here are the third revision's; the others' are the same but for
`InitScsi`, which they don't have.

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
| `PlusRom.TrapEntries.asm` | The macros for the table of traps | |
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
| `PlusRom.RegionEdges.asm` | What regions are made of: combining and sorting their points | `$40C2C6` to `$40C78D` |
| `PlusRom.PackRegion.asm` | Making a region of its edges | `$40C78E` to `$40C855` |
| `PlusRom.AddRegionEdges.asm` | Adding a region to the edges of another | `$40C856` to `$40C8CB` |
| `PlusRom.ImageCalls.asm` | The traps for images: `CopyBits`, `CopyMask`, `SeedFill`, `CalcMask`, `ScrollRect`, packing | `$40C8CC` to `$40D061` |
| `PlusRom.Stretch.asm` | Copying an image to another size | `$40D062` to `$40D8CF` |
| `PlusRom.Pictures.asm` | Making and drawing pictures | `$40D8D0` to `$40DC17` |
| `PlusRom.Playback.asm` | Doing what a picture has kept, a call at a time | `$40DC18` to `$40E277` |
| `PlusRom.Keeping.asm` | Putting a call in a picture | `$40E278` to `$40E511` |
| `PlusRom.Scaling.asm` | Mapping points and rectangles from one rectangle to another | `$40E512` to `$40E5E3` |
| `PlusRom.Fonts.asm` | The Font Manager's startup and `FMSwapFont` | `$40E5E4` to `$40ECB5` |
| `PlusRom.FontSearch.asm` | Finding a font for a request, and the widths of its characters | `$40ECB6` to `$40F0BF` |
| `PlusRom.FontCalls.asm` | The Font Manager's other traps | `$40F0C0` to `$40F455` |
| `PlusRom.Segments.asm` | The Segment Loader: loading a program's parts, starting and ending programs | `$40F456` to `$40F72B` |
| `PlusRom.Utilities.asm` | The Operating System's utilities: strings, the clock and its settings, installing drivers | `$40F72C` to `$40FEE3` |
| `PlusRom.Memory.asm` | The Memory Manager | `$40FEE4` to `$410CBF` |
| `PlusRom.BlockMove.asm` | Copying bytes | `$410CC0` to `$410F2F` |
| `PlusRom.ToolEvents.asm` | The Toolbox Event Manager, and the list of windows | `$410F30` to `$411237` |
| `PlusRom.Windows.asm` | The Window Manager | `$411238` to `$412197` |
| `PlusRom.Menus.asm` | The Menu Manager | `$412198` to `$412D17` |
| `PlusRom.Controls.asm` | The Control Manager | `$412D18` to `$413353` |
| `PlusRom.Resources.asm` | The Resource Manager | `$413354` to `$4148A7` |
| `PlusRom.Dialogs.asm` | The Dialog Manager | `$4148A8` to `$415587` |
| `PlusRom.HandleCalls.asm` | Calls that change blocks of data, and calling an object's routines | `$415588` to `$4157B1` |
| `PlusRom.Numbers.asm` | Calculation with fixed point numbers | `$4157B2` to `$415BDF` |
| `PlusRom.Desk.asm` | Desk accessories, and what is made from resources | `$415BE0` to `$41608D` |
| `PlusRom.TextEdit.asm` | TextEdit, the editing of short texts | `$41608E` to `$416DAB` |
| `PlusRom.Scrap.asm` | The scrap | `$416DAC` to `$416F8F` |
| `PlusRom.Packages.asm` | Calling the packages, and dates | `$416F90` to `$41712B` |
| `PlusRom.Scsi.asm` | The SCSI Manager | `$41712C` to `$4175D1` |
| `PlusRom.TimeManager.asm` | The Time Manager | `$4175D2` to `$4176F7` |
| `PlusRom.RomMap.asm` | The map of the ROM's own resources | `$4176F8` to `$417843` |
| `PlusRom.Printer.asm` | The printer's driver, which stands in for the chosen printer's | `$417844` to `$4179B7` |
| `PlusRom.Sound.asm` | The sound's driver | `$4179B8` to `$417D27` |
| `PlusRom.SonyDriver.asm` | The disk's driver: its variables and calls | `$417D28` to `$4185AB` |
| `PlusRom.SonyDrives.asm` | The disk's driver: the drives, their speeds and the heads | `$4185AC` to `$418BDD` |
| `PlusRom.SonySectors.asm` | The disk's driver: finding and reading sectors | `$418BDE` to `$418F2D` |
| `PlusRom.SonyWriting.asm` | The disk's driver: writing sectors | `$418F2E` to `$4190C9` |
| `PlusRom.SonyFormatting.asm` | The disk's driver: formatting and verifying disks | `$4190CA` to `$4194D5` |
| `PlusRom.HardDisk20.asm` | The disk's driver: the Hard Disk 20 | `$4194D6` to `$419D97` |
| `PlusRom.Atp.asm` | AppleTalk's transactions, the driver .ATP | `$419D98` to `$41A6F1` |
| `PlusRom.Mpp.asm` | AppleTalk's calls and datagrams, the driver .MPP | `$41A6F2` to `$41A991` |
| `PlusRom.AppleTalkLink.asm` | AppleTalk's packets on the line | `$41A992` to `$41AE6D` |
| `PlusRom.MppOpen.asm` | Opening and closing AppleTalk | `$41AE6E` to `$41B13F` |
| `PlusRom.Names.asm` | Names in an AppleTalk network | `$41B140` to `$41B6C7` |
| `PlusRom.Serial.asm` | Opening, setting and closing the serial drivers | `$41B6C8` to `$41BA05` |
| `PlusRom.SerialCalls.asm` | The serial drivers' calls and interrupts | `$41BA06` to `$41BF37` |
| `PlusRom.MenuDefinition.asm` | The menus' definition procedure | `$41BF38` to `$41C33D` |
| `PlusRom.WindowDefinition.asm` | The windows' definition procedure | `$41C33E` to `$41C9D7` |
| `PlusRom.DecimalPackage.asm` | Package 7: numbers as text | `$41C9D8` to `$41CF25` |
| `PlusRom.ElementaryPackage.asm` | Package 5: logarithms, powers, angles and random numbers | `$41CF26` to `$41DF8B` |
| `PlusRom.FloatingPointPackage.asm` | Package 4: arithmetic with floating-point numbers | `$41DF8C` to `$41F14B` |
| `PlusRom.FontAndCursors.asm` | Four cursors and the system's font | `$41F14C` to `$41FFBF` |
| `PlusRom.InitScsi.asm` | The start of the SCSI bus, and the ROM's last bytes | `$41FFC0` to `$41FFFF` |
| `PlusRom.DrawingTypes.asm` | QuickDraw's and the Font Manager's records and codes | |
| `PlusRom.ToolboxTypes.asm` | The Toolbox managers' records and codes | |
| `PlusRom.Hardware.asm` | The chips' registers and the memory's top, as equates | |
| `PlusRom.Variables.asm` | The low memory that *Inside Macintosh* doesn't list | |
| `PlusRom.Parameters.asm` | Parameter blocks and codes that programs share | |
| `PlusRom.Traps.asm` | The trap words the ROM uses, and the macro that writes them | |

`LowMemory.asm` and `LowMemory128KRom.asm`, which the debugger also uses alone, have the documented low memory.

Most of the files are the [Macintosh SE's ROM's](MacSeRom.md) too, with `.if SE_ROM` where the two differ.

## Sources and citations

- **INSIDEMAC2**: *Inside Macintosh*, Volume II: the entries of a flat volume's directory.
- **INSIDEMAC3**, **INSIDEMAC4**: *Inside Macintosh*, Volumes III and IV: the traps' names and what their routines take
  and return, low memory's names (appendices D and C), the chips' registers and their names (Volume III, chapter 2), the
  parameter blocks, the system startup information, and the volumes' control blocks, what is on the disks, the SCSI
  Manager, and the 128K ROM's QuickDraw, Font Manager and Toolbox managers.
- **INSIDEMAC5**: Volume V, for the codes in a picture and for low memory.
- *Inside Macintosh*, Volume I, for what the Toolbox's traps do and the fields of their records. No name is cited from
  it. Apple's own source of QuickDraw, which the Computer History Museum has, was not looked at.
- **MACTN86**, **MACTN87**: the *Macintosh Technical Notes*, for a few low-memory names that the volumes don't list, and
  note 38 for the commands of the debugger on the screen.
- **MACDCD**: the *Rigid Disk Interface Spec*, for the Hard Disk 20's commands and messages.
- **GMFH**: the *Guide to the Macintosh Family Hardware*, for `HWCfgFlags`.

No listing of the ROM is at hand. The names of traps, of low memory and of the chips' registers are historical, and
every other name is this source's own.

## How it was done

1. **Tracing the code.** `--disassemble` follows the code from the reset entry, the header's branches, the routines that
   the packed table of traps at `$407E58` leads to, and the entries that scripts find: return addresses passed in a
   register (`LEA [ret,PC],A6` and a branch), handlers stored in vectors and in low memory, and tables of word offsets.
   Of the 131,072 bytes some 120,000 are code, over 28,000 of them in the ROM's resources, which start at `$4176F8`.
2. **Writing a module.** A script writes the module from the disassembly and a file of annotations by address: names,
   comments, and the instructions whose numbers have a meaning. From there the source is maintained by hand.
3. **Checking.** The bytes, against the digest and the dump; the names in `Also:` sections, against the documents' text;
   what routines keep, by running them: from the reset to the search for a disk, and with a wrong byte to the sad
   Macintosh (`RoutinesKeepWhatTheirSourceSays`); and by typing commands into the ROM's
   debugger, whose memory and registers then change as its source says (`ScreenDebuggerObeysItsCommands`). The File
   Manager's volumes are checked by its calls, on a flat and on a hierarchical disk that start out with something wrong
   (`VolumesKeepWhatTheirSourceSays`). Its files are checked the same way, with files that are made, written, compared,
   moved and deleted, in many pieces and many at once, and the disk is then read by this project's own reader
   (`FilesKeepWhatTheirSourceSays`): every routine of these modules that says what it keeps runs in one of the two
   tests, but for `GetVolumeBlock`. QuickDraw and the Font Manager draw every kind of shape, text, region and image in
   an image of the test's own, then keep the same drawing in a picture and draw it from there, which gives the same
   image (`DrawingKeepsWhatItsSourceSays`): every routine of theirs that says what it keeps runs, but for `MaskAt`,
   which nothing calls. `PushVerbPattern` and `StartRegionMask`, which leave something on the stack for their caller, run
   unchecked. `GetBlock`'s registers aren't checked, as it goes back into its caller before it
   returns. The managers after them are called as a program calls them, one that the test starts in the Finder's place:
   it fills and moves the heap, makes a resource file and writes it anew, moves windows, chooses from menus, uses
   controls, text, dialogs and alerts with the mouse and the keys, and opens the Calculator
   (`ManagersKeepWhatTheirSourceSays`). Every routine of theirs that says what it keeps runs, but for `IsItemEnabled`,
   which nothing calls, and `GetBufferedData`, for files that nothing makes. Sixteen, whose list is in the test, run
   unchecked, as they leave something on the stack or go on into a program or a package. The drivers, the SCSI Manager
   and the Time Manager run from the machine's start on, with a disk whose first block only holds the machine there
   (`DriversKeepWhatTheirSourceSays`): tasks run at their times, sounds of the three kinds play, bytes go through both
   serial ports, a SCSI disk and a Hard Disk 20 are written and read, and a floppy disk is formatted, verified, written,
   read and compared. Five of the disk driver's and the SCSI Manager's routines run unchecked, as they wait with a
   timer's interrupt or go back to another place than they were called from, and eight don't run: three that nothing
   calls, the printer's, which need a printer's file, and the two that give the cache back. The packages' arithmetic is
   compared with .NET's (`MacPlusRomSourceNumberTests`): sums, products, quotients, roots, remainders, comparisons and
   conversions, the flags that they raise, logarithms, powers and angles, and numbers written as text and read back.
   AppleTalk's drivers open, find a node number, and look up and register names with another Macintosh's
   (`MacLocalTalkTests`); **the rest of AppleTalk is only checked by its bytes and by reading**.

## Decisions

The drafter's, recorded for the owner's review.

- MP-D1 (2026-12-22). Traps and documented low memory keep *Inside Macintosh*'s names (`NewPtr`, `BufPtr`): they are in
  PascalCase already and are what every book and program for the Macintosh uses. A name in another form becomes
  `Also:`: `VIA` is `ViaAddress`, and the chips' registers are enums (`Via::INTERRUPT_FLAGS` for `vIFR`).
- MP-D2 (2026-12-22). A trap word is written `Trap NewPtr, IN_SYSTEM | CLEAR`, for the manuals' `_NewPtr ,SYS,CLEAR`.
  The names are in the scope `Traps`, as a routine in the ROM can have a name that a trap has too.
- MP-D3 (2026-12-22). The source grows from the ROM's start, so that the debugger can show it, and the tests check it,
  from the first module on. What it uses of the rest is in `PlusRom.Later.asm`, whose equates go as their routines
  arrive. With the last part, all of them have gone.
- MP-D4 (2026-12-22). Low memory that no document lists is named for how the ROM uses it, all through the ROM and not
  only in the modules written so far. Two that need no better one have their address in
  their name (`FileVariable034C`, `Variable0BB3`).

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
- The VIA's interrupt handler has a check of the SCSI chip's interrupt at `$580000` that a branch skips, but for the first
  revision's.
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
- System 4.1 has its own routines for about 100 of the Toolbox's traps, in the Menu Manager, TextEdit and the Control
  Manager most of all. The managers' test puts the ROM's back. It showed what the next five say.
- `UpdateResFile` writes a file anew only if the file is marked as changed, and `SetResFileAttrs`, which can ask for
  the first, takes the mark away unless its own bit is given too. It returns no error for a file that isn't open (this
  from reading the code).
- `FracMul` of -2 by -2 gives 0, where another product that is too large gives the largest number.
- `FixRound` takes a negative whole number down by 1: -1 gives -2. `Frac2Fix` rounds with a word's sum and loses what
  it carries, so that the fraction just below 1 gives 0.
- `TEPinScroll` doesn't limit how far it scrolls up or to the left: it adds what is too much instead of taking it off.
- Handles whose first byte isn't 0 come back without it from the traps for a block's size.
- The rest of this list is from reading the code. `MoveHHi` compares the wrong way round if what stays free
  before the block is large enough for a block, and `ReallocHandle` in a closed zone gives the same error whether or not
  the new block would fit.
- `MaxMem` purges, but moves nothing. It gives how much would be free if the blocks were moved together.
- `FixAtan2` corrects only the low word of a coordinate of $80000000, so the angle can be wrong then. `FixRatio` gives
  $80000000 for -32768 by -1.
- While the menu bar is a desk accessory's, `MenuKey` gives `SystemMenu` what `HiliteMenu` leaves in D0, not the item.
- `InsMenuItem` and `DelMenuItem` mix up which items can be used when the item's number is more than 32.
- Changing the size of a nonrelocatable block uses 0 as its handle, and so reads and writes at address 0.
- `Launch` takes the options that a technical note describes for later System files, but uses only one bit of them: to
  open the program's file for reading only.
- A menu without a definition procedure gets a stand-in that takes only 12 of the 18 bytes of its parameters from the
  stack.
- `PaintOne` and `PaintBehind` leave the Window Manager's port in use. `ZoomWindow` works on the port that is in use,
  which has to be the window's. `SizeWindow` ignores a size of 0 by 0.
- `FlashMenuBar` inverts 20 lines, whatever the menu bar's height is.
- `CheckUpdate` draws the windows with a picture by itself, and gives no event for them.
- Command, Shift and 1 or 2 eject a disk only when there is no 'FKEY' resource with that number.
- `FindControl` looks at all controls and returns the last one in the list that has the point.
- The Resource Manager can read the first resources of a file in one go, if the file is marked for it with the long
  `$20B7A185`. That can never work, as the sizes are taken from the addresses 16, 12 and 8 in low memory and not from
  the file.
- `UpdateResFile` reads on from the wrong place for a resource that is longer than its buffer and has moved, as the
  entry has the new place by then.
- `GetResource` leaves `ResErr` at 0 when it finds nothing.
- `CouldDialog` looks for the definition procedures of the items by wrong numbers: 1 for a check box, 2 for a radio
  button, and a 'CNTL' resource's kind without dividing it by 16.
- The text that `ParamText` puts in place of `^0` is itself searched for `^0`, so that a text with its own mark never
  ends.
- `TEPaste` and `TEKey` take their caller's D7 into the check of the room for the new text.
- `GetScrap` and `PutScrap` return with their registers shifted when there is no scrap yet and no memory for a new one,
  as a return address stays on the stack. TextEdit's calls do the same when there is no memory for a small block.
  `UnlodeScrap` doesn't look at the error of opening its file, nor `PutScrap` at that of its first bytes.
- `SCSIStat` puts its result over the caller's D4 and not in the result, and `SCSIReset` doesn't write one. A number of
  a SCSI call isn't checked. In a transfer's program, a loop ends the program when its count gets to 0. When another
  device takes the bus, the high byte of the error is wrong.
- The rest of this list is from reading the code, but for what says that it ran. In the Time Manager a task's time is a
  long, where *Inside Macintosh*, Volume IV, has a word, so that a task of its 12 bytes is 2 too short. The disk
  driver's own task is one of those, and the long goes over the high word of the address after it.
- `PrimeTime` counts from when the timer last started. So while it runs for another task, a new one comes too early, by
  up to 84 milliseconds, or, when that is more than its whole time, up to 83 too late (a test run showed it). Of two
  tasks whose time is over at once, only one runs. `PrimeTime` and `RmvTime` leave no result in D0.
- The timer's high byte is written before the low one, so that the timer takes the low byte from the time before.
- When the printer's file has no driver, a call to `.Print` ends with 0, as if it had worked.
- The last lines of a free-form sound that doesn't fill a whole frame aren't heard.
- The disk's driver takes a disk that it hasn't read yet for one with one side. If a write comes first, it goes to the
  place where a one-sided disk has the block: block 40 of an 800K disk went to track 3 and not to track 1 (a test run).
- Formatting a disk ends as if it had worked when the heads can't move to a track. The gap at a track's end is
  measured some 6 groups too long, as the routine that finds the first sector isn't told which drive it is. An IWM that
  doesn't take its mode ends in an address error, and not in the error for that.
- The driver uses the VIA's timer 2 directly to measure the drives' speeds, and so loses the Time Manager's time.
- With a Hard Disk 20, comparing always counts as right, the count of blocks is one too high after an error, and
  verifying compares the error's first byte where its kind is meant. The messages have two bytes that the documents
  don't list.
- `.MPP` has room for 14 sockets. Its call to load the names' protocol does nothing, and a routine that closes a socket
  has no caller. The checksum of a transaction's long datagram counts the byte for the kind as 3 when it was written
  over. When a byte can't be sent, `SendLinkByte`'s callers don't notice. When the data of an `addResponse` call is too
  long, `.ATP` keeps one of its three packets for good.
- Opening `.AOut` without enough memory leaves the port taken. The end of a break turns DTR on even if it was off. When
  DTR has stopped the other computer and the buffer gets full, no XOff is sent. The interrupts of CTS go off after 80
  changes in a tick.
- The enable bit of a menu's item 33, and of those after it, is that of the item 32 before it. A window counts as
  zoomed when it is within 7 points of the zoomed size.
- Package 7 takes any character for a digit in `StringToNum`, by its low four bits, and reads `1E65540` as 1E4 (both
  run). A number of a call that it doesn't have leaves the parameters on the stack.
- Package 5 works out powers up to 255 by multiplying, and that of -32768 too when it comes as an 80-bit number. Its
  constants *e* and a quarter of pi have no use.
- In package 4, two odd numbers of operations lead beyond the table.
- The first two revisions reset the SCSI bus each time that they look for disks on it, also when the search for a
  startup disk goes on. The third resets it only once, in `InitScsi`, whose code is over the first 16 of the makers'
  initials. The first looked at the SCSI chip's interrupt in the VIA's handler too.
