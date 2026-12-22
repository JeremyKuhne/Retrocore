; retrocore: style=strict
; `CHR$`, `LEFT$`, `RIGHT$`, `MID$`, `LEN`, `ASC` and `VAL`, and reading bytes and addresses.

; ---------------------------------------------------------------------------------------------------------------------
; `CHR$`, `LEFT$`, `RIGHT$`, `MID$`, `LEN` and `ASC`
; ---------------------------------------------------------------------------------------------------------------------

; Functions: `CHR$`, `LEFT$`, `RIGHT$`, `MID$` and `LEN`.
.scope Functions continued

;; The `CHR$` function: a string of one character, the argument's (0-255).
;; Out: FacMantissa3 = the temporary descriptor of the result
;; Errors: <ERROR_ILLEGAL_QUANTITY> = an argument out of range
;; Also: CHRS (BB13)
.proc Chr
    jsr ConvertToByte
    txa
    pha
    lda #1
    jsr Strings::Allocate
    pla
    ldy #0
    sta (NewDescriptor+1),Y
    jmp Strings::PushTemporary
.endproc

;; The `LEFT$` function: the string's first n characters, or all of it when it is shorter.
;;
;; The arguments are on the stack, as <Functions::SliceArguments> takes them: n, then the string's descriptor.
;; Errors: <ERROR_ILLEGAL_QUANTITY> = an n of 0
;; See: <Functions::Slice>
;; Also: LEFTS (BB13)
.proc Left
    jsr SliceArguments
    cmp (DescriptorPointer),Y
    tya                                     ; from the first character
    ; Falls into Slice.
.endproc

;; Makes the result of `LEFT$`, `RIGHT$` and `MID$`: X characters from offset A, or all of the string when carry is
;; set.
;; In: A = the offset, X = the length, carry = set for all of the string, DescriptorPointer = the string's descriptor, Y
;;   = 0
;; Out: FacMantissa3 = the temporary descriptor of the result
;; Entry:
;;   CountInX = takes the length from X, the offset already pushed; <Functions::Mid> branches here
;;   CountInA = takes the length from A, the offset already pushed; <Functions::Mid> branches here
;; Also: RLEFT (BB13)
.proc Slice
    bcc PushStart
    lda (DescriptorPointer),Y
    tax                                     ; all of it
    tya                                     ; from the first character

    ;; Pushes the offset.
    ;; Also: RLEFT1 (BB13)
    PushStart:
    pha                                     ; the offset

    ;; Takes the length from X.
    ;; Also: RLEFT2 (BB13)
    CountInX:
    txa

    ;; Copies A characters from the string, from the offset on the stack, into a new string, frees the old one if it is
    ;; a temporary, and gives the new one as the result.
    ;; In: A = the length, the offset on the stack, DescriptorPointer = the string's descriptor
    ;; Also: RLEFT3 (BB13)
    CountInA:
    pha                                     ; the length
    jsr Strings::Allocate
    lda DescriptorPointer
    ldx DescriptorPointerXByte
    ldy DescriptorPointer+1
    jsr Strings::FindFromDescriptorAt       ; Pointer1: the old characters
    pla
    tay
    pla
    clc
    adc Pointer1
    sta Pointer1
    bcc Copy
    inc Pointer1+1
    lda Pointer1+1
    cmp #POINTER_PAGE_LIMIT
    bcc Copy
    sbc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    sta Pointer1+1
    inc Pointer1XByte

    ;; Copies the characters, frees the old string and gives the new one.
    ;; Also: PULMOR (BB13)
    Copy:
    tya
    jsr Strings::CopyBytes
    ldy DescriptorPointer+1
    ldx DescriptorPointerXByte
    lda DescriptorPointer
    jsr Strings::FreeTemporary
    jmp Strings::PushTemporary
.endproc

;; The `RIGHT$` function: the string's last n characters, or all of it when it is shorter.
;;
;; The arguments are on the stack, as <Functions::SliceArguments> takes them: n, then the string's descriptor.
;; Errors: <ERROR_ILLEGAL_QUANTITY> = an n of 0
;; Also: RIGHTS (BB13)
.proc Right
    jsr SliceArguments
    clc
    sbc (DescriptorPointer),Y               ; n less the length, less 1
    eor #$FF                                ; the length less n: the offset
    jmp Slice
