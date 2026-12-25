; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 1: MOVING DATA
;;
;; Takes or gives the data of a command once the disk is in its data phase: a block with DMA requests, or as many
;; bytes as the disk wants by hand, with REQ and ACK. <ScsiProDos.asm> tells how the banks fit together.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 1

.org $CC00

;; Takes a command's data, as <TransferMode> says: a block by DMA requests, or as many bytes as come by hand.
.proc ReceiveData
    jsr RestoreBlockNumber
    lda TransferMode
    beq Block
    cmp #TRANSFER_FAST
    beq Fast
    jsr EnterLongTransfer
    jsr WaitForDataIn
    jmp ReceiveByHand

    Block:
    jsr StartDmaIn
    jsr NeedsLongPointer
    bcs LongBlock
    jsr ReceiveBlock                ; the kind of loop follows from the pointer
    txa
    tay

    EndDma:
    lda #0
    sta ChipMode,y
    rts

    Fast:
    ; A block as fast as the IIgs goes, by a loop that `FastTransferBlock` puts on the stack.
    lda GsSpeedRegister
    sta SavedSpeed
    lda CommandBlock
    cmp #READ_BLOCKS
    bne FastSend
    jsr StartDmaIn

    RunFast:
    lda #CALL_FAST_TRANSFER_BLOCK
    jsr CallFromBank1
    rts

    FastSend:
    jsr StartDmaOut
    jmp RunFast

    LongBlock:
    lda #CALL_RECEIVE_LONG_BLOCK
    jsr CallFromBank1
    jmp EndDma
.endproc

;; Gives a command its data, as <TransferMode> says.
.proc SendData
    jsr RestoreBlockNumber
    lda TransferMode
    beq Block
    cmp #TRANSFER_FAST
    beq Block
    jsr EnterLongTransfer
    jsr WaitForDataOut
    jmp SendByHand

    Block:
    jsr StartDmaOut
    jsr NeedsLongPointer
    bcs LongBlock
    jsr SendBlock

    EndDma:
    ldy SlotOffset
    lda #0
    sta ChipMode,y
    rts

    LongBlock:
    lda #CALL_SEND_LONG_BLOCK
    jsr CallFromBank1
    jmp EndDma
.endproc

;; Gets whether the buffer's address has a bank: in an extended call on a IIgs.
;; Out: carry = set if it does
;; Keeps: X, Y
.proc NeedsLongPointer
    lda CallKind
    and #CALL_EXTENDED
    beq Succeed
    lda IsGs
    beq Succeed
    sec
    rts

    Succeed:
    clc
    rts
.endproc

;; Puts <BlockNumber> back to the number within the volume.
;; Keeps: X, Y
.proc RestoreBlockNumber
    lda VolumeBlock
    sta BlockNumber
    lda VolumeBlock+1
    sta BlockNumber+1
    rts
.endproc

;; Has the chip expect data from the disk, and waits for the first byte.
;; Out: X = <SlotOffset>
;; Keeps: Y
.proc WaitForDataIn
    lda #PHASE_DATA_IN >> 2
    sta TargetCommand,y
    sta Timer

    Again:
    jsr WaitForRequest
    bcc CheckPhase
    inc Timer
    bne Again
    beq NoRequest

    CheckPhase:
    lda ChipStatus,y
    and #CHIP_PHASE_MATCH
    beq NoRequest
    ; Falls into IndexPorts.
.endproc

;; The end of the two waits.
;; Out: X = <SlotOffset>
;; Keeps: Y
.proc IndexPorts
    tya
    tax
    rts
.endproc

;; The disk asked for nothing, or not for data.
;;
;; Once the disks have been found, that ends the call with an error, except at the startup.
;; Out: ErrorCode = <ERROR_IO>; X = <SlotOffset>
;; Keeps: Y
.proc NoRequest
    lda InitState
    cmp #INITIALIZED
    bne NoteError
    lda StartupFlag
    cmp #STARTING_UP
    beq NoteError
    lda #ERROR_IO
    jsr Fail

    NoteError:
    lda #ERROR_IO
    sta ErrorCode
    bne IndexPorts                  ; always
.endproc

;; Has the chip expect data to the disk, and waits for the first request.
;; Out: X = <SlotOffset>
;; Keeps: Y
.proc WaitForDataOut
    lda #PHASE_DATA_OUT >> 2
    sta TargetCommand,y
    sta Timer

    Again:
    jsr WaitForRequest
    bcc Ready
    dec Timer
    bne Again
    beq NoRequest

    Ready:
    tya
    tax
    rts
.endproc

