; retrocore: style=strict
; The model of BASIC's character reader, <GetNextCharacter>, which BASIC copies to zero page as it starts.

.if VERSION = 100

;; 1.0's random seed, which <ResetInterpreter> copies to <RandomValue> together with <CharacterReaderTemplate>.
RandomSeed:
    .byte $80, $4F, $C7, $52, $58
.endif

;; The model of <GetNextCharacter> and the random number seed, which <ColdStart> (in 1.0, <ResetInterpreter>) copies
;; to zero page; this copy never runs.
;;
;; The copy steps <TextPointer> to the next character of the program and reads it, skipping spaces. Its LDA's operand is
;; the pointer itself, in zero page, so the Apple III's extended addressing reads it through its X-byte,
;; <TextPointerXByte>, as it would a (zp),Y pointer; <CharacterReaderTemplate::GetCurrent> reads the same character
;; again. The eight bytes after the code become <RandomValue> (in 1.0, `RandomSeed` before it does).
;;
;; Apple's listing marks its start, INITAT, as the start of the code that runs only at start and may later be reused
;; as buffer space, up to the end of <ColdStart>.
;; Out: A = the character, zero = set at the end of a statement (a zero or a colon),
;;   carry = clear for a digit, set for anything else
;; Keeps: X, Y
;; See: <GetNextCharacter>, <GetCurrentCharacter>, <ColdStart>
;; Also: INITAT (BB13), CHSGET (BB13)
.proc CharacterReaderTemplate
    inc TextPointer
    bne GetCurrent
    inc TextPointer+1

    ;; Reads the character at <TextPointer> again, without stepping first.
    ;; Also: CHSGOT (BB13)
    GetCurrent:
    lda $EA60                               ; The copy's operand is TextPointer
    cmp #':'                                ; Most characters are at or above the colon
    bcs Done
    cmp #' '
    beq CharacterReaderTemplate
    sec                                     ; Leaves carry clear for 0 to 9 only
    sbc #'0'
    sec
    sbc #$100-'0'

    ;; Returns; the seed is after it, but for 1.0.
    ;; Also: CHSRT (BB13)
    Done:
    rts
    .if VERSION >= 110
    .byte 0, 0, 0, 0                        ; The random seed; ColdStart replaces two bytes of it
    .byte $10, $D6, $3A, $F1
    .endif
.endproc
