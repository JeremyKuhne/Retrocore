; rom: $C8000-$C8FFF sha256=1c8836fd04e833b353a9214527576a63282891ce0c10745dc5ee91d322fdfb27
; data: $C8000-$C8002
; data: $C8005-$C8039
; data: $C814E-$C8153
; data: $C8227-$C8231
; data: $C82A6-$C82CF
; data: $C83FF-$C843E
; data: $C85E8-$C85EF
; data: $C8605-$C861D
; data: $C8775-$C8FFF
; port: DiskData
; port: DiskEnable
; port: DiskStatus
; port: DmaAddress3
; port: DmaByteOrder
; port: DmaCount3
; port: DmaMask
; port: DmaMode
; port: DmaPage3
; port: ExpansionEnable
; port: InterruptControl
; port: InterruptMask
;; The names of the IBM Fixed Disk Adapter's BIOS of 1985, $C8000-$C8FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; There is no such function.
;; Also: BAD_CMD (XTTR83)
ERROR_COMMAND = 1

;; The controller didn't take the parameters, or there is no such drive.
;; Also: INIT_FAIL (XTTR83)
ERROR_PARAMETERS = 7

;; The data would cross a boundary of 64K, which the DMA controller can't, or are too many sectors.
;; Also: DMA_BOUNDARY (XTTR83)
ERROR_64K = 9

;; The controller wants a byte of data.
WANTS_DATA = 9

;; It gives a byte of data.
GIVES_DATA = 11

;; It gives the byte that ends a command.
GIVES_END = 15

;; The four bits.
STATE = 15

;; The data didn't match its check, and the controller put it right.
;; Also: DATA_CORRECTED (XTTR83)
ERROR_CORRECTED = 17

;; The segment of the BIOS's variables.
;; Also: DATA (XTTR83)
BIOS_DATA = 64

;; For <DmaMode>: channel 3 writes a disk's bytes to memory.
;; Also: DMA_READ (XTTR83)
DMA_DISK_READ = 71

;; For <DmaMode>: channel 3 reads memory for a disk.
;; Also: DMA_WRITE (XTTR83)
DMA_DISK_WRITE = 75

;; The controller or the drive didn't answer.
;; Also: TIME_OUT (XTTR83)
ERROR_TIME_OUT = 128

;; The last word of a sector.
SECTOR_MARK = 510

;; In <RestartFlag>: no test of the memory.
WARM_START = 4660

;; In <SECTOR_MARK>, and at the start of an adapter's ROM.
BOOT_MARK = 43605

;; The address of the ROM. A label less this is its offset in the ROM.
ROM_BASE = 819200

;; The cylinders, a word.
Cylinders = $00

;; The heads.
Heads = $02

;; The first cylinder that is written with less current, a word.
LowCurrent = $03

;; The first cylinder with precompensation, a word.
Precompensation = $05

;; The DMA controller's channel 3: the address, the low byte first.
DmaAddress3 = $06

;; Channel 3's count, less 1.
DmaCount3 = $07

;; The longest error that is corrected, in bits.
ErrorLength = $07

;; Bits 0 to 2, the step rate; bit 6, no second try after an error in the data; bit 7, no tries again.
DriveControl = $08

;; How long an operation may take, in rounds of 65,536 looks at <DiskStatus>.
TimeLimit = $09

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; How long the format of a drive may take.
FormatTimeLimit = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; How long the test of a drive may take.
TestTimeLimit = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; The interrupt controller's commands.
;; Also: INT_CTL_PORT (XTTR83)
InterruptControl = $20

;; A 1 for each interrupt that is held off: bit 0, the timer; 5, the fixed disk.
InterruptMask = $21

;; Interrupt $0D, IRQ 5.
;; Also: HDISK_INT (XTTR83)
Irq5Vector = $34

;; Interrupt $13, the disks' services.
;; Also: ORG_VECTOR (XTTR83)
DiskVector = $4C

;; Interrupt $19, which starts the system.
;; Also: BOOT_VEC (XTTR83)
BootVector = $64

;; The low word of the timer's ticks, of which there are 18.2 a second.
;; Also: TIMER_LOW (XTTR83)
Ticks = $6C

;; <WARM_START> here means that the machine starts without a test of the memory.
;; Also: RESET_FLAG (XTTR83)
RestartFlag = $72