.endproc

;; The `MID$` function, `MID$(string, start, length)`: length characters from start on (all the rest when length is
;; left out), or an empty string when start is past the end.
;;
;; Start and the string's descriptor are on the stack, as <Functions::SliceArguments> takes them; `MID$` reads the
;; length itself.
;; In: TextPointer = the comma before the length, or the closing parenthesis
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a start of 0
;; Also: MIDS (BB13)
.proc Mid
    lda #$FF                                ; no length: all the rest
    sta FacMantissa4
    jsr GetCurrentCharacter
    cmp #')'                                ; a closing parenthesis: no length
    beq HaveLength
    jsr CheckComma
    jsr EvaluateByte                        ; the length, in FacMantissa4

    ;; Works out the offset and the length to copy.
    ;; Also: MID2 (BB13)
    HaveLength:
    jsr SliceArguments
    dex                                     ; the offset, from 0
    txa
    pha
    clc
    ldx #0
    sbc (DescriptorPointer),Y               ; the offset less the length, less 1
    bcs Slice::CountInX                     ; past the end: empty
    eor #$FF                                ; the characters left
    cmp FacMantissa4
    bcc Slice::CountInA                     ; fewer than asked: all of them
    lda FacMantissa4
    bcs Slice::CountInA                     ; always
.endproc

;; Checks the closing parenthesis and takes the arguments of `LEFT$`, `RIGHT$` and `MID$` off the stack, from under
;; the return address.
;;
;; Under the return address are the byte argument, then the string's descriptor: low byte, page and bank.
;; Out: A = the byte argument, X = the same, DescriptorPointer = the descriptor (<DescriptorPointerXByte> its bank), Y =
;;   0, ValueType = $FF
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a byte argument of 0
;; See: <CallFunction::Builtin>
;; Also: PREAM (BB13)
.proc SliceArguments
    jsr CheckCloseParenthesis
    lda #$FF
    sta ValueType
    pla                                     ; the return address, kept in Y and FunctionJump+1
    tay
    pla
    sta FunctionJump+1
    pla
    tax                                     ; the byte argument
    pla
    sta DescriptorPointer
    pla
    sta DescriptorPointer+1
    pla
    sta DescriptorPointerXByte
    lda FunctionJump+1
    pha
    tya
    pha
    ldy #0
    txa
    beq ToIllegalQuantityError
    rts
.endproc

;; The `LEN` function: the string's length, freeing it if it is a temporary.
;; Out: Fac = the length, zero = set only for an empty string whose temporary was freed
;; Entry:
;;   FreeArgument = frees the string at <DescriptorPointer> if it is a temporary
;; See: <Functions::FindArgument>
;; Also: LEN (BB13)
.proc Len
    jsr FindArgument
    jsr ReturnByte

    ;; Frees the string at <DescriptorPointer> if it is a temporary.
    ;; In: DescriptorPointer = the string's descriptor (<DescriptorPointerXByte> its bank)
    ;; Also: LEN0 (BB13)
    FreeArgument:
    lda DescriptorPointer
    ldx DescriptorPointerXByte
    ldy DescriptorPointer+1
    ; Falls into Strings::FreeTemporary.
.endproc

.endscope

; Strings: freeing a temporary by its descriptor.
.scope Strings continued

;; Frees the string whose descriptor is at Y,A (bank X), if it is a temporary.
;; In: A = the descriptor's low byte, Y = its page, X = its bank
;; Out: zero = set only for an empty string whose temporary was freed
;; See: <ReleaseDescriptor>, <FreeSpaceIfReleased>
;; Also: FRETNOW (BB13)
.proc FreeTemporary
    jsr ReleaseDescriptor
    jmp FreeSpaceIfReleased
.endproc

.endscope

; Functions: the string argument, `ASC`.
.scope Functions continued

