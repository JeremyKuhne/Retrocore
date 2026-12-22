; retrocore: style=strict
;
; TI-99/4A Disk Controller card ROM: the 8K device service routine of the PHP 1240 card
;
;; The ROM of TI's Disk Controller card in the Peripheral Expansion System, $4000-$5FEF while the card is on. Its
;; devices are DSK1, DSK2 and DSK3, and DSK, which finds the disk by its volume's name. Its subprograms, whose names are
;; one byte, give programs in GPL a disk's sectors and files, and CALL FILES sets how many files can be open.
;;
;; TI's specification (TIDISKSW) has the software in three levels:
;;
;; - Level 1 reads and writes a sector by its number from the disk's start, with the FD1771 controller's registers at
;;   $5FF0-$5FFE. <AccessSector> and <FormatDisk> are its entries.
;; - Level 2 knows files as sectors: the directory, the bit map of the sectors in use, and the clusters of a file.
;; - Level 3 has the records of files, for the operations of a peripheral access block (PAB).
;;
;; A disk has the volume information in sector 0, with the bit map from its byte `VOLUME_BITMAP`; in sector 1 the index,
;; which is the sector numbers of the files' descriptor records in the order of their names; and the records and data.
;;
;; A PAB in VDP RAM has these bytes, and the device's name in its last:
;;
;; - +0: the operation, from OPEN to STATUS.
;; - +1: the error in the first three bits, and the file's type and mode.
;; - +2: the buffer's address in VDP RAM.
;; - +4: the record's length, and +5: the number of bytes to write, or that were read.
;; - +6: the record's number, or for LOAD and SAVE the number of bytes.
;; - +8: the file's status, after STATUS.
;; - +9: the name's length, and the name.
;;
;; The top of VDP RAM belongs to the card, after the address that the console keeps at `MEMORY_TOP`. It starts with the
;; mark $AA, the top before, the high byte of the card's CRU address, and the number of files that can be open. Then
;; come the files' blocks, a stack, the drives' tracks, the volume information of the last disk and the name buffer. A
;; file's block has six bytes, its descriptor record, and its data buffer:
;;
;; - `FILE_SECTOR`: the number of the file's sector that is in the buffer, or -1.
;; - `FILE_RECORD_SECTOR`: the descriptor record's sector on the disk.
;; - `FILE_OFFSET`: the place in the buffer after the last record.
;; - `FILE_DRIVE`: the drive, and $80 for a buffer to write to the disk.
;; - +0: the descriptor record, from the file's name. The name's first byte is 0 for a block that isn't in use, and has
;;   its high bit set for a record to write to the disk.
;; - `FILE_BUFFER`: the buffer.
;;
;; The routines run in the interpreter's workspace, `GplWs`, with these registers:
;;
;; - R6: the drive, in the high half.
;; - R9: the scratchpad's address. The variables there are at offsets from it.
;; - R12: the card's CRU address.
;; - R15: the VDP's write address port.
;;
;; `call` calls a routine that ends with <ReturnFromCall>, with the return address on the stack in VDP RAM. A routine
;; that `bl` calls keeps its return address in a register. <VdpService> pushes and pops registers, and sets the VDP's
;; address from one. An error of level 2 or 3 goes from <Fail> to the caller of the card, however deep the stack is.
;;
;; The names are our own, from what the code does and TI's specifications of the card's software (TIDISKSW, TIDISKGPL).
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM.

.cpu tms9900
.org $4000

;; A jump to the next instruction, which gives the VDP time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; Calls a routine that ends with <ReturnFromCall>.
.macro call routine
    bl   @Call
    .dbyt routine
.endmacro

;; Pushes registers on the stack: any of <SAVED_R0> to <SAVED_R11>.
.macro push registers
    blwp @VDP_SERVICE(R9)
    .dbyt registers
.endmacro

;; Pops registers from the stack, the one with the lowest number first. <push> pushes that one last.
.macro pop registers
    blwp @VDP_SERVICE(R9)
    .dbyt (registers) | 1
.endmacro

;; Sets the VDP to read from the address in a register: <AT_R0> to <AT_R11>.
.macro vread register
    blwp @VDP_SERVICE(R9)
    .dbyt register | 2
.endmacro

;; Sets the VDP to write to the address in a register: <AT_R0> to <AT_R11>.
.macro vwrite register
    blwp @VDP_SERVICE(R9)
    .dbyt register | 3
.endmacro

; The registers of push and pop.
SAVED_R0 = $8000
SAVED_R1 = $4000
SAVED_R2 = $2000
SAVED_R3 = $1000
SAVED_R4 = $0800
SAVED_R5 = $0400
SAVED_R6 = $0200
SAVED_R7 = $0100
SAVED_R8 = $0080
SAVED_R11 = $0010

; The registers of vread and vwrite: their offset in the workspace, 16 times.
AT_R0 = 0 << 5
AT_R1 = 1 << 5
AT_R2 = 2 << 5
AT_R3 = 3 << 5
AT_R4 = 4 << 5
AT_R5 = 5 << 5
AT_R7 = 7 << 5
AT_R8 = 8 << 5
AT_R10 = 10 << 5
AT_R11 = 11 << 5

;; The scratchpad.
Pad = $8300

;; The GPL interpreter's workspace.
GplWs = $83E0

; The VDP's ports, from R15.
VDP_READ_DATA = $8800 - $8C02
VDP_WRITE_DATA = $8C00 - $8C02

;; The bit of a VDP address that is to write.
VDP_WRITE = $4000

; The FD1771's registers. The card inverts the data, both ways.
DiskStatus = $5FF0
DiskTrack = $5FF2
DiskData = $5FF6
DiskSetCommand = $5FF8
DiskSetTrack = $5FFA
DiskSetSector = $5FFC
DiskSetData = $5FFE

; The controller's commands, inverted.

;; $0A: to track 0, with the head down, at 20 ms a step.
TO_TRACK_0 = $F5

;; $1E: to the track in the data register, and check its number.
SEEK = $E1

;; $5A: one track in.
STEP_IN = $A5

;; $88.
READ_SECTOR = $77

;; $A8, with the data mark $FB.
WRITE_SECTOR = $57

;; $C0: the next sector's ID.
READ_ADDRESS = $3F

;; $F4.
WRITE_TRACK = $0B

;; $D0: ends the command.
FORCE_INTERRUPT = $2F

; The card's CRU outputs.

;; Runs the motors for about five seconds, when it goes to 1.
MOTOR = 1

;; Holds the processor in an access to the controller's data until it has or takes a byte, or the command ends.
WAIT = 2
HEAD = 3

;; The first of the three drives' bits.
DRIVE_1 = 4
SIDE = 7

;; The first of the three inputs that are 0 for a drive that is there.
NO_DRIVE_1 = 1

; The variables in the scratchpad, from R9.

;; TI BASIC's place in the program.
BASIC_POINTER = $832C - Pad

;; TI BASIC's next character or token.
BASIC_CHARACTER = $8342 - Pad

; The parameters and results of level 1 and the subprograms.

;; The sector, and what <FormatDisk> returns: the disk's sectors.
SECTOR = $834A - Pad

;; The drive, 1 to 3, and for <BuffersSubprogram::SetBuffers> the number of files.
DRIVE = $834C - Pad

;; Not 0 to read. For <FormatDisk> it is the number of tracks, and other subprograms have other uses for it.
READING = $834D - Pad

;; The buffer's address in VDP RAM, or a name's.
BUFFER = $834E - Pad

;; The error, or 0. On the way in it is a parameter of a subprogram, a word or a byte.
RESULT = $8350 - Pad

;; For <FormatDisk>, the number of sides.
SIDES = $8351 - Pad

;; The PAB, or 0 for a subprogram that has none. When the console calls the card, the length of the device's name.
PAB_ADDRESS = $8354 - Pad

;; The open file's block, from its descriptor record. Before there is one, the byte after the mark of the card's memory.
;; When the console calls the card, the address after the device's name.
FILE = $8356 - Pad

;; The volume information in VDP RAM.
VOLUME = $8358 - Pad

;; The vector for <VdpService>: its workspace, and its address.
VDP_SERVICE = $835A - Pad
VDP_SERVICE_PC = $835C - Pad

;; <VdpService>'s workspace, whose first eight registers it doesn't use.
VDP_SERVICE_WS = $834E - Pad

;; The stack's address in VDP RAM: <VdpService>'s R12.
STACK = $8366 - Pad

;; Its R15, the caller's status. The low byte is also `DsrListOffset`, the console's variable for the list of a header
;; that its search reads.
VDP_SERVICE_STATUS = $836C - Pad

;; The last address of VDP RAM that is free, in the console's variables.
MEMORY_TOP = $8370 - Pad

; The card's memory from <VOLUME>, in VDP RAM.

;; The drive that was used last, and then the inverted track of each drive.
DRIVE_STATUS = -10

;; The drive of the volume information, and $80 for information to write to the disk.
VOLUME_DRIVE = -1

;; The drive and name of the file that is looked for.
NAME_BUFFER = $0100

;; The bytes from <VOLUME> to the top of the card's memory.
VOLUME_TO_TOP = $010A

;; The memory for three files.
MEMORY_SIZE = $0828

;; The mark that starts a peripheral's memory.
MEMORY_MARK = $AA

; The card's memory from the byte after its mark.
FILE_COUNT = 3
FIRST_FILE = FILE_COUNT + 1 - FILE_SECTOR

; The volume information.
VOLUME_SECTORS = 10
VOLUME_BITMAP = $38
BITMAP_SIZE = 200

; A file's block, from its descriptor record.
FILE_SECTOR = -6
FILE_RECORD_SECTOR = -4
FILE_OFFSET = -2
FILE_DRIVE = -1
FILE_BUFFER = $0100
FILE_SIZE = 518

; A descriptor record.

;; $01 for a program, $02 for INTERNAL data, $08 for a protected file and $80 for records of variable length.
RECORD_FLAGS = 12

;; The records of a sector.
RECORD_DENSITY = 13

;; The sectors that the file has.
RECORD_SECTORS = 14

;; The bytes in its last sector, for a program and for records of variable length.
RECORD_END = 16
RECORD_LENGTH = 17

;; The number of records, or for those of variable length the sectors in use: the low byte first.
RECORD_COUNT = 18

;; The clusters, three bytes each.
RECORD_CLUSTERS = 28

; The errors of a PAB, for <Fail>.
WRITE_PROTECTED = $2000
BAD_ATTRIBUTE = $4000
ILLEGAL_OPERATION = $6000
OUT_OF_SPACE = $8000
PAST_END = $A000
DEVICE_ERROR = $C000
FILE_ERROR = $E000

; The errors of level 1, for <FailSector> and <Retry>.
NOT_READY = $06

;; A drive, a sector or a format that isn't possible.
BAD_REQUEST = $07
SEEK_ERROR = $11
READ_NOT_FOUND = $21
READ_CRC = $22
READ_LOST = $23

;; What was read isn't what is in memory.
NOT_VERIFIED = $28
WRITE_NOT_FOUND = $31
WRITE_LOST = $33
NO_WRITING = $34

;; In an error for <Retry>: read again the ID that shows whether the disk has a second side.
RETRY_FORMAT = 1

; The PAB's mode, in the high half of a word: UPDATE is 0.
MODE = $0600
MODE_OUTPUT = $0200
MODE_INPUT = $0400
MODE_APPEND = $0600

; The PAB's other attributes, in the high half of a word.
RELATIVE = $0100
VARIABLE = $1000

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header:
    .byte $AA, 2
    .dbyt 0                                 ; not used
    .dbyt PowerUpItem                       ; the routines at power-up
    .dbyt 0                                 ; programs: none
    .dbyt DeviceItems                       ; devices
    .dbyt SubprogramItems                   ; subprograms
    .dbyt 0                                 ; interrupt routines: none
    .dbyt 0                                 ; not used

;; The subprograms. All but FILES, for TI BASIC, are for GPL programs, with a name of one byte that no one can type.
SubprogramItems:
    .dbyt SubprogramItem11, SectorSubprogram, $0110

SubprogramItem11:
    .dbyt SubprogramItem12, FormatSubprogram, $0111

SubprogramItem12:
    .dbyt SubprogramItem13, ProtectSubprogram, $0112

SubprogramItem13:
    .dbyt SubprogramItem14, RenameSubprogram, $0113

SubprogramItem14:
    .dbyt SubprogramItem15, ReadSubprogram, $0114

SubprogramItem15:
    .dbyt SubprogramItem16, WriteSubprogram, $0115

SubprogramItem16:
    .dbyt FilesItem, BuffersSubprogram, $0116

FilesItem:
    .dbyt 0, Files
    .byte 5, "FILES"

PowerUpItem:
    .dbyt 0, PowerUp, 0

DeviceItems:
    .dbyt Dsk1Item, Device
    .byte 3, "DSK"

Dsk1Item:
    .dbyt Dsk2Item, Device::Drive1
    .byte 4, "DSK1", 0

Dsk2Item:
    .dbyt Dsk3Item, Device::Drive2
    .byte 4, "DSK2", 0

Dsk3Item:
    .dbyt 0, Device::Drive3
    .byte 4, "DSK3", 0

;; At power-up: takes the card's memory from the top of VDP RAM, clears it, and resets the controller.
;;
;; In: R12 = the card's CRU address.
.proc PowerUp
    mov  R11, R7
    stwp R9
    ai   R9, Pad - GplWs
    mov  @MEMORY_TOP(R9), R0
    mov  R0, R2
    ai   R0, -MEMORY_SIZE
    mov  R0, @MEMORY_TOP(R9)
    inc  R0
    bl   @StartWriting
    li   R1, MEMORY_SIZE

    Clear:
    clr  @VDP_WRITE_DATA(R15)
    dec  R1
    jne  Clear
    bl   @StartWriting
    li   R3, MEMORY_MARK << 8 | 3   ; and three files
    movb R3, @VDP_WRITE_DATA(R15)
    nop
    movb R2, @VDP_WRITE_DATA(R15)
    swpb R2
    movb R2, @VDP_WRITE_DATA(R15)
    nop
    movb R12, @VDP_WRITE_DATA(R15)
    swpb R3
    movb R3, @VDP_WRITE_DATA(R15)
    bl   @EnterDevice::Enter
    call ResetController
    clr  @PAB_ADDRESS(R9)

    ; Pops the return address that <Enter> pushed.
    pop  SAVED_R11
    mov  @PowerUpListOffset, @VDP_SERVICE_STATUS(R9)
    b    *R11
.endproc

;; The place of the power-up list in a header, +4, in both halves. The console's search needs it at
;; <VDP_SERVICE_STATUS> to go on to the next card, and the stack's service has changed it.
PowerUpListOffset:
    .dbyt $0404

