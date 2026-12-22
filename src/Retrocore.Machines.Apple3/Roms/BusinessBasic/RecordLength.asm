; retrocore: style=strict
; Reading a record length.

.scope Files continued

;; Reads an optional record length after a comma into <SosCalls::NewFileAuxType>, <DEFAULT_RECORD_LENGTH> when there is
;; none.
;; Errors: an illegal quantity below <MINIMUM_RECORD_LENGTH> or above 32767
;; See: <Statements::Create>
;; Also: GRECLN (BB13)
.proc TakeRecordLength
    lda #<DEFAULT_RECORD_LENGTH
    sta SosCalls::NewFileAuxType
    lda #>DEFAULT_RECORD_LENGTH
    sta SosCalls::NewFileAuxType+1
    jsr GetCurrentCharacter
    beq Done
    jsr CheckComma
    jsr EvaluateNumber
    jsr FacToNonnegativeInteger
    ldx FacMantissa4
    lda FacMantissa3
    bmi BadLength
    bne Store
    cpx #MINIMUM_RECORD_LENGTH
    bcs Store

    ;; Ends the statement with an illegal quantity error.
    ;; Also: BUMSIZ (BB13)
    BadLength:
    jmp IllegalQuantityError

    ;; Keeps the record length.
    ;; Also: GRC2 (BB13)
    Store:
    sta SosCalls::NewFileAuxType+1
    stx SosCalls::NewFileAuxType

    ;; Returns.
    ;; Also: GRCRTS (BB13)
    Done:
    rts
.endproc

.endscope
