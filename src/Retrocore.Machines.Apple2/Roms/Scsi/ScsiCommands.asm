; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 3: SCSI COMMANDS
;;
;; Makes and runs the SCSI commands that every kind of device has, for control codes and for the firmware itself.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 3

.org $CC00

;; Makes a TEST UNIT READY.
;; Keeps: Y
.proc MakeTestReady
    jsr ClearCommand
    lda #TEST_UNIT_READY
    sta CommandBlock
    rts
.endproc

;; Makes a REQUEST SENSE for up to 28 bytes, to the call's buffer.
.proc MakeRequestSense
    jsr ClearCommand
    lda #REQUEST_SENSE
    sta CommandBlock
    lda #SENSE_SIZE
    sta CommandBlock+4
    jmp LoadBuffer
.endproc

;; Makes an INQUIRY for up to 145 bytes, to the call's buffer.
.proc MakeInquiry
    jsr ClearCommand
    lda #INQUIRE
    sta CommandBlock
    lda #145
    sta CommandBlock+4
    jmp LoadBuffer
.endproc

;; Makes a FORMAT UNIT with the interleave in <FormatInterleave>.
;;
;; The disk uses its own list of bad blocks.
;; Keeps: Y
.proc MakeFormat
    jsr ClearCommand
    lda #FORMAT_UNIT
    sta CommandBlock
    lda FormatInterleave
    sta CommandBlock+4
    rts
.endproc

;; Makes a READ CAPACITY, to the call's buffer.
.proc MakeReadCapacity
    ldx #9
    lda #LONG_COMMAND
    sta CommandLength
    lda #0

    Again:
    sta CommandBlock,x
    dex
    bne Again
    lda #READ_CAPACITY
    sta CommandBlock
    jmp LoadBuffer
.endproc

;; Asks the disk whether it is ready.
;;
;; While the disks are being found, a disk that isn't is no error here.
.proc TestReady
    jsr MakeTestReady
    jsr RunWithoutData
    lda InitState
    cmp #INITIALIZED
    bne Done
    lda ErrorCode
    beq Done

    ; The error that REQUEST SENSE tells of ends the call in `CheckSense`, if it is one the firmware knows.
    lda #CALL_CHECK_SENSE
    jsr CallFromBank3
    lda #ERROR_IO
    jmp Fail

    Done:
    rts
.endproc

;; Formats the disk, however long it takes.
.proc FormatDevice
    jsr CheckWritable
    jsr MakeFormat
    jsr ToStartCommand

    WaitForStatus:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_STATUS
    bne WaitForStatus
    jsr ToWaitForStatus
    lda ScsiStatus
    beq Inquire::Done
    jmp ReadCapacity::CommandFailed
.endproc

;; Asks the disk what went wrong with the last command.
.proc RequestSense
    jsr MakeRequestSense
    jsr ToStartCommand
    jmp ReceiveSense
.endproc

;; Asks the device what it is.
;; Entry:
;;   Done = where <FormatDevice> goes
.proc Inquire
    jsr MakeInquiry
    jsr ToStartCommand

    ; The end of the command puts back the caller's <BlockNumber>, so this keeps the call's.
    lda BlockNumber
    sta SavedCommandPointer
    lda BlockNumber+1
    sta SavedCommandPointer+1
    jsr ReceiveAny
    lda SavedCommandPointer
    sta BlockNumber
    lda SavedCommandPointer+1
    sta BlockNumber+1

    Done:
    rts
.endproc

;; Asks the disk how many blocks it has, and their size.
;; Entry:
;;   CommandFailed = where <FormatDevice> goes
.proc ReadCapacity
    jsr MakeReadCapacity
    jsr ToStartCommand
    lda BufferPointer
    sta SavedCommandPointer
    lda BufferPointer+1
    sta SavedCommandPointer+1
    jsr ReceiveAny
    lda SavedCommandPointer
    sta BufferPointer
    lda SavedCommandPointer+1
    sta BufferPointer+1
    lda ErrorCode
    beq Done
    lda InitState
    cmp #INITIALIZED
    bne Done

    CommandFailed:
    lda #ERROR_IO
    jmp Fail

    Done:
    ldy SlotOffset
    rts
