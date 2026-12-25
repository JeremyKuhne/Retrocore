; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 13: DEVICE INFORMATION, AND THE FAST BLOCK LOOP
;;
;; Makes the device information block of a volume from what INQUIRY tells, and takes a block with a loop that runs on
;; the stack.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 13

.org $CC00

;; Fills the volume's entry in <DeviceTable>: its size, and from INQUIRY's answer its name, type and status.
;; In: EntryPointer = the entry
.proc MakeEntry
    lda #VOLUME_IN_USE
    ldy #0
    sty Counter
    sta (EntryPointer),y
    iny
    iny
    jsr PutSize
    jsr InquireForEntry
    jsr PutStatus
    jsr FindName

    ; The name is up to 16 letters, digits and signs of the maker's and the product's names and the first of the
    ; revision, without the spaces.
    lda #0
    sta Counter

    NextCharacter:
    lda BlockBuffer,x
    cmp #' '
    bmi Skip
    beq Skip
    cmp #'z'
    bpl Skip
    sta (EntryPointer),y
    iny
    inc Counter

    Skip:
    inx
    cpx #33
    bpl NameDone
    lda Counter
    cmp #NAME_SIZE
    beq NameDone
    bmi NextCharacter
    beq NameDone

    NameDone:
    tya
    pha
    ldy #DeviceEntry::NAME_LENGTH
    lda Counter
    sta (EntryPointer),y
    pla
    tay

    ; Fill the name up with spaces.
    lda #NAME_SIZE
    sec
    sbc Counter
    sta Counter
    beq NameFull
    bmi NameFull
    lda #' '

    PadName:
    sta (EntryPointer),y
    iny
    dec Counter
    bne PadName

    NameFull:
    jsr PutType
    ldx #1

    CopyVersion:
    iny
    lda a:Version,x
    sta (EntryPointer),y
    dex
    bpl CopyVersion
    ldy SlotOffset
    rts
.endproc

;; Puts the volume's size in the entry, low byte first, in four bytes.
;; In: Y = the place in the entry
;; Out: Y = the place behind it
.proc PutSize
    ldx #2

    CopyByte:
    lda VolumeSize,x
    sta (EntryPointer),y
    iny
    dex
    bpl CopyByte
    lda #0
    sta (EntryPointer),y
    iny
    rts
.endproc

;; Puts the status byte for the device's kind in the entry.
;; In: BlockBuffer = INQUIRY's answer; Y = the place in the entry
.proc PutStatus
    iny
    tya
    pha
    ldx #0
    lda BlockBuffer,x
    beq Disk
    cmp #1
    beq Tape
    cmp #2
    beq Printer
    cmp #4
    beq WriteOnce
    cmp #5
    beq CdRom
    cmp #6
    beq Scanner
    cmp #$10
    beq Disk
    bne Unknown

    Disk:
    lda #KIND_DISK

    Store:
    sta DeviceKind
    ldy #DeviceEntry::STATUS
    sta (EntryPointer),y
    pla
    tay
    rts

    Tape:
    lda #KIND_TAPE
    bne Store                       ; always

    Printer:
    lda #KIND_PRINTER
    bne Store                       ; always

    WriteOnce:
    lda #KIND_WRITE_ONCE
    bne Store                       ; always

    CdRom:
    lda #KIND_CD_ROM
    bne Store                       ; always

    Scanner:
    lda #KIND_SCANNER
    bne Store                       ; always

    Unknown:
    lda #0
    beq Store                       ; always
.endproc

;; Puts SmartPort's device type and subtype in the entry.
;; In: Y = the place in the entry
.proc PutType
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne NotCdRom

    ; A CD-ROM drive.
    lda #DEVICE_CD_ROM
    bne Store                       ; always

    NotCdRom:
    cmp #KIND_DISK
    bne NotDisk

    ; A disk that can be taken from its drive gets a tape drive's type, which `CheckProtected` knows it by, and
    ; more time.
    lda BlockBuffer+1
    and #INQUIRY_REMOVABLE
    bne Removable
    lda #DEVICE_HARD_DISK
    bne Store                       ; always

    Removable:
    tya
    pha
    lda EntryPointer
    sta SavedEntry
    lda EntryPointer+1
    sta SavedEntry+1
    lda #CALL_RELOAD_UNIT
    jsr CallFromBank13
    lda #LONG_TIMEOUT
    ldy #VolumeEntry::TIMEOUT
    sta (EntryPointer),y
    lda SavedEntry
    sta EntryPointer
    lda SavedEntry+1
    sta EntryPointer+1
    pla
    tay
    lda #DEVICE_TAPE
    bne Store                       ; always

    NotDisk:
    cmp #KIND_TAPE
    bne NotTape
    lda #DEVICE_TAPE
    bne Store                       ; always

    NotTape:
    cmp #KIND_PRINTER
    bne NotPrinter
    lda #DEVICE_PRINTER
    bne Store                       ; always

    NotPrinter:
    cmp #KIND_SCANNER
    bne Other
    lda #DEVICE_SCANNER
    bne Store                       ; always

    Other:
    lda #DEVICE_SCSI

    Store:
    sta (EntryPointer),y

    ; The subtype: $C0 for a disk that can be changed, and $A0 for one that can't.
    lda BlockBuffer+1
    bpl Fixed
    lda #SUBTYPE_CHANGEABLE
    bne StoreSubtype                ; always

    Fixed:
    lda #SUBTYPE_FIXED

    StoreSubtype:
    iny
    sta (EntryPointer),y
    rts
