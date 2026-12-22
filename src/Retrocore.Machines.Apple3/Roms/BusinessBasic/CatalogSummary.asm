; retrocore: style=strict
; `CATALOG`'s numbers and its summary line's words.

.scope Directory continued

;; Writes a 16-bit number into <CatalogBuffer>, from column X.
;; In: A = the high byte, Y = the low byte, X = the column
;; Out: X = the column after it
;; Uses: A, Y
;; Also: DONUM (BB13)
.proc WriteNumber
    stx SavedX
    jsr ReturnSignedWord
    jsr Float::FormatFac
    ldy #0
    ldx SavedX

    ;; Copies the next digit.
    ;; Also: DONUM2 (BB13)
    CopyDigit:
    lda NumberBuffer,Y
    beq Done
    sta CatalogBuffer,X
    iny
    inx
    bne CopyDigit                           ; always

    ;; Returns.
    ;; Also: DONUMR (BB13)
    Done:
    rts
.endproc

;; The summary line's words; <SummaryLine> puts the numbers after them.
;; Also: SMMSG (BB13)
Summary:
    .byte "BLOCKS FREE:       BLOCKS USED:       TOTAL BLOCKS:      "

;; The length of <Summary>.
;; Also: SUMML (BB13)
SUMMARY_LENGTH = *-Summary

.endscope
