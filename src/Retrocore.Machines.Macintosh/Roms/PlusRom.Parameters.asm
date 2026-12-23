; retrocore: style=strict
;; Records and codes that the Macintosh Plus's ROM shares with programs
;;
;; The File and Device Managers' parameter blocks, as offsets, and the codes the ROM uses, from *Inside Macintosh*,
;; Volumes III (INSIDEMAC3) and IV (INSIDEMAC4). The 64K ROM's source uses this file too.

;; Writes a long, high word first.
;; Parameters:
;;   value = the long
.macro Long value
    .dbyt (value) >> 16, (value) & $FFFF
.endmacro

;; The parameter block of a File or Device Manager call, which A0 points to.
.enum IoParam
    ;; The next request in the queue, or 0, as <Task::NEXT>.
    NEXT = 0
    ;; What kind of queue it is in, a word, as <Task::TYPE>.
    TYPE = 4
    ;; The trap word of the call: a word.
    ;; Also: ioTrap (INSIDEMAC3)
    TRAP = 6
    ;; For the File Manager, the call's routine.
    ;; Also: ioCmdAddr (INSIDEMAC3)
    ROUTINE = 8
    ;; A routine to call when the request is done, or 0.
    ;; Also: ioCompletion (INSIDEMAC3)
    COMPLETION = 12
    ;; The result, a word: above 0 until the request is done.
    ;; Also: ioResult (INSIDEMAC3)
    RESULT = 16
    ;; The name of the file, volume or driver, or 0.
    ;; Also: ioNamePtr (INSIDEMAC4)
    NAME = 18
    ;; The volume, by reference number or drive number.
    ;; Also: ioVRefNum (INSIDEMAC4)
    VOLUME = 22
    ;; The open file or driver.
    ;; Also: ioRefNum (INSIDEMAC4)
    REFERENCE = 24
    ;; A control call's code.
    ;; Also: csCode (INSIDEMAC4)
    CONTROL_CODE = 26
    ;; A file's version, 0: a byte, before a word that is 0 to look for the file by its name.
    ;; Also: ioFVersNum (INSIDEMAC4)
    FILE_VERSION = 26
    ;; What to open the file for: 0 whatever is allowed, 1 to read.
    ;; Also: ioPermssn (INSIDEMAC4)
    PERMISSION = 27
    ;; Which working directory to look at, or 0 to go by <IoParam::VOLUME>: a word.
    ;; Also: ioWDIndex (INSIDEMAC4)
    DIRECTORY_INDEX = 26
    ;; A control call's parameters.
    ;; Also: csParam (INSIDEMAC4)
    CONTROL_PARAMETERS = 28
    ;; For a file's opening its own buffer or 0, and for its end's reading the end.
    ;; Also: ioMisc (INSIDEMAC4)
    MISCELLANEOUS = 28
    ;; Which volume to look at, or 0 to go by <IoParam::VOLUME>.
    ;; Also: ioVolIndex (INSIDEMAC4)
    VOLUME_INDEX = 28
    ;; For a working directory, whose it is.
    ;; Also: ioWDProcID (INSIDEMAC4)
    DIRECTORY_OWNER = 28
    ;; Where to read or write memory.
    ;; Also: ioBuffer (INSIDEMAC4)
    BUFFER = 32
    ;; For a working directory, its volume's reference number: a word.
    ;; Also: ioWDVRefNum (INSIDEMAC4)
    DIRECTORY_VOLUME = 32
    ;; The bytes to read or write.
    ;; Also: ioReqCount (INSIDEMAC4)
    COUNT = 36
    ;; The bytes that have been read or written.
    ;; Also: ioActCount (INSIDEMAC4)
    ACTUAL = 40
    ;; What <IoParam::POSITION> is from.
    ;; Also: ioPosMode (INSIDEMAC4)
    POSITION_MODE = 44
    ;; Where to start.
    ;; Also: ioPosOffset (INSIDEMAC4)
    POSITION = 46
    ;; For a working directory, the directory.
    ;; Also: ioWDDirID (INSIDEMAC4)
    DIRECTORY = 48
    ;; What the Finder keeps with a volume: here the directory of the System and the Finder.
    ;; Also: ioVFndrInfo (INSIDEMAC4)
    SYSTEM_DIRECTORY = 90
    ;; The Finder's second long about a volume: the directory of the program to start with.
    PROGRAM_DIRECTORY = 94
.endenum

