; rom: $0000-$07FF sha256=33a41b07046405e4b50cc0cd43b296424854b5be387f2058679ae81329fc82f5
; data: $0036-$0037
; data: $0042-$0048
; data: $0061-$0080
; data: $0684-$07FF
; equate: BOOT_ADDRESS
; equate: BOOT_START
; equate: BOOT_STATUS
; equate: BOOT_WAIT
;; The names of the IMSAI FIF's firmware, $0000-$07FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; Reads 64 bytes from anywhere on the track, each after its clocks. The manual says the clocks come second.
READ_RAW = 0

;; <HeadState>'s value for a head just loaded or used.
HEAD_DOWN = 1

;; The command is done.
SUCCESS = 1

;; Lets the data separator synchronize, which it does best on a gap.
SYNCHRONIZE = 1

;; An index pulse has come since it was last cleared.
AT_INDEX = 2

;; How many times a command is tried when it fails with <WRONG_TRACK> to <DATA_CRC>, one count for them all.
MOST_TRIES = 11

;; Loads the head.
HEAD_LOAD = 16

;; Writes a sector.
WRITE_SECTOR = 16

;; The head is above track 43, where the drive writes with less current.
ABOVE_TRACK_43 = 32

;; Turns <ComputerMemory> to the upper half of the computer's memory.
HIGH_HALF = 32

;; Reads a sector.
READ_SECTOR = 32

;; Formats a track.
FORMAT_TRACK = 48

;; Reads a sector to check it, and leaves the buffer as it is.
VERIFY_SECTOR = 64

;; Marks a sector deleted, which loses its data.
DELETE_SECTOR = 80

;; What the commands with a track number of their own have added.
OTHER_TRACK = 96

;; The track of a drive whose head must find track 0 first.
TRACK_UNKNOWN = 127

;; Clears <AT_INDEX>.
CLEAR_INDEX = 128

;; Set in a drive's byte when the computer has protected the drive.
PROTECTED = 128

;; The last try found an ID field with another track's number.
WRONG_TRACK = 146

;; The sector's data field is missing or has a bad CRC.
DATA_CRC = 150

;; The clocks of an ID or data mark, bits 3 to 5 of them missing.
MARK_CLOCKS = 199

;; The byte that starts a data field.
DATA_MARK = 251

;; Starts at power-on and at the computer's RESET.
;;
;; When drive 0 is ready, puts <BootCode> in the computer's memory and a jump to it at 0, where the computer starts. The
;; jump goes first to 0, so a computer that is running stays there while the code is copied. A stopped computer lets
;; through at most a byte in each machine cycle the front panel gives it.
Start = $00

;; Runs when the selected drive isn't ready: the FIB interrupts, and the bus with nothing on it reads as RST 7.
;;
;; While <Drives::Test> looks for that, returns with A not 0 to say so. In the middle of a command, it is an error,
;; but not once another track's number has had <FindSector> test the drive: the command then goes on.
;; Also: INTR (FDS77)
Interrupt = $38

;; The code that <Start> puts in the computer's memory at <BOOT_ADDRESS>: a command string that reads track 0, sector 1
;; to address 0, and the program that runs it.
;; Also: SYSCM (FDS77)
BootCode = $42

;; The string's status.
;; Also: STATS (FDS77)
BootStatus = $43

;; Reads the sector and jumps to it. On an error, shows the code in the front panel's PROGRAMMED OUTPUT lights, which
;; light for a 0 bit, and tries again.
;; Also: START (FDS77)
BootProgram = $49

;; Waits for the status.
;; Also: STAR0 (FDS77)
BootWait = $4F

;; The end of the code.
BootCodeEnd = $61

;; What <Pointers> start as: the boot's command string, then the start of each of the computer's 4K blocks but the
;; first.
;; Also: DEFP (FDS77)
DefaultPointers = $61

;; Where the boot's code goes in the computer's memory.
BOOT_ADDRESS = $80

;; Where the status is in the computer's memory.
;; Also: SYSTA (FDS77)
BOOT_STATUS = $81

