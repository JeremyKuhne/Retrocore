; retrocore: style=strict
;; The end of the IIc's firmware, $CF86-$CFFF: the 128K routines of port 3's page, which copy memory between main and
;; auxiliary RAM and jump from one to the other.

;; The address <JumpMainAux> jumps to.
;; See: <TransferAddressHigh>
TransferAddress = $03ED

;; The high byte of <TransferAddress>.
TransferAddressHigh = $03EE

;; Copies memory between main and auxiliary RAM, for <Port3::AuxMove>, and restores the switches that pick the RAM
;; that reads and writes reach.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVEAUX (IICREF84)
.proc CopyMainAux
    pha
    lda AuxReadState
    pha
    lda AuxWriteState
    pha
    bcc ToMain
    sta AuxReadOff
    sta AuxWriteOn
    bcs Next

    ;; Also: MOVEC2M (IICREF84)
    ToMain:
    sta AuxWriteOff
    sta AuxReadOn

    ;; Also: MOVELOOP (IICREF84), MOVESTRT (IICREF84)
    Next:
    lda (Address1)
    sta (Address4)
    inc Address4
    bne Compare
    inc Address4High

    ;; Also: NEXTA1 (IICREF84)
    Compare:
    lda Address1
    cmp Address2
    lda Address1High
    sbc Address2High
    inc Address1
    bne CheckLast
    inc Address1High

    ;; Also: CO1 (IICREF84)
    CheckLast:
    bcc Next

    ; Back to the memory the caller had.
    sta AuxWriteOff
    pla
    bpl RestoreReads
    sta AuxWriteOn

    ;; Also: C03 (IICREF84)
    RestoreReads:
    sta AuxReadOff
    pla
    bpl Done
    sta AuxReadOn

    ;; Also: MOVERET (IICREF84)
    Done:
    pla
    rts
.endproc

;; Jumps to <TransferAddress> in main or auxiliary memory, for <Port3::AuxTransfer>. The address is read from the
;; memory that was read before, waits on the stack, and is stored where the program that runs next sees it.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
;; Also: XFER (IICREF84)
.proc JumpMainAux
    pha
    lda TransferAddress
    pha
    lda TransferAddressHigh
    pha
    bcc ToMain
    sta AuxReadOn
    sta AuxWriteOn
    bcs StoreAddress

    ;; Also: XFERC2M (IICREF84)
    ToMain:
    sta AuxReadOff
    sta AuxWriteOff

    ;; Also: XFERZP (IICREF84)
    StoreAddress:
    pla
    sta TransferAddressHigh
    pla
    sta TransferAddress
    pla
    bvs ToAuxiliaryZeroPage
    sta AuxZeroPageOff
    bvc Jump

    ;; Also: XFERAZP (IICREF84)
    ToAuxiliaryZeroPage:
    sta AuxZeroPageOn

    ;; Also: JMPDEST (IICREF84)
    Jump:
    jmp (TransferAddress)
.endproc

    ; Unused, up to the last byte. In an interface card's expansion ROM any access to $CFFF turns the ROM off, so
    ; nothing can use what is there.
    .res $CFFF - *
    .byte $67