;; Sets the VDP to write to an address.
;;
;; In: R0 = the address.
;; Out: R0 = the address, with <VDP_WRITE>.
.proc StartWriting
    ori  R0, VDP_WRITE
    swpb R0
    movb R0, *R15
    swpb R0
    movb R0, *R15
    b    *R11
.endproc

;; Reads or writes a sector, and checks a sector that it wrote. After an error that can go away it tries
;; again. It makes ten attempts at most, the last five with the head from track 0.
;;
;; In: SECTOR = the sector; DRIVE = the drive; READING = 0 to write; BUFFER = the 256 bytes in VDP RAM.
;; Out: RESULT = 0, or the error.
.proc AccessSector
    li   R4, 10

    Again:
    movb @Zero, @RESULT(R9)         ; $00
    bl   @SelectDrive

    ; The drive's track, inverted. 40 tracks are $FF to $D8, and less than that is a track that isn't known.
    bl   @PointAtTrack
    clr  R0
    movb @VDP_READ_DATA(R15), R0
    ci   R0, $D700
    jh   KnownTrack
    bl   @RestoreHead
    seto R0

    KnownTrack:
    movb R0, @DiskSetTrack
    mov  @SECTOR(R9), R1
    sbz  SIDE
    clr  R7
    ci   R1, 720
    jhe  NoSuchSector
    ci   R1, 360
    jl   FirstSide

    ; The second side has its tracks from the inside out: sector 360 is on its last one.
    ai   R1, -719
    abs  R1
    clr  R0
    div  @SectorsPerTrack, R0       ; $0009
    ai   R1, -8
    abs  R1

    ; R7 is the side, in the high half.
    sbo  SIDE
    li   R7, $0100
    jmp  Seek

    FirstSide:
    ; The volume information and the index come after a new start from track 0.
    ci   R1, 1
    jh   GetTrack
    bl   @RestoreHead

    GetTrack:
    clr  R0
    div  @SectorsPerTrack, R0       ; $0009

    Seek:
    swpb R0
    inv  R0
    bl   @SetVdpWrite               ; R2 = the place of the drive's track
    movb R0, @VDP_WRITE_DATA(R15)
    movb R0, @DiskSetData
    swpb R1
    inv  R1
    movb R1, @DiskSetSector
    cb   R0, @DiskTrack
    jeq  OnTrack
    bl   @SendCommand
    .dbyt SEEK << 8
    bl   @WaitForEnd::Test
    sla  R0, 13
    joc  SeekFailed

    OnTrack:
    ; Reads the ID of a sector that passes, for its side.
    bl   @SendCommand
    .dbyt READ_ADDRESS << 8
    sbo  WAIT
    movb @DiskData, R0              ; the track
    li   R6, 4
    movb @DiskData, R5              ; the side
    inv  R5

    SkipId:
    movb @DiskData, R0
    dec  R6
    jne  SkipId
    bl   @WaitForEnd
    sla  R0, 13
    joc  NotFound                   ; the ID wasn't found
    jlt  BadCheck
    sla  R0, 2
    joc  LostData

    ; Another side than the one that was asked: the drive has only one.
    cb   R7, R5
    jeq  RightSide
    bl   @FailSector
    .dbyt NOT_READY << 8

    SeekFailed:
    bl   @Retry
    .dbyt SEEK_ERROR << 8

    NoSuchSector:
    bl   @FailSector
    .dbyt BAD_REQUEST << 8

    NotFound:
    bl   @Retry
    .dbyt READ_NOT_FOUND << 8

    BadCheck:
    bl   @Retry
    .dbyt READ_CRC << 8

    LostData:
    bl   @Retry
    .dbyt READ_LOST << 8

    RightSide:
    movb R1, @DiskSetSector
    mov  @BUFFER(R9), R2
    movb @READING(R9), R0
    jeq  WriteIt
    bl   @SetVdpWrite

    ReadIt:
    bl   @SendCommand
    .dbyt READ_SECTOR << 8
    li   R6, 256
    seto R5                         ; for the comparison, not the same yet
    sbo  WAIT
    movb @READING(R9), R0
    jne  ReadTwo

    ; Compares the disk's sector with the one in memory. The controller's data is inverted: the first
    ; byte's inverse and memory's byte add up to $FF. From that $FF, clearing the bits of the second's inverse and
    ; taking away memory's byte leaves 0.
    clr  R0

    CompareTwo:
    movb @DiskData, R0
    ab   @VDP_READ_DATA(R15), R0
    ci   R0, $FF00
    jne  ReadEnd
    szcb @DiskData, R0
    sb   @VDP_READ_DATA(R15), R0
    jne  ReadEnd
    dect R6
    jne  CompareTwo
    jmp  Same

    ReadTwo:
    movb @DiskData, R0
    inv  R0
    movb R0, @VDP_WRITE_DATA(R15)
    movb @DiskData, R0
    inv  R0
    movb R0, @VDP_WRITE_DATA(R15)
    dect R6
    jne  ReadTwo

    Same:
    clr  R5

    ReadEnd:
    bl   @WaitForEnd
    sla  R0, 13
    joc  ReadNotFound
    jlt  ReadBadCheck
    mov  R5, R5
    jne  Different
    sla  R0, 2
    joc  ReadLostData
    b    @ReturnFromCall

    ReadNotFound:
    bl   @Retry
    .dbyt READ_NOT_FOUND << 8

    ReadBadCheck:
    bl   @Retry
    .dbyt READ_CRC << 8

    ReadLostData:
    bl   @Retry
    .dbyt READ_LOST << 8

    Different:
    bl   @Retry
    .dbyt NOT_VERIFIED << 8

    WriteIt:
    bl   @SetVdpWrite::SetVdpRead
    bl   @SendCommand
    .dbyt WRITE_SECTOR << 8
    li   R6, 256
    sbo  WAIT

    WriteTwo:
    movb @VDP_READ_DATA(R15), R0
    inv  R0
    movb R0, @DiskSetData
    movb @VDP_READ_DATA(R15), R0
    inv  R0
    movb R0, @DiskSetData
    dect R6
    jne  WriteTwo
    bl   @WaitForEnd
    sla  R0, 11
    joc  WriteProtected
    sla  R0, 2
    joc  WriteNotFound
    sla  R0, 2
    joc  WriteLostData

    ; Reads the sector, to compare it.
    bl   @SetVdpWrite::SetVdpRead
    jmp  ReadIt

    WriteProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8

    WriteNotFound:
    bl   @Retry
    .dbyt WRITE_NOT_FOUND << 8

    WriteLostData:
    bl   @Retry
    .dbyt WRITE_LOST << 8
.endproc

;; Formats a disk: writes its tracks, with 9 sectors of 256 bytes, and finds out whether it has a second side.
;;
;; In: DRIVE = the drive, with the version of the format in the high four bits: 0 or 1; READING = the number of tracks;
;; BUFFER = 3,300 bytes in VDP RAM; SIDES = the number of sides.
;; Out: SECTOR = the disk's sectors; READING = the sectors of a track; SIDES = the sides that the disk has; RESULT = 0,
;; or the error.
.proc FormatDisk
    clr  @SECTOR(R9)
    movb @DRIVE(R9), R8
    srl  R8, 12
    jeq  GoodVersion
    c    R8, @One                   ; $0001
    jeq  GoodVersion
    bl   @FailSector
    .dbyt BAD_REQUEST << 8

    GoodVersion:
    szcb @VersionBits, @DRIVE(R9)   ; $F0

    ; SECTOR is not 0 for two sides.
    cb   @SIDES(R9), @TwoSides      ; $02
    jne  OneSide
    seto @SECTOR(R9)

    OneSide:
    movb @Zero, @RESULT(R9)         ; $00
    bl   @SelectDrive
    bl   @RestoreHead

    ; R3 is the track, in the high half, and R7 the side.
    clr  R3

    NextTrack:
    mov  @SECTOR(R9), @SECTOR(R9)
    jeq  FirstSide
    sbo  SIDE
    li   R7, $0100
    bl   @FormatTrack

    FirstSide:
    sbz  SIDE
    clr  R7
    bl   @FormatTrack
    bl   @SendCommand
    .dbyt STEP_IN << 8
    bl   @WaitForEnd::Test
    ai   R3, $0100
    cb   R3, @READING(R9)
    jne  NextTrack
    mov  @SECTOR(R9), @SECTOR(R9)
    jeq  HasOneSide

    ; Reads an ID from the second side. On a disk with one side the head finds the first side's again.
    sbo  SIDE
    li   R4, 10

    ReadId:
    bl   @RestoreHead
    mov  @BUFFER(R9), R2
    bl   @SetVdpWrite
    bl   @SendCommand
    .dbyt READ_ADDRESS << 8
    li   R6, 6
    sbo  WAIT

    NextByte:
    movb @DiskData, R0
    inv  R0
    movb R0, @VDP_WRITE_DATA(R15)
    movb @DiskData, R0
    inv  R0
    movb R0, @VDP_WRITE_DATA(R15)
    dect R6
    jne  NextByte
    bl   @WaitForEnd
    sla  R0, 13
    joc  IdNotFound
    jlt  IdBadCheck
    sla  R0, 2
    joc  IdLostData
    mov  @BUFFER(R9), R2            ; the ID's second byte: the side
    inc  R2
    bl   @SetVdpWrite::SetVdpRead
    clr  R0
    movb @VDP_READ_DATA(R15), R0
    jeq  HasOneSide
    movb @READING(R9), R0
    sla  R0, 1
    jmp  CountSectors

    HasOneSide:
    movb @One+1, @SIDES(R9)         ; $01
    movb @READING(R9), R0

    CountSectors:
    srl  R0, 8
    mpy  @SectorsPerTrack, R0       ; $0009
    mov  R1, @SECTOR(R9)
    movb @SectorsPerTrack+1, @READING(R9) ; $09
    b    @ReturnFromCall

    IdNotFound:
    bl   @Retry
    .dbyt READ_NOT_FOUND << 8 | RETRY_FORMAT

    IdBadCheck:
    bl   @Retry
    .dbyt READ_CRC << 8 | RETRY_FORMAT

    IdLostData:
    bl   @Retry
    .dbyt READ_LOST << 8 | RETRY_FORMAT
.endproc

;; Writes a track on one side, from a copy in VDP RAM of all its bytes, gaps and marks as well.
;;
;; In: R3 = the track, in the high half; R7 = the side, in the high half; BUFFER = the place for the copy.
.proc FormatTrack
    mov  R11, R8
    mov  @BUFFER(R9), R2
    bl   @SetVdpWrite
    li   R6, 22
    clr  R2                         ; the place in the track
    jmp  NextZero

    NextSector:
    li   R6, 6

    NextZero:
    movb @Zero, @VDP_WRITE_DATA(R15) ; $00
    dec  R6
    jne  NextZero
    movb @IdMark, @VDP_WRITE_DATA(R15) ; $FE
    nop
    movb R3, @VDP_WRITE_DATA(R15)
    nop
    movb R7, @VDP_WRITE_DATA(R15)

    ; The sector's number, from the track's times 6, or 3 on the second side, and the place in the track. It makes the
    ; sectors of a track start later than those of the one before, to give the head time to step.
    movb R3, R0
    srl  R0, 8
    swpb R7
    mpy  @TrackSkew+1(R7), R0
    swpb R7
    a    R2, R1
    div  @SectorsPerTrack, R0       ; $0009
    movb @SectorOrder(R1), @VDP_WRITE_DATA(R15)
    li   R6, SectorHead - WriteCheck

    NextHead:
    movb @WriteCheck(R6), @VDP_WRITE_DATA(R15)
    inc  R6
    jne  NextHead
    li   R0, $E5E5
    bl   @FillVdp
    .dbyt 256                       ; the data
    movb @WriteCheck, @VDP_WRITE_DATA(R15) ; $F7
    seto R0
    bl   @FillVdp
    .dbyt 45                        ; the gap after the sector
    inc  R2
    ci   R2, 9
    jne  NextSector

    ; The last gap.
    bl   @FillVdp
    .dbyt 231
    li   R4, 3

    WriteTrack:
    ; Only the high half of the copy's address comes from <BUFFER>. The low half is 9, from R2.
    movb @BUFFER(R9), R2
    bl   @SetVdpWrite::SetVdpRead
    bl   @SendCommand
    .dbyt WRITE_TRACK << 8
    li   R6, 3235
    sbo  WAIT

    WriteTwo:
    movb @VDP_READ_DATA(R15), R0
    inv  R0
    movb R0, @DiskSetData
    movb @VDP_READ_DATA(R15), R0
    inv  R0
    movb R0, @DiskSetData
    dect R6
    jgt  WriteTwo
    bl   @WaitForEnd
    sla  R0, 11
    jnc  NotProtected
    b    @AccessSector::WriteProtected

    NotProtected:
    sla  R0, 4
    jnc  Written
    dec  R4
    jne  WriteTrack
    bl   @FailSector
    .dbyt WRITE_LOST << 8

    Written:
    b    *R8
.endproc

;; Writes a byte to VDP RAM again and again, at the VDP's address. The word after the call is the number.
;;
;; In: R0 = the byte, in the high half.
.proc FillVdp
    mov  *R11+, R6

    Next:
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R6
    jne  Next
    b    *R11
.endproc

;; Waits for the end of the controller's command.
;;
;; Out: R0 = the controller's status, with bit 1 of it in the lowest bit.
.proc WaitForEnd
    sbz  WAIT

    Test:
    movb @DiskStatus, R0
    inv  R0
    jlt  DriveNotReady              ; the drive isn't ready
    src  R0, 9                      ; carry = the controller is busy
    joc  Test
    b    *R11

    DriveNotReady:
    bl   @FailSector
    .dbyt NOT_READY << 8
.endproc

;; Selects a drive.
;;
;; In: DRIVE = the drive, 1 to 3.
.proc SelectDrive
    mov  R11, R7
    mov  @VOLUME(R9), R2
    ai   R2, DRIVE_STATUS
    bl   @SetVdpWrite::SetVdpRead
    movb @VDP_READ_DATA(R15), R0

    ; R5 is 0 for the drive that was used last.
    clr  R5
    cb   R0, @DRIVE(R9)
    jeq  Remember
    seto R5

    Remember:
    clr  R0
    movb @DRIVE(R9), R0
    jeq  NoSuchDrive
    bl   @SetVdpWrite
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    ci   R0, 3
    jh   NoSuchDrive

    ; The drive's bit: $0100, $0200 or $0400.
    li   R2, $0080
    sla  R2, 0
    ai   R12, DRIVE_1 << 1
    mov  R5, R5
    jeq  Select
    ldcr @Select-1, 3               ; 0: no drive
    ai   R12, -((DRIVE_1 - NO_DRIVE_1) << 1)
    stcr R0, 3
    ai   R12, (DRIVE_1 - NO_DRIVE_1) << 1
    czc  R2, R0
    jeq  Select

    ; There is no such drive.
    clr  R0
    mov  @VOLUME(R9), R2
    ai   R2, DRIVE_STATUS
    bl   @SetVdpWrite
    movb R0, @VDP_WRITE_DATA(R15)
    ai   R12, -(DRIVE_1 << 1)
    bl   @FailSector
    .dbyt NOT_READY << 8

    Select:
    ldcr R2, 3
    ai   R12, -(DRIVE_1 << 1)
    mov  R5, R5
    jeq  SameDrive

    ; Another drive: gives it time.
    li   R0, 3000

    Pause:
    src  R5, 4
    src  R5, 4
    dec  R0
    jne  Pause

    SameDrive:
    b    *R7

    NoSuchDrive:
    bl   @FailSector
    .dbyt BAD_REQUEST << 8
