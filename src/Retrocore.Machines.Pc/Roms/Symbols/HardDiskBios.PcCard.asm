; rom: $C8000-$C9FFF sha256=c4396566d944c6c5ff8db8a4ade6949baf292c935aed939133b232106ae91a21
; data: $C8000-$C8002
; data: $C8008-$C8077
; data: $C807A-$C80B9
; data: $C821C-$C8221
; data: $C8443-$C8487
; data: $C8B39-$C8B5F
; data: $C8B62-$C8B69
; data: $C8B6C-$C8B83
; data: $C8EB1-$C8EB6
; data: $C94CD-$C9FFF
; port: DiskEnable
; port: DiskStatus
; port: DiskSwitches
; port: DmaAddress3
; port: DmaByteOrder
; port: DmaCount3
; port: DmaMask
; port: DmaMode
; port: DmaPage3
; port: InterruptControl
; port: InterruptMask
; port: SecondDmaMask
; port: SecondDmaMode
; number: AllCylinders
;; The names of the hard disk card's BIOS, $C8000-$C9FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; 0 to 9.
IS_DIGIT = 1

;; In <Answers>: the user gives the parameters.
OWN_PARAMETERS = 16

;; In <Answers>: the first drive may be split. Without a split <AskForSplit> clears it.
MAY_SPLIT = 32

;; In <Answers>: more than 1024 cylinders. Later cylinders count half, and heads twice.
HALF_CYLINDERS = 64

;; In a bad track's first byte: a sector.
SECTOR_BAD = 64

;; For <DmaMode>: channel 3 writes a disk's bytes to memory.
DMA_DISK_READ = 71

;; For <DmaMode>: channel 3 reads memory for a disk.
DMA_DISK_WRITE = 75

;; In a bad track's first byte: all of the track.
TRACK_BAD = 128

;; In <RestartFlag>: no test of the memory.
WARM_START = 4660

;; At the end of a sector that starts.
BOOT_MARK = 43605

;; The address of the ROM in the first controller's place. A label less this is its offset in the ROM.
ROM_BASE = 819200

;; All cylinders of the drive, a word, or 0.
AllCylinders = $00

CallerEs = $00

;; From a controller's variables on: how many hard disks there are, up to its last one. In the first controller's
;; variables, at $0475, it is also the BIOS's count of all of them.
DriveCount = $01

;; From a controller's variables on: a byte for the first drive, and the second one's in the next byte. Bits 0 and 1 are
;; bits 8 and 9 of the cylinder that the first drive is split at, 3 says that it isn't split, 4 to 6 are the step
;; rate, and 7 says that the parameters are those of the ROM's table. When it is split the next byte has the
;; cylinder's low bits.
DriveOptions = $02

;; The longest error that is corrected, in bits.
ErrorLength = $02

;; The cylinders, a word, at 0. Then the heads, a byte.
KindHeads = $02

;; The first cylinder that is written with less current, a word.
KindLowCurrent = $03

;; The step rate, 0 to 7.
StepRate = $03

;; The first cylinder with precompensation, a word.
Precompensation = $04

;; The first cylinder with precompensation, a word.
KindPrecompensation = $05

;; The DMA controller's channel 3: the address, the low byte first.
DmaAddress3 = $06

;; The first cylinder that is written with less current, a word.
LowCurrent = $06

;; Channel 3's count, less 1.
DmaCount3 = $07

;; The longest error that is corrected, in bits, and in the next byte the step rate.
KindErrorLength = $07

;; The heads.
Heads = $08

;; All cylinders of the drive, a word.
KindAllCylinders = $09

CallerDx = $0A

;; The cylinders, a word: when the drive is split, those of the first part.
Cylinders = $0A

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

CallerCx = $0C

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

CallerBx = $0E

;; On a drive: not 0 if it has parameters.
KindMark = $10

;; The interrupt controller's commands.
InterruptControl = $20

;; A 1 for each interrupt that is held off.
InterruptMask = $21

;; Interrupt $0A, IRQ 2.
Irq2Vector = $28

;; Interrupt $0D, IRQ 5.
Irq5Vector = $34

