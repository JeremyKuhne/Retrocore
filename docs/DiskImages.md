# Disk images

`retrocore media` shows what a disk image holds, lists its files and copies them out, whatever computer the image is of.
It also [changes the files](#changing-an-image) on some. Retrocore Desktop's [image explorer](#the-image-explorer) does the
same, with images beside your folders, and VS Code's [Disk Images view](VSCode.md#disk-images) shows and
changes images beside your code. From a build of this repository, run the command as `Retrocore.Debug media`.

```text
> retrocore media info games.dsk
DOS order
  Volume 1: DOS 3.3 "254", 489 of 560 sectors free

> retrocore media ls games.dsk
DOS 3.3 "254", 489 of 560 sectors free
  type   sectors      bytes    address  name
  B            3        300      $2000  MAZE
* T            2          6             NOTES
  A            2          4             A/B

> retrocore media get games.dsk MAZE files/
Copied MAZE, 300 bytes, to files/MAZE#062000.
```

| Command | Does |
| --- | --- |
| `media info <image>` | The image's format, its volumes and their room, and what of it did not read |
| `media ls <image> [directory]` | A directory's files; `*` marks a locked one |
| `media get <image> <name> [output]` | Copies a file to a folder, the current one by default, or to a new file's path |
| `media get <image> --all <folder>` | Copies every file, with directories as folders |
| `media view <image> <name>` | Shows a file: text, a BASIC program's listing, or bytes in hex |
| `media map <image> [name]` | Shows which of a volume's sectors are files', free, or the system's, and which are the named file's; for a tape, when each file plays |
| `media check <image>` | Lists what is wrong with a volume, numbered; see [Checking and repairing](#checking-and-repairing) |
| `media repair <image> <number>` | Repairs one of those, and checks again |
| `media deleted <image>` | Lists the deleted files that are still whole, numbered; see [Recovering deleted files](#recovering-deleted-files) |
| `media recover <image> <number> [name]` | Puts one of those back |
| `media compare <image> <other image>` | Lists what differs between two images; see [Comparing two images](#comparing-two-images) |
| `media find <text> <image or folder>...` | Finds files by name, in images and in folders of them |
| `media sectors <image>` | Lists the disk's sectors, and what is wrong with any; see [Sectors](#sectors) |
| `media read <image> <sector> [output]` | Shows a sector in hex, or copies it to a file |

A Macintosh's disk is a DiskCopy 4.2 image, its raw sectors, a [MOOF](#woz-and-moof-images-of-35-inch-disks), or a hard
disk's blocks, a SCSI one's with its partitions. Its volumes are MFS or HFS. `ls` shows a file's type and creator, and
the length of its resource fork in place of an address; `view` and `find --contents` read its data fork. A `/` in a Macintosh's name shows as `:`, which
no such name has, since `/` divides directories here. On a TI-99/4A's hard disk it shows as a period, which no TI's name
has.

```text
> retrocore media ls "System Tools.img"
HFS "System Tools", 55 of 1594 blocks free
  type         blocks      bytes  resources  name
  FNDR ERIK        13          0       4965  Desktop  (hidden)
  APPL cfbj       253          0     129214  Installer
  cfbj cfbj        88          0      44959  Installer Script
  ttro ttxt        12       5366        344  Read Me
  DIR                                        System Folder
  APPL ttxt        38          0      19044  TeachText
```

`info`, `ls` and `find` take `--json`. `ls`, `get` and `view` take `--volume <number>`, one of `info`'s numbers, for an
image with several volumes; the first is the default. `get` replaces a file only with `--overwrite`.

`view` chooses the form from the file's type and contents; `--text`, `--hex` and `--code` say which instead. Text shows
a byte that is no character as `\x` and its code. `--code` shows the instructions of the machine's processor, where the
file loads: the address that `ls` shows for a program, the blocks of an RS-DOS machine-language file or an LDOS or
TRSDOS 6 program, the address in a Model 100's `.CO` file, the address that a SOS interpreter starts with, `$2000` for a
ProDOS system program, `$0100` for a CP/M or MSX-DOS `.COM` file, or else 0, as for an Atari ST program's code, whose place in
memory TOS chooses. It follows the program from where it starts, so tables, text and variables that it finds show as
data, such as `.byte`. Bytes that nothing says are code or data show as instructions, which Retrocore Desktop dims in
a file's preview, beside its bytes and in a comparison. Apple Pascal's files, which are mostly p-code, have no such form. `find` looks
for the text anywhere in a name, or matches the whole name when the text has `*` or `?`, and ignores case. With
`--contents` it also looks in the files, as text and as listings, and shows the line. It exits with 1 when it finds
nothing.

## Changing an image

```text
> retrocore media put games.dsk files/MAZE#062000
Copied files/MAZE#062000, 300 bytes, to MAZE.

> retrocore media put games.dsk maze.bin MAZE --type B --address 0x2000 --overwrite
Copied maze.bin, 300 bytes, to MAZE.
```

| Command | Does |
| --- | --- |
| `media write <image> <sector> <file>` | Writes a file's bytes in a [sector](#sectors) |
| `media format <image> [kind] [name]` | Makes an [empty disk](#formatting-a-disk) of an image |
| `media put <image> <file> [name]` | Copies a file onto the image |
| `media rm <image> <name>` | Deletes a file, or an empty directory |
| `media mv <image> <name> <new name>` | Renames a file |
| `media order <tape> <name> <place>` | Moves a file to a place on a [tape](#tapes), the first being 1 |
| `media lock <image> <name>`, `media unlock` | Locks or unlocks a file |
| `media mkdir <image> <directory>` | Makes a directory on a ProDOS, SOS, MyDOS, OS-9, Acorn ADFS, Atari ST, MSX-DOS, MS-DOS, Macintosh HFS, Lisa or TI-99/4A hard disk volume |

[Sectors](#sectors) can be written whatever system a disk has, and a disk [formatted](#formatting-a-disk).

The others change the files of these systems, and take `--volume` as `ls` does:

| System | Images |
| --- | --- |
| Apple DOS 3.3 and 3.2, Apple Pascal, SoftCard CP/M | DSK, DO, PO, 2MG, WOZ; D13 for DOS 3.2 |
| Apple Pascal, 3.5-inch | PO, 2MG, WOZ, DiskCopy 4.2 |
| ProDOS, SOS | DSK, DO, PO, 2MG, WOZ, HDV, DiskCopy 4.2 |
| LDOS 5, TRSDOS 6 and LS-DOS 6, on one side or two; the Model I's TRSDOS 2 and NEWDOS/80, on one | DMK, JV1, JV3, IMD, HFE |
| TRSDOS 1.3 of the Model III | DMK, JV3, IMD, HFE |
| TRSDOS 1.2 and 2.0 of the Model II | IMD, DMK, HFE |
| Color Computer Disk BASIC (RS-DOS) | JVC (`.dsk`), VDK, DMK, IMD, HFE |
| DragonDOS | VDK, JVC (`.dsk`), DMK, IMD, HFE |
| OS-9 of the Color Computer and Dragon, with directories | JVC (`.dsk`, `.os9`), VDK, DMK, IMD, HFE; a hard disk's sectors |
| Commodore DOS 2 (1541, 4040), and the 1571's, on one side or two | D64, G64; D71, G71 |
| Commodore DOS 1 (2040) | D67, G64 |
| Commodore 1581, each partition with a directory a volume too | D81, DMK, IMD, HFE |
| Commodore 8050, and 8250 or SFD-1001 | D80; D82 |
| Acorn DFS, each side a volume | SSD, DSD, DMK, IMD, HFE, JV3 |
| Acorn ADFS, 160K, 320K and 640K | ADF, ADL, DMK, IMD, HFE; a hard disk's sectors |
| Atari DOS 2.0 and 2.5, and MyDOS with its directories, to 16 MB | ATR, XFD |
| Adam EOS, on 160K and 320K disks and Data Packs | DSK, DDP |
| TI-99/4A | DSK, DMK, IMD, HFE, JV3; the sectors of a hard disk of Myarc's controller |
| TI-99/4A's UCSD p-System | DSK, DMK, IMD, HFE, JV3 |
| Portable Disk Drive and Portable Disk Drive 2, each bank a volume | PDD1, PDD2 |
| Altair CP/M, 8-inch and Minidisk | Raw sectors |
| Kaypro II and 4 CP/M | Raw sectors, DMK, IMD, HFE |
| 8-inch CP/M in IBM's 3740 format, such as the IMSAI's | Raw sectors, DMK, IMD, HFE |
| Amstrad CPC, AMSDOS and CP/M, in the system, data only and IBM formats, each side a volume | EDSK (`.dsk`), DMK, IMD, HFE |
| TRS-80 Model 4 CP/M | DMK, JV3, IMD, HFE |
| Commodore 64 CP/M; C128 CP/M Plus on one side, two, or a 1581's disk | D64, G64; D71, G71; D81, DMK, IMD, HFE |
| Adam CP/M, on 160K disks and Data Packs | DSK, DDP |
| Xerox Alto, each file system a volume | Packs of the Diablo 31 (`.dsk`) and 44 (`.dsk44`), and of the Trident T-80 (`.dsk80`) and T-300 (`.dsk300`) |
| Atari ST and MSX | ST, or an MSX's DSK, which is the same; MSA, DMK, IMD, HFE; an Atari's hard disk's blocks |
| MS-DOS, on the IBM PC's and its compatibles' floppy disks of 160K to 1.44 MB, with directories; and on their fixed disks, each DOS partition and logical drive a volume | Raw sectors (`.img`, `.ima`), DMK, IMD, HFE; a fixed disk's sectors (`.img`, `.hda`) |
| Macintosh MFS and HFS, each partition a volume | DiskCopy 4.2, MOOF, WOZ, 2MG, raw sectors, hard disks' blocks; DMK, IMD and HFE of a 720K or 1.4 MB disk, changed only when all its sectors are there |
| Lisa Office System and Workshop, with catalogs | DiskCopy 4.2, MOOF, WOZ; a ProFile's raw blocks (`.image`) or DiskCopy image |

The image is written only once the whole change is made, and the one it replaces is kept as its
[backup](Devices.md#saving). An image that is read-only or in a read-only library, or a locked 2MG,
WOZ, MOOF, DMK, JV3 or ATR, is not changed, nor is a WOZ or MOOF with a sector that does not read, though
a copy of it [converted](#another-format) to sectors can be. Sectors that DOS 3.2 formatted and never wrote don't stop
other changes to a WOZ, but can't be written themselves. A NIB or NBZ is only read, so
convert it first. Only the changed sectors' data is written, into the image as it is, so the rest of a G64's tracks stay
as they were read, and a D64's error codes are kept. On a TRS-80, RS-DOS, DragonDOS, OS-9, Amstrad CPC or Commodore disk a sector
that did not read, had a bad checksum, or that a D64's error codes mark is not given to a new file.

- `put` takes the name from the file's, and for Apple's own systems, not CP/M, the type and address from a [copy's
  name](#copies), such as `MAZE#062000`; a name after the file, `--type` and `--address` say them instead. For those a
  type is one that `ls` shows for a program, text or data, or a ProDOS type such as `TXT` or `'$06'` where the disk's
  system has one like it. A file with neither is binary, at address 0; a Pascal file's type is below. The contents are
  copied as they are; `--text` [converts them](#text-and-basic).
- `put` replaces a file only with `--overwrite`, which keeps the name it has, and the type and address unless they are
  given, or `--text` gives them. A locked file is not replaced, renamed or deleted.
- On ProDOS, SOS, an Acorn ADFS's, an Atari ST's, an MSX's, MS-DOS's, a Macintosh's HFS and a TI-99/4A's hard disk a name
  after the file can be a directory, or end in `/`, to copy into it. A new file or directory has the computer's date and
  time, but an ADFS disk has none.
- A ProDOS file of GS/OS's extended kind has a resource fork, whose length `ls` shows. New contents leave the fork as it
  is. A [copy](#copies) of such a file puts both forks back on a ProDOS volume. The Finder's information that GS/OS
  keeps beside them goes along to another ProDOS volume. On a Macintosh's the file has the type, creator and flags that
  a Macintosh gave it, and is one of its files from then on; a local copy has the ProDOS types in their place. ProDOS 8
  lists such files, but does not open them.
- The Pascal area that Apple's Pascal ProFile Manager made on a hard disk has up to 31 Pascal volumes. They are volumes
  of the image, after the ProDOS one, and their files change as a Pascal disk's do. Those of a volume that is
  write-protected, or has blocks that something else has too, do not. The area itself, `PASCAL.AREA`, reads as its
  blocks, and is not changed. In a partition its volumes do not open.
- On an Apple Pascal disk a file needs a run of free blocks in one piece, as for the Filer, whose K(runch joins them. A
  new file is `Text` or `Code` when its name ends in `.TEXT` or `.CODE`, and else `Data`, unless `--type` or the copy's
  name says another kind. There are no locks. A volume with a duplicate of its directory keeps the two alike.
- The TI-99/4A's p-System has the same disks as Apple Pascal, but for the order of its words. Such a disk is also one
  of TI's own, whose one file, `PASCAL`, has every sector, so it has two volumes: the p-System's first, and TI's as the
  second. A name is up to 15 letters, digits, and the marks `-`, `/`, `\`, `_` and `.`.
- On a CP/M disk the user number goes before a name, as in `3:NAME.TYP`, and `mv` with another one gives the file to
  that user. A name's end is its only type, and there is no address. A file fills whole 128-byte records, the last with
  `$1A` after its end. A locked file is a read-only one. A user's file over 15, such as the SoftCard III's system, is
  not changed. A SoftCard disk with no more than eight directory entries reads in either sector order, so its extension
  must be right: `.po` for ProDOS's order, `.dsk` or `.do` for DOS's.
- On a disk of the TRS-80's systems a name is `NAME/EXT`, or `NAME.EXT` for it. A locked file is one that needs a
  password to be deleted. `unlock` takes its passwords away; `lock` is left to the systems' own `ATTRIB`. The system's
  own files are not changed. A new file has no date, as the systems' dates end before today's, and one that is replaced
  keeps its date only on TRSDOS 1.3, which has the month that a file was made, and on the Model II's TRSDOS. The Model
  I's TRSDOS 2 and NEWDOS/80 have no dates.
- On a Model II's disk a new file has records of one byte, so that it ends where its bytes do, unless it fills whole
  sectors and is not text: BASIC takes those for its own programs. A machine-language program, in the form that TRSDOS's
  `DUMP` writes, is marked as one, which TRSDOS needs to run it, and its last sector is filled out with zeros. A file
  with records of variable length has the byte before each that says how long it is.
- On an RS-DOS disk `--type` is `BASIC`, `data`, `machine` or `text`, with ` ASCII` after it for a file of text. Without
  it a new file has the type of its extension, `.BAS`, `.BIN`, `.TXT` or `.ASM`, or else is `data`, and is ASCII when
  all of it is text, except for `.BIN`. There are no locks, and no address but in a machine-language file's own
  contents.
- On a DragonDOS disk a name is up to 8 letters, digits and `-`, and up to 3 more after a period; `NAME/EXT` is taken
  for that too. A name with no extension takes its period on the Dragon, as in `KILL"NOTE."`. There are no types or
  addresses to give: a BASIC program or a machine-language file says so in its own first 9 bytes, with its addresses,
  and any other file is data. A locked file is one that `PROTECT ON` protects. Only the directory's first 128 entries
  are used, as DragonDOS [goes wrong](Dragon.md#the-rom-sources) past them, and the sectors that its own `KILL` cannot free are
  used last. A file in more than four pieces takes more than one entry.
- On an OS-9 disk a name is up to 29 letters, digits, periods and underscores, a letter first, and small letters stay
  so. There are no types or addresses: a module, such as a program, says that it is one in its first bytes, and a new
  one gets the attributes that let it run. A locked file is one that its owner may not write. The file that the disk
  starts from, `OS9Boot`, is replaced only where it goes in one piece, and the disk's first sector then says where. A
  new or replaced file has the computer's date and time.
- On a Lisa's disk a name is up to 32 of the Lisa's characters, but no hyphen, which parts the names of a path there.
  Small and capital letters are the same but stay as they are given. There are no types but the end of the name, such
  as `.TEXT` or `.OBJ`, and no addresses. A locked file is one with the Workshop's safety switch on. A new or replaced
  file has the computer's date and time. The catalogs that `mkdir` makes are for the systems from release 3.0 on, which
  brought catalogs in catalogs.
- On a Commodore disk a name is up to 16 of the characters from a space to `_`, but none of `, : * ? = "`, and no `@` at
  its start. A shifted character, as many names have, shows as the one here with its code, and can be typed so. `--type`
  is `PRG`, `SEQ` or `USR`. Without it a new file has the type of its extension, which is then not part of its name, as
  in the copies that `get` makes; and else it is `SEQ` when all of it is text, or `PRG`. A program's address is the
  first two bytes of its contents. A file has at least a byte. A relative (`REL`) file is renamed, locked and deleted,
  but not replaced, and one that GEOS gave an icon is only renamed and locked. The parts of GEOS's larger files are not
  followed, so the map shows them in use by no file. DOS 1 has no locks and no relative files. A 1581's partition is a
  file of type `CBM` on the disk that it is in, with all of its sectors: it is renamed, locked, deleted and copied to
  the computer, but not replaced or copied to another Commodore disk. One that was formatted with a directory is a
  volume too, whose files change as the disk's do. Making a partition is left to the drive.
- On an Acorn DFS disk a name is up to 7 characters, but none of `. : " # *` and no space, with its directory and a
  period before it, as in `B.NOTES`; without them it is in `$`. In the window, a name that does not fit loses its
  extension first. There are no types. The address and the execution address, which is the same unless something says
  otherwise, are up to `$2FFFF`, or `$FF0000` to `$FFFFFF` for the BBC Micro's own memory beside a second processor's. A
  file with an `.inf` file beside it, as [copies](#copies) have, takes its name, addresses and lock from that. In the
  window, an `.inf` file picked with its file is not copied itself. A file goes in the first gap that holds it, as
  `SAVE` puts one, so a disk can have more room than any one file can take; the machine's own `*COMPACT` makes the gaps
  one. An image that leaves off the empty sectors at its end still does. One that cuts a file short is not made longer
  until that file is replaced or deleted. A disk with the second catalogue of Watford's DFS, which gives 62 files, is
  not changed, nor are that catalogue's files listed.
- On an Acorn ADFS disk a name is up to 10 characters, but none of `# * . $ & @ ^ "` and no space, and keeps its case.
  `/` divides directories, and the ADFS's own form, as in `$.LETTERS.Memo`, is taken too. A slash in a name, which many
  have, shows as `:`. A local file's period becomes one, so `NOTES.TXT` is `NOTES:TXT` here and `NOTES/TXT` on the BBC.
  Addresses are up to `$FFFFFFFF`, where `$FF1900` is taken for `$FFFF1900`, the I/O processor's memory, and `.inf` files are as on a DFS disk. There are no types or dates. A new directory
  is locked, as `*CDIR` makes one, so unlock it before you delete it. A directory has up to 47 files. A file goes in the
  first gap that holds it, and `*COMPACT` joins the gaps, of which the disk's map has room for 80. A disk whose map has
  a bad checksum is not changed.
- On an Atari disk a name is up to 8 letters and digits, the first a letter, with up to 3 more after a period. There are
  no types, and a program's addresses are in its contents. A disk with an entry that neither Atari's DOS nor MyDOS
  makes is not changed, nor is one of DOS 1. On a disk that DOS formatted, or that `--system` made, the
  boot sectors follow `DOS.SYS` when it is written, renamed or deleted, as when DOS does that, so the disk starts or no
  longer does. On a DOS 2.5 disk with 1,040 sectors a file with a sector past 719 is marked, as DOS 2.5 does, so that
  DOS 2.0 does not list it.
- A MyDOS disk has directories, each of up to 64 files or directories, which need eight free sectors in a row. A disk of
  MyDOS's with more than 1,023 sectors, or 943 of 128 bytes, has files that only MyDOS reads. A directory that MyDOS
  made on a disk of Atari's DOS makes it list as MyDOS's.
- On an Adam disk or Data Pack a name is up to 10 letters, digits and ``! # $ % & ' + - . @ \ ^ ` { | } ~ _``, and keeps
  its case. `--type` is `A`, for text and SmartBASIC's programs, `H`, for files that start with a header, as SmartWriter
  and `BSAVE` write, another letter, or `$` and a code in hex, as in `'$02'`. Without it a new file has the type of its
  extension, which is then not part of its name, as in the [copies](#copies) that `get` makes; and else it is `A` when
  all of it is text, or `H`. The address that `ls` shows is in the header, so `--address` is refused. The file that a
  new one replaced on the Adam, whose type is a small letter, lists as `NAME (backup)` beside it. A file has its blocks
  in one piece. A new one goes after all others while there is room there, and then in a deleted file's place, and has
  all of that one's blocks, so a file can have more blocks than it uses. Blocks that EOS itself lost, as it does when a
  file is made shorter, are in no file and are not used again, and the [map](#the-disk-map) shows them as not the file
  system's.
- On a Macintosh volume a name is up to 31 of the Macintosh's characters, with `:` for `/`, and none starts with a
  period. A MacBinary file, as the [copies](#copies) are, has its own name, both its forks, its type and creator, its
  dates and its lock; where the Finder it came from had it is left out. Any other file is a data fork. A new one is of
  the type `TEXT` and TeachText's when all of it is ASCII text, and else has `????` for its type and creator. `--type`
  says them, as in `'TEXT ttxt'`, or the type alone, which gives a new file `????` for its creator. A file that is
  replaced keeps its resource fork, type and creator unless a MacBinary file, `--type` or `--text` gives others, and the
  date it was made. A file goes in one piece where there is room for that, and else in several. A volume is not changed
  when its software lock is set, an MFS volume's count of files is wrong, or two files have the same block. The 12
  bytes of tags that each block of a DiskCopy image has, which programs that rescue files read, are written for the
  blocks that change as Apple's ROMs write them: the file's number, the fork, the block's place in it, and the time
  on MFS or the volume's count of writes on HFS. A deleted file's blocks keep theirs, and an image without tags stays
  without them.
- On a TI-99/4A disk a name is up to 10 characters, none a space or a period, and keeps its case. `--type` is `PROGRAM`,
  or what kind of records the file has, as the TI's Disk Manager shows it: `DIS/VAR 80`, or `DV80` in short, with `DIS`
  or `INT`, `FIX` or `VAR`, and a record's length. A new file is `PROGRAM` unless something says otherwise, and one that
  is replaced keeps its type. The contents of the others are as in the disk's sectors, whole records with the length
  before each one of a `VAR` file; `--text` makes them of [text](#text-and-basic). A `.tfi` file, as the
  [copies](#copies) are, says its type and lock itself, and its name unless the file was renamed. The address that `ls`
  shows for a program in machine code is in its contents, so `--address` is refused.
- On a TI-99/4A's hard disk, as Myarc's controller has them, files are as on its floppy disks, in directories of up to
  127 files and 114 directories, and get the computer's date and time. A slash in a name is a period here, both ways:
  `LOAD/SYS` lists as `LOAD.SYS`. A file with records of more than 255 bytes, or of none, is not copied out, as a `.tfi`
  copy has no place for their length, and is replaced only by one of another type. An empty directory is deleted as a
  file is. Deleting the file that stands for `DSK1` takes that away from the disk.
- On a Portable Disk Drive's disk a name is up to 24 characters. The Model 100's own have up to 6, a period and an
  extension of 2, and its DOSes put spaces before the period: `NOTE.DO` is written as `NOTE  .DO`, in capitals, and
  either form finds it. A bank has up to 40 files of up to 65,534 bytes. The extension is the file's type and a program
  has its addresses in its contents, so `--type` and `--address` are refused, and there are no locks. The two banks of
  a Portable Disk Drive 2's disk share its room. A disk without a directory, as one that a program wrote by sector can
  be, is not changed. While a file's sectors cannot all be found, no other is written.
- On an Alto pack a name is up to 38 letters, digits and `+ - . ! $`, without the period that ends every name on the
  pack, and there are no types, addresses or locks. A replaced file keeps its place, as programs keep the addresses of
  files as hints, and the pack's boot sector changes with the file it starts, which is not deleted. A new or replaced
  file has the computer's date and time, in Greenwich's. A Trident pack's files are the same, but the Alto does not start
  from one. A T-300's has up to three file systems, which are volumes named by the numbers that Xerox's `TFU` gives them,
  from 0.
- On an Atari ST's, an MSX's or MS-DOS's disk a name is up to 8 characters and 3 more after a period, its letters in
  capitals. There are no types or addresses, and a locked file is a read-only one. `\` divides directories as `/` does.
  The root directory has a fixed number of entries, 112 on most floppy disks, 64 on MS-DOS's of one side and 224 on high
  density ones. A volume whose two file allocation tables differ, or that has sectors the disk lacks, is not changed.
  MSX-DOS 1 has no directories but the root, and does not see what others hold.
- A disk whose catalog is damaged is not changed. A change that would write over a sector with a bad checksum on a
  TRS-80, RS-DOS, DragonDOS, OS-9 or Acorn disk is refused too. On ProDOS and SOS a damaged file or subdirectory stops
  every change, since what is free is then not known, but renaming and locking the others. Except on CP/M, whose
  directory alone says what is free, a sector that a file uses is never given to another, though the disk says that it
  is free.

### Tapes

```text
> retrocore media map games.cas
Color Computer tape
  Starts   Lasts  File
    0:00    0:12  MAZE      machine
    0:12    0:04  MENU      BASIC

> retrocore media order games.cas MENU 1
MENU is now file 1.
```

A CAS image of a TRS-80 Model I, III or 4 tape or of a Color Computer tape lists its files in the order that they are
on it. They are added, replaced, renamed, deleted and moved as a disk's are, and every file that is not changed keeps
its bytes, leader and all. What follows a file up to the next one's leader goes with it.

A Model 100's, a TI-99/4A's and an Apple-1's tape is a WAV recording, and a Color Computer's can be one. A recording is
changed in the same way: the sound of every file that is not changed stays as it was recorded, with the recording's other chunks, and a new file's is
made as the machine makes it, in the recording's own sample rate and format.

A TAP image of a Commodore PET, VIC-20, C64 or C128 tape and a WAV recording of one are changed so too, and so is a T64
image, which holds only programs. So are a UEF image of a BBC Micro's or an Electron's tape, and a CAS image or a WAV
recording of an Atari 8-bit computer's. The whole of an Atari's recording is made again when it is changed. A TAP image
of an Altair's tape has the bytes that its cassette board carried, and is changed so as well. A [new](#a-new-image)
tape is blank.

A WAV recording of a TRS-80's tape lists its files and copies them out, but is only read. [Convert](#another-format) it
to CAS to change it, or to play it in a machine, and convert a CAS image to WAV for a real machine to load.

A file's contents have the form that a disk of the same machine gives them, so it copies between the two as it is. A
file copied from a tape gets the extension that a disk needs:

| Tape | File | Contents | Extension |
| --- | --- | --- | --- |
| Level II, Model III BASIC | `BASIC`, from `CSAVE` | The tokenized program after `$FF`, as LDOS saves it | `.BAS` |
| | `SYSTEM` | A load module, as a `/CMD` file has it | `.CMD` |
| | `data`, all that a program recorded in a row with `PRINT #-1` | The tape's bytes, with their leaders; they are not replaced | |
| Level I | `BASIC` or `memory` | The bytes of memory from its address, which for a program is `$4200` | |
| Color Computer | `BASIC`, `data` | As RS-DOS has them, also with ` ASCII` in the type, which BASIC wants of a data file, whatever is in it | `.BAS`, `.DAT` |
| | `machine` | As `SAVEM` writes it, which must load in one piece | `.BIN` |
| Commodore | `PRG` | As a Commodore disk has it, the address before the bytes | `.prg` |
| | `SEQ` | The data, without the zero that ends it | `.seq` |
| BBC Micro, Electron | Every file, with its addresses and lock | As an Acorn's disk has it | |
| Atari 8-bit | `PROGRAM`, from `CSAVE` or `SAVE "C:"` | The tokenized program, as a disk has it | `.BAS` |
| | `TEXT`, such as from `LIST "C:"` | The text | `.TXT` |
| | `BOOT`, which starts with START held | The whole of its records, from its six-byte header | `.BIN` |
| | `DATA`, any other | The bytes, which can be a program's of either kind that this does not know | `.DAT` |
| TI-99/4A | `PROGRAM`, from `SAVE CS1` | The tokenized program or one in machine code, as a disk's `PROGRAM` file has it | |
| | `data`, any other, such as a record from `PRINT #` | The bytes, 64 or a multiple of it | |
| Altair | `BASIC`, from `CSAVE` | The tokenized program, as it is in memory | `.BAS` |
| | `machine`, a tape for MITS's loaders | The whole tape: its leader, its checksum loader, its records and its start | `.TAP` |
| Apple-1 | Every recording | The bytes. Nothing on the tape says where they go | `.BIN` |
| Model 100 | `BASIC` | The tokenized program, as a Portable Disk Drive has it, without the zero link at its end | `.BA` |
| | `text` | The text, without its `$1A` | `.DO` |
| | `machine` | Its load address, length and start, low bytes first, and its bytes | `.CO` |

- A new file goes at the end of the tape. A BASIC program's name on a Level II tape is one character, the first of the
  name given; Level I's files have none.
- A TRS-80 file is recorded at the speed of the tape's first one, 500 or 1500 baud, and Level I's at its 250. A CAS
  image's times are those of its bytes at that speed, without the seconds that its motor takes to start.
- A tape keeps only what a TRS-80 program loads and its start: a copy says so of a `/CMD` file with other records, such
  as its name, and a move leaves the original. A TRS-80 tape takes no text but a listing that converts to its BASIC.
- A file with a bad checksum, or that the tape ends in, is listed with what is wrong. A damaged Level I file cannot be
  told from data, and shows as that.
- A change after which the machine could not tell the files apart is refused, such as a file put after one that the tape
  ends in. So is a move that would leave data beside the first file to another one.
- A Model 100 file's name has up to six characters and the extension that says its kind, which a new name does not
  change. Text and listings that are copied to its tape become `.DO` and `.BA` files.
- A recording needs enough samples a second for the machine's 2,400 Hz tone, and 11,025 is enough. A change to one that
  has too few is refused.
- A Color Computer recording can run a little fast or slow, have noise, or have its waves upside down. A new file is as
  loud as the recording, and is made upside down too when it is.
- A Model 100 tape takes no file of more than 64K, twice the machine's memory, and a Color Computer recording none of
  more than 256K.
- The last file on a tape can be deleted, which leaves a blank one, except where nothing left would say which machine it
  is for: a Level I tape, and a Commodore's or an Atari's recording.
- A Commodore file's name has up to 16 characters. Every block is on the tape twice, and a byte that does not read from
  one copy is the other's. What a fast loader reads is not listed. It is moved, replaced and deleted with the program
  before it, and a warning says so. A header that ends the tape stays at its end.
- A Commodore tape takes no `USR` or `REL` file, and no data file with a zero in it, which would end it. A new program
  loads where `LOAD` puts it if its address is that of a machine's BASIC, and otherwise always at its own address, but
  for one on a PET's tape, which has no such programs, or on a recording, which does not say its machine. One that is replaced at the
  same address keeps which it was. A file whose header did not read whole is not renamed.
- An Acorn file's name has up to 10 characters. A locked one is not renamed, replaced or deleted until it is unlocked.
  A file without some of its blocks has zeros in their place, and says so. A new file is recorded at the tape's rate,
  1200 or 300 baud. What a program's own loader reads, but for a few bytes, is not listed: it is moved, replaced and
  deleted with the file before it, and a warning says so. A file that did not read whole is not renamed or unlocked, but can be deleted though it is locked. What the
  image says about itself before the tape's start stays.
- Retrocore reads and writes no WAV recording of an Acorn's tape.
- An Atari's files have no names on the tape, so they are not renamed, and a new one's name is not kept: each is listed
  by what it is. A new BASIC program or boot tape gets the short gaps between records that `CLOAD` and START read, and
  any other file the long ones, for programs that stop the tape after each record. One that replaces another that is
  read in the same way keeps its gaps. `LOAD "C:"` stops it too, so save a
  program for it in the machine.
- An Atari's records have no numbers, so a lost one leaves no sign but the others. What is not in the operating system's
  records, such as a turbo loader's, is moved, replaced and deleted with the file before it, and a warning says so.
- An Atari recording with sound beside its data, or with more than files, such as a turbo loader's data, is only read, as
  a change could lose them. Convert it to CAS to change it, which keeps all but the sound.
- A TAP image of a C16 or Plus/4, version 2, is not read.
- A TI-99/4A's and an Apple-1's files have no names on the tape either. A TI-99/4A's has at most 255 records of 64 bytes,
  each on the tape twice. One that reads from neither copy is zeros here, and the file says so. The tape takes no file of
  records from a disk, and it fills the last record of data with zeros, which are then in the file. Its
  contents say whether a file is a program. `--type PROGRAM` for one that is not is refused, and so is a program with
  more after it than its header says.
- An Apple-1's recording has no checksum, so nothing says when a byte is wrong. A new one starts with as long a tone as
  the cassette card's own. The card's `R` command wants the range that the bytes are for, such as `E000.EFFFR`.
- A program's name on an Altair's tape is one character, the first of the name given. A `.tap` image that is none of a
  Commodore's lists files only when it has programs from `CSAVE` or a tape for MITS's loaders.
- A copy of a Level I file has its address in its name, as in `LEVEL1#064200`, and goes back to a Level I tape so.
- A TRS-80 recording can run up to a tenth fast or slow, have noise, or have its waves upside down, and hold files of
  more than one speed. Only what follows a leader is read from it. A file that is cut short there can take the start
  of the next one for its own once the recording is a CAS image, which the conversion says. BASIC's programs have no
  checksum, so one whose sound drops out for just a byte or more can read as whole.

In the [image explorer](#the-image-explorer) the **Tape** pane shows the tape's files along its length, and a click on one selects
it. Under them a WAV recording's sound is drawn, also of one that no files read from. **Move Earlier on the Tape** and
**Move Later on the Tape** in a file's menu, or Alt+Shift+Up and Alt+Shift+Down, move it.

## Sectors

```text
> retrocore media sectors work.woz
WOZ, 560 sectors, 143,360 bytes
Tracks 0 to 34: sectors 0 to 15 of 256 bytes

> retrocore media read work.woz 17/0 vtoc.bin
Copied track 17, sector 0, 256 bytes, to vtoc.bin.

> retrocore media write work.woz 17/0 vtoc.bin
Wrote vtoc.bin, 256 bytes, to track 17, sector 0.
```

These work on every disk whose sectors read, whatever file system it has, or none. A sector is given as `track/sector`,
as `track/side/sector` on a format that keeps the sides apart, or as one number on a disk of blocks. The numbers are
the disk's own, so an Atari ST's sectors start at 1. `sectors` shows how each disk's are given, tracks that are alike on
one line, and lists the sectors that did not read whole. A track with no sector that reads is left
out. Where a track has two sectors of one number, the second is `17/0#2`.

A Lisa's ProFile, in raw blocks or in a DiskCopy image with 20 bytes of tags a block, as LisaEm writes it, has sectors of
532 bytes in either: a block's tags, and then its data. Raw blocks are known by the extension `.image`, by a first block that
a Lisa starts from, or by the size of Apple's 5 MB and 10 MB drives when the extension is not `.hda`, `.hdv`, `.img` or `.po`.

`write` takes a file exactly as long as the sector, and keeps the image it replaces as its [backup](Devices.md#saving).
Nothing checks that the disk still makes sense. A sector with a bad checksum gets a good one when it is written,
and one that a D64's, D71's or D81's error codes mark damaged is good again.

ATX, Teledisk, STX, IPF, NIB, NBZ and [flux](#flux-captures) images are only read. So
is a track that a WOZ or MOOF of a 3.5-inch disk keeps as the times of its transitions.

## A new image

```text
> retrocore media new work.po prodos WORK --size 800
Made work.po, a new ProDOS or SOS disk.

> retrocore media new boot.dsk dos33 --system "System Master.dsk"
Made boot.dsk, a startable DOS 3.3 disk.
```

`media new <image> <kind> [name]` makes an image of a formatted disk with no files. The image's extension says its
format. `media new` alone lists the kinds:

| Kind | System | Images | Name | `--system` |
| --- | --- | --- | --- | --- |
| `dos33` | DOS 3.3 | WOZ, DSK, PO, DO, 2MG | | Yes |
| `dos32` | DOS 3.2 | WOZ, D13 | | Yes |
| `prodos` | ProDOS or SOS, 140K to 32,767K | WOZ, PO, DSK, DO, 2MG, HDV | 15 characters | Yes |
| `pascal` | Apple Pascal | WOZ, DSK, PO, DO, 2MG | 7 characters | Yes |
| `pascal-35` | Apple Pascal, 800K on a 3.5-inch disk | PO, 2MG, WOZ | 7 characters | Yes |
| `cpm-softcard` | SoftCard CP/M | WOZ, DSK, PO, DO, 2MG | | Yes |
| `cpm-altair`, `cpm-altair-minidisk` | Altair CP/M, 8-inch and Minidisk | DSK | | Yes |
| `cpm-8inch` | 8-inch CP/M, such as the IMSAI's | DSK, DMK, IMD, HFE | | Yes |
| `cpm-kaypro2`, `cpm-kaypro4` | Kaypro II and 4 CP/M | IMG, DMK, IMD, HFE | | Yes |
| `cpm-model4` | TRS-80 Model 4 CP/M | DMK, JV3, IMD, HFE | | Yes |
| `cpm-adam` | Adam CP/M, a 160K disk or a 256K Data Pack | DSK, DDP | | Yes |
| `cpm-c64` | Commodore 64 CP/M | D64, G64 | | Yes |
| `cpm-c128`, `cpm-c128-ds` | C128 CP/M Plus, on one side, or both of a 1571's disk | D64, G64; D71, G71 | | Yes |
| `cpm-c128-1581` | C128 CP/M Plus, on a 1581's disk | D81, DMK, IMD, HFE | | Yes |
| `ldos`, `trsdos6`, `lsdos` | LDOS 5.1, TRSDOS 6.2, LS-DOS 6.3: 40 tracks, one side | DMK, JV3, IMD, HFE | 8 characters | |
| `ldos-360`, `trsdos6-360`, `lsdos-360` | The same with two sides | DMK, JV3, IMD, HFE | 8 characters | |
| `ldos-720`, `trsdos6-720`, `lsdos-720` | The same with two sides of 80 tracks | DMK, JV3, IMD, HFE | 8 characters | |
| `trsdos-model2`, `trsdos-model2-12` | TRSDOS 2.0 or 1.2 of the Model II, 8-inch | IMD, DMK, HFE | 8 characters | |
| `rsdos` | Color Computer Disk BASIC | DSK, DMK, IMD, HFE | | |
| `dragondos`, `dragondos-360`, `dragondos-720` | DragonDOS: 40 tracks on one side, or on two, or 80 on two | VDK, DSK, DMK, HFE | | |
| `os9`, `os9-180`, `os9-360`, `os9-720` | OS-9: 35 tracks on one side, 40 on one or two, or 80 on two | DSK, VDK, DMK, HFE | Up to 32 letters and digits | |
| `commodore` | Commodore 1541 or 4040 | D64, G64 | 16 characters | |
| `commodore-1571` | Commodore 1571, both sides | D71, G71 | 16 characters | |
| `commodore-2040` | Commodore 2040, DOS 1 | D67, G64 | 16 characters | |
| `commodore-1581` | Commodore 1581, 3.5-inch | D81, DMK, IMD, HFE | 16 characters | |
| `commodore-8050` | Commodore 8050 | D80 | 16 characters | |
| `commodore-8250` | Commodore 8250 or SFD-1001, both sides | D82 | 16 characters | |
| `acorn` | Acorn DFS, 80 tracks | SSD, DSD; HFE of one side | 12 characters | |
| `adfs`, `adfs-320`, `adfs-160` | Acorn ADFS: 80 tracks on two sides, 80 on one, or 40 on one | ADL, or ADF for one side; DMK, IMD, HFE | 19 characters | |
| `atari` | Atari DOS 2.0 or 2.5, the 810's 90K | ATR, XFD | | Yes |
| `atari-enhanced` | Atari DOS 2.5, the 1050's 130K | ATR, XFD | | Yes |
| `atari-double` | Atari DOS 2.0D, 180K | ATR | | Yes |
| `mydos`, `mydos-enhanced` | MyDOS, the 810's 90K or the 1050's 130K | ATR, XFD | | Yes |
| `mydos-double`, `mydos-360`, `mydos-720` | MyDOS, 180K, 360K or 720K in double density | ATR | | Yes |
| `mydos-hd` | MyDOS, 128K to 16,383K | ATR | | Yes |
| `adam` | Adam EOS, a 160K disk or a 256K Data Pack | DSK, DDP | 11 characters | |
| `adam-320` | Adam EOS, a 320K disk | DSK | 11 characters | |
| `ti99`, `ti99-double` | TI-99/4A, 90K on one side or 180K on two | DSK, HFE | 10 characters | |
| `ti99-pascal`, `ti99-pascal-ds` | The TI-99/4A's UCSD p-System, 90K on one side or 180K on two | DSK, HFE | 7 characters | |
| `ti99-hd` | TI-99/4A hard disk for Myarc's controller, 64K to 32,768K | IMG, HDA | 10 characters | |
| `tpdd`, `tpdd2` | Portable Disk Drive, 100K, or Portable Disk Drive 2, 200K | PDD1, or PDD2 | | |
| `alto` | Xerox Alto, Diablo 31 or 44 | DSK, DSK44 | | |
| `alto-trident` | Xerox Alto, Trident T-80 or T-300 | DSK80, DSK300 | | |
| `mac400`, `mac800`, `mac1440` | Macintosh floppy disks: 400K, MFS, and 800K and 1.4 MB, HFS | IMG, DSK, DC42, MOOF | 27 characters | |
| `lisa` | Lisa Office System and Workshop, 400K | DC42, IMAGE | 32 characters | |
| `lisa-hd` | The same on a ProFile, 4,864K to 65,536K | IMAGE, DC42 | 32 characters | |
| `mac-hd` | Macintosh SCSI hard disk, 1024K to 262,144K, HFS, with Apple's driver | HDA, IMG | 27 characters | |
| `atarist`, `atarist-360`, `atarist-1440` | Atari ST, 720K, or 360K on one side, or the Mega STE's 1440K | ST, MSA, DMK, IMD, HFE | | |
| `msx`, `msx-360` | MSX, 720K, or 360K on one side | DSK, DMK, IMD, HFE | | |
| `atarist-hd` | Atari ST hard disk, 1024K to 262,144K, with partitions | IMG | | |
| `msdos`, `msdos-160`, `msdos-180`, `msdos-320`, `msdos-720`, `msdos-1200`, `msdos-1440` | MS-DOS on the IBM PC and its compatibles: 360K, or the K in the name, of which the last two are high density | IMG, IMA, DMK, IMD, HFE | | |
| `msdos-hd` | IBM PC AT fixed disk, 10,404K to 114,750K, with DOS partitions, or to 516,096K for a [286 clone](IbmPcAt.md#disks) | HDA, IMG | | |

- `--size` is what a ProDOS or SOS volume holds, in K: 140 unless it is given, 800 for a 3.5-inch disk, or up to a hard
  disk's 32,767. Only PO, 2MG and HDV hold more than 140K, and WOZ, of 400K and 800K. For an Atari ST's hard disk it is
  the whole disk, 20,480 unless it is given, for a Lisa's ProFile 4,864, and for a TI-99/4A's 19,680, or whole cylinders
  of 32K that hold as much.
- An Atari ST's hard disk has the fewest partitions that are each under 16 MB, up to four, and four larger ones past
  64 MB, which take version 3 or later of Atari's driver. TOS sees them once [the driver runs](AtariST.md#hard-disks).
- An IBM PC AT's fixed disk has the cylinders and heads of the BIOS's drive type of its size, 20,910K (type 2) unless
  `--size` says, and partitions as FDISK and FORMAT from DOS 3.30 make them: a primary DOS partition of up to 32 MB, `C`,
  that the machine starts from, and logical drives of up to 32 MB each in the extended DOS partition for the rest. Its
  master boot record is Retrocore's own, which starts the primary partition as DOS's does, and DOS's `SYS C:` makes that
  one start DOS.
- A new T-300 pack has its two large file systems, of 383 cylinders each. The last 49 cylinders are left for the Alto's
  `TFU`, as `tfu drive 1000 | erase` makes a third one there.
- A volume that has a name is `BLANK` when none is given.
- `--system` copies the system from another disk of the same kind, so that the new one starts its machine: the boot
  tracks; on Apple Pascal the `SYSTEM.` files, from a disk of the same size; for ProDOS `PRODOS` and `BASIC.SYSTEM`, or
  the first other `.SYSTEM` file of type `SYS`; for SOS its kernel, interpreter and driver files; for the C128's CP/M
  `CPM+.SYS` and `CCP.COM`, and for the C64's the drive's directory too; and for an 8-bit Atari the boot sectors,
  `DOS.SYS` and `DUP.SYS`. The C128's goes from a disk of one side to one of two and back, but not to or from a 1581's.
  Retrocore has no system of its own to give. The TRS-80's disks that start their machine are made with the system's own
  `BACKUP`, OS-9's with its `COBBLER` or `OS9GEN`, Disk BASIC is in the Color Computer's ROM, DragonDOS in the Dragon's
  controller and TOS in the Atari ST's, MSX-DOS is two files copied to a disk that the [MSX](Msx.md#disks) formatted, a
  Commodore drive, a BBC Micro's DFS and ADFS, an Adam and a TI-99/4A's disk controller and P-Code card have their own,
  and an Alto's operating system is installed for its own pack, so another that starts is a copy of the pack. A Lisa's
  system is put on a disk by its own installer. A disk with a damaged sector, or in a format that is only read, such as
  Teledisk or A2R, is refused. An MS-DOS disk is made startable by its `SYS`, or by `FORMAT /S`, which makes it anew.
- A new Commodore disk has two letters or digits at random for its ID, by which the drive tells that a disk was
  changed for another. A CP/M disk's is always `65`, or `80` on a 1581's disk.
- A Macintosh disk's name keeps its case, and can have spaces and the Macintosh's other characters, but no colon or
  slash. It is empty as the Macintosh's own initialization leaves one: Apple's Installer makes it a disk that starts. A
  [Hard Disk 20](Macintosh.md#hard-disk-20) is made as a blank one, and the Finder initializes it.
- `mac-hd` is a disk for the [SCSI port](Macintosh.md#scsi-hard-disks), with one volume and Apple's driver, version
  7.3.5, which is built from [the SDK's source of it](conversions/MacScsiDriver.md).
- `--partitions 10M,5M,rest` gives a `mac-hd`, `atarist-hd` or `msdos-hd` disk [partitions](#a-hard-disks-partitions)
  of those sizes. The first takes the name.
- `new` replaces a file only with `--overwrite`, and keeps it as the [backup](Devices.md#saving).

A blank tape has no files. It has no name of its own, and `--system` is refused:

| Kind | Tape | Images |
| --- | --- | --- |
| `tape-c64` | Commodore 64, and C128 | TAP, T64 |
| `tape-vic20`, `tape-pet` | Commodore VIC-20, or PET | TAP |
| `tape-bbc` | BBC Micro and Electron | UEF |
| `tape-atari` | Atari 8-bit | CAS |
| `tape-ti99` | TI-99/4A | WAV |
| `tape-altair` | Altair | TAP, with no bytes |
| `tape-apple1` | Apple-1 | WAV |
| `tape-trs80` | TRS-80 Model I, III and 4, for Level II | CAS |
| `tape-coco` | Color Computer | CAS, WAV |
| `tape-model100` | Model 100 and 102 | WAV |

A blank CAS image of a TRS-80 or a Color Computer has only the leader that its files start with. A blank WAV file has a
comment that says which machine it is for. A blank CAS image of those two and any TAP image of an Altair are known as
tapes only by their extension, so keep it.

More kinds have no file system, for a machine to format as it would a disk from the box:

| Kind | Disk | Images |
| --- | --- | --- |
| `blank-apple2` | An unformatted 5.25-inch disk for an Apple II | WOZ |
| `blank-35`, `blank-35-400`, `blank-35-1440` | An unformatted 3.5-inch disk of 800K, 400K or 1.4 MB for an Apple IIgs or a Macintosh | WOZ, MOOF; the 1.4 MB one MOOF |
| `blank-commodore` | An unformatted 5.25-inch disk for a Commodore drive | G64, or G71 for two sides |
| `blank-floppy` | An unformatted disk for the machines with FM and MFM disks, such as the TRS-80s, of 80 tracks on two sides | DMK, HFE |
| `blank-blocks` | Blocks of zeros: a hard disk of 20,480K, or `--size` from 400K to 262,144K | HDA, HDV, IMG, PO, 2MG |
| `blank-profile` | Empty blocks with their tags: a Lisa's 5 MB ProFile, or `--size` from 4,864K to 65,536K, 9,728K being Apple's 10 MB one | IMAGE, DC42 |

### Formatting a disk

```text
> retrocore media format blank.woz dos33
Formatted blank.woz. The image it was is kept as its backup.
WOZ
  Volume 1: DOS 3.3 "254", 496 of 560 sectors free
```

`media format <image> [kind] [name]` makes an empty disk of an image, whose format and size stay. Without a kind it is
the system that the disk has, and without a name the volume keeps its own, when a new disk of the kind takes it. An
unformatted disk needs the kind. The kinds are those of a new image whose format and size fit, and one that does not fit
is refused with a list of those that do. `--system` copies a system as it does to a new image. A locked image is not
formatted.

## A hard disk's partitions

```text
> retrocore media new disk.hda blank-blocks
Made disk.hda: Empty blocks (hard or 3.5-inch).
> retrocore media partition create disk.hda apple
Apple partition map, 40,960 blocks, 20 MB
    #  type                      start      blocks        size  contents
    1  Apple_partition_map           1          63       31.5K  "Apple"
       free                         64       40896     20,448K
> retrocore media partition add disk.hda 10M hfs Work
> retrocore media partition add disk.hda rest prodos GAMES
> retrocore media partition resize disk.hda 2 8M
Apple partition map, 40,960 blocks, 20 MB
    #  type                      start      blocks        size  contents
    1  Apple_partition_map           1          63       31.5K  "Apple"
    2  Apple_HFS                    64       16384        8 MB  "Work"  volume 1, HFS "Work", 16056 of 16374 blocks free
       free                      16448        4096        2 MB
    3  Apple_PRODOS              20544       20416     10,208K  "GAMES"  volume 2, ProDOS "GAMES", 20405 of 20416 blocks free
The disk has no driver, and a Macintosh shows no volume of a disk without one.
```

The [image explorer](#the-image-explorer)'s and [VS Code](VSCode.md#disk-images)'s **Partitions…** make the same changes.

`media partitions <image>` lists them where they are on the disk, with the free space between, and `--json` gives the
same to a program. It reads three tables: Apple's partition map, of a Macintosh's SCSI disk and an Apple II's, that of
an Atari ST's hard disk, with its extended partitions, and an IBM PC's fixed disk's, with the extended DOS partition of
FDISK from DOS 3.30. Each edit ends with the list as it now is, as a partition's number, or an Atari's or a PC's drive
letter, can be another one after it. The image that it was is kept as the backup, and an edit that is refused changes
nothing.

| `media partition …` | What it does |
| --- | --- |
| `create <image> apple`, `atari`, `pc`, `pc-xt`, `clone286` or `tandy1000` | Puts an empty table on a disk: `pc` for the drive of an IBM PC AT or a PC XT of 1986, `pc-xt` for [an earlier PC XT's](IbmPc.md#hard-disks), `clone286` for [a 286 clone's](IbmPcAt.md#disks) of any size, and `tandy1000` for [a Tandy 1000's](Tandy1000.md#hard-disks), which are other drives. One with a table or a volume takes `--overwrite`. |
| `add <image> <size> [kind] [name]` | Makes a partition in the first free space with room, the longest for `rest`, or where `--at <block>` says, with an empty volume. `--unformatted` leaves it to the machine. |
| `rm <image> <number>` | Deletes one. Its space is free; the others stay where they are. |
| `format <image> <number> [kind] [name]` | Gives one an empty volume, of the kind and name that it has unless you say. An MFS one becomes HFS. It gets a new name, and so does a Macintosh volume whose name Retrocore doesn't give, such as one with a slash. An Atari's has no name, and a PC's none until DOS's `LABEL` gives it one. |
| `resize <image> <number> <size>` | Makes one larger or smaller with its files. |
| `move <image> <number> <block>` | Moves one, with all that it has, to where it starts then. The two places can overlap. |
| `rename <image> <number> <name>` | Changes the name in Apple's map. The volume keeps its own. An Atari's and a PC's have none. |
| `type <image> <number> <type>` | Changes the type, such as `Apple_HFS`, `GEM` or `04`. What is in the partition stays. |
| `start <image> <number>` | Picks the one that the machine starts from. |
| `get <image> <number> <file>` | Copies one to a file, as a volume alone. |
| `put <image> <number> <file>` | Copies such a file, of its size or smaller, into one. |
| `driver <image>` | Puts Apple's driver 7.3.5 on a Macintosh's disk, in the place of the one that it has. Where there is none, or it is too small, the driver takes 16K of free space, or 9.5K at the least. |
| `disk-size <image> <size>` | Adds free space at the disk's end, or takes it away. A PC's disk keeps its size, as its BIOS knows its cylinders by it. |

- **A size** is in K, or in MB as `10M`, or in blocks of 512 bytes as `800B`. `rest` is all of the longest free space, as far
  as a volume of the kind can have it, or for `resize` as large as the partition can get.
- **Kinds** are `hfs` and `prodos` on Apple's disks, `fat` on an Atari's, and `dos` on an IBM PC's.
- **Resizing** works on HFS and on the Atari's hard disk volumes, with their 16-bit tables. A volume
  grows into the free space right after it, as far as its allocation units allow: one made in a 10 MB partition takes up to
  32 MB as HFS, and a new one can have more. It gets smaller down to its last file, wherever that is, as no file is
  moved, but an Atari's of 16 MB or more never under that. A damaged volume is not resized:
  [repair](#checking-and-repairing) it first. For ProDOS and MFS, make a partition of the size and copy the files to it.
- **A Macintosh's driver** is a partition too, and stays as it is: it is not deleted, moved or resized, only replaced
  with `driver`. A disk without one shows no volume on a Macintosh. The driver of HD SC Setup 6.0.8 shows only the first HFS volume of a disk, and
  Apple's 7.3.5 all of them, so the list says when the disk has more than its driver may show.
- **An Apple II** needs no driver on the disk: its [SCSI card](Apple2.md) finds the ProDOS partitions in the map, and
  starts from the first.
- **An Atari ST** has drive letters for 14 partitions, `C` to `P`. Up to four are in the root sector, and more go in an extended one,
  which is made, or deleted, as they need it. One of 16 MB or more takes version 3 or later of Atari's driver. A disk that
  starts still does after an edit.
- **An IBM PC** has the primary DOS partition, `C`, and the logical drives of the extended DOS partition, `D` on, each
  after a boot record of its own, as FDISK from DOS 3.30 makes them. The first DOS partition that is added is the
  primary one, and the rest are logical drives; each is whole cylinders, the size asked for or more, and up to DOS 3.30's
  32 MB for `rest`. A volume of fewer than 20,740 sectors is FAT12 (type `01`), and a larger one FAT16 (type `04`), as
  DOS 3.30's FORMAT makes them; they keep their size. The machine starts from a primary partition, and a table that
  Retrocore makes has its own master boot record to start it, as DOS's does. A table that a later system made with
  Windows 95's extended partition (`0F`), or whose logical drives aren't in order, is only read. DOS before 3.30 reads
  only drive `C`, and before 4.0 only volumes of up to 32 MB.
- **A damaged table** is listed as far as it reads, with what is wrong with it, and is not edited. `media check` says
  what is wrong too, and `media repair` corrects what can be known, such as how many entries an Apple map has.
- **Files that aren't blocks alone** are edited in their own format, but keep their size. A CHD or ShrinkIt archive is only read. The disk
  of a running machine should be taken out of its drive first.

## Another format

```text
> retrocore media convert game.woz
DSK  .dsk  loses:
             Track 34 is not formatted.
PO   .po   loses:
             Track 34 is not formatted.
...

> retrocore media convert work.dsk work.woz
Wrote work.woz, a WOZ image.
```

`media convert <image>` lists the other formats that hold the same kind of disk, with what each would lose. `media
convert <image> <new image>` writes one, and leaves the image as it is. The new image's extension says its format, or
`--format` does. An image that would lose something is written only with `--lossy`.

| Disk | Formats |
| --- | --- |
| Apple II, 5.25-inch | WOZ, DSK, DO, PO, 2MG; WOZ and D13 for DOS 3.2; from [NIB](#apple-nib-images), [ShrinkIt](#shrinkit-archives) and [flux](#flux-captures) |
| Apple II, 3.5-inch and hard | PO, HDV, 2MG; DC42 of 400K, 720K, 800K and 1.4 MB; WOZ of 400K and 800K, and MOOF of those and 1.4 MB; from [ShrinkIt](#shrinkit-archives), and from [flux](#flux-captures) of 400K and 800K |
| Macintosh and Lisa, 3.5-inch | From DiskCopy 4.2 to MOOF, WOZ, PO, HDV and 2MG; from MOOF, WOZ and [flux](#flux-captures) of 400K and 800K to those and DC42 |
| Lisa, ProFile hard disk | IMAGE, the raw blocks with their tags; DC42, as LisaEm has them |
| Macintosh, raw sectors | PO, HDV, 2MG; DC42 of 400K, 720K, 800K and 1.4 MB; MOOF of 400K, 800K and 1.4 MB; WOZ of 400K and 800K |
| A hard disk of any machine, from [CHD](#chd-images) | HDA, IMG, HDV |
| TRS-80, Color Computer, Dragon, Kaypro and 8-inch CP/M | DMK, IMD, HFE, JV3, JVC (which is what `.dsk` means), VDK, JV1, a Kaypro's or single-density 8-inch CP/M disk's IMG; from Teledisk and [flux](#flux-captures) |
| Acorn DFS | SSD, DSD, DMK, IMD, HFE, JV3, JVC, JV1; from [flux](#flux-captures) |
| Acorn ADFS | ADF for one side, ADL for two; DMK, IMD, HFE, JV3, JVC; from [flux](#flux-captures) |
| Commodore | G64 and D64, or D67 for DOS 1's; G71 and D71 for two sides; D81, DMK, IMD and HFE for the 1581's; from a 1541's [NIB and NBZ](#1541-nib-and-nbz-images), and from [flux](#flux-captures) |
| Atari 8-bit | ATR, XFD; from ATX; from [flux](#flux-captures) to those and ATX |
| Atari ST and MSX, floppy | ST (which is what `.dsk` means for an MSX's), MSA, DMK, IMD, HFE, and STX from an IPF; from STX, IPF and [flux](#flux-captures) |
| ZX Spectrum +3 and Amstrad CPC | [EDSK](#cpc-and-spectrum-3-dsk-images) (which is what `.dsk` means for an IPF of one), DMK, IMD, HFE, and STX from an IPF; from EDSK, IPF and [flux](#flux-captures) |
| IBM PC and PCjr, floppy | IMG or IMA, DMK, IMD, HFE, ST, MSA; from Teledisk and [flux](#flux-captures) |
| Tapes of the TRS-80 Model I, III and 4 and of the Color Computer | CAS, WAV |
| Commodore tapes | TAP, WAV, T64; a T64 keeps only the programs |
| Atari 8-bit tapes | CAS, WAV |

- What is lost is, for example, a copy-protected track in a DSK, a deleted data mark in a JVC, a Macintosh disk's tags
  in a PO, and the recording itself in anything made from a flux capture or in a CAS made from a WAV.
- The lock is kept in WOZ, MOOF, 2MG, DMK, JV3, HFE and ATR. A sector that the image has only the ID of is lost in every
  format but ATX, STX and EDSK.
- A disk whose files Retrocore does not read, such as a game's, is converted by its size and extension: a DO or PO of
  140K to 160K, a DSK of less than 160K, a PO or HDV of any size, and any image whose format its contents say. A `.dsk`
  of another kind is refused, and one of 160K, which an Adam's has too.
- An image with several volumes that read in different formats is converted as the first, or as the one `--volume`
  gives.
- A disk's lock, a comment in an IMD, Teledisk or 2MG image, DiskCopy's or a VDK's name for a disk, and a WOZ's or MOOF's own
  title and the like are beside the data, as are bytes after the disk's own in a DMK, ATR or Kaypro image. A note says
  which of them a format does not keep.
- A tape's WAV is what the machine would record, of 44,100 samples a second, with a second of silence between a TRS-80's
  recordings. A tape that plays for more than 45 minutes is not written as one.
- A Model 100's, a BBC Micro's, an Altair's, a TI-99/4A's, an Apple-1's and a blank TRS-80 or Color Computer tape, the
  Altair's, Alto's, Adam's, TI-99/4A's and Portable Disk Drive's disks, the hard disks of an Atari ST, an
  Acorn ADFS and a TI-99/4A, and the disks of Commodore's 8050 and 8250 have no other format here.

### WOZ and MOOF images of 3.5-inch disks

A WOZ holds a 400K or 800K disk of an Apple II, and a MOOF one of a Macintosh, or a 1.4 MB one, as the bits on each
track, or as the times between its transitions. So they hold a copy-protected disk, whose own marks, gaps and track
lengths a disk of sectors loses. An Apple IIgs's 3.5-inch drives take a WOZ and a Macintosh's a MOOF, and either takes
the other of a disk it can read. What the machine writes goes in the tracks where the head was, and saves there; a track
of times becomes bits when it is written. Where nothing is recorded the drive reads noise, different each turn, as
some protections expect. The Apple II's own 3.5 disk controller does not take them.

A disk's files and sectors read, and change, as the tracks have them, with a Macintosh's tags. A disk of sectors
converted to either gets the tracks that a newly formatted disk has. A WOZ 1 image of such a disk, a MOOF of a Lisa's
5.25-inch disk and a disk of 720K, which neither has a kind for, are refused.

### Apple NIB images

A `.nib` image is an Apple II 5.25-inch disk's 35 tracks as a program reads them, 6,656 bytes each, so it keeps some
copy-protected disks that a sector image cannot. It is only read. An Apple II's, IIgs's or III's drive takes one, and a
changed disk saves as a WOZ, or as a sector image: `.dsk`, `.do` or `.po` for one of 16 sectors a track, and, from a
Disk II card's drive, `.d13` for one of 13. The format does not say which `$FF` bytes
synchronize the drive, or where a track ends, so Retrocore infers both: a run of three or more outside the sectors'
fields synchronizes, and a track ends where its bytes begin to repeat. A disk whose protection depends on either may not
start.

### 1541 NIB and NBZ images

A Commodore 1541's `.nib` image is another format: 8,192 bytes of each track, as the drive's head read them over a little
more than one turn of the disk, with the track's speed. It keeps copy-protected disks as a G64 does. An NBZ is a NIB that
is compressed. Both are only read. A 1540, 1541 or 1571 takes one, and a changed disk saves as another format that the
drive saves, such as G64. The format does not say how long a track is, so Retrocore takes the distance at which the
track's bytes repeat. Where they never do, the track gets the usual length, and `retrocore media ls` says so unless the
image marks the track as one with no sync.

### Flux captures

A2R, SCP and KryoFlux images hold the times between a disk's flux transitions, as a device that reads real disks found
them over several revolutions. Retrocore reads the sectors in them that a TRS-80's, Color Computer's, Acorn's or another
machine's FM and MFM disk controller would, from the best of the revolutions, and lists those that no revolution read
whole.

An Apple II's 5.25-inch disk, or Apple's 400K or 800K 3.5-inch one, reads as the bits of its tracks instead, as a WOZ or
MOOF image holds them, one whole revolution of each. So a copy-protected disk can start from its capture, in a Disk II
or an Apple III's drive, the IIgs's own drives of either size, or a Macintosh's, unless its protection is in bits that
read differently each time or in a track's exact length in time. Tracks between the whole ones are kept when they are the
disk's own. A Lisa's drive takes a 400K disk when all its sectors read, and an SE FDHD's or a Classic's the 720K and
1.4 MB disks too.

A 5.25-inch disk of a Commodore 2040, 4040, 1541 or 1571 reads as bits too, as a G64 or G71 image holds them, with each
track's speed and the half tracks that have data of their own. The second side is read when it is a 1571's. The back of
a disk that was turned over to use reads only from a capture made with it turned over. Those of the 8050, 8250 and
SFD-1001 are not read.

An Atari 8-bit disk reads as its sectors with where each is on the track and what protection does to them: other copies of
a sector, bad checksums, missing data and data that reads differently each time. An ATX image holds that, and the capture
converts to one. What an ATX image has no room for is the FD1771's marks $F9 and $FA, which become deleted data's, and a
track with sectors of both densities, which all become the first's.

A double-density disk is like a Color Computer's, and one of 128-byte sectors like some of CP/M's. So a disk is taken for
an Atari's when it has one of Atari's DOSes or MyDOS, or 128-byte sectors of which the first starts the disk. The
Atari's drive takes any.

| Image | Made by |
| --- | --- |
| A2R 2 and 3 (`.a2r`) | Applesauce |
| SCP (`.scp`) | SuperCard Pro, and other programs that write its format |
| KryoFlux streams (`track00.0.raw`, `track00.1.raw` and so on) | KryoFlux, and other programs that write its format |

A KryoFlux disk is a file for each track, named for its cylinder and side. Give any one of them, and the others of its
name in the folder are read with it; or a ZIP file with one disk's. In a folder, the media library and `media find` take
the first of its files for the disk.

These images are only read. A disk from one saves or [converts](#another-format) to another format, such as DMK or IMD,
WOZ for Apple's, G64 for Commodore's or ATX for an Atari's.
[Trs80Model3And2.md](Trs80Model3And2.md#disk-images) tells how the flux is decoded.

### HFE images

An `.hfe` image holds each track as the bits that the drive's head reads, marks and gaps included. It is the format of
the HxC floppy emulators, and a Gotek with FlashFloppy takes it too. These machines read and save it: the TRS-80s, Color
Computer, Dragons, Kaypros, IMSAI, BBC Micro, Adam, TI-99/4A, MSX, ZX Spectrum +3, Amstrad CPC, IBM PC, PCjr, Tandy 1000s, Atari STs, and the C64's and C128's 1581 and the C128's 1571. HFE
images of Commodore and Amiga disks, which are recorded otherwise, show no sectors.

- All three versions of the format read. Versions 2 and 3 can have weak bits, which here read the same each time.
- A changed disk saves to its image with only the changed sectors' bits written. The rest stays, the special codes of
  versions 2 and 3 included. A track that was formatted is laid out again where it was. When the image has no room for
  that, or for tracks that were added, or what changed has weak bits, all of the disk is written as a new image, and the
  save says which weak bits and unreadable sectors that drops.
- A new image is of version 1, which HxC recommends, at 250 kilobits a second for a double-density disk, or at 500 for
  an 8-inch or high-density one.
- An image that says it is write-protected is a locked disk, which file changes are refused on. HxC's own programs make
  some images so.

### CHD images

A `.chd` image is a hard disk that MAME has compressed. Every version of the format reads, 1 to 5, with each of the
compressions that `chdman` gives a hard disk: LZMA, deflate, Huffman codes, FLAC and Zstandard. It is only read: `convert`
writes the disk's blocks as an HDA, IMG or HDV image, which can be changed.

The hard disk of an Apple II, IIgs, III, Macintosh, Atari ST, TI-99/4A, PC XT, PC AT, 286 clone or Tandy 1000 takes a CHD as it is. What
the machine writes is saved to a new image of its blocks, never to the CHD.

- A CHD that has a parent holds only what differs from that other CHD. It is refused, and `chdman copy` with the parent
  makes a whole one.
- CHDs of CDs, DVDs, GD-ROMs and LaserDiscs are refused. So is a hard disk of more than 2 GB.
- A damaged one is refused when it does not decompress or a checksum is wrong. Versions 1 and 2, and version 5 without
  compression, have no checksums of their hunks, so damage there can pass.

### ShrinkIt archives

ShrinkIt packs files and whole disks of the Apple II and IIgs into archives, whose format is called NuFX: `.shk`, `.sdk`
for a disk, and `.bxy`, which has a Binary II header first. An archive of one disk reads as that disk. It is only read:
`convert` writes the disk as a WOZ, DSK, DO, PO, 2MG or, for a 3.5-inch or hard disk, HDV image, which can be changed.

An archive of files lists them as a ProDOS volume's, in the directories of their paths, with their types, dates and locks.
They are viewed, searched, compared and copied out, or onto another disk, but not changed. A file with a resource fork
is copied out as MacBinary with both forks, and onto a ProDOS or Macintosh disk with both. The disks of an archive that has
several, or files too, are in the list as images to copy out.

Retrocore Desktop [opens](Desktop.md) any disk of an archive, and [`library sort` and **Add Files…**](Libraries.md#sorting-many-images)
take them all, as they do a .zip file's images. Each is copied out as a `.po` or `.hdv` image named for the archive, or
with several disks for the volume.

- The compressions read are the two that ShrinkIt and GS/ShrinkIt make, LZW/1 and LZW/2, and none. An item packed
  with another, such as Huffman codes or Unix's `compress`, is refused.
- A damaged item is refused when it does not unpack or a checksum is wrong, and the others still read. An archive that
  is cut short reads up to there. Records older than version 3 have no checksum of the unpacked bytes, but for LZW/1, so damage
  there can pass.
- A file's comment, and what the Finder knew of it besides its ProDOS types, are left out.
- A 5.25-inch disk is in ProDOS's order in an archive, a DOS 3.3 one's too. It has the sectors' contents alone, so no
  copy protection.

### Compressed images

An image alone in a gzip file, such as `dos33.dsk.gz`, reads as the image, and so does the only image in a `.zip` file. The
kind of image is told by the name without `.gz`, or when that says none, by the name that the gzip file keeps in its header.
An image in a gzip file whose name says its kind can be changed, and is compressed again as it is saved. One in a `.zip` file
is only read: `convert` writes an image that can be changed. A `.zip` file with several images is extracted first, or
opened in Retrocore Desktop, which asks which one.

A machine's drive takes one too, from Desktop, VS Code or a launch configuration. It gets a copy, which is kept in local data's
`Unzipped` with what is saved to it, and is used again when the same file is put in again. The compressed file is never
changed. A drive or a launch takes the only disk of a ShrinkIt archive the same way.

- A gzip file that is damaged or cut short is refused. So is one of several parts, and one that unpacks to more than
  288 MB in the image explorer or 512 MB for a drive.
- A track of a KryoFlux capture that is compressed by itself is no image: its disk is all of its tracks.
- Other archives, such as `.7z`, `.rar` and `.tar.gz`, have to be extracted first.

### IPF images

An `.ipf` image is the Software Preservation Society's copy of a disk with its copy protection: what was written on each
track, rather than what a drive reads. Retrocore reads one of a disk that a PC or an Atari ST formats or could read, and
an [Atari ST's drive](AtariST.md), a [Spectrum +3's](Spectrum.md#disks) and an [Amstrad CPC's](AmstradCpc.md#disks) take it. It is
only read: `convert` writes it as an STX, or a Spectrum's or CPC's as an [EDSK](#cpc-and-spectrum-3-dsk-images), which keep most of the protection, or as the formats that hold its sectors alone.

- Most Amiga disks have no sectors of this kind. Such an image is refused, with the computers that it says it is for.
- An image is refused when a checksum of its tracks or their descriptions is wrong, or a track it lists has no data.

### CPC and Spectrum +3 .dsk images

The `.dsk` images of [Amstrad CPC](AmstradCpc.md#disks) disks are also what most [Spectrum +3](Spectrum.md#disks) disks come as. Their format
is EDSK here, as other `.dsk` files are nothing like them. The +3 and the CPC take both kinds: the standard ones, which start with
`MV - CPC`, and the extended ones, which hold copy-protected disks too. A disk that is changed in
a machine's drive saves as an extended one.

- An extended image has each sector's ID, data mark and errors, sectors longer than the track, and several readings of a
  sector that doesn't read the same twice. It has no place for where the sectors are on a track or how long they take to
  read, so an IPF written as one loses that, which few +3 games look at.
- A change to a file or a sector writes the changed sectors into the image, standard or extended, and leaves the rest of
  it as it is. One that needs a sector whose length, readings or ID are a protection's is refused, and a new file isn't
  put there.
- An Amstrad CPC disk whose directory has a drawing in it, as some games' have in entries of control codes, is only read,
  and the drawing isn't listed. So is one with CP/M Plus's labels, passwords or times.
- `convert` writes one of any disk with double-density sectors of 512 bytes but a D81's, as `edsk`.

## The image explorer

Retrocore Desktop's image explorer is a window that shows what is on an image. **Explore Files** on a drive opens it
on that drive's disk or tape, **Explore Files** on an image in the [media library](Libraries.md#in-the-media-library) opens it
on that image, and `retrocore-desktop --media <image>` opens it on one from the command line. [Go To](Libraries.md#go-to)
(Ctrl+Shift+P) finds images too, those opened lately among them.

- **It opens with the image's files**, and under them the headers of the **Info**, the **Preview** and the **Sectors**. A click on
  a header opens its pane or collapses it again. All are closed at first, and after that are as you last left them.
- **Info** says in its header what system the disk is of, and how many files and how much room it has. Open, it also has
  what the disk says of itself, and what its library knows of it, as a drive's
  [Info](Libraries.md#in-the-media-library) does. The pencil beside **Library** changes the same details, grouped by what a change is of: all
  of the title's releases, this release or this disk. Of an Apple DOS disk it says whether it starts up, which program DOS runs
  first, and how much of the tracks for DOS and of the catalog is used. DOS's version is that of Apple's master with the
  same DOS, or else is told by the disk's format, and "Apple's original" means that its tracks for DOS are as on one of Apple's masters, but for that program's name and
  the disk's volume number.
- **Volume** in a DOS disk's Info changes with a click on its number. A WOZ image has it at each sector too, where
  `CATALOG` finds it, and that changes with it, as does the number in the disk's copy of DOS when that starts from one
  volume alone, as DOS 3.1's does. Images of sectors, such as DSK and D13, have it only in the free sector table, and
  `CATALOG` shows 254.
- **Set as Startup Program** in a program's menu has DOS on that disk run it first, as `INIT` does with the program it
  saves. The list says "startup" after that program's name.
- **A lock** after a file's name says that it is locked. **Lock** and **Unlock** in its menu change that.
- **Duplicate** in a file's menu makes a copy beside it, with a number in its name.
- **A second pane** at the right is collapsed to a strip with the name of its image. A click on the strip, F9 or a drag
  over it expands it, to copy files to and from another image. Each pane has its own buttons, which act on its image
  alone: **Open**, **New**, **Close**, **Save**, **Undo**, **Redo**, **Add Files…** and **Extract…**, with the rest
  for the whole image under `...`, which a right click where the list has no file opens too. A file's own menu is for that file. A disk that is in one of the machine's drives has **Eject** in place of **Close**, which takes it out of the drive.
- **A pane with no image**, as the right one is at first and one is after **Close** with no other tab, lists the images at hand: those in
  the machine's drives, those opened lately and the libraries'. Double-click one, or drop an image there, to open it.
- **Images** show in tabs. An image with several volumes lists them first. A file with a problem has a warning
  sign, and its tip says what is wrong. **Open Image** opens a file whose extension is not an image's.
- **The preview** takes the form `media view` would. The list over it chooses another: **Source**, a BASIC program's listing in colors,
  **Text**, **Hex** or **Disassembly**. F3, or the button in its header, shows it alone, with the panes' room too. Shift+F3 opens and collapses it. The box over it finds in the whole file: text as it is shown, so
  words in a BASIC program's listing too, or bytes, for which it changes to **Hex**. Of a very long file it finds in the
  start that is shown. **All Files** finds in all of the image's files, in every folder: text in the BASIC programs, as they
  are listed, and in the text files, and bytes in every file. Its arrows go on from one file to the next.
- **Sectors** shows [which sectors each file has](#the-disk-map), and finds text and bytes in them. The button in
  its header shows them alone, with the panes' room. Ctrl+F3 opens and
  collapses it.
- **Copying** goes to the image the other pane shows, with the arrow or F5, for all the files selected. **Extract…**
  copies them to a folder you choose, with the names [below](#copies), and **Add Files…** copies files from the PC to the
  image. Files can be dragged too, between the panes and to and from the system's own windows. It asks once when names are taken, and once whether to [convert
  text and BASIC](#text-and-basic) for another system.
- **On an image** files can also be moved to the other pane, renamed, deleted and locked, and directories made on the
  systems that have them, where [the command line](#changing-an-image) can do so. Dragging with Shift held moves.
- **New Image** lists the kinds of disk and tape, those for the machine shown first, and then shows one form with usual
  values in it: the size, name, partitions and system where the kind has them, the format, the file's name and its
  folder. An Apple II's 5.25-inch disk is a WOZ unless you pick another format. The folder is the one of the last
  image made, else your own library's. A line in the form says what won't do. **Create** writes [the
  image](#a-new-image) and opens it.
- **Format Disk…** under `...` lists the kinds of disk that [fit it](#formatting-a-disk), and makes an empty
  one of it, as one change to undo until you save.
- **Partitions…** under a hard disk's `...` shows [its partitions](#a-hard-disks-partitions) and free space, to scale and as
  a list, and adds, resizes, moves, formats and deletes them. The selected one's end can be dragged too. **More…** starts
  the machine from a partition, renames it, changes its type, copies its volume out to an image or in from one, and
  changes the disk's size or its Macintosh driver. Each change is one to undo until you save, so none asks first. A
  blank disk is asked what machine its table is for.
- **Convert…** under `...`, or in the menu of an image in a pane's list of them, lists [the other formats](#another-format) with what each would lose, asks again
  before it writes one that loses something, and opens it if its files read. Changes
  that are not saved are in the new image too.
- **Nothing is written until you save.** A dot marks a changed image's tabs, and **Unsaved**, on the left, lists such
  images that neither pane has in sight. Undo takes back any change, those saved too, and a move on both its images at once. Closing the window asks
  about what is not saved, and if Retrocore stops without that, as when the PC loses power, the window offers those
  changes the next time it opens. Those brought back together are one change to undo, but for an image whose file was
  changed since, or cannot be read, which has nothing to undo them to. When something else changed the file meanwhile,
  saving asks before it replaces that.
- **Editing** is typing in the preview: a text file or BASIC program as text, and any other file in hex.
  [What it keeps](#editing-a-file) is below. Ctrl+S puts the change in the image and saves the image; Escape, or a click
  elsewhere in the window, puts it in the image, not saved yet, as one change to undo. A change that is not in the image
  yet is lost if Retrocore stops. When a file can't be typed in, the preview's header says why, and **Unlock** there unlocks a
  locked one.
- **An image in an archive library** can be changed too. The first save of one asks, as it changes the archived disk itself.
- **Filter files** over each pane leaves only the files listed whose names have what is typed. On a disk with directories, Enter looks for
  the name in all of them and in the image's other volumes too.
- **A machine's drive** shows the disk or tape in it, with what the machine has written, and reads it again shortly
  after the machine writes; **Read Again** under `...`, or Ctrl+R, does so at once. It is changed like an image, beside
  the machine: Save puts the changed disk in the drive, between two instructions. It is still the disk of its own image,
  changed, and is saved to that image from the drive's row in the Machine view. If the machine wrote to the disk
  meanwhile, Save asks before it replaces that, and then offers to put the machine's back. A disk with changes that are
  not in the drive yet stays shown, or under **Unsaved** once its tab is closed, though the drive has another image's disk by then; it is
  saved once it is put back.
  - A program that has a file open, or a system that keeps the directory in memory, can write old data over the change,
    so leave it to a moment when the machine does nothing with the disk.
  - A locked disk is not changed, nor one in a drive that takes a disk only as the machine starts.
  - Changes that are not in the drive yet are not offered again when Retrocore stops. Nor is the other image's part of a
    move to or from the drive's disk, and what was changed on it after that.
  - The tape in a machine's recorder is changed the same way, but not a Color Computer's from a `.wav` file, nor an
    Atari's with sound beside its files. A TI-99/4A's from a `.wav` file is only read there, and a blank recording lists
    nothing there: change its file instead. It is at its start once it is saved to the drive, so a program
    that stopped it to read more of a file later loses its place. It is not replaced while the machine plays or records
    it: a recording is changed once it is saved to its file and inserted.
  - A Commodore's tape that came from a T64 image or a `.prg` file opens as a TAP, and is saved as a TAP or a WAV.
    One from a recording is not changed there when a pause on it has a length that a TAP only comes near to. Change the
    recording itself.
  - A Model 100's tape opens as its recording, also when it came from a `.BA`, `.DO` or `.CO` file. That file holds one
    of the tape's: saving to it from the drive's row keeps the last of its kind. It asks first, and the tape stays
    changed, as the rest of it is in no file until it is saved as a `.wav`.

A pane too narrow for every column, as when zoomed in, leaves out the address or date, then the type, then the size.

| Key | Does |
| --- | --- |
| Enter, Backspace | Opens a directory, an image or a file's preview; goes up a directory. In a library, Backspace goes up to a title or a folder |
| Alt+Left, Alt+Right | Back and forward |
| Tab | The other pane |
| F2 | Renames the selected file |
| F3 | The preview over both panes, and back. In a library, as Shift+F3 |
| Shift+F3 | Collapses the preview to its header, and opens it again |
| Ctrl+F3 | Collapses the sectors to their header, and opens them again |
| F4 | Edits the selected file, as text or in hex, or the selected sector while the map has the keyboard |
| Alt+Shift+Up, Alt+Shift+Down | Moves the selected file earlier or later on its [tape](#tapes) |
| F5, F6 | Copies or moves the selected files to the image in the other pane. In a library, F5 [copies titles to another](Libraries.md#copying-titles-between-libraries), and F6 [moves titles, releases or images](Libraries.md#moving-titles-releases-and-images) |
| F7 | Makes a directory |
| F8, Delete | Deletes the selected files from their image |
| F9 | Expands the right pane, or collapses it |
| Ctrl+T, Ctrl+W, Ctrl+Tab | In the image explorer, a new tab, close it, the next one |
| Ctrl+Z, Ctrl+Y | Undoes the last change to the image; makes it again |
| Ctrl+S | Saves the image |
| Ctrl+N, Ctrl+O | In the image explorer, makes an image; opens one |
| Ctrl+R | Reads the place again |
| Ctrl+=, Ctrl+-, Ctrl+0 | Zooms in and out, and back to 100%, as does Ctrl with the mouse wheel; the main window has the same zoom |
| Ctrl+Shift+P | [Goes to](Libraries.md#go-to) a machine, a title or an image |
| Ctrl+F, Ctrl+Shift+F | Filters the files in the pane by name, or finds titles in the library; with the keyboard in the preview or the sectors, Ctrl+F finds in those; in the library, Ctrl+Shift+F searches inside its images |

### Editing a file

- A BASIC program is edited as its listing, and is a program again when it is put in the image. A line that is not
  changed keeps the tokens it had, also one that the BASIC would not take typed, as some of Apple's own programs have.
  A line the BASIC does not take is said under the text as you type, and the program is not stored until it is right.
- Text shows every byte of the file. One that is no character, or that has not the form that the rest of the file has,
  such as a line end of another kind, is `\x8F` with its value, and can be typed so. New text has the top bits and the
  line ends that most of the file had. A CP/M file's text ends at its first end mark, `$1A`; when the text changes, end
  marks fill its last record, and a warning says when whole records after that one are left out. An MSX-DOS file's text
  ends there too, and keeps its mark.
- The file keeps its name, type and address. One opened and not changed stays the same byte for byte.
- Edited in hex instead: every other file; files of records, which have zeros among their text; programs whose lines are
  out of order; the programs of TRSDOS 6's BASIC and the Model II's; and Pascal's text with bytes that its Editor does
  not write. With **Hex** chosen over the preview, any file is edited so. **Disassembly**, and a program as **Text**, are only shown.
- Files on systems that Retrocore does not write, damaged ones, and those that the disk could not take back, such as
  CP/M's own, are not edited; the preview shows their bytes.

Hex has 16 bytes to a row, with their addresses where the file has one. While it is typed in, under the bytes is the byte at the
caret, or the first one selected, as a number and a character, and the word that starts there. Tab goes between the
digits and the characters, and typing goes over what is there. Insert makes it go between instead, Delete and Backspace
take bytes out, and typing past the end makes the file longer. A character typed on an Apple II disk has its top bit as
the byte it replaces has, or the one before it. Ctrl+Z and Ctrl+Y undo and redo in the editor. Ctrl+C, Ctrl+X and Ctrl+V
take bytes as hex digits, or as characters in that column, where other programs get a period for a byte that is none.
Ctrl+F goes to the box that finds, which puts what was typed in the image first.

Of a file whose file system says what processor it is for, Ctrl+I shows the instructions beside the bytes, or under them where
there is no room, which follow what is typed. A click on an instruction selects its bytes. Enter in the bytes goes where
the operand of the instruction at the caret does, when that is in the file, and so does a click on the operand. Files of
over 512K are not listed.

| Key | |
|---|---|
| Ctrl+G | Goes to an address such as `2000`, or an offset such as `+100`, both in hex. |
| Alt+Left | Goes back to where the caret was before. |
| Ctrl+L | Fills the selected bytes with others, over and over. |
| Ctrl+D | Starts an instruction at the caret, whatever is before it, for one after data; once more takes that back. |
| Ctrl+I | Shows or hides the instructions. |

On DOS 3.3 and 3.2 disks a warning says what a change does besides. A file of records can have parts that were never
written, at which DOS ends a read: a change fills them with zeros. A program can have more sectors than its length says,
left from a longer version or read by the program itself: a change leaves them out.

### The disk map

The **Sectors** pane under the preview shows every sector of the active pane's volume, in the file system's own order, down each
column and on to the next, in as many columns as make the squares largest in the room there is. Pointing at one says which it is and what has it. The selected file's sectors have a
colour of their own, the other files' are gray in two shades, the directory's and the system's have another, and free ones are
outlined. A sector of the directory or the system with nothing in it is hollow, with a thicker line than a free one. A subdirectory's blocks are shown as a file's. A sector that something is wrong with has a red line around it:
more than one file has it, or a file has one that the disk says is free. The pane's header has the name of the selected
sector and what has it, and beside the map are its bytes, which the buttons over them move under it and back. When both don't fit there, they scroll together. Beside the bytes are their characters as ASCII; the button over them, which is over a file's bytes in the preview too, changes both to the characters that the disk's machine shows for them, those of the machine that Desktop shows when its drives take such an image. On a Commodore disk they are PETSCII's, with control codes reversed as between quotes. A machine whose ROM files are missing, or that has no characters to show, leaves only ASCII. Selecting a file goes to its first sector, and selecting a
sector selects the file that has it.

The box over the map finds text in all the sectors, those of the system, the directory and deleted files among them.
Its first button changes between text and bytes in hex, such as `A9 00 8D`. The sectors with a match are outlined, and the arrows, or Enter and Shift+Enter, go from one match to the next:
its sector and file are selected, and it is marked in the bytes. Text is found in capitals or not, whether or not its top
bits are set, and on an Apple II disk in inverse and flashing characters too. A match that goes on from one of a file's sectors
into its next is outlined in both, and the pane's header says where the rest is.

Type over the bytes beside the map to edit the sector, whose length stays. Enter or F4 in the map goes to them. What is typed is
stored as you go elsewhere, as one change to undo, exactly as typed: nothing checks that the disk still makes sense. A sector that the disk cannot do
without can leave the image with no file system that reads, which Undo takes back.

A disk with no file system that reads, or none at all, has its own [sectors](#sectors) there instead: written ones are filled, those with nothing but one repeated byte are outlined, and one that did
not read whole has the red line. One is typed over in the same way, on the formats that are written.

The map and its sectors are there on the systems that Retrocore writes, other than the Alto's, in the kinds of image it
changes. On CP/M a sector is a record of 128 bytes, as its files count them, whatever the disk's own sectors are. On a
Macintosh volume they are the disk's blocks of 512 bytes, though a file can be given more than one at a time.

### Checking and repairing

`media check`, or **Check for Damage…** under `...` in the image explorer, lists what is wrong with a volume: a file
or directory that does not read, a sector that more than one file has or that a file has and the directory needs, a
file's sectors that the disk says are free, and sectors that the disk says are in use but no file has. Only the systems
with a [map](#the-disk-map) have their sectors checked. `media check` ends with the exit code 1 when anything is wrong.

A repair is made by itself, as `media repair` with the fault's number or by picking it in the window, where it is one
change to undo and is not saved until you save it. There are three:

- **Give a file its own copy** of the sectors that it shares. Both files then read as they did, but the shared part can
  belong to only one of them, so look at both. An Apple Pascal disk whose files overlap is not repaired.
- **Mark what files have as in use**, on DOS, ProDOS, SOS, Commodore, Atari, TI-99/4A, DragonDOS, OS-9, Acorn ADFS,
  Portable Disk Drive, Macintosh and Lisa disks and the TRS-80's systems, so that no new file is written over them. MFS
  has where a file goes on in the same table, so there this is only for a file's last block: one that is lost before that
  doesn't read.
- **Mark what no file has as free**, on those, RS-DOS and DragonDOS. It is not offered while anything else is wrong, or
  while a DOS, ProDOS, SOS, Commodore, Atari, Portable Disk Drive or Macintosh file's sectors are not just as many as
  the directory counts for it, as what a file lost can be there. For the same reason, look at the files that another
  repair was for before you mark anything free. Some programs keep data on a disk without a file, so a disk that never
  lost anything can show this too: leave such a disk as it is. A place that an LDOS disk was formatted without is not
  counted, nor is anything on a TRSDOS 1.3 disk that starts the machine, whose system is in no file.

```text
> retrocore media check work.dsk
DOS 3.3 volume 254, 459 of 560 sectors free
1. LETTER and NOTES both have track 18, sector 13. What one wrote there can have replaced the other's.
   Repair 1: Give NOTES Its Own Copy
2. Track 19, sector 4 is in use, but no file has it. A damaged file, or one that Retrocore does not follow, could have it, so there is no repair.
```

### Recovering deleted files

`media deleted`, or **Recover Deleted Files…** under `...` in the image explorer, lists the deleted files that are
still whole: the disk still says where all of the file was, and nothing has been written there since. `media recover`
with a file's number puts it back, and so does picking it in the window, where it is one change to undo and is not saved
until you save it. It comes back with its own name, or with a number after it when another file has that now;
`media recover` takes another name after the number.

What deleting leaves differs, so this works on:

- **DOS 3.3 and 3.2.** The last character of a 30-character name is lost, as DOS keeps the file's place there.
- **ProDOS and SOS**, but for directories, which were empty when they were deleted. A file that ProDOS gave a shorter
  name before it was deleted can come back with the end of the longer one after it.
- **LDOS, TRSDOS 6, LS-DOS, TRSDOS 2 and NEWDOS/80**, but for a file in more than four pieces.
- **Commodore disks.** The file's type is lost, so it comes back as `SEQ` when all of it is text and else as `PRG`,
  with a doubt that says so. A relative file comes back as one, with its side sectors. A 2040's own DOS 1 clears where
  the file started too, so only one that Retrocore deleted comes back.
- **Atari disks**, but for DOS 1's.
- **DragonDOS disks.** A file in four pieces or more can have a doubt, as the disk no longer says
  where it went on.
- **OS-9 disks**, but for directories. The first letter of the name is lost, so the file comes back with an `X` there,
  or with the name you give. OS-9's own `del` clears how long the file was and where, so a file that it deleted does not
  come back, and one that Retrocore deleted does.
- **Adam disks and Data Packs**, and **TI-99/4A disks.** A file comes back whole, with its type and lock.
- **CP/M.** The file comes back as user 0's, as CP/M does not keep whose it was. Of deleted files with the same name,
  only those of one directory entry are listed, unless what is left makes up just one file.
- **Macintosh HFS disks**, where the catalog still has an old record of the file: the ROM leaves one where the file was
  the last in its part of the catalog, or became that when others were deleted. The file comes back with its name, its
  type and both its forks, to its directory, or to the root with a doubt when that is gone. The record can be from
  before the file's last change, with the name and length that it had then. Adding or removing a file with Retrocore
  writes the catalog's parts in use anew, and only parts that are no longer used can keep old records then.
- **Macintosh DiskCopy images, MFS and HFS**, by the tags of the blocks, whoever deleted the file. They have neither its
  name nor its type nor just where it ended, and some of it can be from before its last change, so it comes back as
  `Deleted 37`, by its number, with a doubt that says so.
  This is all that an MFS disk keeps, and a raw image of one has nothing to go by.

- **Lisa disks**, by the tags of the blocks, whoever deleted the file. The file comes back with its name, to the catalog
  it was in, or to the main one when that is gone.

Other systems' disks are not searched, and some have nothing left to go by: Disk BASIC on a Color Computer clears the
list of a deleted file's granules, TRSDOS 1.3 and the Model II's clear its whole entry, and Apple Pascal, Acorn's DFS
and ADFS and the Portable Disk Drive close up their directories. An empty file is listed only on a Lisa's disk. A file
can also have a doubt, which is shown with it: another deleted file had some of the same sectors, so one was written
over the other; a CP/M file may have gone on past what is left, or its entries may be from two files with its name; or a
file's list of blocks on a large ProDOS volume can be read in two ways, as ProDOS exchanges the halves of a deleted
file's list and SOS does not. Look at such a file before you rely on it.

```text
> retrocore media deleted silentype.dsk
SOS "SITYPE", 126 of 280 blocks free
1. SOS.KERNEL  SYSTEM, 38 blocks, 18,944 bytes
2. SOS.INTERP  SYSTEM, 50 blocks, 25,088 bytes
3. SOS.DRIVER  SYSTEM, 36 blocks, 17,920 bytes
> retrocore media recover silentype.dsk 1
Recovered: SOS.KERNEL.
```

### Comparing two images

`media compare` lists what differs between two volumes: the files that only one has, that are not the same on both, or
that only have another name. A file or directory that does not read on either is named, and is no difference. It ends with
the exit code 1 when anything differs, and `--volume` is the number of the volume in both images.

Files are compared as they read, wherever their sectors are, and disks of two systems can be compared. A name is the
same in any case, and as either system writes it: LDOS's `READ/TXT` is CP/M's `READ.TXT`. Types and locks are compared
only between disks of one system. Dates are not compared, nor are the directories and tables of free pages that LDOS
and the Alto list as files, and of a resource fork only the length is. Between two disks of one
system and size that have a [map](#the-disk-map), the sectors that differ are counted too: the system's, the
directory's, free ones, and those of files that read the same, such as what is after a file's end, or a file that is
in another place.

**Compare With…**, a button of the image explorer, compares an image in a window of its own with the image of its title that
differs least from it, or with one you choose where its title has no other. With an image open in the other pane too, it
compares those two, and a [media library](Libraries.md) compares the images selected in it. Click the name of either image to
choose another in its place: the images of the same title come first, with how much each differs, then those open here, the
rest of the media libraries and **Open Image File…**. With more than two images, each has its name on the right, and a click on
one shows it.

**Files** has each image's files beside the other's, with those that differ marked. Its arrows go from one of those to the next,
and **Only Differences** hides the rest. **Preview** has what the file selected holds on both:

- Its arrows, **Next difference** (F8) and **Previous difference** (Shift+F8), go through what differs in the file, and from
  its last on to the next file.
- The list of layouts has **Inline**, with the first image's lines over the second's, **Both**, with them beside each other, and
  **Left** and **Right**, with only one image's. In those, a line across is where only the other has some. Lines that
  differ are red for the first and green for the second, with a box around what changed in them.
- **Show lines that moved** has a few lines or more that one image has in another place in blue on both sides, with what changed
  in them boxed too. In a BASIC program those are lines with other numbers. The first of them says which line they moved to
  or from, and a click on that goes there, to the other side where only one shows. With both beside each other, a line with an
  arrow joins the two places. Where there are several, the one pointed at or last gone to stands out.
- **Hide lines that are the same** leaves only two of the lines that are the same around each difference. A click on how many are hidden
  shows them.
- **Count spaces as differences** says whether lines differ that only have other spaces.
- The form is chosen as in the explorer's preview: source for a BASIC program, whose lines are matched by their numbers, or
  text, hex or disassembly. The button beside **Text**, over the bytes, shows them as ASCII or in the machine's own characters.

Disassembly is compared by its instructions, whatever their addresses. One that leads to another address in the file is the
same when the same instruction is there in both files, so what comes after inserted code doesn't differ.

A renumbered BASIC program, with the same text under other numbers in at least two lines of three, is compared by its lines'
text instead. A line that goes to another number is the same when the same line is there.

A file's bytes are compared place by place, and lined up again after some that only one file has, unless one of the files is over
1 MB. The addresses on the two sides are then no longer the same. Sectors are always compared place by place. Images with no files that read are compared by their
sectors, when both have the same ones. Of images with several volumes, one volume is compared: the
one that is open, or else the first. Where not all could be compared, the line that sums up the differences says so, and its tip why. An
image in which nothing else differs is then **partly compared**, not the same.

```text
> retrocore media compare work.dsk old.dsk
First:  work.dsk, DOS 3.3 "254", 480 of 560 sectors free
Second: old.dsk, DOS 3.3 "254", 484 of 560 sectors free
changed      LETTER  3 of its 600 bytes differ, the first at $0021.
only first   NOTES  T, 600 bytes.
2 sectors of the directory differ: the first is track 17, sector 0.
2 files are the same.
```

## What reads

Any of these reads [compressed](#compressed-images) too, except one track of a KryoFlux capture by itself.

| File system | Images |
| --- | --- |
| DOS 3.3 and 3.2 | DSK, DO, PO, WOZ, 2MG, D13; NIB, [ShrinkIt](#shrinkit-archives) and [flux](#flux-captures), which are only read |
| ProDOS and SOS, with directories | DSK, DO, PO, WOZ, MOOF, 2MG, DiskCopy 4.2, HDV and other block images; NIB, CHD, [ShrinkIt](#shrinkit-archives) and [flux](#flux-captures), which are only read |
| Apple Pascal | 140K DSK, DO, PO, WOZ and 2MG; NIB, [ShrinkIt](#shrinkit-archives) and [flux](#flux-captures), which are only read; 800K PO, 2MG, WOZ and DiskCopy 4.2 |
| UCSD p-System of the TI-99/4A | DSK, DMK, IMD, HFE, JV3, Teledisk, [flux](#flux-captures) |
| LDOS 5, TRSDOS 6 and LS-DOS 6, on one side or two; the Model I's TRSDOS 2 and NEWDOS/80, on one | JV1, JV3, DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| TRSDOS 1.3 of the Model III | JV3, DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| TRSDOS 1.2 and 2.0 of the Model II, one side of 77 tracks | IMD, DMK, HFE, Teledisk, [flux](#flux-captures) |
| RS-DOS, 35 tracks | JVC (DSK), VDK, DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| DragonDOS, 40 or 80 tracks, on one side or two | VDK, JVC (DSK), DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| OS-9 of the Color Computer and Dragon, with directories | JVC (DSK, OS9), VDK, DMK, IMD, HFE, Teledisk, [flux](#flux-captures); a hard disk's sectors |
| Commodore DOS 2 (1541, 4040), and the 1571's, on one side or two | D64, G64; D71, G71; NIB, NBZ and [flux](#flux-captures), which are only read |
| Commodore DOS 1 (2040) | D67, G64 |
| Commodore 1581, each partition with a directory a volume too | D81, DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| Commodore 8050, and 8250 or SFD-1001 | D80; D82 |
| Acorn DFS, each side a volume | SSD, DSD, DMK, IMD, HFE, JV3, Teledisk, [flux](#flux-captures) |
| Acorn ADFS of the BBC Micro, Master and Electron, with directories: 160K, 320K and 640K disks, and hard disks | ADF, ADL, DMK, IMD, HFE, Teledisk, [flux](#flux-captures); a hard disk's sectors, whatever their extension; CHD, which is only read |
| Atari DOS 2.0 and 2.5, and DOS 1, which is only read | ATR, XFD; ATX and [flux](#flux-captures), which are only read |
| MyDOS, with directories, to 65,535 sectors | ATR, XFD; ATX and [flux](#flux-captures), which are only read |
| Adam EOS | 160K and 320K DSK, DDP |
| TI-99/4A | DSK, DMK, IMD, HFE, JV3, Teledisk, [flux](#flux-captures) |
| TI-99/4A hard disks of Myarc's controller, with directories | A hard disk's sectors; CHD, which is only read |
| CP/M of the SoftCard and SoftCard III | 140K DSK, DO, PO, WOZ and 2MG; NIB and [flux](#flux-captures), which are only read |
| CP/M of the Altair's 8-inch disk and Minidisk, the standard (IBM 3740) 8-inch disk, the Kaypro II and 4 and the TRS-80 Model 4 | The Altair's, 8-inch disk's and Kaypro's sector images; JVC, JV3, DMK, IMD, HFE, Teledisk and [flux](#flux-captures) |
| AMSDOS and CP/M of the Amstrad CPC, in its system, data only and IBM formats, each side a volume | EDSK (DSK), DMK, IMD, HFE; IPF, Teledisk and [flux](#flux-captures), which are only read |
| Macintosh MFS and HFS, each partition a volume | DiskCopy 4.2, MOOF, WOZ, 2MG, raw sectors, hard disks' blocks; CHD and [flux](#flux-captures) of 400K, 720K, 800K and 1.4 MB disks, which are only read |
| Lisa Office System and Workshop, with catalogs, in version 17 of the file system | DiskCopy 4.2, MOOF, WOZ; a ProFile's raw blocks or DiskCopy image |
| CP/M 2.2 of the Commodore 64's cartridge | D64, G64; NIB, NBZ and [flux](#flux-captures), which are only read |
| CP/M Plus of the C128, on one side or two, or a 1581's disk | D64, G64; D71, G71; NIB, NBZ and [flux](#flux-captures), which are only read; D81, DMK, IMD, HFE, Teledisk, [flux](#flux-captures) |
| CP/M 2.2 of the Adam | 160K DSK, DDP |
| Portable Disk Drive, each bank a volume | PDD1, PDD2: images of the 100K and 200K drives' sectors, with their ID sections |
| Xerox Alto, the files in the main directory | Packs of the Diablo 31 (`.dsk`) and 44 (`.dsk44`), and of the Trident T-80 (`.dsk80`) and T-300 (`.dsk300`) |
| Atari ST (FAT12 and FAT16), with directories, each partition a volume; and MSX-DOS 1, whose disks have the same 12-bit tables | ST, an MSX's DSK, MSA, STX, IPF, DMK, IMD, HFE, [flux](#flux-captures), a hard disk's blocks; CHD, which is only read |
| MS-DOS (FAT12), with directories, on floppy disks of 160K to 1.44 MB, MS-DOS 1's too | IMG and IMA, ST, MSA, DMK, IMD, HFE; Teledisk and [flux](#flux-captures), which are only read |
| MS-DOS (FAT12 and FAT16) on fixed disks, with directories, each DOS partition and logical drive a volume | A fixed disk's sectors (IMG, HDA); CHD, which is only read |
| [Tapes](#tapes) of the TRS-80 Model I, III and 4 | CAS; WAV, which is only read |
| [Tapes](#tapes) of the Color Computer | CAS, WAV |
| [Tapes](#tapes) of the Commodore PET, VIC-20, C64 and C128 | TAP, T64, WAV |
| [Tapes](#tapes) of the BBC Micro and Electron | UEF |
| [Tapes](#tapes) of the Atari 8-bit computers | CAS, WAV |
| [Tapes](#tapes) of the TI-99/4A | WAV |
| [Tapes](#tapes) of the Altair | TAP |
| [Tapes](#tapes) of the Apple-1 | WAV |
| [Tapes](#tapes) of the Model 100 and 102 | WAV |

An OS-9 disk's first sector says its size, sides and tracks, so an image needs no header for them. Its files are those
of OS-9's Random Block File Manager for the 6809, on the 18-sector disks of the Color Computer and the Dragon 64, and in
images that are a hard disk's sectors alone. Names that other programs gave with other characters show them, or `?` for
those that are not characters. Directories more than 32 deep are not followed.

The Model I's TRSDOS 2 and NEWDOS/80 have one form of disk, so theirs list as `TRSDOS 2 or NEWDOS/80`, whatever tracks,
sectors and granules NEWDOS/80's `PDRIVE` gave them. Those with two sides, with sectors numbered from 1, or whose first
track has another density than the rest do not read. A disk of another system whose directory has LDOS's form lists as
`TRS-80 DOS`, without its free space, and is only read.

The Model II's list as `TRSDOS 1.2 (Model II)` and `TRSDOS 2.0 (Model II)`. TRSDOS 2.0 keeps a copy of the directory on
another track, and Retrocore writes both. The disks of TRSDOS-II, which have two sides and a directory of another
form, do not read.

A D81 has 800K, as some Macintosh, Apple II and Atari ST disks do, so one whose directory is damaged is read as sectors
only under its own extension. In a DMK, IMD or HFE of a 1581's disk the two sides are the drive mechanism's, which the
1581 numbers the other way round.

A CP/M disk of the Commodore 64, and one of the C128's on a 1581's disk, shows as two volumes: CP/M's, and then the
drive's own, whose directory has only the program that starts the disk, or a mark of Commodore's, and no room.

An Atari disk of another DOS that keeps to DOS 2's form, or to MyDOS's, reads as one. Those of DOS 3, DOS XE and
SpartaDOS do not read. Lines of text that a disk has among its files list as files with no bytes.

An Adam's programs that start by themselves, such as Coleco's games, mostly have no directory, and list no files. The
blocks of a 320K disk are taken to go through the first side and then the second, as its image does. No disk that a 320K
drive wrote was found to check that with. Nor was a Data Pack of CP/M's, whose size is the one that its disks' BIOS
gives.

A Lisa's files are read by the tags of the blocks, 12 bytes on a floppy and 20 on a ProFile, so an image without them
shows none. Retrocore reads version 17 of the file system, which all of Apple's Office System, Workshop and application
disks of 1984 that were found have; `info` names another. Documents list under the names that the Workshop shows, such
as `{D3}Obj`, and not under those on the Desktop. A file's label, where programs keep a few bytes about it, stays on the
disk but is not copied off it. The Workshop's own listing shows garbage beside a file dated 2000 or later, as its date
is too long there; the file is unharmed. MacWorks and Xenix disks are not in this file system.

The TI-99/4A's disks are those of TI's own controller, with nine sectors of single density on a track, and the later
controllers' of double density, with 16 or 18. Disks of more than 1,600 sectors do not read. The files of a disk with
its own catalog, as many of the PLATO lessons have, do not list, and the [check](#checking-and-repairing) finds their
sectors in use by no file. A hard disk's image has nothing that marks it, so it is one when its first sector, its map
and its root directory agree. The disk of `DSK1` that one can keep in a file is a file here.

An ADL image has the two sides of each track in turn. One with all of a side before the other reads too, as an ADF: the
order is the one in which the disk's directories read, and when that does not tell, as on a disk without
directories, the extension does. Such a disk is changed only as `.adl`, in case the extension is wrong. The Archimedes' own disks, of 800K and more, do not read, nor
does Retrocore's BBC Micro have a drive for ADFS disks yet.

An image is recognized by its contents, and `info` shows every way it reads. The extension only orders those ways, but
for a Lisa's ProFile (see [Sectors](#sectors)) and Acorn images: `.dsd` says that an Acorn one has two sides, and a damaged or odd-sized one reads only as `.ssd` or `.dsd`. An
image of another file system shows its format and no volumes.

Nothing on most CP/M disks says that they are, so an image reads as CP/M only when it reads as nothing else, but for a
Commodore's and an Amstrad CPC's, whose sectors have numbers of their own, and its whole directory could be CP/M's. A file of a user other than 0 has the user's number before its
name, as in `3:NAME.TYP`. The directory of a SoftCard disk with files can read in both sector orders, and then `info`
shows both, the extension's first; only one gives the files' contents. A SoftCard III's disk without the system can have
up to 12 more free blocks than are shown, as the image does not say which it is. Files are whole 128-byte records, so a
text file ends at its first `$1A`. [`--cpm`](Apple2.md#slots-and-cards) changes a CP/M disk's files, and converts text.

CP/M Plus can keep when a file was last written, which is shown. A file that Retrocore writes has no times, as if the
system's stamping was off. A file's password is kept when the file is changed or renamed, and goes when it is deleted; Retrocore does not
ask for it.

A damaged file does not stop the others: it is listed with what is wrong with it, and `get --all` copies the rest. One
that reads in spite of its damage is copied with a warning. Sectors that the image itself marks bad, or that do not
decode from a WOZ, G64 or flux image's tracks, are reported for the whole image, not for the files that use them.

## Copies

A copy holds the file's contents, without what the file system stores among them, such as the address and length that
start a DOS 3.3 binary file. Its name keeps the type and address:

- An Apple II or p-System file is `NAME#TTAAAA`, its ProDOS type and auxiliary type in hex, as CiderPress II names
  files. A Pascal file that is not code, text or data has only its name. [`tools/DosDisk`](Dos.md#building-disks) puts
  text, BASIC and binary files named so back on a disk.
- An Acorn file has an `.inf` file beside it with its addresses and lock.
- A Macintosh file is `NAME.bin`, a MacBinary II file, which has its two forks, its type and creator, the Finder's flags
  and its icon's place, and when it was made and changed. A `TEXT` file with no resource fork is copied as it is, under
  its own name.
- A GS/OS file with a resource fork is `NAME.bin` too, a MacBinary II file with the creator `pdos` and a type that has the
  ProDOS types, as AppleShare gives a Macintosh. So it can go to a Macintosh's volume and back. `--text`
  converts the data fork of one that is text or BASIC.
- A Commodore file ends in its type, such as `.prg`, and keeps its load address as its first two bytes.
- An Adam file ends in its type: `.A` or `.H`, or `.x` and the code in hex for any other, such as `.x02`.
- A TI-99/4A file is `NAME.tfi`, a [TIFILES](https://ninerpedia.org/wiki/TIFILE_format) file, whose first 128 bytes have
  its name, type and lock. A slash in its name, where others have the period of an extension, is a period:
  `READ/ME` is `READ.ME.tfi`.
- A TRS-80 or Color Computer file keeps its extension: `BASIC/CMD` is `BASIC.CMD`.
- An Alto file has only its name. Its bytes are in the Alto's order, a word's high byte first.

The window copies such files back to an image with that type and address. A file with none in its name gets a name in
capitals, except on a system whose names keep their case, and the image's usual type, or a text file's for `.txt` on DOS
and ProDOS; its bytes are copied as they are, but for [text and BASIC](#text-and-basic). Where the image takes no such
name, the nearest one it does take is used, such as `MY.FILE` for `my file` on ProDOS. The window says which names
changed, except for a change of extension that a conversion makes, and which types and locks the image has no place for.

A character that a local file system refuses becomes `%` and its code in hex: `A/B` is `A%2FB`.

### Text and BASIC

```text
> retrocore media put games.dsk hello.bas --text
Copied hello.bas, 21 bytes, to HELLO.

> retrocore media get games.dsk --all listings --text
Copied 1 files to listings.
```

`--text` makes `get`'s copies of text and BASIC programs ones to read here: UTF-8 in a `.txt` file, and a program's
listing in a `.bas` file, whose first line names its dialect, such as `applesoft`. A program that was saved as text
stays as it is, in a `.bas` file if it has that name. A byte that is no character, such as a graphics one, becomes
`\x8F`, with a warning. Other files, and damaged ones, are copied as above, and so is a text file with zeros in it,
which holds records. **Copy as Text To…** in the window's menu does the same.

`put --text` goes the other way, and the window does so for every `.txt` and `.bas` file it copies to one of these
systems:

| System | Text | A `.bas` file |
| --- | --- | --- |
| DOS 3.3 and 3.2 | High-bit ASCII | Applesoft, or Integer BASIC |
| ProDOS | ASCII | Applesoft, Integer BASIC or Business BASIC |
| SOS | ASCII | Business BASIC, Applesoft or Integer BASIC |
| Apple Pascal and the TI-99/4A's p-System | The Editor's pages, in a `.TEXT` file | Text |
| RS-DOS | ASCII | Color BASIC |
| DragonDOS | ASCII, with a carriage return after each line | Dragon BASIC |
| OS-9 | ASCII, with a carriage return after each line | Text, as BASIC09 takes its programs |
| LDOS 5, TRSDOS 1.3 and 2, NEWDOS/80 | ASCII | Level II and Disk BASIC |
| TRSDOS 6, LS-DOS 6, the Model II's TRSDOS | ASCII | Text, which its BASIC loads |
| CP/M | ASCII, `$1A` after its end | MBASIC |
| Commodore | PETSCII, in a `SEQ` file | Commodore BASIC, or BASIC 7.0 |
| Acorn DFS and ADFS | ASCII, with `£` for the grave accent | BBC BASIC |
| Atari DOS, MyDOS | ATASCII | Atari BASIC, in a `.BAS` file |
| Adam EOS | ASCII | Text, as SmartBASIC keeps its programs |
| TI-99/4A | ASCII, a record of a `DIS/VAR 80` or `DIS/VAR 254` file for each line | TI BASIC, or TI Extended BASIC |
| Xerox Alto | ASCII | Text |
| Atari ST | ASCII, with a carriage return and a line feed after each line | Text |
| MSX-DOS | ASCII, with a carriage return and a line feed after each line, and `$1A` after its end | MSX BASIC |
| Lisa | The Workshop Editor's pages, in a `.TEXT` file | Text |
| Macintosh | Its own characters, in a `TEXT` file of TeachText's | Text |
| Model 100 tape, Portable Disk Drive | ASCII, with a carriage return and a line feed after each line, in a `.DO` file | Model 100 BASIC, in a `.BA` file |

- A listing is in the first BASIC in the table, unless its first line or name, as in `sums.integer.bas`, says another. A
  program for DOS, ProDOS, SOS, a Commodore, an Acorn, an Adam or a TI-99/4A loses the `.bas` from its name, and the
  last two's text, and a Macintosh's, the `.txt`.
- A Commodore program is for the 64's address, `$0801`, or the 128's when its dialect is `basic7`. A 64, 128 or VIC-20
  loads it to its own place without the `,1`; a PET does not. Edited in place, a program keeps the address it has.
- Text for a Commodore has the letters of the character set with small letters when it has any, and otherwise those of
  the set the machine starts with, where the same codes are capitals. So a text that is all in small letters comes back
  in capitals.
- A listing with an error, or in a BASIC the system does not have, is copied as text with a warning; the latter as
  `LIST` would show it, without the line that names the dialect. So is one that has lines without numbers and names no
  dialect, for TRSDOS 6, LS-DOS, the Model II's TRSDOS, the Alto, the Atari ST, the Macintosh and for CP/M, where
  CBASIC's source files are such.
- Text of an Atari's in inverse video comes out as plain text, with a warning. Text there with ASCII's line ends, as
  other computers write it, is taken for ASCII. In the editor a character that has no other form here, such as one in
  inverse video, is `\xC1` or the like, and stays as it was. A program with statements that Atari BASIC does not have,
  as Turbo-BASIC XL's can have, is copied as it is. One whose names of variables were changed to protect it is not
  edited.
- A listing for the TI-99/4A that names no BASIC is Extended BASIC's when it has something that only that one does, such
  as `::`, a remark after `!`, a statement after `THEN`, or `DISPLAY AT`. Extended BASIC's program, or one that names no
  BASIC, that a console with a disk drive has no room for is put in Extended BASIC's form for the 32K memory expansion,
  an `INT/VAR 254` file, which reads and is edited too, as one that `SAVE` with `MERGE` made is. A change to a protected
  program takes the protection away. A line of text can have 80 characters, which is what TI's editors take, or 254 when
  the file is made for longer ones. Spaces at the end of a `DIS/FIX` file's lines fill its records, and are left out.
- A Macintosh's text file can have a resource fork, as one with styles does. Text to read here leaves that out, with a
  warning. Between two Macintosh volumes files keep both forks.
- TRSDOS 6, LS-DOS, the Model II's TRSDOS, Pascal, the Alto, the Atari ST and the Macintosh have no BASIC that Retrocore
  checks other listings against.
- A character that the system does not have becomes `?`, with a warning.
- A file that is not UTF-8, or that has zeros or a `$1A` in it, as a CP/M text file's exact copy has, is copied as it is
  by the window, and refused by `put --text`.

Between two images the window copies files as they are stored where both systems keep them alike. It asks once whether
to convert the others: text to the other system's, and a program whose BASIC the other does not have to its listing. A
move leaves the original of one that did not convert whole, such as a program with machine code after its end, which a
listing does not have.

## The library

The commands are over `Retrocore.Media.Volumes`. `MediaRecognizer.Read` gives the ways an image reads, each with its
`IMediaVolume`s, which list and read files and make the copies. One that is an `IEditableVolume` also changes files:
each change gives a new image, and leaves the old one as it was. `RawDisk` is a disk's sectors without its files,
`NewImage` makes images, and `ImageFormatter` formats them. Over that, `Retrocore.Hosting` has `VolumeCopy`, which
copies files and directories to a folder and settles names already taken; `FilePreview`, the forms `view` shows; and
`MediaSearch`. For changes it has `ImageEdit`, an image with its steps to undo and its save; `VolumeEditor`, which makes
several changes one step; and `VolumeImport`, which copies files in. The commands and the window share these. What comes
next is in [the media manager](backlog/MediaManager.md).
