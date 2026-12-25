# Backlog: the media manager

Status: **approved 2026-12-21; phases 1 to 7 built, and of phase 8 the changing of Commodore, Acorn, Atari, Adam,
TI-99/4A and Portable Disk Drive disks.** Phase 1's listings are checked against the directory commands of the emulated
DOS 3.3, ProDOS, SOS (Business BASIC), Apple Pascal, LDOS, TRSDOS 1.3 and 6, LS-DOS, NEWDOS/80, Color Computer,
Commodore 4040, Acorn DFS, Atari DOS 2.0S, SmartBASIC, TI BASIC, TS-DOS, and the SoftCard's, Altair's and Kaypro II's
CP/M; TRSDOS 2.3's is still to check, as there was no disk to try. Of phase 3, files change from the command line and,
with undo and Save, in the window on DOS 3.3, DOS 3.2, Apple Pascal, RS-DOS, DragonDOS, CP/M, Commodore, Acorn, Atari,
Adam, TI-99/4A (floppy and hard) and Portable Disk Drive disks, on the TRS-80 systems' and on ProDOS and SOS volumes; GS/OS's extended files
still keep a volume from more than a rename or a lock, and two-sided LDOS disks do not read. New images of most of
these are made, and the systems start from them or use them, images are converted between formats, and text and BASIC
between systems as they are copied. Changes that are not saved outlive a window that stops. The disk or tape in a
running machine's drive is changed beside it, and swapped for the changed one on Save. Sectors are read and written
whatever system a disk has, and disks formatted, from the command line and in the window, not yet in VS Code. VS Code's
Disk Images view opens images, copies files in, out and between them, and edits text, BASIC and bytes as documents. What
reads, the commands and the window are in [disk images](../DiskImages.md). The media manager is a two-pane file explorer
for disk, hard disk and tape images. It moves files between images and the local file system, converts them on the way,
and edits text, BASIC and binary files in place. It is built on the [media library](Media.md), whose explorers this plan
replaces.

## What it does

Every image opens as a folder, whatever computer it came from. The same commands work everywhere, and a command a format
cannot support is dimmed with the reason.

| Area | What it does |
| --- | --- |
| Browse | Floppies, hard disks and tapes beside local folders, the media libraries and a machine's drives; sort, filter, and search names and contents across images. |
| Move files | Drag, or cut, copy and paste, between two images or an image and the local file system. Types, load addresses and locks travel with the file. |
| Change files | Rename, delete, lock, set type and address, make directories, reorder where order matters. |
| Edit text | Text in the machine's own character set, and BASIC as a listing; saving converts back and checks syntax. |
| Edit binary | Hex and character columns, a data inspector, a disassembly pane, and raw sector or block editing. |
| Work on images | Create blank or bootable images, convert formats with a list of what would be lost, compare two images, check a volume for damage, recover deleted files. |
| Tapes | The files along a tape's length: add, remove, reorder and extract them, or export the tape as sound. |

Reading and writing real drives, and flux-level editing, are outside this plan.

## The window

The mockups fix what is on screen and where, not the styling, which is Retrocore Desktop's. Either pane shows an
image, a local folder, a library or a machine's drive. Tabs hold several places in a pane, and one key swaps to a
single pane with a folder tree.

```text
+- Retrocore Media ----------------------------------------------------------------------+
| File  Edit  View  Image  Go                                          [Search images  ] |
+----------------+----------------------------------+------------------------------------+
| PLACES         | [GAMES.DSK *] [UTILS.PO]         | [Local: ~/retro/out]               |
|  Local         | /  DOS 3.3 volume 254            | ~/retro/out                        |
|  Libraries     |   Name            Type  Size     |   Name                  Size       |
|  Machines      | L HELLO           A      512     |   HELLO.bas              612       |
|   Apple IIe    |   MAZE            B     8192     |   MAZE#062000           8192       |
|     Drive 1    |   README          T     1024     |                                    |
|     Drive 2    |                                  |                                    |
|  Recent        | 3 files, 402 sectors free        | 2 files                            |
+----------------+----------------------------------+------------------------------------+
| PREVIEW  MAZE  B  $2000  8,192 bytes        [Hex] [Disassembly] [Picture]              |
| 2000  4C 00 21 A9 00 8D ...   L.!)..                                                   |
+----------------------------------------------------------------------------------------+
| F3 View  F4 Edit  F5 Copy  F6 Move  F7 New directory  F8 Delete      GAMES.DSK unsaved |
+----------------------------------------------------------------------------------------+
```

A copy that needs no decision runs without a dialog. Otherwise one dialog lists every file with its problem:

