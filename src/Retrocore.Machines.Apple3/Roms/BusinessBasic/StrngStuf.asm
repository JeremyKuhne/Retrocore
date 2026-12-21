; retrocore: style=strict
; StrngStuf.asm: making strings and the string functions. `STR$`, string literals and the temporary descriptors that
; hold a result, `PREFIX$`, `TIME$` and `DATE$` from SOS, `INSTR`, `SUB$`, `CHR$`, `LEFT$`, `RIGHT$`, `MID$`, `LEN`,
; `ASC` and `VAL`, and the helpers that read a byte or an address argument.
;
; A string's descriptor is three bytes: its length, then its distance below MemoryTop, low byte first, counted in bytes
; through the banks as if they were one run of memory. The characters live in string space, which grows down from
; StringsBottom; three bytes follow each string there: a type byte (STRING_TYPE_TEMPORARY, STRING_TYPE_SIMPLE_VARIABLE
; or STRING_TYPE_ARRAY_ELEMENT: whose descriptor holds it) and where that descriptor is (zero for a temporary), for the
; garbage collector. A string's result is held in one of TEMPORARY_COUNT temporary descriptors in zero page, at
; TemporaryDescriptors; FacMantissa3 points to the descriptor, with a page and bank of zero for a temporary.
;
; Apple's listing calls this file STRNGSTUF; its names are kept in each definition's Also: section.

; Functions: `STR$`.
.scope Functions continued

;; The `STR$` function: the characters `PRINT` would give for the number in the <Fac>, as a string.
;; Out: FacMantissa3 = the temporary descriptor of the result
;; See: <Float::FormatFacAtOffset>, <Strings::FromText>
;; Also: STRS (BB13)
.proc Str
    ldy #0
    jsr Float::FormatFacAtOffset            ; the text at NumberBufferPrefix, ending in a zero
    lda #<(NumberBufferPrefix)
    ldy #>(NumberBufferPrefix)
    ldx #0
    beq Strings::FromText                   ; always
.endproc

.endscope

; Strings: making a string and its temporary descriptor.
.scope Strings continued

;; Takes space for a string of A characters, with <FacMantissa3>'s descriptor as the one it is made from.
;;
;; The descriptor's address goes in <DescriptorPointer>, for the routines that copy from it.
;; In: A = the length, FacMantissa3 = a descriptor's address (<FacMantissa3XByte> its bank)
;; Out: NewDescriptor = the new string's length and address (<NewDescriptorXByte> its bank), A = the length, X = the
;;   length,
;;   DescriptorPointer = the descriptor's address
;; Errors: <ERROR_OUT_OF_MEMORY> = no room, even after collecting the garbage
;; Entry:
;;   ForDescriptor = takes the descriptor's address from X (low byte) and Y (page), its bank already in
;;   <DescriptorPointerXByte>
;; See: <Strings::Allocate>, <ReserveSpace>
;; Also: STRINI (BB13)
.proc AllocateForFac
    ldx FacMantissa3XByte
    stx DescriptorPointerXByte
    ldx FacMantissa3
    ldy FacMantissa3+1

    ;; Takes the descriptor's address from X and Y, its bank already in <DescriptorPointerXByte>.
    ;; In: A = the length, X = a descriptor's low byte, Y = its page, DescriptorPointerXByte = its bank
    ;; Also: STRIN2 (BB13)
    ForDescriptor:
    stx DescriptorPointer
    sty DescriptorPointer+1
    ; Falls into Allocate.
.endproc

;; Takes space for a string of A characters in string space and builds its descriptor in <NewDescriptor>.
;;
;; The three bytes after the string mark it a temporary's. An empty string takes no space, and <NewDescriptor>'s address
;; is then whatever X and Y held.
;; In: A = the length
;; Out: NewDescriptor = the length and address (<NewDescriptorXByte> its bank), NewString = the address, A = the length,
;;   X = the length,
;;   zero = set for an empty string
;; Errors: <ERROR_OUT_OF_MEMORY> = no room, even after collecting the garbage
;; See: <ReserveSpace>, <Strings::PushTemporary>
;; Also: STRSPA (BB13)
.proc Allocate
    jsr ReserveSpace
    stx NewDescriptor+1
    ldx NewStringXByte
    stx NewDescriptorXByte
    sty NewDescriptor+1+1
    sta NewDescriptor
    tax
    beq Done
    ldy #2
    lda #0

    ;; Zeroes the descriptor's address in the bytes after the string, then gives them <STRING_TYPE_TEMPORARY>'s type.
    ;; Also: STRMVLP (BB13)
    MarkTemporary:
    sta (DestinationEnd),Y
    dey
    bne MarkTemporary
    lda #STRING_TYPE_TEMPORARY
    sta (DestinationEnd),Y
    txa                                     ; the length again

    ;; Returns.
    ;; Also: STRRT3 (BB13)
    Done:
    rts
.endproc

;; Makes a string of the literal at Y,A (bank X), which ends at a quote or a zero, and gives it as the result.
;;
;; A leading quote should be skipped first; a closing quote is skipped too.
;; In: A = the literal's low byte, Y = its page, X = its bank
;; Out: FacMantissa3 = the temporary descriptor, ValueType = $FF, SecondStringPointer = past the closing quote, or at
;;   the zero
;; See: <Strings::FromTextUntil>
;; Also: STRLIT (BB13)
.proc FromText
    pha
    lda #'"'                                ; ends at a quote
    sta Delimiter
    sta EndDelimiter
    pla
    ; Falls into FromTextUntil.
