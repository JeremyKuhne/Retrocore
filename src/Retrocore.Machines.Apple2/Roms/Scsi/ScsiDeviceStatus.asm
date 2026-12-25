; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 10: A DEVICE'S STATUS AND SETTINGS
;;
;; Gives the device information block and the status byte, and changes a disk's block size and settings.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 10

.org $CC00

;; Gives a call the volume's device information block, with its status as it is now.
.proc GiveInformationBlock
    jsr FindDeviceEntry
    bcc HaveEntry
    jsr ToMakeEntry
    jsr FindDeviceEntry

    HaveEntry:
    jsr CopyInformationBlock
    jsr UpdateStatus
    lda #CALL_GIVE_NEW_INFORMATION
    jsr CallFromBank10
    jmp ReloadPorts
.endproc

;; Copies the volume's device information block to the call's buffer: 25 bytes, or 26 in an extended call, whose size
;; has four bytes.
;; In: EntryPointer = the volume's entry in <DeviceTable>
;; Keeps: X
.proc CopyInformationBlock
    lda #DEVICE_ENTRY_SIZE - 1
    sta ResultX
    ldy #0
    sty ResultY
    lda CallKind
    and #CALL_EXTENDED
    beq CopyByte
    lda IsGs
    bne LongCopy

    CopyByte:
    iny
    lda (EntryPointer),y
    sta DeviceKind                  ; every byte passes here, so what stays isn't the kind
    dey
    sta (BufferPointer),y
    cpy #4
    bne CheckEnd
    lda CallKind
    beq SkipSizeByte

    CheckEnd:
    iny
    cpy #DEVICE_ENTRY_SIZE - 1
    beq Finish
    bne CopyByte

    SkipSizeByte:
    ; A call of the short kind leaves out the size's highest byte.
    iny
    dec ResultX
    iny

    CopyRest:
    lda (EntryPointer),y
    dey
    dey
    sta (BufferPointer),y
    iny
    iny
    iny
    cpy #DEVICE_ENTRY_SIZE
    bne CopyRest

    Finish:
    jmp ReloadPorts

    LongCopy:
    ldy #DeviceEntry::STATUS

    CopyLongByte:
    lda (EntryPointer),y
    dey
    sta [BufferPointer],y
    iny
    iny
    cpy #DEVICE_ENTRY_SIZE
    bne CopyLongByte
    beq Finish
.endproc

;; Calls `MakeEntry`.
.proc ToMakeEntry
    lda #CALL_MAKE_ENTRY
    jmp CallFromBank10
.endproc

;; Resets the chip and fails.
;;
;; Nothing calls it.
.proc UnusedStop
    sta ResetChip,y
    ; Falls into IoErrorFailure.
.endproc

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    ldy SlotOffset
    jmp Fail
.endproc

;; Points <EntryPointer> to the volume's entry in <DeviceTable>.
;; Out: carry = clear if the entry is filled
.proc FindDeviceEntry
    ldx UnitNumber
    lda #<DeviceTable

    NextEntry:
    dex
    bmi Found
    clc
    adc #DEVICE_ENTRY_SIZE
    jmp NextEntry

    Found:
    sta EntryPointer
    lda #>DeviceTable
    sta EntryPointer+1
    ldy #0
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    bne NotFilled
    clc
    rts

    NotFilled:
    sec
    rts
.endproc

;; Loads the index of the card's ports.
;; Out: Y = <SlotOffset>
;; Keeps: X
.proc ReloadPorts
    ldy SlotOffset
    rts
.endproc

;; Gives a call the volume's status byte, as it is now, and its size.
.proc GiveVolumeStatus
    jsr ReadDeviceStatus
    jsr UpdateStatus
    lda #CALL_GIVE_NEW_STATUS
    jsr CallFromBank10
    jmp ReloadPorts
.endproc

;; Puts the volume's status byte and size in the call's buffer, as the entry has them.
.proc ReadDeviceStatus
    jsr FindDeviceEntry
    bcc HaveEntry
    jsr ToMakeEntry

    HaveEntry:
    jsr CopyStatus
    jmp ReloadPorts
