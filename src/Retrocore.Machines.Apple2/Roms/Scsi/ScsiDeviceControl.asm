; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 11: CONTROL CODES FOR SCSI COMMANDS
;;
;; Runs the control codes $16 to $1E, and reads the parameters of READ and WRITE. The hooks of this bank and bank 7
;; are in RAM bank 1, where a program may put its own code; `FindDisks` puts an RTS in each.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 11

.org $CC00

;; Reads the parameters of a READ or a WRITE: the buffer, how many bytes, and the first block, which it makes the
;; disk's own.
.proc ReadTransferParameters
    jsr ClearShortCommand
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointers
    lda IsGs
    bne ReadLongParameters

    ShortPointers:
    lda #6
    sta CommandLength
    ldy #2
    lda (ParameterPointer),y
    sta BufferPointer
    iny
    lda (ParameterPointer),y

    ; An ordinary call has the count next; an extended call's address has two more bytes.
    sta BufferPointer+1
    lda CallKind
    beq ReadCount
    iny
    iny

    ReadCount:
    iny
    lda (ParameterPointer),y
    sta ByteCount
    sta TransferBlocks
    iny
    lda (ParameterPointer),y
    sta ByteCount+1
    sta TransferBlocks+1
    ldx #2
    iny
    lda (ParameterPointer),y
    clc
    adc VolumeStart+2
    sta CommandBlock+3
    sta DiskBlock
    iny
    lda (ParameterPointer),y
    adc VolumeStart+1
    sta CommandBlock+2
    sta DiskBlock+1
    iny
    lda (ParameterPointer),y
    adc VolumeStart
    sta CommandBlock+1
    sta DiskBlock+2
    lda #0
    sta BufferPointer+2
    sta BufferPointer+3
    ; Falls into CountAndCheck.
.endproc

;; Works out how many blocks the bytes take, and looks whether the first is the volume's.
.proc CountAndCheck
    lda VolumeBlockSize+1
    sta Divisor
    lda VolumeBlockSize
    sta Divisor+1
    jsr DivideByBlockSize
    ldy SlotOffset
    lda #CALL_CHECK_BLOCK
    jmp CallFromBank11
.endproc

;; <ReadTransferParameters> for an extended call on a IIgs.
.proc ReadLongParameters
    lda #TRANSFER_FAST
    sta TransferMode
    jsr GoNative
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
    sta ByteCount
    sta TransferBlocks
    iny
    lda [ParameterPointer],y
    sta ByteCount+1
    sta TransferBlocks+1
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
    iny
    lda [ParameterPointer],y
    jsr GoEmulation
    jmp CountAndCheck
.endproc

;; Goes to the 65816's native mode.
;; Keeps: X, Y
.proc GoNative
    clc
    xce
    rts
.endproc

;; Goes to the 65816's emulation mode.
;; Keeps: X, Y
.proc GoEmulation
    sec
    xce
    rts
.endproc

;; Control code $14: sets how long the volume's commands may take.
;;
;; The time stands in the parameter list where other calls have the control list's address, low byte.
.proc SetTimeout
    lda #CALL_RELOAD_UNIT
    jsr CallFromBank11
    ldy #2
    lda (ParameterPointer),y
    sta CommandTimeout
    ldy #VolumeEntry::TIMEOUT
    sta (EntryPointer),y
    ldy SlotOffset
    rts
.endproc

;; Divides the bytes of a transfer by the block size.
;; In: TransferBlocks = the bytes; Divisor = the block size
;; Out: TransferBlocks = the whole blocks; DivisionRest = the bytes left over
.proc DivideByBlockSize
    ; The quotient grows on the stack and in X. First move the divisor up until its top bit is set, and count. The
    ; first test looks at the low byte, so a block size with $80 or more there comes out wrong.
    lda #0
    tax
    pha
    ldy #1
    lda Divisor
    bmi DivisionStep

    ShiftUp:
    iny
    asl Divisor
    rol Divisor+1
    bmi DivisionStep
    cpy #17
    bne ShiftUp
    ; Falls into DivisionStep.
.endproc

;; The rest of the division: takes the divisor off where it goes, once for each place.
.proc DivisionStep
    ; Its low byte waits on the stack in case the high byte doesn't go.
    sec
    lda TransferBlocks
    sbc Divisor
    pha
    lda TransferBlocks+1
    sbc Divisor+1
    bcc NextPlace
    sta TransferBlocks+1
    pla
    sta TransferBlocks
    pha

    NextPlace:
    ; The carry, set where the divisor went, is the quotient's next bit.
    pla
    pla
    rol
    pha
    txa
    rol
    tax
    lsr Divisor+1
    ror Divisor
    dey
    bne DivisionStep
    pla
    ldy TransferBlocks
    sty DivisionRest
    ldy TransferBlocks+1
    sty DivisionRest+1
    stx TransferBlocks+1
    sta TransferBlocks
    ldy SlotOffset
    rts