;; How the last operation ended: 0, or one of the codes from <ERROR_COMMAND> on.
;; Also: DISK_STATUS (XTTR83)
DiskResult = $74

;; How many fixed disks there are.
;; Also: HF_NUM (XTTR83)
DriveCount = $75

;; The <DriveControl> of the drive that got its parameters last.
;; Also: CONTROL_BYTE (XTTR83)
DriveControlNow = $76

;; What the controller's ports are from <DiskData> on: 0, 4, 8 or 12.
;; Also: PORT_OFF (XTTR83)
PortOffset = $77

;; Interrupt $1E, the diskette drives' table.
;; Also: DISKETTE_PARM (XTTR83)
DisketteTableVector = $78

;; Bits 16 to 19 of channel 3's addresses.
;; Also: DMA_HIGH (XTTR83)
DmaPage3 = $82

;; Interrupt $40: the diskettes' services, which were interrupt $13 before.
;; Also: DISK_VECTOR (XTTR83)
DisketteVector = $0100

;; Interrupt $41: the drives' parameters, which a program may put a table of its own in the place of.
;; Also: HF_TBL_VEC (XTTR83)
DriveTableVector = $0104

;; Bit 0 turns the expansion unit on.
ExpansionEnable = $0213

;; The controller's data: a command's bytes, and what it answers.
;; Also: HF_PORT (XTTR83)
DiskData = $0320

;; Read: bit 0, the controller wants or gives a byte; 1, it gives one; 2, the byte is part of a command or ends one, and
;; isn't data; 3, busy; 4, it asks for DMA; 5, it interrupts. Any write resets it.
DiskStatus = $0321

;; Read: the switches, which say what the drives are. Any write selects the controller.
DiskSwitches = $0322

;; Bit 0 lets the controller's DMA through, and bit 1 its interrupt.
DiskEnable = $0323

;; Where a disk's first sector goes, and starts.
;; Also: BOOT_LOCN (XTTR83)
BootSector = $7C00

;; How the BIOS knows an adapter's ROM.
RomMark = $C8000

;; The ROM's length, in units of 512 bytes.
RomLength = $C8002

;; Takes interrupts $0D, $13, $19 and $41, tests the controller and its drives, and counts these. A fault shows
;; `FaultMessage`.
;; Also: DISK_SETUP (XTTR83)
Entry = $C8003

.scope Entry

;; Also: L3 (XTTR83)
TakeVectors = $C803A

;; Also: L4 (XTTR83)
TryReset = $C808B

;; Also: L7 (XTTR83)
TestController = $C8095

;; Also: P7 (XTTR83)
MemoryGood = $C80A5

;; Also: P9 (XTTR83)
ControllerGood = $C80AF

;; Also: P8 (XTTR83)
StartTimer = $C80C3

;; Also: P4 (XTTR83)
WaitForDrive = $C80CB

;; Also: P10 (XTTR83)
NotReady = $C80D7

;; Also: P2 (XTTR83)
HasDrive = $C80E1

;; Also: BOX_ON (XTTR83)
ExpansionOn = $C8117

;; Also: P3 (XTTR83)
NextDrive = $C8123

;; Also: P5 (XTTR83)
OtherDrive = $C813A

;; The controller or the first drive is bad.
;; Also: F17 (XTTR83)
FaultMessage = $C814E

;; Also: ERROR_EX (XTTR83)
Fault = $C8154

;; Also: OUT_CH (XTTR83)
NextCharacter = $C815E

;; Also: POD_DONE (XTTR83)
Finish = $C816B

.endscope


;; Resets the controller, and waits until all its states are off.
;; In: DS = <BIOS_DATA>
;; Out: carry = set when they don't go off
;; Keeps: AH, BX, CX, DX
;; Also: HD_RESET_1 (XTTR83)
ResetController = $C8177

.scope ResetController

;; Also: L6 (XTTR83)
Again = $C817C

;; Also: R3 (XTTR83)
Done = $C818F

.endscope


;; Interrupt $19: starts the system from drive 0's diskette, or else from the first fixed disk, when its first sector
;; has <BOOT_MARK>. Without either, or when a diskette's sector doesn't look like a program, it is Cassette
;; BASIC that starts.
;; Also: BOOT_STRAP (XTTR83)
BootServices = $C8192

.scope BootServices

;; Also: H0 (FDATR86)
HasTable = $C81B1