.endproc

;; Copies the status byte and the size from the entry to the buffer.
;; Out: DeviceKind = the status byte
;; Keeps: X
.proc CopyStatus
    lda CallKind
    and #CALL_EXTENDED
    beq ShortCount
    lda IsGs
    bne LongCopy
    ldy #DeviceEntry::SIZE + 3
    bne CopyByte                    ; always

    ShortCount:
    ldy #DeviceEntry::SIZE + 2

    CopyByte:
    lda (EntryPointer),y
    dey
    sta (BufferPointer),y
    tya
    bne CopyByte
    ldy #DeviceEntry::STATUS
    lda (EntryPointer),y
    sta DeviceKind

    Finish:
    jmp ReloadPorts

    LongCopy:
    ldy #DeviceEntry::SIZE + 3

    CopyLongByte:
    lda (EntryPointer),y
    dey
    sta [BufferPointer],y
    tya
    bne CopyLongByte
    ldy #DeviceEntry::STATUS
    lda (EntryPointer),y
    sta DeviceKind
    jmp Finish
.endproc

;; Goes on to `ClearBus`, for the banks 0 and 6.
.proc RelayClearBus
    lda #CALL_CLEAR_BUS
    jmp CallFromBank10
.endproc

;; Control code $13: changes the disk's block size, and finds the disks again.
;;
;; The size, low byte last, stands in the parameter list where other calls have the control list's address.
.proc SetBlockSize
    ldy #2
    lda CallKind
    and #CALL_EXTENDED
    beq ShortParameters
    lda IsGs
    bne ChangeBlockSize::LongParameters

    ShortParameters:
    lda (ParameterPointer),y
    sta NewBlockSize
    iny
    lda (ParameterPointer),y
    sta NewBlockSize+1
    ; Falls into ChangeBlockSize.
.endproc

;; Has the disk use blocks of <NewBlockSize> bytes: reads its settings with MODE SENSE, and gives them back with MODE
;; SELECT and the new size.
;; Entry:
;;   LongParameters = where <SetBlockSize> goes
.proc ChangeBlockSize
    ldy #7
    jsr StartTimer
    jsr ReadSettings
    jsr WriteSize
    lda SavedBufferBank
    sta BufferPointer+2
    lda InitState
    cmp #INITIALIZED
    bne Finish

    ; Once the disks have been found, find them again, but without asking this one about CD-ROM blocks.
    lda #CHANGING_SIZE
    sta ChangingFlag
    lda TargetId
    sta ScanHint
    lda #CALL_RESCAN
    jsr CallFromBank10
    sty ScanHint
    sty ChangingFlag

    Finish:
    jmp ReloadPorts

    LongParameters:
    lda [ParameterPointer],y
    sta NewBlockSize
    iny
    lda [ParameterPointer],y
    sta NewBlockSize+1
    jmp ChangeBlockSize
.endproc

;; Waits for the disk to have data.
;; Out: carry = set if it has its status instead, or the time is up
;; Keeps: X
.proc WaitForDataIn
    jsr StartTimer

    Look:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_DATA_IN
    beq CountTimer::TimeLeft
    cmp #BUS_REQUEST | PHASE_STATUS
    beq CountTimer::Done
    jsr CountTimer
    bcs CountTimer::Done
    bcc Look
.endproc

;; Counts the timer down.
;; Out: carry = set when the time is up
;; Entry:
;;   TimeLeft = where <WaitForDataIn> and <WaitForDataOut> go
;;   Done = where <WaitForDataIn> and <WaitForDataOut> go
;; Keeps: X, Y
.proc CountTimer
    dec Timer
    bne TimeLeft
    dec TimerMiddle
    bne TimeLeft
    dec TimerHigh
    bne TimeLeft
    sec
    rts

    TimeLeft:
    clc

    Done:
    rts
.endproc

;; Starts the timer for a short command.
;; Keeps: X
.proc StartTimer
    lda #0
    sta Timer
    sta TimerMiddle
    lda #$0C
    sta TimerHigh
    ldy SlotOffset
    rts
.endproc

