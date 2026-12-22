; retrocore: style=strict
; The `SWAP` statement.

; ---------------------------------------------------------------------------------------------------------------------
; `SWAP`
; ---------------------------------------------------------------------------------------------------------------------

; `SWAP`.
.scope Statements continued

;; The `SWAP` statement: exchanges the values of two variables of the same type, simple or array elements.
;;
;; The two values' bytes are exchanged in place. For strings, that exchanges their descriptors, and then the info bytes
;; after each string's text, which point back at its descriptor, must follow: when both strings have text, their info
;; bytes are exchanged too; when only one has, its back pointer is rebuilt by <AssignString::SetBackPointer>. Nothing in
;; string space moves, so `SWAP` needs no room for a copy. After such an exchange, <ValueType> is left at
;; <STRING_INFORMATION_SIZE> - 1 rather than $FF.
;;
;; 1.0 and 1.1 exchange the info bytes whether or not both strings have text, so after a swap with an empty string the
;; other's back pointer is wrong, and three bytes wherever the empty descriptor points are changed. When the second is a
;; simple variable not used before, their <Variables::Create> leaves <VariableSizes> at 0, so it exchanges one byte 255
;; past each value instead of the values.
;; In: TextPointer = past the `SWAP` token
;; Out: TextPointer = the statement's end
;; Errors: <ERROR_TYPE_MISMATCH> = the variables' types differ
;; Entry:
;;   ToTypeMismatch = ends the statement with a type mismatch error; `IF` jumps here for a string condition
;; See: <FindVariable>, <AssignString::SetBackPointer>
;; Also: SWAP (BB13)
.proc Swap
    jsr FindVariable                        ; the first variable
    pha                                     ; its address and bank
    tya
    pha
    lda VariablePointerXByte
    pha
.if VERSION >= 120
    lda ArrayElementFound                   ; array or simple
    pha
.endif
    txa                                     ; its ValueType, as FindVariable leaves X
    pha
    lda IntegerType
    pha
    jsr CheckComma
    jsr FindVariable                        ; the second variable
    pla
    cmp IntegerType
    beq SameType

    ;; Ends the statement with a type mismatch error (<RequireString::Mismatch>).
    ;; Also: MISERR (BB13)
    ToTypeMismatch:
    jmp RequireString::Mismatch

    ;; Checks the value types match, then takes the first variable's address back into <Pointer1>.
    ;; Also: SWAP1 (BB13)
    SameType:
    pla
    cmp ValueType
    bne ToTypeMismatch
.if VERSION >= 120
    pla
    sta Temporary                           ; the first variable's array flag
.endif
    pla
    sta Pointer1XByte
    pla
    sta Pointer1+1
    pla
    sta Pointer1
    ldy VariableSizes                       ; the value's size (before 1.2, 0 for a new variable)
    dey

    ;; Exchanges Y + 1 bytes between (<Pointer1>) and (<VariablePointer>).
    ;; Also: TRNSFR (BB13)
    Exchange:
    lda (Pointer1),Y
    tax
    lda (VariablePointer),Y
    sta (Pointer1),Y
    txa
    sta (VariablePointer),Y
    dey
    bpl Exchange
    ldx ValueType                           ; $FF for a string
    inx
    bne Done
.if VERSION >= 120
    iny                                     ; Y = 0: the strings' lengths
    lda (Pointer1),Y
    bne FirstHasText
    lda (VariablePointer),Y
    beq Done                                ; both empty: nothing points back
    lda VariablePointer                     ; only VariablePointer's string has text: keep its descriptor
    pha
    lda VariablePointer+1
    pha
    lda VariablePointerXByte
    pha
    lda ArrayElementFound                   ; and its array flag
    pha
    jsr Strings::SwapPointers               ; then put it in Pointer1
    jmp RebuildBackPointer

    ;; The first descriptor's string has text: exchanges info bytes if the second's has too, or else rebuilds the
    ;; first's back pointer.
    ;; Also: ONEISGD (BB13)
    FirstHasText:
    lda (VariablePointer),Y
    bne BothHaveText
    lda Pointer1                            ; only Pointer1's string has text: keep its descriptor
    pha
    lda Pointer1+1
    pha
    lda Pointer1XByte
    pha
    lda Temporary                           ; and its array flag
    pha

    ;; Points the string in <Pointer1>'s descriptor back at that descriptor, from the descriptor address and array flag
    ;; on the stack (<AssignString::SetBackPointer>).
    ;; Also: MAKNUL (BB13)
    RebuildBackPointer:
    jsr Strings::PointAtInfoBytes           ; Pointer1 to the string's info bytes
    lda Pointer1
    sta DestinationEnd                      ; where AssignString::SetBackPointer writes them
    lda Pointer1+1
    sta DestinationEnd+1
    lda Pointer1XByte
    sta DestinationEndXByte
    pla
    sta ArrayElementFound
    pla
    sta AssignedVariableXByte
    pla
    sta AssignedVariable+1                  ; the descriptor
    pla
    sta AssignedVariable
    jmp AssignString::SetBackPointer
.endif

    ;; Both strings have text (1.0 and 1.1 don't check): exchanges their three info bytes, so each points back at its
    ;; new descriptor.
    ;; Also: OLDSWAP (BB13)
    BothHaveText:
    jsr Strings::PointAtInfoBytes           ; Pointer1 to the first string's info bytes
.if VERSION < 120
    ldx #1                                  ; and over to VariablePointer
    lda Pointer1,X
    ldy VariablePointer,X
    sty Pointer1,X
    sta VariablePointer,X
    dex
    bpl *-9
    lda Pointer1XByte
    ldy VariablePointerXByte
    sty Pointer1XByte
    sta VariablePointerXByte
.else
    jsr Strings::SwapPointers               ; and over to VariablePointer
.endif
    jsr Strings::PointAtInfoBytes           ; Pointer1 to the second string's
    ldy #STRING_INFORMATION_SIZE-1
    sty ValueType                           ; anything but $FF, so Exchange stops after these
    bne Exchange                            ; always

    ;; Returns.
    ;; Also: SWPRTS (BB13)
    Done:
    rts
.endproc

.endscope

; `SWAP`'s pointer helpers.
.scope Strings continued

.if VERSION >= 120

;; Exchanges the pointers <Pointer1> and <VariablePointer>, banks included, for `SWAP`.
;; Uses: A, X, Y
;; Also: TRNS (BB13)
.proc SwapPointers
    ldx #1
    lda Pointer1,X
    ldy VariablePointer,X
    sty Pointer1,X
    sta VariablePointer,X
    dex
    bpl *-9
    lda Pointer1XByte
    ldy VariablePointerXByte
    sty Pointer1XByte
    sta VariablePointerXByte
    rts
.endproc
.endif

;; Points <Pointer1> past a string's text, at its info bytes, from the descriptor it points to.
;; In: Pointer1 = the descriptor
;; Out: Pointer1, Pointer1XByte = the info bytes
;; See: <FindFromDescriptor>
;; Also: INCNDX (BB13)
.proc PointAtInfoBytes
    jsr FindFromDescriptor                  ; Pointer1 to the text; A = the length
    clc
    adc Pointer1
    sta Pointer1
    bcc Done
    inc Pointer1+1
    lda Pointer1+1
    cmp #POINTER_PAGE_LIMIT                 ; past the bank's window: on to the next bank
    bcc Done
    sbc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    inc Pointer1XByte
    sta Pointer1+1

    ;; Returns.
    ;; Also: INCNDRTS (BB13)
    Done:
    rts
.endproc

.endscope