;; Takes bytes with REQ and ACK, as long as the disk stays in its data phase.
;; In: X = <SlotOffset>
;; Keeps: X
.proc ReceiveByHand
    ldy #0

    NextByte:
    jsr NeedsLongPointer
    bcc Store
    lda ScsiData,x
    sta [BufferPointer],y
    jmp Advance

    Store:
    lda ScsiData,x
    sta (BufferPointer),y

    Advance:
    iny
    bne Acknowledge
    inc BufferPointer+1
    bne Acknowledge
    jsr NeedsLongPointer
    bcc Acknowledge
    inc BufferPointer+2

    Acknowledge:
    lda #ICR_ACKNOWLEDGE
    sta InitiatorCommand,x

    WaitForRelease:
    lda BusStatus,x
    and #BUS_REQUEST
    bne WaitForRelease
    lda #0
    sta InitiatorCommand,x

    WaitForNext:
    lda BusStatus,x
    and #BUS_REQUEST
    beq WaitForNext
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq PhaseOver
    jmp NextByte

    PhaseOver:
    ; A control call gives how many bytes came: the low byte of it.
    lda SmartPortCommand
    cmp #4
    bne Finish
    sty ResultX
    ldy #0
    sty ResultY

    Finish:
    txa
    tay
    jmp LeaveLongTransfer
.endproc

;; Gives bytes with REQ and ACK, as long as the disk stays in its data phase.
;;
;; Past 256 bytes it gives the same ones again.
;; In: X = <SlotOffset>
;; Keeps: X
.proc SendByHand
    ldy #0

    NextByte:
    jsr NeedsLongPointer
    bcs LoadLong
    lda (BufferPointer),y
    jmp Put

    LoadLong:
    lda [BufferPointer],y

    Put:
    sta ScsiData,x
    lda #ICR_DATA
    sta InitiatorCommand,x
    iny

    WaitForTaken:
    lda BusStatus,x
    and #BUS_REQUEST
    beq WaitForTaken
    lda #ICR_ACKNOWLEDGE | ICR_DATA
    sta InitiatorCommand,x

    WaitForNoRequest:
    lda BusStatus,x
    and #BUS_REQUEST
    bne WaitForNoRequest
    lda #0
    sta InitiatorCommand,x
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finish
    jsr WaitAWhile
    lda BusStatus,x
    and #PHASE_MASK
    bne Finish
    jmp NextByte

    Finish:
    txa
    tay
    jmp LeaveLongTransfer
.endproc

;; Waits a little, for the disk to change its phase.
;; Keeps: X, Y
.proc WaitAWhile
    lda #$FF
    sta Timer

    CountDown:
    dec Timer
    bne CountDown
    rts
.endproc

;; Has the chip take a block with DMA requests.
;; Out: X = <SlotOffset>
;; Keeps: Y
.proc StartDmaIn
    jsr WaitForFirstRequest
    bcs NoteIoError
    lda #PHASE_DATA_IN >> 2
    sta TargetCommand,y
    lda #MODE_DMA
    sta UnusedPort,y
    sta ChipMode,y
    lda #0
    sta StartReceiving,y
    tya
    tax
    rts
.endproc

;; Notes <ERROR_IO>, where the disk has its status to give and not data.
;; Keeps: X, Y
.proc NoteIoError
    lda #ERROR_IO
    sta ErrorCode
    rts
.endproc

;; Has the chip give a block with DMA requests, and waits for the disk to be in its data phase.
;; Out: X = <SlotOffset> + <INDEX_BIAS>, or <SlotOffset> after an error
;; Keeps: Y
.proc StartDmaOut
    jsr WaitForFirstRequest
    bcs NoteIoError
    lda #PHASE_DATA_OUT >> 2
    sta TargetCommand,y
    lda #ICR_DATA
    sta InitiatorCommand,y
    lda #MODE_DMA
    sta UnusedPort,y
    sta ChipMode,y
    sta ChipStatus,y
    tya
    clc
    adc #INDEX_BIAS
    tax
    lda #0
    jmp WaitForPhase
.endproc

;; Waits for the disk's REQ.
;;
;; When the time is up it returns as if there were one. If the disk has its status to give, <NoRequest> ends the call,
;; or returns with the carry clear if the disks haven't been found yet and set otherwise.
;; Out: carry = clear if there is a REQ, or the time is up
;; Keeps: Y
.proc WaitForFirstRequest
    lda #0
    sta Timer
    sta TimerMiddle

    Wait:
    ; REQ in the status phase: the disk has an error to tell, not data.
    lda BusStatus,y
    cmp #BUS_BUSY | BUS_REQUEST | PHASE_STATUS
    beq NoData
    and #BUS_REQUEST
    bne Succeed
    dec Timer
    bne Wait
    dec TimerMiddle
    bne Wait

    Succeed:
    clc
    rts

    NoData:
    jmp NoRequest
