; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 4: SMARTPORT'S STATUS CALLS
;;
;; Gives what a SmartPort status call asks for. Also sends a command and takes a byte by hand, and puts back the
;; caller's page zero bytes.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 4

.org $CC00

;; Takes a byte with REQ and ACK, in the phase that <TargetCommand> has.
;; Out: ReceivedByte = the byte; ErrorCode = <ERROR_IO> if none came, or if the disk kept its REQ after it
.proc ReceiveByte
    jsr WaitForRequest
    bcs IoError
    lda ChipStatus,y
    and #CHIP_PHASE_MATCH
    beq WrongPhase
    lda ScsiData,y
    sta ReceivedByte
    lda #ICR_ACKNOWLEDGE
    sta InitiatorCommand,y

    WaitForAcknowledge:
    lda InitiatorCommand,y
    and #ICR_ACKNOWLEDGE
    beq WaitForAcknowledge
    jsr WaitForNoRequest
    bcs IoError
    lda #0
    sta InitiatorCommand,y
    txa
    rts

    IoError:
    lda #ERROR_IO
    bne NoteError                   ; always

    WrongPhase:
    lda #ERROR_IO

    NoteError:
    sta ErrorCode
    ldy SlotOffset
    rts
.endproc

;; Gives the disk the command in <CommandBlock>.
;; Out: ErrorCode = <ERROR_IO> if the disk didn't take it
;; Keeps: Y
.proc SendCommand
    lda #PHASE_COMMAND >> 2
    sta TargetCommand,y
    jsr WaitForRequest
    bcs Failed
    lda ChipStatus,y
    and #CHIP_PHASE_MATCH
    beq Failed
    ldx #0
    stx Counter

    NextByte:
    jsr WaitForRequest
    bcs Failed
    ldx Counter
    lda CommandBlock,x
    sta ScsiData,y
    lda #ICR_DATA
    sta InitiatorCommand,y
    jsr WaitForRequest
    bcs Failed
    lda #ICR_ACKNOWLEDGE | ICR_DATA
    sta InitiatorCommand,y
    jsr WaitForNoRequest
    bcs Failed
    lda #0
    sta InitiatorCommand,y
    inc Counter
    ldx Counter
    cpx CommandLength
    bne NextByte
    rts

    Failed:
    lda #ERROR_IO
    sta ErrorCode
    rts
.endproc

;; A SmartPort status call: runs the status code's routine.
.proc Status
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointers
    lda IsGs
    bne LongPointers

    ShortPointers:
    ldy #4
    lda (ParameterPointer),y
    sta CommandBlock

    ; The status code follows the buffer's address, which an extended call gives in four bytes.
    lda CallKind
    beq HaveCode
    ldy #6
    lda (ParameterPointer),y
    sta CommandBlock

    HaveCode:
    jmp RunStatusCode

    LongPointers:
    ldy #6
    lda [ParameterPointer],y
    sta CommandBlock
    ; Falls into RunStatusCode.
.endproc

;; Runs the routine of the status code in <CommandBlock>.
.proc RunStatusCode
    jsr ReadCallParameters
    lda CommandBlock
    cmp #StatusHigh - StatusLow
    bcc FindRoutine
    lda #ERROR_BAD_CONTROL
    jmp FailWithPorts

    FindRoutine:
    tax
    lda a:StatusLow,x
    sta JumpVector
    lda a:StatusHigh,x
    sta JumpVector+1
    jmp (JumpVector)
.endproc

;; An entry that nothing calls.
.proc UnusedFinish
    jmp FinishStatus
.endproc

