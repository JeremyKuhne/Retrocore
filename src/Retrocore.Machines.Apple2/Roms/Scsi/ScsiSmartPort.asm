; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 2: SMARTPORT'S CALLS
;;
;; Takes a SmartPort call apart and runs its command. Most control codes are one SCSI command, whose bank has the
;; work.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 2

.org $CC00

;; Serves a SmartPort call: reads the command and the parameters' address behind the caller's JSR, moves the return
;; address past them, and runs the command.
.proc RunSmartPort
    ; The caller's return address, under the two levels of calls that led here.
    tsx
    txa
    clc
    adc #6
    tax
    lda Stack,x
    sta CallPointer
    inx
    inc CallPointer
    lda Stack,x
    sta CallPointer+1
    lda CallPointer
    bne ReadCommand
    inc CallPointer+1

    ReadCommand:
    ldy #0
    sty ErrorCode
    lda (CallPointer),y
    sta SmartPortCommand
    iny
    lda (CallPointer),y
    sta ParameterPointer
    iny
    lda (CallPointer),y
    sta ParameterPointer+1
    ldx SavedStack                  ; not used: X is set again before its next use

    ; Bit 6 of the command is for an extended call, whose parameter list has a four-byte address.
    lda SmartPortCommand
    and #CALL_EXTENDED
    sta CallKind
    beq AdjustReturn
    iny
    lda (CallPointer),y
    sta ParameterPointer+2
    ldx IsGs

    ; Only a IIgs reaches memory in another bank.
    cpx #0
    bne LongAddress
    cmp #0
    bne BadCount

    LongAddress:
    iny
    lda (CallPointer),y
    sta ParameterPointer+3

    AdjustReturn:
    ; The caller goes on 3 bytes behind its JSR, or 5 in an extended call.
    lda SmartPortCommand
    and #$0F
    sta SmartPortCommand
    ldx SavedStack
    txa
    clc
    adc #2
    tax
    lda CallKind
    and #CALL_EXTENDED
    bne ExtendedReturn
    lda Stack,x
    clc
    adc #3
    sta Stack,x
    bcc CheckCommand

    CarryPage:
    inx
    lda Stack,x
    clc
    adc #1
    sta Stack,x
    bcc CheckCommand

    ExtendedReturn:
    lda Stack,x
    clc
    adc #5
    sta Stack,x
    bcs CarryPage

    CheckCommand:
    ldx SmartPortCommand
    cpx #$40
    bcs BadCount
    lda CallKind
    and #CALL_EXTENDED
    beq CheckCount
    lda IsGs
    beq CheckCount
    jmp ReadLongUnit

    CheckCount:
    ; The parameter count must be the command's own. A control call's isn't looked at.
    ldy #0
    cpx #4
    beq ReadUnit                    ; the control command
    lda (ParameterPointer),y
    cmp a:ParameterCounts,x
    beq ReadUnit

    BadCount:
    lda #ERROR_BAD_PARAMETER
    jmp NoteAndFail

    ReadUnit:
    iny
    lda (ParameterPointer),y
    ; Falls into TakeUnit.
.endproc

;; Goes on with the call's unit, up to 7.
;;
;; Only a status call and INIT have unit 0, the card itself.
;; In: A = the unit; X = the command
;; Entry:
;;   BadUnit = where <InitCall> goes
.proc TakeUnit
    sta UnitNumber
    sta CallUnit
    cmp #8
    bcs BadUnit
    cpx #0
    beq Dispatch
    cpx #5
    beq Dispatch
    cmp #0
    bne Dispatch

    BadUnit:
    lda #ERROR_BAD_UNIT
    jmp NoteAndFail

    Dispatch:
    ; With no disk that has power, the card's own status is all there is.
    sta ProDosUnit
    stx SavedCommand
    ldy SlotOffset
    lda BusStatus,y
    cmp #BUS_UNPOWERED
    bne FindFirst
    lda SmartPortCommand
    bne FindFirst
    lda UnitNumber
    bne FindFirst
    lda CallKind
    beq RunCommand
    cmp #CALL_EXTENDED
    beq RunCommand

    FindFirst:
    ; The first call finds the disks.
    lda InitState
    cmp #INITIALIZED
    beq SelectVolume
    lda ParameterPointer
    jsr KeepCall
    lda #CALL_FIND_DISKS
    jsr CallFromBank2
    jsr RestoreCall

    SelectVolume:
    lda UnitNumber
    bne OneUnit
    jsr PointToFirstEntry
    lda #CALL_LOAD_UNIT
    jsr CallFromBank2
    jmp PrepareUnit

    OneUnit:
    lda #CALL_SELECT_UNIT
    jsr CallFromBank2

    PrepareUnit:
    lda #CALL_PREPARE_UNIT
    jsr CallFromBank2

    RunCommand:
    ldx SavedCommand
    lda a:CommandHigh,x
    sta CallPointer+1
    lda a:CommandLow,x
    sta CallPointer
    jmp (CallPointer)
