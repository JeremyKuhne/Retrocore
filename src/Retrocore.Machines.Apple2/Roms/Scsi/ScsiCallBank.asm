; retrocore: style=strict
;; THE SCSI CARD'S FIRMWARE: THE END OF EVERY BANK
;;
;; <CallBank>, which every bank has at the same address, so that the code goes on where it was when the bank changes
;; under it. The bank that includes this has its table of routines, `BankTable`, before it.

.assert * <= $CFCC, "CallBank is at $CFCC in every bank."
    .res $CFCC - *, $EA

;; Calls a routine in another bank, and comes back to the caller's.
;; In: A = the routine, a `CALL_` value: its bank in the lower half, its place in that bank's table in the upper;
;;   X = the caller's bank; Y = <SlotOffset>
;; Out: carry = clear, but as the routine left it for a caller in bank 3
.proc CallBank
    stx CallingBank
    tax
    lda CallingBank
    pha
    txa
    pha

    ; From here on the code is the other bank's.
    and #$0F
    sta BankLatch,y

    ; Four places down for the number, and one up for two bytes each.
    pla
    and #$F0
    clc
    ror
    ror
    ror
    tax
    lda a:BankTable,x
    sta JumpVector
    inx
    lda a:BankTable,x
    sta JumpVector+1
    jsr CallRoutine

    ; Back to the caller's bank.
    pla
    and #$0F
    sta BankLatch,y

    ; This is the caller's copy again, and bank 3's lacks the CLC.
.ifndef KEEPS_CARRY
    clc
.endif
    rts
.endproc

;; Jumps to the routine in <JumpVector>.
.proc CallRoutine
    jmp (JumpVector)
.endproc