;; Status code 0: the volume's status, or for unit 0 the card's.
.proc GiveStatus
    lda CallUnit
    bne OneVolume

    ; The card's is eight bytes, how many volumes there are and then zeros.
    lda #0
    sta ErrorCode
    sta VolumeCount
    ldy SlotOffset
    lda BusStatus,y
    cmp #BUS_UNPOWERED
    beq GiveCard
    lda #<VolumeTable
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    ldy #0

    CountVolume:
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    bne GiveCard
    inc VolumeCount
    tya
    clc
    adc #VOLUME_ENTRY_SIZE
    tay
    bne CountVolume

    GiveCard:
    ldy #0
    lda CallKind
    beq ShortBuffer
    lda IsGs
    bne LongBuffer

    ShortBuffer:
    lda VolumeCount
    sta (BufferPointer),y
    lda #0

    ClearByte:
    iny
    sta (BufferPointer),y
    cpy #7
    bne ClearByte

    NoteCount:
    sta ResultY
    lda #8
    sta ResultX
    jmp FinishStatus

    LongBuffer:
    lda VolumeCount
    sta [BufferPointer],y
    lda #0

    ClearLongByte:
    iny
    sta [BufferPointer],y
    cpy #7
    bne ClearLongByte
    jmp NoteCount

    OneVolume:
    jsr ToGiveVolumeStatus

    ; The volume's is its status byte and its size, three bytes or four.
    lda #4
    sta ResultX
    lda #0
    sta ResultY
    lda CallKind
    beq Finish
    inc ResultX

    Finish:
    jmp FinishStatus
.endproc

;; Calls `GiveVolumeStatus`.
.proc ToGiveVolumeStatus
    lda #CALL_GIVE_VOLUME_STATUS
    ; Falls into CallFromBank4.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank4
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Status codes 3 and 4: the device information block.
;; Entry:
;;   BadUnit = where <GiveSense> and <GiveBlockSize> go
.proc GiveDeviceInformation
    lda CallUnit
    beq BadUnit
    lda #CALL_GIVE_INFORMATION_BLOCK
    jsr CallFromBank4
    jmp FinishStatus

    BadUnit:
    lda #ERROR_BAD_UNIT
    ; Falls into FailWithPorts.
.endproc

;; Ends the call with an error.
;; In: A = the error
.proc FailWithPorts
    ldy SlotOffset
    jmp Fail
.endproc

;; Status code 5: what went wrong with the last command, as REQUEST SENSE gives it.
.proc GiveSense
    lda CallUnit
    beq GiveDeviceInformation::BadUnit
    lda #4                          ; CONTROL's number: `ReceiveByHand` then notes the count of bytes
    sta SmartPortCommand
    ldy SlotOffset
    lda #CALL_READ_SENSE
    jmp CallAgain
.endproc

;; Status code 6: the disk's block size, in two bytes, high byte first.
.proc GiveBlockSize
    lda CallUnit
    beq GiveDeviceInformation::BadUnit
    lda #2
    sta ResultX
    lda #0
    sta ResultY
    ldy #0
    lda CallKind
    and #CALL_EXTENDED
    beq ShortBuffer
    lda IsGs
    bne LongBuffer

    ShortBuffer:
    lda VolumeBlockSize
    sta (BufferPointer),y
    iny
    lda VolumeBlockSize+1
    sta (BufferPointer),y
    jmp FinishStatus

    LongBuffer:
    lda VolumeBlockSize
    sta [BufferPointer],y
    iny
    lda VolumeBlockSize+1
    sta [BufferPointer],y
    jmp FinishStatus
.endproc

;; Status codes 1 and 2, which this card doesn't have.
.proc BadStatus
    lda #ERROR_BAD_CONTROL
    jmp Fail
.endproc

;; Ends a status call.
.proc FinishStatus
    lda #CALL_END_CALL
    jsr CallFromBank4
    lda ErrorCode
    bne Failed
    lda #0
    clc
    rts

    Failed:
    sta ResetChip,y
    lda #ERROR_IO
    jmp Fail
.endproc

;; Calls `ReadBlockParameters`, for the buffer's address.
.proc ReadCallParameters
    lda #CALL_READ_BLOCK_PARAMETERS
    ; Falls into CallAgain.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallAgain
    jmp CallFromBank4
.endproc

;; The IDs as bits, after a 0.
;;
;; Nothing uses it.
IdBits:
    .byte $00, $01, $02, $04, $08, $10, $20, $40

;; The status codes' routines, low bytes, by status code from 0.
StatusLow:
    .byte <GiveStatus, <BadStatus, <BadStatus, <GiveDeviceInformation, <GiveDeviceInformation, <GiveSense
    .byte <GiveBlockSize