;; Interrupt $13, the disks' services.
DiskVector = $4C

;; Interrupt $19, which starts a disk's system.
BootVector = $64

;; Bits 16 to 19 of channel 3's addresses.
DmaPage3 = $82

;; An AT's second DMA controller, that the first one is chained to: its <DmaMask>.
SecondDmaMask = $D4

;; Its <DmaMode>.
SecondDmaMode = $D6

;; Interrupt $40: the diskettes' services, which were interrupt $13 before.
DisketteVector = $0100

;; The cylinders, or those of the first part.
NewCylinders = $0100

;; The heads.
NewHeads = $0102

;; The first cylinder that is written with less current.
NewLowCurrent = $0103

;; Interrupt $41: the drives' parameters. A program or another ROM may put a table of its own here.
DriveTableVector = $0104

;; The first cylinder with precompensation.
NewPrecompensation = $0105

;; The longest error that is corrected.
NewErrorLength = $0107

;; The step rate.
NewStepRate = $0108

;; All cylinders.
NewAllCylinders = $0109

;; The heads that the drive really has, when it has 27 sectors a track that look like 17.
RealHeads = $010B

;; What <KindMark> is on the drive.
NewMark = $0110

;; The highest cylinder that <ReadCylinder> takes.
CylinderLimit = $0111

;; The highest number that <ReadHeads> takes.
HeadLimit = $0113

;; The interleave.
Interleave = $0114

;; The drive, from 0.
DriveNumber = $0115

;; Meant for the stack's pointer at the program's end. <RunFormat> stores it, but then clears it with the variables
;; around it, so it is 0.
ProgramStack = $0116

;; How many parts of the drive the user may still give, counted down to 0 with the one that is too many.
PartsLeft = $0118

;; Interrupt $46: an AT's second table.
SecondTableVector = $0118

;; How many parts there are. Nothing reads it.
PartCount = $0119

;; The cylinders of the parts that the user gives, added up, or else all cylinders. <AskForPart> expects one part, the
;; first one, but takes two.
SplitCylinders = $011A

;; Interrupt $47: the first controller's services, when there is a second one.
FirstServicesVector = $011C

;; The stack's pointer for <BadCharacter>.
ProblemStack = $011C

;; Where the number begins that is being read.
NumberPlace = $0120

;; The second controller's variables, as those from <FirstController> on.
SecondController = $0120

;; What <ReadSwitches> says.
SwitchesNow = $0122

;; The answers so far: <OWN_PARAMETERS>, <MAY_SPLIT> and <HALF_CYLINDERS>.
Answers = $0123

;; How many lines fit on the screen before the user has to press a key.
LinesLeft = $0128

;; Where the list of the bad tracks begins. Each has five bytes: <TRACK_BAD> or <SECTOR_BAD>, with the number of a
;; reason in bits 0 to 3; the cylinder, a word; the sector; and the head.
FirstBadTrack = $0129

;; The last byte of the list.
BadTracksEnd = $012B

;; Where the list has to end.
BadTracksLimit = $012D

;; Bit 4: the user has typed bad tracks.
TracksTyped = $012F

;; A line for the screen or from the keyboard, and the memory for a sector.
Line = $0130

;; In a line from the keyboard, the DOS puts its length here. The room for it is in the byte before.
LineLength = $0131

;; In a line from the keyboard, the text.
LineText = $0132

;; Nothing reads this: the cylinders that the user has given.
UnusedCylinders = $0180

;; How many mistakes the line has. Each has three bytes from <ProblemCodes> on: its code, and its place in the line.
ProblemCount = $0184

;; The mistakes' codes.
ProblemCodes = $0186

;; Their places, a word each.
ProblemPlaces = $0187

;; The bad track that the user types, as in <FirstBadTrack>'s list.
NewTrack = $019E

;; Where they are in a drive's first sector, before the table of its partitions.
SavedParameters = $01AD

;; The last word of a sector.
SectorMark = $01FE

;; The controller's data: a command's bytes, the sectors, and what it answers.
DiskData = $0320