.endproc

;; Moves the head to track 0.
.proc RestoreHead
    mov  R11, R8
    bl   @SendCommand
    .dbyt TO_TRACK_0 << 8
    bl   @WaitForEnd::Test
    bl   @CheckTrack0
    bl   @PointAtTrack
    bl   @SetVdpWrite
    movb @SectorHead+6, @VDP_WRITE_DATA(R15) ; track 0, inverted
    b    *R8
.endproc

;; Checks that the head is on track 0, by the controller's status.
.proc CheckTrack0
    movb @DiskStatus, R0
    inv  R0
    sla  R0, 6
    joc  OnTrack0
    b    @WaitForEnd::DriveNotReady

    OnTrack0:
    b    *R11
.endproc

;; Lets go of the drives, stops the controller's command, and forgets the drives' tracks.
.proc ResetController
    ai   R12, DRIVE_1 << 1
    ldcr @Zero, 4                   ; no drive
    ai   R12, -(DRIVE_1 << 1)
    sbz  MOTOR
    sbo  MOTOR
    movb @FailSector::WaitForStop-2, @DiskSetCommand ; FORCE_INTERRUPT
    mov  @VOLUME(R9), R2
    ai   R2, DRIVE_STATUS
    bl   @SetVdpWrite
    li   R0, 4

    Forget:
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R0
    jne  Forget
    bl   @WaitForEnd
    movb @Zero, @RESULT(R9)         ; $00
    b    @ReturnFromCall
.endproc

;; Starts <AccessSector> again after an error, or fails with it after the last time. The word after the call is the
;; error, with <RETRY_FORMAT> to go on in <FormatDisk>.
;;
;; In: R4 = the attempts that are left, with the one that failed.
.proc Retry
    dec  R4
    jeq  FailSector
    mov  *R11, R11
    src  R11, 1
    jnc  TrySector
    b    @FormatDisk::ReadId

    TrySector:
    ci   R4, 5
    jh   TryAgain
    bl   @RestoreHead

    TryAgain:
    b    @AccessSector::Again
.endproc

;; Ends level 1 with an error, in the high half of the word after the call.
.proc FailSector
    mov  *R11, R0
    movb R0, @RESULT(R9)
    ci   R0, NOT_READY << 8
    jne  Leave

    ; A drive that isn't ready: stops the command.
    bl   @SendCommand
    .dbyt FORCE_INTERRUPT << 8

    WaitForStop:
    movb @DiskStatus, R0
    src  R0, 9
    jnc  WaitForStop

    Leave:
    b    @ReturnFromCall
.endproc

;; Starts the motors and the head, waits if they were off, and gives the controller the command in the word after the
;; call.
.proc SendCommand
    mov  *R11+, R0
    movb @DiskStatus, R6
    sla  R6, 1
    sbz  MOTOR
    sbo  MOTOR
    joc  Ready                      ; the drive was ready
    li   R6, 30000

    Pause:
    src  R5, 4
    src  R5, 4
    dec  R6
    jne  Pause

    Ready:
    movb R0, @DiskSetCommand
    sbo  HEAD
    src  R5, 8
    src  R5, 8
    b    *R11
.endproc

;; Sets the VDP to read the track of a drive.
;;
;; In: DRIVE = the drive.
;; Out: R2 = the address in VDP RAM.
.proc PointAtTrack
    clr  R0
    movb @DRIVE(R9), R0
    jeq  NoSuchDrive
    swpb R0
    ci   R0, 3
    jh   NoSuchDrive
    mov  @VOLUME(R9), R2
    ai   R2, DRIVE_STATUS
    a    R0, R2
    b    @SetVdpWrite::SetVdpRead

    NoSuchDrive:
    bl   @FailSector
    .dbyt BAD_REQUEST << 8
.endproc

;; Sets the VDP to write to an address.
;;
;; In: R2 = the address.
;; Out: R2 = the address, without the bit to write.
.proc SetVdpWrite
    ori  R2, VDP_WRITE
    andi R2, $7FFF
    jmp  Send

    ;; Sets the VDP to read from an address.
    ;;
    ;; In: R2 = the address.
    SetVdpRead:
    andi R2, $3FFF

    Send:
    swpb R2
    movb R2, *R15
    swpb R2
    movb R2, *R15
    andi R2, $3FFF
    b    *R11
.endproc

;; 0 as a byte, and 1 as a word.
Zero:

One:
    .dbyt 1

SectorsPerTrack:
    .dbyt 9

;; How much further into <SectorOrder> a track starts than the one before, for each side.
TrackSkew:
    .dbyt 6, 3

VersionBits:
    .byte $F0

;; The mark that starts a sector's ID.
IdMark:
    .byte $FE

;; What follows a sector's number in its ID: the length, for 256 bytes, and the ID's check. Then come a gap and the mark
;; of the data.
SectorHead:
    .byte 1, $F7
    .res 11, $FF
    .res 6, 0
    .byte $FB

;; The byte that makes the controller write the check of what came before.
WriteCheck:
    .byte $F7

;; The sectors in their order on a track.
SectorOrder:
    .byte 0, 7, 5, 3, 1, 8, 6, 4

;; The last one, and the 2 that <FormatDisk> compares the sides with.
TwoSides:
    .byte 2

;; Calls the routine in the word after the call, with the return address on the stack.
.proc Call
    dect @STACK(R9)
    mov  @STACK(R9), R10
    vwrite AT_R10
    mov  *R11+, R10
    swpb R11
    movb R11, @VDP_WRITE_DATA(R15)
    swpb R11
    movb R11, @VDP_WRITE_DATA(R15)
    b    *R10
.endproc

;; Returns from a routine that `call` called.
.proc ReturnFromCall
    mov  @STACK(R9), R11
    vread AT_R11
    movb @VDP_READ_DATA(R15), R11
    swpb R11
    movb @VDP_READ_DATA(R15), R11
    inct @STACK(R9)
    b    *R11
.endproc

;; Does what the word after the `blwp` asks, for <push>, <pop>, <vread> and <vwrite>. The last two bits are the routine
;; in <VdpServices>. The others are the registers to push or pop, from R0 in the highest to R11, or the offset in the
;; caller's workspace of the register with the address.
;;
;; In: R12 = the stack; R13 = the caller's workspace.
.proc VdpService
    mov  R13, R10
    mov  *R14+, R8
    mov  R8, R9
    srl  R9, 4
    andi R8, 3
    a    R8, R8

    ; The caller's R15.
    mov  @15 * 2(R13), R11
    mov  @VdpServices(R8), R8
    b    *R8
.endproc

VdpServices:
    .dbyt Push
    .dbyt Pop
    .dbyt SetReadAddress
    .dbyt SetWriteAddress

.proc Push
    ai   R10, 11 * 2

    Next:
    srl  R9, 1
    jnc  Skip
    dect R12
    mov  *R10, R8
    swpb R12
    movb R12, *R11
    swpb R12
    ori  R12, VDP_WRITE
    movb R12, *R11
    swpb R8
    movb R8, @VDP_WRITE_DATA(R11)
    swpb R8
    movb R8, @VDP_WRITE_DATA(R11)
    mov  R9, R9
    jeq  Pop::Done

    Skip:
    dect R10
    jmp  Next
.endproc

.proc Pop
    sla  R9, 4

    Next:
    sla  R9, 1
    jnc  Skip
    swpb R12
    movb R12, *R11
    swpb R12
    andi R12, $3FFF
    movb R12, *R11
    nop
    movb @VDP_READ_DATA(R11), R8
    swpb R8
    movb @VDP_READ_DATA(R11), R8
    mov  R8, *R10
    inct R12
    mov  R9, R9
    jeq  Done

    Skip:
    inct R10
    jmp  Next

    Done:
    rtwp
.endproc

.proc SetWriteAddress
    a    R13, R9
    mov  *R9, R8
    ori  R8, VDP_WRITE
    jmp  SetReadAddress::Send
.endproc

.proc SetReadAddress
    a    R13, R9
    mov  *R9, R8
    andi R8, $3FFF

    Send:
    swpb R8
    movb R8, *R11
    swpb R8
    movb R8, *R11
    rtwp
.endproc

;; Starts a routine of the card, whose return address goes on the stack: it finds the card's memory in VDP RAM, and the
;; PAB. A routine that starts here returns past the word after its call, as one that did its work does. One that
;; starts at <EnterDevice::Enter> returns to that word.
;;
;; In: R7 = the return address; PAB_ADDRESS = the length of the device's name; FILE = the address after it.
;; Out: R2 = the length of the rest of the name; R3 = the address after the device's name; R9 = the scratchpad.
.proc EnterDevice
    inct R7

    Enter:
    mov  R11, R10
    stwp R9
    ai   R9, Pad - GplWs
    li   R0, VdpService
    mov  R0, @VDP_SERVICE_PC(R9)
    mov  R9, R0
    ai   R0, VDP_SERVICE_WS
    mov  R0, @VDP_SERVICE(R9)

    ; The memory of the peripherals is a list, each with the top before it. The card's own has its CRU address.
    mov  @MEMORY_TOP(R9), R8

    NextMemory:
    inct R8
    bl   @ReadWord
    mov  R8, R2
    mov  R0, R8
    movb @VDP_READ_DATA(R15), R1
    cb   R12, R1
    jne  NextMemory
    ai   R8, -VOLUME_TO_TOP
    mov  R8, @VOLUME(R9)
    ai   R8, DRIVE_STATUS
    mov  R8, @STACK(R9)
    push SAVED_R7

    ; The name's length is in the byte before the name, at +9 in the PAB.
    mov  @FILE(R9), R7
    mov  R7, R3
    s    @PAB_ADDRESS(R9), R7
    mov  R2, @FILE(R9)
    dec  R7
    clr  R2
    vread AT_R7
    movb @VDP_READ_DATA(R15), R2
    swpb R2
    s    @PAB_ADDRESS(R9), R2
    ai   R7, -9
    mov  R7, @PAB_ADDRESS(R9)
    b    *R10
.endproc

;; Makes the file that the PAB or <SetName> names, or empties one that exists, and opens it. The caller fills in the
;; descriptor record.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the
;; period before the file's name or what <FindVolume> put there; R6 = the drive.
;; Out: FILE = the file's block.
.proc CreateFile
    call OpenFile

    ;; Goes on after <OpenFile>.
    ;;
    ;; In: R4 = 0 for a file that exists.
    MakeOrEmpty:
    mov  R4, R4
    jne  MakeFile
    call FreeFile
    jmp  ClearRecord

    ;; Goes on with a file that doesn't exist.
    ;;
    ;; In: R8 = the place in the index.
    MakeFile:
    bl   @InsertIndexEntry
    seto R1                         ; from the first sector on
    call AllocateSector
    mov  R0, R0
    jne  GotRecord

    ; There is no free sector.
    bl   @Fail
    .dbyt OUT_OF_SPACE

    GotRecord:
    ; The new record's sector goes into the index and the file's block.
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    mov  @FILE(R9), R1
    ai   R1, FILE_RECORD_SECTOR
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    ai   R1, FILE_DRIVE - FILE_RECORD_SECTOR
    vwrite AT_R1
    movb R6, @VDP_WRITE_DATA(R15)
    clr  R2                         ; to write
    inc  R1
    call ReadIndex::Access

    ; Writes the volume information, with the bit map.
    mov  @VOLUME(R9), R5
    clr  R4
    call AccessDisk

    ; Copies the name to the descriptor record.
    mov  R5, R3
    ai   R3, NAME_BUFFER + 1
    li   R2, 10

    NextCharacter:
    vread AT_R3
    movb @VDP_READ_DATA(R15), R0
    inc  R3
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    inc  R1
    dec  R2
    jne  NextCharacter

    ClearRecord:
    ; Clears the rest of it, byte by byte, with the high half of the counter.
    mov  @FILE(R9), R1
    ai   R1, 10
    li   R2, 256 - 10
    vwrite AT_R1

    NextByte:
    movb R2, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  NextByte
    jmp  SaveRecord::Write
.endproc

;; Writes the open file's descriptor record to the disk if it changed.
.proc SaveRecord
    mov  @FILE(R9), R5
    vread AT_R5
    movb @VDP_READ_DATA(R15), R4
    jlt  Changed
    jmp  Done

    Changed:
    andi R4, $7F00
    vwrite AT_R5
    movb R4, @VDP_WRITE_DATA(R15)

    Write:
    clr  R2
    b    @AccessRecord

    Done:
    b    @ReturnFromCall
.endproc

;; Writes what changed to the disk, and frees the file's block.
.proc CloseFile
    call SaveBuffer
    call SaveRecord

    Release:
    mov  @FILE(R9), R5

    FreeBlock:
    clr  R6
    vwrite AT_R5
    movb R6, @VDP_WRITE_DATA(R15)
    b    @GetVolume
.endproc

;; Writes the open file's buffer to the disk if it changed.
.proc SaveBuffer
    mov  @FILE(R9), R4
    dec  R4
    vread AT_R4
    movb @VDP_READ_DATA(R15), R1
    jlt  Changed
    jmp  Done

    Changed:
    andi R1, $7F00
    vwrite AT_R4
    movb R1, @VDP_WRITE_DATA(R15)
    ai   R4, FILE_SECTOR - FILE_DRIVE
    vread AT_R4
    movb @VDP_READ_DATA(R15), R3
    swpb R3
    movb @VDP_READ_DATA(R15), R3
    swpb R3
    mov  R4, R7
    ai   R7, FILE_BUFFER - FILE_SECTOR
    jmp  WriteFileSector

    Done:
    b    @ReturnFromCall
.endproc