.endproc

;; Goes to <Fail>.
;;
;; Nothing calls it.
.proc ToFail
    jmp Fail
.endproc

;; The version that the device information block gives.
Version:
    .byte 2, 0

;; Asks the device what it is.
;; Out: BlockBuffer = INQUIRY's answer
;; Keeps: Y
.proc InquireForEntry
    tya
    pha
    ldx #3

    KeepByte:
    lda BufferPointer,x
    sta SavedBuffer,x
    dex
    bpl KeepByte
    lda EntryPointer
    sta SavedDevicePointer
    lda EntryPointer+1
    sta SavedDevicePointer+1
    lda ParameterPointer
    sta SavedPointer
    lda ParameterPointer+1
    sta SavedPointer+1
    lda ParameterPointer+2
    sta SavedParametersHigh
    lda ParameterPointer+3
    sta SavedParametersHigh+1
    lda #0
    sta ParameterPointer
    lda #>BlockBuffer

    ; The parameter list for `Inquire` is in <BlockBuffer>, and has its own address as the buffer.
    sta ParameterPointer+1
    ldy #2
    lda ParameterPointer
    sta (ParameterPointer),y
    iny
    lda ParameterPointer+1
    sta (ParameterPointer),y
    iny
    lda #0
    sta ParameterPointer+2
    sta ParameterPointer+3
    sta (ParameterPointer),y
    iny
    sta (ParameterPointer),y
    lda #CALL_INQUIRE
    jsr CallFromBank13
    ldx #3

    RestoreByte:
    lda SavedBuffer,x
    sta BufferPointer,x
    dex
    bpl RestoreByte
    lda SavedDevicePointer
    sta EntryPointer
    lda SavedDevicePointer+1
    sta EntryPointer+1
    lda SavedPointer
    sta ParameterPointer
    lda SavedPointer+1
    sta ParameterPointer+1
    lda SavedParametersHigh
    sta ParameterPointer+2
    lda SavedParametersHigh+1
    sta ParameterPointer+3
    pla
    tay
    rts
.endproc

;; Resets the chip and fails.
;;
;; Nothing calls it.
.proc UnusedStop
    sta ResetChip,y
    lda #ERROR_IO
    jmp Fail
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank13
    ldy SlotOffset
    ldx #THIS_BANK
    jsr CallBank
    rts
.endproc

;; Finds where the name starts in INQUIRY's answer.
;; Out: X = the place of the word's first letter, or 0 if there is none; Counter = its length
;; Keeps: Y
.proc FindName
    tya
    pha

    ; The maker's name is at +8. What isn't a letter, a digit or a sign is passed over.
    ldx #0
    ldy #7

    NextCharacter:
    iny
    cpy #24
    beq NoName
    lda BlockBuffer,y
    cmp #' '
    bmi NextCharacter
    beq NextCharacter
    cmp #'z'
    beq WordStarts
    bpl NextCharacter

    WordStarts:
    tya
    pha

    InWord:
    inx
    iny

    ; Meant for Y, which has the place: it looks at the character, so a word doesn't end at +24.
    cmp #24
    beq WordEnds
    lda BlockBuffer,y
    cmp #' '
    beq WordEnds
    bpl InWord
    cmp #'z'
    bmi InWord
    beq InWord

    WordEnds:
    txa
    sta Counter
    pla
    tax
    pla
    tay
    rts

    NoName:
    txa
    sta Counter
    pla
    tay
    rts
.endproc

;; Loads the volume for a ProDOS status call, looks whether its disk is there, and gives 65,535 blocks for a larger
;; volume.
.proc CheckForProDos
    lda #CALL_PREPARE_UNIT
    jsr CallFromBank13
    lda #CALL_CHECK_ONLINE
    jsr CallFromBank13
    lda VolumeSize
    beq Done
    lda #$FF
    sta VolumeSize+1
    sta VolumeSize+2

    Done:
    rts
.endproc

