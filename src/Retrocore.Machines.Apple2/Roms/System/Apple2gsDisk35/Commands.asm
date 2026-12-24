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
;;
;; ROM 00 and ROM 01 run a command for a unit that no drive has on the second drive, and look for the drive only when
;; every drive has its unit. ROM 03 ends it with `ERROR_BAD_UNIT`, and does not select the drive here.
.proc RunCommandDefault
.if ROM_VERSION = 3
    lda Command
    cmp #COMMAND_INIT
    beq ClearErrors
    ldx #0
    lda Unit

    ;; Looks for the unit's drive.
    NextDrive:
    cmp a:DriveUnits,x
    beq Select
    inx
    cpx #DRIVES
    bcc NextDrive
    lda #ERROR_BAD_UNIT
    sta a:ErrorCode
    rts

    ;; Keeps the drive.
    Select:
    stx a:Drive
.else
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
.endif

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
.if ROM_VERSION = 3
    .word SetFormatOptions, GetFormatOptions, ReadRaw
.endif
.assert * - CommandRoutines = COMMAND_COUNT * 2, "Each command has a routine."

;; The commands' counts of parameters, with <COMMAND_SENDS> for those that take bytes from the buffer or a list.
;; ROM 03's 10 and 12 take a list too, without the bit.
CommandCounts:
    .byte 3, 3, COMMAND_SENDS | 3, 1
    .byte COMMAND_SENDS | 3, 2, 1, 1
    .byte 4, COMMAND_SENDS | 4
.if ROM_VERSION = 3
    .byte 3, 3, 4

    ; Not used.
    .byte 2
.endif

;; SmartPort's Status: gives what <StatusCode> asks for, through <StatusRoutines>.
;; In: BufferPointer = the list to fill
;; Out: X, Y = the count of its bytes, low byte first
;; Out: PortKept = 0 in ROM 03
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
.if ROM_VERSION = 3
    ldx a:Drive
    stz PortKept
.endif
    rts
.endproc

;; The status codes' routines, less 1.
StatusRoutines:
    .word StatusDevice - 1, ControlCommand::BadCode - 1, ControlCommand::BadCode - 1, StatusDescription - 1
    .word ControlCommand::BadCode - 1, StatusErrors - 1
.if ROM_VERSION != 0
    .word StatusVariables - 1, StatusBuffers - 1
.endif
.assert * - StatusRoutines = STATUS_CODES * 2, "Each status code has a routine."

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
.if ROM_VERSION = 3
    ; Always taken: <ExtendedCall> has no bit 7. It was to be BVC, for the subtype of an extended call.
    bit a:ExtendedCall
    bpl Return
    dey
    dey
    dey
    lda [BufferPointer],y
    ora #1
    sta [BufferPointer],y

    ;; The count's high byte is 0.
    Return:
.endif
    ldy #0
    rts
.endproc

;; The end of the device information block: the name's length, the name in 16 letters, the type and subtype, and the
;; version, low byte first.
DeviceDescription:
    .byte 8
    .byte "DISK 3.5        "
    .byte DEVICE_TYPE_35, DEVICE_SUBTYPE_35
.if ROM_VERSION = 3
    .word $3000
.else
    .word $1000
.endif
.assert * - DeviceDescription = DEVICE_DESCRIPTION_SIZE, "The description has 21 bytes."

.if ROM_VERSION = 3
;; Status 5: puts the 9 bytes from <ErrorInformation> in the list. The last is <ErrorCode>, which the call has cleared.
;; Out: X, Y = 9, the count of bytes
.proc StatusErrors
    ldy #8

    ;; The next byte, last first.
    Copy:
    lda a:ErrorInformation,y
    sta [BufferPointer],y
    dey
    bpl Copy
    stz a:ErrorCode
    ldx #9
    brl StatusDevice::GiveCount
.endproc

