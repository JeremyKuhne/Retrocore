; retrocore: style=strict
;; The commands: their dispatch, Status, `ReadBlock` and `WriteBlock` ($5858-$5A32).

;; Runs <Command> through its hook: normally <RunCommandDefault>.
.proc RunCommand
    jml CommandHook
.endproc

;; Runs <Command> for the drive that has <Unit>.
;; In: Unit = the unit
;; Out: ErrorCode = the error, or 0
;; Out: carry = set for an error, but anything after <Initialize>, <StatusDevice> and <StatusDescription>
.proc RunCommandDefault
    lda a:DrivesWithoutUnit
    bne ClearErrors
    ldx #0
    lda Unit
    cmp a:DriveUnits
    beq Select
    inx

    ;; Selects the drive.
    Select:
    stx a:Drive
    jsr SelectDriveInUse

    ;; A command but Status starts without errors: 7 bytes, from <ErrorInformation>.
    ClearErrors:
    lda Command
    beq CheckCommand
    ldx #ERROR_INFORMATION_SIZE - 1

    ;; The next byte.
    Clear:
    stz a:ErrorInformation,x
    dex
    bpl Clear

    ;; Checks the command and its count of parameters.
    CheckCommand:
    stz a:ErrorCode
    lda Command
    cmp #COMMAND_COUNT
    bcc CheckCount

    ;; Ends with an error for a command that the drive does not have. Open and Close come here too.
    NoCommand:
    lda #ERROR_BAD_COMMAND
    brl SetError

    ;; The count must be the command's.
    CheckCount:
    tax
    lda l:FIRMWARE_BANK + CommandCounts,x
    and #<(~COMMAND_SENDS)
    cmp ParameterCount
    beq Dispatch
    lda #ERROR_BAD_PARAMETER_COUNT
    brl SetError

    ;; Goes to the routine.
    Dispatch:
    txa
    asl a
    tax
    jmp (CommandRoutines,x)

    ; Nothing comes here.
    rts
.endproc

;; The commands' routines.
CommandRoutines:
    .word StatusCommand, ReadBlockCommand, WriteBlockCommand, FormatCommand
    .word ControlCommand, Initialize, RunCommandDefault::NoCommand, RunCommandDefault::NoCommand
    .word ReadTagged, WriteTagged
.assert * - CommandRoutines = COMMAND_COUNT * 2, "There are 10 commands."

;; The commands' counts of parameters, with <COMMAND_SENDS> for those that take bytes from the buffer or a list.
CommandCounts:
    .byte 3, 3, COMMAND_SENDS | 3, 1
    .byte COMMAND_SENDS | 3, 2, 1, 1
    .byte 4, COMMAND_SENDS | 4

;; SmartPort's Status: gives what <StatusCode> asks for, through <StatusRoutines>.
;; In: BufferPointer = the list to fill
;; Out: X, Y = the count of its bytes, low byte first
.proc StatusCommand
    lda StatusCode
    cmp #STATUS_CODES
    bcc Dispatch
    brl ControlCommand::BadCode

    ;; Goes to the routine, whose address less 1 is on the stack.
    Dispatch:
    asl a
    tax
    lda l:FIRMWARE_BANK + StatusRoutines + 1,x
    pha
    lda l:FIRMWARE_BANK + StatusRoutines,x
    pha
    rts
.endproc

;; The status codes' routines, less 1.
StatusRoutines:
    .word StatusDevice - 1, ControlCommand::BadCode - 1, ControlCommand::BadCode - 1, StatusDescription - 1
    .word ControlCommand::BadCode - 1, StatusErrors - 1, StatusVariables - 1, StatusBuffers - 1
.assert * - StatusRoutines = STATUS_CODES * 2, "There are 8 status codes."

;; Status 3: the device information block, which is <StatusDevice>'s bytes and <DeviceDescription>.
;; Out: X, Y = the count of bytes
.proc StatusDescription
    jsr StatusDevice
    txy
    ldx #0

    ;; The next byte of the description, after the status.
    Copy:
    lda l:FIRMWARE_BANK + DeviceDescription,x
    sta [BufferPointer],y
    iny
    inx
    cpx #DEVICE_DESCRIPTION_SIZE
    bcc Copy
    tyx
    ldy #0
    rts
.endproc

;; The end of the device information block: the name's length, the name in 16 letters, the type and subtype, and the
;; version, low byte first.
DeviceDescription:
    .byte 8
    .byte "DISK 3.5        "
    .byte DEVICE_TYPE_35, DEVICE_SUBTYPE_35
    .word $1000
.assert * - DeviceDescription = DEVICE_DESCRIPTION_SIZE, "The description has 21 bytes."

;; Status 5: puts the 8 bytes from <DiskErrors> in the list, from its second byte, and leaves its first. <FieldsSkipped>
;; is the second of them, and <ErrorCode> the last, which the call has cleared.
;; Out: Y = 0, not the count of bytes
.proc StatusErrors
    ldy #8

    ;; The next byte, last first.
    Copy:
    lda a:ErrorInformation,y
    sta [BufferPointer],y
    dey
    bne Copy
    stz a:ErrorCode
    clc
    rts
.endproc

