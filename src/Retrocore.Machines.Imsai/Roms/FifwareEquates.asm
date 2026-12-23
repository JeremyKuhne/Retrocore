; retrocore: style=strict
;; The IFM's and the FIB's registers, the firmware's memory and its codes, for Fifware.asm.

; The IFM's memory.

;; The size of the two EPROMs.
FIRMWARE_SIZE = $800

;; The computer's memory, 32K of it: the half is <HIGH_HALF>'s to choose.
ComputerMemory = $8000

;; The bit of an address that makes it one in <ComputerMemory>.
WINDOW = $80

; The computer's side.

;; The byte the computer sent. Reading it lets the computer go on.
CommandPort = $1400

;; Bit 0 is 1 while a byte waits in <CommandPort>.
CommandStatus = $1800

;; The port the computer sends its bytes to.
FIF_PORT = $FD

;; The port of the computer's front panel, whose PROGRAMMED OUTPUT lights light for a 0 bit.
LIGHTS_PORT = $FF

;; Where the boot's code goes in the computer's memory.
BOOT_ADDRESS = $0080

;; The 8080's JMP.
JUMP = $C3

; The FIB's registers.

;; A byte of data, once a mark is in the registers, and its clocks at the next address, to be read with LHLD.
MarkData = $4000

;; The next byte of data, and its clocks at the next address.
DiskData = $4002

;; The selected drive's status.
DriveStatus = $4004

;; The drive select lines, <HEAD_LOAD> and <ABOVE_TRACK_43>.
DriveControl = $4005

;; What the drive and the board are to do: <SYNCHRONIZE> to <CLEAR_INDEX>.
DiskControl = $4006

;; The next byte to write, with all its clocks.
WriteData = $4007

;; The next byte to write, with an index mark's clocks, $D7.
WriteIndexMark = $4017

;; The next byte to write, with an ID or data mark's clocks, <MARK_CLOCKS>.
WriteMark = $401F

; The bits of DriveStatus.

;; The disk may be written.
WRITE_ALLOWED = $01

;; An index pulse has come since it was last cleared.
AT_INDEX = $02

;; The head is at track 0.
AT_TRACK_0 = $04

; The bits of DriveControl, beyond the four that select the drives.

;; Loads the head.
HEAD_LOAD = $10

;; The head is above track 43, where the drive writes with less current.
ABOVE_TRACK_43 = $20

;; The first track that <ABOVE_TRACK_43> is set for.
FIRST_INNER_TRACK = 44

; The bits of DiskControl.

;; Lets the data separator synchronize, which it does best on a gap.
SYNCHRONIZE = $01

;; Writes, from this store on.
WRITE_ENABLE = $02

;; Steps the head as it goes from 0 to 1.
STEP = $04

;; Steps out, toward track 0, rather than in.
STEP_OUT = $08

;; Asks to interrupt the computer, if a jumper connects it.
INTERRUPT_COMPUTER = $10

;; Turns <ComputerMemory> to the upper half of the computer's memory.
HIGH_HALF = $20

;; Clears <AT_INDEX>.
CLEAR_INDEX = $80

; The format.

;; The tracks of a disk.
TRACKS = 77

;; The sectors of a track, numbered from 1.
SECTORS = 26

;; The bytes of a sector.
SECTOR_BYTES = 128

;; The byte that starts a track, after the index pulse.
INDEX_MARK = $FC

;; The byte that starts an ID field.
ID_MARK = $FE

;; The byte that starts a data field.
DATA_MARK = $FB

;; The byte that starts a deleted sector's data field.
DELETED_MARK = $F8

;; The clocks of an ID or data mark, bits 3 to 5 of them missing.
MARK_CLOCKS = $C7

; The commands in a command string, whose low 4 bits select the drive. Those from 7 to 10 do what 1 to 4 do, and take
; the track number of the ID fields at the string's end.

;; Reads 64 bytes from anywhere on the track, each after its clocks. The manual says the clocks come second.
READ_RAW = $00

;; Writes a sector.
WRITE_SECTOR = $10

;; Reads a sector.
READ_SECTOR = $20

;; Formats a track.
FORMAT_TRACK = $30

;; Reads a sector to check it, and leaves the buffer as it is.
VERIFY_SECTOR = $40

;; Marks a sector deleted, which loses its data.
DELETE_SECTOR = $50

;; What the commands with a track number of their own have added.
OTHER_TRACK = $60

; The statuses.

;; The command is done.
SUCCESS = $01