;; Frees the open file's sectors, all but its descriptor record. A protected file is an error.
.proc FreeFile
    mov  @FILE(R9), R2
    ai   R2, RECORD_FLAGS
    vread AT_R2
    movb @VDP_READ_DATA(R15), R0
    andi R0, $0800
    jeq  NotProtected
    bl   @Fail
    .dbyt WRITE_PROTECTED

    NotProtected:
    mov  @FILE(R9), R8
    ai   R8, RECORD_CLUSTERS
    seto R4                         ; the last sector of the cluster before

    NextCluster:
    bl   @GetCluster
    ai   R8, 3
    mov  R1, R1
    jeq  Done

    ; The cluster's sectors: the difference between its last one's number in the file and that of the one before.
    mov  R2, R0
    s    R4, R2
    mov  R0, R4
    call FreeSector::FreeSectors
    mov  R8, R1
    s    @FILE(R9), R1
    ci   R1, FILE_BUFFER
    jne  NextCluster

    Done:
    b    @ReturnFromCall
.endproc

;; Reads a sector of the open file by its number in the file.
;;
;; In: R3 = the number; R7 = the buffer in VDP RAM.
.proc ReadFileSector
    bl   @ReadFileWord
    .dbyt RECORD_SECTORS
    c    R0, R3
    jh   InFile
    bl   @Fail
    .dbyt PAST_END

    InFile:
    call FindCluster
    a    R1, R4
    seto R2                         ; to read

    ;; Reads or writes the sector.
    ;;
    ;; In: R2 = not 0 in the low half to read; R4 = the sector on the disk; R7 = the buffer in VDP RAM.
    Transfer:
    mov  R7, R5
    b    @AccessDisk
.endproc

;; Writes a sector of the open file by its number in the file, and makes the file larger if need be.
;;
;; In: R3 = the number; R7 = the buffer in VDP RAM.
.proc WriteFileSector
    push SAVED_R0 | SAVED_R7
    call ExtendFile
    pop  SAVED_R0 | SAVED_R7
    clr  R2
    jmp  ReadFileSector::Transfer
.endproc

;; Makes the open file at least so large that it has a sector, and finds that one.
;;
;; In: R3 = the sector's number in the file.
;; Out: R4 = the sector on the disk.
.proc ExtendFile
    bl   @ReadFileWord
    .dbyt RECORD_SECTORS
    c    R0, R3
    jh   HasSector

    ; Goes to the last cluster. R5 is the sector that is wanted, and R3 the last one that there is, or 0.
    mov  R0, R0
    jeq  FindLast
    dec  R0

    FindLast:
    mov  R3, R5
    mov  R0, R3
    call FindCluster
    push SAVED_R1
    a    R4, R1
    mov  R5, R4

    NextSector:
    ; Allocates the sector after the one in R1, or if it is in use the next free one. For an empty file R1 is 0.
    call AllocateSector
    mov  R0, R0
    jne  GotSector

    ; The disk is full: keeps what there is.
    mov  R2, R5
    bl   @StoreCluster
    jmp  NoSpace

    GotSector:
    mov  R1, R1
    jeq  FirstCluster
    inc  R1
    c    R0, R1
    jeq  SameCluster
    pop  SAVED_R1                   ; the cluster's first sector

    ; The sector isn't the next one: starts another cluster.
    push SAVED_R0 | SAVED_R2
    bl   @PutCluster
    pop  SAVED_R0 | SAVED_R2
    ai   R8, 3
    mov  R8, R1
    s    @FILE(R9), R1
    ci   R1, FILE_BUFFER
    jne  StartCluster

    ; The descriptor record has no room for another.
    call FreeSector

    NoSpace:
    b    @OpenFile::NoSpace

    StartCluster:
    mov  R0, R1
    push SAVED_R1

    SameCluster:
    jmp  Allocated

    FirstCluster:
    pop  SAVED_R1
    push SAVED_R0
    seto R2                         ; before the cluster's first

    Allocated:
    mov  R0, R1                     ; the sector to go on after
    inc  R2
    c    R2, R4
    jne  NextSector
    mov  R4, R5
    bl   @StoreCluster
    jmp  Done

    HasSector:
    call FindCluster
    a    R1, R4

    Done:
    b    @ReturnFromCall
.endproc

;; Puts a cluster and the file's size in the descriptor record.
;;
;; The cluster's first sector is on the stack.
;;
;; In: R1 = the last sector's number on the disk; R2 = the cluster's last sector in the file; R5 = the file's last
;; sector; R8 = the cluster's place.
;; Out: R4 = R1.
.proc StoreCluster
    mov  R11, R10
    mov  R1, R4
    pop  SAVED_R1
    mov  R1, R1
    jeq  Done
    bl   @PutCluster
    mov  @FILE(R9), R2
    vread AT_R2
    movb @VDP_READ_DATA(R15), R1
    ori  R1, $8000                  ; changed
    vwrite AT_R2
    movb R1, @VDP_WRITE_DATA(R15)
    ai   R2, RECORD_SECTORS
    inc  R5
    vwrite AT_R2
    movb R5, @VDP_WRITE_DATA(R15)
    swpb R5
    movb R5, @VDP_WRITE_DATA(R15)

    Done:
    b    *R10
.endproc

;; Finds the cluster of a sector of the open file.
;;
;; In: R3 = the sector's number in the file.
;; Out: R1 = the cluster's first sector, or 0 in an empty file; R2 = its last one's number in the file; R4 = the
;; sector's place in the cluster; R8 = the place of the cluster in the descriptor record.
.proc FindCluster
    mov  @FILE(R9), R8
    ai   R8, RECORD_CLUSTERS
    mov  R3, R4

    Next:
    bl   @GetCluster
    c    R2, R3
    jlt  NotThis
    jmp  Done

    NotThis:
    ai   R8, 3
    mov  R3, R4
    s    R2, R4
    dec  R4
    jmp  Next

    Done:
    b    @ReturnFromCall
.endproc

;; DELETE: takes the file out of the index and frees its sectors. A file that doesn't exist is no error.
.proc Delete
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    call OpenFile::TakeBlock
    mov  R4, R4
    jeq  Remove
    b    @ReturnFromCall            ; there is no such file

    IsOpen:
    inc  R1
    mov  R1, @FILE(R9)
    call ReadIndex

    ; Finds the file's place in the index, by its descriptor record's sector.
    bl   @ReadFileWord
    .dbyt FILE_RECORD_SECTOR & $FFFF
    mov  R0, R3
    mov  R5, R8

    NextEntry:
    bl   @ReadWord
    inct R8
    c    R0, R3
    jne  NextEntry
    dect R8

    Remove:
    push SAVED_R8
    call FreeFile
    pop  SAVED_R8
    bl   @RemoveIndexEntry
    clr  R2
    call ReadIndex::Access
    bl   @ReadFileWord
    .dbyt FILE_RECORD_SECTOR & $FFFF
    call FreeSector
    b    @CloseFile::Release
.endproc

;; Takes an entry out of the index, in the open file's buffer.
;;
;; In: R8 = its place.
;; Out: R5 = the buffer.
.proc RemoveIndexEntry
    mov  @FILE(R9), R5
    ai   R5, FILE_BUFFER
    mov  R5, R3
    ai   R3, 256
    mov  R8, R2
    inct R2

    NextByte:
    vread AT_R2
    movb @VDP_READ_DATA(R15), R0
    inc  R2
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    inc  R8
    c    R2, R3
    jne  NextByte
    b    *R11
.endproc

;; Makes room for an entry in the index, in the open file's buffer. It is full when its last entry but one is in use.
;; The new entry's place must be before that one: from there, the loop would go through all of VDP RAM.
;;
;; In: R8 = the entry's place.
.proc InsertIndexEntry
    mov  R11, R10
    mov  R8, R1
    bl   @ReadFileWord
    .dbyt FILE_BUFFER + 252
    mov  R0, R0
    jeq  NextByte
    b    @OpenFile::NoSpace

    NextByte:
    dec  R8
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    inct R8
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    dect R8
    c    R8, R1
    jne  NextByte
    b    *R10
.endproc

;; Compares bytes in VDP RAM with the ones from <NAME_BUFFER>. A byte's high bit, which has the changes to write to the
;; disk, doesn't count.
;;
;; In: R1 = the bytes; R4 = how many.
;; Out: R4 = 0 if they are the same; R0 = the first one that isn't; R3 = the name buffer's one there.
.proc CompareName
    mov  @VOLUME(R9), R2
    ai   R2, NAME_BUFFER

    Next:
    vread AT_R1
    movb @VDP_READ_DATA(R15), R0
    andi R0, $7FFF
    vread AT_R2
    movb @VDP_READ_DATA(R15), R3
    cb   R0, R3
    jne  Done
    inc  R1
    inc  R2
    dec  R4
    jne  Next

    Done:
    b    *R11
.endproc

;; Reads a word of the PAB. The word after the call is its place.
;;
;; Out: R0 = the word; R8 = its address.
.proc ReadPabWord
    mov  @PAB_ADDRESS(R9), R8
    jmp  ReadFileWord::AddOffset
.endproc

;; Reads a word of the open file's block. The word after the call is its place.
;;
;; Out: R0 = the word; R8 = its address.
.proc ReadFileWord
    mov  @FILE(R9), R8

    ;; Reads a word after the address in R8.
    AddOffset:
    a    *R11+, R8
.endproc

;; Reads a word of VDP RAM.
;;
;; In: R8 = the address.
;; Out: R0 = the word.
.proc ReadWord
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    swpb R0
    movb @VDP_READ_DATA(R15), R0
    src  R0, 8
    b    *R11
.endproc

;; Finds the drive of the volume whose name follows DSK in the PAB, and changes the period after the name to the drive
;; with the high bit set, which then takes the search's place.
;;
;; In: R2 = the characters after the device's name; R3 = the address of the first, a period.
;; Out: R6 = the drive; R2 and R3 = the same for the file's name, with the drive in the
;; period's place.
.proc FindVolume
    mov  @VOLUME(R9), R1
    ai   R1, NAME_BUFFER
    bl   @CopyName
    push SAVED_R2 | SAVED_R3
    mov  R0, R0
    jlt  HasDrive
    jmp  SearchDrives

    HasDrive:
    mov  R0, R6
    andi R6, $0300
    jeq  CopyName::BadName
    jmp  Done

    SearchDrives:
    ; Writes a changed bit map, as the volume information gets other drives' ones.
    clr  R6
    call GetVolume

    NextDrive:
    ai   R6, $0100
    seto R7                         ; an error isn't the end of the search
    seto R2
    clr  R4
    call AccessDisk::KeepErrors
    mov  R7, R7
    jne  NotThisOne
    li   R4, 10
    mov  @VOLUME(R9), R1
    push SAVED_R1 | SAVED_R2 | SAVED_R3
    bl   @CompareName
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3
    mov  R4, R4
    jne  NotThisOne
    mov  R6, R0
    ori  R0, $8000
    vwrite AT_R3
    movb R0, @VDP_WRITE_DATA(R15)

    ; The volume information is this drive's.
    dec  R5
    vwrite AT_R5
    movb R6, @VDP_WRITE_DATA(R15)
    jmp  Done

    NotThisOne:
    ci   R6, $0300
    jne  NextDrive
    jmp  CopyName::BadName

    Done:
    pop  SAVED_R2 | SAVED_R3
    b    @ReturnFromCall
.endproc

;; Copies a name of the PAB, up to a period or a character with the high bit set, and fills it up with spaces. A name
;; with a space, more than ten characters or none is an error.
;;
;; In: R1 = the place for it in VDP RAM; R2 = the characters that are left, with the one before the name; R3 = the
;; address of that one.
;; Out: R0 = the character that ended it, or the PAB's last; R2 = the characters that are left, with the one that ended
;; it, or 0; R3 = the address of the character in R0.
.proc CopyName
    dec  R2
    jh   HasName

    BadName:
    bl   @FailAtOnce
    .dbyt FILE_ERROR

    HasName:
    li   R0, ' ' << 8
    vwrite AT_R1
    li   R8, 10

    NextSpace:
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R8
    jne  NextSpace
    li   R8, 11

    NextCharacter:
    inc  R3
    vread AT_R3
    movb @VDP_READ_DATA(R15), R0
    jeq  BadName
    jlt  Ended
    ci   R0, '.' << 8
    jeq  Ended
    dec  R8
    jeq  BadName
    ci   R0, ' ' << 8
    jeq  BadName
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    inc  R1
    dec  R2
    jne  NextCharacter

    Ended:
    ci   R8, 11
    jeq  BadName
    b    *R11
.endproc

MarkByte:
    .byte MEMORY_MARK, 0

;; Ends the operation with an error, the word after the call, and closes the file that it had opened. Before that,
;; <FILE> points after the mark of the card's memory.
.proc Fail
    mov  R11, R0
    mov  @FILE(R9), R3
    dec  R3
    vread AT_R3
    movb @VDP_READ_DATA(R15), R2
    cb   R2, @MarkByte              ; $AA
    jeq  NoFile

    ; Closes the file.
    push SAVED_R0
    call CloseFile
    pop  SAVED_R0

    NoFile:
    mov  R0, R11
.endproc

;; Ends the operation with an error, the word after the call, in the PAB or for a subprogram in <RESULT>.
.proc FailAtOnce
    mov  @PAB_ADDRESS(R9), R1
    jeq  ForSubprogram
    inc  R1
    vread AT_R1
    movb @VDP_READ_DATA(R15), R2
    soc  *R11+, R2
    vwrite AT_R1
    movb R2, @VDP_WRITE_DATA(R15)
    jmp  Leave

    ForSubprogram:
    mov  *R11+, @RESULT(R9)

    Leave:
    ; Only the return address of the card's caller is left on the stack.
    mov  @VOLUME(R9), R8
    ai   R8, DRIVE_STATUS - 2
    mov  R8, @STACK(R9)
    b    @ReturnFromCall
.endproc

;; Reads the volume information of a drive, and first writes that of another one if it changed.
;;
;; In: R6 = the drive, or 0 only to write.
;; Out: R5 = the volume information.
.proc GetVolume
    push SAVED_R2 | SAVED_R3
    mov  @VOLUME(R9), R5
    dec  R5
    vread AT_R5
    movb @VDP_READ_DATA(R15), R2
    mov  R2, R3
    clr  R4
    andi R2, $0300
    cb   R2, R6
    jeq  HasIt

    ; The last one's drive is in R2, whose low half is 0 to write.
    mov  R3, R3
    jlt  Changed
    jmp  Read

    Changed:
    vwrite AT_R5
    movb R4, @VDP_WRITE_DATA(R15)
    inc  R5
    call AccessDisk::OnDrive
    dec  R5

    Read:
    seto R2
    movb R6, R2
    jeq  Remember
    inc  R5
    call AccessDisk::KeepErrors
    dec  R5

    Remember:
    vwrite AT_R5
    movb R6, @VDP_WRITE_DATA(R15)

    HasIt:
    inc  R5
    pop  SAVED_R2 | SAVED_R3
    b    @ReturnFromCall