;; Status 0: the device's status byte and its count of blocks, 3 bytes or an extended call's 4.
;; Out: X, Y = the count of bytes
.proc StatusDevice
    sec
    jsr CheckDisk
    ldy #0
    stz a:ErrorCode
    lda #STATUS_ALWAYS
    ldx #DISK_LINES - 1

    ;; Turns a bit over for each line that is set.
    NextLine:
    asl SenseLines
    bcc LineDone
    eor l:FIRMWARE_BANK + StatusBits,x

    ;; The next line.
    LineDone:
    dex
    bpl NextLine
    bit a:ExtendedCall
    bvs StoreStatus
    and #<(~STATUS_DISK_SWITCHED)

    ;; The status byte, then the count of blocks.
    StoreStatus:
    sta [BufferPointer],y
    iny
    ldx a:Drive
    bit a:DriveSides,x
    bmi TwoSides
    lda #<BLOCKS_ONE_SIDE
    sta [BufferPointer],y
    iny
    lda #>BLOCKS_ONE_SIDE
    sta [BufferPointer],y
    iny
    bra StoreHigh

    ;; 1,600 blocks.
    TwoSides:
    lda #<BLOCKS_TWO_SIDES
    sta [BufferPointer],y
    iny
    lda #>BLOCKS_TWO_SIDES
    sta [BufferPointer],y
    iny

    ;; The third byte, and an extended call's fourth.
    StoreHigh:
    lda #0
    sta [BufferPointer],y
    iny
    bit a:ExtendedCall
    bvc Return
    sta [BufferPointer],y
    iny

    ;; Gives the count of bytes, and the disk port to the 5.25-inch drives, with the first selected.
    Return:
    tyx
    ldy #0
    sty DiskPort
    sty Iwm::SelectDrive1
    rts
.endproc

;; The bits of the status byte that each of <DiskLines> turns over: the disk was switched, there is a disk, and the disk
;; cannot be written.
StatusBits:
    .byte STATUS_DISK_SWITCHED, STATUS_ONLINE, STATUS_WRITE_PROTECTED
.assert * - StatusBits = DISK_LINES, "There is a bit for each line."

;; SmartPort's `ReadBlock`.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags
;; Out: X, Y = the count of bytes
.proc ReadBlockCommand
    clc
    bra TransferBlock
.endproc

;; SmartPort's `WriteBlock`. It takes the bytes from the buffer before it looks at the disk. Falls into <TransferBlock>.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags
.proc WriteBlockCommand
    ldx #LAST_GROUP
    ldy #0
    lda a:TaggedBlocks
    bne Take
    ldy #TAG_GROUPS

    ;; The tags of a block without them are 0.
    ClearTags:
    stz a:NibbleLane1,x
    stz a:NibbleLane2,x
    stz a:NibbleLane3,x
    dex
    dey
    bne ClearTags

    ;; Takes the block.
    Take:
    jsr Nibblize
    sec
.endproc

;; Finds a block's sector and reads or writes it.
;; In: carry = set to write
;; In: Command = <COMMAND_READ_BLOCK>, or <COMMAND_WRITE_BLOCK> with the block in the nibble lanes
.proc TransferBlock
    jsr CheckDisk

    ;; Checks the block, after the disk.
    CheckNumber:
    bcc Locate

    ;; An error.
    Return:
    rts

    ;; Finds the sector. The head has 4 tries to find its track, and there are 150 for the address fields.
    Locate:
    jsr CheckBlock
    bcs Return
    jsr LocateBlock
    lda #SEEK_TRIES
    sta a:SeekTries
    lda #FIELD_TRIES
    sta a:FieldTries

    ;; Goes from track 0 for the third try.
    NextSeek:
    lda a:SeekTries
    cmp #SEEK_TRIES / 2
    bne Move

    ;; Finds track 0 first.
    FromTrack0:
    jsr FindTrack0

    ;; Moves the head.
    Move:
    jsr MoveHead
    bcc NextField

    ;; Another try for the track.
    SeekAgain:
    dec a:SeekTries
    bne NextSeek
    beq Failed

    ;; Another try for a field, from track 0 after half of them.
    FieldAgain:
    inc a:FieldsSkipped
    dec a:FieldTries
    beq Failed
    lda a:FieldTries
    cmp #FIELD_TRIES / 2
    beq FromTrack0

    ;; Reads an address field, and compares its track. Bit 0 of the side is the track's bit 6.
    NextField:
    jsr ReadAddressField
    bcs FieldAgain
    lda a:FieldSide
    sta FoundSide
    lda a:FieldTrack
    asl a
    asl a
    lsr FoundSide
    ror a
    lsr a
    cmp a:Track
    beq CheckSide
    ldx a:Drive
    sta a:HeadTracks,x
    lda #DISK_ERROR_WRONG_TRACK
    tsb a:DiskErrors
    jmp SeekAgain

    ;; Compares the side, which bit 5 of the field has, then the sector.
    CheckSide:
    lda FoundSide
    asl a
    asl a
    asl a
    eor a:Side
    bmi FieldAgain
    lda a:FieldSector
    cmp a:Sector
    bne FieldAgain
    lda Command
    cmp #COMMAND_READ_BLOCK
    bne WriteSectorData
    jsr ReadDataField
    bcs FieldAgain
    jsr StoreBlock
    clc
    lda a:DiskErrors
    beq Good
    lda #ERROR_IO | ERROR_SOFT
    brl SetError

    ;; No error.
    Good:
    clc
    rts

    ;; No try is left.
    Failed:
    lda #ERROR_IO
    brl SetError

    ;; Writes the data field. It is not read back.
    WriteSectorData:
    jsr WriteData
    clc
    rts
.endproc