;; Sets the pointers and variables, and marks every drive to be restored, before the first scan.
;; Also: SCLPH (FDS77)
ScanStart = $81

;; Where the program is in the computer's memory.
;; Also: SYSTR (FDS77)
BOOT_START = $87

;; Where the program waits, in the computer's memory.
;; Also: SYST0 (FDS77)
BOOT_WAIT = $8D

;; Waits for a command, forever.
;;
;; While the head is down, counts the index pulses and raises it at the second, the first of which
;; may have come during the last command, so that a command that comes soon after
;; another finds it down. While it is up, tests the drives in turn, so that a disk put in is ready when a command comes.
;; Also: SCLP (FDS77)
Scan = $A2

.scope Scan

;; Waits for a command or an index pulse, with the head down.
;; Also: SCL2 (FDS77)
HeadDown = $A9

;; Starts on the drives.
;; Also: SCL1 (FDS77)
HeadUp = $D3

.endscope


;; Takes the byte the computer sent, which lets it go on, and does what the high 4 bits say: 0 runs a command string,
;; 1 sets a pointer, 2 restores drives, 3 protects them, 4 lets them be written, and the others do nothing but withdraw
;; the interrupt, as every command does.
;; Also: ACTN (FDS77)
TakeCommand = $E8

;; Sets a pointer from the next two bytes the computer sends, the low one first.
;; In: B = the command, with the pointer's number in the low 4 bits
;; Also: ACT2 (FDS77)
SetPointer = $010F

;; Waits for a byte from the computer and stores it.
;; In: HL = where to
;; Keeps: B, C, D, E, H, L
;; Also: RBYT (FDS77)
TakeByte = $011C

;; Gets the address of a pointer.
;; In: B = a byte with the pointer's number in the low 4 bits
;; Out: HL = the address in <Pointers>, B = 0
;; Keeps: D, E
;; Also: PADD (FDS77)
PointerAddress = $0128

;; Marks drives to be restored: <Drives::Test> moves the head to track 0 the next time it tests them.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT3 (FDS77)
RestoreDrives = $0134

;; Protects drives from writing.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT4 (FDS77)
ProtectDrives = $0142

;; Lets drives be written.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT5 (FDS77)
UnprotectDrives = $0147

;; Runs the command string a pointer gives.
;; In: B = the command, with the pointer's number in the low 4 bits
;; Also: ACT1 (FDS77)
RunString = $0154

.scope RunString

;; Takes the buffer's address.
;; Also: ACT7 (FDS77)
TakeBuffer = $01C0

;; Takes the ID fields' track, if the command has one.
;; Also: ACT6 (FDS77)
StringRead = $01CA

;; Tests the drive, and whether it may be written if the command writes. Those with bit 4 set do.
;; Also: ACTQ (FDS77)
TestDrive = $01DF

;; From here a drive that isn't ready is an error.
;; Also: ACT8 (FDS77)
BeginTries = $01F9

.endscope


;; Moves the head to <Track>, with the head up but for the last step when it steps out, and loads it.
;; In: HL = the drive's byte
;; Also: ACTD (FDS77)
Seek = $0200

.scope Seek

;; Loads the head as the last step starts.
;; Also: ACT9 (FDS77)
LastStep = $0227

;; Waits 6 ms for a step, or for the head to come down, and 10 ms more when no steps are left.
;; Also: ACTP (FDS77)
WaitStep = $023B

.endscope


;; Jumps to the command's routine in <Functions>, with the head on its track and loaded.
;; Also: ACTB (FDS77)
RunFunction = $0252

.scope RunFunction

;; Goes on to the entry A says.
;; Also: ACTA (FDS77)
Next = $025F

.endscope


;; A jump for each command.
;; Also: JMPT (FDS77)
Functions = $026A

;; Ends a command as <Fail> does, with a code some way past C.
;; In: C = the first code
;; Entry:
;;   Four = adds 4 to it, not 7
;;   Five = adds 5
;;   Three = adds 3
;;   Two = adds 2
;;   One = adds 1
FailAdding = $027C

.scope FailAdding

Five = $027E

Four = $027F

Three = $0280

Two = $0281