.endproc

;; Reads the index into the open file's buffer.
;;
;; Out: R5 = the buffer.
.proc ReadIndex
    seto R2

    ;; Reads or writes the index.
    ;;
    ;; In: R2 = not 0 in the low half to read.
    Access:
    li   R4, 1
    li   R5, FILE_BUFFER
    jmp  AccessBlock::AtOffset
.endproc

;; Reads or writes the open file's descriptor record.
;;
;; In: R2 = not 0 in the low half to read.
.proc AccessRecord
    bl   @ReadFileWord
    .dbyt FILE_RECORD_SECTOR & $FFFF
.endproc

;; Reads or writes a sector, with the open file's block as the buffer.
;;
;; In: R0 = the sector; R2 = not 0 in the low half to read.
;; Out: R5 = the block.
.proc AccessBlock
    mov  R0, R4

    ;; Takes the sector from R4.
    FromBlock:
    clr  R5

    ;; Takes the buffer's place in the block from R5.
    AtOffset:
    a    @FILE(R9), R5
.endproc

;; Reads or writes a sector, and ends the operation if there is an error.
;;
;; In: R2 = not 0 in the low half to read; R4 = the sector; R5 = the buffer in VDP RAM; R6 = the drive.
.proc AccessDisk
    clr  R7

    ;; Returns the error of a read if the low half of R7 is negative.
    ;;
    ;; Out: R7 = the error, or 0.
    KeepErrors:
    movb R6, R2

    ;; Takes the drive from the high half of R2.
    OnDrive:
    push SAVED_R0 | SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4 | SAVED_R5 | SAVED_R6 | SAVED_R7 | SAVED_R8
    mov  R4, @SECTOR(R9)
    mov  R2, @DRIVE(R9)
    mov  R5, @BUFFER(R9)
    call AccessSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4 | SAVED_R5 | SAVED_R6 | SAVED_R7 | SAVED_R8
    movb @RESULT(R9), R7
    swpb R7
    jeq  Done
    mov  R7, R7
    jgt  Failed
    jmp  Keep

    Failed:
    andi R7, $00FF
    ci   R7, NO_WRITING
    jne  OtherError
    bl   @Fail
    .dbyt WRITE_PROTECTED

    OtherError:
    bl   @Fail
    .dbyt DEVICE_ERROR

    Keep:
    movb @READING(R9), @READING(R9) ; 0 to write
    jeq  Failed

    Done:
    andi R7, $00FF
    b    @ReturnFromCall
.endproc

;; Looks for the PAB's file among the open ones.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the
;; period before the file's name or what <FindVolume> put there; R6 = the drive.
;; Out: R4 = 0 if it is open; R1 = the byte before its descriptor record; R3 = the number of files that can be open.
.proc FindOpenFile
    mov  @VOLUME(R9), R1
    ai   R1, NAME_BUFFER
    vwrite AT_R1
    movb R6, @VDP_WRITE_DATA(R15)
    inc  R1
    bl   @CopyName

    ; Something follows the name.
    mov  R2, R2
    jeq  Search

    BadName:
    b    @CopyName::BadName

    ;; Looks for the file in the name buffer.
    Search:
    mov  @FILE(R9), R1
    ai   R1, FILE_COUNT
    vread AT_R1
    movb @VDP_READ_DATA(R15), R2
    srl  R2, 8
    mov  R2, R3
    ai   R1, FIRST_FILE + FILE_DRIVE - FILE_COUNT

    NextFile:
    li   R4, 11
    push SAVED_R1 | SAVED_R2 | SAVED_R3
    bl   @CompareName
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3
    mov  R4, R4
    jeq  Done
    ai   R1, FILE_SIZE
    dec  R2
    jne  NextFile

    Done:
    b    @ReturnFromCall
.endproc

;; Opens the PAB's file: takes a free block, and reads the descriptor record into it. An open file is an error.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the
;; period before the file's name or what <FindVolume> put there; R6 = the drive.
;; Out: FILE = the block, with the index in its buffer; R4 = 0 if the file exists; R8 = its place in the index, or the
;; one that it would have.
.proc OpenFile
    call FindOpenFile

    ;; Goes on after <FindOpenFile>.
    TestOpen:
    mov  R4, R4
    jeq  FindOpenFile::BadName

    ;; Takes a block for the file in the name buffer.
    ;;
    ;; In: R3 = the number of files that can be open.
    TakeBlock:
    mov  @FILE(R9), R5
    ai   R5, FIRST_FILE

    NextBlock:
    vread AT_R5
    movb @VDP_READ_DATA(R15), R2
    jeq  GotBlock
    ai   R5, FILE_SIZE
    dec  R3
    jne  NextBlock

    NoSpace:
    bl   @Fail
    .dbyt OUT_OF_SPACE

    GotBlock:
    mov  R5, @FILE(R9)
    call ReadIndex
.endproc

;; Finds the file of the name buffer in the index, which is in the open file's buffer, with a binary search.
;;
;; In: R6 = the drive.
;; Out: R4 = 0 if the file exists, with its descriptor record in the block; R8 = its place in the index, or the one that
;; it would have.
.proc SearchIndex
    mov  @FILE(R9), R8
    ai   R8, FILE_BUFFER + 126
    li   R2, 64

    NextStep:
    seto R4
    bl   @ReadWord
    mov  R0, R0
    jeq  Before
    push SAVED_R2
    seto R2
    call AccessBlock
    mov  R5, R1
    ai   R5, FILE_RECORD_SECTOR
    vwrite AT_R5
    movb R4, @VDP_WRITE_DATA(R15)
    swpb R4
    movb R4, @VDP_WRITE_DATA(R15)
    mov  R1, R5

    ; The drive and the name.
    dec  R1
    vwrite AT_R1
    movb R6, @VDP_WRITE_DATA(R15)
    li   R4, 11
    bl   @CompareName
    pop  SAVED_R2
    jeq  Done

    ; It is another file: the block is free again.
    vwrite AT_R5
    movb R4, @VDP_WRITE_DATA(R15)
    c    R0, R3                     ; the first bytes that aren't the same
    jh   Before
    a    R2, R8
    mov  R2, R2
    jne  Halve
    inct R8

    Done:
    b    @ReturnFromCall

    Before:
    s    R2, R8
    mov  R2, R2
    jeq  Done

    Halve:
    srl  R2, 2
    a    R2, R2
    jmp  NextStep
.endproc

;; Gets a cluster of a descriptor record. Its three bytes have two numbers of 12 bits, the low digits first.
;;
;; In: R8 = the cluster's place in VDP RAM.
;; Out: R1 = its first sector; R2 = the number in the file of its last one.
.proc GetCluster
    mov  R11, R10
    bl   @ReadWord
    swpb R0
    movb @VDP_READ_DATA(R15), R2
    mov  R0, R1
    andi R1, $0FFF
    szc  R1, R0
    srl  R2, 8
    soc  R0, R2
    src  R2, 12
    b    *R10
.endproc

;; Puts a cluster into a descriptor record.
;;
;; In: R1 = its first sector; R2 = the number in the file of its last one; R8 = the cluster's place in VDP RAM.
.proc PutCluster
    src  R2, 4
    mov  R2, R0
    andi R0, $F000
    soc  R0, R1
    vwrite AT_R8
    swpb R1
    movb R1, @VDP_WRITE_DATA(R15)
    swpb R1
    movb R1, @VDP_WRITE_DATA(R15)
    swpb R2
    movb R2, @VDP_WRITE_DATA(R15)
    b    *R11
.endproc

;; Allocates the first free sector after one. After the disk's last sector it starts again from the first, up to the
;; byte of the bit map before the one that it started in.
;;
;; In: R1 = the sector to start after, or 0 for a file's first one; R6 = the drive.
;; Out: R0 = the new sector, or 0 if it found none.
.proc AllocateSector
    push SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    call GetVolume
    mov  R1, R1
    jne  StartSearch

    ; Leaves the first sectors to the descriptor records, whose search starts from 0. A file's first sector is one of 2
    ; to 31 only when there are no others, and never 32 or 33.
    li   R1, 33

    StartSearch:
    inc  R1
    mov  R1, R0
    srl  R1, 3
    li   R2, $00FF

    ; The byte's sectors before the first one that is wanted count as in use: they are the lowest bits.
    andi R0, 7
    jeq  FindByte
    sla  R2, 0

    FindByte:
    mov  R1, R3
    a    R5, R3
    ai   R3, VOLUME_BITMAP          ; where the search ends
    ci   R1, BITMAP_SIZE
    jlt  SetPointer
    clr  R1

    SetPointer:
    a    R5, R1
    ai   R1, VOLUME_BITMAP
    vread AT_R1

    NextByte:
    seto R0                         ; R0 is the byte and $FF
    movb @VDP_READ_DATA(R15), R0
    mov  R0, R4
    soc  R2, R0
    clr  R2
    inc  R0
    jne  HasFree
    inc  R1
    mov  R1, R0
    ai   R0, -256
    c    R0, R5
    jne  TestEnd

    ; From the bit map's end to its start.
    ai   R1, -BITMAP_SIZE
    vread AT_R1

    TestEnd:
    c    R1, R3
    jne  NextByte
    mov  R4, R0
    inc  R0
    jeq  Done

    HasFree:
    dec  R0

    ; The lowest bit that is 0.
    mov  R0, R2
    clr  R0
    swpb R2

    NextBit:
    inc  R0
    src  R2, 1
    joc  NextBit
    li   R2, $0080
    sla  R2, 0
    dec  R0
    soc  R2, R4
    vwrite AT_R1
    movb R4, @VDP_WRITE_DATA(R15)

    ; The sector: the byte's place times 8, and the bit's.
    ai   R1, -VOLUME_BITMAP
    s    R5, R1
    sla  R1, 3
    soc  R0, R1
    mov  R1, R0

    MarkVolume:
    ; The volume information changed.
    dec  R5
    vread AT_R5
    movb @VDP_READ_DATA(R15), R1
    ori  R1, $8000
    vwrite AT_R5
    movb R1, @VDP_WRITE_DATA(R15)
    inc  R5

    Done:
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    b    @ReturnFromCall
.endproc

;; Frees a sector.
;;
;; In: R0 = the sector; R6 = the drive.
.proc FreeSector
    mov  R0, R1
    li   R2, 1

    ;; Frees sectors.
    ;;
    ;; In: R1 = the first; R2 = how many; R6 = the drive.
    FreeSectors:
    push SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    call GetVolume
    mov  R1, R0
    andi R0, 7
    srl  R1, 3
    a    R5, R1
    ai   R1, VOLUME_BITMAP

    ; R0 is how many of the byte's sectors are from the first one on.
    mov  R0, R3
    neg  R0
    ai   R0, 8
    li   R4, $00FF
    c    R2, R0
    jlt  OneByte
    jmp  ManyBytes

    OneByte:
    ; All are in one byte: the mask gets as many bits, and goes to their place.
    li   R0, 8
    s    R2, R0
    src  R4, 0
    mov  R3, R0
    jeq  Unshifted
    sla  R4, 0

    Unshifted:
    jmp  LastMask
    srl  R9, 3                      ; not used

    LastMask:
    swpb R4
    jmp  ClearLast

    ManyBytes:
    src  R4, 0

    NextByte:
    s    R0, R2
    vread AT_R1
    movb @VDP_READ_DATA(R15), R0
    szc  R4, R0
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    li   R4, $FF00
    inc  R1
    li   R0, 8
    c    R2, R0
    jlt  LastByte
    jmp  NextByte

    LastByte:
    mov  R2, R0
    li   R4, $00FF
    sla  R4, 0

    ClearLast:
    vread AT_R1
    movb @VDP_READ_DATA(R15), R0
    szc  R4, R0
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    jmp  AllocateSector::MarkVolume
.endproc

;; The device DSK, with a volume's name.
.proc Device
    mov  R11, R7
    bl   @EnterDevice
    call FindVolume
    jmp  Operate

    ;; The device DSK1.
    Drive1:
    li   R6, $0100
    jmp  OnDrive

    ;; The device DSK2.
    Drive2:
    li   R6, $0200
    jmp  OnDrive

    ;; The device DSK3.
    Drive3:
    li   R6, $0300

    OnDrive:
    mov  R11, R7
    bl   @EnterDevice

    Operate:
    ; The PAB's operation.
    mov  @PAB_ADDRESS(R9), R0
    vread AT_R0
    movb @VDP_READ_DATA(R15), R1
    srl  R1, 8
    ci   R1, 9
    jh   FailOperation

    ; Only the period follows the device's name: the catalog, which has just OPEN, CLOSE and READ.
    ci   R2, 1
    jne  Dispatch
    ai   R1, (CatalogOperations - Operations) / 2
    ci   R1, (CatalogOperations - Operations) / 2 + 2
    jh   FailOperation

    Dispatch:
    a    R1, R1
    mov  @Operations(R1), R1
    b    *R1
.endproc

;; The operations by their number. SCRATCH RECORD, which isn't supported, goes to <FailAtOnce> without an error of its
;; own: that one takes the word at R11, which was left from another call.
Operations:
    .dbyt Open                              ; OPEN
    .dbyt Close                             ; CLOSE
    .dbyt Read                              ; READ
    .dbyt Write                             ; WRITE
    .dbyt Restore                           ; RESTORE
    .dbyt Load                              ; LOAD
    .dbyt Save                              ; SAVE
    .dbyt Delete                            ; DELETE
    .dbyt FailAtOnce                        ; SCRATCH RECORD
    .dbyt Status                            ; STATUS

CatalogOperations:
    .dbyt OpenCatalog                       ; OPEN
    .dbyt CloseCatalog                      ; CLOSE
    .dbyt ReadCatalog                       ; READ

;; Ends an operation that isn't possible.
.proc FailOperation
    bl   @Fail
    .dbyt ILLEGAL_OPERATION
.endproc