.endproc

;; Makes a RESERVE.
;; Keeps: Y
.proc MakeReserve
    jsr ClearCommand
    lda #RESERVE_UNIT
    sta CommandBlock
    lda #1
    sta CommandBlock+4
    rts
.endproc

;; Makes a RELEASE.
.proc MakeRelease
    jsr ClearCommand
    lda #RELEASE_UNIT
    sta CommandBlock
    lda #$1C                        ; RELEASE has no count: the byte means nothing there
    sta CommandBlock+4
    jmp LoadBuffer
.endproc

;; Makes a READ DEFECT DATA for up to 252 bytes of the drive maker's and the found bad blocks, to the call's buffer.
.proc MakeReadDefects
    ldx #LONG_COMMAND
    stx CommandLength
    lda #0

    Again:
    sta CommandBlock,x
    dex
    bne Again
    lda #READ_DEFECTS
    sta CommandBlock
    lda #$FC
    sta CommandBlock+8
    lda #$1D
    sta CommandBlock+2
    jmp LoadBuffer
.endproc

;; Makes a SEND DIAGNOSTIC that has the device test itself.
.proc MakeSendDiagnostic
    jsr ClearCommand
    lda #SEND_DIAGNOSTIC
    sta CommandBlock
    lda #4
    sta CommandBlock+1
    jmp LoadBuffer
.endproc

;; Makes a MODE SENSE for as many bytes as the call's parameter list says, to its buffer.
;; Entry:
;;   LoadCount = where <UnusedLoadCount> goes
.proc MakeModeSense
    jsr ClearCommand
    lda #MODE_SENSE
    sta CommandBlock

    ; In an extended call the count is two bytes on. The test for ProDOS's call can't be met with bit 6 set.
    lda CallKind
    and #CALL_EXTENDED
    beq ShortCall
    lda CallKind
    cmp #CALL_PRODOS
    bne UnusedLoadCount::ExtendedCall

    ShortCall:
    ldy #5

    LoadCount:
    lda (ParameterPointer),y
    jmp UnusedLoadCount::KeepCount
.endproc

;; Loads the count through the four-byte pointer.
;;
;; Nothing calls it, but <MakeModeSense> uses its end.
;; Entry:
;;   KeepCount = where <MakeModeSense> goes
;;   ExtendedCall = where <MakeModeSense> goes
;; Keeps: X
.proc UnusedLoadCount
    ldy #7
    lda [ParameterPointer],y

    KeepCount:
    sta CommandBlock+4
    jsr LoadBuffer
    rts

    ExtendedCall:
    ldy #7
    bne MakeModeSense::LoadCount    ; always
.endproc

;; Makes a REASSIGN BLOCKS, with the list in the call's buffer.
.proc MakeReassign
    jsr ClearCommand
    lda #REASSIGN_BLOCKS
    sta CommandBlock
    jmp LoadBuffer
.endproc

;; Makes a six-byte command of zeros but for its code.
;; Keeps: Y
.proc ClearCommand
    ldx #6
    stx CommandLength
    lda #0

    ClearByte:
    sta CommandBlock,x
    dex
    bne ClearByte
    rts
.endproc

;; Reads the call's buffer from its parameter list.
;; Out: BufferPointer = the buffer; Y = <SlotOffset>
;; Keeps: X
.proc LoadBuffer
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
    jmp Done
.endproc

;; Calls `ReadControlBlock`.
;;
;; Nothing calls it.
.proc ToReadControlBlock
    lda #CALL_READ_CONTROL_BLOCK
    ; Falls into CallFromBank3.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank3
    ldy SlotOffset
    ldx #THIS_BANK
    jsr CallBank
    rts
