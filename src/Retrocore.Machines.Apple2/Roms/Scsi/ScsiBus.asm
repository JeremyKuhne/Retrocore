; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 15: THE BUS, MAPS TO WRITE, AND THE FAST PAGE LOOP
;;
;; Ends what a broken-off command left on the bus, makes the blocks of a new partition map, shows that the startup
;; failed, and takes pages with a loop that runs on the stack.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 15

.org $CC00

;; Makes the partition map's entry for the ProDOS partition in the block buffer.
.proc MakeProDosEntry
    jsr DescribeProDos
    ldx #0
    ldy #MapEntry::TYPE

    CopyType:
    lda a:ProDosType,x
    sta (BufferPointer),y
    inx
    iny
    cpy #MapEntry::TYPE + 10
    bne CopyType
    ldy #MapEntry::NAME
    ldx #0

    CopyName:
    lda a:ProDosName,x
    sta (BufferPointer),y
    iny
    inx
    cpx #8
    bne CopyName
    lda #0
    sta (BufferPointer),y
    beq FinishDriverMap::Done       ; always
.endproc

;; The partition's type.
;;
;; Only its first ten letters are copied, `Apple PROD`, which the firmware takes as well.
ProDosType:
    .byte "Apple PRODOS"

;; The partition's name.
ProDosName:
    .byte "Apple //"

;; Clears the disk's identification in block 0, and gives it a device type and ID of 1.
;; Entry:
;;   Done = where <MakeProDosEntry> goes
;; Keeps: X
.proc FinishDriverMap
    lda #0
    ldy #8

    ClearByte:
    sta (BufferPointer),y
    iny
    cpy #16
    bne ClearByte
    ldy #9
    lda #1
    sta (BufferPointer),y
    iny
    iny
    sta (BufferPointer),y

    Done:
    ldy SlotOffset
    rts
.endproc

;; Makes the partition map's entry for the map itself in the block buffer.
.proc MakeMapEntry
    jsr DescribeMap
    ldx #0
    ldy #MapEntry::TYPE

    CopyType:
    lda a:MapType,x
    sta (BufferPointer),y
    inx
    iny
    cpx #19
    bne CopyType

    ; It gets the ProDOS partition's name.
    ldy #MapEntry::NAME
    ldx #0

    CopyName:
    lda a:ProDosName,x
    sta (BufferPointer),y
    iny
    inx
    cpx #8
    bne CopyName
    lda #0
    sta (BufferPointer),y
    ldy SlotOffset
    rts
.endproc

;; The map's type.
MapType:
    .byte "Apple_partition_map"

;; Starts the map's own entry: 63 blocks, which it says start at block 2, though the map starts at 1; all in use.
;; Keeps: X
.proc DescribeMap
    jsr StartEntry
    ldy #MapEntry::BLOCKS + 3
    lda #FIRST_PARTITION - 1
    sta (BufferPointer),y
    lda #2
    ldy #MapEntry::FIRST_BLOCK + 3
    sta (BufferPointer),y
    ldy #MapEntry::DATA_BLOCKS + 3
    lda #FIRST_PARTITION - 1
    sta (BufferPointer),y
    rts
.endproc

;; Starts the ProDOS partition's entry: from block 64, with the size in <PartitionSize>, all in use.
.proc DescribeProDos
    jsr StartEntry
    ldy #MapEntry::BLOCKS
    ldx #0

    CopySize:
    lda PartitionSize,x
    sta (BufferPointer),y
    iny
    inx
    cpx #4
    bne CopySize
    lda #FIRST_PARTITION
    ldy #MapEntry::FIRST_BLOCK + 3
    sta (BufferPointer),y
    ldy #MapEntry::DATA_BLOCKS
    ldx #0

    CopyUsedSize:
    lda PartitionSize,x
    sta (BufferPointer),y
    iny
    inx
    cpx #4
    bne CopyUsedSize
    rts
.endproc

;; Starts an entry of the map: `PM`, two entries in the map, and the entry's flags.
;; Keeps: X
.proc StartEntry
    lda #'P'
    ldy #0
    sta (BufferPointer),y
    iny
    lda #'M'
    sta (BufferPointer),y
    ldy #7
    lda #2
    sta (BufferPointer),y
    lda #$3F
    ldy #MapEntry::STATUS + 3
    sta (BufferPointer),y
    rts
.endproc