;; What a call about a file or a directory has from <IoParam::REFERENCE> on, as offsets: up to
;; <FileParam::PARENT>, what follows <FileParam::ATTRIBUTES> is laid out as the file's record in the catalog, a
;; <FileRecord> from <FileRecord::FLAGS> on.
.enum FileParam
    ;; Which file or directory of a directory to tell about, or 0 to go by the name: a word.
    ;; Also: ioFDirIndex (INSIDEMAC4)
    INDEX = 28
    ;; A byte of bits: <LOCKED_FILE_BIT>, <RESOURCE_FORK_OPEN_BIT>, <DATA_FORK_OPEN_BIT>, <IS_DIRECTORY_BIT> and
    ;; <FILE_OPEN_BIT>.
    ;; Also: ioFlAttrib (INSIDEMAC4)
    ATTRIBUTES = 30
    ;; The Finder's 16 bytes.
    ;; Also: ioFlFndrInfo (INSIDEMAC4)
    FINDER = 32
    ;; The number of the directory to look in, and then the number of the file or the directory.
    ;; Also: ioDirID (INSIDEMAC4), ioFlNum (INSIDEMAC4), ioDrDirID (INSIDEMAC4)
    NUMBER = 48
    ;; A file's first allocation block, a word, before how many bytes its data fork has and how many are set aside, and
    ;; then the same three for its resource fork.
    ;; Also: ioFlStBlk (INSIDEMAC4)
    FORKS = 52
    ;; When it was made.
    ;; Also: ioFlCrDat (INSIDEMAC4), ioDrCrDat (INSIDEMAC4)
    CREATED = 72
    ;; When it was last changed.
    ;; Also: ioFlMdDat (INSIDEMAC4), ioDrMdDat (INSIDEMAC4)
    CHANGED = 76
    ;; When it was last backed up.
    ;; Also: ioFlBkDat (INSIDEMAC4), ioDrBkDat (INSIDEMAC4)
    BACKED_UP = 80
    ;; The Finder's other 16 bytes.
    ;; Also: ioFlXFndrInfo (INSIDEMAC4), ioDrFndrInfo (INSIDEMAC4)
    MORE_FINDER = 84
    ;; The number of the directory that it is in.
    ;; Also: ioFlParID (INSIDEMAC4), ioDrParID (INSIDEMAC4)
    PARENT = 100
    ;; The bytes by which a file grows.
    ;; Also: ioFlClpSiz (INSIDEMAC4)
    CLUMP_BYTES = 104
.endenum

;; What a call about a directory has instead, as offsets.
.enum DirectoryParam
    ;; How many files and directories it has: a word.
    ;; Also: ioDrNmFls (INSIDEMAC4)
    ENTRIES = 52
.endenum

;; Of <FileParam::ATTRIBUTES>, set when the file's resource fork is open.
RESOURCE_FORK_OPEN_BIT = 2

;; Of <FileParam::ATTRIBUTES>, set when the file's data fork is open.
DATA_FORK_OPEN_BIT = 3

;; Of <FileParam::ATTRIBUTES>, set for a directory.
IS_DIRECTORY_BIT = 4

;; Of <FileParam::ATTRIBUTES>, set when the file is open.
FILE_OPEN_BIT = 7

;; What the call that moves a file or a directory has, as offsets.
.enum MoveParam
    ;; The name of the directory to move it to, or 0.
    ;; Also: ioNewName (INSIDEMAC4)
    NEW_NAME = 28
    ;; The number of the directory to move it to, or in which to look for <MoveParam::NEW_NAME>.
    ;; Also: ioNewDirID (INSIDEMAC4)
    NEW_DIRECTORY = 36
.endenum

;; What the call about an open file has, as offsets.
.enum OpenFileParam
    ;; Which open file to tell about, or 0 to go by <IoParam::REFERENCE>: a word here, though INSIDEMAC4 has a long.
    ;; Also: ioFCBIndx (INSIDEMAC4)
    INDEX = 28
    ;; An <OpenFileEntry> from its start to <OpenFileEntry::POSITION>.
    ;; Also: ioFCBFlNm (INSIDEMAC4)
    ENTRY = 32
    ;; The volume's reference number: a word.
    ;; Also: ioFCBVRefNum (INSIDEMAC4)
    VOLUME = 52
    ;; The bytes by which the file grows.
    ;; Also: ioFCBClpSiz (INSIDEMAC4)
    CLUMP_BYTES = 54
    ;; The number of the file's directory.
    ;; Also: ioFCBParID (INSIDEMAC4)
    DIRECTORY = 58
.endenum

;; What the calls about a volume's information have in their parameter blocks after <IoParam::VOLUME_INDEX>, as offsets.
;; All but the ones with a line of their own are as <MountedVolume>'s, in the same order up to
;; <VolumeParam::FREE_BLOCKS>.
.enum VolumeParam
    ;; As <MountedVolume::CREATED>.
    ;; Also: ioVCrDate (INSIDEMAC4)
    CREATED = 30
    ;; As <MountedVolume::CHANGED>.
    ;; Also: ioVLsMod (INSIDEMAC4)
    CHANGED = 34
    ;; As <MountedVolume::ATTRIBUTES>, with <FILES_OPEN_BIT>, and from the 128 KB ROM with bit 5 set for the
    ;; default volume.
    ;; Also: ioVAtrb (INSIDEMAC4)
    ATTRIBUTES = 38
    ;; As <MountedVolume::ROOT_FILES>, or the entries of the working directory that the call named.
    ;; Also: ioVNmFls (INSIDEMAC4)
    ROOT_FILES = 40
    ;; The allocation blocks, without those of the extents' and the catalog's file.
    ;; Also: ioVNmAlBlks (INSIDEMAC4)
    BLOCKS = 46
    ;; As <MountedVolume::CLUMP_BYTES>.
    ;; Also: ioVClpSiz (INSIDEMAC4)
    CLUMP_BYTES = 52
    ;; As <MountedVolume::FREE_BLOCKS>.
    ;; Also: ioVFrBlk (INSIDEMAC4)
    FREE_BLOCKS = 62
    ;; As <MountedVolume::KIND>. This and what follows are for the calls of the hierarchical file system.
    ;; Also: ioVSigWord (INSIDEMAC4)
    KIND = 64
    ;; As <MountedVolume::DRIVE>.
    ;; Also: ioVDrvInfo (INSIDEMAC4)
    DRIVE = 66
    ;; As <MountedVolume::DRIVER>.
    ;; Also: ioVDRefNum (INSIDEMAC4)
    DRIVER = 68
    ;; As <MountedVolume::FILE_SYSTEM>.
    ;; Also: ioVFSID (INSIDEMAC4)
    FILE_SYSTEM = 70
    ;; As <MountedVolume::BACKED_UP>.
    ;; Also: ioVBkUp (INSIDEMAC4)
    BACKED_UP = 72
    ;; As <MountedVolume::SEQUENCE>.
    ;; Also: ioVSeqNum (INSIDEMAC4)
    SEQUENCE = 76
    ;; As <MountedVolume::WRITES>.
    ;; Also: ioVWrCnt (INSIDEMAC4)
    WRITES = 78
    ;; As <MountedVolume::FILES>.
    ;; Also: ioVFilCnt (INSIDEMAC4)
    FILES = 82
    ;; As <MountedVolume::DIRECTORIES>.
    ;; Also: ioVDirCnt (INSIDEMAC4)
    DIRECTORIES = 86
