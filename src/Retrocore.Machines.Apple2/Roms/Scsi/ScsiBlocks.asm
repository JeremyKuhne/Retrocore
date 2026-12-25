; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 12: BLOCK NUMBERS, AND TRANSFERS ON A IIGS
;;
;; Works out a block's number on its disk, moves data through four-byte pointers, and finds the disks again after a
;; change.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 12

.org $CC00

;; Finds the disks again, and puts back the volumes' timeouts.
.proc Rescan
    lda TargetId
    sta KeptTargetId
    lda UnitNumber
    sta KeptUnit
    lda #CALL_KEEP_TIMEOUTS
    jsr CallFromBank12
    lda #CALL_FIND_DISKS_AGAIN
    sta InitState                   ; the value of <FINDING_AGAIN> too
    jsr CallFromBank12
    lda KeptTargetId
    sta TargetId
    lda KeptUnit
    sta UnitNumber
    jsr ReloadUnit
    lda #CALL_RESTORE_TIMEOUTS
    jsr CallFromBank12
    jmp ClearDevices
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank12
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Makes the call's block number the disk's own: adds the volume's first block.
;;
;; For an extended call on a IIgs the number is one too high, as `xce` leaves the carry set. The commands work theirs
;; out again.
;; Out: DiskBlock = the block's number on the disk; Y = <SlotOffset>
;; Keeps: X
.proc FindDiskBlock
    lda CallKind
    cmp #CALL_PRODOS
    bne SmartPortCall
    lda BlockNumber
    sta VolumeBlock
    lda BlockNumber+1
    sta VolumeBlock+1
    clc
    lda VolumeStart+2
    adc BlockNumber
    sta BlockNumber
    sta DiskBlock
    lda VolumeStart+1
    adc BlockNumber+1
    sta BlockNumber+1
    sta DiskBlock+1
    lda #0
    adc VolumeStart
    sta DiskBlock+2

    CheckCarry:
    bcc Done
    jmp BadBlock

    Done:
    ldy SlotOffset
    rts

    SmartPortCall:
    and #CALL_EXTENDED
    beq ShortParameters
    lda IsGs
    cmp #1
    beq AddLong
    ldy #6
    bne AddShort                    ; always

    ShortParameters:
    ldy #4

    AddShort:
    clc
    lda (ParameterPointer),y
    adc VolumeStart+2
    sta DiskBlock
    iny
    lda (ParameterPointer),y
    adc VolumeStart+1
    sta DiskBlock+1
    iny
    lda (ParameterPointer),y
    adc VolumeStart
    sta DiskBlock+2
    jmp CheckCarry

    AddLong:
    ldy #6
    clc
    xce
    lda [ParameterPointer],y
    adc VolumeStart+2
    sta DiskBlock
    iny
    lda [ParameterPointer],y
    adc VolumeStart+1
    sta DiskBlock+1
    iny
    lda [ParameterPointer],y
    adc VolumeStart
    sta DiskBlock+2
    sec
    xce
    jmp CheckCarry
.endproc

;; Gives the disk bytes for a command that was left waiting for data, until it goes: a 0, and then $40 each time.
;; Keeps: X, Y
.proc FeedZeros
    lda #0
    sta ResetChip,y

    NextByte:
    sta ScsiData,y
    lda #ICR_ACKNOWLEDGE | ICR_DATA
    sta InitiatorCommand,y
    lda BusStatus,y
    lda #0
    sta InitiatorCommand,y
    lda BusStatus,y
    and #BUS_BUSY
    bne NextByte
    rts
.endproc

;; Loads the index of the card's ports.
;;
;; Nothing calls it.
;; Keeps: X
.proc UnusedReload
    ldy SlotOffset
    rts
.endproc

;; Empties <DeviceTable>, and points <EntryPointer> to the volume's entry there.
;; Keeps: Y
.proc ClearDevices
    ldx UnitNumber
    lda #<DeviceTable

    NextEntry:
    dex
    bmi Found
    clc
    adc #DEVICE_ENTRY_SIZE
    bne NextEntry

    Found:
    sta EntryPointer
    lda #>DeviceTable
    sta EntryPointer+1
    ldx #$A4
    lda #0

    ClearByte:
    sta DeviceTable,x
    dex
    bne ClearByte
    sta DeviceTable
    rts
.endproc

;; Points <EntryPointer> to the volume's entry in <VolumeTable>, and loads its size.
.proc ReloadUnit
    lda #CALL_FIND_ENTRY
    jsr CallFromBank12
    lda #CALL_LOAD_UNIT
    jmp CallFromBank12
.endproc

;; Ends the call with an error if a read or a write is of a block that <CheckRange> refuses.
;; Keeps: X
.proc CheckBlock
    lda CallKind
    cmp #CALL_PRODOS
    beq BadBlock::ProDosCall
    bne BadBlock::SmartPortCall
.endproc