.endproc

;; Ends the call with an error.
;; In: A = the error
.proc NoteAndFail
    sta ErrorCode
    ; Falls into FailWithPorts.
.endproc

;; Ends the call with an error.
;; In: A = the error
.proc FailWithPorts
    ldy SlotOffset
    jmp Fail
.endproc

;; Reads the unit from an extended call's parameter list.
;; In: X = the command
.proc ReadLongUnit
    clc
    xce
    ldy #1
    lda [ParameterPointer],y
    sta UnitNumber
    sec
    xce
    lda UnitNumber
    jmp TakeUnit
.endproc

;; Points <EntryPointer> to the first volume's entry.
;; Keeps: X, Y
.proc PointToFirstEntry
    lda #<VolumeTable
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    rts
.endproc

;; Keeps the call's parameters while the disks are found.
;; Keeps: X, Y
.proc KeepCall
    lda ParameterPointer
    sta SavedParameters
    lda ParameterPointer+1
    sta SavedParameters+1
    lda UnitNumber
    sta SavedUnit
    rts
.endproc

;; Puts back what <KeepCall> kept.
;; Keeps: X, Y
.proc RestoreCall
    lda SavedParameters
    sta ParameterPointer
    lda SavedParameters+1
    sta ParameterPointer+1
    lda SavedUnit
    sta UnitNumber
    rts
.endproc

;; The control calls' routines, low bytes, by control code from 0.
ControlLow:
    .byte <ControlDeviceReset, <ControlUnknown, <ControlUnknown, <ControlUnknown, <ControlEject
    .byte <ControlTestReady, <ControlRequestSense, <ControlReassign, <ControlModeSelect, <ControlModeSense
    .byte <ControlReserve, <ControlRelease, <ControlReadDefects, <ControlReadCapacity, <ControlSendDiagnostic
    .byte <ControlInquiry, <BadControl, <BadControl, <ControlResetBus, <ControlSetBlockSize
    .byte <ControlSetTimeout, <ControlFormatUnit, <ControlDevice, <BadControl, <ControlDevice, <ControlDevice
    .byte <ControlDevice, <ControlDevice, <ControlDevice, <ControlDevice, <ControlDevice, <ControlFindDisks
    .byte <ControlCd, <ControlCd, <ControlCd, <ControlCd, <ControlCd, <ControlCd, <ControlCd, <ControlCd
    .byte <ControlCd, <ControlCd, <ControlCd

;; The control calls' routines, high bytes.
ControlHigh:
    .byte >ControlDeviceReset, >ControlUnknown, >ControlUnknown, >ControlUnknown, >ControlEject
    .byte >ControlTestReady, >ControlRequestSense, >ControlReassign, >ControlModeSelect, >ControlModeSense
    .byte >ControlReserve, >ControlRelease, >ControlReadDefects, >ControlReadCapacity, >ControlSendDiagnostic
    .byte >ControlInquiry, >BadControl, >BadControl, >ControlResetBus, >ControlSetBlockSize
    .byte >ControlSetTimeout, >ControlFormatUnit, >ControlDevice, >BadControl, >ControlDevice, >ControlDevice
    .byte >ControlDevice, >ControlDevice, >ControlDevice, >ControlDevice, >ControlDevice, >ControlFindDisks
    .byte >ControlCd, >ControlCd, >ControlCd, >ControlCd, >ControlCd, >ControlCd, >ControlCd, >ControlCd
    .byte >ControlCd, >ControlCd, >ControlCd

