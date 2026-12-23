; retrocore: style=strict
;; ROM 03's call that stops a lookup.

;; NBPKill, call $46: stops a lookup of names before its end, with <ERROR_LOOKUP_CANCELLED>.
;; In: CallList = the list, with the address of the lookup's list at <LookupToCancel>
;; Out: A = 16 bits wide
.proc CancelLookup
    ldy #LookupToCancel
    lda [CallList],y
    cmp LookupList
    bne NotLooking
    iny
    iny
    lda [CallList],y
    cmp LookupList + 2
    beq StopIt

    ;; It is not the lookup that is on its way.
    NotLooking:
    lda #ERROR_NOT_LOOKING
    bra Finish

    ;; Stops the timer. Its routine ends the lookup.
    StopIt:
    lda LookupTimer
    beq Good
    pei (CallList)
    pei (CallList + 2)
    lda #CALL_CANCEL_TIMER << 8
    sta LookupTimer
    ldx #LookupTimer
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork
    pla
    sta CallList + 2
    pla
    sta CallList

    ;; No error.
    Good:
    lda #0

    ;; Sets the result.
    Finish:
    ldy #ListResult
    sta [CallList],y
    rtl
.endproc