.endproc

;; Sends the command, which has no data, and takes its status.
.proc RunWithoutData
    lda #CALL_START_COMMAND
    jsr CallFromBank3
    ; Falls into ToWaitForStatus.
.endproc

;; Calls bank 0's `WaitForStatus`.
.proc ToWaitForStatus
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank3
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    jmp CallFromBank3
.endproc

;; Sends the command, takes its data, and its status.
;;
;; Nothing calls it.
.proc RunWithData
    lda #CALL_START_COMMAND
    jsr CallFromBank3
    jsr ReceiveAny
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank3
.endproc

;; Takes as many bytes as the disk gives, and the status.
.proc ReceiveAny
    lda CommandTimeout
    sta TimerMiddle
    jsr SetByHand
    lda #CALL_TAKE_DATA_AND_STATUS
    jsr CallFromBank3
    lda SavedEntry
    sta TransferMode
    rts
.endproc

;; Takes as many bytes as the disk gives, once it is ready to, and the status.
.proc ReceiveSense
    jsr SetByHand
    jsr WaitForDataIn
    lda #CALL_RECEIVE_DATA
    jsr CallFromBank3
    lda SavedEntry
    sta TransferMode
    jmp ToWaitForStatus
.endproc

;; Gives as many bytes as the disk takes, and takes the status.
.proc SendAny
    jsr SetByHand
    lda #CALL_GIVE_DATA_AND_STATUS
    jsr CallFromBank3
    lda SavedEntry
    sta TransferMode
    rts
.endproc

;; Keeps <TransferMode> and has the data move by hand.
;; Keeps: X
.proc SetByHand
    ldy SlotOffset
    lda #$FF
    sta UnusedFlag
    lda TransferMode
    sta SavedEntry
    lda #TRANSFER_BY_HAND
    sta TransferMode
    rts
.endproc

;; Takes data in the mode <TRANSFER_BY_HAND_2>.
;;
;; Nothing calls it.
.proc ReceiveOther
    jsr SetByHand2
    lda #CALL_TAKE_DATA_AND_STATUS
    jsr CallFromBank3
    jmp SendOther::RestoreMode
.endproc

;; Gives data in the mode <TRANSFER_BY_HAND_2>.
;;
;; Nothing calls it.
;; Entry:
;;   RestoreMode = where <ReceiveOther> goes
.proc SendOther
    jsr SetByHand2
    lda #CALL_GIVE_DATA_AND_STATUS
    jsr CallFromBank3

    RestoreMode:
    lda SavedMode
    sta TransferMode
    rts
.endproc

;; Keeps <TransferMode> and sets the mode of <ReceiveOther>.
;; Keeps: X
.proc SetByHand2
    lda TransferMode
    sta SavedMode
    lda #TRANSFER_BY_HAND_2
    sta TransferMode
    ldy SlotOffset
    rts
.endproc

;; Ends the call with an error if the disk is write-protected.
;; Keeps: X, Y
.proc CheckWritable
    lda DeviceKind
    and #STATUS_PROTECTED
    beq Done
    lda #ERROR_PROTECTED
    jmp Fail

    Done:
    rts
.endproc

;; Has the disk put other blocks in the place of those in the call's list.
;; Entry:
;;   CommandFailed = where <SendDiagnostic> goes
.proc ReassignBlocks
    jsr CheckWritable
    jsr MakeReassign
    jsr ToStartCommand
    jsr WaitForDataOut
    bcs CommandFailed
    jmp SendAny

    CommandFailed:
    lda #ERROR_IO
    sta ErrorCode
    rts
.endproc

;; Waits a little for the disk to want data.
;; Out: carry = set if it doesn't
.proc WaitForDataOut
    ldx #3

    LookAgain:
    lda BusStatus,y
    and #PHASE_MASK
    beq Succeed
    jsr WaitAWhile
    dex
    bne LookAgain
    sec
    rts

    Succeed:
    clc
    rts