.endenum

;; The bytes to give a parameter block for a file or a driver.
IO_PARAM_BYTES = 50

;; The bytes of the parameter block that <MakeParameterBlock> makes. Some of the hierarchical calls need longer ones.
PARAMETER_BLOCK_BYTES = 64

;; What <IoParam::TYPE> has for a driver's request.
;; Also: ioQType (INSIDEMAC3)
DRIVER_REQUEST = 2

;; Of a trap word, set for a call that returns at once and is done later.
;; Also: asyncTrpBit (INSIDEMAC4)
ASYNCHRONOUS_BIT = 10

;; Of <IoParam::POSITION_MODE>, from the start of the file or the disk.
;; Also: fsFromStart (INSIDEMAC4)
FROM_START = 1

;; The reference number of the disk driver, unit 4.
DISK_DRIVER = -5

;; The control code that has a driver stop at once.
;; Also: killCode (INSIDEMAC3)
CONTROL_KILL = 1

;; The disk driver's control code that ejects a disk.
CONTROL_EJECT = 7

;; The disk driver's control code for its track cache.
CONTROL_TRACK_CACHE = 9

;; The drive queue's entries, as offsets.
.enum Drive
    ;; What <Drive::BLOCKS> is: a word, 0 if it is only a word. It is where other queues' entries have <Task::TYPE>.
    KIND = 4
    ;; The drive's number.
    ;; Also: dQDrive (INSIDEMAC4)
    NUMBER = 6
    ;; The reference number of the drive's driver.
    ;; Also: dQRefNum (INSIDEMAC4)
    DRIVER = 8
    ;; Whose the disk's file system is: a word, 0 for the ROM's File Manager.
    ;; Also: dQFSID (INSIDEMAC4)
    FILE_SYSTEM = 10
    ;; How many blocks the drive has: a word, or, for a <Drive::KIND> other than 0, its low word and then its high one.
    ;; A disk drive has nonzero in the first byte for a disk with two sides instead.
    ;; Also: dQDrvSz (INSIDEMAC4)
    BLOCKS = 12
.endenum

