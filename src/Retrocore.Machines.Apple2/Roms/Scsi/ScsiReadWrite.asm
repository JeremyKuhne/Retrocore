; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 9: SMARTPORT'S READ AND WRITE
;;
;; Reads and writes as many bytes as a call asks for, in one SCSI command.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 9

.org $CC00

;; Moves a READ's whole pages, or all of a WRITE's bytes.
;;
;; <ReceiveRest> takes what a READ has left over.
.proc MoveBytes
    lda CommandBlock
    cmp #READ_BLOCKS
    bne Send
    jsr ToStartDmaIn
    lda #0
    tay
    sta MovedBytes
    sta MovedPages
    lda ByteCount+1
    beq Done
    tsx

    ; The fast loop runs on the stack, and takes 96 bytes of it as free.
    cpx #$60
    bcc Receive
    lda IsGs
    bne FastReceive

    Receive:
    ldx SlotOffset
    lda IsGs
    beq ShortReceive
    lda CallKind
    and #CALL_EXTENDED
    beq ShortReceive
    lda #CALL_RECEIVE_LONG_PAGES
    jmp CallFromBank9

    ShortReceive:
    jsr ReceivePages
    rts

    FastReceive:
    lda GsSpeedRegister
    sta SavedSpeed
    lda #CALL_FAST_RECEIVE_PAGES
    jsr CallFromBank9

    Done:
    rts

    Send:
    jsr ToStartDmaOut
    lda #0
    tay
    sta MovedBytes
    sta MovedPages
    lda CallKind
    and #CALL_EXTENDED
    beq ShortSend
    lda IsGs
    bne LongSend

    ShortSend:
    lda #CALL_SEND_PAGES
    jmp CallFromBank9

    LongSend:
    lda #CALL_SEND_LONG_PAGES
    jmp CallFromBank9
.endproc

;; Takes whole pages to a two-byte pointer.
;; In: X = <SlotOffset>; ByteCount = how many pages, in its high byte; Y = 0
;; Out: carry = set if it took too long
;; Keeps: X
.proc ReceivePages
    lda DmaRequest,x
    bpl NoByte
    lda DmaData,x
    sta (BufferPointer),y
    iny
    bne ReceivePages
    lda #0
    sta TimerHigh
    inc BufferPointer+1
    bne PageDone
    inc BufferPointer+2

    PageDone:
    inc MovedPages
    lda MovedPages
    cmp ByteCount+1
    bne ReceivePages
    beq Finished

    NoByte:
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finished
    dec Timer
    bne ReceivePages
    dec TimerHigh
    beq TimedOut
    bne ReceivePages

    Finished:
    clc
    rts

    TimedOut:
    sec
    sty MovedBytes
    rts
.endproc

;; Waits for the disk's REQ.
;;
;; Nothing calls it.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForRequest
    ldx #$FF

    CountDown:
    dex
    beq TimedOut
    lda BusStatus,y
    and #BUS_REQUEST
    beq CountDown
    clc
    rts

    TimedOut:
    sec
    rts
.endproc

;; Tests bit 2 of a status byte in <BlockBuffer>.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc IsWriteProtected
    lda BlockBuffer
    and #$04
    rts
.endproc

;; Calls `DivideByBlockSize`.
;;
;; Nothing calls it.
.proc ToDivideAgain
    lda #CALL_DIVIDE_BY_BLOCK_SIZE
    jmp CallFromBank9
.endproc