.endproc

;; Waits for the bus to be in the phase the chip expects.
;; In: A = 0; X = <SlotOffset> + <INDEX_BIAS>
;; Keeps: X, Y
.proc WaitForPhase
    sta TimerMiddle
    sta Timer

    Again:
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    bne Done
    dec Timer
    bne Again
    dec TimerMiddle
    bne Again

    Done:
    rts
.endproc

;; Gives the disk 512 bytes from a two-byte pointer.
;; In: X = <SlotOffset> + <INDEX_BIAS>
;; Entry:
;;   Finish = where <SendTimedOut> goes
;; Keeps: X
.proc SendBlock
    jsr StartBlockCount

    NextByte:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give

    WaitForSlot:
    dec Timer
    bne CheckBus
    dec TimerHigh
    beq SendTimedOut

    CheckBus:
    lda BusStatus-INDEX_BIAS,x
    and #BUS_REQUEST
    bne CheckPhase
    lda DmaRequest-INDEX_BIAS,x
    bmi Give
    bpl WaitForSlot

    CheckPhase:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    beq Finish
    bne WaitForSlot

    Give:
    lda (BufferPointer),y
    sta DmaData-INDEX_BIAS,x
    iny
    bne NextByte
    dec TimerMiddle
    beq Pad
    inc BufferPointer+1
    jmp NextByte

    Pad:
    ; A disk with larger blocks gets what was last read from <DmaRequest> until it has enough.
    lda #0
    sta TimerMiddle

    PadLoop:
    lda DmaRequest-INDEX_BIAS,x
    bmi GivePad
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    beq Finish
    dec TimerMiddle
    beq SendTimedOut
    bne PadLoop

    GivePad:
    sta DmaData-INDEX_BIAS,x
    clc
    bcc PadLoop                     ; always

    Finish:
    jmp LeaveLongTransfer
.endproc

;; Ends <SendBlock> with an error.
;; Out: ErrorCode = <ERROR_IO>
;; Keeps: X, Y
.proc SendTimedOut
    lda #ERROR_IO
    sta ErrorCode
    bne SendBlock::Finish           ; always
.endproc

;; Starts the timer and the two pages of a block.
;; Out: Y = 0
;; Keeps: X
.proc StartBlockCount
    lda #0
    ldy #0
    sta Timer
    sta TimerHigh
    lda #2
    sta TimerMiddle
    rts
.endproc

;; Takes a block, with the chip already set for it.
;; In: Y = <SlotOffset>
;; Out: Y = <SlotOffset>
.proc TakeBlock
    tya
    tax
    jsr ReceiveBlock
    txa
    tay
    lda #0
    sta ChipMode,y
    rts
.endproc

;; Takes 512 bytes to a two-byte pointer.
;; In: X = <SlotOffset>
;; Entry:
;;   Finish = where <ReceiveTimedOut> goes
;; Keeps: X
.proc ReceiveBlock
    jsr StartBlockCount

    NextByte:
    lda DmaRequest,x
    bmi Take
    dec Timer
    bne NextByte
    dec TimerHigh
    beq ReceiveTimedOut
    bne NextByte

    Take:
    lda DmaData,x
    sta (BufferPointer),y
    iny
    bne NextByte
    dec TimerMiddle
    beq Drain
    inc BufferPointer+1
    jmp NextByte

    Drain:
    ; What a disk with larger blocks still gives is thrown away.
    sty TimerMiddle

    DrainLoop:
    lda DmaRequest,x
    bmi DrainByte
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq Finish
    dec TimerMiddle
    beq ReceiveTimedOut
    bne DrainLoop

    DrainByte:
    lda DmaData,x
    clc
    bcc DrainLoop                   ; always

    Finish:
    jmp LeaveLongTransfer
.endproc

;; Ends <ReceiveBlock> with an error.
;; Out: ErrorCode = <ERROR_IO>
;; Keeps: X, Y
.proc ReceiveTimedOut
    lda #ERROR_IO
    sta ErrorCode
    bne ReceiveBlock::Finish        ; always
.endproc

;; Waits for the disk's REQ.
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

;; On a IIgs in an extended call, goes to native mode, for the four-byte pointer, and to the fast speed.
;; Keeps: X, Y
.proc EnterLongTransfer
    lda CallKind
    and #CALL_EXTENDED
    beq Done
    lda IsGs
    beq Done
    jsr GoNative
    lda SavedSpeed
    ora #GS_FAST
    sta GsSpeedRegister

    Done:
    rts