;; The drive became not ready during the command, or failed <Drives::Test> after an ID field with another track's
;; number.
DRIVE_FAILED = $91

;; The last try found an ID field with another track's number.
WRONG_TRACK = $92

;; The last try counted three index pulses without finding the sector. The first may have come before the try.
NO_SECTOR = $93

;; The sector's ID field has a bad CRC, or one before it on the same command failed its check, as <FindSector> says.
ID_CRC = $94

;; The sector's ID field doesn't have its zeros where it should.
ID_FORMAT = $95

;; The sector's data field is missing or has a bad CRC.
DATA_CRC = $96

;; The sector is deleted.
DELETED = $97

;; The drive isn't ready, or its head doesn't leave track 0 as it is restored. One more is a disk that the drive
;; protects, and two more one that <PROTECTED> does.
NOT_READY = $A1

;; The string's status isn't 0. Those after it are a string without a drive, with more than one, with a bad command,
;; track or sector, and, two more on, with a bad track for the ID fields.
BAD_STRING = $C1

;; How many times a command is tried when it fails with <WRONG_TRACK> to <DATA_CRC>, one count for them all.
MOST_TRIES = 11

; The RAM.

;; The addresses of 16 command strings in the computer's memory.
;; Also: PBAS (FDS77)
Pointers = $0800

;; How many <Pointers> there are.
POINTERS = 16

;; The track the command wants, where the head goes.
;; Also: PTRK (FDS77)
Track = Pointers + (POINTERS * 2)

;; The track number the ID fields have.
;; Also: LTRK (FDS77)
IdTrack = Track + 1

;; The sector's number, or <READ_RAW>'s delay in ms.
;; Also: SECT (FDS77)
Sector = IdTrack + 1

;; The buffer's address in the computer's memory.
;; Also: BUFA (FDS77)
Buffer = Sector + 1

;; The command, one from <OTHER_TRACK> on made the same as the one it does the work of.
;; Also: FUNC (FDS77)
Function = Buffer + 2

;; What was last stored in <DiskControl> to ask for the interrupt, or 0. <FindSector> counts index pulses in it.
;; Also: INTE (FDS77)
ControlLatch = Function + 1

;; Not 0 while a drive that isn't ready is only news, and 0 while it is an error. <Drives::Test> sets it, and only
;; <RunString> clears it.
;; Also: INTF (FDS77)
TestingDrive = ControlLatch + 1

;; How many times the command has failed. At <MOST_TRIES> it is an error.
;; Also: RTRC (FDS77)
Tries = TestingDrive + 1

;; The address of the string's status in the computer's memory.
;; Also: STPT (FDS77)
StatusAddress = Tries + 1

;; Whether the head is down: 0 for up, <HEAD_DOWN>, or that plus the index pulses since. The
;; first may be one that the command saw and left, as <FORMAT_TRACK> and <READ_RAW> do.
;; Also: HDFL (FDS77)
HeadState = StatusAddress + 2

;; <HeadState>'s value for a head just loaded or used.
HEAD_DOWN = 1

;; Drive 0's track, or <TRACK_UNKNOWN>, with <PROTECTED>.
;; Also: DRV0 (FDS77)
Drive0Track = HeadState + 1

;; Drive 1's.
;; Also: DRV1 (FDS77)
Drive1Track = Drive0Track + 1

;; Drive 2's.
;; Also: DRV2 (FDS77)
Drive2Track = Drive1Track + 1

;; Drive 3's.
;; Also: DRV3 (FDS77)
Drive3Track = Drive2Track + 1

;; The bits of a drive's byte that hold its track.
TRACK_BITS = $7F

;; The track of a drive whose head must find track 0 first.
TRACK_UNKNOWN = TRACK_BITS

;; Set in a drive's byte when the computer has protected the drive.
PROTECTED = $80

;; The select bit of the drive <Drives::Next> took last.
;; Also: TDRV (FDS77)
NextDrive = Drive3Track + 1

;; The select bit of the drive last found ready.
;; Also: SDRV (FDS77)
CurrentDrive = NextDrive + 1

;; All four drives' select bits.
ALL_DRIVES = $0F

;; The last byte of the 133 of the sector's buffer. PUSH fills it from here down, as that takes two bytes at once.
;; Also: DATB (FDS77)
DataTop = CurrentDrive + 133

;; The stack's start, at the end of the RAM's first half.
;; Also: STAK (FDS77)
StackTop = $0900