;; READ: as many bytes as the call asks for, from the block it gives.
;;
;; It may be fewer than the blocks have.
;; Entry:
;;   Failed = where <UnusedFailure> goes
.proc ReadBytes
    jsr HasNoBlocks
    bcc HasBlocks
    lda #CALL_TRANSFER_BYTES
    jmp CallFromBank9

    HasBlocks:
    jsr ReadParameters
    lda ByteCount+1
    bne Start
    lda ByteCount
    bne Start
    lda #ERROR_BAD_PARAMETER
    jmp Fail

    Start:
    jsr MakeRead
    jsr CheckLastBlock
    jsr ToStartCommand
    jsr WaitForDataIn
    bcs Finish
    jsr MoveAll

    Finish:
    jsr WaitForStatus
    jsr ToWaitForStatus
    lda ScsiStatus
    bne CheckError
    rts

    CheckError:
    ; With an error, the sense key tells whether the data came all the same.
    jsr CheckSense
    bcs Failed
    rts

    Failed:
    lda #ERROR_IO
    jmp Fail
.endproc

;; WRITE: as many bytes as the call gives, from the block it gives, in whole blocks.
.proc WriteBytes
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne CanWrite
    lda #ERROR_PROTECTED
    ldy SlotOffset
    jmp Fail

    CanWrite:
    jsr HasNoBlocks
    bcc HasBlocks
    lda #CALL_TRANSFER_BYTES
    jmp CallFromBank9

    HasBlocks:
    jsr ReadParameters
    lda TransferBlocks+1
    bne Start
    lda TransferBlocks
    bne Start
    lda #ERROR_IO
    jmp Fail

    Start:
    jsr MakeWrite
    jsr CheckLastBlock
    jsr ToStartCommand
    jsr WaitForDataOut
    jsr ToStartDmaOut
    jsr MoveAll
    jsr WaitForStatus
    jsr ToWaitForStatus
    rts
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallFromBank9.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank9
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Gets whether the device is one without blocks.
;; Out: carry = set if it is
;; Keeps: X, Y
.proc HasNoBlocks
    lda DeviceKind
    and #KIND_HAS_BLOCKS
    bne HasThem
    sec
    rts

    HasThem:
    clc
    rts
.endproc

;; Calls `StartDmaIn`.
.proc ToStartDmaIn
    lda #CALL_START_DMA_IN
    jmp CallFromBank9
.endproc

;; Calls `StartDmaOut`.
.proc ToStartDmaOut
    lda #CALL_START_DMA_OUT
    jmp CallFromBank9
.endproc

;; Calls `PrepareDmaIn`.
;;
;; Nothing calls it.
.proc UnusedPrepare
    lda #CALL_PREPARE_DMA_IN
    jmp CallFromBank9
.endproc

;; Moves a transfer's bytes, and resets the chip.
.proc MoveAll
    jsr MoveBytes
    jsr StartLongTimer
    jsr ReceiveRest
    ldy SlotOffset
    lda #0
    sta ResetChip,y
    sta ChipMode,y
    rts
.endproc

;; Makes a WRITE of as many blocks as the bytes take.
;; Keeps: Y
.proc MakeWrite
    lda #WRITE_BLOCKS
    sta CommandBlock
    ldx #6
    stx CommandLength
    jsr CountBlocks
    rts
.endproc

;; Makes a READ of as many blocks as the bytes take.
;; Keeps: Y
.proc MakeRead
    lda #READ_BLOCKS
    sta CommandBlock
    ldx #6
    stx CommandLength
    jsr CountBlocks
    rts
.endproc

;; Clears a six-byte command but for its code.
;;
;; Nothing calls it.
;; Keeps: Y
.proc ClearCommand
    lda #0
    ldx #6

    ClearByte:
    sta CommandBlock,x
    dex
    bne ClearByte
    rts
.endproc

;; Puts the number of blocks in the command: one more if bytes are left over.
;; Keeps: Y
.proc CountBlocks
    lda TransferBlocks
    ldx DivisionRest
    bne OneMore
    ldx DivisionRest+1
    bne OneMore
    beq Store

    OneMore:
    clc
    adc #1

    Store:
    sta CommandBlock+4
    rts
.endproc

;; Calls bank 0's `WaitForStatus`.
.proc ToWaitForStatus
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank9
.endproc