;; Clears the screen, writes that the startup failed, and goes to BASIC, whose first new line scrolls the text off the
;; top.
.proc ShowBootError
    jsr SetScreen
    jsr SetKeyboard
    jsr SetTextMode
    jsr Home

    ; Meant for the last line, but the text goes to the top one: nothing works out the line's address.
    ldx #23
    stx CursorLine
    ldx #0

    ; The first length is the one used, so the text loses its last two letters.
    lda a:BootErrorText,x
    tay
    inx

    NextLetter:
    lda a:BootErrorText+1,x
    jsr CharacterOut
    inx
    dey
    bne NextLetter
    lda #CALL_GO_TO_BASIC
    bne CallFromBank15              ; always
.endproc

;; The text's length as the loop takes it, its real length, and the text.
BootErrorText:
    .byte 13, 15
    .byte "SCSI BOOT ERROR"

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank15
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Takes and throws away the data of a command that was left waiting, until the disk leaves the bus.
;; Keeps: Y
.proc ThrowDataAway
    lda #0
    sta ResetChip,y
    tya
    tax
    lda #PHASE_DATA_IN >> 2
    sta TargetCommand,x

    NextByte:
    lda ScsiData,x
    lda #ICR_ACKNOWLEDGE
    sta InitiatorCommand,x
    lda #0
    sta InitiatorCommand,x
    lda BusStatus,x
    and #BUS_REQUEST
    lda BusStatus,x
    and #PHASE_MASK
    beq BusFree
    jmp NextByte

    BusFree:
    lda #0
    sta ResetChip,y
    rts
.endproc

;; Makes the volume's entry in <DeviceTable> again if its disk was changed, and gives the call its device information
;; block.
;;
;; Otherwise it gives only the status byte.
.proc GiveNewInformation
    jsr RescanIfChanged
    bcc GiveAndStore::StoreOnly
    lda #CALL_MAKE_ENTRY
    jsr CallFromBank15
    lda #CALL_COPY_INFORMATION_BLOCK
    bne GiveAndStore                ; always
.endproc

;; Makes the volume's entry in <DeviceTable> again if its disk was changed, and gives the call its status.
;;
;; Otherwise it gives only the status byte.
.proc GiveNewStatus
    jsr RescanIfChanged
    bcc GiveAndStore::StoreOnly
    lda #CALL_MAKE_ENTRY
    jsr CallFromBank15
    lda #CALL_COPY_STATUS
    ; Falls into GiveAndStore.
.endproc

;; Copies the entry, and then the status byte as it was worked out.
;; In: A = the call that copies it
;; Entry:
;;   StoreOnly = where <GiveNewInformation> and <GiveNewStatus> go
.proc GiveAndStore
    jsr CallFromBank15

    StoreOnly:
    jsr StoreGivenStatus
    ldy SlotOffset
    rts
.endproc

;; Finds the disks again if the status byte says that the disk was changed.
;; Out: carry = set if it was
.proc RescanIfChanged
    ldy #0
    jsr NeedsLongPointer
    bcc ShortLoad
    lda [BufferPointer],y
    bcs CheckStatus

    ShortLoad:
    lda (BufferPointer),y

    CheckStatus:
    sta GivenStatus
    and #STATUS_CHANGED
    beq NotChanged
    lda CallKind
    sta SavedCallKind
    lda BufferPointer
    sta SavedStatusBuffer
    lda BufferPointer+1
    sta SavedStatusBuffer+1
    lda BufferPointer+2
    sta SavedStatusBuffer+2
    lda BufferPointer+3
    sta SavedStatusBuffer+3
    lda #CALL_RESCAN
    jsr CallFromBank15
    lda SavedCallKind
    sta CallKind
    lda SavedStatusBuffer
    sta BufferPointer
    lda SavedStatusBuffer+1
    sta BufferPointer+1
    lda SavedStatusBuffer+2
    sta BufferPointer+2
    lda SavedStatusBuffer+4

    ; The byte was kept one lower, so the pointer's top byte, which nothing uses, gets another.
    sta BufferPointer+3
    sec
    rts

    NotChanged:
    clc
    rts
.endproc

;; Puts the status byte in the call's buffer.
;; Keeps: X
.proc StoreGivenStatus
    ldy #0
    jsr NeedsLongPointer
    bcs LongStore
    lda GivenStatus
    sta (BufferPointer),y
    rts

    LongStore:
    lda GivenStatus
    clc
    xce
    sta [BufferPointer],y
    sec
    xce
    rts
.endproc

;; Gets whether the buffer's address has a bank: in an extended call on a IIgs.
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

;; Takes the status and the message of a command that was left on the bus.
.proc EndLeftCommand
    jsr StartTimer

    WaitForStatus:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_STATUS
    beq StatusIn
    jsr ToCountDown
    lda TimerMiddle
    beq StartMessageWait
    bne WaitForStatus

    StatusIn:
    lda #PHASE_STATUS >> 2
    jsr TakeByte
    ; Falls into StartMessageWait.