;; The commands' routines, low bytes: STATUS, READ BLOCK, WRITE BLOCK, FORMAT, CONTROL, INIT, OPEN, CLOSE, READ and
;; WRITE.
CommandLow:
    .byte <StatusCall, <ReadBlockCall, <WriteBlockCall, <FormatCall, <ControlCall, <InitCall, <OpenOrClose
    .byte <OpenOrClose, <ReadCall, <WriteCall

;; The commands' routines, high bytes.
CommandHigh:
    .byte >StatusCall, >ReadBlockCall, >WriteBlockCall, >FormatCall, >ControlCall, >InitCall, >OpenOrClose
    .byte >OpenOrClose, >ReadCall, >WriteCall

;; How many parameters each command has.
ParameterCounts:
    .byte $03, $03, $03, $01, $03, $01, $01, $01, $04, $04

;; Has the call return that it moved 512 bytes.
;; Keeps: X, Y
.proc NoteBlockMoved
    lda #2
    sta ResultY
    lda #0
    sta ResultX
    rts
.endproc

;; READ BLOCK.
;; Entry:
;;   Run = where <WriteBlockCall> and <FormatCall> go
.proc ReadBlockCall
    jsr NoteBlockMoved
    lda #READ_BLOCKS
    sta CommandBlock
    jsr ReadBlockParameters
    lda #CALL_RUN_READ

    Run:
    jsr CallFromBank2
    jmp FinishCall
.endproc

;; WRITE BLOCK.
.proc WriteBlockCall
    jsr NoteBlockMoved
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne CanWrite
    lda #ERROR_PROTECTED
    jmp FailWithPorts

    CanWrite:
    lda #WRITE_BLOCKS
    sta CommandBlock
    jsr ReadBlockParameters
    lda #CALL_RUN_WRITE
    bne ReadBlockCall::Run          ; always
.endproc

;; FORMAT.
;;
;; The disk gets a partition map, with the whole of it a ProDOS volume. One that has a map stays as it is, and a
;; CD-ROM is an error.
.proc FormatCall
    lda #>BlockBuffer
    sta BufferPointer+1
    lda #0
    sta BufferPointer
    lda #CALL_FORMAT_DISK
    bne ReadBlockCall::Run          ; always
.endproc

;; INIT, for the card itself: finds the disks again.
;; Entry:
;;   NotTheCard = where <ControlDeviceReset> goes
.proc InitCall
    lda CallUnit
    bne NotTheCard
    lda #CALL_FIND_DISKS
    sta InitState
    jsr CallFromBank2
    jmp FinishCall

    NotTheCard:
    jmp TakeUnit::BadUnit
.endproc

;; Reads a block call's buffer and block number, and fills in the command after its first byte: one block, at its
;; number on the disk.
;; Out: BufferPointer = the buffer; CommandBlock = the command; DiskBlock = the number
.proc ReadBlockParameters
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointers
    lda IsGs
    bne LongPointers

    ShortPointers:
    lda #6
    sta CommandLength
    ldy #2
    lda (ParameterPointer),y
    sta BufferPointer
    iny
    lda (ParameterPointer),y
    sta BufferPointer+1
    ldx #2
    lda IsGs
    beq TakeBlock

    TakeBlock:
    lda DiskBlock
    sta CommandBlock+3
    lda DiskBlock+1
    sta CommandBlock+2
    lda DiskBlock+2
    sta CommandBlock+1

    OneBlock:
    lda #1
    sta CommandBlock+4
    lda #0
    sta CommandBlock+5
    lda #CALL_CHECK_BLOCK
    jmp CallFromBank2

    LongPointers:
    lda #6
    sta CommandLength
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
    iny
    lda [ParameterPointer],y
    clc
    adc VolumeStart+2
    sta DiskBlock
    sta CommandBlock+3
    iny
    lda [ParameterPointer],y
    adc VolumeStart+1
    sta DiskBlock+1
    sta CommandBlock+2
    iny
    lda [ParameterPointer],y
    adc VolumeStart
    sta CommandBlock+1
    sta DiskBlock+2
    jmp OneBlock