;; Also: H1 (XTTR83)
TryDiskette = $C81C6

;; Also: H2 (XTTR83)
Check = $C81D5

;; Also: H3 (FDATR86)
CheckProgram = $C81E1

;; Also: H4 (FDATR86)
NextWord = $C81F1

;; Also: H5 (FDATR86)
StartSector = $C81FA

;; Also: H6 (FDATR86)
TryFixedDisk = $C81FF

;; Also: H7 (FDATR86)
NextTry = $C8209

;; Also: H8 (FDATR86)
CheckMark = $C8218

;; Also: H9 (FDATR86)
Failed = $C8223

;; Also: H10 (FDATR86)
StartBasic = $C8225

.endscope


;; The diskette drives' table, the same as the BIOS's own. Its first byte is the last instruction of <BootServices> too.
;; Also: DISKETTE_TBL (XTTR83)
DisketteTable = $C8227

;; Keeps all four controllers, and the disk's interrupt and DMA, from doing anything until the next operation.
;; Keeps: BX, CX, DS
;; Also: DSBL (XTTR83)
QuietControllers = $C8232

;; Interrupt $13: the disks' services. Those for diskettes go to <DisketteVector>. All but function 8,
;; <ReadParameters>, keep CX, DX, SI and DI too.
;; In: AH = the function, 0 to $14, DL = the drive: $80 and up for fixed disks, DH = the head, CH = the cylinder, CL =
;;     the sector, from 1, and the cylinder's bits 8 and 9 in bits 6 and 7, AL = the sectors, or the interleave, ES:BX =
;;     the memory
;; Out: carry = set after an error, AH = <DiskResult>, AL = the length of an error that was corrected
;; Keeps: BX, DS, ES
;; Also: DISK_IO (XTTR83)
DiskServices = $C8251

.scope DiskServices

;; Also: RET_2 (XTTR83)
Return = $C8258

;; Also: HARD_DISK (XTTR83)
FixedDisk = $C825B

;; Also: A3 (XTTR83)
NotReset = $C8269

;; Also: A2 (XTTR83)
HasResult = $C8271

.endscope


;; The functions, by AH.
;; Also: M1 (XTTR83)
Functions = $C82A6

;; Does a function of <DiskServices>.
;; In: AH = the function, DS = <BIOS_DATA>, BP = the end of the command; the other registers are as <DiskServices> has
;;     them
;; Also: DISK_IO_CONT (XTTR83)
DoFunction = $C82D0

;; There is no such function or drive.
;; Out: AL = 0
;; Also: BAD_COMMAND (XTTR83)
BadFunction = $C8326

;; Functions 0 and $0D: resets the controller, and gives it the parameters of its drives.
;; Also: DISK_RESET (XTTR83)
ResetDisks = $C832E

.scope ResetDisks

;; Also: DR1 (XTTR83)
Good = $C8344

.endscope


;; Function 1: how the last operation ended.
;; Out: AL = <DiskResult>, which becomes 0
;; Also: RETURN_STATUS (XTTR83)
ReadResult = $C8347

;; Function 2: reads sectors.
;; Also: DISK_READ (XTTR83)
ReadSectors = $C8350

;; Function 3: writes sectors.
;; Also: DISK_WRITE (XTTR83)
WriteSectors = $C8359

;; Function 4: checks sectors without reading them to memory.
;; Also: DISK_VERF (XTTR83)
VerifySectors = $C8362

;; Function 5: formats a track.
;; Also: FMT_TRK (XTTR83)
FormatTrack = $C8369

;; Function 6: formats a track and marks it as bad.
;; Also: FMT_BAD (XTTR83)
FormatBadTrack = $C836F

;; Function 7: formats the drive from a track on.
;; Also: FMT_DRV (XTTR83)
FormatDrive = $C8375

;; Runs a command that formats, from the track's first sector.
;; Also: FMT_CONT (XTTR83)
RunFormat = $C8379

;; Function 8: what a drive has. The last cylinder is kept for tests, and isn't in it.
;; Out: carry = set when DL is $88 or more, and then AH = <ERROR_PARAMETERS>, AL = 0, CX = 0, DX = 0; otherwise CH and
;;     bits 6 and 7 of CL = the last cylinder, bits 0 to 5 of CL = the sectors of a track, DH = the last head, DL =
;;     <DriveCount>, AX = 0
;; Keeps: BX, DS, ES
;; Also: GET_PARM (XTTR83), GET_PARM_N (XTTR83)
ReadParameters = $C8380

