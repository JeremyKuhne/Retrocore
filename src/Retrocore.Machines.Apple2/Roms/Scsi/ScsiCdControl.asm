; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 14: APPLE'S CD-ROM DRIVE
;;
;; Runs the control codes $20 to $2A, most of them AppleCD's own commands for playing sound; and gets whether a
;; partition is ProDOS's.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 14

.org $CC00

;; Gets whether a map entry's type is ProDOS's, in capitals or small letters.
;; In: BufferPointer = the entry
;; Out: MapFound = $FF if it is, 0 if not
.proc CheckPartitionType
    ; The type is at +48. Only the first nine letters count, so both `Apple_PRODOS` and `Apple PRODOS` do... each
    ; letter as one of the two texts has it.
    ldy #MapEntry::TYPE
    ldx #0

    NextLetter:
    lda (BufferPointer),y
    cmp a:TypeWithSpace,x
    beq Same
    cmp a:TypeWithUnderline,x
    bne IsNot

    Same:
    iny
    inx
    cpx #9
    bne NextLetter
    lda #$FF
    bne KeepAnswer                  ; always

    IsNot:
    lda #0

    KeepAnswer:
    sta MapFound
    ldy SlotOffset
    rts
.endproc

;; The type, as Apple's own partitioning program for this card writes it but for the capitals.
TypeWithSpace:
    .byte "apple PRODO"

;; The type, as other programs write it but for the capitals.
TypeWithUnderline:
    .byte "APPLE_prodos"

;; Control codes $20 to $2A: AppleCD's own commands, and a format.
.proc CdControl
    lda CallKind
    and #CALL_EXTENDED
    beq ShortParameters
    lda IsGs
    bne LongControl
    ldy #6
    bne LoadCode                    ; always

    ShortParameters:
    ldy #4

    LoadCode:
    lda (ParameterPointer),y
    ; Falls into RunControl.
.endproc

;; Runs a control code's routine.
;; In: A = the code
.proc RunControl
    sec
    sbc #$20
    tax
    lda a:ControlLow,x
    sta JumpVector
    lda a:ControlHigh,x
    sta JumpVector+1
    jmp (JumpVector)
.endproc

;; Loads an extended call's code.
.proc LongControl
    ldy #6
    lda [ParameterPointer],y
    jmp RunControl
.endproc

;; The control codes' routines, low bytes, from $20.
ControlLow:
    .byte <ControlFindTrack, <ControlPlay, <ControlPause, <ControlStop, <ControlAudioStatus, <ControlScan
    .byte <EjectDisc, <ControlReadContents, <ControlReadSubcode, <ControlReadHeader, <ControlFormat

;; The control codes' routines, high bytes.
ControlHigh:
    .byte >ControlFindTrack, >ControlPlay, >ControlPause, >ControlStop, >ControlAudioStatus, >ControlScan
    .byte >EjectDisc, >ControlReadContents, >ControlReadSubcode, >ControlReadHeader, >ControlFormat

;; Control code $20: finds a track to play.
.proc ControlFindTrack
    jsr CheckKind
    jsr MakeFindTrack
    ; Falls into RunWithoutData.
.endproc

;; Sends the command, and takes its status.
.proc RunWithoutData
    jsr ToStartCommand
    jsr WaitForStatus
    jsr ToWaitForStatus
    lda ErrorCode
    beq Done
    lda #ERROR_IO
    jmp FailWithPorts

    Done:
    rts
.endproc

;; Ends the call with an error unless the device is a CD-ROM drive.
;; Keeps: X
.proc CheckKind
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne NotCdRom
    rts

    NotCdRom:
    lda #ERROR_BAD_CONTROL
    ; Falls into FailWithPorts.
.endproc

;; Ends the call with an error.
;; In: A = the error
.proc FailWithPorts
    ldy SlotOffset
    jmp Fail
.endproc

;; Control code $21: plays.
.proc ControlPlay
    jsr CheckKind
    jsr MakePlay
    jmp RunWithoutData
.endproc

;; Control code $22: pauses, or goes on.
.proc ControlPause
    jsr CheckKind
    jsr MakePause
    jmp RunWithoutData
.endproc

;; Control code $23: sets where to stop playing.
.proc ControlStop
    jsr CheckKind
    jsr MakeStop
    jmp RunWithoutData
.endproc

;; Control code $24: how the playing goes.
.proc ControlAudioStatus
    jsr CheckKind
    jsr MakeAudioStatus
    jsr ToStartCommand
    jsr WaitForDataIn
    jmp ReceiveByHand
