; retrocore: style=strict
;
; TI-99/4A: the ROM of Myarc's DDCC-1 disk controller card, 8K in two banks
;
;; The ROM of Myarc's DDCC-1, a disk controller card for single and double density with four drives. The card shows a
;; bank of 4K at $4000-$4FFF, 2K of RAM at $5000-$57FF, and the WD1770 controller at the odd addresses from $5F01 on.
;; The output of the CRU that chooses the density chooses the bank too, so <CallBank> goes to the second bank from code
;; in registers, and a transfer in double density runs in the scratchpad, where <PadProgram> goes.
;;
;; Its devices are DSK1 to DSK4, and DSK, which finds the disk by its volume's name. It has the subprograms of TI's
;; controller (TIDISKGPL) and these CALL statements, which we found in the code:
;;
;; - `FILES` sets how many files can be open.
;; - `DIR` shows a disk's catalog.
;; - `LR` and `LLR` load and run assembly programs in the memory expansion, and `ILR` puts the loader there.
;;
;; The first bank has the files: a descriptor record for each, in the format of TI's controller (TIDISKSW). The second
;; one has the sectors, the CALL statements, and TI's loader and utilities, in `Ti99Utilities.asm`.
;;
;; The PAB is copied to <Pab>. Its bytes are:
;;
;; - +0: the operation, from <OPEN> to <GET_STATUS>.
;; - +1: the error in the first three bits, and the file's type and mode.
;; - +2: the buffer's address in VDP RAM.
;; - +4: the record's length, and +5: the number of bytes to write, or that were read.
;; - +6: the record's number, or for LOAD and SAVE the number of bytes.
;; - +8: the file's status, after STATUS, and before it the offset of the characters on the screen.
;; - +9: the name's length, and the name.
;;
;; The routines for files run in the console's workspace <GplWs>, with the caller's R13 to R15, and these registers:
;;
;; - R2: the operation in the high half, and the file's type and mode in the low.
;; - R3: the file's block, a <File> in the card's RAM.
;; - R4: the workspace's address, for the variables in the scratchpad.
;; - R10: the error for the PAB.
;; - R12: the card's CRU address.
;; - R15: the VDP's write address port.
;;
;; The routines for sectors run in <DiskWs>. A word after a `blwp` or `bl` for them is where to go for an error.
;;
;; The names are our own, from what the code does and TI's and Myarc's documents.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM.

.cpu tms9900
.org $4000

;; A jump to the next instruction, which gives the VDP time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; Goes on in the second bank: what follows runs $1000 lower than its place in the ROM.
.macro secondBank
    .logicalorg
    .logicalorg * - $1000
.endmacro

;; For `Ti99Utilities.asm`: not CorComp's version.
CORCOMP = 0

;; For `Ti99Utilities.asm`: how many outputs it clears to turn the card off: the card, the motor, the side and the
;; density.
CARD_BITS = 4

;; The scratchpad.
Pad = $8300

;; The console's workspace, for the GPL interpreter.
GplWs = $83E0
GplWsR10 = GplWs + 2 * 10
GplWsR11 = GplWs + 2 * 11

;; $60 more than a character's code is its number on TI BASIC's screen.
SCREEN_OFFSET = $60

; The VDP's ports, and from R15.
VdpReadData = $8800
VdpWriteData = $8C00
VdpWriteAddress = $8C02
VDP_READ_DATA = VdpReadData - VdpWriteAddress
VDP_WRITE_DATA = VdpWriteData - VdpWriteAddress

;; The bit of a VDP address that is to write.
VDP_WRITE = $4000

;; The card's ROM.
CARD_ROM = $4000

;; The card's CRU address.
CARD_CRU = $1100

; The WD1770's registers. A command goes to the address where the status is.
DiskCommand = $5F01
DiskTrack = $5F03
DiskSector = $5F05
DiskData = $5F07

; The controller's commands. A step takes 6 ms, or with 2 more 20 ms.
TO_TRACK_0 = $00
SEEK = $10
SEEK_20_MS = $12
READ_SECTOR = $80
WRITE_SECTOR = $A0
WRITE_TRACK = $F0

; The bits of its status, in the high half of a word.
STATUS_LOST = $0400
STATUS_CRC = $0800
STATUS_NOT_FOUND = $1000
STATUS_PROTECTED = $4000

; The card's CRU outputs.

;; Shows the card.
CARD = 0

;; An output that the card's notes only guess at. The ROM sets it when it selects a drive.
MOTOR = 1
SIDE = 2

;; Single density, and the second bank.
SINGLE_DENSITY = 3

;; The first of the four drives' outputs.
DRIVE_1 = 4

; The card's CRU inputs.
COMMAND_END = 0
BYTE_READY = 1

; Instructions that <CallBank> and <ReturnToFirstBank> run in registers.
SBO_BANK = $1D03
SBZ_BANK = $1E03
MOV_R5_R5 = $C165
B_R5 = $0455
B_R11 = $045B

; The routines of the second bank: offsets in <BankRoutines>.
CALL_DIRECTORY = 0
CALL_UTILITIES = 2
CALL_FILES = 4
CALL_BUFFERS = 6
CALL_LOAD = 8
CALL_SECTOR = 10
CALL_FORMAT = 12
CALL_LINK = 14
CALL_FIND_FILE = 16
CALL_CATALOG_HEAD = 18
CALL_CATALOG_LINE = 20
CALL_MAKE_NUMBER = 22

; The variables in the scratchpad.

;; An integer, or a number of TI BASIC, or a name for a CALL LLR.
Float = $834A

;; The drive, or a number of files.
Drive = $834C

;; Not 0 to read. Other subprograms have other uses for it.
Reading = $834D

;; The buffer's address in VDP RAM, or a name's.
Buffer = $834E

;; The error, or 0. On the way in it is a parameter of a subprogram, a word or a byte.
Result = $8350

;; The name of the file, from the PAB or a subprogram: ten characters. The next two variables are done with by then.
FileName = $8352

;; The length of the device's name.
NameLength = $8354

;; The address after the device's name in the PAB.
NameEnd = $8356

;; For <ExtendFile>, the places for clusters that are left.
ClusterRoom = $835C

;; For <ExtendFile>, the sector that would continue the last cluster, or 0.
NextInCluster = $835E

;; For <ExtendFile>, the number of sectors that the file is to have.
SectorsWanted = $8362

;; For <ExtendFile>, the cluster's place in the descriptor record.
ClusterPlace = $8364

;; The return address of <ExtendFile>.
ExtendReturn = $8366

;; The address in VDP RAM of the file's place in the index.
IndexPlace = $8368

;; The PAB's address in VDP RAM.
PabAddress = $836A

;; The address to go back to from the card.
CallerReturn = $836C

;; The last address of VDP RAM that is free.
VdpTop = $8370

;; The status of GPL.
GplStatus = $837C

;; Where <PadProgram> runs.
PadCode = $8394

;; The address of the command that <PadProgram> gives the controller, in its instruction in the scratchpad.
CommandOperand = PadCode + 22

;; Where the program for a transfer runs, up to the first registers of <GplWs>.
TransferCode = $83D0

;; R9 of <GplWs>: the sectors of a track, and after a transfer 0 for no answer.
TransferLeft = GplWs + 2 * 9

; The same from R4, when it has the address of <GplWs>.

;; TI BASIC's place in the program.
BASIC_TOKEN_POINTER = $832C - GplWs

;; TI BASIC's token.
BASIC_TOKEN = $8342 - GplWs
DRIVE = Drive - GplWs
READING = Reading - GplWs
RESULT = Result - GplWs
NAME_LENGTH = NameLength - GplWs
NAME_END = NameEnd - GplWs
VDP_TOP = VdpTop - GplWs

;; TI BASIC's token.
BasicToken = $8342

; The low halves of a workspace's registers.
R0_LOW = 1
R1_LOW = 3
R2_LOW = 5
R3_LOW = 7
R4_LOW = 9
R5_LOW = 11
R6_LOW = 13
R7_LOW = 15

; The card's RAM.

;; The workspace of the routines for sectors: R1 has the buffer's address, R3 the sector, and R9 the error for a PAB.
DiskWs = $5000
DiskWsR1 = DiskWs + 2 * 1
DiskWsR3 = DiskWs + 2 * 3
DiskWsR4 = DiskWs + 2 * 4
DiskWsR5 = DiskWs + 2 * 5
DiskWsR7 = DiskWs + 2 * 7
DiskWsR8 = DiskWs + 2 * 8
DiskWsR9 = DiskWs + 2 * 9
DiskWsR12 = DiskWs + 2 * 12

;; Bytes on their way between two places in VDP RAM, or the scratchpad's while <PadProgram> is there.
Work = $5020

;; The PAB, with what follows `DSK` from +13 on, and the name after `DSKn.` from +15 on.
Pab = $508C

;; The operation, or a subprogram's number.
Operation = Pab

;; For a record of fixed length, its number in the sector.
PartSector = $509A

;; The tries that are left for a sector.
Retries = $50AF

;; The drive, 1 to 4. The high half is 0.
FileDrive = $50B0

;; Not 0 when the volume information has changed, and in the next byte the drive that it is of, or 0.
VolumeChanged = $50B2
VolumeDrive = $50B3

;; The address of the file's sector in VDP RAM.
FileBuffer = $50B4

;; For each drive, the number of sectors, and of those of a track. 0 is not known yet.
DriveSectors = $50B6

;; For each drive, the track.
DriveTracks = $50C6

;; The block of the volume information, a <File> whose record is sector 0.
VolumeBlock = $50C8

;; The return address of <CallBank>. The volume information's block has no use for these bytes.
BankReturn = $50CA

;; Not 0 to read a sector for the disk's format only.
FindingFormat = $50CC

;; Not 0 after a sector was written: it is read again.
Verifying = $50CD

;; Not 0 when the address for a sector is in the card's RAM.
BufferInRam = $50CE

;; The number of files that can be open.
FileLimit = $50CF

;; The volume information: the name, the number of sectors, the sectors of a track.
Volume = VolumeBlock + File::NAME

;; The bits of the sectors in use, from the lowest bit of the first byte on.
VolumeBitmap = Volume + 56

;; A file's block. An open file has a drive in it.
.struct File
    ;; For records of variable length, the place in the sector after the last record.
    POSITION .byte
    ;; The drive, or 0 for a block that isn't in use.
    DRIVE .byte
    ;; The descriptor record's sector, or 0 for the catalog.
    DESCRIPTOR .word
    ;; The sector in the buffer, with <SECTOR_CHANGED> when the disk doesn't have it yet, or 0.
    SECTOR .word
    ;; For records of variable length, the number of the sector in the file.
    RECORD .word
    ;; The descriptor record, from the name on: ten characters.
    NAME .res 12
    ;; $01 for a program, $02 for INTERNAL data, $08 for a protected file and $80 for records of variable length.
    FLAGS .byte
    ;; The records of a sector.
    SECTOR_RECORDS .byte
    ;; The sectors that the file has.
    SECTORS .word
    ;; The bytes in its last sector, for a program and for records of variable length.
    END .byte
    RECORD_LENGTH .byte
    ;; The number of records, or for those of variable length the sectors in use: the low byte first.
    RECORDS .word
    ;; Not used.
    UNUSED .word 4
    ;; The clusters, three bytes each: the first sector, and the number of the last one in the file.
    CLUSTERS .res 228
.endstruct

;; The bytes of a <File>.
FILE_BLOCK = $0108

;; The changed bit of `File::SECTOR`.
SECTOR_CHANGED = $8000

; The operations of a PAB.
OPEN = 0
CLOSE = 1
READ = 2
RESTORE = 4
SAVE = 6
DELETE = 7
GET_STATUS = 9

; The mode of a PAB, in the second byte: UPDATE is 0.
MODE_RELATIVE = $01
MODE_OUTPUT = $02
MODE_INPUT = $04
MODE_INTERNAL = $08
MODE_VARIABLE = $10

; The errors of a PAB, in the high half of a word.
WRITE_PROTECTED = $2000
BAD_ATTRIBUTE = $4000
BAD_OPERATION = $6000
OUT_OF_SPACE = $8000
END_OF_FILE = $A000
DEVICE_ERROR = $C000
FILE_ERROR = $E000

;; What <FindFreeFile::FindFile> has in R2 for a file that isn't open: the end of the card's RAM.
NOT_OPEN = $5800

; The results of a subprogram.

;; A drive that doesn't answer.
NO_DRIVE = $0600

;; A sector, or a track, that isn't possible.
BAD_SECTOR = $0700

;; The result, in a byte, for a protected disk.
DISK_PROTECTED = $34

; The card's part of VDP RAM.

;; The bytes for each open file.
FILE_SPACE = 518

;; The first byte with three files.
FIRST_BUFFER = $37D8

;; The buffer of the last file.
LAST_BUFFER = $3CEF

;; The number in place of a subprogram's for `CALL DIR`.
DIRECTORY_CALL = $17

;; For <Device>, the drive of a DSK without a number.
ANY_DRIVE = $FF

; The commands in a text for <Print>.
SHOW_PROTECTION = $FA
SHOW_TYPE = $FB
END_OF_TEXT = $FC
SHOW_NAME = $FD
SHOW_NUMBER = $FE
NEW_LINE = $FF

; TI BASIC's tokens.
RIGHT_PARENTHESIS = $B6
QUOTED_STRING = $C7
UNQUOTED_STRING = $C8

; A CALL LR's PAB and its buffer, in VDP RAM.
LOADER_PAB = $1000
LOADER_BUFFER = $1100

;; In this ROM, `MakeNumber`, which can run at any address.
MakeNumberInRom = LoaderMemory + 28 + MakeNumber - GplReturn

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header:
    .byte $AA, 2
    .dbyt 0                             ; programs that run at power-up: not used
    .dbyt PowerUpItem                   ; the routines at power-up
    .dbyt $0000                         ; programs: none
    .dbyt Dsk1Item                      ; devices
    .dbyt SubprogramItems               ; subprograms
    .dbyt $0000                         ; interrupt routines: none
    .dbyt $0000                         ; not used

PowerUpItem:
    .dbyt 0, PowerUp, $0028

Dsk1Item:
    .dbyt Dsk2Item, Device::Drive1
    .byte 4, "DSK1", 9

Dsk2Item:
    .dbyt Dsk3Item, Device::Drive2
    .byte 4, "DSK2", '.'

Dsk3Item:
    .dbyt Dsk4Item, Device::Drive3
    .byte 4, "DSK3", ' '

Dsk4Item:
    .dbyt DskItem, Device::Drive4
    .byte 4, "DSK4", 7

DskItem:
    .dbyt 0, Device
    .byte 3, "DSK"

;; The bit of a file with records of variable length, where <GetStatus> has turned it to.
AtEndBit:
    .dbyt $0400

