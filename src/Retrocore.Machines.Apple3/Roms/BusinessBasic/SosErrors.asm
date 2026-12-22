; retrocore: style=strict
; Turning SOS's errors into BASIC's.

; ---------------------------------------------------------------------------------------------------------------------
; Errors and positions
; ---------------------------------------------------------------------------------------------------------------------

;; Ends the statement with BASIC's error for the SOS error in A, from <SosErrors>.
;;
;; The search stops at the first entry above the code, so the table must be in ascending order. A code it lacks gives
;; BASIC's SOS error, <ERROR_SOS_CALL>, with the code kept in <SosError>.
;;
;; 1.0 doesn't keep the code.
;; In: A = the SOS error code
;; See: <ReportError>
;; Also: SERROR (BB13)
.proc ReportSosError
    ldx #0

    ;; Compares the code with the table's next entry.
    ;; Also: FNDAER1 (BB13)
    Search:
    cmp SosErrors,X
    beq Found
    inx
    inx
    bcs Search                              ; the code is above this entry
    ldx #ERROR_SOS_CALL
    .if VERSION >= 110
    sta SosError
    .endif
    jmp ReportError

    ;; Gives BASIC's error for the entry found.
    ;; Also: FOUNAR1 (BB13)
    Found:
    inx
    lda SosErrors,X
    tax
    jmp ReportError
.endproc
