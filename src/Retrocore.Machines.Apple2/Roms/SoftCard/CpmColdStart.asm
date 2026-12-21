; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the cold start ($1000-$11FF)
;;
;; Runs once, on the 6502, when the boot sector has read the loader. It looks for the SoftCard by putting a small Z80
;; program at $1000, the Z80's address 0, and writing to every slot: only the SoftCard's makes a processor run it. On
;; the way it notes what card each slot has, which the BIOS uses to pick its drivers (SOFTCARD80, pages 2-26 and 2-27).
;; Then it reads CP/M, puts a jump to the BIOS's cold boot at the Z80's address 0 and hands over.
;;
;; The Z80's program overwrites the first 14 bytes of the cold start, which have run by then.

; Cpm: the cold start.
.scope Cpm continued

;; Starts CP/M: finds the cards, loads the system and gives the Z80 the bus. The boot sector jumps here with
;; X = slot * 16.
;;
;; It must have started from slot 6, as the disk driver's requests are for that slot; otherwise it says so and enters
;; the Monitor.
;; In: X = the boot slot * 16
.proc ColdStart

    ;; The slot CP/M starts from.
    BOOT_SLOT = 6

    ;; The slot page being looked at, as a pointer to its ROM (2 bytes): $Cn00.
    SlotRom = Address1

    ;; $FF until the Z80 clears it, by <ProbeProgram>; then 1.
    CardFound = Address2

    ;; The first checksum of the slot's ROM (2 bytes), to compare with the second.
    FirstSum = Address3

    ;; What turns a slot's page, $Cn, into the Z80's page for the same address, $En.
    IO_OFFSET = $20

    ;; The first byte of a Z80 `JP`.
    Z80_JUMP = $C3

    ;; The card type table, indexed by the slot's page: $C1 reaches slot 1's type in <CardTypes>.
    TypeOfSlotPage = CardTypes - $C1

    ;; The highest slot's page, $C7, where the search starts.
    LAST_SLOT_PAGE = $C7

    ;; The page below slot 1's, $C0, where the search ends.
    IO_PAGE = $C0

    ; The Monitor's ROM in place, the language card's RAM open to writes; the drives at rest.
    lda LanguageCardRomWriteBank2
    lda LanguageCardRomWriteBank2
    jsr SlotNumber
    pha
    sta MotorOff,x
    lda #0
    sta Drive1HalfTracks,y          ; the ROM left the head on track 0
    sta Drive2HalfTracks,y
    jsr InitDisplay
    jsr SetScreen
    jsr SetKeyboard
    pla
    ldx #$FF
    txs
    cmp #BOOT_SLOT
    beq RightSlot

    ; Another slot: says so and gives up.
    ldy #0

    ;; Prints the next character of <WrongSlotText>.
    WrongSlot:
    lda WrongSlotText,y
    beq GiveUp
    jsr CharacterOut
    iny
    bne WrongSlot

    ;; Enters the Monitor.
    GiveUp:
    jmp EnterMonitor

    ;; Slot 6: puts the Z80's program at its address 0 and the I/O Configuration Block where it stays.
    RightSlot:
    ldy #PROBE_SIZE

    ;; Copies the Z80's program, from its end down.
    CopyProbe:
    lda ProbeProgram - 1,y
    sta APPLE_OFFSET - 1,y
    dey
    bne CopyProbe

    ;; Copies the block's first page.
    CopyFirstPage:
    lda Configuration::Image,y
    sta InputBuffer,y
    dey
    bne CopyFirstPage
    ldy #<Request + $11

    ;; Copies the second, up to and with $03F0, from its end down. The 6502's vectors come later.
    CopySecondPage:
    lda Configuration::Image + $FF,y
    sta InputBuffer + $FF,y
    dey
    bne CopySecondPage

    ; The search, from slot 7 down.
    sty DiskCount
    sty SlotRom
    dey
    sty CardFound                   ; $FF: not found
    ldy #LAST_SLOT_PAGE

    ;; Looks at the slot whose page is Y: is it the SoftCard?
    NextSlot:
    jsr WakeCard
    nop
    lda CardFound
    beq FoundCard

    ; Not the SoftCard. A card's ROM gives the same checksum twice; an empty slot reads as whatever was on the bus.
    jsr ChecksumRom
    sta FirstSum
    stx FirstSum + 1
    jsr ChecksumRom
    cpx #0
    beq NoRom
    cmp FirstSum
    bne NoRom
    cpx FirstSum + 1
    beq Identify
    bne NoRom                       ; always

    ;; The Z80 ran: this is the SoftCard. Sets the switch's address for both processors.
    FoundCard:
    inc CardFound                   ; 1: found, and the slots left are looked at as usual
    sty Configuration::SwitchCode::ToZ80 + 2
    lda #0
    sta Configuration::SwitchCode::ToZ80 + 1
    sta CardAddress
    tya
    clc
    adc #IO_OFFSET
    sta CardAddress + 1

    ;; No ROM, or the SoftCard, which has none: <CARD_NONE>.
    NoRom:
    ldx #CARD_NONE
    beq StoreType                   ; always

    ;; Compares two bytes of the ROM with each known card's.
    Identify:
    ldx #SIGNATURE_COUNT

    ;; Tries the card X, from the last down to 1.
    NextSignature:
    ldy #5
    lda (SlotRom),y
    cmp Signature5 - 1,x
    bne NotThisCard
    ldy #7
    lda (SlotRom),y
    cmp Signature7 - 1,x
    beq Identified

    ;; Tries the next card, until X is 0, for none of them.
    NotThisCard:
    dex
    bne NextSignature

    ;; Makes the CARD_ value: X + 1, and counts a disk controller.
    Identified:
    inx
    cpx #CARD_DISK
    bne StoreType
    inc DiskCount

    ;; Stores the slot's type, X, and goes on to the next slot down.
    StoreType:
    ldy SlotRom + 1
    txa
    sta TypeOfSlotPage,y
    dey
    cpy #IO_PAGE
    bne NextSlot
    asl DiskCount                   ; two drives to a controller

    ; Was there a SoftCard?
    lda CardFound
    cmp #1
    beq LoadCpm

    ; None: tries a write to $C085, and goes on if that makes a Z80 run. What card would answer there is not known; it
    ; leaves the switch's address as the disk has it.
    sty SlotRom + 1
    lda #$85
    sta SlotRom
    sta $C085
    lda CardFound
    beq LoadCpm
    ldy #0

    ;; Prints the next character of <NoCardText>.
    NoCard:
    lda NoCardText,y
    beq StopHere
    jsr CharacterOut
    iny
    bne NoCard

    ;; Enters the Monitor.
    StopHere:
    jmp EnterMonitor

    ;; Has the 6502's vectors go to the switch, puts a jump to the BIOS's cold boot at the Z80's address 0, and loads
    ;; CP/M.
    LoadCpm:
    ldy #$10

    ;; Copies the vectors in $03F0-$03FF, from the end down.
    CopyVectors:
    lda Configuration::Image + $01EF,y
    sta BreakVector - 1,y
    dey
    bne CopyVectors
    lda #Z80_JUMP
    sta APPLE_OFFSET
    lda #<BIOS_BASE
    sta APPLE_OFFSET + 1
    lda #>BIOS_BASE
    sta APPLE_OFFSET + 2
    jsr LoadSystem
    lda #LoadSystem::WARM_SECTORS
    sta SectorCount
    ldy #VECTORS_SIZE

    ;; Copies the 6502's hardware vectors into the language card, for when its RAM is in place, from the end down.
    CopyHardwareVectors:
    lda HardwareVectors - 1,y
    sta $FFFA - 1,y
    dey
    bne CopyHardwareVectors
    jmp Configuration::SwitchCode::SaveAndSwitch
