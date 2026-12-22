; retrocore: style=strict
; `INSTR` and the `SUB$` statement.

; ---------------------------------------------------------------------------------------------------------------------
; `INSTR` and `SUB$`
; ---------------------------------------------------------------------------------------------------------------------

; Functions: `INSTR`.
.scope Functions continued

;; The `INSTR` function, `INSTR(source, target, start)`: the position of target in source, from start on, or 0.
;;
;; The arguments are on the stack, from the top: start, then target's descriptor and source's, each low byte, page and
;; bank. An empty target still compares one byte, at wherever its descriptor points. A start of 0 counts as 256, which
;; finds nothing unless the source is 255 characters long and the target empty.
;;
;; 1.0 tries one position more, where the target runs a byte past the source's end.
;; Out: Fac = the position, counted from 1, or 0
;; See: <CallFunction::Builtin>
;; Also: INSTR (BB13)
.proc InStr
    pla
    sta Temporary                           ; start
    jsr CheckCloseParenthesis
    pla
    sta Pointer1                            ; target's descriptor
    sta FacMantissa3
    pla
    sta Pointer1+1
    sta FacMantissa3+1
    pla
    sta Pointer1XByte
    sta FacMantissa3XByte
    pla
    sta ArgMantissa3                        ; source's descriptor
    pla
    sta ArgMantissa3+1
    pla
    sta ArgMantissa3XByte
    jsr Strings::FindFromDescriptor         ; Pointer1: target's characters
    sta SavedY                              ; target's length
    ldy #0
    lda (ArgMantissa3),Y
    cmp SavedY
    bcc NotFound                            ; source shorter: 0
    sta KeptY
    iny
    lda (ArgMantissa3),Y
    sta Pointer2
    tax
    iny
    lda (ArgMantissa3),Y
    sta Pointer2+1
    lda KeptY
    sec
    sbc SavedY
    sta KeptY                               ; the last position to try, from 0
    .if VERSION = 100
    inc KeptY                               ; 1.0 tries one position too many
    .endif
    dec Temporary                           ; start, from 0
    jsr Strings::DistanceToAddress          ; Pointer2: source's characters
    lda Pointer2
    clc
    adc Temporary
    sta Pointer2
    bcc TryPosition
    ldx Pointer2+1
    inx
    cpx #POINTER_PAGE_LIMIT
    bcc *+7
    ldx #POINTER_PAGE_FIRST
    inc Pointer2XByte
    stx Pointer2+1

    ;; Tries target at each position from <Temporary> to <KeptY>.
    ;;
    ;; <Pointer2>'s page is not wrapped to the next bank here; a page past $81 still reaches the same memory through the
    ;; X-byte.
    ;; Also: TRYAGM (BB13)
    TryPosition:
    lda KeptY
    cmp Temporary
    bcc NotFound
    ldy #0

    ;; Compares the next character.
    ;; Also: INMAT2 (BB13)
    CompareNext:
    lda (Pointer2),Y
    cmp (Pointer1),Y
    bne NextPosition
    iny
    cpy SavedY
    bcc CompareNext
    ldy Temporary                           ; found: the position, from 0
    bcs ReturnPosition                      ; always

    ;; Moves on to the next position.
    ;; Also: INNOTIT (BB13)
    NextPosition:
    inc Temporary
    inc Pointer2
    bne TryPosition
    inc Pointer2+1
    bne TryPosition                         ; always

    ;; Not found: gives 0.
    ;; Also: NMTCH2 (BB13), GIVMZERO (BB13)
    NotFound:
    ldy #$FF

    ;; Gives Y+1 as a number, after freeing both strings if they are temporaries.
    ;; Also: GIVMIT (BB13)
    ReturnPosition:
    iny
    tya
    pha
    jsr Strings::FreeFacTemporary           ; target
    ldx ArgMantissa3XByte
    lda ArgMantissa3
    ldy ArgMantissa3+1
    jsr Strings::FreeTemporary              ; source
    pla
    tay
    jmp ReturnByte
.endproc

.endscope

; Statements: `SUB$`.
.scope Statements continued