One = $0282

.endscope


;; Ends a command with an error, from anywhere: stores its code in the string, takes the head up, asks for the
;; interrupt and goes back to <Scan>.
;; In: C = the code
;; Also: AERX (FDS77)
Fail = $0283

;; Takes the rest of a <READ_RAW> string, whose delay goes where the other commands have a sector.
;; In: A = <READ_RAW>, DE = the next byte's address
;; Also: RDAL (FDS77)
RawString = $02A0

;; Loads the head if it is up, with the head on its track.
;; In: D = 0, HL = the drive's byte
;; Also: TSTH (FDS77)
OnTrack = $02AB

;; The drives. Each has a byte from <Drive0Track> on, with its track and <PROTECTED>.
.scope Drives

;; Takes the first drive of those left in B.
;; In: B = a bit for each drive in the low 4
;; Out: zero = set when none was left, B = the drives without it, HL = its byte's address
;; Keeps: C, D, E
;; Also: DRAD (FDS77)
Next = $02BD

.endscope

.scope Drives continued
.scope Next

;; Takes it from B, and clears the zero flag.
;; Also: DRA1 (FDS77)
Found = $02DB

.endscope
.endscope

.scope Drives continued

;; Selects the drive <Next> took and sees if it is ready. One that is, and is marked <TRACK_UNKNOWN>, has its head moved
;; to track 0 first. One that isn't is marked, as its disk may be changed.
;; In: HL = the drive's byte
;; Out: zero = set when the drive is ready, but clear when its head doesn't leave track 0; <CurrentDrive> has the select
;;   bit of a drive that is ready, with either
;; Keeps: B, C, E, H, L
;; Also: DRDY (FDS77)
Test = $02E3

.endscope

.scope Drives continued
.scope Test

;; Selects the drive, with the head up.
;; Also: DRD6 (FDS77)
Select = $02FA

;; Lets the FIB interrupt, if the drive isn't ready, after the SUB. <Interrupt> returns with A not 0.
;; Also: DRD5 (FDS77)
Ready = $0304

;; Steps out once more.
;; Also: DRD3 (FDS77)
FindTrack0 = $0329

;; Sets the drive's track to 0.
;; Also: DRD4 (FDS77)
AtTrack0 = $033A

;; Returns with the zero flag set.
;; Also: DRD2 (FDS77)
Done = $033E

;; Marks the drive, and returns with the zero flag clear.
;; Also: DRD1 (FDS77)
NotReady = $0340

.endscope
.endscope

.scope Drives continued

;; Steps the head in, away from track 0, and waits 12 ms.
;; Out: D = 0
;; Keeps: B, C, E, H, L
;; Also: STIN (FDS77)
StepIn = $034B

;; Steps the head out, toward track 0, and waits 12 ms.
;;
;; <Test> counts its steps in D, which this leaves 0. The count's next value is then never 0, so a head that never finds
;; track 0 is stepped forever.
;; Out: D = 0
;; Keeps: B, C, E, H, L
;; Also: STOU (FDS77)
StepOut = $034F

.endscope

.scope Drives continued
.scope StepOut

;; Waits 2 of the 12 ms.
;; Also: STO1 (FDS77)
Wait = $0362

.endscope
.endscope

.scope Drives continued

;; Loads the current drive's head, with <ABOVE_TRACK_43> set as its track needs.
;; In: HL = the drive's byte
;; Keeps: B, D, E, H, L
;; Also: LDHD (FDS77)
LoadHead = $036A

.endscope


;; Waits 2 ms.
;; Keeps: B, C, D, E, H, L
;; Also: TMLD (FDS77)
Delay2Ms = $0383

;; Waits about 1 ms, 1,999 states of the 2 MHz clock with the call and the return.
;; Keeps: B, C, D, E, H, L
;; Also: MLDL (FDS77)
Delay1Ms = $038A

;; Copies bytes, upward.
;; In: C = how many, or 0 for 256, DE = from, HL = to
;; Out: A = the last byte, C = 0, DE = the address after the last read, HL = the address after the last written
;; Keeps: B
;; Also: DMOV (FDS77)
Copy = $0391