;; A mounted volume, as offsets into its volume control block. One of the old, flat file system ends before
;; <MountedVolume::BACKED_UP>.
.enum MountedVolume
    ;; A word: bit 15 is set when the information has changed since it was written to the disk.
    ;; Also: vcbFlags (INSIDEMAC4)
    FLAGS = 6
    ;; What the disk starts its information with, a word: <HIERARCHICAL_VOLUME> or <FLAT_VOLUME>. What is on the disk
    ;; begins here, as <VolumeInformation>.
    ;; Also: vcbSigWord (INSIDEMAC4)
    KIND = 8
    ;; When the disk was given its file system.
    ;; Also: vcbCrDate (INSIDEMAC4)
    CREATED = 10
    ;; When something on the disk last changed.
    ;; Also: vcbLsMod (INSIDEMAC4)
    CHANGED = 14
    ;; A word of bits: <LOCKED_BY_SOFTWARE_BIT>, <LEFT_WELL_BIT>, <LOCKED_DISK_BIT> and those for
    ;; what <MountVolume> put right.
    ;; Also: vcbAtrb (INSIDEMAC4)
    ATTRIBUTES = 18
    ;; The files in the root directory: a word.
    ;; Also: vcbNmFls (INSIDEMAC4)
    ROOT_FILES = 20
    ;; The first block of the volume bit map, or of a flat volume's directory: a word.
    ;; Also: vcbVBMSt (INSIDEMAC4)
    MAP_START = 22
    ;; Where to look for free space, or the blocks of a flat volume's directory: a word.
    ;; Also: vcbAllocPtr (INSIDEMAC4)
    SEARCH_START = 24
    ;; The allocation blocks: a word.
    ;; Also: vcbNmAlBlks (INSIDEMAC4)
    BLOCKS = 26
    ;; The bytes in an allocation block.
    ;; Also: vcbAlBlkSiz (INSIDEMAC4)
    BLOCK_BYTES = 28
    ;; The bytes by which a file grows.
    ;; Also: vcbClpSiz (INSIDEMAC4)
    CLUMP_BYTES = 32
    ;; The disk's block at which the allocation blocks start: a word.
    ;; Also: vcbAlBlSt (INSIDEMAC4)
    FIRST_BLOCK = 36
    ;; The number for the next new file or directory.
    ;; Also: vcbNxtCNID (INSIDEMAC4)
    NEXT_NUMBER = 38
    ;; The allocation blocks that no file has: a word.
    ;; Also: vcbFreeBks (INSIDEMAC4)
    FREE_BLOCKS = 42
    ;; The name: a length and up to 27 characters.
    ;; Also: vcbVN (INSIDEMAC4)
    NAME = 44
    ;; The drive's number, or 0 when the disk isn't in one: a word.
    ;; Also: vcbDrvNum (INSIDEMAC4)
    DRIVE = 72
    ;; The number of the drive's driver: a word. When <MountedVolume::DRIVE> is 0, it is the number of the drive that
    ;; the disk was ejected from, or, below 0, its negative for a volume that was only put offline.
    ;; Also: vcbDRefNum (INSIDEMAC4)
    DRIVER = 74
    ;; Whose the volume is: a word, 0 for the ROM's File Manager.
    ;; Also: vcbFSID (INSIDEMAC4)
    FILE_SYSTEM = 76
    ;; The volume's reference number, below 0: a word.
    ;; Also: vcbVRefNum (INSIDEMAC4)
    NUMBER = 78
    ;; A flat volume's allocation block map, or the cache for a volume's bit map.
    ;; Also: vcbMAdr (INSIDEMAC4)
    BLOCK_MAP = 80
    ;; The cache for the volume's blocks.
    ;; Also: vcbBufAdr (INSIDEMAC4)
    CACHE = 84
    ;; The bytes of a flat volume's allocation block map: a word.
    ;; Also: vcbMLen (INSIDEMAC4)
    BLOCK_MAP_BYTES = 88
    ;; The place of the file that <GetFileInformation> told about last, a word, or in the Macintosh Plus 0 when it
    ;; went by a name on a hierarchical volume. On a flat volume it is that of the first file in the same block of the
    ;; directory, and a name leaves it as it is, in the Macintosh SE on any volume. <GetCatInfo> sets it too, in the
    ;; Macintosh SE to -1 when it goes by an index on a hierarchical volume.
    ;; Also: vcbDirIndex (INSIDEMAC4)
    LISTED_INDEX = 90
    ;; For a flat volume, the block of the directory that has that file: a word.
    ;; Also: vcbDirBlk (INSIDEMAC4)
    LISTED_BLOCK = 92
    ;; When the disk was last backed up.
    ;; Also: vcbVolBkUp (INSIDEMAC4)
    BACKED_UP = 94
    ;; The volume's number in a set: a word.
    ;; Also: vcbVSeqNum (INSIDEMAC4)
    SEQUENCE = 98
    ;; How often the disk was written.
    ;; Also: vcbWrCnt (INSIDEMAC4)
    WRITES = 100
    ;; The bytes by which the extents' file grows.
    ;; Also: vcbXTClpSiz (INSIDEMAC4)
    EXTENTS_CLUMP = 104
    ;; The bytes by which the catalog's file grows.
    ;; Also: vcbCTClpSiz (INSIDEMAC4)
    CATALOG_CLUMP = 108
    ;; The directories in the root directory: a word.
    ;; Also: vcbNmRtDirs (INSIDEMAC4)
    ROOT_DIRECTORIES = 112
    ;; The files on the disk.
    ;; Also: vcbFilCnt (INSIDEMAC4)
    FILES = 114
    ;; The directories on the disk.
    ;; Also: vcbDirCnt (INSIDEMAC4)
    DIRECTORIES = 118
    ;; The Finder's 32 bytes. The first long is the number of the directory with the System and the Finder.
    ;; Also: vcbFndrInfo (INSIDEMAC4)
    FINDER = 122
    ;; The allocation blocks of the extents' file: a word.
    ;; Also: vcbXTAlBks (INSIDEMAC4)
    EXTENTS_BLOCKS = 160
    ;; The allocation blocks of the catalog's file: a word.
    ;; Also: vcbCTAlBks (INSIDEMAC4)
    CATALOG_BLOCKS = 162
    ;; The open file with the extents that don't fit in the catalog: a word, <OpenFileEntry>'s place in the table.
    ;; Also: vcbXTRef (INSIDEMAC4)
    EXTENTS_FILE = 164
    ;; The open file with the catalog: a word, as <MountedVolume::EXTENTS_FILE>.
    ;; Also: vcbCTRef (INSIDEMAC4)
    CATALOG_FILE = 166
    ;; The cache for the two files.
    ;; Also: vcbCtlBuf (INSIDEMAC4)
    CATALOG_CACHE = 168
    ;; The directory that <GetCatalogEntry> looked in last, or 0.
    ;; Also: vcbDirIDM (INSIDEMAC4)
    LISTED_DIRECTORY = 172
    ;; Which of that directory's records it got last, a word.
    ;; Also: vcbOffsM (INSIDEMAC4)
    LISTED_RECORD = 176
.endenum

;; The bytes of a volume control block.
VOLUME_BYTES = 178

;; The bytes of a flat volume's control block.
FLAT_VOLUME_BYTES = 94

;; Of a volume, <MountedVolume::KIND> for one with the hierarchical file system.
HIERARCHICAL_VOLUME = $4244

;; Of a volume, <MountedVolume::KIND> for one with the flat file system of the first Macintoshes.
FLAT_VOLUME = $D2D7

;; The block of a disk with the volume's information.
INFORMATION_BLOCK = 2

;; The bytes of a disk's block.
DISK_BLOCK_BYTES = 512

;; Of <MountedVolume::ATTRIBUTES>, set when a program has locked the volume.
LOCKED_BY_SOFTWARE_BIT = 15

;; Of <MountedVolume::ATTRIBUTES>, set on the disk when the volume was unmounted, ejected or put offline since it
;; was last used.
LEFT_WELL_BIT = 8

;; Of <MountedVolume::ATTRIBUTES>, set for a disk that is protected from writing.
LOCKED_DISK_BIT = 7