.endproc

;; CONTROL: runs the control code's routine.
.proc ControlCall
    lda CallKind
    and #CALL_EXTENDED
    beq ShortCall
    lda IsGs
    beq ExtendedShort
    clc
    xce
    ldy #6
    lda [ParameterPointer],y
    tax
    sec
    xce
    txa
    jmp CheckCode

    ExtendedShort:
    ldy #6
    jmp LoadCode

    ShortCall:
    ldy #4

    LoadCode:
    lda (ParameterPointer),y

    CheckCode:
    cmp #ControlHigh - ControlLow   ; the first code past AppleCD's last, $2A
    bcc BadControl::FindRoutine
    ; Falls into BadControl.
.endproc

;; Ends the call with <ERROR_BAD_CONTROL>.
;; Entry:
;;   FindRoutine = where <ControlCall> goes
.proc BadControl
    lda #ERROR_BAD_CONTROL
    jmp FailWithPorts

    FindRoutine:
    tax
    lda a:ControlLow,x
    beq BadControl
    sta JumpVector
    lda a:ControlHigh,x
    sta JumpVector+1
    ldx #2
    jmp (JumpVector)
.endproc

;; Control code $0F: what the device is.
.proc ControlInquiry
    lda #CALL_INQUIRE
    bne CallFromBank2               ; always
.endproc

;; Control code $05: is the disk ready.
.proc ControlTestReady
    lda #CALL_TEST_READY
    bne CallFromBank2               ; always
.endproc

;; Control code $06: what went wrong with the last command.
.proc ControlRequestSense
    lda #CALL_REQUEST_SENSE
    bne CallFromBank2               ; always
.endproc

;; Control code $0D: how many blocks the disk has, and their size.
.proc ControlReadCapacity
    lda #CALL_READ_CAPACITY
    bne CallFromBank2               ; always
.endproc

;; Control code $12: resets the bus.
.proc ControlResetBus
    lda #CALL_RESET_BUS
    bne CallFromBank2               ; always
.endproc

;; Control code $15: formats the disk, and nothing else.
.proc ControlFormatUnit
    lda #CALL_FORMAT_DEVICE
    bne CallFromBank2               ; always
.endproc

;; Control code $07: puts other blocks in the place of bad ones.
.proc ControlReassign
    lda #CALL_REASSIGN_BLOCKS
    bne CallFromBank2               ; always
.endproc

;; Control code $08: changes the device's settings.
.proc ControlModeSelect
    lda #CALL_MODE_SELECT
    bne CallFromBank2               ; always
.endproc

;; Control code $09: reads the device's settings.
.proc ControlModeSense
    lda #CALL_MODE_SENSE
    bne CallFromBank2               ; always
.endproc

;; Control code $0A: keeps the device for this computer.
.proc ControlReserve
    lda #CALL_RESERVE
    bne CallFromBank2               ; always
.endproc

;; Control code $0B: gives a kept device up.
.proc ControlRelease
    lda #CALL_RELEASE
    bne CallFromBank2               ; always
.endproc

;; Control code $0C: reads the list of bad blocks.
.proc ControlReadDefects
    lda #CALL_READ_DEFECTS
    bne CallFromBank2               ; always
.endproc

;; Control code $0E: has the device test itself.
.proc ControlSendDiagnostic
    lda #CALL_SEND_DIAGNOSTIC
    bne CallFromBank2               ; always
.endproc

;; Control code $13: changes the disk's block size.
.proc ControlSetBlockSize
    lda #CALL_SET_BLOCK_SIZE
    bne CallFromBank2               ; always
.endproc