;; Waits for the disk to want data.
;; Out: carry = set when the time is up
;; Keeps: X
.proc WaitForDataOut
    jsr StartTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_OUT
    beq CountTimer::TimeLeft
    jsr CountTimer
    bcs CountTimer::Done
    bcc Look
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallFromBank10.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank10
    ldy SlotOffset
    ldx #THIS_BANK
    jmp CallBank
.endproc

;; Calls `StartCommandNow`.
.proc ToStartCommandNow
    lda #CALL_START_COMMAND_NOW
    bne CallFromBank10              ; always
.endproc

;; Calls `WaitForStatus`.
.proc ToWaitForStatus
    lda #CALL_WAIT_FOR_STATUS
    bne CallFromBank10              ; always
.endproc

;; Takes a command's data by hand.
.proc ReceiveByHand
    jsr ToSetByHand
    lda #CALL_RECEIVE_DATA
    ; Falls into MoveByHand.
.endproc

;; Moves a command's data, and puts <TransferMode> back.
;; In: A = the call that moves it
.proc MoveByHand
    jsr CallFromBank10
    lda Counter
    sta TransferMode
    rts
.endproc

;; Gives a command its data by hand.
.proc SendByHand
    jsr ToSetByHand
    lda #CALL_SEND_DATA
    bne MoveByHand                  ; always
.endproc

;; Calls `SetByHand`.
.proc ToSetByHand
    lda #CALL_SET_BY_HAND
    jmp CallFromBank10
.endproc

;; Makes a MODE SELECT with the new block size, from what MODE SENSE gave.
;; Keeps: Y
.proc MakeSizeSelect
    ldx #6

    CopyByte:
    lda a:SelectCommand,x
    sta CommandLength,x
    dex
    bpl CopyByte

    ; The settings' block descriptor starts at the fifth byte, and its last two bytes are the block size.
    jsr UseBlockBuffer
    lda NewBlockSize
    sta BlockBuffer+10
    lda NewBlockSize+1
    sta BlockBuffer+11
    lda #0
    sta BlockBuffer
    lda #12
    sta CommandBlock+4

    ; With a CD-ROM drive, a size whose low byte is 8 or more and whose high byte is 4 or more also sets a bit in
    ; the page of settings behind the descriptor, and sends the page.
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne Done
    lda NewBlockSize+1
    cmp #8
    bcc Done
    lda NewBlockSize
    cmp #4
    bcc Done
    lda #1
    ora BlockBuffer+14
    sta BlockBuffer+14
    lda #20
    sta CommandBlock+4

    Done:
    rts
.endproc

;; Makes a MODE SENSE of the first page of settings, for 80 bytes.
;; Keeps: Y
.proc MakeSettingsSense
    ldx #6

    CopyByte:
    lda a:SenseCommand,x
    sta CommandLength,x
    dex
    bpl CopyByte
    ; Falls into UseBlockBuffer.
.endproc

;; Points <BufferPointer> to <BlockBuffer>.
;; Keeps: X, Y
.proc UseBlockBuffer
    lda #0
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    rts
.endproc

;; Reads the disk's settings to <BlockBuffer>.
.proc ReadSettings
    jsr MakeSettingsSense
    ; Falls into RunWithDataIn.
.endproc

;; Sends the command, takes its data and its status.
.proc RunWithDataIn
    jsr ToStartCommand
    jsr WaitForDataIn
    bcs ToIoError
    jsr ReceiveByHand
    jmp ToWaitForStatus
.endproc

;; Gives the disk its settings, with the new block size.
.proc WriteSize
    jsr MakeSizeSelect
    ; Falls into RunWithDataOut.
.endproc

;; Sends the command, gives its data and takes its status.
.proc RunWithDataOut
    jsr ToStartCommand
    jsr WaitForDataOut
    bcs ToIoError
    jsr SendByHand
    jsr ToWaitForStatus
    lda ErrorCode
    bne ToIoError
    rts
.endproc

;; Goes to <IoErrorFailure>.
.proc ToIoError
    jmp IoErrorFailure
.endproc