;; Takes a block as fast as the IIgs goes.
;;
;; The loop runs on the stack: the IIgs slows down for the slots' space, where the card's ROM is, but not for its own
;; memory. With less than $60 bytes of stack left, it takes the block the slow way.
.proc FastTransferBlock
    tsx
    stx SavedTransferStack
    ldy #0
    txa
    cmp #$60
    bcs HasRoom
    lda #CALL_RECEIVE_BLOCK_FOR_CALL
    jsr CallFromBank13
    jmp ResetAfterLoop

    HasRoom:
    ; Below the stack pointer, with room to spare, copy the loop. Its store has a four-byte pointer if the call
    ; has.
    sbc #$22
    tax
    stx EntryPointer
    dex
    dex
    txs
    inx
    inx
    lda CommandBlock

    CopyByte:
    lda a:StackLoop,y
    sta Stack,x
    inx
    iny
    cpy #8
    bne CopyNext
    jsr NeedsLongPointer
    bcs CopyNext
    lda #STORE_LONG_OPCODE          ; `sta [BufferPointer],y`
    sta Stack,x
    inx
    iny

    CopyNext:
    cpy #30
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
    jsr NeedsLongPointer
    bcs RestoreStack
    sec
    xce

    RestoreStack:
    ldx SavedTransferStack
    txs
    lda SavedSpeed
    sta GsSpeedRegister
    ; Falls into ResetAfterLoop.
.endproc

;; Resets the chip after a transfer.
;; Keeps: X
.proc ResetAfterLoop
    lda #0
    ldy SlotOffset
    sta ResetChip,y
    sta ChipMode,y
    rts
.endproc

;; The loop that <FastTransferBlock> puts on the stack.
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

;; The loop's second part, which throws away what a disk with larger blocks still gives.
.proc StackDrain
    lda DmaRequest,x
    bpl ToWait
    lda DmaData,x
    clc
    bcc StackDrain                  ; always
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

;; Goes on with the second page, or after it with <StackDrain>.
.proc NextPage
    dec TimerMiddle
    beq BlockDone
    inc BufferPointer+1
    bne GoOn
    inc BufferPointer+2

    GoOn:
    jmp (EntryPointer)

    BlockDone:
    lda #$13
    clc
    adc EntryPointer
    sta EntryPointer
    jmp (EntryPointer)
.endproc

;; Ends the loop with an error.
.proc LoopTimedOut
    lda #ERROR_IO
    sta ErrorCode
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
    beq No
    lda BusStatus,y
    and #BUS_REQUEST
    beq CountDown
    clc
    rts
.endproc

;; The end of the tests here.
;; Out: carry = set
;; Keeps: X, Y
.proc No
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
    jsr NeedsLongPointer
    bcs No
    jmp GoNative
.endproc

;; Goes back to emulation mode if the call needs a four-byte pointer.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc LeaveNative
    jsr NeedsLongPointer
    bcs No
    jmp GoEmulation
.endproc

;; Gets whether the buffer's address has a bank: in an extended call on a IIgs.
;; Out: carry = clear if it does
;; Keeps: X, Y
.proc NeedsLongPointer
    lda CallKind
    and #CALL_EXTENDED
    beq No
    lda IsGs
    cmp #1
    bne No
    clc
    rts
.endproc

;; Sets <TransferMode> for blocks, after a transfer by hand.
;; Keeps: X, Y
.proc RestoreTransferMode
    lda TransferMode
    cmp #TRANSFER_BY_HAND
    bne Done
    lda IsGs
    cmp #1
    bne NotGs
    sta TransferMode
    jmp Done

    NotGs:
    lda #TRANSFER_BLOCK
    sta TransferMode

    Done:
    rts
.endproc

;; Keeps <TransferMode>, has the data move by hand, and points to bank 0 for <BlockBuffer>.
;; Keeps: X, Y
.proc SetByHand
    lda #$FF
    sta UnusedFlag
    lda TransferMode
    sta Counter
    lda #TRANSFER_BY_HAND
    sta TransferMode
    lda BufferPointer+2
    sta SavedBufferBank
    lda #0
    sta BufferPointer+2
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

.assert * = $CF62, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_MAKE_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word MakeEntry
    .assert * = BankTable + (CALL_CHECK_FOR_PRO_DOS >> 4) * 2, "The calls look elsewhere."
    .word CheckForProDos
    .assert * = BankTable + (CALL_FAST_TRANSFER_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word FastTransferBlock
    .assert * = BankTable + (CALL_RESTORE_TRANSFER_MODE >> 4) * 2, "The calls look elsewhere."
    .word RestoreTransferMode
    .assert * = BankTable + (CALL_INQUIRE_FOR_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word InquireForEntry
    .assert * = BankTable + (CALL_SET_BY_HAND >> 4) * 2, "The calls look elsewhere."
    .word SetByHand

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte 0, 0, 0, 0