;; Read: bit 0, the controller wants or gives a byte; 1, it gives one; 2, the byte is part of a command or ends one,
;; and isn't data; 3, busy; 4, it asks for DMA; 5, it interrupts. Any write resets it.
DiskStatus = $0321

;; Read: the switches, which <ReadSwitches> has the meaning of. Any write selects the controller.
DiskSwitches = $0322

;; Bit 0 lets the controller's DMA through, and bit 1 its interrupt.
DiskEnable = $0323

;; The list of the bad tracks.
BadTracks = $0330

;; The command block that goes to the controller, and later the first of four bytes that say what went wrong. Here
;; the command.
Command = $0442

;; Of <Command>'s block: bit 5, the drive; bits 0 to 4, the head.
DriveAndHead = $0443

;; Of <Command>'s block: bits 0 to 4, the sector, from 0; bits 6 and 7, the cylinder's bits 8 and 9.
SectorNumber = $0444

;; Of <Command>'s block: the cylinder's low eight bits.
CylinderNumber = $0445

;; Of <Command>'s block: how many sectors, or for a format the interleave.
SectorCount = $0446

;; Of <Command>'s block: bits 0 to 2, the step rate.
StepRateNow = $0447

;; Counts 18.2 times a second since midnight.
Ticks = $046C

;; <WARM_START> here means that the machine starts without a test of the memory.
RestartFlag = $0472

;; The variables of the first controller: in bits 4 to 7 the number of its first drive, counted from 0, and in bits
;; 0 to 3 what its ports are from $0320 on.
FirstController = $0474

;; The cylinders of the drive's parts. Nothing reads them.
PartCylinders = $1F80

;; Where a disk's first sector goes, and starts.
BootSector = $7C00

;; The mark of a ROM, and its size in 512 bytes.
RomHead = $C8000

;; Where the PC's BIOS calls the ROM: after the first three bytes.
Entry = $C8003

;; Where a user starts the formatting program, with a debugger, as C800:5.
FormatEntry = $C8005

Copyright = $C8008

;; The kinds of drives for port $322's bits 4 and 5 both set, which look to the BIOS like drives of 17 sectors a track.
;; Drive 0's kind is in bits 0 and 1 of the port, drive 1's in bits 2 and 3. A kind has 16 bytes: the cylinders, a word,
;; the heads, a byte, two words with the first cylinder of the reduced current and of the precompensation, a byte with
;; the longest error that is corrected, in bits, a byte with the step rate, and the cylinders again, a word. The drive
;; really has 782 cylinders of 27 sectors a track, and the next byte says with how many heads.
WholeTrackDrives = $C8038

SkipDrives = $C8078

;; The same for the other values of bits 4 and 5. The cylinders have 27 sectors a track, and <CheckWholeTracks> says
;; which table it is.
Drives = $C807A

;; Installs the services, for the PC's BIOS. In the segment $C800 it is the first controller, with ports from $320, and
;; in another one the second one, with ports from $324. It then resets the controller, counts the drives that are ready,
;; and returns to the BIOS.
Install = $C80BA

;; Interrupt $19: starts the first sector of a diskette, or of the first hard disk that has the mark $AA55 at the
;; sector's end. Without either it is interrupt $18's turn, and then it begins again.
BootServices = $C8268

;; The controller's interrupt: a command has ended. The DMA's channel 3 and the interrupt itself go off, and
;; <WaitForInterrupt> sees it in the controller's status.
;; Keeps: AX, DX
ControllerInterrupt = $C82C9

;; Interrupt $13 when this is the second controller. Drives below its first one are for the diskettes or for the first
;; controller.
SecondDiskServices = $C82E7

;; Interrupt $13 for drive numbers from $80 on; the others go to interrupt $40, for diskettes.
;; In: AH = the function, 0 to $16, AL = how many sectors, CH = the cylinder's low eight bits, CL = the sector, from 1,
;; with the cylinder's high bits in bits 6 and 7, DH = the head, DL = the drive, ES:BX = the memory
;; Out: AH = 0, or what went wrong, with carry = set then; for function $15 3, without carry
;; Keeps: BX, SI, DI, BP, DS, ES
DiskServices = $C8315

