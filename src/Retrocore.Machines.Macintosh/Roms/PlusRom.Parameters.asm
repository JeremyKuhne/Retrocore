; retrocore: style=strict
;; Records and codes that the Macintosh Plus's ROM shares with programs
;;
;; The File and Device Managers' parameter blocks, as offsets, and the codes the ROM uses, from *Inside Macintosh*,
;; Volumes III (INSIDEMAC3) and IV (INSIDEMAC4).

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
    ;; The drive's number.
    ;; Also: dQDrive (INSIDEMAC4)
    NUMBER = 6
    ;; The reference number of the drive's driver.
    ;; Also: dQRefNum (INSIDEMAC4)
    DRIVER = 8
.endenum

;; A mounted volume, as offsets into its volume control block.
.enum MountedVolume
    ;; The drive's number, or 0 when the disk isn't in one: a word.
    ;; Also: vcbDrvNum (INSIDEMAC4)
    DRIVE = 72
    ;; The number of the drive's driver: a word. When <MountedVolume::DRIVE> is 0, it is the number of the drive that
    ;; the disk was ejected from, or, below 0, its negative for a volume that was only put offline.
    ;; Also: vcbDRefNum (INSIDEMAC4)
    DRIVER = 74
.endenum

;; The result of a disk call when the drive isn't there.
;; Also: noDriveErr (INSIDEMAC3)
ERROR_NO_DRIVE = -64

;; The result of a disk call when the drive has no disk.
;; Also: offLinErr (INSIDEMAC3)
ERROR_NO_DISK = -65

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
