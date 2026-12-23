; retrocore: style=strict
;; ROM 03's calls for the speed and the slots, $78D3-$795B. Vectors in bank $E1 go to them, for the calls that GS/OS
;; has in bank $01.

;; Sets the system's speed for <SetSystemSpeedVector>, GS/OS's SET_SYS_SPEED, and gives the one of before.
;; In: A = the speed, 16 bits: 0 for normal, 1 for fast, 2 for an accelerator card's and 3 for no change
;; Out: A = the speed of before, 0 or 1, 16 bits
.proc SetSystemSpeed
    .a16
    and #%00000011
    sep #%00100000
    .a8
    tay

    ; The fast bit, as 0 or 1.
    lda l:SpeedRegister
    and #SPEED_FAST
    clc
    rol a
    rol a
    tax
    tya
    beq Normal
    cmp #1
    beq Fast
    cmp #3
    beq Done
    dec a

    ;; Sets the fast bit, for 2 too.
    Fast:
    lda #SPEED_FAST
    ora l:SpeedRegister
    sta l:SpeedRegister
    bra Done

    ;; Clears it, and the register's low bits with it.
    Normal:
    lda l:SpeedRegister
    and #%01110000
    sta l:SpeedRegister

    ;; Gives the speed of before.
    Done:
    txa
    rep #%00100000
    .a16
    and #%00000011
    rtl
    .a8
.endproc

;; Selects a slot's built-in port or its card for <SlotArbiterVector>, GS/OS's DYN_SLOT_ARBITER (technical note IIgs
;; 69), or sets them all.
;;
;; A slot is not switched: the call only tells whether what is asked for is in use. Slot 3's comes from
;; <SlotC3RomState>, and slot 0 is never in use.
;;
;; To set them all, X has a bit for each port in its low byte, and one for each card in its high byte. This does not
;; change them, either: it gives those in use.
;; In: A = the slot in bits 0-2, bit 3 set for its card, and bits 8 and 9 set to set them all, X, 16-bit registers
;; Out: A = 0, or <SLOT_NOT_AVAILABLE>, carry = set for that one, X = a bit for each port and card in use
.proc ArbitrateSlots
    .a16
    phb
    clc
    tay
    and #%0000001100000000
    bne GetSlots
    tya
    sep #%00110000
    .a8
    .i8
    tax
    and #%00000111
    beq NotAvailable
    cmp #3
    beq Slot3
    tay

    ; The slot's bit goes to the carry.
    lda l:SlotRomSelect

    ;; Moves the next one.
    NextBit:
    ror a
    dey
    bpl NextBit

    ;; The carry is set for a card.
    CheckKind:
    txa
    and #%00001000
    bcs HasCard
    bne NotAvailable

    ;; It is there.
    Available:
    clc
    bra GetSlots

    ;; The slot has a card.
    HasCard:
    bne Available

    ;; It is not.
    NotAvailable:
    sec

    ;; Gets the slots in use: cards from the register, and ports the other way round.
    GetSlots:
    sep #%00100000
    php
    lda l:SlotRomSelect
    pha
    xba
    pla
    plp
    rep #%00110000
    .a16
    .i16
    eor #%0000000011111111
    and #%1111111011111110
    tax
    lda #0
    bcc Done
    lda #SLOT_NOT_AVAILABLE

    ;; Returns.
    Done:
    plb
    rtl
    .a8
    .i8

    ;; Slot 3 has a switch of its own.
    Slot3:
    lda l:SlotC3RomState
    rol a
    bra CheckKind
.endproc

;; What <OtherHook> and <InterruptEndHook> start as: does nothing.
.proc NoHook
    rtl
.endproc