.endproc

;; Makes a string of the characters at Y,A (bank X), up to a zero or the character in <Delimiter> or <EndDelimiter>, and
;; gives it as the result.
;;
;; The characters are copied into string space and a temporary descriptor made for them. A leading quote should be
;; skipped first.
;; In: A = the characters' low byte, Y = their page, X = their bank, Delimiter = a character that ends them,
;;   EndDelimiter = another
;; Out: FacMantissa3 = the temporary descriptor, ValueType = $FF, SecondStringPointer = the character that ended them,
;;   or past it for a quote
;; Entry:
;;   AtZero = takes Y as the count of characters at <StringPointer> (<StringPointerXByte> their bank); `READ#` enters
;;   here for a string item
;; See: <Strings::CopyText>, <Strings::PushTemporary>
;; Also: STRLT2 (BB13)
.proc FromTextUntil
    sta StringPointer
    sty StringPointer+1
    stx StringPointerXByte
    stx NewDescriptorXByte
    sta NewDescriptor+1
    sty NewDescriptor+1+1                   ; overwritten: CopyText always copies
    ldy #$FF                                ; the count, less 1

    ;; Counts the characters up to the end.
    ;; Also: STRGET (BB13)
    Scan:
    iny
    lda (StringPointer),Y
    beq AtZero
    cmp Delimiter
    beq AtDelimiter
    cmp EndDelimiter
    bne Scan

    ;; Ended by <Delimiter> or <EndDelimiter>: a quote leaves carry set, so <SecondStringPointer> goes past it.
    ;; Also: STRFIN (BB13)
    AtDelimiter:
    cmp #'"'
    beq SetLength

    ;; Ended otherwise: <SecondStringPointer> stays at the ending character.
    ;; In: Y = the count of characters at <StringPointer>
    ;; Also: STRFI1 (BB13)
    AtZero:
    clc

    ;; Keeps the count and sets <SecondStringPointer> at the end, plus carry.
    ;; Also: STRFI2 (BB13)
    SetLength:
    sty NewDescriptor
    tya
    adc StringPointer
    sta SecondStringPointer
    ldx StringPointerXByte
    stx SecondStringPointerXByte
    ldx StringPointer+1
    bcc StoreEnd
    inx
    cpx #POINTER_PAGE_LIMIT
    bcc StoreEnd
    ldx #POINTER_PAGE_FIRST
    inc SecondStringPointerXByte

    ;; Stores the end's page.
    ;; Also: STRST2 (BB13)
    StoreEnd:
    stx SecondStringPointer+1
    ; Falls into CopyText.
.endproc

;; Copies Y characters at <StringPointer> into string space and gives them as the result.
;; In: Y = the length, StringPointer = the characters (<StringPointerXByte> their bank)
;; Out: FacMantissa3 = the temporary descriptor, ValueType = $FF
;; Errors: <ERROR_OUT_OF_MEMORY> = no room, <ERROR_FORMULA_TOO_COMPLEX> = all the temporaries in use
;; See: <Strings::FromTextUntil>, <Strings::PushTemporary>
;; Also: STRCP (BB13)
.proc CopyText
    tya
    jsr AllocateForFac
    ldx StringPointer
    ldy StringPointer+1
    stx Pointer1
    sty Pointer1+1
    ldx StringPointerXByte
    stx Pointer1XByte
    jsr CopyBytes
    ; Falls into PushTemporary.
.endproc

;; Copies <NewDescriptor> into the next free temporary descriptor and points <FacMantissa3> to it: the result is a
;; string.
;;
;; The temporary holds the length and the distance of the string below <MemoryTop>, which <Memory::PageDifference> works
;; out across banks.
;; Out: FacMantissa3 = the temporary (<FacMantissa3>+1 and <FacMantissa3XByte> zero), ValueType = $FF, LastTemporary =
;;   the temporary, NextTemporary = the next one
;; Errors: <ERROR_FORMULA_TOO_COMPLEX> = all <TEMPORARY_COUNT> temporaries in use
;; Also: PUTNEW (BB13)
.proc PushTemporary
    ldx NextTemporary
    cpx #DESCRIPTOR_SIZE*TEMPORARY_COUNT+TemporaryDescriptors
    bne Store
    ldx #ERROR_FORMULA_TOO_COMPLEX
    jmp ReportError

    ;; Stores the descriptor and moves <NextTemporary> on.
    ;; Also: PUTNW1 (BB13)
    Store:
    lda NewDescriptor
    sta 0,X                                 ; the length
    sec
    lda MemoryTop
    sbc NewDescriptor+1
    sta 1,X                                 ; MemoryTop less the address
    lda MemoryTop+1
    sbc NewDescriptor+2
    ldy MemoryTopXByte
    stx KeptY
    ldx NewDescriptorXByte
    jsr Memory::PageDifference
    ldx KeptY
    sta 2,X
    ldy #0
    stx FacMantissa3
    sty FacMantissa3+1
    sty FacMantissa3XByte
    dey
    sty ValueType                           ; a string
    stx LastTemporary
    inx
    inx
    inx
    stx NextTemporary
    rts
.endproc

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; Strings from SOS
; ---------------------------------------------------------------------------------------------------------------------