.scope ReadParameters

;; Also: G0 (FDATR86)
HaveKind = $C83C0

;; Also: G5 (XTTR83)
Done = $C83E9

;; Also: G4 (XTTR83)
Failed = $C83EF

.endscope


;; The four kinds of drives that the switches choose from.
;; Also: FD_TBL (XTTR83)
DriveTable = $C83FF

;; Function 9: gives the controller the parameters of both its drives.
;; Also: INIT_DRV (XTTR83)
SetParameters = $C843F

.scope SetParameters

;; Also: INIT_DRV_OUT (XTTR83)
Done = $C8457

.endscope


;; Gives the controller the parameters of a drive, the high byte of a word first.
;; In: DS = <BIOS_DATA>, BP = the end of the command, which has the drive in `DriveAndHead`
;; Out: carry = set after an error, and <DiskResult>
;; Also: INIT_DRV_R (XTTR83)
SetDriveParameters = $C8458

.scope SetDriveParameters

;; Also: B1 (XTTR83)
FindThem = $C8460

;; Also: SW2_OFFS_A (XTTR83), B2 (FDATR86)
HaveKind = $C847B

;; Also: B5 (XTTR83)
Wait = $C84D4

;; Also: B3 (XTTR83)
Failed = $C84DB

;; Also: B6 (XTTR83)
ReadEnd = $C84E2

.endscope


;; Gives the controller a byte of a drive's parameters.
;; In: ES:BX = the parameters, DI = which byte, AH = <WANTS_DATA>
;; Out: carry = set when the controller doesn't take it
;; Keeps: AH, BX, CX, DI
;; Also: INIT_DRV_S (XTTR83)
SendParameter = $C84E9

.scope SendParameter

;; Also: D1 (XTTR83)
Done = $C84F3

.endscope


;; Function $0A: reads sectors with their checks, 516 bytes each.
;; Also: RD_LONG (XTTR83)
ReadLong = $C84F4

;; Function $0B: writes sectors with their checks.
;; Also: WR_LONG (XTTR83)
WriteLong = $C8501

;; 128 sectors of 516 bytes are more than 64K.
;; Out: carry = set when there are 128 or more
;; Keeps: AH, BX, CX, DX
;; Also: CHK_LONG (XTTR83)
CheckLong = $C850E

;; Function $0C: moves the heads to a cylinder.
;; Also: DISK_SEEK (XTTR83)
SeekCylinder = $C8515

;; Function $0E: reads the controller's sector buffer.
;; Also: RD_BUFF (XTTR83)
ReadBuffer = $C851B

;; Function $0F: writes the controller's sector buffer.
;; Also: WR_BUFF (XTTR83)
WriteBuffer = $C8527

;; Function $10: sees whether the drive is ready.
;; Also: TST_RDY (XTTR83)
TestReady = $C8533

;; Function $11: moves the heads to cylinder 0.
;; Also: HDISK_RECAL (XTTR83)
Recalibrate = $C8539

;; Function $12: tests the controller's memory.
;; Also: RAM_DIAG (XTTR83)
TestMemory = $C853F

;; Function $13: tests the drive.
;; Also: CHK_DRV (XTTR83)
TestDrive = $C8545

;; Function $14: tests the controller.
;; Also: CNTLR_DIAG (XTTR83)
TestController = $C854B

;; Runs the command without DMA.
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
;; Also: NDMA_OPN (XTTR83)
RunWithoutData = $C854F

;; The data can't go by DMA at once.
;; Also: G8 (XTTR83)
DataTooLong = $C8558

;; Runs the command with DMA.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
;; Also: DMA_OPN (XTTR83)
RunWithData = $C855E

.scope RunWithData

;; Also: G3 (XTTR83)
LetInterrupt = $C856E

;; Also: G11 (XTTR83)
CheckResult = $C8578

.endscope


;; Selects the controller, and gives it the six bytes of the command, from `Command` on.
;; In: AL = what <DiskEnable> lets through, DS = <BIOS_DATA>, BP = the end of the command
;; Out: carry = set when the controller doesn't take them, and <DiskResult>; otherwise DX = <DiskData>, from
;;     <PortOffset> on
;; Keeps: BX, DI, BP
;; Also: COMMAND (XTTR83)
SendCommand = $C857C