;; The start of the card's memory in VDP RAM, from its second byte: the mark, the top of the memory, the card's CRU
;; address and the number of files. The first byte is the number that stands for `CALL DIR`.
PowerUpHeader:
    .byte DIRECTORY_CALL, $AA, $3F, $FF, $11, 3

;; At power-up: clears the card's RAM, takes the files' buffers from the top of VDP RAM, and sets three files.
.proc PowerUp
    ; Without a check of the console's top: the card is to be the only one that takes VDP RAM.
    li   R4, DiskWs

    Clear:
    clr  *R4+
    ci   R4, NOT_OPEN
    jne  Clear
    li   R1, FIRST_BUFFER - 1
    mov  R1, @VdpTop

    ; Five bytes too many: ten, as for a PAB.
    inc  R1
    li   R7, PowerUpHeader + 1
    mov  R11, R9
    bl   @PutResults::Put
    movb @Device::Drive3+3, @FileLimit  ; $03
    b    *R9
.endproc

;; CALL FILES sets the number of files that can be open.
.proc Files
    li   R5, CALL_FILES
    jmp  BuffersSubprogram::Skip
.endproc

;; Subprogram $16 sets the number of files that can be open.
;;
;; In: DRIVE = the number, 1 to 9.
;; Out: RESULT = 0, or $FF for a number that isn't possible.
;; Entry: Skip = calls a routine of the second bank with the offset in R5, and returns past the word after the call
.proc BuffersSubprogram
    li   R5, CALL_BUFFERS

    Skip:
    inct R11
.endproc

;; Calls a routine of the second bank. The switch of the bank is also the density's, so it has to run in the registers.
;;
;; In: R5 = the routine, an offset in <BankRoutines>.
;; Out: R4 = the workspace's address.
;; Uses: R6, R7, R8, R9
;; Entry: Go = in another workspace
.proc CallBank
    stwp R4

    Go:
    mov  R11, @BankReturn
    li   R6, SBO_BANK
    li   R7, MOV_R5_R5
    li   R8, BankRoutines
    li   R9, B_R5
    b    R6                             ; sbo 3, mov @BankRoutines(R5), R5, b *R5
.endproc

;; Finds a block for another file. It looks for a file without a name, on no drive, which none is.
;;
;; Out: R3 = the block, or 0; FileBuffer = its buffer.
;; Entry: FindFile = finds the file that the PAB names: R2 = its block, or <NOT_OPEN> when it is not open
.proc FindFreeFile
    movb @FilesItem+4, @Pab+9           ; $05
    clr  @Pab+13

    FindFile:
    li   R5, CALL_FIND_FILE
    jmp  CallBank::Go
.endproc

;; CALL LLR runs a program that the loader has put in the memory expansion by its name, as Editor/Assembler's CALL LINK
;; does.
.proc LinkByName
    li   R5, CALL_LINK
    jmp  BuffersSubprogram::Skip
.endproc

;; CALL LR loads an object file in the memory expansion, as Editor/Assembler's CALL LOAD does.
.proc LoadByName
    li   R5, CALL_LOAD
    jmp  BuffersSubprogram::Skip
.endproc

;; CALL ILR puts the loader and Editor/Assembler's utilities in the memory expansion.
.proc LoadUtilities
    li   R5, CALL_UTILITIES
    jmp  BuffersSubprogram::Skip
.endproc

;; Subprogram $11 formats a disk.
;;
;; In: DRIVE = the drive; READING = the tracks of a side; BUFFER = 3,548 bytes in VDP RAM for single density or
;;   6,200 for double; RESULT = 1 for single density or 2 for double, and the byte after it = the sides.
;; Out: RESULT = 0, or the error; $834A = the disk's sectors.
.proc FormatSubprogram
    mov  R11, R2
    bl   @GetOperands
    li   R5, CALL_FORMAT
    mov  R2, R11
    jmp  BuffersSubprogram::Skip
.endproc

;; CALL DIR shows a disk's catalog on TI BASIC's screen.
.proc Directory
    clr  R5
    mov  R11, @CallerReturn
    movb @PowerUpHeader, @Operation     ; $17
    li   R10, ReturnDone
    bl   @CallBank

    ; It takes a file's block and buffer, but no file is open in it.
    mov  R12, @DiskWsR12
    bl   @FindFreeFile
    mov  R3, R3
    jeq  Device::NoOperation
    bl   @GetVolume
    .dbyt ReturnDone

    ; The first record is the disk's.
    bl   @ReadIndex
    b    @ReadWrite::Catalog
.endproc

;; A device's operation, as its PAB says.
;;
;; In: NAME_END = the address after the device's name in the PAB; NAME_LENGTH = the name's length.
;; Entry: Drive1, Drive2, Drive3, Drive4 = the devices DSK1 to DSK4
.proc Device
    li   R6, ANY_DRIVE << 8
    jmp  Go

    Drive1:
    li   R6, 1
    jmp  Go

    Drive2:
    li   R6, 2
    jmp  Go

    Drive3:
    li   R6, 3
    jmp  Go

    Drive4:
    li   R6, 4

    Go:
    mov  R6, @FileDrive
    stwp R4
    mov  R11, @CallerReturn
    mov  @NAME_END(R4), R1

    ; The PAB from its first byte: ten before the name.
    s    @NAME_LENGTH(R4), R1
    ai   R1, -10
    bl   @SetVdpWrite::SetVdpAddress
    li   R10, $23
    li   R6, Pab

    ReadPab:
    movb @VDP_READ_DATA(R15), *R6+
    dec  R10
    jne  ReadPab
    szcb @EndFile::File+2, @Pab+1       ; without the old error: $E0
    mov  @Operation, R0
    movb R0, R10
    cb   R10, @Dsk1Item+9               ; STATUS
    jle  Known

    NoOperation:
    b    @Scratch

    Known:
    mov  R12, @DiskWsR12
    bl   @FindFreeFile::FindFile
    mov  R1, @PabAddress
    srl  R10, 7
    mov  @Operations(R10), R5
    clr  R10
    b    *R5
.endproc

;; The routines of the operations, from OPEN to STATUS.
Operations:
    .dbyt Open
    .dbyt EndOfFile::Close
    .dbyt ReadWrite                     ; READ
    .dbyt ReadWrite                     ; WRITE
    .dbyt EndOfFile::Close
    .dbyt Open::OpenProgram
    .dbyt Open::OpenProgram             ; SAVE
    .dbyt Delete
    .dbyt Scratch                       ; SCRATCH
    .dbyt GetStatus

;; The subprograms. Those for GPL programs have a name of one byte that no one can type. The others are for TI BASIC.
SubprogramItems:
    .dbyt SubprogramItem11, SectorSubprogram, $0110

SubprogramItem11:
    .dbyt SubprogramItem12, FormatSubprogram, $0111

SubprogramItem12:
    .dbyt SubprogramItem13, NameSubprograms, $0112

SubprogramItem13:
    .dbyt SubprogramItem14, NameSubprograms, $0113

SubprogramItem14:
    .dbyt SubprogramItem15, NameSubprograms, $0114

SubprogramItem15:
    .dbyt SubprogramItem16, NameSubprograms, $0115

SubprogramItem16:
    .dbyt FilesItem, BuffersSubprogram, $0116

FilesItem:
    .dbyt DirectoryItem, Files
    .byte 5, "FILES"

DirectoryItem:
    .dbyt LoadItem, Directory
    .byte 3, "DIR"

LoadItem:
    .dbyt UtilitiesItem, LoadByName
    .byte 2, "LR", 80

UtilitiesItem:
    .dbyt LinkItem, LoadUtilities
    .byte 3, "ILR"

LinkItem:
    .dbyt 0, LinkByName
    .byte 3, "LLR"

