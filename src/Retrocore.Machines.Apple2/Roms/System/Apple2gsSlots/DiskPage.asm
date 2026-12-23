; retrocore: style=strict
;; Slot 6's ROM page ($C600-$C6FF): the start from a 5.25-inch disk.
;;
;; It is the 16-sector Disk II's ROM, Boot16.asm, with its first part in bank $FF, to make place for a limit on its
;; searches: when it finds no sector, it gives up. DOS 3.3 and ProDOS call its <DiskSlot::ReadField::ReadSector> at
;; $C65C.
.scope DiskSlot

;; Starts from the disk, for `PR#6` and the start of the machine. Its operands are the signature of a disk: $20, $00 and
;; $03 at $C601, $C603 and $C605.
;;
;; At $C600.
.proc Start
    .assert * = $C600, "Start must stay at $C600."
    ldx #$20
    ldy #$00
    stz SearchesLeft
    ; Its operand completes a Disk II's signature.
    stz Scratch

    ; The direct page register is 0, and the data bank is this one.
    phy
    phy
    pld
    phk
    plb
    lda #DISK_SLOT_PAGE
    sta ExpansionRomSlot
    sep #%00110000
    php
    pla
    sta StartStatus
    sei
    jsl StartDisk525
    ldx #DISK_SWITCHES
    bcs NoDisk
    ; Falls into Search.
.endproc

;; Looks for the sector <Sector> from the start, with all the searches left. Interrupts are off from here on.
.proc Search
    stz SearchesLeft
    sei
    ; Falls into SearchAgain.
.endproc

;; Looks for the sector's address field, and takes one search off the count: after 255 nibbles that start no field, and
;; also after a field that is another sector's or has an error.
;; Entry:
;;   CountSearch = looks for the field that the carry on the stack says: clear for the address field, set for the data
;;     field
;;   NextField = does so for the carry
.proc SearchAgain
    clc
    php

    CountSearch:
    plp

    NextField:
    ldx SlotTimes16
    dec SearchesLeft
    bne ReadField
    ; Falls into NoDisk.
.endproc

;; Turns the motor off and says that no disk starts: it goes on to the next slot when the start of the machine looks at
;; one after another, and to `BASIC` otherwise.
.proc NoDisk
    lda MotorOff,x
    jsl ShowNoDisk
    jsr RestoreInterrupts
    lda LOC1
    cmp ExpansionRomSlot
    bne ToBasic
    jmp StartNextSlot

    ;; It was `PR#6`.
    ToBasic:
    jmp BasicColdStart
.endproc

;; Has bank $00's screens copied to the slow memory again, and lets interrupts as they were at the start.
;; Out: A = <Sector>
.proc RestoreMachine
    stz ShadowRegister
    ; Falls into RestoreInterrupts.
.endproc

;; Lets interrupts, if they were at the start.
;; Out: A = <Sector>
.proc RestoreInterrupts
    lda StartStatus
    and #STATUS_NO_INTERRUPTS
    bne Done
    cli

    ;; Has the sector for the boot sector, as the Disk II's ROM does.
    Done:
    lda Sector
    rts

    ; Unused.
    .byte 0, 0, 0
.endproc

;; Looks for a field's prologue, as the Disk II's ROM does, counting the nibbles that do not start one, and reads the
;; field.
;; In: carry = clear for the address field, set for the data field
;; In: X = <SlotTimes16>
.proc ReadField
    php

    ;; Counts a nibble that is not a prologue's first.
    CountNibble:
    dey
    bne WaitD5
    beq SearchAgain::CountSearch

    ;; DOS 3.3 and ProDOS come here to read the sector <Sector> to <BufferPointer>. X comes from <SlotTimes16>.
    ;;
    ;; At $C65C.
    ReadSector:
    .assert * = $C65C, "ReadSector must stay at $C65C."
    bra Search

    ;; Waits for a D5.
    WaitD5:
    lda DataLatch,x
    bpl WaitD5

    ;; Checks for the D5 that starts a prologue.
    CheckD5:
    eor #PROLOGUE_FIRST
    bne CountNibble

    ;; Waits for the AA after it.
    WaitAA:
    lda DataLatch,x
    bpl WaitAA
    cmp #PROLOGUE_SECOND
    bne CheckD5
    nop

    ;; Waits for the mark that says which field this is.
    WaitMark:
    lda DataLatch,x
    bpl WaitMark
    cmp #ADDRESS_MARK
    beq AddressField
    plp
    bcc SearchAgain
    eor #DATA_MARK
    beq DataField

    ;; Starts again.
    Again:
    bne SearchAgain

    ;; Reads the volume, the track and the sector, each in two nibbles.
    AddressField:
    ldy #$03

    ;; Keeps the byte just read, so that the track is left in <FoundTrack>.
    NextFieldByte:
    sta FoundTrack

    ;; Waits for a byte's first nibble, its odd bits.
    WaitOdd:
    lda DataLatch,x
    bpl WaitOdd
    rol a
    sta Scratch

    ;; Waits for its second nibble, its even bits, and combines them.
    WaitEven:
    lda DataLatch,x
    bpl WaitEven
    and Scratch
    dey
    bne NextFieldByte
    plp
    cmp Sector
    bne SearchAgain
    lda FoundTrack
    cmp Track

    ;; Starts again after a sector of another track, or a wrong checksum.
    WrongTrack:
    bne SearchAgain
    ; Always: the compare set the carry, so the data field is next.
    bcs SearchAgain::NextField

    ;; Reads the data field: the low bits of the bytes, backwards, then their other bits, then the checksum.
    DataField:
    ldy #LOW_BITS_SIZE

    ;; Keeps the count of low-bits values left.
    LowBitsLoop:
    sty Scratch

    ;; Waits for the next low-bits nibble.
    WaitLow:
    ldy DataLatch,x
    bpl WaitLow
    eor ReadTranslate,y
    ldy Scratch
    dey
    sta LowBits,y
    bne LowBitsLoop

    ;; Keeps the index of the next byte.
    HighBitsLoop:
    sty Scratch

    ;; Waits for the next high-bits nibble.
    WaitHigh:
    ldy DataLatch,x
    bpl WaitHigh
    eor ReadTranslate,y
    ldy Scratch
    sta (BufferPointer),y
    iny
    bne HighBitsLoop

    ;; Waits for the checksum, which makes the running value 0.
    WaitChecksum:
    ldy DataLatch,x
    bpl WaitChecksum
    eor ReadTranslate,y

    ;; Starts again after a wrong checksum, or goes on to the next sector.
    ReadNext:
    bne WrongTrack
    ldy #$00

    ;; Starts again at the last of the low-bits values.
    RestartLowBits:
    ldx #LOW_BITS_SIZE

    ;; Puts the next byte's two low bits back.
    NextLowBits:
    dex
    bmi RestartLowBits
    lda (BufferPointer),y
    lsr LowBits,x
    rol a
    lsr LowBits,x
    rol a
    sta (BufferPointer),y
    iny
    bne NextLowBits

    ; Reads the sectors that the boot sector's first byte asks for, then runs it. X is never 0, so ReadNext's
    ; branch, and the one it goes to, start another search.
    inc BufferPointer + 1
    inc Sector
    lda Sector
    cmp BootSector
    ldx BootSlotTimes16
    bcc ReadNext
    jsr RestoreMachine
    jmp BootSector + 1

    ; ProDOS reads $00 at $C6FF as 16 sectors.
    .byte $00, $00
.endproc

.endscope