```text
+- Copy 3 files from GAMES.DSK (DOS 3.3) to UTILS.PO (ProDOS) ----------+
|  Name       Becomes     Type            Note                          |
|  HELLO      HELLO       A -> BAS $0801                                |
|  MAZE       MAZE        B -> BIN $2000                                |
|  MY FILE    MY.FILE     T -> TXT        Spaces are not allowed        |
|  Name taken: ( ) Replace  (o) Keep both  ( ) Skip                     |
|                                              [ Cancel ]  [ Copy ]     |
+-----------------------------------------------------------------------+
```

The text editor shows ordinary characters. A byte with no equivalent appears as an escape such as `\x8D`, so nothing
is lost when the file is saved. The binary editor opens a file, a sector, a block or a whole image. Typing past a
file's end makes it longer; a sector's length is fixed.

```text
+- HELLO  (AppleSoft, GAMES.DSK) -------+  +- MAZE  (binary, $2000) ---------------------+
| 10  HOME                              |  | 2000  4C 00 21 A9 00 8D 10 C0  L.!)...@     |
| 20  PRINT "HELLO"                     |  | 2008  20 58 FC A2 00 BD 40 20   X|".=@      |
| 30  PRINT CHR$(4);"BRUN MAZE"         |  +---------------------------------------------+
+---------------------------------------+  | Byte 76  Word 76  Text L | 2000 JMP $2100   |
| AppleSoft  Line 2  2 of 2 sectors     |  | Offset 0 of 8192, track 18 sector 15        |
+---------------------------------------+  +---------------------------------------------+
```

A disk map draws every sector by its file, and a tape shows its files along its length:

```text
     0  1  2  3 ... 17 18 19               0:00    0:31        1:12              2:40
 0   D  D  D  .     V  M  M                |=HELLO=|--|==MAZE====|---|==LEVEL1====|
 1   D  D  D  .     C  M  H                BASIC       machine $2000   data
```

A tape that holds only a recording, in no format Retrocore decodes, shows its signal. It is neither converted nor
edited by file.

## Workflows

**Every edit** changes an unsaved copy of the image: edit, undo or redo freely, then Save writes the image file, keeping
the usual backup.

**Move files between two images.** Open one in each pane and drag files across. Dragging copies; holding Shift moves. A
move removes the originals from their image as its own unsaved change, and Undo reverses both sides together.

**Bring files in from the local computer.** Drag them in. The type and address come from the name where it carries them:
`NAME#062000`, a `NAME.INF` beside the file, `.prg`, `.bas` or `.txt`. A `.bas` listing is tokenized for the image's
BASIC, and a `.txt` file gets the machine's character set and line ends.

**Take files out.** Drag them to a local folder. An exact copy, the default, keeps type and address in the name, and
dragged back restores the same file. A readable copy writes text and BASIC as UTF-8.

**Change a disk in a running machine.** Pick the drive under Machines: the pane shows what the disk holds now, the
machine's unsaved writes included. Edits collect in a copy while the machine runs. Apply pauses it, swaps the changed
disk in and resumes. If the machine wrote to the disk meanwhile, it asks first. A note warns that a program with open
files, or a system that keeps the directory in memory, may write old data back.

**Make a new image.** Choose the system, format and size, then blank, formatted, or bootable from a system disk.

**Rescue a damaged disk.** Check lists problems in plain words, such as two files using one sector. Each repair is
offered separately and is an unsaved change like any other. Recover lists deleted files that are still intact.

## Design

```text
  Desktop window        retrocore media        VS Code view
         \                     |                     /
                Media workspace: changes, undo, copy, convert (no UI)
                               |
                 Volumes: one interface, recognition
                               |
        File systems and tapes  |  Image formats (what exists today)
```

**Volumes**

- Every file system and decodable tape has one interface (`IMediaVolume`): list and read first, then write, delete,
  rename, set attributes, make a directory, free space and check. Each says which it supports and why not. The members
  arrive with the phase that implements them.
- An image is recognized by its contents first and its extension second. When two readings fit, both are reported, and
  the window lists the volumes of each.
- A volume works on sectors or blocks, not on a file format, so a file can be changed inside a WOZ, DMK or JV3 image
  too. Only the tracks or sectors touched are rewritten, and copy-protected tracks stay as they were.
- An image can hold several volumes: hard disk partitions, the two sides of an Acorn disk, a Pascal area on a ProDOS
  disk.
- Damage never stops browsing. A bad file is marked and the rest still open. Writing to a damaged volume is refused
  until it is checked.

**Names, types and contents**

- A copy carries the bytes, the type, the addresses, the lock and the dates. Between two disks of one system the
  result is identical.
- Between systems a table maps types, such as DOS 3.3 `A` to ProDOS `BAS $0801`. What the target cannot hold is listed
  before the copy.