;; Fills the command block for the controller, and goes to the function.
;; In: AX, CX, DX = as <DiskServices> has them, SI = the controller's variables, DS = 0
;; Out: AH = 0, or what went wrong
RunFunction = $C8399

;; The routines of functions 0 to $16.
Functions = $C8443

;; Their commands for the controller. 0 stands also for a function that sends none.
Commands = $C8471

;; Functions 0 and $0D: resets the controller, recalibrates both drives, and gives it their parameters.
;; Out: AH = 0, 5 when it doesn't answer or can't recalibrate drive 0, or what <InitializeDrives> answers
ResetController = $C8488

;; Function 9: gives the controller the parameters of both drives.
;; Out: AH = 0, 7 when it doesn't take them, or $80 when it doesn't answer. When the controller ends drive 0's command
;; with an error, the answer is drive 1's all the same.
InitializeDrives = $C84C1

;; Gives the controller a drive's parameters, and puts what the services need of them into <DriveOptions>.
;; In: DriveAndHead = $20 for drive 1, or 0, SI = the controller's variables
;; Out: AH = 0, 7 when it doesn't take them, or $80 when it doesn't answer
InitializeDrive = $C84D0

;; Function $16: the same with the caller's parameters, for the formatting program.
;; In: CallerEs = the segment of the parameters, as <WholeTrackDrives> has them, CallerBx = their offset
InitializeFrom = $C859A

;; Function $15.
;; Out: AH = 3 for a hard disk, with CX:DX = its sectors, or 0 for none
ReadDriveKind = $C85A6

;; Gives the controller a byte of the parameters.
;; In: DI = its place in them, ES:BX = the parameters
;; Keeps: CX, DI
SendParameter = $C85EE

;; Gives the controller a byte. When it wants none, <InitializeDrive> ends.
;; In: AL = the byte
;; Keeps: BX, CX, DI
SendData = $C85F1

;; Takes the parameters of <PushParameters> from the stack.
;; Out: CX = 0
;; Keeps: AX, SI, DI, BP
DropParameters = $C85FD

;; Function 8.
;; Out: CH, CL = the highest cylinder and sector, DH = the highest head, DL = how many drives there are, AH = 0
ReadParameters = $C8606

;; Counts a drive's cylinders, or those of its part when it is split.
;; In: ES:BX = the parameters, CallerDx = the drive in bit 0
;; Out: CX = the cylinders
;; Keeps: AX, BX, SI, DI, BP, ES
CountCylinders = $C8643

;; Function 3. The first sector of a drive keeps the parameters that the formatting program put there.
WriteSectors = $C8681

;; Function $0A: sectors with their four bytes of error correction.
ReadLong = $C8694

;; Moves sectors of 516 bytes.
;; In: AL = the DMA's mode
MoveLong = $C8696

;; Function $0B.
WriteLong = $C869F

;; Function $0E: reads the controller's sector buffer.
ReadBuffer = $C86A3

;; Moves a sector to or from the controller's buffer.
;; In: AL = the DMA's mode
MoveBuffer = $C86A5

;; Function $0F.
WriteBuffer = $C86A9

;; Function 2.
ReadSectors = $C86AD

;; Moves as many sectors as <SectorCount> says.
;; In: AL = the DMA's mode
MoveSectors = $C86AF

;; Moves sectors of 512 bytes.
;; In: AL = the DMA's mode, DL = how many sectors
MoveData = $C86B3

;; Sets the DMA's channel 3 up, and sends the command.
;; In: AL = the DMA's mode, DL = how many sectors, DI = the bytes of a sector, ES = the memory's segment, CallerBx = its
;; offset
;; Out: AH = 0, or what went wrong, 9 when the memory crosses a boundary of 64K
StartTransfer = $C86B6

;; The functions that move no data: sends the command, and waits for its end.
;; Out: AH = 0, or what went wrong
RunCommand = $C8720

;; Waits for the end of a command.
;; Out: AH = 0, or what went wrong
WaitForInterrupt = $C8727