.endproc

;; Control code $25: plays fast, forward or back.
.proc ControlScan
    jsr CheckKind
    jsr MakeScan
    jmp RunWithoutData
.endproc

;; Control codes $04 and $26: ejects the disc.
.proc EjectDisc
    jsr CheckKind
    jsr MakeEject
    jmp RunWithoutData
.endproc

;; Control code $27: reads the table of contents.
.proc ControlReadContents
    jsr CheckKind
    jsr MakeReadContents
    jsr ToStartCommand
    jsr WaitForDataIn
    jmp ReceiveByHand
.endproc

;; Control code $28: reads where the disc is playing.
.proc ControlReadSubcode
    jsr CheckKind
    jsr MakeReadSubcode
    jsr ToStartCommand
    jsr WaitForDataIn
    jmp ReceiveByHand
.endproc

;; Control code $29: reads a block's header.
.proc ControlReadHeader
    jsr CheckKind
    jsr MakeReadHeader
    jsr ToStartCommand
    jsr WaitForDataIn
    jmp ReceiveByHand
.endproc

;; Control code $2A: formats the device with an interleave.
;;
;; The interleave stands in the parameter list where other calls have the control list's address, low byte.
.proc ControlFormat
    ldy #2
    lda (ParameterPointer),y
    sta FormatInterleave
    lda #CALL_FORMAT_DEVICE
    jmp CallFromBank14
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallFromBank14.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank14
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Takes a command's data by hand, and its status.
.proc ReceiveByHand
    ldy SlotOffset
    lda #$FF
    sta UnusedFlag
    lda TransferMode
    sta Counter
    lda #TRANSFER_BY_HAND
    sta TransferMode
    lda #CALL_TAKE_DATA_AND_STATUS
    jsr CallFromBank14
    lda Counter
    sta TransferMode
    rts
.endproc

;; Calls bank 0's `WaitForStatus`.
.proc ToWaitForStatus
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank14
.endproc

;; Waits for the drive to have data.
;;
;; If it has its status instead, the call ends with an error.
;; Keeps: X
.proc WaitForDataIn
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_DATA_IN
    beq Done
    cmp #BUS_REQUEST | PHASE_STATUS
    beq IoErrorFailure
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Waits for the drive to have its status.
;; Keeps: X
.proc WaitForStatus
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_STATUS
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    ldy SlotOffset
    jmp Fail
.endproc

;; Starts the timer for <CountLongTimer>.
;; Keeps: X, Y
.proc StartLongTimer
    lda #$FF
    sta Timer
    sta TimerMiddle
    lda #3
    sta TimerHigh
    rts
.endproc

;; Counts the timer down.
;; Out: carry = set when the time is up
;; Keeps: X, Y
.proc CountLongTimer
    dec Timer
    bne TimeLeft
    dec TimerMiddle
    bne TimeLeft
    dec TimerHigh
    beq TimeUp

    TimeLeft:
    clc
    rts

    TimeUp:
    sec
    rts
.endproc

;; Sets a six-byte command's length.
;;
;; Nothing calls it, and its branch would not be taken.
;; Keeps: Y
.proc UnusedShortCommand
    lda #6
    sta CommandLength
    beq ClearCommandBytes
    ; Falls into ClearCommand.
.endproc

;; Makes a ten-byte command of zeros but for its code.
;; Keeps: Y
.proc ClearCommand
    lda #LONG_COMMAND
    sta CommandLength
    ; Falls into ClearCommandBytes.
.endproc

;; Clears <CommandBlock> but for its code.
;; Keeps: Y
.proc ClearCommandBytes
    ldx #LONG_COMMAND
    lda #0

    ClearByte:
    sta CommandBlock,x
    dex
    bne ClearByte
    rts
.endproc

;; Makes AppleCD's command to find a track.
.proc MakeFindTrack
    jsr ClearCommand
    lda #CD_FIND_TRACK
    sta CommandBlock
    jsr ReadPosition
    rts
.endproc

;; Makes AppleCD's command to play.
.proc MakePlay
    jsr ClearCommand
    lda #CD_PLAY
    sta CommandBlock
    jmp ReadPosition
.endproc

;; Makes AppleCD's command to pause, where the control list's first byte is 0, or to go on.
.proc MakePause
    jsr ClearCommand
    lda #CD_PAUSE
    sta CommandBlock
    jsr LoadListPointer
    ldy #0
    jsr NeedsLongPointer
    bcc ShortLoad
    jsr LoadLongByte
    bcc CheckByte

    ShortLoad:
    lda (BufferPointer),y

    CheckByte:
    bne Done
    lda #$10
    sta CommandBlock+1

    Done:
    rts