;; Takes the bytes of a READ that are less than a page, and throws away the rest of the last block.
;; Out: ResultX, ResultY = how many bytes were moved
.proc ReceiveRest
    ldy #0
    ldx SlotOffset

    NextByte:
    lda DmaRequest,x
    bpl NoByte
    lda MovedBytes
    cmp ByteCount
    bne Take
    beq ThrowAway

    Take:
    lda CallKind
    and #CALL_EXTENDED
    beq ShortStore
    lda IsGs
    cmp #1
    beq LongStore

    ShortStore:
    lda DmaData,x
    sta (BufferPointer),y
    jmp Advance

    LongStore:
    lda DmaData,x
    sta [BufferPointer],y

    Advance:
    iny
    bne CountByte
    inc BufferPointer+1
    bne CountByte
    inc BufferPointer+2

    CountByte:
    inc MovedBytes
    clc
    bcc NextByte                    ; always

    NoByte:
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finished
    dec Timer
    bne NextByte
    dec TimerHigh
    beq TimedOut
    bne NextByte

    ThrowAway:
    lda DmaRequest,x
    bpl NoByteToThrow
    lda DmaData,x
    clc
    bcc ThrowAway                   ; always

    NoByteToThrow:
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finished
    dec Timer
    bne ThrowAway
    dec TimerHigh
    beq TimedOut
    bne ThrowAway

    Finished:
    clc
    bcc NoteCount                   ; always

    TimedOut:
    sec

    NoteCount:
    lda MovedBytes
    sta ResultX
    lda MovedPages
    sta ResultY
    rts
.endproc

;; Asks what went wrong.
;;
;; An error of the disk's own, a changed disk or none, ends the call in `CheckDisk`.
;; Out: carry = clear if the disk did the command all the same
.proc CheckSense
    lda IsGs
    sta SavedBuffer+2
    lda #0
    sta IsGs
    jsr AskSense
    lda SavedBuffer+2
    sta IsGs
    ldx #2

    ; UNIT ATTENTION, 6, and NOT READY, 2, are about the disk; RECOVERED ERROR is 1.
    lda SenseData,x
    cmp #6
    beq ToCheckDisk
    cmp #2
    beq ToCheckDisk
    and #$07
    cmp #1
    beq Recovered
    sec
    bcs Done                        ; always

    Recovered:
    clc

    Done:
    ldy SlotOffset
    rts
.endproc

;; Asks the disk what went wrong with the last command.
;; Out: SenseData = its answer
.proc AskSense
    ; <SenseData> is the call's parameter list for `RequestSense`, and holds its own address as the buffer.
    lda #<SenseData
    sta ParameterPointer
    lda #>SenseData
    sta ParameterPointer+1
    lda #0
    sta ParameterPointer+2
    lda #CALL_KEEP_PARAMETER_POINTER
    jsr CallFromBank9
    ldy #2
    lda ParameterPointer
    sta (ParameterPointer),y
    iny
    lda ParameterPointer+1
    sta (ParameterPointer),y
    iny
    lda #0
    sta (ParameterPointer),y
    lda #CALL_REQUEST_SENSE
    jsr CallFromBank9
    lda #CALL_RESTORE_PARAMETER_POINTER
    jsr CallFromBank9
    rts
.endproc

;; Has `CheckDisk` end the call.
.proc ToCheckDisk
    lda #0
    sta ParameterPointer+2
    sta ParameterPointer+3
    sta CallKind
    lda #CALL_CHECK_DISK
    jmp CallFromBank9
.endproc

;; An end that nothing goes to.
.proc UnusedFailure
    jmp ReadBytes::Failed
.endproc

;; Sets the disk to blocks of 2,048 bytes.
.proc UseLargeBlocks
    lda #8
    bne UseBlockSize                ; always
.endproc

;; Sets the disk to blocks of 512 bytes.
.proc UseSmallBlocks
    lda #2
    ; Falls into UseBlockSize.
.endproc

;; Sets the disk's block size.
;; In: A = its high byte
.proc UseBlockSize
    sta NewBlockSize
    lda #0
    sta NewBlockSize+1
    lda #CALL_CHANGE_BLOCK_SIZE
    jmp CallFromBank9