;; Of <VolumeParam::ATTRIBUTES>, set when files of the volume are open. <MountedVolume::ATTRIBUTES> has it only from a
;; call that tells about the volume without directories: <OldGetVolumeInformation>, and the 64 KB ROM's own.
FILES_OPEN_BIT = 6

;; A volume's information on its disk, in block <INFORMATION_BLOCK>, as offsets. The first 64 bytes have what is in
;; <MountedVolume> from <MountedVolume::KIND> on.
.enum VolumeInformation
    ;; As <MountedVolume::KIND>.
    ;; Also: drSigWord (INSIDEMAC4)
    KIND = 0
    ;; As <MountedVolume::CHANGED>.
    ;; Also: drLsMod (INSIDEMAC4)
    CHANGED = 6
    ;; As <MountedVolume::BLOCK_BYTES>.
    ;; Also: drAlBlkSiz (INSIDEMAC4)
    BLOCK_BYTES = 20
    ;; As <MountedVolume::BACKED_UP>, with what follows it there up to <MountedVolume::EXTENTS_BLOCKS>.
    ;; Also: drVolBkUp (INSIDEMAC4)
    BACKED_UP = 64
    ;; The bytes of the extents' file.
    ;; Also: drXTFlSize (INSIDEMAC4)
    EXTENTS_BYTES = 130
    ;; Where the extents' file is: three extents.
    ;; Also: drXTExtRec (INSIDEMAC4)
    EXTENTS_EXTENTS = 134
    ;; The bytes of the catalog's file.
    ;; Also: drCTFlSize (INSIDEMAC4)
    CATALOG_BYTES = 146
    ;; Where the catalog's file is: three extents.
    ;; Also: drCTExtRec (INSIDEMAC4)
    CATALOG_EXTENTS = 150
.endenum

;; The bytes of <VolumeInformation>.
INFORMATION_BYTES = 162

;; The bytes of the part of <VolumeInformation> that a flat volume has too, or the space for it.
FLAT_INFORMATION_BYTES = 64

;; The bytes of three extents, each the first allocation block and how many: two words.
EXTENTS_BYTES = 12

;; An open file, as offsets into its file control block. The File Manager takes a file by where its block is in the
;; table at <FCBSPtr>, which starts with a word that has the table's size.
.enum OpenFileEntry
    ;; The file's number, or 0 when the entry is free.
    ;; Also: fcbFlNum (INSIDEMAC4)
    FILE = 0
    ;; A byte of bits: <WRITABLE_BIT>, <RESOURCE_FORK_BIT>, <SHARED_BIT>, <FILE_LOCKED_BIT>, <OWN_CLUMP_BIT> and
    ;; <FILE_CHANGED_BIT>. The byte after it is a flat volume's file's version.
    ;; Also: fcbMdRByt (INSIDEMAC4)
    FLAGS = 4
    ;; A flat volume's file's first allocation block: a word.
    ;; Also: fcbSBlk (INSIDEMAC4)
    FIRST_BLOCK = 6
    ;; How many bytes the file has.
    ;; Also: fcbEOF (INSIDEMAC4)
    END = 8
    ;; How many bytes are set aside for the file.
    ;; Also: fcbPLen (INSIDEMAC4)
    SPACE = 12
    ;; Where the next read or write starts.
    ;; Also: fcbCrPs (INSIDEMAC4)
    POSITION = 16
    ;; The file's volume, a <MountedVolume>.
    ;; Also: fcbVPtr (INSIDEMAC4)
    VOLUME = 20
    ;; The block in the file's own buffer, which the program gave, after the first 10 bytes there, or 0: see
    ;; <GetFileBuffer>.
    ;; Also: fcbBfAdr (INSIDEMAC4)
    BUFFER = 24
    ;; The block of a flat volume's directory that has the file: a word.
    ;; Also: fcbFlPos (INSIDEMAC4)
    DIRECTORY_BLOCK = 28
    ;; The bytes by which the file grows.
    ;; Also: fcbClmpSize (INSIDEMAC4)
    CLUMP_BYTES = 30
    ;; For the extents' and the catalog's file, what the tree's routines keep.
    ;; Also: fcbBTCBPtr (INSIDEMAC4)
    TREE = 34
    ;; The file's first three extents.
    ;; Also: fcbExtRec (INSIDEMAC4)
    EXTENTS = 38
    ;; The file's type, for the Finder.
    ;; Also: fcbFType (INSIDEMAC4)
    FINDER_TYPE = 50
    ;; Where in the catalog the file was found.
    ;; Also: fcbCatPos (INSIDEMAC4)
    HINT = 54
    ;; The number of the file's directory.
    ;; Also: fcbDirID (INSIDEMAC4)
    DIRECTORY = 58
    ;; The file's name.
    ;; Also: fcbCName (INSIDEMAC4)
    NAME = 62
.endenum

;; Of <OpenFileEntry::FLAGS>, set when the file can be written.
WRITABLE_BIT = 0

;; Of <OpenFileEntry::FLAGS>, set for a file's resource fork.
RESOURCE_FORK_BIT = 1

;; Of <OpenFileEntry::FLAGS>, set when others may write the file too.
SHARED_BIT = 4

;; Of <OpenFileEntry::FLAGS>, set when the file is locked.
FILE_LOCKED_BIT = 5

;; Of <OpenFileEntry::FLAGS>, set when <OpenFileEntry::CLUMP_BYTES> is the file's own and not the volume's.
OWN_CLUMP_BIT = 6