.endproc

;; Control codes $16 to $1E: a SCSI command each, but for $1E, which calls <ControlHook>.
.proc DeviceControl
    lda CallKind
    and #CALL_EXTENDED
    beq ShortParameters
    lda IsGs
    bne LongParameters
    ldy #6
    bne LoadCode                    ; always

    ShortParameters:
    ldy #4

    LoadCode:
    lda (ParameterPointer),y

    FindRoutine:
    sec
    sbc #$16
    tax
    lda a:ControlLow,x
    sta JumpVector
    lda a:ControlHigh,x
    sta JumpVector+1
    jmp (JumpVector)

    LongParameters:
    clc
    xce
    ldy #6
    lda [ParameterPointer],y
    sec
    xce
    jmp FindRoutine
.endproc

;; The control codes' routines, low bytes, from $16.
ControlLow:
    .byte <ControlSeek, <ControlReceiveDiagnostic, <ControlStartUnit, <ControlStop, <ControlLock
    .byte <ControlUnlock, <ControlVerify, <ControlRezero, <ControlHook

;; The control codes' routines, high bytes.
ControlHigh:
    .byte >ControlSeek, >ControlReceiveDiagnostic, >ControlStartUnit, >ControlStop, >ControlLock
    .byte >ControlUnlock, >ControlVerify, >ControlRezero, >ControlHook

;; Control code $16: moves the heads to a block.
.proc ControlSeek
    jsr CheckKind
    jsr MakeSeek
    ; Falls into RunWithoutData.
.endproc

;; Sends the command, and takes its status.
.proc RunWithoutData
    jsr ToStartCommand
    jsr WaitForStatus
    jsr ToWaitForStatus
    jmp CheckError
.endproc

;; Ends the call with an error unless the device is a CD-ROM drive.
;; Keeps: X
.proc CheckKind
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne NotCdRom
    rts

    NotCdRom:
    ldy SlotOffset
    lda #ERROR_BAD_CONTROL
    jmp Fail
.endproc

;; Control code $17: reads the results of a test.
;;
;; `ControlCall` doesn't let the code through.
.proc ControlReceiveDiagnostic
    jsr MakeReceiveDiagnostic
    jsr ToStartCommand
    jsr WaitForDataIn
    jsr ReceiveByHand
    rts
.endproc

;; Control code $18: starts the device.
.proc ControlStartUnit
    jsr MakeStart
    jmp RunAndCheck
.endproc

;; Control code $19: stops the device.
.proc ControlStop
    jsr MakeStop
    jmp RunAndCheck
.endproc

;; Control code $1A: locks the disk in the drive.
.proc ControlLock
    jsr CheckKind
    jsr MakeLock
    jmp RunAndCheck
.endproc

;; Control code $1B: lets the disk go.
.proc ControlUnlock
    jsr CheckKind
    jsr MakeUnlock
    jmp RunAndCheck
.endproc

;; Control code $1C: has the disk check a block.
.proc ControlVerify
    jsr CheckKind
    jsr MakeVerify
    ; Falls into RunAndCheck.
.endproc

;; Sends the command, takes its status and looks at it.
.proc RunAndCheck
    jsr RunWithoutData
    ; Falls into CheckError.
.endproc

;; Ends the call with <ERROR_IO> if the command failed.
;; Keeps: X, Y
.proc CheckError
    lda ErrorCode
    beq Done
    lda #ERROR_IO
    jmp Fail

    Done:
    rts
.endproc

;; Control code $1D: moves the heads to the start.
.proc ControlRezero
    jsr MakeRezero
    jmp RunAndCheck
.endproc

;; Control code $1E: calls the second of the three hooks in the card's RAM.
.proc ControlHook
    jsr ShowHooks
    jsr TimerHigh
    jsr ShowWorkspace
    rts
.endproc

;; Chooses the RAM bank that has the hooks.
;; Keeps: X, Y
.proc ShowHooks
    lda #$1B
    sta BankLatch,y
    rts
.endproc

;; Chooses the firmware's own RAM bank.
;; Keeps: X, Y
.proc ShowWorkspace
    lda #$0B
    sta BankLatch,y
    rts
.endproc

;; Calls the third of the three hooks in the card's RAM, for OPEN and CLOSE.
.proc CallOpenHook
    jsr ShowHooks
    jsr TargetId
    jsr ShowWorkspace
    rts
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallFromBank11.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank11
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
    jsr CallFromBank11
    lda Counter
    sta TransferMode
    rts
.endproc

;; Calls bank 0's `WaitForStatus`.
.proc ToWaitForStatus
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank11
.endproc

;; Waits for the device to have data.
;; Keeps: X, Y
.proc WaitForDataIn
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_IN
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Waits for the device to have its status.
;; Keeps: X, Y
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

;; Makes a six-byte command of zeros but for its code.
;; Keeps: Y
.proc ClearShortCommand
    lda #6
    sta CommandLength
    bne ClearCommand                ; always