- BASIC is copied as stored when both sides share a dialect. Otherwise the copy offers a text listing, never a silent
  translation.
- Text converters are per machine: high-bit ASCII, PETSCII, ATASCII, CP/M's end marker. An unchanged file always saves
  back byte for byte.

**Changes and undo**

- Each action is one undo step, stored as the sectors before and after, so a 32 MB hard disk is not copied. A move
  between images is one step on both.
- Unsaved images are kept if Retrocore stops without closing the window, and offered next time; closing asks.

**Mounted disks**

- Browsing reads a snapshot of the drive and refreshes when the machine writes. Apply confirms that the machine has not
  written since the copy was taken; if it has, the window asks, rather than merging.
- An image open in the manager and in a drive is one disk, so the two cannot save over each other.

**Window**

- A second window of Retrocore Desktop, opened from the activity bar, a drive's menu, or `--media` and a path. It
  keeps to Native AOT and shares Desktop's theme.
- The hex and disk map controls are drawn by us. The text editor control is AvaloniaEdit (MIT), which works under Native
  AOT when its styles are included from a XAML file, not from code.
- Everything works from the keyboard.

## Phases

Each phase is one or more pull requests, with its command-line form.

| Phase | Delivers | Done when |
| --- | --- | --- |
| 1. Volume library | The shared interface over every file system that reads today; recognition; `info`, `ls`, `get` | Listings match what each system's own directory command prints on the emulated machine |
| 2. Explorer window | Two panes, places, tabs, preview, search, and copying out to local folders | Every image kind phase 1 reads opens, and an exact copy keeps type and address |
| 3. Changing images | Add, replace, delete, rename, lock and format for Apple II, TRS-80, Color Computer and CP/M; ProDOS directories; copy dialog; undo; Save; new images; format conversion | The emulated DOS loads each file we write, and saves its own afterward with no damage |
| 4. Editors | Text, BASIC and hex editors, disassembly, disk map, sector editing | Open and save with no change is byte-identical for every kind of file |
| 5. Machines | Live drive contents, and applying changes by swapping the disk | A file added while the machine runs appears in its next directory listing |
| 6. Tapes | Tape view and editing for the TRS-80, Color Computer and Model 100 | A rebuilt tape loads on the machine at normal speed |
| 7. Check and rescue | Volume checks, repairs, deleted file recovery, compare; TRSDOS 1.3 and 2.3, NEWDOS/80 | Damaged test images report each planted fault, and repairs pass the check |
| 8. Everything else | Commodore, Acorn, Atari, Adam, TI-99 and Portable Disk Drive writing and tapes (Commodore's 1541, 1571, 4040 and 2040 disks, Acorn's DFS and ADFS disks, Atari's DOS 2.0 and 2.5 disks, the Adam's EOS disks and Data Packs, and the TI-99/4A's floppy and hard disks and the Portable Disk Drive's disks are built; Commodore's 1581 disks, MyDOS's larger Atari disks, the Adam's 320K disks and Acorn's and Atari's tapes are not); the VS Code view (built) | As phases 1 to 6, for each system |

The Macintosh's MFS and HFS volumes have all of it.
The Alto's volumes, on Diablo and Trident packs, are built too. A Lisa's ProFile images are read, converted, made and
changed by their sectors. Lisa and Lilith volumes arrive with those machines' own plans, through the same interface.

Test disks are built in code, and real ones stay outside the repository, as the ROM dumps do. The main check is the
emulator: the original DOS must list, load, save to and delete from the images we write. Random sequences of edits must
leave a volume that passes its check, and undoing them all must restore the original bytes.

## Decisions

Jeremy, 2026-12-21:

- The manager is a window in Retrocore Desktop first; VS Code follows.
- Edits reach the image file on Save, with undo until then.
- A running machine's disk is browsed live, and edits are applied by swapping the disk.
- Apple file systems are our own code, written from the documents. This replaces the CiderPress2 adapter of [the media
  library plan](Media.md).
- Apple II, TRS-80 and Color Computer, and CP/M get full writing first.
- Dragging copies and Shift moves. Files come out as exact copies by default. Pictures can be previewed and exported
  as PNG, not edited. Archives (ShrinkIt, `.zip`) and real floppy hardware are left out. Assembly is viewed as a
  disassembly, not edited in place.

## Other tools

Each covers one family well: [CiderPress II](https://ciderpress2.com) the Apple II and early Macintosh (Apache-2.0),
DiskBrowser the Apple II (GPL), Disc Image Manager Acorn, Commodore and Amiga (GPL), Cife CP/M (GPL). What is worth
taking from their published descriptions: two kinds of transfer, exact and converted; types kept in file names; a disk
map tied to the file list; a hex view beside it. The GPL tools' code is never read; any of them can be run to compare
results.