;; Gets the length and address of the string in <FacMantissa3>, and makes the result a number.
;;
;; It frees nothing: <Functions::Len::FreeArgument> does that after.
;; Out: A = the length, Y = the same, X = 0, zero = set for an empty string, Pointer1 = the characters (<Pointer1XByte>
;;   their bank), DescriptorPointer = <FacMantissa3>, ValueType = 0
;; See: <Strings::FindFromDescriptor>
;; Also: LEN1 (BB13)
.proc FindArgument
    lda FacMantissa3
    sta Pointer1
    sta DescriptorPointer
    lda FacMantissa3+1
    sta Pointer1+1
    sta DescriptorPointer+1
    lda FacMantissa3XByte
    sta Pointer1XByte
    sta DescriptorPointerXByte
    jsr Strings::FindFromDescriptor
    ldx #0
    stx ValueType
    tay
    rts
.endproc

;; The `ASC` function: the code of the string's first character, or -1 for an empty string.
;;
;; The empty string is not freed when it is a temporary.
;; Out: Fac = the code, or -1
;; See: <Functions::ReturnMinusOne>
;; Also: ASC (BB13)
.proc Asc
    jsr FindArgument
    bne *+5
    jmp ReturnMinusOne
    ldy #0
    lda (Pointer1),Y
    tay
    jsr ReturnByte
    jmp Len::FreeArgument
.endproc

;; Ends the statement with ILLEGAL QUANTITY, for the string functions and the byte conversions.
;; Also: GOFUC (BB13)
.proc ToIllegalQuantityError
    jmp IllegalQuantityError
.endproc

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; Byte arguments, `VAL` and addresses
; ---------------------------------------------------------------------------------------------------------------------

;; Moves past the current character, then reads a formula as a byte, 0-255.
;; Out: X = the byte, A = the character after the formula, with the flags <GetCurrentCharacter> gives
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a negative number or one past 255
;; See: <EvaluateByte>
;; Also: GTBYTC (BB13)
.proc SkipAndEvaluateByte
    jsr GetNextCharacter
    ; Falls into EvaluateByte.
.endproc

;; Reads a formula as a byte, 0-255.
;; Out: X = the byte, A = the character after the formula, with the flags <GetCurrentCharacter> gives
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a negative number or one past 255
;; See: <ConvertToByte>
;; Also: GETBYT (BB13)
.proc EvaluateByte
    jsr EvaluateNumber
    ; Falls into ConvertToByte.
.endproc

;; Makes the <Fac> a byte, 0-255.
;; Out: X = the byte, A = the current character, with the flags <GetCurrentCharacter> gives
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a negative number or one past 255
;; Also: CONINT (BB13)
.proc ConvertToByte
    jsr FacToNonnegativeInteger
    ldx FacMantissa3
    bne Functions::ToIllegalQuantityError
    ldx FacMantissa4
    jmp GetCurrentCharacter
.endproc

; Functions: `VAL`.
.scope Functions continued

;; The `VAL` function: the number the string's characters spell, as `INPUT` would read it.
;;
;; The characters are read where they are, through <TextPointer>. Nothing is put after them to stop the reading: the
;; byte after every string in string space is its type byte, or 0 once a temporary is freed, and neither is a digit, so
;; the reading stops there. <Functions::Len> leaves the <Fac> 0 and zero set only for an empty string it frees, a
;; temporary; an empty string held in a variable is not caught, and <Float::ReadNumber> reads wherever its descriptor
;; points.
;;
;; 1.0 does put a zero after them, and the byte back when the number is read; an empty string gives 0 there.
;; Out: Fac = the number
;; See: <Float::ReadNumber>, <Functions::ParseStringWith>
;; Also: VAL (BB13)
.proc Val
    lda #<(Float::ReadNumber)
    ldy #>(Float::ReadNumber)
    ; Falls into ParseStringWith.
.endproc