.endproc

;; Makes AppleCD's command that sets where to stop.
.proc MakeStop
    jsr ClearCommand
    lda #CD_STOP
    sta CommandBlock
    jsr LoadListPointer
    ldy #$FF
    jsr ReadPlace
    jmp ReadPlaceKind
.endproc

;; Makes AppleCD's command for how the playing goes.
.proc MakeAudioStatus
    jsr ClearCommand
    lda #CD_AUDIO_STATUS
    sta CommandBlock
    lda #$FF
    sta CommandBlock+8
    jmp LoadListPointer
.endproc

;; Makes AppleCD's command to play fast.
.proc MakeScan
    jsr ClearCommand
    lda #CD_SCAN
    sta CommandBlock
    jmp ReadPosition
.endproc

;; Makes AppleCD's command to eject the disc.
;; Keeps: Y
.proc MakeEject
    jsr ClearCommand
    lda #CD_EJECT
    sta CommandBlock
    lda #1
    sta CommandBlock+1
    rts
.endproc

;; Makes AppleCD's command to read the table of contents, from the control list's track, byte count and type.
.proc MakeReadContents
    jsr ClearCommand
    lda #CD_READ_CONTENTS
    sta CommandBlock
    jsr LoadListPointer
    ldy #0
    jsr NeedsLongPointer
    bcs LongList
    lda (BufferPointer),y
    sta CommandBlock+5
    iny
    lda (BufferPointer),y
    sta CommandBlock+8
    iny
    lda (BufferPointer),y
    sta CommandBlock+7
    jmp ReadPlaceKind

    LongList:
    clc
    xce
    lda [BufferPointer],y
    sta CommandBlock+5
    iny
    lda [BufferPointer],y
    sta CommandBlock+8
    iny
    lda [BufferPointer],y
    sta CommandBlock+7
    sec
    xce
    jmp ReadPlaceKind
.endproc

;; Makes AppleCD's command for where the disc is playing.
.proc MakeReadSubcode
    jsr ClearCommand
    lda #CD_READ_SUBCODE
    sta CommandBlock
    lda #$FF
    sta CommandBlock+8
    jmp LoadListPointer
.endproc

;; Makes AppleCD's command to read the header of the block that the control list gives.
.proc MakeReadHeader
    jsr ClearCommand
    lda #CD_READ_HEADER
    sta CommandBlock
    jsr LoadListPointer
    ldy #$FF
    jsr ReadPlace
    lda #$FF
    sta CommandBlock+8
    rts
.endproc

;; Reads a position from the control list into the command: whether to wait, how to play, the place in four bytes with
;; the low byte first, and the kind of place.
;; Keeps: X
.proc ReadPosition
    jsr LoadListPointer
    ldy #0
    jsr NeedsLongPointer
    bcc ShortFlag
    jsr LoadLongByte
    bcc CheckFlag

    ShortFlag:
    lda (BufferPointer),y

    CheckFlag:
    beq NoFlag
    iny
    jsr NeedsLongPointer
    bcc ShortMode
    jsr LoadLongByte
    bcc AddFlag

    ShortMode:
    lda (BufferPointer),y

    AddFlag:
    ora #$10
    bne StoreMode                   ; always

    NoFlag:
    iny
    jsr NeedsLongPointer
    bcc ShortMode2
    jsr LoadLongByte
    bcc StoreMode

    ShortMode2:
    lda (BufferPointer),y

    StoreMode:
    sta CommandBlock+1
    jsr ReadPlace
    ; Falls into ReadPlaceKind.
.endproc

;; Puts the control list's next byte, the kind of place, in the top two bits of the command's last byte.
;; Keeps: X
.proc ReadPlaceKind
    iny
    jsr NeedsLongPointer
    bcc ShortKind
    jsr LoadLongByte
    bcc ShiftKind

    ShortKind:
    lda (BufferPointer),y

    ShiftKind:
    ldy #5

    ShiftBit:
    asl
    dey
    bpl ShiftBit
    sta CommandBlock+9
    rts
.endproc

;; Reads the place from the control list.
;; In: Y = the byte before it
;; Keeps: X
.proc ReadPlace
    iny
    lda CallKind
    and #CALL_EXTENDED
    beq ShortList
    lda IsGs
    bne LongList

    ShortList:
    jmp ReadShortPlace

    LongList:
    jmp ReadLongPlace
.endproc