;; Of <OpenFileEntry::FLAGS>, set when the file has changed since it was last written out.
FILE_CHANGED_BIT = 7

;; The first number that a file of a program's can have. Those below are the file system's own.
FIRST_FILE_NUMBER = 16

;; The number of the file with the extents that don't fit in the catalog.
EXTENTS_FILE_NUMBER = 3

;; The number of the catalog's file.
CATALOG_FILE_NUMBER = 4

;; A working directory, as offsets into its entry in <WorkingDirectories>. Its reference number is where the entry is,
;; plus <WORKING_DIRECTORY_BASE>.
.enum WorkingDirectory
    ;; The volume, a <MountedVolume>, or 0 when the entry is free.
    VOLUME = 0
    ;; The directory's number.
    DIRECTORY = 4
    ;; Where in the catalog the directory was found, or 0.
    HINT = 8
    ;; Whose it is, as the program that made it said.
    OWNER = 12
.endenum

;; What is added to the place of a working directory's entry for its reference number.
WORKING_DIRECTORY_BASE = $8001

;; The place of the first working directory's entry, which is the default directory, after the table's size.
DEFAULT_DIRECTORY = 2

;; The highest reference number of a working directory, as a word. The volumes' are above, up to -1.
LAST_WORKING_DIRECTORY = $F000

;; What the start of every record in the catalog is, as offsets. The rest is a <DirectoryRecord>, a <FileRecord> or a
;; <ThreadRecord>.
.enum CatalogRecord
    ;; What it is, a byte: <DIRECTORY_RECORD>, <FILE_RECORD> or <THREAD_RECORD>.
    ;; Also: cdrType (INSIDEMAC4)
    KIND = 0
.endenum

;; What the catalog has about a directory, as offsets.
.enum DirectoryRecord
    ;; A word of flags.
    ;; Also: dirFlags (INSIDEMAC4)
    FLAGS = 2
    ;; How many files and directories it has: a word.
    ;; Also: dirVal (INSIDEMAC4)
    ENTRIES = 4
    ;; Its number.
    ;; Also: dirDirID (INSIDEMAC4)
    DIRECTORY = 6
    ;; When it was made.
    ;; Also: dirCrDat (INSIDEMAC4)
    CREATED = 10
    ;; When it was last changed.
    ;; Also: dirMdDat (INSIDEMAC4)
    CHANGED = 14
    ;; The Finder's 16 bytes. 16 more follow.
    ;; Also: dirUsrInfo (INSIDEMAC4)
    FINDER = 22
    ;; The Finder's other 16 bytes.
    ;; Also: dirFndrInfo (INSIDEMAC4)
    MORE_FINDER = 38
.endenum

;; What the catalog has about a file, as offsets.
.enum FileRecord
    ;; A byte: bit 7 is set for a file, and <LOCKED_FILE_BIT>.
    ;; Also: filFlags (INSIDEMAC4)
    FLAGS = 2
    ;; Its version: a byte.
    ;; Also: filTyp (INSIDEMAC4)
    VERSION = 3
    ;; The Finder's 16 bytes. The first long is the file's type.
    ;; Also: filUsrWds (INSIDEMAC4)
    FINDER = 4
    ;; Its number.
    ;; Also: filFlNum (INSIDEMAC4)
    FILE = 20
    ;; The data fork's first allocation block on a flat volume, a word, which is 0 here.
    ;; Also: filStBlk (INSIDEMAC4)
    FIRST_BLOCK = 24
    ;; How many bytes its data fork has.
    ;; Also: filLgLen (INSIDEMAC4)
    END = 26
    ;; How many bytes its resource fork has.
    ;; Also: filRLgLen (INSIDEMAC4)
    RESOURCE_END = 36
    ;; When it was made.
    ;; Also: filCrDat (INSIDEMAC4)
    CREATED = 44
    ;; When it was last changed.
    ;; Also: filMdDat (INSIDEMAC4)
    CHANGED = 48
    ;; When it was last backed up.
    ;; Also: filBkDat (INSIDEMAC4)
    BACKED_UP = 52
    ;; The Finder's other 16 bytes.
    ;; Also: filFndrInfo (INSIDEMAC4)
    MORE_FINDER = 56
    ;; The allocation blocks by which the file grows, a word, or 0 for the volume's <MountedVolume::CLUMP_BYTES>.
    ;; Also: filClpSize (INSIDEMAC4)
    CLUMP_BLOCKS = 72
    ;; Its data fork's first three extents.
    ;; Also: filExtRec (INSIDEMAC4)
    EXTENTS = 74
    ;; Its resource fork's first three extents.
    ;; Also: filRExtRec (INSIDEMAC4)
    RESOURCE_EXTENTS = 86
.endenum

;; What the catalog has under a directory's number and an empty name, so that the directory's own record can be found.
.enum ThreadRecord
    ;; The number of the directory that the directory is in.
    ;; Also: thdParID (INSIDEMAC4)
    DIRECTORY = 10
    ;; The directory's name.
    ;; Also: thdCName (INSIDEMAC4)
    NAME = 14
.endenum

;; Of <FileRecord::FLAGS> and <FlatEntry::FLAGS>, set when the file is locked.
LOCKED_FILE_BIT = 0

;; Of <CatalogRecord::KIND>, a directory.
DIRECTORY_RECORD = 1

;; Of <CatalogRecord::KIND>, a file.
FILE_RECORD = 2

;; Of <CatalogRecord::KIND>, a <ThreadRecord>.
THREAD_RECORD = 3