;; Looks whether <DiskBlock> is in the volume.
;;
;; The block just past the end passes too, and on a hard disk five more.
;; Entry:
;;   InRange = where <BadBlock> goes
;; Keeps: X
.proc CheckRange
    ; `MeasureDisk` keeps 5 blocks of a hard disk back; this allows them.
    lda DeviceKind
    cmp #KIND_DISK
    bne FindEnd
    lda VolumeSize+2
    clc
    adc #5
    sta VolumeSize+2
    bcc FindEnd
    inc VolumeSize+1
    bne FindEnd
    inc VolumeSize

    FindEnd:
    ; The volume's end on the disk, in <VolumeSize>.
    ldy #2
    clc

    AddByte:
    lda VolumeSize,y
    adc VolumeStart,y
    sta VolumeSize,y
    dey
    bpl AddByte

    ; A six-byte command has 21 bits for the block.
    lda DiskBlock+2
    sbc #$1F
    bcs BadBlock
    lda DiskBlock+2
    sec
    sbc VolumeSize
    bcc InRange
    bne BadBlock
    lda DiskBlock+1
    sec
    sbc VolumeSize+1
    bcc InRange
    bne BadBlock
    lda DiskBlock
    sec
    sbc VolumeSize+2
    bcc InRange
    bne BadBlock

    InRange:
    clc
    ldy SlotOffset
    rts
.endproc

;; Ends the call with <ERROR_BAD_BLOCK>.
;; Entry:
;;   ProDosCall = where <CheckBlock> goes
;;   SmartPortCall = where <CheckBlock> goes
.proc BadBlock
    lda #ERROR_BAD_BLOCK
    ldy SlotOffset
    jmp Fail

    ProDosCall:
    lda ProDosCommand
    jmp CheckCommand

    SmartPortCall:
    lda SmartPortCommand

    CheckCommand:
    ; The numbers of READ BLOCK and WRITE BLOCK are ProDOS's too; 8 and 9 are READ and WRITE.
    cmp #1
    beq CheckRange
    cmp #2
    beq CheckRange
    cmp #8
    beq CheckRange
    cmp #9
    beq CheckRange
    bne CheckRange::InRange
.endproc

;; Waits for the bus to be in the phase the chip expects.
;; In: Y = <SlotOffset>
;; Out: X = <SlotOffset> + <INDEX_BIAS>
;; Keeps: Y
.proc WaitForPhase
    tya
    clc
    adc #INDEX_BIAS
    tax
    lda #0
    sta TimerMiddle
    sta Timer

    Look:
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    bne Done
    dec Timer
    bne Look
    dec TimerMiddle
    bne Look

    Done:
    rts
.endproc

;; Gives a WRITE its bytes from a two-byte pointer, as long as the disk takes them.
;; In: Y = <SlotOffset>
.proc SendPages
    jsr WaitForPhase
    jsr StartWait

    NextByte:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give

    WaitForSlot:
    jsr CountTimer
    bcs SendTimedOut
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
    beq FinishSend
    bne WaitForSlot

    Give:
    lda (BufferPointer),y
    sta DmaData-INDEX_BIAS,x
    iny
    bne NextByte
    inc BufferPointer+1
    inc MovedPages
    jmp NextByte
.endproc

;; Notes how many bytes of the last page went, but for the last.
;;
;; After <LongTimedOut> on a IIgs, Y no longer has that.
;; Out: Y = <SlotOffset>
;; Keeps: X
.proc FinishSend
    dey
    sty MovedBytes
    ldy SlotOffset
    rts
.endproc

;; Ends a transfer with an error.
;; Keeps: X
.proc SendTimedOut
    lda #ERROR_IO
    sta ErrorCode
    bne FinishSend                  ; always
.endproc

;; Gives a WRITE its bytes from a four-byte pointer, at the IIgs's fast speed.
;; In: Y = <SlotOffset>
.proc SendLongPages
    jsr WaitForPhase
    jsr StartWait
    jsr SetFast

    NextByte:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give

    WaitForSlot:
    jsr CountTimer
    bcs TimedOut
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
    lda [BufferPointer],y
    sta DmaData-INDEX_BIAS,x
    iny
    bne NextByte
    inc MovedPages
    inc BufferPointer+1
    bne NextByte
    inc BufferPointer+2
    jmp NextByte

    Finish:
    dey
    sty MovedBytes
    jmp RestoreSpeed

    TimedOut:
    jmp LongTimedOut
.endproc

;; Gives the disk a block from a four-byte pointer, at the IIgs's fast speed.
;;
;; The count of pages is never set to 2: it is the timer's <CommandTimeout>. So the bytes go on until the disk has
;; enough.
;; In: Y = <SlotOffset>
.proc SendLongBlock
    jsr WaitForPhase
    jsr StartWait
    jsr SetFast

    NextByte:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give

    WaitForSlot:
    jsr CountTimer
    bcs LongTimedOut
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
    lda [BufferPointer],y
    sta DmaData-INDEX_BIAS,x
    iny
    bne NextByte
    dec TimerMiddle
    beq Pad
    inc BufferPointer+1
    bne NextByte
    inc BufferPointer+2
    jmp NextByte

    Pad:
    ; Past that many pages the disk gets what was last read from <DmaRequest>.
    lda #0
    sta TimerMiddle

    PadLoop:
    lda DmaRequest-INDEX_BIAS,x
    bmi GivePad
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    beq Finish
    dec TimerMiddle
    beq LongTimedOut
    bne PadLoop

    GivePad:
    sta DmaData-INDEX_BIAS,x
    clc
    bcc PadLoop                     ; always

    Finish:
    jmp RestoreSpeed