;; Calls the routine at Y,A with <TextPointer> at the string's characters, then puts <TextPointer> back.
;;
;; For an empty temporary the routine is not called, and the <Fac> is left 0.
;;
;; 1.0 calls it for an empty string too, and frees a temporary string afterwards.
;; In: A = the routine's low byte, Y = its high byte, FacMantissa3 = the string's descriptor
;; See: <SetTextPointer>
;; Also: VALSTR (BB13)
.proc ParseStringWith
    sta FunctionJump+1
    sty FunctionJump+2
    .if VERSION = 100

    ;; The byte after the string, kept while a zero takes its place.
    ByteAfter = Result3

    jsr FindArgument                        ; A = the length
    .else
    jsr Len                                 ; the Fac is the length: 0 for an empty string
    beq SetTextPointer::Done
    .endif
    ldx TextPointer
    ldy TextPointer+1
    stx SecondStringPointer
    sty SecondStringPointer+1
    ldx TextPointerXByte
    stx SecondStringPointerXByte
    ldx Pointer1
    stx TextPointer
    .if VERSION = 100
    clc                                     ; Pointer2: the byte after the string
    adc Pointer1
    sta Pointer2
    .endif
    ldx Pointer1XByte
    stx TextPointerXByte
    ldy Pointer1+1
    sty TextPointer+1
    .if VERSION = 100
    bcc HaveEnd
    iny
    jsr Memory::WrapPage

    ;; Puts a zero after the string, to stop the reading, and the byte back when it is read.
    HaveEnd:
    sty Pointer2+1
    stx Pointer2XByte
    ldy #0
    lda (Pointer2),Y
    sta ByteAfter
    lda #0
    sta (Pointer2),Y
    .endif
    jsr GetCurrentCharacter
    jsr FunctionJump
    .if VERSION = 100
    lda ByteAfter
    ldy #0
    sta (Pointer2),Y
    jsr Len::FreeArgument
    .endif
    ; Falls into SetTextPointer.
.endproc

.endscope

;; Puts <TextPointer> back from <SecondStringPointer>.
;;
;; After <Strings::FromTextUntil> that moves past the text read; after <Functions::ParseStringWith> it puts the
;; caller's place back.
;; In: SecondStringPointer = the place (<SecondStringPointerXByte> its bank)
;; Out: TextPointer = <SecondStringPointer>
;; Keeps: A
;; Entry:
;;   Done = returns; <Functions::ParseStringWith> branches here
;; Also: ST2TXT (BB13)
.proc SetTextPointer
    ldx SecondStringPointer
    ldy SecondStringPointer+1
    stx TextPointer
    sty TextPointer+1
    ldx SecondStringPointerXByte
    stx TextPointerXByte

    ;; Returns.
    ;; Also: VALRTS (BB13)
    Done:
    rts
.endproc

; Functions: `ASC`'s -1.
.scope Functions continued

;; Puts -1 in the <Fac>: `ASC`'s answer for an empty string.
;; Out: Fac = -1
;; Also: GIVM1 (BB13)
.proc ReturnMinusOne
    lda #<(MinusOne)
    ldy #>(MinusOne)
    ldx #MINUS_ONE_X_BYTE
    jmp Float::LoadFac
.endproc

;; -1 as a packed real: the exponent, then the sign over the mantissa.
;; Also: CON1M (BB13)
MinusOne:
    .byte $81
    .byte $80
    .byte 00
    .byte 00
    .byte 00

.endscope

;; Reads a formula as a signed byte, -128 to 127.
;; Out: X = the byte, A = the character after the formula, with the flags <GetCurrentCharacter> gives
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a number out of range
;; Also: GETABYT (BB13)
.proc EvaluateSignedByte
    jsr EvaluateNumber
    jsr FacToInteger
    lda FacMantissa4
    rol                                     ; carry: the low byte's sign
    lda #0
    adc FacMantissa3                        ; zero only when the high byte matches it
    beq *+5
    jmp Functions::ToIllegalQuantityError
    ldx FacMantissa4
    jmp GetCurrentCharacter
.endproc

;; The exponent of 65536, the smallest size <ConvertToAddress> refuses.
ADDRESS_EXPONENT = 145

;; Makes the <Fac> a 16-bit address in <PokeAddress>, for `PEEK`, `POKE` and the like.
;;
;; Any number of size below 65536 is taken; a negative one gives its two's complement.
;; Out: PokeAddress = the address, low byte first, A = its high byte, Y = its low byte
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a number of 65536 or more in size
;; Also: GETADR (BB13)
.proc ConvertToAddress
    lda FacExponent
    cmp #ADDRESS_EXPONENT
    bcc *+5
    jmp IllegalQuantityError
    jsr Float::ToLongInteger
    lda FacMantissa3
    ldy FacMantissa3+1
    sty PokeAddress
    sta PokeAddress+1

    ;; Returns; before 1.23 <Float::AlignAndAdd> comes here too.
    Done:
    rts
.endproc