.endproc

;; Adds up the 256 bytes of the slot's ROM.
;; In: ColdStart::SlotRom = the ROM's address
;; Out: A = the sum's low byte, X = its high byte, Y = 0
.proc ChecksumRom
    lda #0
    tax
    tay

    ;; Adds the next byte.
    Loop:
    clc
    adc (ColdStart::SlotRom),y
    bcc NoCarry
    inx

    ;; Counts the byte.
    NoCarry:
    iny
    bne Loop
    rts
.endproc

;; The 6502's NMI, RESET and IRQ vectors for the language card's RAM, all to the processor switch.
HardwareVectors:
    .word SwitchProcessor, SwitchProcessor, SwitchProcessor

;; The length of <HardwareVectors>.
VECTORS_SIZE = * - HardwareVectors

;; What the cold start prints when no SoftCard answers.
NoCardText:
    .byte $8D, $8D, $8D, $8D
    .hiascii "CAN'T FIND Z80 SOFTCARD"
    .byte $8D, $8D, $8D, 0

;; What the cold start prints when CP/M was booted from another slot.
WrongSlotText:
    .byte $8D, $8D, $8D, $8D
    .hiascii "MUST BOOT FROM SLOT SIX"
    .byte $8D, $8D, $8D, 0

;; The Z80's program that shows where the SoftCard is, run at its address 0.
;;
;; It clears <ColdStart::CardFound> and writes to the card's own switch, whose address it makes from the slot page in
;; <ColdStart::SlotRom>, which gives the 6502 the bus again. Each time the card is written to again it goes round.
ProbeProgram:
.cpu Z80
.logicalorg $0000
    xor a
    ld [$F000 + ColdStart::CardFound],a
    ld l,a
    ld a,[$F000 + ColdStart::SlotRom + 1]
    add a,ColdStart::IO_OFFSET
    ld h,a
    ld [hl],a
    jr $0000
.logicalorg
.cpu Mos6502

;; The length of <ProbeProgram>.
PROBE_SIZE = * - ProbeProgram

;; Byte 5 of each known card's ROM, for card types 2 and up: a Disk II controller's, a communications card's, a serial
;; card's and a parallel card's.
Signature5:
    .byte $03, $18, $38, $48

;; Byte 7 of each known card's ROM, in the same order.
Signature7:
    .byte $3C, $38, $18, $48

;; The cards known by their ROMs.
SIGNATURE_COUNT = Signature7 - Signature5

    .byte $FF

;; Writes to the slot whose page is Y, which gives the Z80 the bus when the SoftCard is there.
;;
;; The page is the high byte of the store's own operand, which it sets, as it does the pointer <ColdStart::SlotRom>'s.
;; In: Y = the slot's page, $C1-$C7
;; Keeps: A, X, Y
.proc WakeCard
    sty ColdStart::SlotRom + 1
    sty Store + 2

    ;; The store to the card.
    Store:
    sta $C000
    rts
.endproc

    .res $1200 - *, $FF

.endscope