;; Status 0: the device's status byte and its count of blocks, 3 bytes or an extended call's 4. The disk is looked at,
;; and read when its kind is not known. The byte has <STATUS_DISK_SWITCHED>, in an extended call, after a disk was
;; switched or put in.
;; In: X = the drive
;; Out: LastStatus = the status byte
;; Out: X, Y = the count of bytes
.proc StatusDevice
    stz a:ErrorCode
    jsr CheckDriveState
    php

    ; The state's bit for a disk that cannot be written becomes the status's.
    lda #STATE_WRITE_PROTECTED
    and a:DriveStates,x
    lsr a
    lsr a
    lsr a
    ora #STATUS_ALWAYS
    bvs TestSwitched
    ora #STATUS_ONLINE

    ;; The disk was switched, or there was none and now there is.
    TestSwitched:
    plp
    php
    bmi Switched
    bvs StoreStatus
    bit a:PreviousState
    bvc StoreStatus

    ;; Only an extended call hears of it.
    Switched:
    bit a:ExtendedCall
    bvc StoreStatus
    ora #STATUS_DISK_SWITCHED

    ;; The status byte.
    StoreStatus:
    sta a:LastStatus
    sta [BufferPointer]
    plp
    bvc HasDisk
    jsr ForgetDisk
    jsr ClearSwitched
    bra StoreBlocks

    ;; A disk that was switched is another one.
    HasDisk:
    bpl TestKind
    jsr ForgetKind
    jsr ClearSwitched

    ;; Reads a disk that is not known yet.
    TestKind:
    lda a:DriveStates,x
    and #STATE_KIND
    bne StoreKind
    jsr IdentifyDisk

    ;; The count of blocks, 0 without a disk or for one that does not read.
    StoreBlocks:
    ldx a:Drive
    lda a:DriveStates,x
    and #STATE_KIND

    ;; The count of blocks of the kind in A.
    StoreKind:
    tax
    lda l:FIRMWARE_BANK + KindBlocks,x
    ldy #1
    sta [BufferPointer],y
    iny
    lda l:FIRMWARE_BANK + KindBlocks + 1,x
    sta [BufferPointer],y
    iny
    lda #0
    sta [BufferPointer],y
    iny
    bit a:ExtendedCall
    bvc Return
    sta [BufferPointer],y
    iny

    ;; Gives the count of bytes.
    Return:
    tyx

    ;; Gives the count in X, and the disk port to the 5.25-inch drives.
    GiveCount:
    ldy #0
    bit PortKept
    bmi KeepPort
    stz DiskPort

    ;; The port stays.
    KeepPort:
    rts
.endproc

;; Three bits of the status byte, which <StatusDevice> of ROM 01 looks up. Nothing here reads them.
UnusedStatusBits:
    .byte STATUS_DISK_SWITCHED, STATUS_ONLINE, STATUS_WRITE_PROTECTED
.else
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
.if ROM_VERSION = 0
    ldx a:ErrorCode
    stz a:ErrorCode
    lda #STATUS_ALWAYS
    cpx #ERROR_OFFLINE
    beq StoreStatus
    eor #STATUS_ONLINE
    cpx #ERROR_WRITE_PROTECTED
    bne StoreStatus
    eor #STATUS_WRITE_PROTECTED
.else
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
.endif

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

.if ROM_VERSION != 0
;; The bits of the status byte that each of <DiskLines> turns over: the disk was switched, there is a disk, and the disk
;; cannot be written.
StatusBits:
    .byte STATUS_DISK_SWITCHED, STATUS_ONLINE, STATUS_WRITE_PROTECTED
.assert * - StatusBits = DISK_LINES, "There is a bit for each line."
.endif
.endif

;; SmartPort's `ReadBlock`.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
;; Out: X, Y = the count of bytes in ROM 00 and ROM 01. ROM 03 gives 1 less, or 0 for a block that it read right into
;;   the buffer.
.proc ReadBlockCommand
    clc
    bra TransferBlock
.endproc

;; SmartPort's `WriteBlock`. It takes the bytes from the buffer before it looks at the disk. Falls into <TransferBlock>.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
.proc WriteBlockCommand
    ldx #LAST_GROUP
.if ROM_VERSION = 0
    ldy #TAG_GROUPS
    lda Command
    cmp #COMMAND_WRITE
    bcs Take
.else
    ldy #0
    lda a:TaggedBlocks
    bne Take
    ldy #TAG_GROUPS
.endif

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