;; The status codes' routines, high bytes.
StatusHigh:
    .byte >GiveStatus, >BadStatus, >BadStatus, >GiveDeviceInformation, >GiveDeviceInformation, >GiveSense
    .byte >GiveBlockSize

;; Waits for the disk to let REQ go.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForNoRequest
    ldx #$FF
    stx RequestTimer

    CountDown:
    dex
    bne Look
    dec RequestTimer
    beq TookTooLong

    Look:
    lda BusStatus,y
    and #BUS_REQUEST
    bne CountDown
    clc
    rts
.endproc

;; Waits for the disk's REQ.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForRequest
    ldx #$FF
    stx RequestTimer

    CountDown:
    dex
    bne Look
    dec RequestTimer
    beq TookTooLong

    Look:
    lda BusStatus,y
    and #BUS_REQUEST
    beq CountDown
    clc
    rts
.endproc

;; The waits' end when their time is up.
;; Out: carry = set
;; Keeps: X, Y
.proc TookTooLong
    sec
    rts
.endproc

;; Has the chip expect a block with DMA requests, but doesn't start it.
;;
;; Only bank 9's `UnusedPrepare` calls it, which nothing calls.
;; Keeps: Y
.proc PrepareDmaIn
    lda #MODE_DMA
    sta ChipMode,y
    lda #$FF
    sta Counter

    WaitForData:
    jsr WaitForRequest
    bcc DataReady
    dec Counter
    beq Failed
    bne WaitForData

    DataReady:
    lda #PHASE_DATA_IN >> 2
    sta TargetCommand,y
    clc
    rts

    Failed:
    lda #ERROR_NO_DEVICE
    sta ErrorCode
    sec
    rts
.endproc

;; Has the chip expect to give a block with DMA requests, but doesn't start it.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc PrepareDmaOut
    lda BusStatus,y
    and #BUS_REQUEST
    beq PrepareDmaOut
    lda #PHASE_DATA_OUT >> 2
    sta TargetCommand,y
    lda #ICR_DATA
    sta InitiatorCommand,y
    lda #MODE_DMA
    sta ChipMode,y
    clc
    rts
.endproc

;; An end that nothing goes to.
;; Keeps: X, Y
.proc UnusedFailure
    lda #ERROR_NO_DEVICE
    sta ErrorCode
    sec
    rts
.endproc

;; Asks the disk whether it is ready, and takes any answer.
.proc PollDisk
    lda #CALL_TEST_READY
    jsr CallFromBank4
    lda #0
    sta ErrorCode
    rts
.endproc

;; Reads a control call's byte count and block number.
;;
;; The count goes in <BlockNumber>, and as blocks of 512 bytes in the command, with the block's number on the disk.
;; Only bank 3's `ToReadControlBlock` calls it, which nothing calls.
;; Keeps: X
.proc ReadControlBlock
    lda CallKind
    and #CALL_EXTENDED
    bne ExtendedCall
    ldy #5
    lda (ParameterPointer),y
    sta BlockNumber
    sta ResultX
    iny
    lda (ParameterPointer),y
    sta BlockNumber+1
    sta ResultY
    clc
    ror
    sta CommandBlock+8
    iny
    lda (ParameterPointer),y
    clc
    adc VolumeStart+2
    sta CommandBlock+5
    iny
    lda (ParameterPointer),y
    adc VolumeStart+1
    sta CommandBlock+4
    iny
    lda (ParameterPointer),y
    adc VolumeStart
    sta CommandBlock+3
    ldy SlotOffset
    rts

    ExtendedCall:
    ldy #7
    lda [ParameterPointer],y
    sta BlockNumber
    sta ResultX
    iny
    lda [ParameterPointer],y
    sta BlockNumber+1
    sta ResultY
    iny
    lda [ParameterPointer],y
    clc
    adc VolumeStart+2
    sta CommandBlock+5
    iny
    lda [ParameterPointer],y
    adc VolumeStart+1
    sta CommandBlock+4
    iny
    lda [ParameterPointer],y
    adc VolumeStart
    sta CommandBlock+3
    iny
    lda [ParameterPointer],y
    adc #0
    sta CommandBlock+2
    lda BlockNumber+1
    clc
    ror
    sta CommandBlock+8
    ldy SlotOffset
    rts
.endproc