;; Gets the operands of a subprogram for GPL.
;;
;; Out: Operation = the subprogram's number; Pab + 2 = RESULT's word; Pab + 6 = the address of the additional
;;   information's second word, after the buffer's address (RESULT's first byte has the low byte of the
;;   information's); and as <GetDrive>.
;; Uses: R10
.proc GetOperands
    mov  R11, R10
    mov  @NameEnd, R1
    dec  R1
    bl   @SetVdpWrite::SetVdpAddress
    movb @VDP_READ_DATA(R15), @Operation
    mov  @Result, R1
    mov  R1, @Pab+2

    ; $8000 is the scratchpad as well as $8300. The first word there is the address of a buffer.
    swpb R1
    movb @ExtendFile::Fail+6, R1        ; $80
    inct R1
    mov  R1, @Pab+6
    mov  R10, R11
.endproc

;; Gets the drive of a subprogram for GPL.
;;
;; In: DRIVE = the drive, 1 to 4, and in the high half another number, which it ignores.
;; Out: FileDrive = the drive. One that isn't possible ends the subprogram with the error `BAD_REQUEST`.
;; Uses: R4, R5
;; Entry: BadRequest = ends the subprogram with that error
.proc GetDrive
    movb @Drive, R5
    jeq  BadRequest
    andi R5, $0F00
    cb   R5, @Files+3                   ; 4
    jh   BadRequest
    mov  R12, @DiskWsR12
    stwp R4
    srl  R5, 8
    mov  R5, @FileDrive
    b    *R11

    BadRequest:
    movb @Dsk4Item+9, @Result           ; 7
    b    @ReturnDone
.endproc

;; Reads a file's name.
;;
;; In: R1 = its address in VDP RAM.
;; Out: FileName = the name.
;; Uses: R10, R11
.proc ReadName
    mov  R11, R10
    bl   @SetVdpWrite::SetVdpAddress
    li   R11, FileName

    Next:
    movb @VDP_READ_DATA(R15), *R11+
    ci   R11, FileName + 10
    jne  Next
    b    *R10
.endproc

;; Subprogram $10 reads or writes a sector.
;;
;; In: DRIVE = the drive; READING = 0 to write; BUFFER = 256 bytes in VDP RAM; RESULT = the sector.
;; Out: RESULT = 0, or the error; $834A = the sector.
.proc SectorSubprogram
    mov  R11, @CallerReturn
    bl   @GetDrive
    movb @ReadWrite::File+16, @Operation ; $10
    mov  @Result, @Float

    ; The volume information and the index may be in the card's RAM, changed.
    c    @Result, @WriteRecordAndEnd::NextFile+8 ; 1
    jh   Access
    bl   @GetVolume
    .dbyt WriteRecordAndEnd::Finish

    Access:
    blwp @AccessSector
    .dbyt WriteRecordAndEnd::Finish
    b    @WriteRecordAndEnd::Finish
.endproc

;; Subprograms $12 to $15: change a file's protection, rename a file, and read and write a file's sectors.
;;
;; In: DRIVE = the drive; READING = for $12 0 to end the protection, and for $14 and $15 the number of sectors, or 0 for
;;   the file's information; BUFFER = the name in VDP RAM, for $13 the new one; RESULT = for $13 the old name, and for
;;   $14 and $15 the low byte of the address of the additional information in the scratchpad.
;; Out: RESULT = 0, or the error; READING = the number of sectors.
.proc NameSubprograms
    mov  R11, @CallerReturn
    bl   @GetOperands
    bl   @GetVolume
    .dbyt EndFile::Disk
    bl   @FindFreeFile
    mov  @Buffer, R1
    clr  @Pab+4
    bl   @ReadName
    b    @FindOnDisk
.endproc

;; Reads a sector to <FileBuffer>, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR3 = the sector.
ReadBuffer:
    .dbyt DiskWs
    .dbyt AccessDisk

;; Reads a sector to a block in the card's RAM, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR1 = the block; DiskWsR3 = the sector.
ReadBlock:
    .dbyt DiskWs
    .dbyt AccessDisk::ReadToRam

;; Writes <FileBuffer> to a sector, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR3 = the sector.
WriteBuffer:
    .dbyt DiskWs
    .dbyt AccessDisk::Write

;; Writes a block in the card's RAM to a sector, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR1 = the block; DiskWsR3 = the sector.
WriteBlock:
    .dbyt DiskWs
    .dbyt AccessDisk::WriteFromRam

;; Reads or writes a sector, in the workspace <DiskWs>.
;; Entry: Write, ReadToRam, WriteFromRam = for <WriteBuffer>, <ReadBlock> and <WriteBlock>
.proc AccessDisk
    seto R0

    InVdp:
    movb @PowerUpItem, @BufferInRam     ; 0
    mov  @FileBuffer, R1
    jmp  ToGo

    Write:
    clr  R0
    andi R3, ~SECTOR_CHANGED & $FFFF
    jmp  InVdp

    ReadToRam:
    seto R0

    InRam:
    ; Not 0, as the card's CRU address is not.
    movb R12, @BufferInRam
    ai   R1, File::NAME

    ToGo:
    jmp  AccessSubprogramSector::Go

    WriteFromRam:
    clr  R0
    jmp  InRam
.endproc

;; Reads or writes the sector of subprogram $10, for `blwp`. The word after the call is where to go for an error.
AccessSector:
    .dbyt DiskWs
    .dbyt AccessSubprogramSector

.proc AccessSubprogramSector
    clr  R0
    movb R0, @BufferInRam
    movb @Reading, R0
    mov  @Buffer, R1
    andi R1, $3FFF
    mov  @Result, R3

    Go:
    li   R5, CALL_SECTOR
    bl   @CallBank::Go
    movb R9, R9
    jeq  Good
    mov  *R14, R14
    rtwp

    Good:
    inct R14
    rtwp
.endproc

;; Finds a file in the index of the names, by halves.
;;
;; In: R8 = the index in VDP RAM; R3 = a block for descriptor records; FileName = the name.
;; Out: equal = found; DiskWsR3 = the descriptor's sector; R1 = the place in the index, or where it would be.
;; Uses: R5, R6, R7, R8, R9, R10
.proc FindName
    mov  R11, R10

    ; R8 and R9 are the ends of the part that is left. Seven steps are enough for 127 files.
    li   R9, 254
    a    R8, R9
    li   R7, 7

    Next:
    mov  R8, R1
    a    R9, R1
    dect R1
    srl  R1, 2
    sla  R1, 1
    inc  R1
    bl   @SetVdpWrite::SetVdpAddress
    movb @VDP_READ_DATA(R15), @DiskWsR3
    nop
    movb @VDP_READ_DATA(R15), @DiskWsR3+1
    mov  @DiskWsR3, R5
    jeq  Before
    mov  R3, R6
    ai   R6, File::NAME
    mov  R3, @DiskWsR1
    blwp @ReadBlock
    .dbyt EndFile::Disk

    ; A word of the name at a time.
    li   R5, FileName

    Compare:
    c    *R5+, *R6+
    jh   After
    jl   Before
    ci   R5, FileName + 10
    jne  Compare
    b    *R10

    Before:
    mov  R1, R9
    dec  R7
    jne  Next
    jmp  Return

    After:
    mov  R1, R8
    dec  R7
    jne  Next
    inct R1

    Return:
    mov  R1, R1
    b    *R10
.endproc

;; Takes a free sector: the first from one on, or from the disk's start.
;;
;; In: R0 = the sector to look at first. The word after the call is where to go when the disk is full.
;; Out: R0 = the sector; without one R10 = <OUT_OF_SPACE>.
;; Uses: R5, R6, R7, R8, R9, R10
.proc AllocateSector
    mov  R11, R10
    bl   @GetVolume
    .dbyt EndFile::Disk
    c    R0, @Volume+10
    jl   Start

    FromStart:
    clr  R0

    Start:
    mov  R0, R6
    mov  R0, R7
    srl  R7, 3
    ai   R7, VolumeBitmap

    NextByte:
    ; A byte at a time, and then the bit.
    cb   *R7, @CreateFile::Program+11   ; $FF
    jeq  Full
    movb *R7, R8
    mov  R0, R5
    li   R9, $0100
    andi R0, 7
    jeq  First
    sla  R9, 0

    First:
    czc  R8, R9
    jne  NotFirst
    mov  R5, R0

    Take:
    ab   R9, *R7
    inct R10
    movb @CreateFile::Program+11, @VolumeChanged ; $FF
    b    *R10

    NotFirst:
    andi R5, $FFF8
    li   R9, $0100

    NextBit:
    mov  R5, R0
    czc  R8, R9
    jeq  Take
    sla  R9, 1
    inc  R5
    c    R5, @Volume+10
    jl   NextBit

    AtEnd:
    mov  R6, R0
    jne  FromStart
    mov  *R10, R11
    li   R10, OUT_OF_SPACE
    b    *R11

    Full:
    srl  R0, 3
    inc  R0
    sla  R0, 3
    inc  R7
    c    R0, @Volume+10
    jl   NextByte
    jmp  AtEnd
.endproc

;; Gets the volume information of the drive in <FileDrive>, and writes that of another drive back when it has changed.
;;
;; The word after the call is where to go for an error.
;; Uses: R5
;; Entry: Failed = goes there, with no volume information
.proc GetVolume
    li   R5, VolumeBlock
    mov  R5, @DiskWsR1
    movb @VolumeDrive, R5
    jeq  Read
    cb   @FileDrive+1, R5
    jeq  Good

    ; It has changed: to the drive it is from.
    movb @VolumeChanged, R5
    jeq  Read
    movb @FileDrive+1, R5
    movb @VolumeDrive, @FileDrive+1
    clr  @DiskWsR3
    blwp @WriteBlock
    .dbyt Continue

    Continue:
    nop
    movb R5, @FileDrive+1

    Read:
    ; This is now that drive's, and has not changed.
    mov  @FileDrive, @VolumeChanged
    li   R5, VolumeBlock
    mov  R5, @DiskWsR1
    clr  @DiskWsR3
    blwp @ReadBlock
    .dbyt Failed

    Good:
    inct R11
    b    *R11

    Failed:
    clr  @VolumeChanged
    mov  *R11, R11
    b    *R11
.endproc

;; Sets the VDP to an address, plus the word after the call.
;; Entry: SetVdpAddress = only the address
;;
;; In: R1 = the address.
;; Out: R1 = the sum.
.proc SetVdpWrite
    a    *R11+, R1

    SetVdpAddress:
    swpb R1
    movb R1, @VdpWriteAddress
    swpb R1
    movb R1, @VdpWriteAddress
    b    *R11
.endproc

;; Finds a sector of a file, and gives the file sectors up to it when it has fewer.
;;
;; In: R3 = the file's block; R5 = the sector's number in the file, from 1. The word after the call is where to go when
;;   the disk is full.
;; Out: R1 = the sector on the disk; when the disk is full R10 = <OUT_OF_SPACE>.
;; Uses: R0, R2, R5, R6, R7, R8, R9, R10
.proc ExtendFile
    mov  R11, @ExtendReturn
    mov  R5, @SectorsWanted
    jeq  Return
    clr  @NextInCluster

    ; A new file's data starts at sector 32 or after it, if there is room.
    li   R0, 32
    mov  @Delete::DeleteContents+2, @ClusterRoom ; 76
    seto R8
    dec  R5
    mov  R3, R9
    ai   R9, File::CLUSTERS

    ; Is it in one of the clusters?
    bl   @GetCluster
    mov  R1, R1
    jeq  NextSector

    NextCluster:
    c    R2, R5
    jhe  Found
    dec  @ClusterRoom
    jne  GoOn

    Fail:
    mov  @ExtendReturn, R11
    li   R10, OUT_OF_SPACE
    mov  *R11, R11
    b    *R11

    GoOn:
    mov  R8, R7
    mov  R2, R8
    mov  R1, R0
    bl   @GetCluster
    mov  R1, R1
    jne  NextCluster

    ; The sector after the last cluster continues it when it is free.
    a    R8, R0
    s    R7, R0

    Allocate:
    mov  R0, @NextInCluster

    NextSector:
    mov  R9, @ClusterPlace
    bl   @AllocateSector
    .dbyt Fail
    mov  @ClusterPlace, R9
    ai   R9, -3

    ; The sector goes on from the last cluster.
    mov  R0, R1
    c    R0, @NextInCluster
    jne  NewCluster
    ai   R9, -3
    inc  @ClusterRoom
    bl   @GetCluster
    ai   R9, -3

    NewCluster:
    mov  @File::SECTORS(R3), R2
    inc  @File::SECTORS(R3)
    movb @R1_LOW(R4), *R9+
    sla  R2, 4
    ab   @R2_LOW(R4), R1
    movb R1, *R9+
    movb R2, *R9+
    ai   R9, 3
    mov  R0, R1
    inc  R0
    c    @File::SECTORS(R3), @SectorsWanted
    jeq  Return
    dec  @ClusterRoom
    jne  Allocate
    jmp  Fail

    Found:
    a    R5, R1
    s    R8, R1
    dec  R1

    Return:
    mov  @ExtendReturn, R11
    inct R11
    b    *R11
.endproc

;; Gets a cluster of a file.
;;
;; In: R9 = its three bytes; R4 = the workspace.
;; Out: R1 = its first sector, or 0 at the end; R2 = the number of its last sector in the file; R9 = the next one.
.proc GetCluster
    ; The low byte of the sector, then its four high bits and the low four of the number, and then the high eight.
    movb *R9+, @R1_LOW(R4)
    movb *R9, R1
    andi R1, $0FFF
    movb *R9+, @R2_LOW(R4)
    movb *R9+, R2
    srl  R2, 4
    b    *R11
.endproc

;; OPEN, for the drive in <FileDrive>, or for DSK the disk with the name that follows.
;; Entry: OpenProgram = for LOAD and SAVE
;; Entry: OpenNew = when the file is not open
;; Entry: BadAttribute = ends with that error
.proc Open
    ; A record of variable length has at most 254 bytes.
    cb   @CreateFile::Program+11, @Pab+4 ; $FF
    jne  OpenProgram
    mov  @Operation, R6
    sla  R6, 12
    joc  BadAttribute

    OpenProgram:
    ci   R2, NOT_OPEN
    jeq  OpenNew

    FileError:
    b    @EndFile::File

    OpenNew:
    mov  R3, R3
    jne  HasBlock
    b    @EndFile::Full

    HasBlock:
    ; APPEND is for records of variable length.
    mov  @Operation, R6
    coc  @BuffersSubprogram+2, R6       ; $0006
    jne  GoodMode
    sla  R6, 12
    joc  GoodMode

    BadAttribute:
    b    @EndFile::BadAttribute

    GoodMode:
    li   R5, 4
    mov  R3, R6

    ClearHead:
    clr  *R6+
    dec  R5
    jne  ClearHead

    ; R6 is the name after the device, and R0 its length and one.
    movb @Pab+9, R0
    srl  R0, 8
    li   R6, Pab + 11
    a    @NAME_LENGTH(R4), R6
    s    @NAME_LENGTH(R4), R0
    jle  BadAttribute

    ; With DSK the drive isn't known yet.
    movb @FileDrive, R2
    jne  GetName
    bl   @GetVolume
    .dbyt EndFile::Disk

    GetName:
    ; Up to a period, or the end.
    li   R2, FileName

    Blank:
    movb @Dsk3Item+9, *R2+              ; ' '
    ci   R2, FileName + 10
    jne  Blank
    li   R2, FileName

    NextCharacter:
    dec  R0
    jeq  NameEnds
    cb   *R6, @Dsk3Item+9               ; ' '
    jeq  BadAttribute
    cb   *R6, @Dsk2Item+9               ; '.'
    jeq  VolumeName

    ; An earlier OPEN has put the drive's number after the volume's name.
    cb   *R6, @ExtendFile::Fail+6       ; $80
    jh   VolumeName
    ci   R2, FileName + 10
    jeq  BadAttribute
    movb *R6+, *R2+
    jmp  NextCharacter

    VolumeName:
    ci   R2, FileName
    jeq  BadAttribute
    movb @FileDrive, R5
    jeq  BadAttribute

    ; Looks at the disks in the drives.
    clr  R7

    NextDrive:
    inc  R7
    mov  R7, @FileDrive
    ci   R7, 5
    jeq  FileError
    bl   @GetVolume
    .dbyt NextDrive
    li   R2, FileName
    li   R5, Volume

    CompareVolume:
    c    *R5+, *R2+
    jne  NextDrive
    ci   R2, FileName + 10
    jne  CompareVolume

    ; The drive's number goes into the PAB, so that the next operation finds the file.
    sla  R7, 8
    ai   R7, $8000
    movb R7, *R6+
    bl   @PutResults
    movb @Pab+9, R2
    srl  R2, 8
    bl   @PutResults::Next
    jmp  GetName

    NameEnds:
    movb @FileDrive, R5
    jne  BadAttribute
    ci   R2, FileName
    jne  FindOnDisk

    ; Without a name it is the catalog, a file of records of fixed length with INTERNAL data for INPUT.
    mov  @Operation, R5
    andi R5, ~MODE_RELATIVE & $FFFF
    ci   R5, MODE_INTERNAL | MODE_INPUT
    jne  BadAttribute
    li   R6, 38 << 8
    movb @Pab+4, R5
    jne  CheckLength
    movb R6, @Pab+4

    CheckLength:
    cb   @Pab+4, R6
    jne  BadAttribute
    bl   @ReadIndex
    mov  @FileDrive, *R3+
    clr  *R3+
    jmp  FindOnDisk::ToExit
.endproc

;; Reads the index of the names to <FileBuffer>. Record 0 is next.
.proc ReadIndex
    mov  @WriteRecordAndEnd::NextFile+8, @DiskWsR3 ; 1
    blwp @ReadBuffer
    .dbyt EndFile::Disk
    clr  @Pab+6
    b    *R11
.endproc

;; Finds the file with the name in <FileName> on the disk, and goes on with the operation.
;; Entry: SearchIndex = with the index in <FileBuffer>
.proc FindOnDisk
    mov  @WriteRecordAndEnd::NextFile+8, @DiskWsR3 ; 1
    blwp @ReadBuffer
    .dbyt EndFile::Disk

    SearchIndex:
    mov  @FileBuffer, R8
    bl   @FindName
    jne  NotFound
    b    @Found

    NotFound:
    ; The file is not on the disk.
    mov  R1, @IndexPlace
    mov  @Operation, R5
    coc  @ReadWrite::File+16, R5        ; $1000
    jne  NotSubprogram
    cb   R5, @SubprogramItem13+5        ; $13
    jne  NotRename

    ; The new name must not be there, but the old one must. The first search is for the new one.
    mov  @Pab+4, R5
    jne  ToFileError
    seto @Pab+4
    mov  R1, @Pab+6
    mov  @Pab+2, R1
    bl   @ReadName
    jmp  SearchIndex

    NotRename:
    cb   R5, @SubprogramItem15+5        ; $15
    jne  ToFileError
    movb @Reading, R7
    jeq  CreateFile
    b    @GetDrive::BadRequest

    NotSubprogram:
    cb   R5, @BuffersSubprogram+3       ; SAVE
    jeq  CreateFile
    movb R5, R5
    jeq  OpenMissing
    cb   R5, @Dsk1Item+9                ; STATUS
    jne  NotStatus

    ; STATUS shows that there is no file.
    movb @ExtendFile::Fail+6, @Pab+8    ; $80

    ToExit:
    b    @WriteRecordAndEnd::Finish

    NotStatus:
    cb   R5, @ExtendFile::NewCluster+17 ; LOAD
    jne  ToExit

    ToFileError:
    b    @EndFile::File

    OpenMissing:
    coc  @Files+2, R5                   ; MODE_INPUT
    jne  CreateFile
    coc  @LoadUtilities+2, R5           ; MODE_OUTPUT
    jne  ToFileError
.endproc

;; Makes a file: its place in the index, its descriptor record, and the sectors that SAVE, OPEN and subprogram $15 need.
;;
;; In: IndexPlace = the place in the index; R3 = the block.
;; Entry: MakeRecord = with the descriptor record's sector in R0
.proc CreateFile
    li   R10, OUT_OF_SPACE

    ; The last place of the index must be free.
    mov  @FileBuffer, R1
    ai   R1, 252
    bl   @SetVdpWrite::SetVdpAddress
    movb @VDP_READ_DATA(R15), R6
    jne  ToFail
    movb @VDP_READ_DATA(R15), R6
    jne  ToFail
    clr  R0
    bl   @AllocateSector
    .dbyt EndFile::Full

    ; The index with the new file in its place goes to the block, and to the disk.
    li   R5, 127
    mov  @FileBuffer, R1
    bl   @SetVdpWrite::SetVdpAddress
    mov  R3, R6
    ai   R6, File::NAME

    NextPlace:
    c    R1, @IndexPlace
    jne  NotHere
    mov  R0, *R6+

    NotHere:
    movb @VDP_READ_DATA(R15), *R6+
    inct R1
    movb @VDP_READ_DATA(R15), *R6+
    dec  R5
    jne  NextPlace
    mov  R3, @DiskWsR1
    mov  @WriteRecordAndEnd::NextFile+8, @DiskWsR3 ; 1
    blwp @WriteBlock
    .dbyt EndFile::Disk

    MakeRecord:
    ; The block of the file, whose descriptor record is empty but for the name.
    mov  R3, R5
    mov  @FileDrive, *R5+
    mov  R0, *R5+
    clr  *R5+
    clr  *R5+
    li   R6, FileName

    CopyName:
    mov  *R6+, *R5+
    ci   R6, FileName + 10
    jne  CopyName
    clr  *R5+
    li   R2, 122
    mov  R5, R6

    ClearRest:
    clr  *R5+
    dec  R2
    jne  ClearRest
    mov  @Operation, R2
    cb   R2, @BuffersSubprogram+3       ; SAVE
    jeq  Program
    b    @MakeOpened

    ToFail:
    b    @EndFile

    Program:
    ; A program has only the number of bytes in its last sector.
    mov  @AllocateSector::NextByte+12, *R6+ ; $01 << 8
    mov  @Pab+6, R5
    ai   R5, 255
    inct R6
    srl  R5, 8
    jeq  Written
    movb @Pab+7, *R6
    bl   @ExtendFile
    .dbyt DataError::WithError
    mov  @File::SECTORS(R3), R5
    bl   @StartSectors

    WriteSector:
    blwp @WriteBuffer
    .dbyt DataError
    dec  R5
    jeq  Written
    bl   @NextSector
    jmp  WriteSector

    Written:
    clr  *R3
    b    @MakeOpened::Finish
.endproc

;; Starts to go through a file's sectors and a buffer.
;;
;; In: R3 = the file's block; Pab + 2 = the buffer.
;; Out: DiskWsR3 = R1 = the first sector; FileBuffer = R6 = the buffer; R8 = 0; R2 = the last of the cluster.
;; Uses: R9, R10
.proc StartSectors
    mov  R11, R10
    seto R8
    mov  R3, R9
    ai   R9, File::CLUSTERS
    mov  @Pab+2, R6
    jmp  NextSector::NextCluster
.endproc

;; Goes to the next sector of the file, and the next 256 bytes of the buffer.
;;
;; In: R1 = the sector; R2 = the number of the cluster's last sector; R6 = the buffer; R8 = the sector's number.
;; Out: DiskWsR3 = R1 = the sector; FileBuffer = R6 = the buffer; R8 = its number in the file.
;; Uses: R9, R10
.proc NextSector
    mov  R11, R10
    ai   R6, 256
    inc  R1
    c    R2, R8
    jne  Ready

    NextCluster:
    bl   @GetCluster

    Ready:
    mov  R6, @FileBuffer
    inc  R8
    mov  R1, @DiskWsR3
    b    *R10
.endproc

;; Reads a file's sectors, for subprograms $14 and $15 and LOAD.
;;
;; In: R5 = the number of sectors, in the high half. For LOAD the fourth word of <Pab> has the most bytes to
;;   read instead.
;; Entry: Load = LOAD
.proc ReadSectors
    srl  R5, 8
    bl   @StartSectors

    ; The additional information: the buffer's address, and the first sector's number.
    mov  @Pab+6, R7
    mov  *R7, R0
    jeq  AtFirst
    c    R0, @File::SECTORS(R3)
    jhe  None

    Skip:
    bl   @NextSector
    dec  R0
    jne  Skip

    AtFirst:
    dect R7

    ; The buffer is before that number.
    mov  *R7, @FileBuffer
    mov  *R7, R6
    cb   @Operation, @SubprogramItem15+5 ; $15
    jeq  CreateFile::WriteSector
    sla  R5, 8
    jmp  Next

    Load:
    mov  @File::FLAGS(R3), R2
    sla  R2, 8
    joc  IsProgram                      ; PROGRAM
    b    @EndFile::File

    IsProgram:
    ; The size: whole sectors, and the bytes in the last.
    movb @File::SECTORS + 1(R3), R5
    movb @File::END(R3), @R5_LOW(R4)
    jeq  CheckSize
    ai   R5, -$100

    CheckSize:
    c    R5, @Pab+6
    jle  HasRoom
    b    @EndFile::Full

    HasRoom:
    mov  R5, R5
    jeq  Done
    bl   @StartSectors

    Next:
    movb R5, R5
    jeq  LastPart
    mov  R1, R1
    jeq  Done
    blwp @ReadBuffer
    .dbyt EndFile::Disk
    inc  R0
    ai   R5, -256
    jeq  Done
    bl   @NextSector
    jmp  Next

    LastPart:
    ; The last bytes go by the block, as the buffer may end after them.
    mov  R3, @DiskWsR1
    blwp @ReadBlock
    .dbyt EndFile::Disk
    mov  R6, R1
    bl   @SetVdpWrite
    .dbyt VDP_WRITE
    mov  R3, R6
    ai   R6, File::NAME

    CopyByte:
    movb *R6+, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  CopyByte

    None:
    clr  R0

    Done:
    sla  R0, 8
    movb R0, @Reading
    b    @WriteRecordAndEnd::End
.endproc

;; DELETE.
;; Entry: DeleteContents = deletes the file in the block. What isn't DELETE makes it again.
;; Entry: MoveInIndex = writes the index without the file, or for RENAME with its new place
.proc Delete
    ci   R2, NOT_OPEN
    jne  IsOpen
    b    @Open::OpenNew

    IsOpen:
    ; Here $10 is what stops it, and not $08, the bit of a protected file.
    movb @File::FLAGS(R3), R1
    coc  @ReadWrite::File+16, R1        ; $10 << 8
    jne  NotProtected
    li   R10, WRITE_PROTECTED
    b    @EndFile::SetResult

    NotProtected:
    bl   @GetVolume
    .dbyt EndFile::Disk

    DeleteContents:
    li   R6, 76
    mov  R3, R9
    ai   R9, File::CLUSTERS
    seto R5

    NextCluster:
    bl   @GetCluster
    mov  R1, R7
    jeq  FreeRecord

    FreeNext:
    mov  R7, R1
    bl   @FreeSector
    inc  R7
    inc  R5
    c    R5, R2
    jne  FreeNext
    dec  R6
    jne  NextCluster

    FreeRecord:
    mov  @File::DESCRIPTOR(R3), R0
    cb   @Operation, @Dsk4Item+9        ; DELETE
    jeq  FreeIt

    ; The new file takes the old one's descriptor record.
    b    @CreateFile::MakeRecord

    FreeIt:
    mov  R0, R1
    bl   @FreeSector
    mov  @WriteRecordAndEnd::NextFile+8, @DiskWsR3 ; 1
    blwp @ReadBuffer
    .dbyt EndFile::Disk
    clr  @Pab+6
    clr  @File::CLUSTERS + 226(R3)

    MoveInIndex:
    ; Copies the index to the block, with the file at its new place and not at the old.
    mov  @FileBuffer, R1
    bl   @SetVdpWrite::SetVdpAddress
    li   R6, 128
    mov  R3, R5
    ai   R5, File::NAME

    NextPlace:
    c    R1, @Pab+6
    jne  NotNew
    mov  @File::DESCRIPTOR(R3), *R5+

    NotNew:
    movb @VDP_READ_DATA(R15), *R5+
    nop
    movb @VDP_READ_DATA(R15), *R5
    dec  R5
    c    *R5, @File::DESCRIPTOR(R3)
    jeq  Keep
    inct R5

    Keep:
    inct R1
    dec  R6
    jne  NextPlace

    ; The block goes to sector 1.
    mov  @WriteRecordAndEnd::NextFile+8, @File::DESCRIPTOR(R3) ; 1
    b    @WriteRecordAndEnd
.endproc

;; Gives a sector back.
;;
;; In: R1 = the sector.
;; Out: VolumeChanged = $01, as the volume information has changed.
;; Uses: R0, R1, R8, R10
.proc FreeSector
    mov  R1, R0
    srl  R1, 3
    ai   R1, VolumeBitmap
    li   R10, $0100
    movb R10, @VolumeChanged
    andi R0, 7
    jeq  First
    sla  R10, 0

    First:
    movb *R1, R8
    szc  R10, R8
    movb R8, *R1
    b    *R11
.endproc

;; Gives a file's flags for the PAB's.
;;
;; In: R2 = <Operation>; R8 = 256, the bytes in a sector; R9 = the record's length.
;; Out: R5 = the flags; R8 = 255 for records of variable length; R9 = the length, with its byte for those records.
.proc GetFlags
    clr  R5
    coc  @ReadWrite::NextWord+4, R2     ; VARIABLE
    jne  Fixed
    ai   R5, $8000
    inc  R9
    dec  R8

    Fixed:
    coc  @LoadByName+2, R2              ; INTERNAL
    jne  Return
    ai   R5, $0200

    Return:
    b    *R11
.endproc

;; Makes the file that OPEN or subprogram $15 creates.
;; Entry: Finish = writes the descriptor record
;;
;; In: R2 = <Operation>; R3 = the block; R6 = the place of the flags in it.
.proc MakeOpened
    movb R2, R2
    jeq  ByOpen

    ; Subprogram $15 gives them.
    mov  R3, R7
    ai   R7, File::FLAGS
    mov  @Pab+6, R6
    mov  *R6+, R5
    mov  *R6+, *R7+
    inct R7
    mov  *R6+, *R7+
    mov  *R6+, *R7+
    bl   @ExtendFile
    .dbyt DataError::WithError
    clr  *R3
    jmp  Finish

    ByOpen:
    movb @Pab+4, R9
    jne  HasLength
    movb @LoadItem+7, @Pab+4            ; 80
    jmp  MakeOpened

    HasLength:
    srl  R9, 8
    clr  R7
    li   R8, $0100
    bl   @GetFlags
    movb R5, *R6+
    div  R9, R7
    sla  R7, 8
    movb R7, *R6+
    ai   R6, 3
    movb @Pab+4, *R6+

    ; The PAB has the number of records that the file is to have room for.
    movb @File::SECTOR_RECORDS(R3), R10
    srl  R10, 8
    mov  @Pab+6, R6
    clr  R5
    div  R10, R5
    mov  R6, R6
    jeq  Extend
    inc  R5

    Extend:
    bl   @ExtendFile
    .dbyt DataError::WithError
    clr  @Pab+6

    Finish:
    mov  @File::DESCRIPTOR(R3), @DiskWsR3
    mov  R3, @DiskWsR1
    blwp @WriteBlock
    .dbyt EndFile::Disk
    jmp  Found::ToExit
.endproc

;; Goes on with the operation on a file that is on the disk.
;; Entry: Open = goes on when the file is not for a subprogram, or subprogram $15 creates it again
.proc Found
    mov  @DiskWsR3, @File::DESCRIPTOR(R3)
    mov  @Operation, R2
    coc  @ReadWrite::File+16, R2        ; $1000
    jne  Open
    cb   R2, @SubprogramItem12+5        ; $12
    jne  NotProtect
    movb @File::FLAGS(R3), R5
    movb @Reading, R6
    jne  Protect
    andi R5, $F700
    jmp  SetFlags

    Protect:
    ori  R5, $0800

    SetFlags:
    movb R5, @File::FLAGS(R3)
    b    @MakeOpened::Finish

    NotProtect:
    cb   R2, @SubprogramItem13+5        ; $13
    jne  NotRename

    ; There is a file with the new name.
    mov  @Pab+4, R5
    jne  Rename
    b    @EndFile::File

    Rename:
    mov  @Buffer, R1
    bl   @SetVdpWrite::SetVdpAddress
    mov  R3, R5
    ai   R5, File::NAME
    li   R1, 10

    CopyName:
    movb @VDP_READ_DATA(R15), *R5+
    dec  R1
    jne  CopyName
    bl   @WriteRecord::WriteSector
    b    @Delete::MoveInIndex

    NotRename:
    cb   R2, @SubprogramItem14+5        ; $14
    jne  NotRead
    movb @Reading, R5
    jne  Sectors

    ; The additional information of subprogram $14.
    mov  @Pab+6, R7
    mov  R3, R5
    ai   R5, File::SECTORS

    ; The sectors, the flags and records of a sector, the bytes in the last sector and a record's length, and the
    ; number of records.
    mov  *R5+, *R7+
    mov  @-4(R5), *R7+
    mov  *R5+, *R7+
    mov  *R5+, *R7+
    movb @PowerUpItem, @Result          ; 0
    clr  *R3

    ToExit:
    b    @WriteRecordAndEnd::Finish

    NotRead:
    movb @Reading, R5
    jeq  Open

    Sectors:
    b    @ReadSectors

    Open:
    clr  R1
    movb @File::FLAGS(R3), R1
    cb   R2, @Dsk1Item+9                ; STATUS
    jne  NotStatus

    ; $08 goes to $40, $02 to $10, $01 to $08 and $80 to $04, as STATUS has them.
    src  R1, 13
    ab   @R1_LOW(R4), R1
    movb R1, @Pab+8
    jmp  ToExit

    NotStatus:
    mov  R1, R5
    andi R1, $0800
    jeq  Allowed

    ; A protected file can only be read.
    cb   R2, @ExtendFile::NewCluster+17 ; LOAD
    jeq  Allowed
    movb R2, R2
    jne  Protected
    coc  @Files+2, R2                   ; MODE_INPUT
    jne  Protected
    czc  @LoadUtilities+2, R2           ; MODE_OUTPUT
    jeq  Allowed

    Protected:
    li   R10, WRITE_PROTECTED

    ToFail:
    b    @EndFile

    Allowed:
    cb   R2, @Dsk4Item+9                ; DELETE
    jne  NotDelete

    ToDelete:
    b    @Delete::DeleteContents

    NotDelete:
    cb   R2, @BuffersSubprogram+3       ; SAVE
    jeq  ToDelete
    cb   R2, @ExtendFile::NewCluster+17 ; LOAD
    jne  NotLoad
    b    @ReadSectors::Load

    NotLoad:
    movb R2, R2
    jne  ToDelete

    ; OUTPUT makes the file again.
    coc  @LoadUtilities+2, R2           ; MODE_OUTPUT
    jne  KeepFile
    czc  @Files+2, R2                   ; MODE_INPUT
    jeq  ToDelete

    KeepFile:
    li   R10, BAD_ATTRIBUTE
    mov  R5, R1

    ; A program has no records.
    sla  R5, 8
    joc  ToFail
    bl   @GetFlags
    andi R1, $8200
    cb   R5, R1
    jne  ToFail
    movb @Pab+4, R6
    jne  CheckLength
    movb @File::RECORD_LENGTH(R3), @Pab+4

    CheckLength:
    cb   @Pab+4, @File::RECORD_LENGTH(R3)
    jne  ToFail

    ; The block is this drive's, with the first place in the sector.
    mov  @FileDrive, *R3
    coc  @BuffersSubprogram+2, R2       ; $0006
    jne  ToFinish

    ; APPEND goes on after the last record.
    mov  @File::RECORDS(R3), R5
    swpb R5
    b    @GetStatus::Append

    Append:
    bl   @ExtendFile
    .dbyt EndFile::File
    bl   @ReadDataSector
    movb @File::END(R3), *R3

    ToFinish:
    jmp  ToExit

    NotOpen:
    jmp  ToFail
.endproc

;; Copies bytes of the file's sector to the PAB's buffer, by the card's RAM.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes.
;; Uses: R0, R1, R2, R5, R7, R8, R10
;; Entry: Copy = from the address in R2 to that in R0, with the return address in R10
;; Entry: Write = writes the bytes from <Work> to R8 first
.proc CopyToBuffer
    ; As many as there is room for at a time.
    mov  @Pab+2, R0
    a    @FileBuffer, R2

    Go:
    mov  R11, R10

    Copy:
    mov  R5, R5
    jne  Part
    b    *R10

    Part:
    li   R8, Work
    mov  R2, R1
    bl   @SetVdpWrite::SetVdpAddress

    NextRead:
    movb @VDP_READ_DATA(R15), *R8+
    inc  R2
    dec  R5
    jeq  Write
    ci   R8, Pab
    jne  NextRead

    Write:
    mov  R0, R1
    bl   @SetVdpWrite
    .dbyt VDP_WRITE
    li   R7, Work

    NextWrite:
    movb *R7+, @VDP_WRITE_DATA(R15)
    inc  R0
    c    R8, R7
    jne  NextWrite
    jmp  Copy
.endproc

;; Copies bytes from the PAB's buffer to the file's sector.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes.
;; Uses: R0, R1, R2, R5, R7, R8, R10
.proc CopyFromBuffer
    a    @FileBuffer, R2
    mov  R2, R0
    mov  @Pab+2, R2
    jmp  CopyToBuffer::Go
.endproc

;; Copies a record from the PAB's buffer to the file's sector, with its length before it.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes; Work = the length.
;; Uses: R0, R1, R2, R5, R7, R8, R10
.proc CopyRecord
    a    @FileBuffer, R2
    mov  R2, R0
    mov  @Pab+2, R2
    mov  R11, R10
    li   R8, Work + 1
    jmp  CopyToBuffer::Write
.endproc

;; READ and WRITE.
;; Entry: Catalog = a record of the catalog, a file without a name: R3 = the block
;; Entry: End = for a file's end
;; Entry: ToFinish = ends with the next record's number
;; Entry: Done = ends
.proc ReadWrite
    li   R10, FILE_ERROR
    ci   R2, NOT_OPEN
    jeq  Found::NotOpen

    ; The number of records is low byte first in the descriptor record.
    mov  @File::RECORDS(R3), R5
    swpb R5
    mov  @Operation, R2
    coc  @NextWord+4, R2                ; MODE_VARIABLE
    jne  FixedLength
    b    @ReadWriteVariable

    FixedLength:
    ; A record of fixed length is as long as the PAB says.
    movb @Pab+4, @Pab+5

    ; The catalog has no descriptor record.
    mov  @File::DESCRIPTOR(R3), R1
    jeq  Catalog
    b    @ReadWriteFixed

    Catalog:
    ; Record 0 is the disk's, and the next 127 are the files'.
    mov  @Pab+6, R1
    jeq  ReadRecord
    ci   R1, 127
    jle  File
    cb   @Operation, @Header+1          ; READ
    jeq  End

    EndCatalog:
    ; The end for CALL DIR: TI BASIC goes on after the statement.
    a    @AccessSubprogramSector::Go+2, @BASIC_TOKEN_POINTER(R4) ; $000A
    szcb @BASIC_TOKEN(R4), @BASIC_TOKEN(R4)
    jmp  Done

    File:
    ; The file's sector is in the index.
    dec  R1
    sla  R1, 1
    a    @FileBuffer, R1
    bl   @SetVdpWrite::SetVdpAddress
    movb @VDP_READ_DATA(R15), R1
    nop
    movb @VDP_READ_DATA(R15), @R1_LOW(R4)
    mov  R1, R1
    jeq  NoFile

    ReadRecord:
    mov  R1, @DiskWsR3
    mov  R3, @DiskWsR1
    blwp @ReadBlock
    .dbyt EndFile::Disk

    HasRecord:
    mov  @Pab+6, R1
    jne  FileRecord

    ; The disk's record: type 0, the sectors but for the first two, and the free ones.
    clr  R0
    mov  @File::NAME + 10(R3), R10
    dect R10
    clr  R2

    ; A clear bit is a free sector.
    li   R8, 100
    mov  R3, R6
    ai   R6, VolumeBitmap - Volume + File::NAME

    NextWord:
    mov  *R6+, R5
    li   R7, 16

    NextBit:
    srl  R5, 1
    joc  InUse
    inc  R2

    InUse:
    dec  R7
    jne  NextBit
    dec  R8
    jne  NextWord
    cb   @Operation, @Header+1          ; READ
    jeq  MakeRecord
    li   R5, CALL_CATALOG_HEAD
    jmp  Show

    FileRecord:
    ; A file's: its type, from 1 for DISPLAY and FIXED to 5 for a program, with a minus when it is protected.
    movb @File::FLAGS(R3), R6
    li   R0, 5

    ; The sectors with the descriptor record.
    mov  @File::SECTORS(R3), R10

    ; The bytes of a program.
    mov  R10, R2
    inc  R10
    swpb R2
    movb @File::END(R3), @R2_LOW(R4)
    jeq  WholeSectors
    ai   R2, -$100

    WholeSectors:
    srl  R6, 9
    joc  IsProgram

    ; The length of the records.
    movb @File::RECORD_LENGTH(R3), R2
    srl  R2, 8
    dec  R0
    srl  R6, 1
    joc  Internal
    dect R0

    Internal:
    sla  R6, 11
    joc  Variable
    dec  R0

    Variable:
    srl  R6, 10

    IsProgram:
    srl  R6, 3
    jnc  NotProtected
    neg  R0

    NotProtected:
    cb   @Operation, @Header+1          ; READ
    jeq  MakeRecord
    li   R5, CALL_CATALOG_LINE

    Show:
    bl   @CallBank::Go
    inc  @Pab+6
    b    @Catalog

    End:
    b    @EndOfFile

    ToFinish:
    inc  @Pab+6

    Done:
    b    @WriteRecordAndEnd::Finish

    NoFile:
    ; After the last file READ gives records without a name, whose numbers are 0.
    cb   @Operation, @Header+1          ; READ
    jne  EndCatalog
    movb @Dsk3Item+9, @File::NAME(R3)   ; ' '
    clr  R0
    clr  R10
    clr  R2

    MakeRecord:
    ; The record for a program: the name, and three numbers of TI BASIC, each with its length before it.
    mov  @Pab+2, R1
    bl   @SetVdpWrite
    .dbyt VDP_WRITE
    mov  R10, R1
    mov  R3, R6
    ai   R6, File::NAME
    clr  R5
    mov  R6, R7

    NextLetter:
    cb   *R6+, @Dsk3Item+9              ; ' '
    jeq  HasLength
    inc  R5
    ci   R5, 10
    jne  NextLetter

    HasLength:
    mov  R4, R8
    li   R6, 4

    NextItem:
    movb @R5_LOW(R4), @VDP_WRITE_DATA(R15)
    jeq  Empty

    NextByte:
    movb *R7+, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  NextByte
    movb @Dsk3Item+9, @File::NAME(R3)   ; ' '

    Empty:
    dec  R6
    jeq  ToFinish
    li   R5, 8
    mov  *R8+, @Float
    lwpi DiskWs
    li   R5, CALL_MAKE_NUMBER
    bl   @CallBank::Go
    lwpi GplWs
    li   R7, Float
    jmp  NextItem
.endproc

;; READ and WRITE of a record of fixed length.
;;
;; In: R2 = <Operation>; R3 = the block; R5 = the file's number of records.
;; Entry: AtEnd = for a READ at the end
.proc ReadWriteFixed
    mov  @Pab+6, R6
    coc  @ExtendFile::Fail+6, R6        ; $8000

    AtEnd:
    jeq  ReadWrite::End
    cb   R2, @Header+1                  ; READ
    jne  InFile
    c    @Pab+6, R5
    jhe  ReadWrite::End

    InFile:
    ; The sector, and the place in it.
    mov  @Pab+6, R6
    clr  R5
    movb @File::SECTOR_RECORDS(R3), R8
    srl  R8, 8
    div  R8, R5
    inc  R5
    mov  R6, @PartSector
    bl   @ExtendFile
    .dbyt EndOfFile::WithError
    mov  @File::SECTOR(R3), R9

    ; Is it in the buffer? If not, the one there has to go to the disk when it has changed.
    mov  R9, R8
    andi R9, ~SECTOR_CHANGED & $FFFF
    c    R9, R1
    jeq  InBuffer
    sla  R8, 1
    jnc  Get
    mov  R9, @DiskWsR3
    blwp @WriteBuffer
    .dbyt DataError

    Get:
    bl   @ReadDataSector

    InBuffer:
    mov  @PartSector, R1
    movb @File::RECORD_LENGTH(R3), R5
    srl  R5, 8
    mpy  R5, R1
    inc  @Pab+6
    cb   @Operation, @Header+1          ; READ
    jne  Write
    bl   @CopyToBuffer

    ToDone:
    jmp  WriteRecordAndEnd::Finish

    Write:
    soc  @ExtendFile::Fail+6, @File::SECTOR(R3) ; SECTOR_CHANGED
    bl   @CopyFromBuffer

    ; The file has another record.
    mov  @File::RECORDS(R3), R6
    swpb R6
    mov  @Pab+6, R5
    c    R5, R6
    jl   ToDone

    SetRecords:
    swpb R5
    mov  R5, @File::RECORDS(R3)
    jmp  ToDone
.endproc

;; Reads a sector of the file to <FileBuffer>.
;;
;; In: R1 = the sector; R3 = the block.
;; Out: File::SECTOR = the sector.
.proc ReadDataSector
    mov  R1, @DiskWsR3
    blwp @ReadBuffer
    .dbyt DataError
    mov  R1, @File::SECTOR(R3)
    b    *R11
.endproc

;; READ and WRITE of a record of variable length. The byte before a record has its length, and $FF is after the last of
;; a sector.
;;
;; In: R2 = <Operation>; R3 = the block; R5 = the file's number of sectors with records.
.proc ReadWriteVariable
    cb   R2, @Header+1                  ; READ
    jne  Write

    ; The end is in the last sector.
    c    @File::RECORD(R3), R5
    jne  More
    cb   *R3, @File::END(R3)
    jeq  ReadWriteFixed::AtEnd

    More:
    movb *R3, R1
    jeq  NextSector
    srl  R1, 8

    GetLength:
    a    @FileBuffer, R1
    bl   @SetVdpWrite::SetVdpAddress
    movb @VDP_READ_DATA(R15), R5
    cb   @CreateFile::Program+11, R5    ; $FF
    jne  HasRecord
    movb @PowerUpItem, *R3              ; $00

    NextSector:
    inc  @File::RECORD(R3)
    mov  @File::RECORD(R3), R5
    bl   @ExtendFile
    .dbyt EndFile::File
    bl   @ReadDataSector
    clr  R1
    jmp  GetLength

    HasRecord:
    movb R5, @Pab+5
    a    @AllocateSector::NextByte+12, *R3 ; 1 << 8
    movb *R3, R2
    srl  R2, 8
    ab   R5, *R3
    srl  R5, 8
    bl   @CopyToBuffer
    jmp  WriteRecordAndEnd::Finish

    Write:
    movb *R3, R5
    jeq  NewSector

    ; Is there room for the record, its length and the mark?
    movb @Pab+5, R6
    ai   R6, 1 << 8
    ab   R6, R5
    jnc  Fits

    ; The next sector.
    mov  @File::SECTOR(R3), @DiskWsR3
    blwp @WriteBuffer
    .dbyt DataError
    movb @PowerUpItem, *R3              ; $00

    NewSector:
    inc  @File::RECORD(R3)
    mov  @File::RECORD(R3), R5
    bl   @ExtendFile
    .dbyt EndOfFile::WithError
    mov  R1, @File::SECTOR(R3)

    Fits:
    soc  @ExtendFile::Fail+6, @File::SECTOR(R3) ; SECTOR_CHANGED
    movb @Pab+5, R5
    movb R5, @Work
    srl  R5, 8
    movb *R3, R2
    srl  R2, 8
    bl   @CopyRecord
    movb @CreateFile::Program+11, @VDP_WRITE_DATA(R15) ; $FF
    mov  @File::RECORD(R3), R5
    ab   @AllocateSector::NextByte+12, *R3 ; 1 << 8
    ab   @Pab+5, *R3
    movb *R3, @File::END(R3)
    jmp  ReadWriteFixed::SetRecords
.endproc

;; Writes a file's descriptor record and ends.
;; Entry: Finish = writes the volume information when it has changed and no file of the drive is open, puts the results
;; in the PAB, and returns
.proc WriteRecordAndEnd
    bl   @WriteRecord

    End:
    clr  *R3

    Finish:
    movb @FileLimit, R8
    srl  R8, 8
    ci   R8, 7
    jlt  Look
    li   R8, 6

    Look:
    li   R7, VolumeBlock

    NextFile:
    ai   R7, FILE_BLOCK
    cb   @VolumeDrive, @1(R7)
    jeq  PutAndReturn
    dec  R8
    jne  NextFile

    ; No file is open there. An error from before this write stays the result, unless this one has its own.
    movb @VolumeChanged, R7
    jeq  Clear
    clr  @DiskWsR3
    li   R7, VolumeBlock
    mov  R7, @DiskWsR1
    movb @Result, R7
    blwp @WriteBlock
    .dbyt Written

    Written:
    movb @Result, R8
    jne  Clear
    movb R7, @Result

    Clear:
    clr  @VolumeChanged

    PutAndReturn:
    bl   @PutResults
.endproc

;; Returns to the console as a card does that has done the work: two bytes on.
.proc ReturnDone
    mov  @CallerReturn, R11
    inct R11
    b    *R11
.endproc

;; SCRATCH, and operations that there are not: an error.
;; Entry: SetError = puts the error in R10 in the PAB, and ends
.proc Scratch
    li   R10, BAD_OPERATION

    SetError:
    ab   R10, @Pab+1

    ToFinish:
    jmp  WriteRecordAndEnd::Finish
.endproc

;; The end for an error with a file's data: the file is closed.
;; Entry: WithError = with the error in R10
.proc DataError
    movb @DiskWsR9, R10

    WithError:
    jmp  EndOfFile::WriteDescriptor
.endproc

;; Ends an operation after which the file isn't open.
;; Entry: SetResult = puts R10 in the result and the PAB
;; Entry: BadAttribute, Disk, File, Full = with the error for that
;;
;; In: R3 = the block; R10 = the error, or 0.
.proc EndFile
    clr  *R3

    SetResult:
    movb R10, @Result
    jmp  Scratch::SetError

    BadAttribute:
    li   R10, BAD_ATTRIBUTE
    jmp  EndFile

    Disk:
    movb @DiskWsR9, R10
    jmp  EndFile

    File:
    li   R10, FILE_ERROR
    jmp  EndFile

    Full:
    li   R10, OUT_OF_SPACE
    jmp  EndFile
.endproc

;; Writes a file's descriptor record.
;;
;; In: R3 = the block.
;; Entry: WriteSector = to the sector in DiskWsR3
.proc WriteRecord
    mov  @File::DESCRIPTOR(R3), @DiskWsR3

    WriteSector:
    mov  R3, @DiskWsR1
    blwp @WriteBlock
    .dbyt EndFile::Disk
    b    *R11
.endproc

;; Puts the first ten bytes of the PAB back. A subprogram has none.
;;
;; Uses: R1, R2, R7, R10
.proc PutResults
    li   R7, Pab
    cb   *R7, @ReadWrite::File+16       ; $10
    jhe  ReturnDone
    mov  @PabAddress, R1

    Put:
    li   R2, 10
    mov  R11, R10
    bl   @SetVdpWrite
    .dbyt VDP_WRITE
    mov  R10, R11

    Next:
    movb *R7+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Ends a READ or WRITE after the file's end, and closes the file.
;; Entry: Close = CLOSE and RESTORE, with no error in R10
;; Entry: WithError = with the error in R10
.proc EndOfFile
    li   R10, END_OF_FILE

    Close:
    ci   R2, NOT_OPEN
    jeq  EndFile::File

    WithError:
    ; A file for INPUT has not changed.
    mov  @File::SECTOR(R3), R5
    srl  R0, 2
    joc  Changed
    srl  R0, 1
    joc  Closed

    Changed:
    clr  @File::SECTOR(R3)
    mov  R5, R6
    sla  R6, 1
    jnc  WriteDescriptor
    andi R5, ~SECTOR_CHANGED & $FFFF
    mov  R5, @DiskWsR3
    jeq  WriteDescriptor
    blwp @WriteBuffer
    .dbyt DataError

    WriteDescriptor:
    mov  @File::DESCRIPTOR(R3), @DiskWsR3
    mov  R3, @DiskWsR1
    blwp @WriteBlock
    .dbyt Written

    Written:
    movb @DiskWsR9, R5
    jeq  Closed
    cb   @Dsk3Item+9, R5                ; $20
    jne  EndFile::Disk

    Closed:
    mov  @Operation, R2
    cb   @Dsk3Item+4, R2                ; RESTORE
    jne  EndFile

    ; RESTORE: to the first record.
    sla  R2, 12
    jnc  NotVariable
    clr  @File::RECORD(R3)
    movb @PowerUpItem, *R3              ; $00

    ToFinish:
    jmp  Scratch::ToFinish

    NotVariable:
    sla  R2, 4
    joc  ToFinish
    clr  @Pab+6
    jmp  ToFinish
.endproc

;; STATUS.
;; Entry: Append = goes on after the last record: R3 = the block; R5 = the sector with it
.proc GetStatus
    ci   R2, NOT_OPEN
    jne  IsOpen
    b    @Open::OpenNew

    IsOpen:
    ; $08 goes to $40, $02 to $10, $01 to $08 and $80 to $04, as STATUS has them.
    clr  R1
    movb @File::FLAGS(R3), R1
    src  R1, 13
    ab   @R1_LOW(R4), R1
    mov  @File::RECORDS(R3), R0
    swpb R0
    coc  @AtEndBit, R1                  ; $0400
    jne  Fixed

    ; Variable: at the end in the last sector.
    c    @File::RECORD(R3), R0
    jne  Put
    cb   *R3, @File::END(R3)
    jne  Put
    jmp  AtEnd

    Fixed:
    mov  @File::DESCRIPTOR(R3), R9
    jne  HasRecords
    c    @Pab+6, @AllocateSector::NextByte+12 ; 1 << 8
    jl   Put
    jmp  AtEnd

    HasRecords:
    c    @Pab+6, R0
    jl   Put

    AtEnd:
    ; At the end: $01, or in its place $02 on a disk with no free sector.
    ai   R1, 1 << 8
    bl   @GetVolume
    .dbyt EndFile::Disk
    li   R8, 200
    li   R6, VolumeBitmap

    NextByte:
    cb   @CreateFile::Program+11, *R6+  ; $FF
    jne  Put
    dec  R8
    jne  NextByte
    ai   R1, 1 << 8

    Put:
    movb R1, @Pab+8

    ToFinish:
    jmp  EndOfFile::ToFinish

    Append:
    mov  R5, @File::RECORD(R3)
    jeq  ToFinish
    b    @Found::Append
.endproc

;; Not used.
BankEnd:
    .byte $FC, $FD, $FE, $FF

    ; The second bank, for single density and for code that is not with its files.
    secondBank

;; The routines of this bank, for <CallBank>. They end with <ReturnToFirstBank>, or go on somewhere else.
BankRoutines:
    .dbyt GetCatalogDrive               ; CALL_DIRECTORY
    .dbyt PutUtilities                  ; CALL_UTILITIES
    .dbyt SetFiles                      ; CALL_FILES
    .dbyt SetBuffers                    ; CALL_BUFFERS
    .dbyt LoadRoutine                   ; CALL_LOAD
    .dbyt AccessRoutine                 ; CALL_SECTOR
    .dbyt FormatRoutine                 ; CALL_FORMAT
    .dbyt LinkRoutine                   ; CALL_LINK
    .dbyt FindFileBlock                 ; CALL_FIND_FILE
    .dbyt CatalogHead                   ; CALL_CATALOG_HEAD
    .dbyt CatalogLine                   ; CALL_CATALOG_LINE
    .dbyt MakeFloat                     ; CALL_MAKE_NUMBER

;; Shows a file's line of the catalog on the screen.
;;
;; In: R0 = the type, negative for a protected file; R3 = the file's block; R10 = its sectors.
.proc CatalogLine
    li   R5, LineText
    mov  R0, @Work
    jmp  Print
.endproc

;; Goes on with <Print> with letters of a text.
;;
;; In: R7 = how many, in the high half; R5 = their address; R9 = `VdpWriteData`.
.proc PrintLetters
    srl  R7, 8

    Next:
    ; TI BASIC has the characters $60 higher on the screen.
    movb *R5+, R8
    ai   R8, SCREEN_OFFSET << 8
    movb R8, *R9
    dec  R7
    jne  Next
    jmp  Print
.endproc

;; The head of the catalog. A line has 28 characters, from the third column on.
HeadText:
    .byte NEW_LINE
    .byte 11, "DISKNAME = "
    .byte SHOW_NAME, NEW_LINE
    .byte 6, "USED ="
    .byte SHOW_NUMBER
    .byte 12, " AVAILABLE ="
    .byte SHOW_NUMBER, NEW_LINE
    .byte 28, " FILENAME  SIZE    TYPE    P"
    .byte NEW_LINE
    .byte 28, "---------- ---- ---------- -"
    .byte END_OF_TEXT

;; Shows the head of the catalog.
;;
;; In: R3 = the volume information's block; R2 = the free sectors; R10 = the disk's.
.proc CatalogHead
    s    R2, R10
    li   R5, HeadText
.endproc

;; Shows a text at the place that the VDP is set to. A byte from <SHOW_PROTECTION> on is a command, whose routine goes
;; back here. Another is the number of letters after it.
;;
;; In: R5 = the text; R0, R2, R3 and R10 = what the commands show.
.proc Print
    clr  R7
    li   R9, VdpWriteData
    movb *R5+, R7
    cb   R7, @LineText+5                ; $FA
    jl   PrintLetters
    srl  R7, 7
    mov  @PrintRoutines - 2 * SHOW_PROTECTION(R7), R7
    b    *R7
.endproc

;; The routines of the commands in a text.
PrintRoutines:
    .dbyt PrintProtection               ; SHOW_PROTECTION
    .dbyt PrintType                     ; SHOW_TYPE
    .dbyt EndText                       ; END_OF_TEXT
    .dbyt PrintName                     ; SHOW_NAME
    .dbyt PrintNumber                   ; SHOW_NUMBER
    .dbyt PrintLine                     ; NEW_LINE

;; The command <NEW_LINE>: moves the screen's lines up, and clears the last.
.proc PrintLine
    li   R1, 32

    NextLine:
    li   R6, Work + 4
    bl   @SetBankVdpWrite::SetBankVdp

    Read:
    movb @VdpReadData, *R6+
    ci   R6, Work + 36
    jne  Read

    ; A line higher, to write.
    ai   R1, VDP_WRITE - 32
    bl   @SetBankVdpWrite::SetBankVdp
    li   R6, Work + 4

    Write:
    movb *R6+, *R9
    ci   R6, Work + 36
    jne  Write
    ai   R1, (64 - VDP_WRITE) & $FFFF
    ci   R1, 24 * 32
    jne  NextLine
    li   R7, 32

    Clear:
    movb @PrintNumber::NextDigit+16, *R9 ; ' ' + SCREEN_OFFSET
    dec  R7
    jne  Clear
    li   R1, VDP_WRITE + 23 * 32 + 2
    bl   @SetBankVdpWrite::SetBankVdp
    jmp  Print
.endproc

;; The command <SHOW_NUMBER>: shows R10 with five places, without zeros before it. The next number is R2.
.proc PrintNumber
    mov  R10, R7
    clr  R10
    li   R9, 10000

    NextDigit:
    ; R10 counts the digits from the first that isn't 0.
    clr  R8
    clr  R6
    div  R9, R6
    mov  R6, R6
    jne  Digit
    mov  R10, R10
    jne  Digit
    li   R6, $8000
    ci   R9, 1
    jne  Put

    Digit:
    ai   R6, '0' + SCREEN_OFFSET
    inc  R10
    swpb R6

    Put:
    movb R6, @VdpWriteData
    div  @PrintName+8, R8               ; 10
    mov  R8, R9
    jne  NextDigit
    mov  R2, R10
    jmp  Print
.endproc

;; The command <SHOW_NAME>: shows the name in the block at R3.
;; Entry: Next = shows R7 characters at R6
.proc PrintName
    mov  R3, R6
    ai   R6, File::NAME
    li   R7, 10

    Next:
    movb *R6+, R8
    ai   R8, SCREEN_OFFSET << 8
    movb R8, *R9
    dec  R7
    jne  Next
    jmp  Print
.endproc

;; The command <SHOW_TYPE>: shows the file's type.
.proc PrintType
    mov  @Work, R7

    ; A type has six characters.
    abs  R7
    mpy  @PrintType+18, R7              ; 6
    mov  R8, R6
    ai   R6, TypeTexts - 6
    li   R7, 6
    jmp  PrintName::Next
.endproc

;; The command <SHOW_PROTECTION>: shows a P for a protected file, and is the end of the text.
.proc PrintProtection
    mov  @Work, R7
    jgt  EndText
    movb @PrintNumber::NextDigit+16, *R9 ; ' ' + SCREEN_OFFSET
    nop
    movb @WriteFromVdp+4, *R9           ; 'P' + SCREEN_OFFSET
.endproc

;; The command <END_OF_TEXT>: ends the text. A key stops the catalog until the next one.
.proc EndText
    mov  R3, @Work+4
    bl   @ConsoleScan
    movb @GplStatus, R1
    jeq  Go

    Wait:
    bl   @ConsoleScan
    movb @GplStatus, R1
    jeq  Wait

    Go:
    li   R12, CARD_CRU
    stwp R4
    mov  @Work+4, R3
    jmp  ReturnToFirstBank
.endproc

;; A file's line in the catalog.
LineText:
    .byte NEW_LINE, SHOW_NAME, SHOW_NUMBER, SHOW_TYPE, SHOW_NUMBER, SHOW_PROTECTION

;; The types' texts, from type 1 on.
TypeTexts:
    .byte " D/F   D/V   I/F   I/V   PGM  "

;; Makes a number of TI BASIC from the integer in <Float>, with the loader's routine in this ROM.
.proc MakeFloat
    bl   @MakeNumberInRom
    jmp  ReturnToFirstBank
.endproc

;; Gets the number of a CALL FILES and sets the number of files that can be open.
.proc SetFiles
    li   R1, 7
    bl   @GetDigitOperand
    ci   R0, 9 << 8
    jh   ReturnToFirstBank
    movb R0, @DRIVE(R4)
    bl   @ReserveBuffers
    movb @RESULT(R4), R0
    jne  ReturnToFirstBank
    a    @DoubleTrack, @BASIC_TOKEN_POINTER(R4) ; the length of the statement's rest: 12
.endproc

;; Ends a CALL statement: TI BASIC sees no token.
.proc EndStatement
    szcb @BASIC_TOKEN(R4), @BASIC_TOKEN(R4)
.endproc

;; Goes back to the address that <CallBank> has kept.
;; Entry: Go = goes to the address in R11, in the first bank
.proc ReturnToFirstBank
    mov  @BankReturn, R11

    Go:
    li   R7, SBZ_BANK
    li   R8, B_R11
    b    R7
.endproc

;; Subprogram $16 sets the number of files.
.proc SetBuffers
    bl   @ReserveBuffers
    jmp  ReturnToFirstBank
.endproc

;; Changes the top of the free VDP RAM for another number of files.
;;
;; In: DRIVE = the number.
;; Out: RESULT = 0, or $FF for a number that isn't possible.
;; Uses: R0, R1, R9
.proc ReserveBuffers
    movb @DRIVE(R4), R0
    seto R1
    srl  R0, 8
    jeq  Return
    ci   R0, 9
    jgt  Return
    movb @FileLimit, R9
    srl  R9, 8
    mov  @VDP_TOP(R4), R1

    Compare:
    c    R0, R9
    jlt  Fewer
    jeq  Same
    ai   R1, -FILE_SPACE
    inc  R9
    jmp  Compare

    Fewer:
    ai   R1, FILE_SPACE
    dec  R9
    jmp  Compare

    Same:
    swpb R9
    movb R9, @FileLimit
    mov  R1, @VDP_TOP(R4)
    clr  R1

    Return:
    movb R1, @RESULT(R4)
    b    *R11
.endproc

;; Gets a number of one digit from a CALL statement.
;;
;; In: R1 = its place after `CALL`.
;; Out: R0 = the number, times $100; another operand that is one character gives a larger number, and any other ends the
;;   statement's search for a routine.
;; Uses: R1, R9
.proc GetDigitOperand
    mov  R11, R9
    a    @BASIC_TOKEN_POINTER(R4), R1
    bl   @ReadWord

    ; A constant without quotes, of one character, and a right parenthesis after it.
    ci   R0, UNQUOTED_STRING << 8 | 1
    jne  ReturnToFirstBank
    inct R1
    bl   @ReadWord
    ai   R0, -('0' << 8 | RIGHT_PARENTHESIS) & $FFFF
    b    *R9
.endproc

;; Gets the drive of a CALL DIR.
;;
;; In: R10 = where to go in the first bank when there is no drive from 1 to 4.
;; Out: FileDrive = the drive.
.proc GetCatalogDrive
    li   R1, 5
    bl   @GetDigitOperand
    mov  R10, R11
    ci   R0, 4 << 8
    jh   ReturnToFirstBank::Go
    srl  R0, 8
    jeq  ReturnToFirstBank::Go
    mov  R0, @FileDrive
    mov  R9, R11
    jmp  ReturnToFirstBank
.endproc

;; Gets a string in quotes from a CALL statement, and puts the utilities in the low memory when they aren't there.
;;
;; In: R0 = its place after `CALL`.
;; Out: R1 = the address of its length in <Work>; R3 = the length, in the high half. Another operand ends the
;;   statement's search for a routine.
;; Uses: R2, R6, R9
.proc GetNameOperand
    mov  R11, R9
    c    @LoaderMark, @LoaderMemory+4   ; $A55A
    jeq  Loaded
    bl   @CopyUtilities

    Loaded:
    a    @BASIC_TOKEN_POINTER(R4), R0
    li   R2, 116
    li   R1, Work
    blwp @ReadManyVector
    cb   *R1+, @QuotedString            ; QUOTED_STRING
    jne  ReturnToFirstBank
    movb *R1, R3
    jeq  ReturnToFirstBank
    b    *R9
.endproc

;; CALL ILR puts the loader and the utilities in the low memory.
.proc PutUtilities
    bl   @CopyUtilities
    jmp  EndStatement
.endproc

;; CALL LLR runs a program.
.proc LinkRoutine
    li   R0, 5
    bl   @GetNameOperand
    li   R2, Float
    mov  R2, R5

    Blank:
    movb @TypeTexts, *R5+               ; ' '
    ci   R5, Float + 8
    jne  Blank
    inc  R1
    srl  R3, 8
    ci   R3, 6
    jh   ReturnToFirstBank

    Next:
    movb *R1+, *R2+
    dec  R3
    jne  Next
    mov  @LoaderMark+2, R9
    jmp  LoadRoutine::Start
.endproc

;; CALL LR loads a file of object code.
;; Entry: Start = goes to the routine in R9 with the card off
.proc LoadRoutine
    li   R0, 4
    bl   @GetNameOperand

    ; A PAB in VDP RAM, and the file's name after it.
    li   R1, LoaderPabStart
    li   R0, LOADER_PAB
    li   R2, 9
    blwp @WriteManyVector
    ai   R0, 9
    mov  R0, @NameEnd
    li   R1, Work + 1
    movb *R1, R2
    srl  R2, 8
    inc  R2
    blwp @WriteManyVector
    mov  @LoaderMark+4, R9

    Start:
    mov  @BankReturn, R11

    ; Two bytes earlier the utilities have an instruction that turns the card off, with 0 in R0.
    clr  R0
    dect R9
    b    *R9
.endproc

;; The file's PAB up to the name's length.
LoaderPabStart:
    .byte OPEN, MODE_INPUT, >LOADER_BUFFER, <LOADER_BUFFER, 0, 0, 0, 0, SCREEN_OFFSET

QuotedString:
    .byte QUOTED_STRING

;; Reads a word in VDP RAM.
;;
;; In: R1 = its address.
;; Out: R0 = the word.
.proc ReadWord
    movb @R1_LOW(R4), *R15
    nop
    movb R1, *R15
    nop
    movb @VDP_READ_DATA(R15), R0
    swpb R0
    movb @VDP_READ_DATA(R15), R0
    swpb R0
    b    *R11
.endproc

;; Sets the VDP to an address, plus the word after the call.
;; Entry: SetBankVdp = only the address
;;
;; In: R1 = the address.
;; Out: R1 = the sum.
.proc SetBankVdpWrite
    a    *R11+, R1

    SetBankVdp:
    swpb R1
    movb R1, @VdpWriteAddress
    swpb R1
    movb R1, @VdpWriteAddress

    Return:
    b    *R11
.endproc

;; Copies the loader and the utilities to the low memory.
;;
;; Uses: R1, R2, R6
.proc CopyUtilities
    li   R1, LoaderMemory

    NextPiece:
    mov  *R1+, R2
    jeq  SetBankVdpWrite::Return
    mov  *R1+, R6

    Next:
    mov  *R1+, *R6+
    dect R2
    jne  Next
    jmp  NextPiece
.endproc

;; Finds the file that the PAB names, and a block that is free.
;;
;; Out: R3 = the file's block, or else a free one, or 0; R2 = the file's block or <NOT_OPEN>; FileBuffer = the block's
;;   buffer; FileDrive = the drive of an open file.
;; Uses: R5, R6, R7, R8, R9, R11
;; Entry: Next = goes on with the next block
;; Entry: CheckDrive = with the drive's number in R5
.proc FindFileBlock
    movb @FileLimit, R8
    srl  R8, 8
    ci   R8, 7
    jlt  Look
    li   R8, 6

    Look:
    sla  R8, 1
    clr  R3
    li   R2, VolumeBlock

    NextFile:
    ai   R2, FILE_BLOCK
    movb @File::DRIVE(R2), R7
    jne  InUse
    mov  R2, R3
    mov  @BufferAddresses - 2(R8), @FileBuffer

    Next:
    dect R8
    jne  NextFile
    li   R2, NOT_OPEN
    jmp  Return

    InUse:
    ; The name after DSK: a drive's number, or a period and the volume's name.
    movb @Pab+9, R9
    srl  R9, 8
    ai   R9, -4
    jeq  Next
    li   R6, Pab + 13
    movb *R6+, R5
    cb   R5, @WriteFromRam+3            ; '.'
    jeq  CompareVolume

    CheckDrive:
    andi R5, $0F00
    jeq  Next
    cb   @File::DRIVE(R2), R5
    jne  Next

    ; Without a name it is the catalog.
    dec  R9
    jne  HasName
    mov  @File::DESCRIPTOR(R2), R9
    jne  Next
    jmp  Found

    HasName:
    ; Compares the name, which may have spaces after it.
    li   R7, 10
    inc  R6
    mov  R2, R5
    ai   R5, File::NAME

    Compare:
    cb   *R5+, *R6+
    jne  Next
    dec  R9
    jeq  AtEnd
    dec  R7
    jne  Compare

    AtEnd:
    dec  R7
    jeq  Found
    cb   *R5, @TypeTexts                ; ' '
    jne  Next

    Found:
    mov  R2, R3
    mov  *R3, R5
    andi R5, $0F
    mov  R5, @FileDrive
    mov  @BufferAddresses - 2(R8), @FileBuffer

    Return:
    b    @ReturnToFirstBank
.endproc

;; Finds the drive for the volume's name in a PAB.
;;
;; In: R6 = the name after the period; R9 = the length with the period.
.proc CompareVolume
    li   R11, Volume

    ; An OPEN has put the drive's number with $80 after the name.
    movb @VolumeDrive, R5

    Next:
    movb *R6, R7
    jlt  HasDrive
    cb   R7, @WriteFromRam+3            ; '.'
    jeq  Ends
    cb   R7, *R11+
    jeq  Same
    clr  R5

    Same:
    inc  R6
    dec  R9
    jeq  FindFileBlock::Next
    jmp  Next

    Ends:
    ci   R11, Volume + 10
    jeq  FindFileBlock::CheckDrive
    cb   *R11, @TypeTexts               ; ' '
    jeq  FindFileBlock::CheckDrive
    jmp  FindFileBlock::Next

    HasDrive:
    mov  R7, R5
    jmp  FindFileBlock::CheckDrive
.endproc

;; The files' buffers in VDP RAM, from the last file's.
BufferAddresses:
    .dbyt LAST_BUFFER
    .dbyt LAST_BUFFER - FILE_SPACE
    .dbyt LAST_BUFFER - 2 * FILE_SPACE
    .dbyt LAST_BUFFER - 3 * FILE_SPACE
    .dbyt LAST_BUFFER - 4 * FILE_SPACE
    .dbyt LAST_BUFFER - 5 * FILE_SPACE

;; Waits for the end of the controller's command.
;;
;; Uses: R8, R10
;; Entry: NoDrive = ends for a drive that doesn't answer
;; Entry: End = ends with the error in R10, or 0
.proc WaitForDrive
    li   R8, 2

    Again:
    seto R10

    Next:
    tb   COMMAND_END
    jeq  FillVdp::Return
    dec  R10
    jne  Next
    dec  R8
    jne  Again

    NoDrive:
    li   R10, NO_DRIVE

    ; Turns the motor's output off, except for drives 1 to 3 when the console's R11 is $45BC.
    bl   @RestorePad
    c    @GplWsR11, @WriteFromVdp+2     ; $45BC
    jne  Off
    ci   R2, 3
    jne  End

    Off:
    sbz  MOTOR
    jmp  HasPad

    End:
    bl   @RestorePad

    HasPad:
    ; The error for a PAB: a device's, or that for a protected disk.
    clr  R9
    movb R10, @Result
    jeq  HasError
    li   R9, DEVICE_ERROR
    cb   @WriteFromRam+1, R10           ; DISK_PROTECTED
    jne  HasError
    li   R9, WRITE_PROTECTED

    HasError:
    cb   @Operation, @ReserveBuffers::Compare+2 ; $11

    ; For a format the caller has the console's workspace.
    jne  ToReturn
    lwpi GplWs

    ToReturn:
    jmp  FindFileBlock::Return
.endproc

;; A sector of a track in double density, for <FormatRoutine>: pairs of a byte and how often it is there. A byte 1 alone
;; is the sector's ID, and a 2 the end.
DoubleTrack:
    .byte 0, 12
    .byte $F5, 3
    .byte 1
    .byte $4E, 22
    .byte 0, 12
    .byte $F5, 3
    .byte $FB, 1
    .byte $E5, 128
    .byte $E5, 128
    .byte $F7, 1
    .byte $4E, 24
    .byte 2

;; A sector of a track in single density.
SingleTrack:
    .byte 1
    .byte $FF, 11
    .byte 0, 6
    .byte $FB, 1
    .byte $E5, 128
    .byte $E5, 128
    .byte $F7, 1
    .byte $FF, 27
    .byte 0, 6
    .byte 2

;; Writes a byte to the VDP a number of times.
;;
;; In: R0 = the byte; R7 = the number.
;; Uses: R7
.proc FillVdp
    movb R0, @VdpWriteData
    dec  R7
    jne  FillVdp

    Return:
    b    *R11
.endproc

;; Subprogram $11 formats a disk.
.proc FormatRoutine
    lwpi DiskWs
    bl   @StartDisk

    ; The transfers give the second command of a program.
    inc  @CommandOperand
    li   R10, BAD_SECTOR
    cb   @Reading, @AccessRoutine::Position+17 ; 40
    jh   WaitForDrive::End
    bl   @GoToTrack0

    ; R9 is the number of sectors, R5 the side and R8 a sector's number.
    clr  R9

    NextTrack:
    bl   @WaitForDrive
    clr  R5

    NextSide:
    ; Makes the track in the buffer.
    clr  R8
    mov  @Buffer, R1
    bl   @SetBankVdpWrite
    .dbyt VDP_WRITE
    li   R1, DoubleTrack
    li   R0, $4E4E
    li   R7, 60
    li   R4, 16
    cb   @Result, @WaitForDrive         ; 2, double density
    jeq  Fill
    li   R1, SingleTrack
    li   R4, 9
    clr  R0
    li   R7, 22
    jmp  Fill

    NextPair:
    movb *R1+, R0
    cb   R0, @NextOne+8                 ; 1
    jeq  Id
    cb   R0, @WaitForDrive              ; 2
    jeq  SectorEnd
    movb *R1+, R7
    srl  R7, 8

    Fill:
    bl   @FillVdp
    jmp  NextPair

    Id:
    ; The mark, the track, the side, the sector, the size 1 for 256 bytes, and the CRC.
    movb @HeadText+22, @VdpWriteData    ; $FE
    movb @DriveTracks(R2), @VdpWriteData
    movb R5, @VdpWriteData
    movb @DiskWsR8+1, @VdpWriteData
    movb @NextOne+8, @VdpWriteData      ; 1
    movb @WriteFromVdp+5, @VdpWriteData ; $F7
    jmp  NextPair

    SectorEnd:
    cb   @Result, @WaitForDrive         ; $02
    jeq  Double

    ; Seven sectors on, of nine.
    ai   R8, 7
    clr  R7
    div  @LoadRoutine+26, R7            ; 9
    li   R1, SingleTrack
    mov  R8, R8
    jne  NextPair
    li   R3, 9
    seto R0
    jmp  EndGap

    Double:
    ; Thirteen sectors on, of 16.
    ai   R8, 13
    li   R1, DoubleTrack
    andi R8, 15
    jne  NextPair
    li   R0, $4E4E
    li   R3, 16

    EndGap:
    li   R7, 700
    bl   @FillVdp

    ; Writes it to the disk. Once the buffer ends, the last byte repeats up to the end of the track.
    li   R8, WriteFromVdp
    bl   @CopyTransfer
    dect R10
    li   R8, RepeatCode

    CopyRepeat:
    mov  *R8+, *R10+
    ci   R8, AccessRoutine
    jne  CopyRepeat
    mov  @Buffer, R1
    bl   @SetBankVdpWrite::SetBankVdp
    li   R10, 2900
    cb   @WaitForDrive, @Result         ; 2
    jne  HasSize
    sla  R10, 1

    HasSize:
    mov  R10, @GplWsR10
    blwp @TransferVector
    mov  @TransferLeft, R10
    jne  Ends

    NoDrive:
    b    @WaitForDrive::NoDrive

    Ends:
    ; The controller finds a protected disk.
    movb @DiskCommand, R10
    andi R10, STATUS_PROTECTED
    jeq  Written

    ; The result is $04, unlike $34 for a sector.
    srl  R10, 4
    b    @WaitForDrive::End

    Written:
    cb   @Result+1, @WaitForDrive       ; 2
    jne  NextOne
    mov  R5, R5
    jne  CheckSide
    li   R5, $0101
    a    R3, R9
    b    @NextSide

    CheckSide:
    ; On the first track, reads a sector of the second side again: when it isn't there the drive has one side.
    movb @DriveTracks(R2), R0
    jne  NextOne
    movb @NextOne+8, @DiskSector        ; 1
    li   R8, ReadToVdp
    bl   @CopyTransfer
    blwp @TransferVector
    mov  @TransferLeft, R10
    jeq  NoDrive
    movb @DiskCommand, R7
    sla  R7, 4
    jnc  NextOne
    movb @NextOne+8, @Result+1          ; 1
    clr  R3

    NextOne:
    a    R3, R9
    movb @DriveTracks(R2), R6
    ai   R6, $0100
    cb   R6, @Reading
    jne  MoreTracks

    ; The results: the disk's sectors, and those of a track.
    mov  R9, @Float
    swpb R3
    movb R3, @Reading
    sla  R2, 2
    mov  R9, @DriveSectors(R2)
    movb @Result+1, R4
    mov  R4, @DriveSectors+2(R2)
    b    @AccessRoutine::Done

    MoreTracks:
    li   R5, 120

    Delay:
    dec  R5
    jne  Delay
    bl   @GoToTrack
    b    @NextTrack
.endproc

; <RepeatLast> as it is in the ROM.
RepeatCode:
.logicalorg TransferCode + 20

;; The end of <WriteFromVdp> for <FormatRoutine>, which copies it there.
.proc RepeatLast
    movb @VdpReadData, R10

    Again:
    movb R10, @DiskData
    tb   COMMAND_END
    jne  Again
    jmp  PadProgram::Done
.endproc

    secondBank

;; Reads or writes a sector.
;;
;; In: FileDrive = the drive; R0 = 0 to write; R1 = the address; R3 = the sector; BufferInRam = whether the address is
;;   in the card's RAM.
;; Out: R9 = the error for a PAB, or 0; RESULT = the error, or 0.
.proc AccessRoutine
    ; Before the first sector of a disk is read the disk's format is found out again.
    bl   @StartDisk
    mov  R2, R6
    sla  R6, 2
    ai   R6, DriveSectors + 2
    mov  *R6, R4
    mov  R3, R3
    jne  Known
    mov  R0, R0
    jeq  Known

    ToTrack0:
    ; The high byte is not 0 until the format is known.
    bl   @GoToTrack0
    movb R12, R4
    jmp  Prepare

    Known:
    szcb R4, R4
    mov  R2, R6
    sla  R6, 2
    ai   R6, DriveSectors
    mov  *R6+, R8
    jne  HasSectors

    Verify:
    ; Without a format it first reads a sector, without its data, for the format.
    movb R12, @FindingFormat
    jmp  ToTrack0

    HasSectors:
    li   R10, BAD_SECTOR
    c    R3, R8
    jl   InDisk
    b    @WaitForDrive::End

    InDisk:
    bl   @SelectDrive

    Position:
    ; The track and the sector. The second side's tracks go from the inside out.
    clr  R6
    mov  R3, R7
    div  R4, R6
    movb @DriveTracks(R2), @DiskTrack
    clr  R5
    ci   R6, 40
    jl   Seek
    seto R5
    neg  R6
    ai   R6, 79

    Seek:
    swpb R6
    bl   @GoToTrack

    Prepare:
    ; The program for the transfer.
    li   R8, WriteFromRam
    movb @FindingFormat, R10
    jne  Read
    movb @BufferInRam, R10
    jne  HasMemory
    li   R8, WriteFromVdp

    HasMemory:
    mov  R0, R0
    jeq  Copy

    Read:
    ai   R8, ReadToVdp - WriteFromVdp

    Copy:
    bl   @CopyTransfer
    bl   @WaitForDrive

    Retry:
    mov  @FormatRoutine::NextOne+8, @GplWsR10 ; 256

    ; Without its data: to the start of the console's ROM, which doesn't change.
    clr  @GplWsR11
    movb @FindingFormat, R8
    jne  Start
    mov  R1, @GplWsR11
    movb @BufferInRam, R8
    jne  Start
    mov  R0, R0
    jeq  SetVdp
    ori  R1, VDP_WRITE

    SetVdp:
    bl   @SetBankVdpWrite::SetBankVdp
    andi R1, VDP_WRITE - 1

    Start:
    movb @DiskWsR7+1, @DiskSector
    movb R6, @DiskTrack
    movb R8, @DiskData
    blwp @TransferVector
    mov  @TransferLeft, R10
    jne  Ends
    b    @WaitForDrive::NoDrive

    Ends:
    movb @DiskCommand, R10
    coc  @WriteFromRam+4, R10           ; the lost data bit: a try that doesn't count
    jeq  Retry
    andi R10, STATUS_NOT_FOUND | STATUS_CRC
    jeq  Good
    ab   @HeadText+67, @Retries         ; -1
    jeq  Error

    ; Tries the other density.
    movb @FindingFormat, R8
    jne  OtherDensity
    mov  R0, R0
    jeq  ToVerify
    mov  R3, R3
    jne  ToVerify

    OtherDensity:
    li   R8, 9
    cb   @DiskWsR4+1, @FormatRoutine::NextSide+43 ; 9
    jh   SetDensity
    li   R8, 16

    SetDensity:
    mov  R8, R4

    ToVerify:
    jmp  Verify

    Transferred:
    mov  R0, R0
    jne  AfterRead
    movb @DiskCommand, R10
    andi R10, STATUS_PROTECTED
    jne  Protected

    ; After a write reads the sector again, without its data, for the CRC.
    seto R0
    movb R12, @BufferInRam
    clr  R1
    movb @HeadText+67, @Verifying     ; $FF
    jmp  Position

    Protected:
    srl  R10, 4
    ai   R10, (DISK_PROTECTED << 8) - (STATUS_PROTECTED >> 4)
    jmp  ToEnd

    Error:
    ; The error $21 for a sector that isn't there, and $22 for the CRC.
    srl  R10, 4
    movb R10, R10
    jne  Other
    ai   R10, $0200

    Other:
    ai   R10, $2000

    ToEnd:
    b    @WaitForDrive::End

    Good:
    movb @FindingFormat, R8
    jeq  Transferred
    bl   @SetFormat::ByDensity
    szcb @FindingFormat, @FindingFormat
    b    @Known

    AfterRead:
    ; The first sector has the disk's size.
    movb @Verifying, R8
    jne  Done
    mov  R3, R3
    jne  Done
    bl   @SetFormat

    Done:
    clr  R10
    b    @WaitForDrive::End
.endproc

;; Runs the program in the scratchpad.
TransferVector:
    .dbyt GplWs
    .dbyt PadCode

; The four programs for the transfer of a sector or a track. <CopyTransfer> puts the 22 bytes of one at <TransferCode>,
; and <PadProgram> runs around it. The first byte is the command. The loops start with a byte that is ready.

;; Writes from VDP RAM. The second command is for a format.
WriteFromVdp:
    .byte WRITE_SECTOR, WRITE_TRACK
    .dbyt $45BC
    .byte 'P' + SCREEN_OFFSET, $F7

.logicalorg TransferCode + 6

;; The loop of <WriteFromVdp>, for R10 bytes.
.proc WriteVdpBytes
    tb   BYTE_READY
    jne  WriteVdpBytes

    Ready:
    movb @VdpReadData, @DiskData
    dec  R10
    jne  WriteVdpBytes
    jmp  PadProgram::Finished
.endproc

    secondBank

;; Reads to VDP RAM.
ReadToVdp:
    .byte READ_SECTOR, READ_SECTOR

.logicalorg TransferCode + 2

;; The loop of <ReadToVdp>, up to the command's end.
.proc ReadVdpBytes
    tb   COMMAND_END
    jeq  PadProgram::Done

    Wait:
    tb   BYTE_READY
    jne  ReadVdpBytes

    Ready:
    movb @DiskData, @VdpWriteData
    jmp  Wait
.endproc

    secondBank

;; Writes from the card's RAM.
WriteFromRam:
    .byte WRITE_SECTOR, DISK_PROTECTED
    .byte SEEK_20_MS, "."
    .dbyt STATUS_LOST

.logicalorg TransferCode + 6

;; The loop of <WriteFromRam>, for R10 bytes.
.proc WriteRamBytes
    tb   BYTE_READY
    jne  WriteRamBytes

    Ready:
    movb *R11+, @DiskData
    dec  R10

    Next:
    jne  WriteRamBytes
    jmp  PadProgram::Finished

    ; Not used.
    nop
.endproc

    secondBank

;; Reads to the card's RAM.
ReadToRam:
    .byte READ_SECTOR, 0

.logicalorg TransferCode + 2

;; The loop of <ReadToRam>, up to the command's end.
.proc ReadRamBytes
    tb   COMMAND_END
    jeq  PadProgram::Done

    Wait:
    tb   BYTE_READY
    jne  ReadRamBytes

    Ready:
    movb @DiskData, *R11+
    jmp  Wait
.endproc

    secondBank

; <PadProgram> as it is in the ROM.
PadProgramCode:
.logicalorg PadCode

;; Runs a command of the controller, and the transfer at <TransferCode>. The ROM's bank can go away here for double
;; density.
;; Entry: Finished = waits for the command's end
;; Entry: Done = ends
;;
;; In: DiskWsR5 = the side; R9 = the sectors of a track, with a high byte that isn't 0 for the first side always; R10
;;   and R11 = the bytes and their address.
;; Out: R9 = 0 when the controller hasn't answered.
.proc PadProgram
    movb R9, R9
    jne  SideSet
    movb @DiskWsR5, R9
    jeq  SideSet
    sbo  SIDE

    SideSet:
    ; With 16 sectors or more it is double density.
    sla  R9, 12
    jnc  Command
    sbz  SINGLE_DENSITY

    Command:
    seto R9
    movb @TransferCode, @DiskCommand

    Wait:
    ; Up to 65,536 times for the first byte, or the command's end.
    tb   BYTE_READY
    jeq  TransferCode + 10
    dec  R9
    jeq  Done
    tb   BYTE_READY
    jeq  TransferCode + 10
    tb   COMMAND_END
    jne  Wait
    jmp  Done

    Finished:
    seto R9

    WaitForEnd:
    tb   COMMAND_END
    jeq  Done
    dec  R9
    jne  WaitForEnd

    Done:
    sbo  SINGLE_DENSITY
    sbz  SIDE
    rtwp
.endproc

    secondBank

;; Selects the drive.
;;
;; In: R2 = the drive from 0; R12 = the card's CRU address.
.proc SelectDrive
    sbz  DRIVE_1
    sbz  DRIVE_1 + 1
    sbz  DRIVE_1 + 2
    sbz  DRIVE_1 + 3
    sbo  MOTOR
    ai   R12, 8
    a    R2, R12
    a    R2, R12
    sbo  0
    andi R12, $FF00
    b    *R11
.endproc

;; Looks at the drive's switch for the time of a step.
;;
;; In: R2 = the drive from 0; R12 = the card's CRU address.
;; Out: equal = 6 ms, or else 20 ms.
;; Uses: R12
.proc TestSwitch
    ori  R12, 14
    s    R2, R12
    s    R2, R12
    tb   0
    b    *R11
.endproc

;; Puts the scratchpad back.
;;
;; Uses: R6, R9
.proc RestorePad
    li   R9, Work
    li   R6, PadCode

    Next:
    mov  *R9+, *R6+
    ci   R6, PadCode + 108
    jne  Next
    b    *R11
.endproc

;; Keeps the disk's format, from the first sector in the card's RAM, or from the density.
;;
;; In: R1 = the sector; R2 = the drive from 0; R4 = the sectors of a track.
;; Out: R4 = the sectors of a track.
;; Uses: R9, R10
;; Entry: ByDensity = from the density
.proc SetFormat
    movb @BufferInRam, R10
    jeq  ByDensity

    ; A disk of double density has its number of sectors of a track in the volume information.
    cb   @DiskWsR4+1, @GoToTrack+18     ; 16
    jl   Single
    li   R10, 1440
    movb @12(R1), @DiskWsR4+1
    jlt  Return
    cb   @DiskWsR4+1, @WriteFromRam+2   ; 18
    jeq  Keep

    Sixteen:
    li   R10, 1280
    jmp  Keep

    Single:
    li   R10, 720
    li   R4, 9

    Keep:
    mov  R2, R9
    sla  R9, 2
    ai   R9, DriveSectors
    mov  R10, *R9+
    mov  R4, *R9

    Return:
    b    *R11

    ByDensity:
    cb   @DiskWsR4+1, @GoToTrack+18     ; 16
    jl   Single
    mov  R2, R9
    sla  R9, 2
    movb @DriveSectors+3(R9), R9
    jeq  Sixteen
    cb   R9, @FormatRoutine::NextSide+43 ; 9
    jeq  Sixteen
    b    *R11
.endproc

;; Keeps the scratchpad, and puts <PadProgram> there.
;;
;; Out: R2 = the drive from 0.
;; Uses: R6, R8, R10
.proc StartDisk
    mov  @FileDrive, R2
    dec  R2
    li   R8, Work
    li   R6, PadCode
    mov  R6, R10

    Keep:
    mov  *R6+, *R8+
    ci   R6, PadCode + 108
    jne  Keep
    clr  @FindingFormat
    movb @GetCatalogDrive+3, @Retries   ; 5 tries
    li   R8, PadProgramCode

    Copy:
    mov  *R8+, *R10+
    ci   R8, SelectDrive
    jne  Copy
    b    *R11
.endproc

;; Puts a program for a transfer at <TransferCode>.
;;
;; In: R8 = the program; R4 = the sectors of a track.
;; Uses: R8, R10
.proc CopyTransfer
    li   R10, TransferCode

    Next:
    mov  *R8+, *R10+
    ci   R10, TransferCode + 22
    jne  Next
    mov  R4, @TransferLeft
    b    *R11
.endproc

;; Moves the head to track 0, on the first side.
;;
;; Out: R5 = R6 = R7 = 0.
;; Uses: R10
;; Entry: HasCommand = keeps the track in R6's high half
;; Entry: Return = returns
.proc GoToTrack0
    clr  R6
    clr  R7
    clr  R5
    mov  R11, R10
    bl   @SelectDrive
    bl   @TestSwitch
    jne  Slow
    movb @GetCatalogDrive+2, @DiskCommand ; TO_TRACK_0
    jmp  HasCommand

    Slow:
    movb @WaitForDrive, @DiskCommand    ; TO_TRACK_0 + 20 ms

    HasCommand:
    movb R6, @DriveTracks(R2)

    Return:
    andi R12, $FF00
    b    *R10
.endproc

;; Moves the head to a track.
;;
;; In: R6 = the track, in the high half.
;; Uses: R10
.proc GoToTrack
    movb R6, @DiskData
    mov  R11, R10
    bl   @TestSwitch
    jne  Slow
    movb @GoToTrack+18, @DiskCommand    ; SEEK
    jmp  ToEnd

    Slow:
    movb @WriteFromRam+2, @DiskCommand  ; SEEK_20_MS

    ToEnd:
    jmp  GoToTrack0::HasCommand

    ; Not used.
    szcb R1, *R12+
    jmp  GoToTrack0::Return
.endproc

;; The loader and the utilities for assembly programs.
Utilities:
    .include "Ti99Utilities.asm"