;; OPEN: opens a file, or for OUTPUT makes a new one.
.proc Open
    clr  R0
    movb @VDP_READ_DATA(R15), R0
    push SAVED_R0

    ; A file of fixed records can't be open for APPEND.
    andi R0, VARIABLE | MODE
    ci   R0, MODE_APPEND
    jne  TestLength

    BadAttribute:
    bl   @Fail
    .dbyt BAD_ATTRIBUTE

    TestLength:
    jle  TestMode

    ; A record of variable length has 254 bytes at most.
    mov  R0, R1
    bl   @ReadPabWord
    .dbyt 4
    ci   R0, $FF00
    jhe  BadAttribute
    mov  R1, R0
    andi R0, MODE

    TestMode:
    ci   R0, MODE_OUTPUT
    jne  OldFile
    call CreateFile

    FillRecord:
    ; Fills in the new file's descriptor record.
    bl   @GetOpenFlags
    vwrite AT_R4
    movb R2, @VDP_WRITE_DATA(R15)
    mov  @PAB_ADDRESS(R9), R3
    ai   R3, 4
    clr  R5
    vread AT_R3
    movb @VDP_READ_DATA(R15), R5
    jne  HasLength
    li   R5, 80 << 8                ; the record's length if the PAB has 0
    vwrite AT_R3
    movb R5, @VDP_WRITE_DATA(R15)

    HasLength:
    ai   R4, RECORD_LENGTH - RECORD_FLAGS
    vwrite AT_R4
    movb R5, @VDP_WRITE_DATA(R15)

    ; How many records a sector has. One of variable length has a byte for its length, and the sector one more.
    li   R1, 256
    mov  R2, R2
    jlt  HasLengthBytes
    jmp  Divide

    HasLengthBytes:
    a    R1, R5
    dec  R1

    Divide:
    swpb R5
    clr  R0
    div  R5, R0
    ai   R4, RECORD_DENSITY - RECORD_LENGTH
    mov  R0, R1
    swpb R0
    vwrite AT_R4
    movb R0, @VDP_WRITE_DATA(R15)

    ; The descriptor record changed.
    mov  @FILE(R9), R8
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    ori  R0, $8000
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    pop  SAVED_R0

    ; The PAB's record number is how many records to make room for.
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R4
    jeq  AtStart
    jlt  BadAttribute
    a    R1, R4
    dec  R4
    clr  R3
    div  R1, R3
    dec  R3
    call ExtendFile

    AtStart:
    b    @Restore::SetStart

    OldFile:
    push SAVED_R0
    call OpenFile
    pop  SAVED_R0
    mov  R4, R4
    jeq  Exists
    ci   R0, MODE_INPUT
    jeq  NotMatching

    ; UPDATE and APPEND make a new file.
    call CreateFile::MakeFile
    jmp  FillRecord

    NotMatching:
    b    @BadAttribute

    Exists:
    mov  R0, R7
    bl   @GetOpenFlags

    ; A protected file is only for INPUT.
    vread AT_R4
    movb @VDP_READ_DATA(R15), R0
    mov  R0, R3
    andi R3, $0800
    jeq  TestType
    ci   R7, MODE_INPUT
    jeq  TestType
    bl   @Fail
    .dbyt WRITE_PROTECTED

    TestType:
    ; The file's type must be the PAB's.
    andi R0, $8300
    xor  R2, R0
    jne  NotMatching

    ; So must the record's length, unless the PAB has 0.
    mov  @PAB_ADDRESS(R9), R3
    ai   R3, 4
    ai   R4, RECORD_LENGTH - RECORD_FLAGS
    vread AT_R4
    movb @VDP_READ_DATA(R15), R0
    vread AT_R3
    movb @VDP_READ_DATA(R15), R2
    jeq  SameLength
    cb   R0, R2
    jne  NotMatching

    SameLength:
    vwrite AT_R3
    movb R0, @VDP_WRITE_DATA(R15)
    pop  SAVED_R0
    andi R0, MODE
    clr  R2
    seto R3                         ; before the first sector
    ci   R0, MODE_APPEND
    jne  Start

    ; For APPEND, reads the last sector.
    mov  @FILE(R9), R4
    mov  R4, R7
    ai   R4, RECORD_SECTORS
    vread AT_R4
    movb @VDP_READ_DATA(R15), R3
    swpb R3
    movb @VDP_READ_DATA(R15), R3
    swpb R3
    movb @VDP_READ_DATA(R15), R2    ; RECORD_END
    dec  R3
    jlt  Start
    push SAVED_R2 | SAVED_R3
    ai   R7, FILE_BUFFER
    call ReadFileSector
    pop  SAVED_R2 | SAVED_R3

    Start:
    bl   @SetPosition

    Leave:
    b    @ReturnFromCall
.endproc

;; Gets the descriptor record's flags from the PAB's, which are on the stack and stay there.
;;
;; Out: R2 = the record's flags, in the high half; R4 = the place of the record's flags.
.proc GetOpenFlags
    pop  SAVED_R0
    push SAVED_R0
    li   R2, $02
    mov  @FILE(R9), R4
    sla  R0, 4
    jnc  TestInternal               ; fixed records
    li   R2, $82
    mov  R0, R0

    TestInternal:
    jlt  Swap
    dect R2

    Swap:
    ai   R4, RECORD_FLAGS
    swpb R2
    b    *R11
.endproc

;; Sets the open file's position.
;;
;; In: R2 = the place in the sector, in the high half; R3 = the sector's number in the file, or -1.
.proc SetPosition
    mov  @FILE(R9), R4
    ai   R4, FILE_SECTOR
    vwrite AT_R4
    movb R3, @VDP_WRITE_DATA(R15)
    swpb R3
    movb R3, @VDP_WRITE_DATA(R15)
    ai   R4, FILE_OFFSET - FILE_SECTOR
    vwrite AT_R4
    movb R2, @VDP_WRITE_DATA(R15)
    b    *R11
.endproc

;; CLOSE.
.proc Close
    call GetOpenFile
    b    @CloseFile
.endproc

;; READ: reads a record into the PAB's buffer. Records of variable length are read one after the other; one of fixed
;; length is found by its number in the PAB.
.proc Read
    call GetOpenFile

    ; A file for OUTPUT or APPEND can't be read.
    andi R0, $0200
    jeq  IsInput

    NotPossible:
    b    @FailOperation

    IsInput:
    bl   @GetRecordFlags
    jlt  VariableLength
    bl   @GetRecordPlace
    jl   Fixed

    PastEnd:
    bl   @Fail
    .dbyt PAST_END

    Fixed:
    call GetFixedRecord
    jmp  StoreCount

    VariableLength:
    call FindNextRecord

    ; There isn't one.
    jmp  PastEnd

    ; The place after the record.
    inc  R2
    a    R4, R0
    inc  R0
    mov  @FILE(R9), R5
    dect R5                         ; FILE_OFFSET
    swpb R0
    vwrite AT_R5
    movb R0, @VDP_WRITE_DATA(R15)
    mov  R4, R0

    StoreCount:
    mov  @PAB_ADDRESS(R9), R4
    ai   R4, 5
    swpb R0
    vwrite AT_R4
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0

    ;; Copies bytes in VDP RAM.
    ;;
    ;; In: R0 = how many; R1 = where to; R2 = where from.
    CopyBytes:
    mov  R0, R0
    jeq  Done

    Next:
    vread AT_R2
    movb @VDP_READ_DATA(R15), R3
    inc  R2
    vwrite AT_R1
    movb R3, @VDP_WRITE_DATA(R15)
    inc  R1
    dec  R0
    jne  Next

    Done:
    b    @ReturnFromCall
.endproc

;; Finds the next record of variable length. It returns past the word after the call, or to it at the file's end.
;;
;; Out: R0 = the record's place in the sector; R1 = the PAB's buffer; R2 = the address of the record's length;
;; R4 = the length.
.proc FindNextRecord
    bl   @GetPosition
    mov  R3, R3
    jlt  NextSector
    jmp  InSector

    NextSector:
    mov  R3, R0
    inc  R0
    c    R0, R2
    jeq  Read::Done

    ; Reads the next sector.
    call SaveBuffer
    mov  R0, R3
    clr  R5
    bl   @SetSector
    ai   R7, FILE_BUFFER
    call ReadFileSector
    clr  R0
    jmp  GetLength

    InSector:
    mov  R0, R0
    jne  GetLength
    c    R0, R2
    jeq  Read::Done

    GetLength:
    mov  R0, R2
    call GetFixedRecord::GetAddresses
    vread AT_R2
    movb @VDP_READ_DATA(R15), R4
    srl  R4, 8

    ; At a sector's start there is always a record. Later, the length $FF is the sector's end.
    mov  R0, R0
    jeq  Found
    ci   R4, $FF
    jne  Found
    bl   @GetPosition
    jmp  NextSector

    Found:
    pop  SAVED_R11
    inct R11
    b    *R11
.endproc

;; WRITE: writes a record from the PAB's buffer.
.proc Write
    call GetOpenFile
    andi R0, MODE
    ci   R0, MODE_INPUT
    jeq  Read::NotPossible
    bl   @GetRecordFlags
    jlt  VariableLength
    bl   @GetRecordPlace
    jl   HasSector

    ; The record is after the file's end.
    push SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4
    mov  R0, R3
    call ExtendFile
    pop  SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4
    bl   @SetRecordCount

    HasSector:
    call GetFixedRecord
    jmp  CopyRecord

    VariableLength:
    bl   @GetPosition
    mov  R3, R3
    jlt  NextSector
    jmp  TestEnd

    NextSector:
    ; The sector is full, or the file is before its first one: the record goes into the next one.
    push SAVED_R2 | SAVED_R3
    call SaveBuffer
    pop  SAVED_R2 | SAVED_R3
    inc  R3
    clr  R0

    TestEnd:
    c    R3, R2
    jne  TestRoom
    push SAVED_R0 | SAVED_R3
    call ExtendFile
    pop  SAVED_R0 | SAVED_R3

    TestRoom:
    ; The record needs a byte for its length, and the sector one after its last record.
    mov  @PAB_ADDRESS(R9), R5
    ai   R5, 5
    vread AT_R5
    movb @VDP_READ_DATA(R15), R4
    srl  R4, 8
    mov  R4, R5
    a    R0, R5
    inc  R5
    ci   R5, $FF
    jh   NextSector
    seto R2
    mov  @FILE(R9), R1
    a    R5, R1
    ai   R1, FILE_BUFFER
    vwrite AT_R1
    movb R2, @VDP_WRITE_DATA(R15)
    push SAVED_R0
    mov  R3, R0
    bl   @SetSector
    ai   R1, RECORD_END - FILE_OFFSET
    vwrite AT_R1
    movb R5, @VDP_WRITE_DATA(R15)
    bl   @SetRecordCount
    pop  SAVED_R2                   ; the record's place, which was in R0
    mov  R4, R0
    call GetFixedRecord::GetAddresses
    swpb R4
    vwrite AT_R2
    movb R4, @VDP_WRITE_DATA(R15)
    inc  R2

    CopyRecord:
    mov  R2, R3
    mov  R1, R2
    mov  R3, R1

    ; The buffer changed.
    mov  @FILE(R9), R4
    dec  R4
    vread AT_R4
    movb @VDP_READ_DATA(R15), R5
    ori  R5, $8000
    vwrite AT_R4
    movb R5, @VDP_WRITE_DATA(R15)
    b    @Read::CopyBytes
.endproc

;; Gets the PAB's file, which must be open.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the
;; period before the file's name or what <FindVolume> put there; R6 = the drive.
;; Out: FILE = the file's block; R0 = the PAB's flags, in the high half.
.proc GetOpenFile
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    bl   @Fail
    .dbyt FILE_ERROR

    ;; Goes on with an open file.
    ;;
    ;; In: R1 = the byte before its descriptor record.
    IsOpen:
    inc  R1
    mov  R1, @FILE(R9)
    mov  @PAB_ADDRESS(R9), R4
    inc  R4
    clr  R0
    vread AT_R4
    movb @VDP_READ_DATA(R15), R0
    b    @ReturnFromCall
.endproc

;; Reads the flags of the open file's descriptor record. The VDP is then at <RECORD_DENSITY>.
;;
;; Out: R0 = the flags, in the high half; less than 0 = records of variable length; R4 = the flags' place.
.proc GetRecordFlags
    mov  @FILE(R9), R4
    ai   R4, RECORD_FLAGS
    vread AT_R4
    movb @VDP_READ_DATA(R15), R0
    b    *R11
.endproc

;; Gets the place of the PAB's record of fixed length, and adds 1 to the number in the PAB. The VDP
;; is at <RECORD_DENSITY>.
;;
;; Out: R0 = the sector's number in the file; R1 = the record's in the sector; lower = the file has the record; R3 = the
;; record's number; R2 = the file's number of records.
.proc GetRecordPlace
    movb @VDP_READ_DATA(R15), R5
    srl  R5, 8
    jne  HasDensity
    li   R5, 256

    HasDensity:
    mov  @PAB_ADDRESS(R9), R3
    ai   R3, 6
    vread AT_R3
    movb @VDP_READ_DATA(R15), R1
    swpb R1
    movb @VDP_READ_DATA(R15), R1
    swpb R1
    mov  R1, R0
    jlt  TooLarge
    jmp  NextNumber

    TooLarge:
    bl   @Fail
    .dbyt OUT_OF_SPACE

    NextNumber:
    inc  R0
    vwrite AT_R3
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    clr  R0
    mov  R1, R3
    div  R5, R0

    ;; Reads the number of records, or in a file of variable length the sectors in use, and compares R3 with it.
    TestCount:
    mov  @FILE(R9), R2
    ai   R2, RECORD_COUNT
    vread AT_R2
    movb @VDP_READ_DATA(R15), R2
    swpb R2
    movb @VDP_READ_DATA(R15), R2
    c    R3, R2
    b    *R11
.endproc

;; Reads the sector of a record of fixed length, unless it is in the buffer.
;;
;; In: R0 = the sector's number in the file; R1 = the record's in the sector; R4 = the place of the record's flags.
;; Out: R0 = the record's length; R1 = the PAB's buffer; R2 = the record in the file's buffer.
.proc GetFixedRecord
    push SAVED_R1
    ai   R4, FILE_SECTOR - RECORD_FLAGS
    vread AT_R4
    movb @VDP_READ_DATA(R15), R5
    swpb R5
    movb @VDP_READ_DATA(R15), R5
    src  R5, 8
    jlt  SetBuffer
    c    R5, R0
    jeq  HasSector

    ReadSector:
    call SaveBuffer

    SetBuffer:
    mov  R0, R3
    bl   @SetSector
    ai   R7, FILE_BUFFER
    call ReadFileSector

    HasSector:
    pop  SAVED_R1
    mov  @FILE(R9), R3
    ai   R3, RECORD_LENGTH
    vread AT_R3
    movb @VDP_READ_DATA(R15), R0
    srl  R0, 8
    mpy  R0, R1

    ;; Gets the address of a place in the file's buffer, and of the PAB's buffer.
    ;;
    ;; In: R2 = the place.
    ;; Out: R1 = the PAB's buffer; R2 = the address.
    GetAddresses:
    a    @FILE(R9), R2
    ai   R2, FILE_BUFFER
    mov  @PAB_ADDRESS(R9), R3
    inct R3
    vread AT_R3
    movb @VDP_READ_DATA(R15), R1
    swpb R1
    movb @VDP_READ_DATA(R15), R1
    swpb R1
    b    @ReturnFromCall