;; Asks the controller what went wrong.
;; Out: AH = the error, as <DiskServices> answers it, or $FF when the controller doesn't answer, AL = the length of a
;; corrected error
ReadError = $C8768

;; Function 1.
;; Out: AL = the last error, AH = 0, or $FF when the controller doesn't answer
ReadStatus = $C87E8

;; Selects the controller, and sends the six bytes of the command block.
;; In: AL = the value for the port of interrupts and DMA, bit 1 for interrupts and bit 0 for DMA
;; Out: AH = 0, or $80 when the controller doesn't take them, carry = set then
;; Keeps: BX, SI, BP
SendCommand = $C87F5

;; Reads the byte that ends a command.
;; Out: carry = set when none came or the controller stays busy after it, zero = clear when the command failed, AH = 0
;; without carry
ReadCompletion = $C8828

;; Puts the drive's parameters into the sector that is about to replace its first one, unless it is the formatting
;; program that writes it.
KeepParameters = $C884A

;; Reads a drive's parameters from its first sector, a byte at a time, and pushes them as <PushParameters> does.
;; In: DriveAndHead = $20 for drive 1, or 0
;; Out: carry = set when there are none, AL = <KindMark>'s byte otherwise, with six words on the stack
;; Keeps: BX, SI, BP
LoadParameters = $C88B1

;; Skips bytes of a sector.
;; In: CX = how many
;; Out: carry = set when the controller has no more, otherwise AL = the last one, CX = 0
;; Keeps: BX, SI, DI, BP
SkipData = $C8940

;; Reads a word of a sector.
;; Out: AX = the word, carry = set when the controller has no more
;; Keeps: BX, CX, SI, DI, BP
ReadDataWord = $C8949

;; Waits until the controller gives data, or ends the command.
;; Keeps: BX, SI, DI, BP
WaitForData = $C8958

;; Waits until the controller wants or gives a byte.
;; Out: DX = the data port, AL = the status, carry = set when it doesn't, AH = $80 then
;; Keeps: BX, CX, SI, DI, BP
WaitForRequest = $C896F

;; Checks how the drives' tracks look.
;; Out: zero = set when the drives themselves look like drives of 17 sectors a track, with bits 4 and 5 of port $322 set
;; Keeps: AX, BX, CX, DX, SI, DI, BP
CheckWholeTracks = $C8987

;; Finds a drive's parameters, and pushes them.
;; In: DriveAndHead = $20 for drive 1, or 0, SI = the controller's variables
;; Out: ES:BX = the parameters on the stack, from <AllCylinders> on. <DropParameters> takes them away.
;; Keeps: SI, BP
PushParameters = $C8993

;; Pushes a drive's parameters from a table.
;; In: ES:BX = the parameters, as <WholeTrackDrives> has them, CX = where to go on
PushTable = $C8A06

;; Checks if the services have to change addresses.
;; Out: zero = set when the BIOS shows tracks of 27 sectors as ones of 17, and changes each address
;; Keeps: AX, BX, CX, DX, SI, DI, BP
CheckChangedAddresses = $C8A25

;; Reads port $322, or $326 for the second controller. Bits 0 and 1 are drive 0's kind, 2 and 3 drive 1's. Bits 4 and 5
;; say how the tracks look: 3, 17 sectors, which the drive takes care of; 2, 27 sectors, which the BIOS shows as 17; 1,
;; 27 sectors; 0, 27 sectors, which the controller shows as 17. Bit 6 is 1 for IRQ 5, or 0 for IRQ 2, and bit 7 is 0 on
;; an AT.
;; Out: AL = the switches, DX = the port
;; Keeps: AH, BX, CX, SI, DI, BP
ReadSwitches = $C8A33

;; Finds the status port of the controller that this ROM is for.
;; Out: DX = the port of the controller's status
;; Keeps: AX, BX, CX, SI, DI, BP
GetStatusPort = $C8A42

;; Finds the port of interrupts and DMA of the controller that this ROM is for.
;; Out: DX = the port that lets the controller's interrupts and DMA through
;; Keeps: AX, BX, CX, SI, DI, BP
GetEnablePort = $C8A50