.endproc

;; Reads the parameters of a READ or a WRITE, and looks whether the first block is the volume's.
.proc ReadParameters
    lda #CALL_READ_TRANSFER_PARAMETERS
    jsr CallFromBank9
    lda #CALL_CHECK_BLOCK
    jmp CallFromBank9
.endproc

;; Waits for the disk to have data.
;; Out: carry = set if it has its status instead
;; Keeps: X, Y
.proc WaitForDataIn
    jsr StartLongTimer
    lda CommandTimeout
    sta TimerHigh

    Look:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_DATA_IN
    beq HasData
    jsr CountLongTimer
    lda TimerHigh
    beq OutOfTime
    lda Timer
    bne Look
    lda BusStatus,y
    cmp #BUS_BUSY | BUS_REQUEST | PHASE_STATUS
    beq HasStatus
    bne Look

    HasData:
    clc
    rts

    HasStatus:
    sec
    rts

    OutOfTime:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_STATUS
    beq HasStatus
    bne IoErrorFailure
.endproc

;; Waits for the disk to want data.
;; Keeps: X, Y
.proc WaitForDataOut
    jsr StartLongTimer
    lda CommandTimeout
    sta TimerHigh

    Look:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_DATA_OUT
    beq Done
    jsr CountLongTimer
    lda TimerHigh
    beq IoErrorFailure
    bne Look

    Done:
    rts
.endproc

;; Waits for the disk to have its status.
;; Keeps: X, Y
.proc WaitForStatus
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #BUS_REQUEST | PHASE_MASK
    cmp #BUS_REQUEST | PHASE_STATUS
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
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

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    jmp Fail
.endproc

;; Ends the call with an error if the transfer goes past the end that <VolumeSize> has.
;;
;; That is too far: `CheckRange` has run twice before this, and each time it added the volume's first block, and 5 on
;; a hard disk. So a transfer in a partition can go past its end.
;; Keeps: X, Y
.proc CheckLastBlock
    ; The block after the last whole one, on the disk. Only the low byte of the count is added.
    clc
    lda DiskBlock
    adc TransferBlocks
    sta LastBlock
    lda DiskBlock+1
    adc #0
    sta LastBlock+1
    lda DiskBlock+2
    adc #0
    sta LastBlock+2
    bcs BadBlock
    lda LastBlock+2
    sec
    sbc VolumeSize
    bcc InRange
    bne BadBlock
    lda LastBlock+1
    sec
    sbc VolumeSize+1
    bcc InRange
    bne BadBlock
    lda LastBlock
    sec
    sbc VolumeSize+2
    bcc InRange
    bne BadBlock

    InRange:
    rts
.endproc

;; Ends the call with <ERROR_BAD_BLOCK>.
.proc BadBlock
    lda #ERROR_BAD_BLOCK
    jmp Fail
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

.assert * = $CFAA, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_READ_BYTES >> 4) * 2, "The calls look elsewhere."
    .word ReadBytes
    .assert * = BankTable + (CALL_WRITE_BYTES >> 4) * 2, "The calls look elsewhere."
    .word WriteBytes
    .assert * = BankTable + (CALL_MOVE_ALL >> 4) * 2, "The calls look elsewhere."
    .word MoveAll
    .assert * = BankTable + (CALL_CHECK_SENSE >> 4) * 2, "The calls look elsewhere."
    .word CheckSense
    .assert * = BankTable + (CALL_ASK_SENSE >> 4) * 2, "The calls look elsewhere."
    .word AskSense
    .assert * = BankTable + (CALL_USE_SMALL_BLOCKS >> 4) * 2, "The calls look elsewhere."
    .word UseSmallBlocks
    .assert * = BankTable + (CALL_USE_LARGE_BLOCKS >> 4) * 2, "The calls look elsewhere."
    .word UseLargeBlocks

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $D7, 0, 0, 0