;; Points <BufferPointer> to ProDOS's buffer.
;; Keeps: X, Y
.proc UseProDosBuffer
    lda ProDosBuffer
    sta BufferPointer
    lda ProDosBuffer+1
    sta BufferPointer+1
    lda #0
    sta BufferPointer+2
    sta BufferPointer+3
    rts
.endproc

;; Puts back the caller's page zero bytes and the IIgs's speed.
;;
;; A disk that stayed busy is offline to the caller.
;; Keeps: Y
.proc RestoreCaller
    lda ErrorCode
    cmp #SCSI_BUSY
    bne RestoreSpeed
    lda #ERROR_OFFLINE
    sta ErrorCode

    RestoreSpeed:
    lda IsGs
    beq RestoreZeroPage
    lda SavedSpeed
    sta GsSpeedRegister

    RestoreZeroPage:
    ldx #7

    RestoreByte:
    lda SavedZeroPage,x
    sta ParameterPointer,x
    lda SavedZeroPage15,x
    sta KeptPointers,x
    lda SavedZeroPage42,x
    sta ProDosCommand,x
    dex
    bpl RestoreByte
    ldx #$0A

    RestoreMore:
    lda SavedZeroPage15,x
    sta KeptPointers,x
    dex
    cpx #7
    bne RestoreMore
    rts
.endproc

;; Points <EntryPointer> to the volume's entry in <VolumeTable>.
;; In: UnitNumber = the entry's place in the table, from 0
;; Keeps: Y
.proc FindEntry
    ldx UnitNumber
    lda #<VolumeTable

    NextEntry:
    dex
    bmi Found
    clc
    adc #VOLUME_ENTRY_SIZE
    bne NextEntry

    Found:
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    rts
.endproc

;; Takes whole pages to a four-byte pointer.
;; In: Y = <SlotOffset>; ByteCount = how many pages, in its high byte
;; Out: carry = set if it took too long
.proc ReceiveLongPages
    tya
    tax
    ldy #0

    NextByte:
    lda DmaRequest,x
    bpl NoByte
    lda DmaData,x
    sta [BufferPointer],y
    iny
    bne NextByte
    lda #0
    sta TimerHigh
    inc BufferPointer+1
    bne PageDone
    inc BufferPointer+2

    PageDone:
    inc MovedPages
    lda MovedPages
    cmp ByteCount+1
    bne NextByte
    beq Finished

    NoByte:
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finished
    dec Timer
    bne NextByte
    dec TimerHigh
    beq TimedOut
    bne NextByte

    Finished:
    clc
    bcc Leave                       ; always

    TimedOut:
    sec
    sty MovedBytes

    Leave:
    ldy SlotOffset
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

.assert * = $CF94, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_RECEIVE_BYTE >> 4) * 2, "The calls look elsewhere."
    .word ReceiveByte
    .assert * = BankTable + (CALL_SEND_COMMAND >> 4) * 2, "The calls look elsewhere."
    .word SendCommand
    .assert * = BankTable + (CALL_STATUS >> 4) * 2, "The calls look elsewhere."
    .word Status
    .word PrepareDmaIn
    .assert * = BankTable + (CALL_POLL_DISK >> 4) * 2, "The calls look elsewhere."
    .word PollDisk
    .assert * = BankTable + (CALL_PREPARE_DMA_IN >> 4) * 2, "The calls look elsewhere."
    .word PrepareDmaIn
    .assert * = BankTable + (CALL_PREPARE_DMA_OUT >> 4) * 2, "The calls look elsewhere."
    .word PrepareDmaOut
    .assert * = BankTable + (CALL_READ_CONTROL_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word ReadControlBlock
    .assert * = BankTable + (CALL_USE_PRO_DOS_BUFFER >> 4) * 2, "The calls look elsewhere."
    .word UseProDosBuffer
    .assert * = BankTable + (CALL_RESTORE_CALLER >> 4) * 2, "The calls look elsewhere."
    .word RestoreCaller
    .assert * = BankTable + (CALL_FIND_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word FindEntry
    .assert * = BankTable + (CALL_RECEIVE_LONG_PAGES >> 4) * 2, "The calls look elsewhere."
    .word ReceiveLongPages

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $02, "140"
