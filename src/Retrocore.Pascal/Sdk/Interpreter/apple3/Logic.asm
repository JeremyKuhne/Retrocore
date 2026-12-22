; retrocore: style=strict
;; Logical operations: <LAND at Pcodes::LogicalAnd>, <LOR at Pcodes::LogicalOr> and <LNOT at Pcodes::LogicalNot>, on
;; whole words.

; Pcodes: LogicalAnd, LogicalOr and LogicalNot.
.scope Pcodes continued

;; <LAND at Pcodes::LogicalAnd>: pops two words and pushes their bitwise AND.
;; Also: AND (UCSD20), LAND (A3PTRM)
.proc LogicalAnd
.if VERSION >= 120
    ; AND the top word into the next where it is, and drop it.
    tsx
    lda Stack+3,x
    and Stack+1,x
    sta Stack+3,x
    lda Stack+4,x
    and Stack+2,x
    sta Stack+4,x
    inx
    inx
    txs
.else

    ;; The top word.
    Operand = Pointer

    ; Pop the top word.
    pla
    sta Operand
    pla
    sta Operand+1

    ; AND the next word with it, high byte first, and push the result in its place.
    pla
    tax
    pla
    and Operand+1
    pha
    txa
    and Operand
    pha
.endif
    jmp Fetch::Skip1
.endproc

;; <LOR at Pcodes::LogicalOr>: pops two words and pushes their bitwise OR.
;; Also: LOR (A3PTRM)
.proc LogicalOr
.if VERSION >= 120
    ; OR the top word into the next where it is, and drop it.
    tsx
    lda Stack+3,x
    ora Stack+1,x
    sta Stack+3,x
    lda Stack+4,x
    ora Stack+2,x
    sta Stack+4,x
    inx
    inx
    txs
.else

    ;; The top word.
    Operand = Pointer

    ; Pop the top word.
    pla
    sta Operand
    pla
    sta Operand+1

    ; OR the next word with it, high byte first, and push the result in its place.
    pla
    tax
    pla
    ora Operand+1
    pha
    txa
    ora Operand
    pha
.endif
    jmp Fetch::Skip1
.endproc

;; <LNOT at Pcodes::LogicalNot>: pops a word and pushes its bitwise complement.
;; Also: LNOT (A3PTRM), NOT (UCSD20)
.proc LogicalNot
    ; Complement both bytes.
    pla
    tax
    pla
    eor #$FF
    pha
    txa
    eor #$FF
    pha
    jmp Fetch::Skip1
.endproc
.endscope