;; Turns <ComputerMemory> to the half with an address in it, and makes the address the IFM's. As it stores in
;; <DiskControl>, it also withdraws the interrupt and ends a write.
;; In: HL = an address in the computer's memory
;; Out: HL = the address in <ComputerMemory>
;; Keeps: B, C, D, E
;; Also: FADD (FDS77)
OpenWindow = $039A

;; Computes the CRC of some bytes.
;; In: C = how many, DE = the first one's address
;; Out: HL = the CRC, H to be written first, C = 0, DE = the address after the last
;; Keeps: B
;; Also: CRCC (FDS77)
ComputeCrc = $03A7

;; Adds a byte to a CRC, the CCITT's X^16 + X^12 + X^5 + 1.
;; In: A = the byte, HL = the CRC
;; Out: HL = the new CRC
;; Keeps: B, C, D, E
;; Also: CRC1 (FDS77)
AddToCrc = $03B4

;; Runs <READ_RAW>: waits for the index and then the delay, reads 64 bytes with their clocks, and sends them.
;; Also: RALL (FDS77)
ReadRaw = $03D7

.scope ReadRaw

;; Waits for the index.
;; Also: RAL1 (FDS77)
WaitIndex = $03E2

;; Synchronizes for 15.5 us.
;; Also: RAL2 (FDS77)
Synchronize = $03FA

;; Reads a byte and its clocks.
;; Also: RAL4 (FDS77)
NextByte = $0407

.endscope


;; Copies the 128 bytes from <DataTop> down to the computer's buffer, and ends the command.
;; Also: RAL7 (FDS77)
SendBuffer = $040F

.scope SendBuffer

;; Copies a byte.
;; Also: RAL5 (FDS77)
NextByte = $041A

.endscope


;; Ends a command that worked: makes the string's status <SUCCESS>, asks for the interrupt and goes back to <Scan>, with
;; the head left down.
;; Also: RAL6 (FDS77)
Succeed = $0422

;; Finds the sector: waits for its ID field, and passes 10 of the zeros after it.
;;
;; An ID field that doesn't check, or no field in three index pulses, is tried again until <CountTry> gives up. One with
;; another track's number has the head find track 0 and come back. The interrupt is left on, so a drive that stops being
;; ready ends the command, unless a field with another track's number came first, as <Interrupt> says.
;;
;; A try after an ID field that didn't check fails too, but for luck: the CRC it is compared with is gone, as the call
;; of <CountTry> put its return address there.
;; Also: SYNC (FDS77)
FindSector = $0438

.scope FindSector

;; Starts a try.
;; Also: SYN2 (FDS77)
Try = $043C

;; Tries again, if there are tries left.
;; In: C = the error's code if not
;; Also: SYN4 (FDS77)
TryAgain = $0469

;; Synchronizes for 30 us, and waits for a mark.
;; Also: SYN1 (FDS77)
Synchronize = $046F

;; Goes back to find track 0, if that was an ID mark.
;; Also: SYN3 (FDS77)
OtherTrack = $04B4

.endscope


;; Runs <WRITE_SECTOR>.
;; Also: WRIT (FDS77)
WriteSector = $04D9

.scope WriteSector

;; Writes two bytes. The last pair is the zero and a byte that isn't written.
;; Also: WRT2 (FDS77)
NextPair = $051A

.endscope


;; Runs <DELETE_SECTOR>: writes 5 zeros, a deleted mark and the start of a zero where the data field starts.
;; Also: WDSC (FDS77)
DeleteSector = $0529

;; Computes the CRC of the sector's ID field, from <IdTrack> and <Sector>.
;; Out: HL = the CRC
;; Keeps: B, C, D, E
;; Also: HDRC (FDS77)
IdCrc = $054E

;; Runs <READ_SECTOR> and <VERIFY_SECTOR>.
;; Also: READ (FDS77)
ReadSector = $056B

.scope ReadSector

;; Reads two bytes, the first of the next pair being the second here: 128 of data, the CRC, and two more.
;; Also: RED2 (FDS77)
NextPair = $059A