;; Control code $08: changes the device's settings.
;;
;; The count of bytes is the second byte behind the control list's address, after the control code.
.proc ModeSelect
    ldx #6

    CopyByte:
    lda a:SelectCommand,x
    sta CommandLength,x
    dex
    bpl CopyByte
    lda #CALL_LOAD_LIST_POINTER
    jsr CallFromBank10
    lda CallKind
    and #CALL_EXTENDED
    beq ShortCount
    lda IsGs
    bne LongCount
    ldy #7
    bne LoadCount                   ; always

    ShortCount:
    ldy #5

    LoadCount:
    lda (ParameterPointer),y

    KeepCount:
    sta CommandBlock+4
    jmp RunWithDataOut

    LongCount:
    ldy #7
    lda [ParameterPointer],y
    jmp KeepCount
.endproc

;; MODE SELECT's length and its six bytes, for 20 bytes.
SelectCommand:
    .byte 6
    .byte MODE_SELECT, 0, 0, 0, 20, 0

;; MODE SENSE's length and its six bytes, for 80 bytes of page 1.
SenseCommand:
    .byte 6
    .byte MODE_SENSE, 0, 1, 0, 80, 0

;; Works the volume's status byte out anew, from what the disk answers now: whether it is there, was changed or is
;; write-protected.
;; In: EntryPointer = the volume's entry in <DeviceTable>; <BufferPointer> = the status byte, as the entry has it
.proc UpdateStatus
    ldy #0
    jsr LoadFromBuffer
    sta StatusByte
    ldy #6
    sty CommandLength
    lda #0

    ClearByte:
    sta CommandBlock,y
    dey
    bpl ClearByte
    jsr RelayClearBus

    ; A TEST UNIT READY. A disk that doesn't take it isn't there.
    jsr ToStartCommandNow
    lda ErrorCode
    beq Answered
    lda StatusByte
    and #~STATUS_ONLINE & $FF
    sta StatusByte
    bne StoreAndLeave

    Answered:
    lda #CALL_WAIT_WHILE_BUSY
    jsr CallFromBank10
    lda ErrorCode
    bne AskReason
    ; Falls into CheckProtected.
.endproc

;; Asks a disk that can be changed whether it is write-protected.
.proc CheckProtected
    ldy #DeviceEntry::TYPE
    lda (EntryPointer),y
    cmp #DEVICE_TAPE
    bne StoreAndLeave

    ; MODE SENSE's third byte has it in bit 7.
    jsr KeepBufferPointer
    jsr ReadSettings
    lda ErrorCode
    bne StoreAndLeave
    ldy #2
    jsr LoadFromBuffer
    jsr RestoreBufferPointer
    and #$80
    bne IsProtected
    lda StatusByte
    and #~STATUS_PROTECTED & $FF
    bne KeepStatus

    IsProtected:
    lda StatusByte
    ora #STATUS_PROTECTED

    KeepStatus:
    sta StatusByte
    ; Falls into StoreAndLeave.
.endproc

;; Puts the status byte in the call's buffer.
;; Keeps: X
.proc StoreAndLeave
    jsr StoreStatus
    lda #0
    sta ErrorCode
    jmp ReloadPorts
.endproc

;; Has REQUEST SENSE tell why the disk isn't ready.
.proc AskReason
    jsr KeepBufferPointer
    jsr MakeSense
    jsr RunWithDataIn
    lda ErrorCode
    bne StoreAndLeave
    ldy #SENSE_CODE
    jsr LoadFromBuffer
    jsr RestoreBufferPointer

    ; $B0 is a drive with no disk, $28 a changed disk.
    cmp #SENSE_NO_DISK
    bne KeepReason::CheckChanged
    lda StatusByte
    and #~(STATUS_ONLINE | STATUS_CHANGED) & $FF
    ; Falls into KeepReason.
.endproc

;; Keeps the status byte, and goes on with <CheckProtected>.
;; Entry:
;;   CheckChanged = where <AskReason> goes
.proc KeepReason
    sta StatusByte
    bne CheckProtected

    CheckChanged:
    cmp #SENSE_CHANGED
    bne StoreAndLeave
    lda StatusByte
    ora #STATUS_ONLINE | STATUS_CHANGED
    bne KeepReason
    ; Falls into LoadFromBuffer.