.scope SendCommand

;; Also: WAIT_BUSY (XTTR83)
Wait = $C8588

;; Also: C1 (XTTR83)
Send = $C8598

;; Also: CM3 (XTTR83)
NextByte = $C85A2

.endscope


;; After an error, asks the controller what it was. It answers four bytes: in the first one, bits 4 and 5 are the kind
;; of error, and bits 0 to 3 its number.
;; In: DS = <BIOS_DATA>, BP = the end of the command
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
;; Also: ERROR_CHK (XTTR83)
ReadError = $C85AD

.scope ReadError

;; Also: G21 (XTTR83)
Ask = $C85B5

;; Also: G22 (XTTR83)
NextByte = $C85C7

;; Also: SENSE_ABORT (XTTR83)
NoAnswer = $C85E1

;; Also: G24 (XTTR83)
Failed = $C85E6

;; The code for each kind of error.
;; Also: T_0 (XTTR83)
Kinds = $C85E8

;; Also: STAT_ERR (XTTR83)
HaveError = $C85F0

;; The results for errors of the drive.
;; Also: TYPE0_TABLE (XTTR83)
DriveResults = $C8605

;; The results for errors of the data. Number 8 is the one that the controller corrects.
;; Also: TYPE1_TABLE (XTTR83)
DataResults = $C860E

;; The results for errors of the command.
;; Also: TYPE2_TABLE (XTTR83)
CommandResults = $C8618

;; The results for the controller's tests of itself.
;; Also: TYPE3_TABLE (XTTR83)
TestResults = $C861B

;; Also: TYPE_0 (XTTR83)
DriveError = $C861E

;; Also: TYPE_1 (XTTR83)
DataError = $C862B

;; Also: G30 (XTTR83)
HaveLength = $C866A

;; Also: TYPE_2 (XTTR83)
CommandError = $C866D

;; Also: TYPE_3 (XTTR83)
TestError = $C867A

;; Also: UNDEF_ERR_L (XTTR83)
Unknown = $C8687

.endscope


;; Waits until the controller is in a state.
;; In: AH = <STATE>'s bits: <WANTS_DATA>, <GIVES_DATA> or <GIVES_END>, DS = <BIOS_DATA>
;; Out: carry = set when it never is, and <DiskResult>, DX = <DiskStatus>, from <PortOffset> on
;; Keeps: AH, BX, CX
;; Also: HD_WAIT_REQ (XTTR83), HD_WAIT (FDATR86)
WaitForState = $C868D

.scope WaitForState

;; Also: L1 (XTTR83)
Wait = $C8690

;; Also: L2 (XTTR83)
Done = $C86A3

.endscope


;; Sets the DMA controller's channel 3 up for `SectorCount` sectors.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory, BP = the end of the command
;; Out: carry = set when the data crosses a boundary of 64K, or for more than 128 sectors
;; Keeps: BX, DX, DI
;; Also: DMA_SETUP (XTTR83)
SetDma = $C86A5

.scope SetDma

;; Also: J1 (XTTR83)
Fits = $C86AD

;; Also: ADD4 (XTTR83)
Long = $C86E3

;; Also: J20 (XTTR83)
HaveCount = $C86F2

.endscope


;; Waits until the controller interrupts, for as long as the drive's parameters say, and reads how the command ended.
;; <DiskInterrupt> only tells the system: this looks at <DiskStatus>.
;; In: DS = <BIOS_DATA>, BP = the end of the command
;; Out: DiskResult = 0, or something else after an error, which <ReadError> then finds
;; Also: WAIT_INT (XTTR83)
WaitForEnd = $C8700

.scope WaitForEnd

;; Also: W5 (XTTR83)
NotFormat = $C8721

;; Also: W4 (XTTR83)
HaveLimit = $C872A

;; Also: W1 (XTTR83)
Wait = $C8733

;; Also: W2 (XTTR83)
Interrupted = $C8746

.endscope


;; Interrupt $0D, the controller's: turns it and the DMA off, and tells the system.
;; Keeps: AX
;; Also: HD_INT (XTTR83)
DiskInterrupt = $C8755

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskData>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_0 (XTTR83)
SetDataPort = $C876D

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum = $C8FFF