;; Adds a byte.
;; Also: RED3 (FDS77)
NextCrcByte = $05B4

;; Ends the command if the sector is deleted.
;; In: A = the mark less <DATA_MARK>
;; Also: RED4 (FDS77)
NotData = $05CF

;; Tries again.
;; Also: RED1 (FDS77)
BadData = $05D9

.endscope


;; Counts a try that failed, and returns if another is left. If not, the command ends.
;; In: C = the error's code
;; Keeps: B, C, D, E, H, L
;; Also: RTRY (FDS77)
CountTry = $05E2

;; Runs <FORMAT_TRACK>, in one turn of the disk: the index mark, 26 sectors of zeros, and zeros up to the index again.
;; Also: FRMT (FDS77)
FormatTrack = $05EF

.scope FormatTrack

;; Computes one.
;; Also: FRM1 (FDS77)
NextCrc = $05F7

;; Writes a sector: 31 zeros, the ID field, 16 zeros and the data field.
;; Also: FRM2 (FDS77)
NextSector = $0630

;; Writes zeros until the index.
;; Also: FRM4 (FDS77)
WriteToIndex = $0670

;; Stops writing.
;; Also: FRM3 (FDS77)
Finish = $067D

.endscope


;; The addresses of 16 command strings in the computer's memory.
;; Also: PBAS (FDS77)
Pointers = $0800

;; The track the command wants, where the head goes.
;; Also: PTRK (FDS77)
Track = $0820

;; The track number the ID fields have.
;; Also: LTRK (FDS77)
IdTrack = $0821

;; The sector's number, or <READ_RAW>'s delay in ms.
;; Also: SECT (FDS77)
Sector = $0822

;; The buffer's address in the computer's memory.
;; Also: BUFA (FDS77)
Buffer = $0823

;; The command, one from <OTHER_TRACK> on made the same as the one it does the work of.
;; Also: FUNC (FDS77)
Function = $0825

;; What was last stored in <DiskControl> to ask for the interrupt, or 0. <FindSector> counts index pulses in it.
;; Also: INTE (FDS77)
ControlLatch = $0826

;; Not 0 while a drive that isn't ready is only news, and 0 while it is an error. <Drives::Test> sets it, and only
;; <RunString> clears it.
;; Also: INTF (FDS77)
TestingDrive = $0827

;; How many times the command has failed. At <MOST_TRIES> it is an error.
;; Also: RTRC (FDS77)
Tries = $0828

;; The address of the string's status in the computer's memory.
;; Also: STPT (FDS77)
StatusAddress = $0829

;; Whether the head is down: 0 for up, <HEAD_DOWN>, or that plus the index pulses since. The
;; first may be one that the command saw and left, as <FORMAT_TRACK> and <READ_RAW> do.
;; Also: HDFL (FDS77)
HeadState = $082B

;; Drive 0's track, or <TRACK_UNKNOWN>, with <PROTECTED>.
;; Also: DRV0 (FDS77)
Drive0Track = $082C

;; Drive 1's.
;; Also: DRV1 (FDS77)
Drive1Track = $082D

;; Drive 2's.
;; Also: DRV2 (FDS77)
Drive2Track = $082E

;; Drive 3's.
;; Also: DRV3 (FDS77)
Drive3Track = $082F

;; The select bit of the drive <Drives::Next> took last.
;; Also: TDRV (FDS77)
NextDrive = $0830

;; The select bit of the drive last found ready.
;; Also: SDRV (FDS77)
CurrentDrive = $0831

;; The last byte of the 133 of the sector's buffer. PUSH fills it from here down, as that takes two bytes at once.
;; Also: DATB (FDS77)
DataTop = $08B6

;; The stack's start, at the end of the RAM's first half.
;; Also: STAK (FDS77)
StackTop = $0900

;; The byte the computer sent. Reading it lets the computer go on.
CommandPort = $1400

;; Bit 0 is 1 while a byte waits in <CommandPort>.
CommandStatus = $1800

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

;; The computer's memory, 32K of it: the half is <HIGH_HALF>'s to choose.
ComputerMemory = $8000