;; Of a record's key in the catalog, where the number of the directory is that it is in.
;; Also: ckrParID (INSIDEMAC4)
KEY_DIRECTORY = 2

;; Of a record's key in the catalog, where the name is.
;; Also: ckrCName (INSIDEMAC4)
KEY_NAME = 6

;; The result of the trees' routines when there isn't such a record, or no next one: above 0, so the File Manager's own.
ERROR_NO_RECORD = 32

;; The result of the trees' routines when there is a record with the key already.
ERROR_SAME_RECORD = 33

;; The result of a disk call when the drive isn't there.
;; Also: noDriveErr (INSIDEMAC3)
ERROR_NO_DRIVE = -64

;; The result of a disk call when the drive has no disk.
;; Also: offLinErr (INSIDEMAC3)
ERROR_NO_DISK = -65

;; The result of a disk call when the disk gives no bytes at all, as one that isn't formatted.
;; Also: noNybErr (INSIDEMAC3)
ERROR_BLANK_DISK = -66

;; The result of a disk call when no sector's address is found.
;; Also: noAdrMkErr (INSIDEMAC3)
ERROR_NO_ADDRESS = -67

;; The result of a disk call when the disk's bytes aren't those that they are compared with.
;; Also: dataVerErr (INSIDEMAC3)
ERROR_COMPARE = -68

;; The result of a disk call when the checksum of a sector's address is wrong.
;; Also: badCksmErr (INSIDEMAC3)
ERROR_ADDRESS_SUM = -69

;; The result of a disk call when a sector's address doesn't end as it should.
;; Also: badBtSlpErr (INSIDEMAC3)
ERROR_ADDRESS_END = -70

;; The result of a disk call when a sector's data isn't found after its address.
;; Also: noDtaMkErr (INSIDEMAC3)
ERROR_NO_DATA = -71

;; The result of a disk call when the checksum of a sector's data is wrong.
;; Also: badDCksum (INSIDEMAC3)
ERROR_DATA_SUM = -72

;; The result of a disk call when a sector's data doesn't end as it should.
;; Also: badDBtSlp (INSIDEMAC3)
ERROR_DATA_END = -73

;; The result of a disk call when the IWM ran out of bytes while it wrote.
;; Also: wrUnderrun (INSIDEMAC3)
ERROR_LATE_WRITE = -74

;; The result of a disk call when the drive's heads don't step.
;; Also: cantStepErr (INSIDEMAC3)
ERROR_STEP = -75

;; The result of a disk call when the drive's heads don't get to track 0.
;; Also: tk0BadErr (INSIDEMAC3)
ERROR_NO_TRACK_0 = -76

;; The result of a disk call when the IWM doesn't take its mode, though <FindTrack0> never gets to return it.
;; Also: initIWMErr (INSIDEMAC3)
ERROR_IWM = -77

;; The result of a disk call when a disk has two sides, but its drive one head.
;; Also: twoSideErr (INSIDEMAC3)
ERROR_ONE_HEAD = -78

;; The result of a disk call when the drive's speed can't be set right.
;; Also: spdAdjErr (INSIDEMAC3)
ERROR_SPEED = -79

;; The result of a disk call when the heads are over another track than they should.
;; Also: seekErr (INSIDEMAC3)
ERROR_WRONG_TRACK = -80

;; The result of a disk call when the sector isn't found on its track.
;; Also: sectNFErr (INSIDEMAC3)
ERROR_NO_SECTOR = -81

;; The result of a disk call when sector 0 doesn't come first after a track is formatted.
ERROR_FORMAT_START = -82

;; The result of a disk call when a track's sectors don't fit on it with gaps that are long enough.
ERROR_FORMAT_GAPS = -83

;; The result of a disk call when a formatted track can't be read.
;; Also: firstDskErr (INSIDEMAC3)
ERROR_VERIFY = -84

;; The result of an AppleTalk call for a socket number that is in use, or can't be one, or isn't in use.
;; Also: ddpSktErr (INSIDEMAC3)
ERROR_SOCKET = -91

;; The result of an AppleTalk call whose data is too long.
;; Also: ddpLenErr (INSIDEMAC3)
ERROR_LONG_DATAGRAM = -92

;; The result of an AppleTalk call for another network, when there is no bridge.
;; Also: noBridgeErr (INSIDEMAC3)
ERROR_NO_BRIDGE = -93

;; The result of an AppleTalk call for a protocol type that is taken, can't be one, or isn't there.
;; Also: lapProtErr (INSIDEMAC3)
ERROR_PROTOCOL = -94

;; The result of an AppleTalk call when the line is always in use, or the other node doesn't answer.
;; Also: excessCollsns (INSIDEMAC3)
ERROR_LINE_BUSY = -95

;; The result of a check of an AppleTalk name when no one answers.
;; Also: nbpNoConfirm (INSIDEMAC3)
ERROR_NAME_NOT_CONFIRMED = -1025

;; The result of a check of an AppleTalk name when it is at another socket now.
;; Also: nbpConfDiff (INSIDEMAC3)
ERROR_NAME_MOVED = -1026

;; The result when an AppleTalk name exists already.
;; Also: nbpDuplicate (INSIDEMAC3)
ERROR_NAME_TAKEN = -1027

;; The result when an AppleTalk name isn't in the table.
;; Also: nbpNotFound (INSIDEMAC3)
ERROR_NAME_NOT_FOUND = -1028

;; The result when the socket for AppleTalk's names can't be opened.
;; Also: nbpNISErr (INSIDEMAC3)
ERROR_NAME_SOCKET = -1029