;; Changes the address in the command block from tracks of 17 sectors to those of 27.
;; Keeps: AX, SI, BP, ES
ChangeAddress = $C8A5E

;; Changes the address that <ReadError> got from tracks of 27 sectors to those of 17. The sector counts from 1 then. The
;; head's bits are added to those of the old head, which stay, so the head can be wrong.
;; Keeps: AX, BX, CX, DX, SI, BP, ES
ChangeAddressBack = $C8AC5

;; The errors of <DiskServices> for the controller's codes. First a pair for each kind: how many codes, and where they
;; begin.
ErrorCodes = $C8B39

Format = $C8B60

;; Nothing here uses these.
FormatMark = $C8B62

SkipTexts = $C8B6A

;; What <ShowProblems> says for each code, a word each.
ProblemTexts = $C8B6C

;; Asks for all it needs, formats a drive, marks the bad tracks, and starts the machine again.
RunFormat = $C8B84

;; Shows a text, waits for a key, and starts the machine again.
;; In: DX = the text's offset
ShowAndRestart = $C8C02

;; Formats the drive, marks the bad tracks, and writes the parameters into the first sector.
;; Out: carry = set when the user didn't want it, or when that sector can't be written
FormatAndMark = $C8C24

;; Asks for bad tracks until there are no more, and shows them.
AskForBadTracks = $C8C78

;; Reads a line of bad tracks into the list.
ReadBadTracks = $C8CBA

;; Reads a cylinder and a head, and puts them into the list.
;; Out: carry = set after a mistake in the line, SI = the place after the head, CX = how much of the line is left
ReadBadTrack = $C8CD8

;; Puts <NewTrack> into the list, which is in the order of the tracks, unless it is there with the same reason.
AddBadTrack = $C8D04

;; Finds the place of <NewTrack> in the list.
;; Out: DI = the first track of the list that isn't before <NewTrack>, zero = set when it is the same
FindTrack = $C8D2A

;; Goes on from a track of the list to the place of <NewTrack>.
;; In: DI = a track of the list
;; Out: DI = the next one that isn't before <NewTrack>, zero = set when it is the same
FindNextTrack = $C8D30

;; Goes on from a track until one isn't before <NewTrack>.
;; In: DI = a track of the list, or its end
;; Out: DI = the first one that isn't before <NewTrack>, zero = set when it is the same
CompareTrack = $C8D33

;; Moves the end of the list up by a track.
;; In: DI = the place for the new one
;; Keeps: DI
MakeRoom = $C8D4E

;; Shows the list of the bad tracks.
ShowBadTracks = $C8D7F

;; Shows the list, a screen at a time.
;; In: SI = the first one of the list
ShowTrackMap = $C8D93

;; Waits for a key when the screen is full.
WaitForScreen = $C8DBC

;; Shows two bad tracks in a line.
;; In: SI = the first one
;; Out: SI = the last one, or the end of the list when there was only one left
ShowTrackLine = $C8DC7

;; Nothing calls this: the same for bad sectors.
ShowSectorLine = $C8DE0

;; Shows the line up to DI.
;; In: DI = its end
ShowLine = $C8E05

;; Fills the line with blanks.
;; Out: DI = the line's start
ClearLine = $C8E16

;; Finds the next track of the list that is bad as a whole.
;; In: SI = a track
;; Out: SI = the next one, carry = set when there is one
NextBadTrack = $C8E25

;; Finds the next bad sector of the list. Only <ShowSectorLine> uses it.
;; In: SI = a track
;; Out: SI = the next one, carry = set when there is one
NextBadSector = $C8E29

;; Finds the next track of a kind.
;; In: SI = a track, AL = a bit of its first byte
;; Out: SI = the next one with that bit, carry = set when there is one
NextOfKind = $C8E2B

;; Finds a track of a kind, from this one on.
;; In: SI = a track, AL = a bit of its first byte
;; Out: SI = the track, or a later one with that bit, carry = set when there is one
CheckKind = $C8E30