;; Gets whether the control list's address has a bank: in an extended call on a IIgs.
;; Out: carry = set if it does
;; Keeps: X, Y
.proc NeedsLongPointer
    lda CallKind
    and #CALL_EXTENDED
    beq ItDoesNot
    lda IsGs
    bne ItDoes

    ItDoesNot:
    clc
    rts

    ItDoes:
    sec
    rts
.endproc

;; Loads a byte through the four-byte pointer.
;; In: Y = which
;; Out: A = the byte; carry = clear
;; Keeps: X, Y
.proc LoadLongByte
    clc
    xce
    lda [BufferPointer],y
    sec
    xce
    rts
.endproc

;; Reads the place from the control list's start.
;;
;; Nothing calls it.
;; Keeps: X
.proc ReadPlaceAtStart
    lda CallKind
    and #CALL_EXTENDED
    beq ShortStart
    lda IsGs
    bne ReadLongPlaceAtStart

    ShortStart:
    ldy #0
    ; Falls into ReadShortPlace.
.endproc

;; Reads the place through a two-byte pointer.
;; In: Y = where it is
;; Keeps: X
.proc ReadShortPlace
    lda (BufferPointer),y
    sta CommandBlock+5
    iny
    lda (BufferPointer),y
    sta CommandBlock+4
    iny
    lda (BufferPointer),y
    sta CommandBlock+3
    iny
    lda (BufferPointer),y
    sta CommandBlock+2
    rts
.endproc

;; Reads the place at the control list's start through a four-byte pointer.
;; Keeps: X
.proc ReadLongPlaceAtStart
    ldy #0
    clc
    xce
    ; Falls into ReadLongPlace.
.endproc

;; Reads the place through a four-byte pointer.
;; In: Y = where it is
;; Keeps: X
.proc ReadLongPlace
    lda [BufferPointer],y
    sta CommandBlock+5
    iny
    lda [BufferPointer],y
    sta CommandBlock+4
    iny
    lda [BufferPointer],y
    sta CommandBlock+3
    iny
    lda [BufferPointer],y
    sta CommandBlock+2
    sec
    xce
    rts
.endproc

;; Reads the address of the control list from the call's parameter list.
;; Out: BufferPointer = the address; Y = <SlotOffset>
;; Keeps: X
.proc LoadListPointer
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointer
    lda IsGs
    bne LongPointer

    ShortPointer:
    ldy #2
    lda (ParameterPointer),y
    sta BufferPointer
    iny
    lda (ParameterPointer),y
    sta BufferPointer+1

    Done:
    ldy SlotOffset
    rts

    LongPointer:
    clc
    xce
    ldy #2
    lda [ParameterPointer],y
    sta BufferPointer
    iny
    lda [ParameterPointer],y
    sta BufferPointer+1
    iny
    lda [ParameterPointer],y
    sta BufferPointer+2
    iny
    lda [ParameterPointer],y
    sta BufferPointer+3
    sec
    xce
    jmp Done
.endproc

;; Takes the status, and as long as it says that the disk is busy, asks again.
.proc WaitWhileBusy
    jsr ToWaitForStatus
    lda ScsiStatus
    cmp #SCSI_BUSY
    bne KeepStatus

    ; 118 rounds of 256 tries, but for the first, of 118.
    lda #WAITING_BUSY
    sta InitState
    sta BusyTries
    sta MapEntry

    AskAgain:
    lda #CALL_TEST_READY
    jsr CallFromBank14
    lda ScsiStatus
    cmp #SCSI_BUSY
    bne NotBusy
    dec MapEntry
    bne AskAgain
    dec BusyTries
    bne AskAgain

    NotBusy:
    lda #INITIALIZED
    sta InitState

    KeepStatus:
    lda ScsiStatus
    sta ErrorCode
    rts
.endproc

;; Ends the call with an error, through `Abort`.
;; In: A = the error
.proc Fail
    sta ErrorCode
    lda #CALL_ABORT
    ldx #0
    jmp CallBank
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFC2, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_CHECK_PARTITION_TYPE >> 4) * 2, "The calls look elsewhere."
    .word CheckPartitionType
    .assert * = BankTable + (CALL_CD_CONTROL >> 4) * 2, "The calls look elsewhere."
    .word CdControl
    .assert * = BankTable + (CALL_EJECT_DISC >> 4) * 2, "The calls look elsewhere."
    .word EjectDisc
    .assert * = BankTable + (CALL_WAIT_WHILE_BUSY >> 4) * 2, "The calls look elsewhere."
    .word WaitWhileBusy

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte 0, 0, 0, 0