;; The `SUB$` statement, `SUB$(var, start, length) = string`: writes string's characters over var's from start on, up
;; to length of them (all of them when length is left out).
;;
;; When the result is longer than var, var gets a new string, first filled with spaces, so a start past its end
;; leaves spaces between. A result past 255 characters, or a start of 0, is an ILLEGAL QUANTITY error.
;;
;; A one-character result made from an empty var fills not one but 256 bytes with spaces, writing over the string
;; space above the new string: the loop at FillSpaces counts Y down from 0.
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a start of 0 or a result past 255 characters
;; See: <AssignString::MoveCharacters>, <Strings::DistanceToAddress>
;; Also: SUBLEFT (BB13)
.proc Sub
    jsr FindVariable
    jsr RequireString
    lda VariablePointer                     ; var's descriptor
    pha
    lda VariablePointer+1
    pha
    lda VariablePointerXByte
    pha
    lda ArrayElementFound
    pha
    jsr CheckComma
    jsr EvaluateByte
    txa
    pha                                     ; start
    jsr GetCurrentCharacter
    cmp #','
    bne NoLength
    jsr GetNextCharacter
    jsr EvaluateByte
    .byte $2C                               ; BIT absolute, which skips NoLength's LDX

    ;; No length: 255, all of the string.
    ;; Also: FAKEIT (BB13)
    NoLength:
    ldx #$FF
    txa
    pha                                     ; the length
    jsr CheckCloseParenthesis
    jsr CheckEquals
    lda #$FF
    sta ValueType
    jsr EvaluateExpression
    pla
    sta MoveDistance                        ; the length
    pla
    sta SavedY                              ; start
    beq ToIllegalQuantityError
    dec SavedY                              ; from 0
    ldy #0
    lda (FacMantissa3),Y
    cmp MoveDistance
    bcs *+4
    sta MoveDistance                        ; no more than the string has
    ldy #0
    pla
    sta ArrayElementFound
    pla
    sta AssignedVariableXByte
    pla
    sta AssignedVariable+1
    pla
    sta AssignedVariable
    lda (AssignedVariable),Y
    sta MoveDistance+1                      ; var's length
    iny
    lda (AssignedVariable),Y
    sta Pointer2
    iny
    lda (AssignedVariable),Y
    sta Pointer2+1
    lda SavedY
    clc
    adc MoveDistance
    bcc *+5

    ;; Ends the statement with ILLEGAL QUANTITY.
    ;; Also: SUBFUC (BB13)
    ToIllegalQuantityError:
    jmp IllegalQuantityError
    cmp MoveDistance+1
    bcc Fits                                ; fits in var
    beq Fits
    ldx AssignedVariableXByte               ; longer: var gets a new string
    stx DescriptorPointerXByte
    ldx AssignedVariable
    ldy AssignedVariable+1
    jsr Strings::AllocateForFac::ForDescriptor
    tay
    dey
    lda #' '

    ;; Fills the new string with spaces, from Y down to 1, then the first.
    ;; Also: SUBLNK1 (BB13)
    FillSpaces:
    sta (NewString),Y
    dey
    bne FillSpaces
    sta (NewString),Y
    lda MoveDistance                        ; kept from the copy
    pha
    lda SavedY
    pha
    lda FacMantissa3
    pha
    lda FacMantissa3+1
    pha
    lda FacMantissa3XByte
    pha
    jsr AssignString::MoveCharacters        ; var's old characters in, and var gets the new string
    pla
    sta FacMantissa3XByte
    pla
    sta FacMantissa3+1
    pla
    sta FacMantissa3
    pla
    sta SavedY
    pla
    sta MoveDistance
    lda NewDescriptor+2
    sta Pointer2+1
    lda NewDescriptor+1
    sta Pointer2
    lda NewDescriptorXByte
    sta Pointer2XByte
    jmp AtAddress                           ; already an address

    ;; Fits: <Pointer2>, var's distance below <MemoryTop>, becomes the address.
    ;; Also: GOTITTY (BB13)
    Fits:
    jsr Strings::DistanceToAddress

    ;; Points <Pointer2> at the first character to replace.
    ;; Also: GOTABS (BB13)
    AtAddress:
    lda SavedY
    clc
    adc Pointer2
    sta Pointer2
    bcc CopyCharacters
    ldx Pointer2+1
    inx
    cpx #POINTER_PAGE_LIMIT
    bcc *+7
    ldx #POINTER_PAGE_FIRST
    inc Pointer2XByte
    stx Pointer2+1

    ;; Copies <MoveDistance> characters of the string over var's.
    ;; Also: GOTABS1 (BB13)
    CopyCharacters:
    jsr Strings::FindFacString              ; Pointer1: the string's characters
    ldy #0
    beq CheckCount

    ;; Copies the next character.
    ;; Also: SUBMOV (BB13)
    CopyNext:
    lda (Pointer1),Y
    sta (Pointer2),Y
    iny

    ;; Copies another while Y is below <MoveDistance>.
    ;; Also: SBMV2 (BB13)
    CheckCount:
    cpy MoveDistance
    bcc CopyNext
    ; Falls into Strings::FreeFacTemporary.
.endproc

.endscope

; Strings: freeing a result, and from a distance to an address.
.scope Strings continued

;; Frees the string in <FacMantissa3> if it is a temporary.
;; See: <ReleaseFac>, <FreeSpaceIfReleased>
;; Also: FRECNOW (BB13)
.proc FreeFacTemporary
    jsr ReleaseFac
    jmp FreeSpaceIfReleased
.endproc

;; Turns <Pointer2> from a distance below <MemoryTop> into an address: <MemoryTop> less it, across banks.
;;
;; The same subtraction turns an address into a distance.
;; In: Pointer2 = the distance, low byte first
;; Out: Pointer2 = the address (<Pointer2XByte> its bank)
;; See: <Memory::SubtractPageCount>, <SubtractFromHighMemory>
;; Also: RELINX (BB13)
.proc DistanceToAddress
    sec
    lda MemoryTop
    sbc Pointer2
    sta Pointer2
    lda MemoryTop+1
    ldy MemoryTopXByte
    ldx Pointer2+1
    jsr Memory::SubtractPageCount
    sta Pointer2+1
    tya
    sbc #0
    sta Pointer2XByte
    rts
.endproc

.endscope