.endproc

;; Ends a transfer from a four-byte pointer with an error.
;; Keeps: X
.proc LongTimedOut
    jsr RestoreSpeed
    lda #ERROR_IO
    sta ErrorCode
    jmp FinishSend
.endproc

;; Starts the timer with the volume's own time.
;; Out: Y = 0
;; Keeps: X
.proc StartWait
    lda #0
    tay
    sta Timer
    sta TimerHigh
    lda CommandTimeout
    sta TimerMiddle
    rts
.endproc

;; Counts the timer down.
;; Out: carry = set when the time is up
;; Keeps: X, Y
.proc CountTimer
    dec Timer
    bne TimeLeft
    dec TimerHigh
    bne TimeLeft
    dec TimerMiddle
    beq TimeUp

    TimeLeft:
    clc
    rts

    TimeUp:
    sec
    rts
.endproc

;; Takes 512 bytes to a four-byte pointer, at the IIgs's fast speed.
.proc ReceiveLongBlock
    jsr StartWait
    lda #2
    sta TimerMiddle
    jsr SetFast
    ldx SlotOffset

    NextByte:
    lda DmaRequest,x
    bmi Take
    dec Timer
    bne NextByte
    dec TimerHigh
    beq TimedOut
    bne NextByte

    Take:
    lda DmaData,x
    sta [BufferPointer],y
    iny
    bne NextByte
    dec TimerMiddle
    beq Drain
    inc BufferPointer+1
    bne NextByte
    inc BufferPointer+2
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
    beq TimedOut
    bne DrainLoop

    DrainByte:
    lda DmaData,x
    clc
    bcc DrainLoop                   ; always

    Finish:
    jmp RestoreSpeed

    TimedOut:
    jsr RestoreSpeed
    lda #ERROR_IO
    sta ErrorCode
    rts
.endproc

;; Sets the IIgs's fast speed, in an extended call.
;; Keeps: X, Y
.proc SetFast
    lda CallKind
    and #CALL_EXTENDED
    beq Done
    lda IsGs
    beq Done
    lda SavedSpeed
    ora #GS_FAST
    sta GsSpeedRegister

    Done:
    rts
.endproc

;; Puts back the IIgs's speed, in an extended call.
;; Keeps: X
.proc RestoreSpeed
    lda CallKind
    and #CALL_EXTENDED
    beq Done
    lda IsGs
    beq Done
    lda SavedSpeed
    sta GsSpeedRegister
    ldy SlotOffset

    Done:
    rts
.endproc

;; Finds out whether the computer is a IIgs: its slot register keeps what is written to it.
;; Out: IsGs = 1 on a IIgs, 0 if not; TransferMode = the same, which is <TRANSFER_FAST> on a IIgs
.proc DetectGs
    lda #TRANSFER_BLOCK
    sta TransferMode
    sta IsGs
    php
    sei
    lda GsSlotRegister
    sta SavedSpeed
    lda #GS_TEST
    sta GsSlotRegister
    ldx #5

    CheckAgain:
    lda GsSlotRegister
    cmp #GS_TEST
    bne Leave
    dex
    bne CheckAgain
    lda SavedSpeed
    sta GsSlotRegister
    lda #TRANSFER_FAST
    sta TransferMode
    sta IsGs

    ; At the startup, shadow the text and hi-res screens, but not the super hi-res one.
    lda StartupFlag
    cmp #STARTING_UP
    bne KeepSpeed
    lda #8
    sta GsShadowRegister

    KeepSpeed:
    lda GsSpeedRegister
    sta SavedSpeed
    ldy SlotOffset

    Leave:
    plp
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

.assert * = $CFB2, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_RESCAN >> 4) * 2, "The calls look elsewhere."
    .word Rescan
    .assert * = BankTable + (CALL_FIND_DISK_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word FindDiskBlock
    .assert * = BankTable + (CALL_FEED_ZEROS >> 4) * 2, "The calls look elsewhere."
    .word FeedZeros
    .assert * = BankTable + (CALL_RECEIVE_LONG_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word ReceiveLongBlock
    .assert * = BankTable + (CALL_SEND_LONG_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word SendLongBlock
    .assert * = BankTable + (CALL_SEND_LONG_PAGES >> 4) * 2, "The calls look elsewhere."
    .word SendLongPages
    .assert * = BankTable + (CALL_SEND_PAGES >> 4) * 2, "The calls look elsewhere."
    .word SendPages
    .assert * = BankTable + (CALL_CHECK_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word CheckBlock
    .assert * = BankTable + (CALL_DETECT_GS >> 4) * 2, "The calls look elsewhere."
    .word DetectGs
    .assert * = BankTable + (CALL_RELOAD_UNIT >> 4) * 2, "The calls look elsewhere."
    .word ReloadUnit

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte 0, 0, 0, 0