.endproc

;; Takes the message, once it is there.
.proc StartMessageWait
    lda #0
    sta TimerMiddle
    ; Falls into EndLeftMessage.
.endproc

;; Takes the message of a command that was left on the bus.
.proc EndLeftMessage
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_MESSAGE_IN
    beq MessageIn
    dec TimerMiddle
    beq WaitAWhile
    bne EndLeftMessage

    MessageIn:
    lda #PHASE_MESSAGE_IN >> 2
    jsr TakeByte
    lda #0
    sta InitiatorCommand,y
    sta ResetChip,y
    ; Falls into WaitAWhile.
.endproc

;; Waits about a third of a second.
;; Out: Y = <SlotOffset>
.proc WaitAWhile
    ldx #0
    ldy #0

    DelayLoop:
    dex
    bne DelayLoop
    dey
    bne DelayLoop
    ldy SlotOffset
    rts
.endproc

;; Takes a byte.
;; In: A = the phase to expect, a `PHASE_` value / 4
.proc TakeByte
    sta TargetCommand,y
    lda #CALL_RECEIVE_BYTE
    jmp CallFromBank15
.endproc

;; Calls `CountDown`.
.proc ToCountDown
    lda #CALL_COUNT_DOWN
    jmp CallFromBank15
.endproc

;; Starts the timer.
;; Keeps: X, Y
.proc StartTimer
    lda #$FF
    sta Timer
    sta TimerMiddle
    rts
.endproc

;; Ends whatever command was left on the bus, in the phase it is in, so that a new one can start.
;;
;; With nothing on the bus to give it power, the startup goes on without the card, and a call ends with
;; <ERROR_NO_DEVICE>.
.proc ClearBus
    lda BusStatus,y
    beq BusFree
    cmp #BUS_UNPOWERED
    beq NoPower
    and #PHASE_MASK
    cmp #PHASE_STATUS
    beq EndLeftCommand
    cmp #PHASE_MESSAGE_IN
    beq EndLeftMessage
    cmp #PHASE_DATA_IN
    bne CheckDataOut
    jsr ThrowDataAway

    CheckDataOut:
    ; BSY and no phase line, whatever REQ is: the disk takes data.
    lda BusStatus,y
    and #BUS_BUSY | PHASE_MASK
    cmp #BUS_BUSY
    beq ToFeedZeros

    BusFree:
    lda #0
    sta ResetChip,y
    rts

    NoPower:
    lda StartupFlag
    cmp #STARTING_UP
    bne NoDevice
    lda #CALL_BOOT_FAILED
    jmp CallFromBank15

    NoDevice:
    sta ResetChip,y
    lda #ERROR_NO_DEVICE
    ldy SlotOffset
    jmp Fail
.endproc

;; Calls `FeedZeros`.
.proc ToFeedZeros
    lda #CALL_FEED_ZEROS
    jmp CallFromBank15
.endproc

;; Takes whole pages as fast as the IIgs goes, by a loop on the stack like `FastTransferBlock`'s.
.proc FastReceivePages
    ; With less than $60 bytes of stack left, it takes one block the slow way.
    tsx
    stx SavedTransferStack
    ldy #0
    txa
    cmp #$60
    bcs HasRoom
    lda #CALL_RECEIVE_BLOCK_FOR_CALL
    jsr CallFromBank15
    jmp LeaveFast

    HasRoom:
    sbc #$17
    tax
    stx EntryPointer
    dex
    dex
    txs
    inx
    inx

    CopyByte:
    lda a:StackLoop,y
    sta Stack,x
    inx
    iny
    cpy #8
    bne CopyNext
    jsr CallIsLong
    bcs CopyNext
    lda #STORE_LONG_OPCODE          ; `sta [BufferPointer],y`
    sta Stack,x
    inx
    iny

    CopyNext:
    cpy #19
    bne CopyByte
    ldx SlotOffset
    lda #1
    sta EntryPointer+1
    lda SavedSpeed
    ora #GS_FAST
    sta GsSpeedRegister
    ldy #0
    sty Timer
    sty TimerHigh
    lda #2
    sta TimerMiddle
    jsr EnterNative
    jmp (EntryPointer)
.endproc

;; Where the loop comes back to.
.proc LoopDone
    nop
    jsr CallIsLong
    bcs RestoreStack
    sec
    xce

    RestoreStack:
    ldx SavedTransferStack
    txs
    lda SavedSpeed
    sta GsSpeedRegister
    ; Falls into LeaveFast.
.endproc