;; The result of an ATP request that got no answer in all of its tries.
;; Also: reqFailed (INSIDEMAC3)
ERROR_REQUEST_FAILED = -1096

;; The result of an ATP request when there are too many already.
;; Also: tooManyReqs (INSIDEMAC3)
ERROR_MANY_REQUESTS = -1097

;; The result of an ATP call when there are too many sockets for answers already.
;; Also: tooManySkts (INSIDEMAC3)
ERROR_MANY_SOCKETS = -1098

;; The result of an ATP call for a socket that isn't open for answers.
;; Also: badATPSkt (INSIDEMAC3)
ERROR_ANSWER_SOCKET = -1099

;; The result of an ATP call with a number of answers, or of one of them, that can't be.
;; Also: badBuffNum (INSIDEMAC3)
ERROR_SEQUENCE_NUMBER = -1100

;; The result of an ATP answer whose receiver doesn't say that it has it.
;; Also: noRelErr (INSIDEMAC3)
ERROR_NO_RELEASE = -1101

;; The result of an ATP call for a transaction that there isn't.
;; Also: cbNotFound (INSIDEMAC3)
ERROR_NO_TRANSACTION = -1102

;; The result of an ATP call that adds an answer before the first ones are sent.
;; Also: noSendResp (INSIDEMAC3)
ERROR_NO_ANSWER_YET = -1103

;; The result of an ATP call when all buffers for packets are in use.
;; Also: noDataArea (INSIDEMAC3)
ERROR_ATP_BUSY = -1104

;; The result of an ATP request that was ended.
;; Also: reqAborted (INSIDEMAC3)
ERROR_REQUEST_ENDED = -1105

;; The system startup information, a startup disk's first two blocks, as offsets.
.enum Startup
    ;; The mark of a startup disk, <STARTUP_MARK>.
    MARK = 0
    ;; A branch to the disk's own code, run when <Startup::VERSION>'s high byte is <STARTUP_HAS_CODE>.
    CODE = 2
    ;; The version: a word.
    VERSION = 6
    ;; Whether to set the second screen or sound buffer aside: a word.
    SECOND_BUFFERS = 8
    ;; The System file's name. This name and the next six have 16 bytes each, a length and up to 15 characters.
    SYSTEM_NAME = 10
    ;; The Finder's name.
    FINDER_NAME = 26
    ;; The debugger's name.
    DEBUGGER_NAME = 42
    ;; A second debugger file's name.
    SECOND_DEBUGGER_NAME = 58
    ;; The name of the startup screen's file.
    SCREEN_NAME = 74
    ;; The name of the first program to run.
    PROGRAM_NAME = 90
    ;; The name of the scrap's file.
    SCRAP_NAME = 106
    ;; How many files can be open: a word.
    OPEN_FILES = 122
    ;; How many events can wait: a word.
    EVENTS = 124
    ;; The system heap's bytes with 128K of memory.
    SMALL_HEAP = 126
    ;; The system heap's bytes with more memory.
    LARGE_HEAP = 134
    ;; For a disk made for the Macintosh SE or later, how many bytes the system heap grows by, to which a
    ;; part of memory is added.
    HEAP_BASE = 140
    ;; How much of the memory is added, a fraction in 1/2^30ths.
    HEAP_PART = 144
.endenum

;; What <Startup::MARK> holds, the letters LK.
STARTUP_MARK = $4C4B

;; What <Startup::VERSION>'s high byte is when the disk has its own startup code.
STARTUP_HAS_CODE = $44

;; The length of each name in the system startup information, with its length byte.
STARTUP_NAME_BYTES = 16

;; The bytes of the system startup information, two blocks.
STARTUP_BYTES = 2 * 512

;; System errors, which <SysError> shows.
.enum SystemError
    ;; A bus error: nothing answered at an address.
    ;; Also: dsBusError (INSIDEMAC3)
    BUS_ERROR = 1
    ;; A word or a long at an odd address.
    ;; Also: dsAddressErr (INSIDEMAC3)
    ADDRESS_ERROR = 2
    ;; A trap word that the dispatcher didn't get.
    ;; Also: dsLineAErr (INSIDEMAC3)
    LINE_A = 9
    ;; A trap word whose routine this ROM doesn't have.
    ;; Also: dsCoreErr (INSIDEMAC3)
    NO_ROUTINE = 12
    ;; An interrupt that the ROM doesn't expect, such as the programmer's switch's.
    ;; Also: dsIrqErr (INSIDEMAC3)
    UNEXPECTED_INTERRUPT = 13
    ;; A driver has no request, or its queue has something else.
    ;; Also: dsIOCoreErr (INSIDEMAC3)
    IO_SYSTEM = 14
    ;; The File Manager's queue has something else than a call.
    ;; Also: dsFSErr (INSIDEMAC3)
    FILE_SYSTEM = 27
    ;; The stack has grown into the application's heap.
    ;; Also: dsStkNHeap (INSIDEMAC3)
    STACK_IN_HEAP = 28
    ;; Not an error: "Please insert the disk", for <AskForDisk>.
    ;; Also: dsReinsert (INSIDEMAC3)
    INSERT_DISK = 30
    ;; Not an error: the greeting, "Welcome to Macintosh".
    GREETING = 40
    ;; The program to start with, or the Finder, isn't there.
    NO_FINDER = 41
    ;; Not an error: a line of the greeting that says that a debugger was loaded.
    DEBUGGER_LOADED = -10
    ;; Not an error: a line of the greeting that says that the second debugger file was loaded.
    SECOND_DEBUGGER_LOADED = -11
.endenum