.endproc

;; Sets the open file's position.
;;
;; In: R0 = the sector's number in the file; R5 = the place in it.
;; Out: R1 = the address of <FILE_OFFSET>; R7 = the file's block.
.proc SetSector
    mov  @FILE(R9), R7
    mov  R7, R1
    ai   R1, FILE_SECTOR
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    ai   R1, FILE_OFFSET - FILE_SECTOR
    swpb R5
    vwrite AT_R1
    movb R5, @VDP_WRITE_DATA(R15)
    b    *R11
.endproc

;; Sets how many records the open file has, or for records of variable length how many sectors, to one more than R3.
.proc SetRecordCount
    mov  @FILE(R9), R2
    vread AT_R2

    ; The descriptor record changed. R10 has the flag.
    movb @VDP_READ_DATA(R15), R10
    ori  R10, $8000
    vwrite AT_R2
    movb R10, @VDP_WRITE_DATA(R15)
    ai   R2, RECORD_COUNT
    inc  R3
    vwrite AT_R2
    swpb R3
    movb R3, @VDP_WRITE_DATA(R15)
    swpb R3
    movb R3, @VDP_WRITE_DATA(R15)
    b    *R11
.endproc

;; Gets the position of an open file with records of variable length.
;;
;; Out: R0 = the place in the sector; R3 = the sector's number in the file, or -1; R2 = the number of sectors in use;
;; R4 = the buffer.
.proc GetPosition
    mov  @FILE(R9), R8
    mov  R8, R4
    ai   R4, FILE_BUFFER
    dect R8                         ; FILE_OFFSET
    vread AT_R8
    movb @VDP_READ_DATA(R15), R2
    srl  R2, 8
    mov  R11, R10
    bl   @ReadFileWord::AddOffset
    .dbyt (FILE_SECTOR - FILE_OFFSET) & $FFFF
    mov  R0, R3
    mov  R10, R11
    mov  R2, R0
    b    @GetRecordPlace::TestCount
.endproc

;; RESTORE: goes back to the first record. With RELATIVE files, the program sets the record's number in the PAB.
.proc Restore
    call GetOpenFile
    push SAVED_R0

    ; Only for UPDATE and INPUT.
    andi R0, MODE
    jeq  IsPossible
    ci   R0, MODE_INPUT
    jeq  IsPossible
    b    @FailOperation

    IsPossible:
    call SaveBuffer
    pop  SAVED_R0
    andi R0, RELATIVE
    jne  Done

    ;; Sets the open file and the PAB to the first record.
    SetStart:
    clr  R2
    seto R3                         ; before the first sector
    bl   @SetPosition
    clr  R0
    mov  @PAB_ADDRESS(R9), R8
    ai   R8, 6
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    nop
    movb R0, @VDP_WRITE_DATA(R15)

    Done:
    b    @ReturnFromCall
.endproc

;; LOAD: reads a program's file into the PAB's buffer.
.proc Load
    call OpenFile
    mov  R4, R4
    jeq  Exists

    NotLoadable:
    bl   @Fail
    .dbyt FILE_ERROR

    Exists:
    bl   @ReadFileWord
    .dbyt RECORD_FLAGS
    andi R0, $0100
    jeq  NotLoadable
    inct R8
    vread AT_R8
    movb @VDP_READ_DATA(R15), R1
    swpb R1
    movb @VDP_READ_DATA(R15), R1
    src  R1, 8
    jeq  NotLoadable                ; no sectors
    bl   @GetProgramSize
    inct R8
    clr  R4
    vread AT_R8
    movb @VDP_READ_DATA(R15), R4

    ; The program must not be larger than the PAB allows.
    c    R1, R2
    jh   NotLoadable
    jne  HasRoom
    c    R0, R4
    jl   NotLoadable

    HasRoom:
    clr  R3
    swpb R4

    NextSector:
    ; Reads all sectors but the last to their place.
    dec  R1
    jeq  LastSector
    push SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4 | SAVED_R7
    inc  R3
    ai   R7, 256
    jmp  NextSector

    LastSector:
    mov  R4, R4
    jne  PartOfSector
    call ReadFileSector
    jmp  Done

    PartOfSector:
    ; Reads the last sector into the file's buffer, and copies the program's part of it.
    mov  R7, R5
    mov  @FILE(R9), R7
    ai   R7, FILE_BUFFER
    push SAVED_R4 | SAVED_R5 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R2 ; they were R4, R5 and R7
    call Read::CopyBytes

    Done:
    b    @CloseFile
.endproc

;; SAVE: writes the PAB's buffer to a new file as a program.
.proc Save
    call CreateFile
    bl   @GetProgramSize
    clr  R3

    NextSector:
    push SAVED_R0 | SAVED_R2 | SAVED_R3 | SAVED_R7
    call WriteFileSector
    pop  SAVED_R0 | SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, 256
    dec  R2
    jne  NextSector
    mov  @FILE(R9), R1
    ai   R1, RECORD_FLAGS
    li   R2, $0100
    vwrite AT_R1
    movb R2, @VDP_WRITE_DATA(R15)
    ai   R1, RECORD_END - RECORD_FLAGS
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    b    @CloseFile
.endproc

;; Gets the PAB's buffer and number of bytes.
;;
;; Out: R0 = the bytes in the last sector, in the high half; R2 = the number of sectors; R7 = the buffer.
.proc GetProgramSize
    mov  @PAB_ADDRESS(R9), R0
    inct R0
    vread AT_R0
    movb @VDP_READ_DATA(R15), R7
    swpb R7
    movb @VDP_READ_DATA(R15), R7
    swpb R7
    ai   R0, 4
    vread AT_R0
    movb @VDP_READ_DATA(R15), R2
    srl  R2, 8
    clr  R0
    movb @VDP_READ_DATA(R15), R0
    jeq  Done
    inc  R2

    Done:
    b    *R11
.endproc

;; STATUS: tells about a file, open or not, in the PAB's byte +8.
.proc Status
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    call OpenFile::TakeBlock
    li   R0, $8000                  ; there is no such file
    mov  R4, R4
    jne  Store

    ; The file isn't open: frees the block that it got.
    mov  @FILE(R9), R1
    clr  R2
    vwrite AT_R1
    movb R2, @VDP_WRITE_DATA(R15)
    jmp  GetType

    IsOpen:
    call GetOpenFile::IsOpen
    bl   @GetRecordFlags
    jlt  VariableLength
    jmp  Fixed

    VariableLength:
    call FindNextRecord

    ; There is no next record.
    jmp  AtEnd
    clr  R2
    jmp  GetType

    Fixed:
    movb @VDP_READ_DATA(R15), R5
    srl  R5, 8
    jne  HasDensity
    li   R5, 256

    HasDensity:
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R3
    jlt  PhysicalEnd
    bl   @GetRecordPlace::TestCount
    clr  R2
    jl   GetType
    div  R5, R2                     ; the record's sector in the file
    mov  R2, R3

    AtEnd:
    ; At the end of the file. With records of fixed length, and no free sectors for the PAB's, it is at the physical end
    ; instead. With variable length R3 is the last sector in use, so the jump to <TestDisk> isn't taken.
    bl   @ReadFileWord
    .dbyt RECORD_SECTORS
    inc  R3
    li   R2, $0100
    s    R0, R3
    jgt  TestDisk
    jmp  GetType

    TestDisk:
    ; The file has no sector for the next record: compares the ones that it needs with the free ones.
    call GetVolume
    mov  R3, R4
    mov  R5, R8
    ai   R8, VOLUME_SECTORS
    bl   @CountFree
    li   R2, $0100
    c    R3, R4
    jhe  GetType

    PhysicalEnd:
    li   R2, $0200

    GetType:
    ; The record's flags go to their bits in the status. A file that isn't a program, internal or protected is shown
    ; as one of variable length.
    bl   @ReadFileWord
    .dbyt RECORD_FLAGS
    andi R0, $8F00
    jgt  Shift
    ori  R0, $0080

    Shift:
    sla  R0, 3
    socb R2, R0

    Store:
    mov  @PAB_ADDRESS(R9), R1
    ai   R1, 8
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    b    @ReturnFromCall
.endproc

;; OPEN for the catalog, a file of INTERNAL, FIXED records for INPUT, with a block that has the drive and a space for a
;; name.
.proc OpenCatalog
    ; The VDP is at the PAB's flags.
    movb @VDP_READ_DATA(R15), R0
    andi R0, $1E00
    ci   R0, $0C00
    jeq  IsInput

    BadAttribute:
    bl   @FailAtOnce
    .dbyt BAD_ATTRIBUTE

    IsInput:
    bl   @ReadPabWord
    .dbyt 4
    srl  R0, 8
    jeq  SetLength
    ci   R0, 38
    jne  BadAttribute

    SetLength:
    li   R0, 38 << 8
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    clr  R7
    bl   @FindCatalog
    .dbyt NotOpen

    FailFile:
    ; The catalog is open already, or for CLOSE and READ it isn't open.
    bl   @Fail
    .dbyt FILE_ERROR

    NotOpen:
    mov  R7, R7
    jne  HasBlock
    bl   @FailAtOnce
    .dbyt OUT_OF_SPACE

    HasBlock:
    vwrite AT_R7
    movb R3, @VDP_WRITE_DATA(R15)
    swpb R3
    movb R3, @VDP_WRITE_DATA(R15)
    b    @ReturnFromCall
.endproc

;; CLOSE for the catalog.
.proc CloseCatalog
    bl   @FindCatalog
    .dbyt OpenCatalog::FailFile
    clr  R0
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    b    @ReturnFromCall
.endproc

;; READ for the catalog: record 0 has the volume, and the others the files. A record is a name and three numbers, each
;; with its length in front: the type, the sectors, and the record's length. For the volume the last two are the disk's
;; sectors, less the volume information and the index, and the free ones.
.proc ReadCatalog
    bl   @FindCatalog
    .dbyt OpenCatalog::FailFile
    inc  R8
    mov  R8, R5
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R2
    inc  R2
    vwrite AT_R8
    movb R2, @VDP_WRITE_DATA(R15)
    swpb R2
    movb R2, @VDP_WRITE_DATA(R15)

    ; 127 is the last record.
    sla  R0, 1
    movb R0, R0
    jeq  IsRecord
    bl   @Fail
    .dbyt PAST_END

    IsRecord:
    seto R2                         ; to read
    mov  R0, R4
    jeq  Volume

    ; Reads the index, and the file's descriptor record.
    li   R4, 1
    call AccessDisk
    mov  R5, R8
    ai   R5, FILE_BUFFER - 1
    dect R0
    a    R0, R8
    bl   @ReadWord
    mov  R0, R4
    jeq  NoFile
    call AccessDisk
    bl   @ReadFileWord
    .dbyt FILE_BUFFER + RECORD_SECTORS
    mov  R0, R6

    ; The sectors, with the descriptor record's.
    inc  R6
    movb @VDP_READ_DATA(R15), R3    ; not used
    li   R2, 10 << 8
    movb @VDP_READ_DATA(R15), R3    ; the record's length
    srl  R3, 8

    ; The type: 1 is DISPLAY, FIXED, 2 is DISPLAY, VARIABLE, 3 is INTERNAL, FIXED, 4 is INTERNAL, VARIABLE and 5 is a
    ; program. A protected file has it negative.
    dect R8
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    mov  R0, R7
    andi R0, $0800
    szcb R0, R7
    srl  R7, 8
    inc  R7
    ci   R7, 2
    jne  TestVariable
    ai   R7, 3

    TestVariable:
    ci   R7, 8
    jl   AddSign
    ai   R7, 2 - $81

    AddSign:
    sla  R0, 4
    soc  R0, R7
    jmp  ToRecord

    NoFile:
    clr  R2
    clr  R6
    clr  R3
    clr  R7

    ToRecord:
    jmp  StoreRecord

    Volume:
    ai   R5, FILE_BUFFER - 1
    call AccessDisk
    bl   @ReadFileWord
    .dbyt FILE_BUFFER + VOLUME_SECTORS

    ; Two sectors less, for the volume information and the index.
    mov  R0, R6
    dect R6
    bl   @CountFree
    clr  R7
    li   R2, 10 << 8

    StoreRecord:
    ; Writes the record to the PAB's buffer: the name, without the spaces after it, and its length.
    bl   @ReadPabWord
    .dbyt 2
    mov  R0, R8
    inc  R8
    srl  R2, 8
    jeq  StoreLength
    clr  R1

    NextCharacter:
    vread AT_R5
    movb @VDP_READ_DATA(R15), R1
    ci   R1, ' ' << 8
    jeq  NameEnded
    vwrite AT_R8
    movb R1, @VDP_WRITE_DATA(R15)
    inc  R5
    inc  R8
    dec  R2
    jne  NextCharacter

    NameEnded:
    neg  R2
    ai   R2, 10
    swpb R2

    StoreLength:
    vwrite AT_R0
    movb R2, @VDP_WRITE_DATA(R15)
    vwrite AT_R8
    mov  R7, R1
    bl   @WriteNumber
    mov  R6, R1
    bl   @WriteNumber
    mov  R3, R1
    bl   @WriteNumber
    mov  @PAB_ADDRESS(R9), R8
    ai   R8, 5
    li   R0, 38 << 8
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    b    @ReturnFromCall
.endproc

;; Counts the free sectors in a bit map.
;;
;; In: R8 = the volume information's <VOLUME_SECTORS>.
;; Out: R3 = the free sectors.
.proc CountFree
    ai   R8, VOLUME_BITMAP - VOLUME_SECTORS
    li   R2, BITMAP_SIZE
    clr  R3
    vread AT_R8

    NextByte:
    movb @VDP_READ_DATA(R15), R1

    ; $FF, with no free sector, becomes 0, and 0 becomes 1.
    ai   R1, $0100
    srl  R1, 8
    jeq  ByteDone
    dec  R1
    jne  SomeInUse
    ai   R3, 8
    jmp  ByteDone

    SomeInUse:
    li   R0, 8

    NextBit:
    srl  R1, 1
    joc  TestLast
    inc  R3

    TestLast:
    dec  R0
    jne  NextBit

    ByteDone:
    dec  R2
    jne  NextByte
    b    *R11
.endproc

;; Finds the drive's open catalog, whose block it makes the open file. The word after the call is where to go if it
;; isn't open.
;;
;; In: R6 = the drive.
;; Out: R8 = the catalog's name in the block; R7 = when it isn't open, the byte before a free block, if there is one.
.proc FindCatalog
    mov  *R11+, R10
    mov  R11, R5
    mov  @FILE(R9), R8
    ai   R8, FILE_COUNT
    vread AT_R8
    movb @VDP_READ_DATA(R15), R2
    sra  R2, 8
    ai   R8, FIRST_FILE + FILE_DRIVE - FILE_COUNT
    li   R3, ' '
    movb R6, R3

    NextFile:
    bl   @ReadWord
    c    R3, R0
    jeq  Found
    andi R0, $00FF
    jne  InUse
    mov  R8, R7

    InUse:
    ai   R8, FILE_SIZE
    dec  R2
    jne  NextFile
    b    *R10

    Found:
    inc  R8
    mov  R8, @FILE(R9)
    b    *R5