;; The end of <FastReceivePages>.
;; Out: A = 0; Y = <SlotOffset>
;; Keeps: X
.proc LeaveFast
    lda #0
    ldy SlotOffset
    rts
.endproc

;; The loop that <FastReceivePages> puts on the stack.
;;
;; What it does less often stays here, and goes back to it through <EntryPointer>.
.proc StackLoop
    lda DmaRequest,x
    bpl ToWait
    lda DmaData,x
    sta (BufferPointer),y
    iny
    bne StackLoop
    jmp NextPage
.endproc

;; Goes to <WaitInLoop>, from the loop.
.proc ToWait
    jmp WaitInLoop
.endproc

;; Counts the time, and goes back to the loop unless the disk has changed its phase.
.proc WaitInLoop
    dec Timer
    bne CheckPhase
    dec TimerHigh
    beq LoopTimedOut

    CheckPhase:
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq ToLoopDone
    jmp (EntryPointer)
.endproc

;; Goes on with the next page, or ends the loop after the last.
.proc NextPage
    inc BufferPointer+1
    bne CountPage
    inc BufferPointer+2

    CountPage:
    inc MovedPages
    lda MovedPages
    cmp ByteCount+1
    beq ToLoopDone
    jmp (EntryPointer)
.endproc

;; Ends the loop with an error.
.proc LoopTimedOut
    lda #ERROR_IO
    sta ErrorCode
    sty MovedBytes
    ; Falls into ToLoopDone.
.endproc

;; Goes to <LoopDone>.
.proc ToLoopDone
    jmp LoopDone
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

;; Goes to native mode if the call needs a four-byte pointer.
;; Keeps: X, Y
.proc EnterNative
    jsr CallIsLong
    bcs Done
    jsr GoNative

    Done:
    rts
.endproc

;; Goes back to emulation mode if the call needs a four-byte pointer.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc LeaveNative
    jsr CallIsLong
    bcs Done
    jsr GoEmulation

    Done:
    rts
.endproc

;; Gets whether the buffer's address has a bank: in an extended call on a IIgs.
;; Out: carry = clear if it does
;; Keeps: X, Y
.proc CallIsLong
    lda CallKind
    and #CALL_EXTENDED
    beq ItIsNot
    lda IsGs
    cmp #1
    bne ItIsNot
    clc
    rts

    ItIsNot:
    sec
    rts
.endproc

;; Ends the call with <ERROR_OFFLINE> unless the disk is there.
.proc CheckOnline
    lda #>BlockBuffer
    sta ParameterPointer+1
    sta BufferPointer+1
    lda #0
    sta ErrorCode
    sta ParameterPointer
    sta BufferPointer

    ; The status byte goes in the block buffer.
    lda #CALL_UPDATE_STATUS
    jsr CallFromBank15
    lda BlockBuffer
    and #STATUS_ONLINE
    beq Offline
    rts

    Offline:
    lda #ERROR_OFFLINE
    bne Fail                        ; always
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
    .assert * = BankTable + (CALL_MAKE_PRO_DOS_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word MakeProDosEntry
    .assert * = BankTable + (CALL_FINISH_DRIVER_MAP >> 4) * 2, "The calls look elsewhere."
    .word FinishDriverMap
    .assert * = BankTable + (CALL_MAKE_MAP_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word MakeMapEntry
    .assert * = BankTable + (CALL_FAST_RECEIVE_PAGES >> 4) * 2, "The calls look elsewhere."
    .word FastReceivePages
    .assert * = BankTable + (CALL_SHOW_BOOT_ERROR >> 4) * 2, "The calls look elsewhere."
    .word ShowBootError
    .assert * = BankTable + (CALL_THROW_DATA_AWAY >> 4) * 2, "The calls look elsewhere."
    .word ThrowDataAway
    .assert * = BankTable + (CALL_GIVE_NEW_STATUS >> 4) * 2, "The calls look elsewhere."
    .word GiveNewStatus
    .assert * = BankTable + (CALL_GIVE_NEW_INFORMATION >> 4) * 2, "The calls look elsewhere."
    .word GiveNewInformation
    .assert * = BankTable + (CALL_END_LEFT_COMMAND >> 4) * 2, "The calls look elsewhere."
    .word EndLeftCommand
    .assert * = BankTable + (CALL_END_LEFT_MESSAGE >> 4) * 2, "The calls look elsewhere."
    .word EndLeftMessage
    .assert * = BankTable + (CALL_CLEAR_BUS >> 4) * 2, "The calls look elsewhere."
    .word ClearBus
    .assert * = BankTable + (CALL_CHECK_ONLINE >> 4) * 2, "The calls look elsewhere."
    .word CheckOnline

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $D7, 0, 0, 0