.endproc

;; Waits about a third of a second.
;; Out: Y = <SlotOffset>
;; Keeps: X
.proc WaitAWhile
    ldy #0
    sty Timer

    DelayLoop:
    dey
    bne DelayLoop
    dec Timer
    lda Timer
    bne DelayLoop
    ldy SlotOffset
    rts
.endproc

;; Waits a little for the disk to have data.
;; Out: carry = set if it doesn't
.proc WaitForDataIn
    ldx #2

    LookAgain:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_IN
    beq Succeed
    jsr WaitAWhile
    dex
    bne LookAgain
    sec
    rts

    Succeed:
    clc
    rts
.endproc

;; An entry that nothing calls.
;; Keeps: X, Y
.proc DoNothing
    rts
.endproc

;; Reads the device's settings.
.proc ModeSense
    jsr MakeModeSense
    jsr ToStartCommand
    lda CommandBlock+4
    beq NoData
    jsr ReceiveAny
    rts

    NoData:
    jmp ToWaitForStatus
.endproc

;; Keeps the device for this computer.
.proc Reserve
    jsr MakeReserve
    jmp RunWithoutData
.endproc

;; Gives a kept device up.
.proc Release
    jsr MakeRelease
    jmp RunWithoutData
.endproc

;; Reads the list of bad blocks.
.proc ReadDefects
    jsr MakeReadDefects
    jsr ToStartCommand

    WaitForPhase:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_IN
    beq DataIn
    cmp #PHASE_STATUS
    beq StatusIn
    bne WaitForPhase

    DataIn:
    jmp ReceiveAny

    StatusIn:
    jsr ToWaitForStatus
    lda ErrorCode
    bne CommandFailed
    rts

    CommandFailed:
    lda #ERROR_IO
    ldy SlotOffset
    jmp Fail
.endproc

;; Has the device test itself.
.proc SendDiagnostic
    jsr MakeSendDiagnostic
    jsr ToStartCommand
    ldx #THIS_BANK
    lda #CALL_WAIT_FOR_STATUS
    jsr CallBank
    lda ScsiStatus
    bne CommandFailed
    rts

    CommandFailed:
    jmp ReassignBlocks::CommandFailed
.endproc

;; Resets everything on the bus, and looks whether the disk is ready again.
.proc ResetBus
    lda CallUnit
    beq BadUnit
    lda #ICR_RESET
    sta InitiatorCommand,y
    jmp TestReady

    BadUnit:
    lda #ERROR_BAD_UNIT
    jmp Fail
.endproc

;; REQUEST SENSE, as <RequestSense>, but to the address that <BufferPointer> has.
.proc ReadSense
    jsr ClearCommand
    lda #REQUEST_SENSE
    sta CommandBlock
    lda #SENSE_SIZE
    sta CommandBlock+4
    jsr ToStartCommand
    jsr ReceiveAny
    rts
.endproc

;; Goes to the 65816's native mode.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc GoNative
    clc
    xce
    rts
.endproc

;; Goes to the 65816's emulation mode.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc GoEmulation
    sec
    xce
    rts
.endproc

;; Sets the IIgs's fast speed, and clears the rest of the register.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc GoFast
    lda #GS_FAST
    sta GsSpeedRegister
    rts
.endproc

;; Sets the IIgs's slow speed.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc GoSlow
    lda #GS_SLOW
    sta GsSpeedRegister
    rts
.endproc