.endproc

;; Loads a byte of the buffer.
;; In: Y = which
;; Out: A = the byte
;; Keeps: X
.proc LoadFromBuffer
    lda CallKind
    and #CALL_EXTENDED
    beq ShortLoad
    lda IsGs
    bne LongLoad

    ShortLoad:
    lda (BufferPointer),y

    Done:
    rts

    LongLoad:
    clc
    xce
    lda [BufferPointer],y
    sec
    xce
    bcc Done
    ; Falls into StoreStatus.
.endproc

;; Stores the status byte in the call's buffer.
;; Keeps: X
.proc StoreStatus
    ldy #0
    lda CallKind
    and #CALL_EXTENDED
    beq ShortStore
    lda IsGs
    bne LongStore

    ShortStore:
    lda StatusByte
    sta (BufferPointer),y
    rts

    LongStore:
    lda StatusByte
    clc
    xce
    sta [BufferPointer],y
    sec
    xce
    rts
.endproc

;; Keeps <BufferPointer>.
;; Keeps: X, Y
.proc KeepBufferPointer
    lda BufferPointer
    sta SavedCommandPointer
    lda BufferPointer+1
    sta SavedCommandPointer+1
    lda BufferPointer+2
    sta SavedBufferHigh
    lda BufferPointer+3
    sta SavedBufferHigh+1
    rts
.endproc

;; Puts back what <KeepBufferPointer> kept.
;; Keeps: X, Y
.proc RestoreBufferPointer
    pha
    lda SavedCommandPointer
    sta BufferPointer
    lda SavedCommandPointer+1
    sta BufferPointer+1
    lda SavedBufferHigh
    sta BufferPointer+2
    lda SavedBufferHigh+1
    sta BufferPointer+3
    pla
    rts
.endproc

;; Makes a REQUEST SENSE for 13 bytes, to <BlockBuffer>.
;; Keeps: X
.proc MakeSense
    ldy #6

    CopyByte:
    lda a:RequestSenseCommand,y
    sta CommandLength,y
    dey
    bpl CopyByte
    lda #0
    sta BufferPointer+2
    jmp UseBlockBuffer
.endproc

;; REQUEST SENSE's length and its six bytes, for 13 bytes.
RequestSenseCommand:
    .byte 6
    .byte REQUEST_SENSE, 0, 0, 0, 13, 0

;; Ends the call with an error, through `Abort`.
;; In: A = the error
.proc Fail
    sta ErrorCode
    lda #CALL_ABORT
    jmp CallFromBank10
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFAE, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_GIVE_INFORMATION_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word GiveInformationBlock
    .assert * = BankTable + (CALL_GIVE_VOLUME_STATUS >> 4) * 2, "The calls look elsewhere."
    .word GiveVolumeStatus
    .word UpdateStatus
    .assert * = BankTable + (CALL_RELAY_CLEAR_BUS >> 4) * 2, "The calls look elsewhere."
    .word RelayClearBus
    .assert * = BankTable + (CALL_SET_BLOCK_SIZE >> 4) * 2, "The calls look elsewhere."
    .word SetBlockSize
    .assert * = BankTable + (CALL_MODE_SELECT >> 4) * 2, "The calls look elsewhere."
    .word ModeSelect
    .assert * = BankTable + (CALL_READ_DEVICE_STATUS >> 4) * 2, "The calls look elsewhere."
    .word ReadDeviceStatus
    .assert * = BankTable + (CALL_COPY_INFORMATION_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word CopyInformationBlock
    .assert * = BankTable + (CALL_COPY_STATUS >> 4) * 2, "The calls look elsewhere."
    .word CopyStatus
    .assert * = BankTable + (CALL_UPDATE_STATUS >> 4) * 2, "The calls look elsewhere."
    .word UpdateStatus
    .assert * = BankTable + (CALL_CHANGE_BLOCK_SIZE >> 4) * 2, "The calls look elsewhere."
    .word ChangeBlockSize

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $D7, 0, 0, 0