;; Writes a track's cylinder and head into the line.
;; In: SI = the track, DI = the place
WriteTrackNumber = $C8E41

;; Writes why a track is bad into the line, at column 11, or 49 in its second half.
;; Keeps: SI, ES
WriteReason = $C8E57

;; Writes a number into the line without 0s in front.
;; In: AX = the number, DI = the place
;; Out: DI = the place after it
WriteNumber = $C8E81

;; Writes a digit into the line.
;; In: AL = 0 to 9, DI = the place
;; Out: DI = the next one, AL = the character
WriteDigit = $C8EAA

;; What <WriteNumber> divides by.
Divisors = $C8EB1

;; Shows a text of the ROM.
;; In: DX = the offset of a text in the ROM
ShowText = $C8EB7

;; Shows a text.
;; In: DS:DX = a text that ends with a $
ShowTextOf = $C8EB9

;; Formats the tracks of the list as bad ones.
FormatBadTracks = $C8EBE

;; Asks once more, and formats the whole drive.
;; Out: carry = set when the user didn't want it
FormatDrive = $C8F4B

;; Shows the number of an error, and starts the machine again.
;; In: BH = the error
ShowError = $C8FD8

;; Asks for the drive and the interleave.
AskForDrive = $C8FEE

;; Asks for the drive's parameters, or takes them from the table.
AskForParameters = $C906E

;; Asks for the drive's cylinders, heads and so on until there is no mistake.
AskForOwn = $C90C3

;; Copies the drive's parameters from the table.
TakeFromTable = $C90D9

;; Ends the program, with nothing done.
Quit = $C911E

;; Asks where to split the drive.
;; Out: SplitCylinders = the first part's cylinders
AskForSplit = $C912C

;; Asks if the drive is to be split, which only the first one can be, when its parameters are the user's.
;; Out: carry = set for yes
CheckSplit = $C913F

;; Says no.
;; Out: carry = clear
AnswerNo = $C915B

;; Asks for the cylinders of the parts until there is no mistake. After an empty line it asks the question of
;; <AskForSplit> again.
;; Out: SplitCylinders = the first part's cylinders
AskForPart = $C915D

;; Says yes.
;; Out: carry = set
AnswerYes = $C916A

;; Goes to a new line, and reads an answer.
;; Out: AL = its first character
WaitForAnswer = $C916C

;; Asks a question.
;; In: DX = the offset of the question
;; Out: AL = the answer's first character
Ask = $C916F

;; Asks a question for yes or no.
;; In: DX = the offset of the question
;; Out: zero = set for yes
AskYesOrNo = $C9176

;; Shows a text and reads a line.
;; In: DX = the text's offset
;; Out: SI = the line's first character, CX = its length
ReadLine = $C9180

;; Reads a drive's parameters, from <NewCylinders> on: the cylinders and the heads, and then what can be left out.
;; Out: carry = set after a mistake
ReadDriveLine = $C91A0

;; Reads the cylinders of the parts, up to two.
;; Out: carry = set after a mistake
ReadSplit = $C9203

;; Reads the letter of a drive.
;; In: AL = the character, C for the first drive
;; Out: BL = the drive, from 0
ReadDrive = $C9261

;; Reads the interleave.
;; Out: BL = the interleave, from 1 to 16, or for tracks of 27 sectors to 26
ReadInterleave = $C9287

;; Reads a cylinder that may be left out.
;; In: BX = the cylinder when there is none in the line, DH = the character's kind
;; Out: BX = the cylinder
ReadCylinderOr = $C92BA

;; Reads a cylinder.
;; Out: BX = the cylinder
ReadCylinder = $C92BF

;; Reads the number of heads, or a head.
;; Out: BL = the number
ReadHeads = $C92D9

;; Nothing calls this: reads a sector, 1 to 17.
ReadSector = $C92F6

;; Reads the length of the longest error, which may be left out.
;; In: BX = the length when there is none in the line, DH = the character's kind
;; Out: BL = the longest error that is corrected, 5 or 11 bits
ReadErrorLength = $C9309