.endproc

;; Writes a number in TI BASIC's form at the VDP's address, after its length: the exponent and the digits to base 100.
;;
;; In: R1 = the number, up to 9,999, with the high bit set for a negative one.
.proc WriteNumber
    li   R2, 8 << 8
    movb R2, @VDP_WRITE_DATA(R15)
    mov  R1, R5
    andi R1, $7FFF
    ci   R1, 100
    jl   OneDigit

    ; Two digits: the first is the hundreds.
    clr  R0
    li   R4, 100
    div  R4, R0
    ori  R0, $4100
    jmp  TestSign

    OneDigit:
    mov  R1, R0
    jeq  Zero
    ori  R0, $4000

    Zero:
    clr  R1

    TestSign:
    mov  R5, R5
    jlt  Negative
    jmp  Store

    Negative:
    neg  R0

    Store:
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    swpb R1
    movb R1, @VDP_WRITE_DATA(R15)
    li   R2, 5

    NextZero:
    movb R2, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  NextZero
    b    *R11
.endproc

;; The subprogram $10: <AccessSector>, with the sector in the word at <RESULT>.
.proc SectorSubprogram
    mov  R11, R7
    bl   @EnterDevice
    mov  @RESULT(R9), @SECTOR(R9)
    b    @AccessSector
.endproc

;; The subprogram $11: <FormatDisk>.
.proc FormatSubprogram
    mov  R11, R7
    bl   @EnterDevice
    b    @FormatDisk
.endproc

;; The subprogram $12: protects a file, or takes the protection away.
;;
;; In: DRIVE = the drive; READING = $FF to protect, or 0; BUFFER = the name's address in VDP RAM.
.proc ProtectSubprogram
    mov  R11, R7
    bl   @EnterDevice
    movb @READING(R9), R0
    andi R0, $0800
    push SAVED_R0
    mov  @BUFFER(R9), R0
    call OpenNamed
    pop  SAVED_R2
    bl   @ReadFileWord
    .dbyt RECORD_FLAGS
    andi R0, $F700
    socb R2, R0
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)

    ;; Has the open file's descriptor record written, and closes the file.
    Finish:
    mov  @FILE(R9), R8
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    ori  R0, $8000
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    b    @CloseFile
.endproc

;; The subprogram $13: gives a file another name.
;;
;; In: DRIVE = the drive; BUFFER = the new name's address in VDP RAM; RESULT = the old one's.
.proc RenameSubprogram
    mov  R11, R7
    bl   @EnterDevice
    mov  @BUFFER(R9), R0            ; the new name
    push SAVED_R0
    mov  @RESULT(R9), R0
    call OpenNamed
    bl   @RemoveIndexEntry
    bl   @ReadFileWord
    .dbyt RECORD_FLAGS
    andi R0, $0800
    jeq  NotProtected
    bl   @Fail
    .dbyt WRITE_PROTECTED

    NotProtected:
    ; Keeps the descriptor record's sector, for the new entry in the index.
    bl   @ReadFileWord
    .dbyt FILE_RECORD_SECTOR & $FFFF
    mov  R0, R1
    pop  SAVED_R0
    push SAVED_R1
    bl   @SetName
    call SearchIndex
    mov  R4, R4
    jeq  OpenNamed::NoFile          ; the new name is in use

    ; Puts the entry in its new place.
    bl   @InsertIndexEntry
    pop  SAVED_R4
    vwrite AT_R8
    movb R4, @VDP_WRITE_DATA(R15)
    swpb R4
    movb R4, @VDP_WRITE_DATA(R15)
    swpb R4

    ; Puts the new name in the descriptor record.
    seto R2
    clr  R5
    call AccessBlock::AtOffset
    mov  R5, R1
    mov  @VOLUME(R9), R0
    ai   R0, NAME_BUFFER + 1
    dec  R1
    bl   @SetName::CopyName
    clr  R2
    call AccessDisk
    call ReadIndex::Access

    ; The block is free.
    mov  @FILE(R9), R1
    vwrite AT_R1
    movb R4, @VDP_WRITE_DATA(R15)
    b    @ReturnFromCall
.endproc

;; Opens the file of a subprogram.
;;
;; In: DRIVE = the drive; R0 = the name's address in VDP RAM.
.proc OpenNamed
    clr  R6
    movb @DRIVE(R9), R6
    bl   @SetName
    call FindOpenFile::Search
    call OpenFile::TestOpen
    mov  R4, R4
    jeq  Done

    NoFile:
    bl   @FailAtOnce
    .dbyt FILE_ERROR

    Done:
    b    @ReturnFromCall
.endproc

;; The subprogram $14: reads sectors of a file, or its size and parameters.
;;
;; In: DRIVE = the drive; READING = the number of sectors, or 0 for the parameters; BUFFER = the name's address in VDP
;; RAM; RESULT = the low byte of the address of the information block, in the scratchpad. The block has the buffer's
;; address and the first sector's number in the file.
;; Out: DRIVE = the number of sectors read, a word. For the parameters, the block has the file's sectors in its second
;; word and then the descriptor record's flags, density, end and length, and the count of records.
.proc ReadSubprogram
    mov  R11, R7
    bl   @EnterDevice
    bl   @StartFile
    bl   @OpenForSectors
    mov  R2, R2
    jeq  GetParameters
    s    R3, R0
    jgt  HasSectors

    ; There is no such sector in the file.
    clr  R2
    jmp  StoreCount

    HasSectors:
    c    R2, R0
    jl   ReadSectors
    mov  R0, R2

    ReadSectors:
    push SAVED_R2

    NextSector:
    push SAVED_R2 | SAVED_R3 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, 256
    dec  R2
    jne  NextSector

    DoneSectors:
    pop  SAVED_R2

    StoreCount:
    mov  R2, @DRIVE(R9)
    jmp  Close

    GetParameters:
    mov  R0, *R4+

    ; The flags and the density, and then from <RECORD_END> on.
    dect R8
    inct R2
    bl   @ReadBytes
    li   R2, RECORD_END - RECORD_FLAGS
    a    R2, R8
    bl   @ReadBytes

    Close:
    call CloseFile
    clr  @RESULT(R9)
    b    @ReturnFromCall
.endproc

;; The subprogram $15: writes sectors of a file, or makes a new one.
;;
;; In: DRIVE = the drive; READING = the number of sectors, or 0 for a new file; BUFFER = the name's address in VDP RAM;
;; RESULT = the low byte of the address of the information block, in the scratchpad. The block has the buffer's address
;; and the first sector's number in the file; for a new file the second is its size, and the parameters follow, as
;; <ReadSubprogram> gives them.
.proc WriteSubprogram
    mov  R11, R7
    bl   @EnterDevice
    bl   @StartFile
    jeq  MakeFile
    bl   @OpenForSectors
    push SAVED_R2

    NextSector:
    push SAVED_R2 | SAVED_R3 | SAVED_R7
    call WriteFileSector
    pop  SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, 256
    dec  R2
    jne  NextSector
    jmp  ReadSubprogram::DoneSectors

    MakeFile:
    call FindOpenFile::Search
    call OpenFile::TestOpen
    call CreateFile::MakeOrEmpty
    pop  SAVED_R4
    mov  @FILE(R9), R8
    inct R4
    mov  *R4+, R3

    ; Copies the parameters.
    ai   R8, RECORD_FLAGS - 2
    bl   @WriteBytes
    .dbyt 2
    bl   @WriteBytes
    .dbyt 4

    ; Gives the file its sectors.
    dec  R3
    jlt  Finish
    call ExtendFile

    Finish:
    b    @ProtectSubprogram::Finish
.endproc

;; CALL FILES(n) of TI BASIC. If the statement is right, it goes on after it.
.proc Files
    mov  R11, R7
    bl   @EnterDevice
    mov  @BASIC_POINTER(R9), R8

    ; A number of one digit follows the parenthesis: the token of an unquoted string, and its length.
    ai   R8, 7
    bl   @ReadWord
    ci   R0, $C801
    jne  Done
    inct R8
    bl   @ReadWord

    ; The digit, and the token of the right parenthesis, $B6: the sum is the digit's value, and with another token more.
    swpb R0
    ai   R0, $10000 - $B630
    ci   R0, 9
    jh   Done
    swpb R0
    movb R0, @DRIVE(R9)
    call BuffersSubprogram::SetBuffers
    movb @RESULT(R9), @RESULT(R9)
    jne  Done

    ; Goes on after the statement.
    mov  @BASIC_POINTER(R9), R8
    ai   R8, 12
    mov  R8, @BASIC_POINTER(R9)
    szcb @BASIC_CHARACTER(R9), @BASIC_CHARACTER(R9)

    Done:
    b    @ReturnFromCall
.endproc

;; The subprogram $16: <BuffersSubprogram::SetBuffers>.
.proc BuffersSubprogram
    mov  R11, R7
    bl   @EnterDevice

    ;; Changes how many files can be open, and with it the size of the card's memory. The memory of peripherals below it
    ;; moves.
    ;;
    ;; In: DRIVE = the number of files, 1 to 16.
    ;; Out: RESULT = 0, or $FF if it isn't possible.
    SetBuffers:
    clr  R0
    movb @DRIVE(R9), R0
    jeq  NotPossible
    mov  @FILE(R9), R8
    ai   R8, FILE_COUNT
    clr  R3
    vread AT_R8
    movb @VDP_READ_DATA(R15), R3
    li   R5, FILE_SIZE
    cb   R0, R3
    jeq  Good
    jle  Fewer
    mov  R0, R6
    ci   R0, 16 << 8
    jh   NotPossible

    ; More files: moves the bytes from the memory's start down to the number of files. 2K must be left below.
    s    R3, R0
    srl  R0, 8
    mpy  R5, R0
    mov  R1, R4
    neg  R4
    mov  @MEMORY_TOP(R9), R2
    mov  R2, R0
    s    R1, R0
    ci   R0, $0800
    jlt  NotPossible
    mov  R0, R1

    MoveDown:
    inc  R2
    inc  R0
    vread AT_R2
    movb @VDP_READ_DATA(R15), R3
    vwrite AT_R0
    movb R3, @VDP_WRITE_DATA(R15)
    c    R2, R8
    jne  MoveDown
    vwrite AT_R0
    movb R6, @VDP_WRITE_DATA(R15)

    ; Clears the new blocks, so that they are free.
    clr  R6
    s    R0, R2

    ClearNext:
    movb R6, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  ClearNext
    jmp  SetTop

    Fewer:
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)

    ; Moves the same bytes up.
    s    R0, R3
    srl  R3, 8
    mpy  R5, R3
    mov  R4, R1
    a    R8, R1
    mov  @MEMORY_TOP(R9), R2

    MoveUp:
    vread AT_R8
    movb @VDP_READ_DATA(R15), R0
    vwrite AT_R1
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R1
    dec  R8
    c    R8, R2
    jne  MoveUp

    SetTop:
    mov  R1, @MEMORY_TOP(R9)

    ; Changes the links of the list of memories, up to the card's own.
    mov  R1, R8

    NextMemory:
    inct R8
    bl   @ReadWord
    movb @VDP_READ_DATA(R15), R1
    cb   R12, R1
    jeq  Good
    a    R4, R0
    vwrite AT_R8
    movb R0, @VDP_WRITE_DATA(R15)
    mov  R0, R8
    swpb R0
    movb R0, @VDP_WRITE_DATA(R15)
    jmp  NextMemory

    Good:
    clr  @RESULT(R9)
    jmp  Done

    NotPossible:
    seto @RESULT(R9)

    Done:
    b    @ReturnFromCall
.endproc

;; Puts a subprogram's drive and file name in the name buffer.
;;
;; In: R0 = the name's address in VDP RAM; R6 = the drive.
.proc SetName
    clr  @PAB_ADDRESS(R9)
    mov  @VOLUME(R9), R1
    ai   R1, NAME_BUFFER
    vwrite AT_R1
    movb R6, @VDP_WRITE_DATA(R15)

    ;; Copies a name in VDP RAM.
    ;;
    ;; In: R0 = the name; R1 = the address before the place for it.
    CopyName:
    li   R2, 10

    Next:
    inc  R1
    vread AT_R0
    movb @VDP_READ_DATA(R15), R3
    inc  R0
    vwrite AT_R1
    movb R3, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Gets the parameters of <ReadSubprogram> and <WriteSubprogram>.
;;
;; Out: R0 = the number of sectors, with the condition for it; R4 = the information block, which is on the stack too.
.proc StartFile
    mov  R11, R10
    clr  R6
    movb @DRIVE(R9), R6
    mov  @BUFFER(R9), R0
    bl   @SetName
    movb @RESULT(R9), R4
    srl  R4, 8
    a    R9, R4
    movb @READING(R9), R0
    push SAVED_R4
    srl  R0, 8
    b    *R10
.endproc

;; Opens the subprogram's file. The information block's address is on the stack.
;;
;; In: R0 = the number of sectors.
;; Out: R0 = the sectors that the file has; R2 = the number of sectors; R3 = the block's second word; R4 = that
;; word's address; R7 = the buffer in VDP RAM; R8 = the place of <RECORD_SECTORS>.
.proc OpenForSectors
    push SAVED_R0 | SAVED_R11
    call FindOpenFile::Search
    call OpenFile::TestOpen
    mov  R4, R4
    jeq  Exists
    bl   @Fail
    .dbyt FILE_ERROR

    Exists:
    bl   @ReadFileWord
    .dbyt RECORD_SECTORS
    pop  SAVED_R2 | SAVED_R11
    pop  SAVED_R4
    mov  *R4+, R7
    mov  *R4, R3
    b    *R11
.endproc

;; Copies bytes from VDP RAM.
;;
;; In: R2 = how many; R4 = where to; R8 = where from.
.proc ReadBytes
    vread AT_R8

    Next:
    movb @VDP_READ_DATA(R15), *R4+
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Copies bytes to VDP RAM. The word after the call is how many, and also what R8 goes up by before.
;;
;; In: R4 = where from; R8 = the address.
.proc WriteBytes
    mov  *R11+, R2
    a    R2, R8
    vwrite AT_R8

    Next:
    movb *R4+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  Next
    b    *R11
.endproc

Unused:
    .res $5FFE - *, $FF
    ; The last word is under the controller's registers, where nothing can read it.
    .dbyt $3CB8