;; Keeps the volumes' timeouts in <WorkList>, and empties <VolumeTable>, before the disks are found again.
;; Entry:
;;   Done = where <RestoreTimeouts> goes
.proc KeepTimeouts
    ldx #0
    lda #>VolumeTable
    sta EntryPointer+1
    lda #<VolumeTable
    sta EntryPointer

    KeepOne:
    ldy #VolumeEntry::TIMEOUT
    lda (EntryPointer),y
    sta WorkList,x
    inx
    lda EntryPointer
    clc
    adc #VOLUME_ENTRY_SIZE
    sta EntryPointer
    ldy #0
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    beq KeepOne

    ; The first free entry ended the loop; $FF ends the list.
    lda #$FF
    sta WorkList,x
    lda #0
    ldx #7 * VOLUME_ENTRY_SIZE - 1

    ClearByte:
    sta VolumeTable,x
    dex
    bpl ClearByte

    Done:
    ldy SlotOffset
    rts
.endproc

;; Puts back the volumes' timeouts, in the order they had.
.proc RestoreTimeouts
    ldx #0
    lda #>VolumeTable
    sta EntryPointer+1
    lda #<VolumeTable
    sta EntryPointer

    RestoreOne:
    ldy #VolumeEntry::TIMEOUT
    lda WorkList,x
    sta (EntryPointer),y
    inx
    lda EntryPointer
    clc
    adc #VOLUME_ENTRY_SIZE
    sta EntryPointer
    lda WorkList,x
    cmp #$FF
    bne RestoreOne
    beq KeepTimeouts::Done
.endproc

;; Two names, which nothing prints.
Authors:
    .byte "JEFF ZIAS"
    .byte "EVA HENIN"

;; Ends the call with an error, through `Abort`.
;; In: A = the error
.proc Fail
    sta ErrorCode
    lda #CALL_ABORT
    ldx #0
    jmp CallBank
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFAB, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_REASSIGN_BLOCKS >> 4) * 2, "The calls look elsewhere."
    .word ReassignBlocks
    .assert * = BankTable + (CALL_DO_NOTHING >> 4) * 2, "The calls look elsewhere."
    .word DoNothing
    .assert * = BankTable + (CALL_MODE_SENSE >> 4) * 2, "The calls look elsewhere."
    .word ModeSense
    .assert * = BankTable + (CALL_RESERVE >> 4) * 2, "The calls look elsewhere."
    .word Reserve
    .assert * = BankTable + (CALL_RELEASE >> 4) * 2, "The calls look elsewhere."
    .word Release
    .assert * = BankTable + (CALL_READ_DEFECTS >> 4) * 2, "The calls look elsewhere."
    .word ReadDefects
    .assert * = BankTable + (CALL_SEND_DIAGNOSTIC >> 4) * 2, "The calls look elsewhere."
    .word SendDiagnostic
    .assert * = BankTable + (CALL_KEEP_TIMEOUTS >> 4) * 2, "The calls look elsewhere."
    .word KeepTimeouts
    .assert * = BankTable + (CALL_RESTORE_TIMEOUTS >> 4) * 2, "The calls look elsewhere."
    .word RestoreTimeouts
    .assert * = BankTable + (CALL_INQUIRE >> 4) * 2, "The calls look elsewhere."
    .word Inquire
    .assert * = BankTable + (CALL_TEST_READY >> 4) * 2, "The calls look elsewhere."
    .word TestReady
    .assert * = BankTable + (CALL_REQUEST_SENSE >> 4) * 2, "The calls look elsewhere."
    .word RequestSense
    .assert * = BankTable + (CALL_READ_CAPACITY >> 4) * 2, "The calls look elsewhere."
    .word ReadCapacity
    .assert * = BankTable + (CALL_FORMAT_DEVICE >> 4) * 2, "The calls look elsewhere."
    .word FormatDevice
    .assert * = BankTable + (CALL_RESET_BUS >> 4) * 2, "The calls look elsewhere."
    .word ResetBus
    .assert * = BankTable + (CALL_READ_SENSE >> 4) * 2, "The calls look elsewhere."
    .word ReadSense

; <CallBank> gives this bank's calls their routine's carry.
KEEPS_CARRY = 1

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte 0, $02, "140"