.endproc

;; Makes a ten-byte command of zeros but for its code.
;; Keeps: Y
.proc ClearLongCommand
    lda #LONG_COMMAND
    sta CommandLength
    ; Falls into ClearCommand.
.endproc

;; Clears <CommandBlock> but for its first byte.
;; Keeps: Y
.proc ClearCommand
    ldx #LONG_COMMAND
    lda #0

    ClearByte:
    sta CommandBlock,x
    dex
    bne ClearByte
    rts
.endproc

;; Makes a SEEK to the block that the call's control list gives.
.proc MakeSeek
    jsr ClearLongCommand
    lda #SEEK_LONG
    sta CommandBlock
    jsr LoadListPointer
    jsr ReadBlockAddress
    rts
.endproc

;; Makes a RECEIVE DIAGNOSTIC RESULTS for up to 255 bytes.
.proc MakeReceiveDiagnostic
    jsr ClearShortCommand
    lda #RECEIVE_DIAGNOSTIC
    sta CommandBlock
    lda #$FF
    sta CommandBlock+4
    jsr LoadListPointer
    rts
.endproc

;; Makes a START STOP UNIT that starts.
;; Keeps: Y
.proc MakeStart
    jsr ClearShortCommand
    lda #START_STOP_UNIT
    ; Falls into StoreWithOne.
.endproc

;; Ends a command whose fifth byte is 1.
;; In: A = the command
;; Keeps: X, Y
.proc StoreWithOne
    sta CommandBlock
    lda #1
    sta CommandBlock+4
    rts
.endproc

;; Makes a START STOP UNIT that stops.
;; Keeps: Y
.proc MakeStop
    jsr ClearShortCommand
    lda #START_STOP_UNIT
    sta CommandBlock
    rts
.endproc

;; Makes a PREVENT ALLOW MEDIUM REMOVAL that prevents it.
;; Keeps: Y
.proc MakeLock
    jsr ClearShortCommand
    lda #PREVENT_REMOVAL
    jmp StoreWithOne
.endproc

;; A return that nothing reaches.
;; Keeps: X, Y
.proc UnusedReturn
    rts
.endproc

;; Makes a PREVENT ALLOW MEDIUM REMOVAL that allows it.
;; Keeps: Y
.proc MakeUnlock
    jsr ClearShortCommand
    lda #PREVENT_REMOVAL
    sta CommandBlock
    rts
.endproc

;; Makes a VERIFY of the block that the call's control list gives.
.proc MakeVerify
    jsr ClearLongCommand
    lda #VERIFY_BLOCKS
    sta CommandBlock
    jsr LoadListPointer
    jsr ReadBlockAddress
    lda #1
    sta CommandBlock+8
    rts
.endproc

;; Makes a REZERO UNIT.
;; Keeps: Y
.proc MakeRezero
    jsr ClearShortCommand
    lda #REZERO_UNIT
    sta CommandBlock
    rts
.endproc

;; Reads a block's number, four bytes with the low byte first, into a ten-byte command.
;; Keeps: X
.proc ReadBlockAddress
    lda CallKind
    and #CALL_EXTENDED
    beq ShortBuffer
    lda IsGs
    bne LongBuffer

    ShortBuffer:
    ldy #0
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

    LongBuffer:
    clc
    xce
    ldy #0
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

;; Waits for BSY, which tells that the selected disk is there.
;; Out: SelectionTries = 0 if it didn't come
;; Keeps: Y
.proc WaitForBusy
    lda #6
    tax
    sta SelectionTries

    Look:
    lda BusStatus,y
    and #BUS_BUSY
    bne Done
    dex
    bne Look
    dec SelectionTries
    bne Look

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

.assert * = $CFA8, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_READ_TRANSFER_PARAMETERS >> 4) * 2, "The calls look elsewhere."
    .word ReadTransferParameters
    .assert * = BankTable + (CALL_SET_TIMEOUT >> 4) * 2, "The calls look elsewhere."
    .word SetTimeout
    .word DivideByBlockSize
    .assert * = BankTable + (CALL_DIVIDE_BY_BLOCK_SIZE >> 4) * 2, "The calls look elsewhere."
    .word DivideByBlockSize
    .assert * = BankTable + (CALL_WAIT_FOR_BUSY >> 4) * 2, "The calls look elsewhere."
    .word WaitForBusy
    .assert * = BankTable + (CALL_DEVICE_CONTROL >> 4) * 2, "The calls look elsewhere."
    .word DeviceControl
    .assert * = BankTable + (CALL_CALL_OPEN_HOOK >> 4) * 2, "The calls look elsewhere."
    .word CallOpenHook
    .word CallOpenHook
    .assert * = BankTable + (CALL_LOAD_LIST_POINTER >> 4) * 2, "The calls look elsewhere."
    .word LoadListPointer

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte 0, 0, 0, 0