;; Control code $14: sets how long the volume's commands may take.
.proc ControlSetTimeout
    lda #CALL_SET_TIMEOUT
    bne CallFromBank2               ; always
.endproc

;; Control code $1F: finds the disks again.
.proc ControlFindDisks
    lda #CALL_RESCAN
    bne CallFromBank2               ; always
.endproc

;; Control codes $16 and $18 to $1E: `DeviceControl`'s.
.proc ControlDevice
    lda #CALL_DEVICE_CONTROL
    bne CallFromBank2               ; always
.endproc

;; Control codes $20 to $2A: `CdControl`'s.
.proc ControlCd
    lda #CALL_CD_CONTROL            ; always the last of this row, so it falls into the call
    ; Falls into CallFromBank2.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank2
    ldx #THIS_BANK
    ldy SlotOffset
    jmp CallBank
.endproc

;; Control code $04: ejects the disc.
.proc ControlEject
    lda #CALL_EJECT_DISC
    bne CallFromBank2               ; always
.endproc

;; READ: as many bytes as the call asks for.
.proc ReadCall
    lda #CALL_READ_BYTES
    bne CallFromBank2               ; always
.endproc

;; WRITE: as many bytes as the call gives.
.proc WriteCall
    lda #CALL_WRITE_BYTES
    bne CallFromBank2               ; always
.endproc

;; STATUS.
.proc StatusCall
    lda #CALL_STATUS
    jsr CallFromBank2
    ; Falls into FinishCall.
.endproc

;; Ends the call after its command: with no error, or with <ERROR_IO>.
;; Out: carry = clear; A = 0
.proc FinishCall
    jsr EndCall
    ldy SlotOffset
    lda ErrorCode
    cmp #SCSI_BUSY
    beq Busy
    lda ErrorCode
    bne Failed
    lda #0
    clc
    rts

    Busy:
    lda #ERROR_IO
    sta ErrorCode

    Failed:
    sta ResetChip,y
    lda #ERROR_IO
    bne Fail                        ; always
.endproc

;; Puts back the bytes the firmware used.
.proc EndCall
    lda #CALL_RESTORE_CALLER
    jmp CallFromBank2
.endproc

;; Control codes $01 to $03, which this card doesn't have.
.proc ControlUnknown
    jmp BadControl
.endproc

;; OPEN and CLOSE: asks a hook in the card's RAM, `CallOpenHook`.
.proc OpenOrClose
    lda #CALL_CALL_OPEN_HOOK
    jsr CallFromBank2
    bne FinishCall                  ; always
.endproc

;; Control code $00: resets the device.
;;
;; Here it only ends whatever command is left on the bus.
.proc ControlDeviceReset
    lda CallUnit
    beq TheCard
    lda #CALL_CLEAR_BUS
    jmp CallFromBank2

    TheCard:
    jmp InitCall::NotTheCard
.endproc

;; Goes on to `ShowBootError`, for bank 5.
.proc RelayBootError
    lda #CALL_SHOW_BOOT_ERROR
    jmp CallFromBank2
.endproc

;; Counts the timer down.
;; Out: TimerMiddle = 0 when the time is up
;; Keeps: X, Y
.proc CountDown
    dec Timer
    bne Done
    dec TimerHigh
    bne Done
    dec TimerMiddle

    Done:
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

.assert * = $CFBC, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_RUN_SMART_PORT >> 4) * 2, "The calls look elsewhere."
    .word RunSmartPort
    .assert * = BankTable + (CALL_END_CALL >> 4) * 2, "The calls look elsewhere."
    .word EndCall
    .assert * = BankTable + (CALL_RELAY_BOOT_ERROR >> 4) * 2, "The calls look elsewhere."
    .word RelayBootError
    .word CountDown
    .assert * = BankTable + (CALL_COUNT_DOWN >> 4) * 2, "The calls look elsewhere."
    .word CountDown
    .word ReadBlockParameters
    .assert * = BankTable + (CALL_READ_BLOCK_PARAMETERS >> 4) * 2, "The calls look elsewhere."
    .word ReadBlockParameters

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $02, "140"