.endproc

;; Goes to the 65816's native mode.
;; Out: carry = set if it was in emulation mode
;; Keeps: X, Y
.proc GoNative
    clc
    xce
    rts
.endproc

;; Goes back from what <EnterLongTransfer> did.
;; Keeps: X, Y
.proc LeaveLongTransfer
    lda CallKind
    and #CALL_EXTENDED
    beq Done
    lda IsGs
    beq Done
    sec
    xce
    lda SavedSpeed
    sta GsSpeedRegister

    Done:
    rts
.endproc

;; Has the disk put another block in the place of the one in the last command.
;;
;; It makes the parameter list and the list of one block for REASSIGN BLOCKS in <WorkList>, and calls
;; `ReassignBlocks`.
.proc ReplaceBadBlock
    lda #<WorkList
    sta ParameterPointer
    lda #>WorkList
    sta ParameterPointer+1
    lda #0
    ldy #11

    Again:
    sta (ParameterPointer),y
    dey
    bpl Again

    ; The buffer's address, behind the parameter list.
    ldy #2
    lda #$F9
    sta (ParameterPointer),y
    iny
    lda ParameterPointer+1
    sta (ParameterPointer),y

    ; The block list: its own size, 4, and the block's number, whose three low bytes are in the command.
    lda #4
    ldy #7
    sta (ParameterPointer),y
    ldy #9
    ldx #1

    CopyBlock:
    lda CommandBlock,x
    sta (ParameterPointer),y
    iny
    inx
    cpx #4
    bne CopyBlock
    lda #CALL_REASSIGN_BLOCKS       ; falls into the call
    ; Falls into CallFromBank1.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank1
    ldx #THIS_BANK
    ldy SlotOffset
    jmp CallBank
.endproc

;; Takes the status and the message bytes that end a command, and resets the chip.
;;
;; Nothing calls it.
.proc FinishBus
    lda #PHASE_STATUS >> 2
    jsr TakeByte
    lda ReceivedByte
    sta ScsiStatus
    lda #PHASE_MESSAGE_IN >> 2
    jsr TakeByte
    ldy SlotOffset
    lda #0
    sta InitiatorCommand,y
    sta ResetChip,y
    rts
.endproc

;; Takes a byte.
;; In: A = the phase to expect, a `PHASE_` value / 4
.proc TakeByte
    sta TargetCommand,y
    lda #CALL_RECEIVE_BYTE
    jmp CallFromBank1
.endproc

;; Makes a READ of the block in <DiskBlock>.
;; Keeps: X, Y
.proc MakeDiskRead
    lda #READ_BLOCKS
    jmp MakeDiskTransfer
.endproc

;; Makes a WRITE of the block in <DiskBlock>.
;; Keeps: X, Y
.proc MakeDiskWrite
    lda #WRITE_BLOCKS
    jmp MakeDiskTransfer
.endproc

;; Makes a six-byte command for one block.
;; In: A = the command; DiskBlock = the block's number on the disk
;; Keeps: X, Y
.proc MakeDiskTransfer
    sta CommandBlock
    lda #6
    sta CommandLength
    lda DiskBlock
    sta CommandBlock+3
    lda DiskBlock+1
    sta CommandBlock+2
    lda DiskBlock+2
    sta CommandBlock+1
    lda #1
    sta CommandBlock+4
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

.assert * = $CFB4, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_RECEIVE_DATA >> 4) * 2, "The calls look elsewhere."
    .word ReceiveData
    .assert * = BankTable + (CALL_SEND_DATA >> 4) * 2, "The calls look elsewhere."
    .word SendData
    .assert * = BankTable + (CALL_REPLACE_BAD_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word ReplaceBadBlock
    .assert * = BankTable + (CALL_FINISH_BUS >> 4) * 2, "The calls look elsewhere."
    .word FinishBus
    .assert * = BankTable + (CALL_MAKE_DISK_READ >> 4) * 2, "The calls look elsewhere."
    .word MakeDiskRead
    .assert * = BankTable + (CALL_MAKE_DISK_WRITE >> 4) * 2, "The calls look elsewhere."
    .word MakeDiskWrite
    .assert * = BankTable + (CALL_START_DMA_IN >> 4) * 2, "The calls look elsewhere."
    .word StartDmaIn
    .assert * = BankTable + (CALL_START_DMA_OUT >> 4) * 2, "The calls look elsewhere."
    .word StartDmaOut
    .assert * = BankTable + (CALL_TAKE_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word TakeBlock

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $02, "140"