.if ROM_VERSION = 3
;; Finds a block's sector and reads or writes it. A disk whose kind is not known is read first.
;; In: carry = set to write
;; In: Command = <COMMAND_READ_BLOCK>, or <COMMAND_WRITE_BLOCK> with the block in the nibble lanes
.proc TransferBlock
    jsr CheckDisk
    bcs KeepError
    bpl Locate
    jsr IdentifyDisk
    bcc Locate

    ;; Keeps the error in A.
    KeepError:
    sta a:ErrorCode

    ;; An error.
    Return:
    rts

    ;; Finds the sector. The head has 4 tries to find its track, and there are 150 for the address fields.
    Locate:
    jsr CheckBlock
    bcs Return
    jsr SetDiskSides
    lda Command
    cmp #COMMAND_READ_BLOCK
    bne StartTries
    jsr TestDirectRead
    ldx a:Drive

    ;; Sets the tries, and starts the motor.
    StartTries:
    lda #SEEK_TRIES
    sta a:SeekTries
    lda #FIELD_TRIES
    sta a:FieldTries
    jsr StartMotor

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
    bne TestHalf

    ;; No try is left.
    Failed:
    lda #ERROR_IO

    ;; Ends with the error in A.
    Fail:
    brl SetError

    ;; Half of the tries are gone.
    TestHalf:
    lda a:FieldTries
    cmp #FIELD_TRIES / 2
    beq FromTrack0

    ;; Reads an address field. A disk that gives no mark uses two tries. When the disk does not turn, this ends at once,
    ;; with <DISK_ERROR_BAD_ADDRESS> for the error: it is still in A, in the place of <ERROR_OFFLINE>.
    NextField:
    jsr ReadAddressField
    bcc CheckTrack
    bit SearchPages
    bpl FieldAgain
    bvc Fail
    dec a:FieldTries
    bne FieldAgain
    bra Failed

    ;; Compares the track. Bit 0 of the side is the track's bit 6.
    CheckTrack:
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
    bra SeekAgain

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
    cmp #COMMAND_WRITE_BLOCK
    beq WriteSectorData
    jsr ReadDataField
    bcs FieldAgain
    bit a:DirectRead
    bmi Stored
    jsr StoreBlock

    ;; The block is in the buffer.
    Stored:
    clc
    lda a:DiskErrors
    beq Good
    lda #ERROR_IO | ERROR_SOFT
    brl SetError

    ;; No error.
    Good:
    clc
    rts

    ;; Writes the data field. It is not read back.
    WriteSectorData:
    jsr WriteData
    clc
    rts
.endproc

;; Tells if <ReadDataDirect> can put a block right in the buffer: not one with its tags, and not in memory that is slow,
;; that has switches or the text pages, or that <ShadowRegister> copies to the slow memory. It lets the switches and the
;; text pages pass when no graphics are copied.
;; In: BufferPointer = the buffer
;; Out: DirectRead = $FF for a buffer that will do, or 0
.proc TestDirectRead
    stz a:DirectRead
    bit a:TaggedBlocks
    bmi Return
    ldy BufferPointer + 2
    cpy #$E0
    bcc TestBank
    cpy #$E2
    bcc Return

    ;; Any other bank from 2 up will do, but for a buffer that starts in its last page.
    TestBank:
    cpy #2
    bcc TestShadow
    ldx BufferPointer + 1
    cpx #$FF
    bne Direct
    bra Return

    ;; All of banks 0 and 1 will do when no graphics are copied; if not, the block's first page
    ;; and the second after it must. That is the page after the block when the buffer starts at a page.
    TestShadow:
    lda ShadowRegister
    and #SHADOW_NO_GRAPHICS
    cmp #SHADOW_NO_GRAPHICS
    beq Direct
    ldx BufferPointer + 1
    jsr TestPage
    bcs Return
    ldx BufferPointer + 1
    inx
    inx
    jsr TestPage
    bcs Return

    ;; The buffer will do.
    Direct:
    dec a:DirectRead

    ;; <DirectRead> has the answer.
    Return:
    rts
.endproc

;; Tells if a page of bank 0 or 1 will do for <TestDirectRead>. $D0 to $FE and $A0 to $BF do, and $0C to $1F.
;; In: A = the bits of <ShadowRegister> for the graphics, each set when its pages are not copied
;; In: X = the page
;; In: Y = the bank
;; Out: carry = set when it will not do
;; Keeps: A, X, Y
.proc TestPage
    cpx #$FF
    beq Bad
    cpx #$D0
    bcs Good
    cpx #$C0
    bcs Bad
    cpx #$A0
    bcs Good
    cpx #$0C
    bcc Bad
    cpy #1
    bne TestHires
    cpx #$60
    bcc TestHires

    ; Bank 1's Super Hi-Res pages. This tests page zero's $08 with A: it was to be `bit #SHADOW_NO_SUPER_HI_RES`.
    bit SHADOW_NO_SUPER_HI_RES
    bne Good
    bra Bad

    ;; The Hi-Res pages. $60 to $9F of bank 0 count as page 2's.
    TestHires:
    cpx #$20
    bcc Good
    cpx #$40
    bcs TestPage2
    bit #SHADOW_NO_HI_RES_1
    bra TestBit

    ;; The second Hi-Res page.
    TestPage2:
    bit #SHADOW_NO_HI_RES_2

    ;; Bank 1's pages also have a bit of their own.
    TestBit:
    bne Good
    cpy #0
    beq Bad
    bit #SHADOW_NO_AUX_HI_RES
    beq Bad

    ;; The page will do.
    Good:
    clc
    rts

    ;; It will not.
    Bad:
    sec
    rts
.endproc
.else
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
.endif