;; Reads the step rate, which may be left out.
;; In: BX = the rate when there is none in the line, DH = the character's kind
;; Out: BL = the step rate, 0 to 7
ReadStepRate = $C9321

;; Forgets the last line's mistakes, and gets the first character.
;; In: SI = the line, CX = its length
;; Out: AL, DL, DH = as <NextCharacter> has them
StartLine = $C9334

;; Shows the mistakes of the line.
;; Out: carry = set when there are some
ShowProblems = $C9344

;; Shows a ^ below each mistake of the line.
MarkProblems = $C9354

;; Shows the text of each mistake, with a number.
ListProblems = $C9395

;; Reads a decimal number.
;; Out: BX = the number, or $7FFF for one that is too large
ReadNumber = $C93C2

;; Reads a hexadecimal number.
;; Out: BX = the number, or $7FFF for one that is too large
ReadHexadecimal = $C93F5

;; Goes on to the end of a number.
SkipNumber = $C941D

;; Skips blanks, and a comma among them.
SkipSeparator = $C9426

;; Gets the next character that isn't a blank.
;; Out: AL, DL, DH = as <NextCharacter> has them
NextNotBlank = $C9432

;; Goes on to a character that isn't a blank.
;; In: AL, DL, DH = as <NextCharacter> has them
;; Out: AL, DL, DH = the same of the first character that isn't a blank
SkipBlanks = $C9435

;; Gets the next character of the line. One that can't be there ends the reading.
;; In: SI = the place of the last one, CX = how many are left
;; Out: AL = the character as a capital, SI = its place, DH = its kind, <IS_DIGIT> and so on, DL = the digit's value, or
;; a separator itself
NextCharacter = $C943B

;; Ends the reading of the line, with this mistake.
BadCharacter = $C947B

;; Puts a mistake of a whole number into the list.
;; In: AL = its code, a place in <ProblemTexts>, NumberPlace = where the number begins
;; Keeps: SI
AddProblemOf = $C9488

;; Puts a mistake into the list.
;; In: AL = its code, a place in <ProblemTexts>, SI = the place in the line
AddProblem = $C9496

;; Shows a byte in hexadecimal.
;; In: AL = the byte
ShowByte = $C94B2

;; Shows a hexadecimal digit.
;; In: AL = the digit, in bits 0 to 3
ShowDigit = $C94BE

;; What <ReadNumber> multiplies by.
Ten = $C94CD

ConfirmText = $C94D0

TitleText = $C94F7

DriveText = $C954D

InterleaveText = $C957A

NewInterleaveText = $C9593

OwnParametersText = $C95C4

ParametersText = $C95FE

SplitText = $C97EF

PartsText = $C9827

FormattingText = $C98A2

;; Why a track is bad, for bits 0 to 3 of its first byte in the list. A text here has its length first. The user's
;; tracks are of kind 0, and this version gives no other.
Reasons = $C98B7

CorrectableText = $C98CB

BadSectorText = $C98E1

BadTrackText = $C98F7

NoIdText = $C990C

NoDataText = $C991D

ProgramText = $C9934

UncorrectableText = $C9942

UnreadableText = $C995A

UserText = $C996B

NewLineText = $C9979

SplitProblem = $C997C

DriveProblem = $C99B2

PartsProblem = $C99C4

InterleaveProblem16 = $C99E0

InterleaveProblem25 = $C9A05

StepRateProblem = $C9A2A

CharacterProblem = $C9A47

ErrorLengthProblem = $C9A5D

SectorProblem = $C9A84

CylinderProblem = $C9AA3

HeadProblem = $C9AC5

PoolProblem = $C9AE9

BadTracksText = $C9B08

TrackListText = $C9B39

MapText = $C9BC3

NoErrorsText = $C9C40

NoRoomText = $C9C7B

;; Nothing uses this.
TooManyErrorsText = $C9CC1

ScreenFullText = $C9D09

MoreText = $C9D34

WithInterleaveText = $C9D42

SuccessText = $C9D54

RestartText = $C9D68

ErrorText = $C9DC3

NothingDoneText = $C9DDE

;; Makes the sum of all bytes 0.
Checksum = $C9FFF

